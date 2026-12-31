#!/usr/bin/env python3
"""Position et hauteur RÉELLES des pylônes d'une ligne, lues sur des relevés libres : nuage de points d'un LiDAR
aérien d'abord, photo aérienne ensuite.

    pylones_image.py lidar  RELEVE CLE [CLE…] [--cache DOSSIER] [--figure DOSSIER]
    pylones_image.py bande  RELEVE CLE --source fr|ch|it [--sortie x.png] [--de m] [--a m]
    pylones_image.py ombre  --lat 45.5 --lon 6.6 --quand 2022-08-03T10:20 --longueur 14.2 [--denivele -1.5]
    pylones_image.py traces RELEVE CLE [--pages 2]

`lidar` : les points du nuage à moins de quelques mètres du câble, mis à plat (abscisse depuis la gare aval, écart à
l'axe, hauteur au-dessus du sol). Une tête de pylône est un paquet serré de points au milieu de la voie, à hauteur de
câble, sans rien juste dessous ni autour (un arbre, un siège n'ont pas cette forme) ; le fût, s'il est vu, donne le
pied. Rend l'abscisse de la TÊTE — c'est là que le moteur appuie le câble — et la hauteur sol → câble.
    France : LiDAR HD de l'IGN (Licence Ouverte), seuls les paquets de points le long de la ligne sont lus.
    Suisse : swissSURFACE3D de swisstopo (données publiques) ; dalle entière lue puis effacée.
`bande` : photo aérienne redressée le long du câble, graduée en mètres depuis la gare aval ; un repère rouge par pylône du
relevé. France : BD ORTHO 20 cm (IGN, Licence Ouverte) ; Suisse et sa bordure : SWISSIMAGE 10 cm (swisstopo) ; Italie :
orthophoto nationale 2012 à 50 cm (Geoportale Nazionale, sans restriction d'accès).
`ombre` : hauteur d'un objet d'après son ombre : longueur au sol, hauteur du soleil à la date et à l'heure (TU), et
dénivelé du terrain entre le pied et le bout de l'ombre.
`traces` : traces GPS publiques d'OpenStreetMap autour de la ligne : écart de leur milieu à l'axe. Elles confirment un
tracé ou une gare, JAMAIS un pylône (dispersion de plusieurs mètres, aucun arrêt au passage d'un pylône). Rien n'est gardé.

Jamais utilisées : images de Google, Bing ou Apple, cartes de chaleur de Strava (conditions d'usage contraires).
Un appareil construit après le vol n'est pas dans le nuage, un appareil démonté y est encore : comparer la date du vol à l'année de la ligne, et
REGARDER la figure avant de corriger un complément (clé « pylones_carte », source et date dans « sources »).
Dépendances : numpy, Pillow, scipy, requests, pyproj ; `lidar` : laspy[lazrs] ; `--figure` : matplotlib.
"""
import argparse
import datetime
import io
import json
import math
import sys
import tempfile
import time
import zipfile
from pathlib import Path

import numpy as np

AGENT = {"User-Agent": "client-generique/1.0"}
PAUSE = 1.0                     # s entre deux demandes (limite annoncée par le service de l'IGN : une par seconde)
VEGETATION, BATIMENT, SOL = (3, 4, 5), 6, 2
LARGES = ("telepherique", "trois_s", "funitel")
WFS = "https://data.geopf.fr/wfs/ows"
STAC = "https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swisssurface3d/items"
PHOTOS = {
    "fr": ("https://data.geopf.fr/wms-r", "HR.ORTHOIMAGERY.ORTHOPHOTOS", 2154),
    "ch": ("https://wms.geo.admin.ch/", "ch.swisstopo.swissimage", 2056),
    "it": ("http://wms.pcn.minambiente.it/ogc?map=/ms_ogc/WMS_v1.3/raster/ortofoto_colore_12.map",
           "OI.ORTOIMMAGINI.2012.32", 32632),
}


# --- géométrie de la ligne -------------------------------------------------------------------------------------------
class Axe:
    """Repère de la ligne dans une projection en mètres : abscisse le long de la corde gare aval → gare amont (celle du
    profil du relevé), écart à droite de l'axe de la carte (un téléski à virages s'écarte de sa corde)."""

    def __init__(self, ligne: dict, epsg: int):
        from pyproj import Transformer
        t = Transformer.from_crs(4326, epsg, always_xy=True)
        self.a, b = (np.array(t.transform(q[1], q[0])) for q in (ligne["aval"], ligne["amont"]))
        self.corde = float(np.hypot(*(b - self.a)))
        self.u = (b - self.a) / self.corde
        self.longueur = float(ligne["profil"][-1][0])
        self.k = self.longueur / self.corde
        # nœuds de l'axe entre les deux gares (l'axe d'une ligne coupée en tronçons les déborde), sans retour en arrière
        noeuds = [(0.0, 0.0)]
        for q in ligne.get("axe") or []:
            d = np.array(t.transform(q[1], q[0])) - self.a
            s, e = float(d @ self.u) * self.k, float(d[0] * self.u[1] - d[1] * self.u[0])
            if noeuds[-1][0] + 1.0 < s < self.longueur - 3.0 and s > 3.0:
                noeuds.append((s, e))
        self.noeuds = np.array(noeuds + [(self.longueur, 0.0)])

    def ecart(self, s):
        return np.interp(s, self.noeuds[:, 0], self.noeuds[:, 1])

    def points(self, s, t=0.0):
        """coordonnées du point d'abscisse s, à t mètres à droite de l'axe"""
        s = np.asarray(s, float)
        t = t + self.ecart(s)
        return (self.a[0] + s / self.k * self.u[0] + t * self.u[1], self.a[1] + s / self.k * self.u[1] - t * self.u[0])

    def a_plat(self, x, y, demi, bout=20.0):
        """(masque, abscisses, écarts à droite) des points à moins de `demi` de l'axe"""
        dx, dy = x - self.a[0], y - self.a[1]
        s = (dx * self.u[0] + dy * self.u[1]) * self.k
        t = dx * self.u[1] - dy * self.u[0] - self.ecart(s)
        m = (np.abs(t) < demi) & (s > -bout) & (s < self.longueur + bout)
        return m, s[m], t[m]

    def dalles(self, demi):
        """dalles kilométriques traversées, et boîte utile de chaque morceau de 100 m"""
        n = max(1, math.ceil(self.longueur / 100.0))
        for j in range(n):
            s = np.linspace(j / n, (j + 1) / n, 12) * self.longueur
            if j == 0:
                s[0] = -20.0
            if j == n - 1:
                s[-1] = self.longueur + 20.0
            x, y = (np.concatenate(q) for q in zip(self.points(s, demi), self.points(s, -demi)))
            bas, haut = np.array([x.min(), y.min()]), np.array([x.max(), y.max()])
            for tx in range(int(bas[0] // 1000), int(haut[0] // 1000) + 1):
                for ty in range(int(bas[1] // 1000), int(haut[1] // 1000) + 1):
                    yield (tx, ty), np.maximum(bas, [tx * 1000, ty * 1000]), np.minimum(haut, [tx * 1000 + 1000, ty * 1000 + 1000])


# --- nuages de points ------------------------------------------------------------------------------------------------
class Distant(io.RawIOBase):
    """Fichier distant lu par plages d'octets, une demande par seconde au plus (limite annoncée par le service de l'IGN).
    `prevoir` va chercher d'avance, en peu de demandes, tous les paquets de points utiles : 20 à 50 Mo au lieu de 300."""
    _dernier = 0.0
    octets, maxi = 0, math.inf      # reçus par ce processus, et la borne au-delà de laquelle on s'arrête

    def __init__(self, url: str):
        import requests
        self.url, self.pos, self.morceaux, self.session = url, 0, [], requests.Session()
        self.session.headers.update(AGENT)
        self.taille = 1 << 62
        self._chercher(0, 1 << 16)

    def _chercher(self, a, b):
        """octets a à b (b exclu), en mémoire ; une réponse qui se traîne est abandonnée et reprise où elle en était"""
        import requests
        donnees, echecs = bytearray(), 0
        while a + len(donnees) < min(b, self.taille):
            if Distant.octets > Distant.maxi:
                raise OSError("borne de téléchargement atteinte (%.0f Mo) : relancer pour la suite" % (Distant.maxi / 1e6))
            time.sleep(max(0.0, Distant._dernier + PAUSE - time.time()))
            Distant._dernier = debut = time.time()
            avant, code = len(donnees), 0
            try:
                with self.session.get(self.url, headers={"Range": "bytes=%d-%d" % (a + avant, b - 1)}, timeout=20, stream=True) as r:
                    code = r.status_code
                    if code == 206:
                        self.taille = int(r.headers["Content-Range"].split("/")[1])
                        for bloc in r.iter_content(1 << 16):
                            donnees += bloc
                            Distant.octets += len(bloc)
                            if time.time() - debut > 2.5 + (len(donnees) - avant) / 2e6:
                                break
            except requests.RequestException:
                pass
            if len(donnees) == avant:
                echecs += 1
                if code not in (0, 206, 429, 500, 502, 503, 504) or echecs > 8:
                    raise OSError("service indisponible (%d) : %s" % (code, self.url))
                time.sleep(10.0 * echecs)
        self.morceaux.append((a, bytes(donnees)))

    def prevoir(self, lecteur, boites, trou=5_000_000, maxi=24 << 20):
        from laspy.copc import Bounds, load_octree_for_query
        utiles = {}
        for bas, haut in boites:
            q = Bounds(mins=np.asarray(bas), maxs=np.asarray(haut)).ensure_3d(lecteur.header.mins, lecteur.header.maxs)
            for n in load_octree_for_query(self, lecteur.copc_info, lecteur.root_page, query_bounds=q):
                utiles[n.offset] = n.offset + n.byte_size
        plages = []
        for a, b in sorted(utiles.items()):
            if plages and a - plages[-1][1] < trou and b - plages[-1][0] < maxi:
                plages[-1][1] = max(b, plages[-1][1])
            else:
                plages.append([a, b])
        for a, b in plages:
            self._chercher(a, b)

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, o, w=0):
        self.pos = o if w == 0 else self.pos + o if w == 1 else self.taille + o
        return self.pos

    def read(self, n=-1):
        a, b = self.pos, self.taille if n < 0 else min(self.pos + n, self.taille)
        if b <= a:
            return b""
        for _ in range(2):
            for debut, d in self.morceaux:
                if debut <= a and b <= debut + len(d):
                    self.pos = b
                    return d[a - debut:b - debut]
            self._chercher(a, max(b, a + (1 << 16)))
        raise OSError("lecture incomplète : " + self.url)

    def readinto(self, tampon):
        d = self.read(len(tampon))
        tampon[:len(d)] = d
        return len(d)


def _colonnes(points):
    return np.array(points.x), np.array(points.y), np.array(points.z), np.array(points.classification)


def nuage_france(axe: Axe, demi: float):
    """points [abscisse, écart, altitude, classe] du LiDAR HD, et dates du vol ; None si la ligne n'est pas couverte"""
    import requests
    from laspy.copc import Bounds, CopcReader
    x, y = axe.points(np.linspace(-20.0, axe.longueur + 20.0, 50))
    bas, haut = (x.min() - 30, y.min() - 30), (x.max() + 30, y.max() + 30)
    r = requests.get(WFS, params={"SERVICE": "WFS", "VERSION": "2.0.0", "REQUEST": "GetFeature", "COUNT": 1000,
                                  "TYPENAMES": "IGNF_LIDAR-HD_METADONNEE:metadata", "OUTPUTFORMAT": "application/json",
                                  "BBOX": "%f,%f,%f,%f,urn:ogc:def:crs:EPSG::2154" % (*bas, *haut)}, headers=AGENT, timeout=90)
    r.raise_for_status()
    dalles = {}
    for f in r.json()["features"]:
        p = f["properties"]
        nx, ny = p["url_npl"].split("LHD_FXX_")[1].split("_")[:2]
        dalles[(int(nx), int(ny) - 1)] = p
    boites = {}
    for cle, b0, b1 in axe.dalles(demi):
        if cle not in dalles:
            return None, []
        boites.setdefault(cle, []).append((b0, b1))
    morceaux, dates = [], set()
    for cle, bs in sorted(boites.items()):
        dates.add(dalles[cle]["date_debut_acquisition"][:7])
        fichier = Distant(dalles[cle]["url_npl"])
        lecteur = CopcReader(fichier)
        fichier.prevoir(lecteur, bs)
        for b0, b1 in bs:
            x, y, z, c = _colonnes(lecteur.query(bounds=Bounds(mins=b0, maxs=b1)))
            m, s, t = axe.a_plat(x, y, demi)
            morceaux.append(np.c_[s, t, z[m], c[m]])
    if not morceaux:
        return None, []
    # (les boîtes de deux morceaux voisins se recouvrent : chaque point une fois)
    return np.unique(np.concatenate(morceaux).astype("f4"), axis=0), sorted(dates)


def nuage_suisse(axe: Axe, demi: float):
    """de même avec swissSURFACE3D : dalles entières (200 Mo), lues par morceaux puis effacées"""
    import laspy
    import requests
    from pyproj import Transformer
    retour = Transformer.from_crs(2056, 4326, always_xy=True)
    morceaux, dates = [], set()
    for tx, ty in sorted({c for c, _, _ in axe.dalles(demi)}):
        lo, la = retour.transform(tx * 1000 + 500, ty * 1000 + 500)
        r = requests.get(STAC, params={"bbox": "%f,%f,%f,%f" % (lo - 1e-4, la - 1e-4, lo + 1e-4, la + 1e-4)}, headers=AGENT, timeout=60)
        r.raise_for_status()
        f = [q for q in r.json().get("features", []) if "%d-%d" % (tx, ty) in q["id"]]
        if not f:
            return None, []
        f = max(f, key=lambda q: q["id"])
        dates.add(f["id"].split("_")[1])
        url = next(a["href"] for a in f["assets"].values() if a["href"].endswith(".las.zip"))
        with tempfile.TemporaryFile() as tmp:
            with requests.get(url, headers=AGENT, stream=True, timeout=120) as r:
                r.raise_for_status()
                for bloc in r.iter_content(1 << 20):
                    tmp.write(bloc)
            with zipfile.ZipFile(tmp) as z:
                nom = next(q for q in z.namelist() if q.lower().endswith((".las", ".laz")))
                with z.open(nom) as h, laspy.open(h) as lecteur:
                    for lot in lecteur.chunk_iterator(3_000_000):
                        x, y, alt, c = _colonnes(lot)
                        m, s, t = axe.a_plat(x, y, demi)
                        morceaux.append(np.c_[s, t, alt[m], c[m]])
    return np.concatenate(morceaux).astype("f4"), sorted(dates)


def en_france(cache: Path, cle: str) -> bool:
    """le nuage gardé vient du LiDAR HD (Lambert 93), non de swissSURFACE3D"""
    return str(np.load(cache / (cle + ".npz")).get("source", "fr")) == "fr"


def nuage(ligne: dict, cache: Path | None, demi: float | None = None):
    demi = demi or (16.0 if ligne["famille"] in LARGES else 9.0)
    f = cache / (ligne["cle"] + ".npz") if cache else None
    if f and f.is_file():
        d = np.load(f)
        return d["p"], [str(q) for q in d["dates"]]
    source = "fr"
    p, dates = nuage_france(Axe(ligne, 2154), demi)
    if p is None or not len(p):
        source = "ch"
        p, dates = nuage_suisse(Axe(ligne, 2056), demi)
    if p is None or not len(p):
        raise SystemExit("%s : ni LiDAR HD ni swissSURFACE3D ici ; essayer « bande »" % ligne["cle"])
    if f:
        cache.mkdir(parents=True, exist_ok=True)
        np.savez_compressed(f, p=p, dates=np.array(dates), source=source)
    return p, dates


# --- lecture du nuage ------------------------------------------------------------------------------------------------
def sol_de(p):
    """altitude du sol sous l'axe, par mètre"""
    g = p[(p[:, 3] == SOL) & (np.abs(p[:, 1]) < 4)]
    if len(g) < 5:
        g = p[p[:, 3] == SOL]
    s = np.floor(g[:, 0]).astype(int)
    o = np.argsort(s, kind="stable")
    u, i = np.unique(s[o], return_index=True)
    return u + 0.5, np.array([np.median(q) for q in np.split(g[o, 2], i[1:])])


def brins(p, h, longueur, voie):
    """(écart de l'axe réel à l'aval, à l'amont, écartement des brins) : l'hypothèse qui aligne le plus de points hauts
    sur les deux brins (câble, sièges), et au milieu si une ligne de téléphone y court d'un pylône à l'autre"""
    o = (h > 4) & (np.abs(p[:, 1]) < 8) & (p[:, 0] > 15) & (p[:, 0] < longueur - 15) & (p[:, 3] != BATIMENT)
    pas, n = 0.25, int(longueur // 2) + 1
    nt = int(16 / pas)
    b = (p[o, 0] // 2).astype(int)
    veg = np.isin(p[o, 3], VEGETATION)
    sommet = np.zeros(n)
    np.maximum.at(sommet, b, np.where(veg, 0.0, h[o]))
    g = np.zeros((n, nt), "f4")
    np.maximum.at(g, (b, np.clip(((p[o, 1] + 8) / pas).astype(int), 0, nt - 1)),
                  np.where(veg, 0.25, np.where(h[o] > sommet[b] - 1.2, 1.0, 0.8)))
    g[(g > 0).mean(1) > 0.45] *= 0.1                       # tranche pleine d'arbres
    g = np.maximum(g, np.maximum(np.roll(g, 1, 1), np.roll(g, -1, 1)))
    u, i = (np.arange(n) + 0.5) / n, np.arange(n)

    def note(c0, c1, w):
        c = c0 + (c1 - c0) * u
        lire = lambda d: g[i, np.clip(((c + d + 8) / pas).astype(int), 1, nt - 2)]
        milieu = lire(0.0)
        return float((lire(-w / 2) + lire(w / 2) + (milieu if milieu.mean() > 0.45 else 0.0)).mean())

    tol = 1.3 if voie > 4 else 2.0
    _, a, z, w = max((note(c0, c1, w), c0, c1, w) for c0 in np.arange(-4, 4.01, 0.5) for c1 in np.arange(-4, 4.01, 0.5)
                     for w in np.arange(1.5, 10.1, 0.5) if abs(w - voie) <= tol)
    v = np.arange(-0.5, 0.51, 0.25)
    _, a, z, w = max((note(a + i0, z + i1, w + i2), a + i0, z + i1, w + i2) for i0 in v for i1 in v for i2 in v)
    return float(a), float(z), float(w)


def _cable(p, h, s0, c, w):
    """altitude du câble au droit de s0 : les brins de part et d'autre, prolongés"""
    zs = []
    alea = np.random.default_rng(1)
    for a, b in ((-14, -4.5), (4.5, 14)):
        o = (p[:, 0] > s0 + a) & (p[:, 0] < s0 + b) & (np.abs(np.abs(p[:, 1] - c) - w / 2) < 0.6) & (h > 3) & (p[:, 3] != BATIMENT)
        if o.sum() < 3:
            continue
        s, z = p[o, 0] - s0, p[o, 2]
        mieux = (0, 0.0)
        for _ in range(150):
            i, j = alea.integers(0, len(s), 2)
            if abs(s[i] - s[j]) < 2:
                continue
            k = (z[i] - z[j]) / (s[i] - s[j])
            if abs(k) > 1.5:
                continue
            q = z[i] - k * s[i]
            mieux = max(mieux, (len(np.unique(np.floor(s[np.abs(z - k * s - q) < 0.35]))), float(q)))
        if mieux[0] >= 3:
            zs.append(mieux[1])
    return float(np.mean(zs)) if zs else None


def tetes(p, h, t, longueur, w, ecart=8.0):
    """[(abscisse, hauteur, note)] des têtes de pylônes, à plus de `ecart` m l'une de l'autre"""
    o = (np.abs(t) < w / 2 - 0.35) & (h > 3.5) & (h < 80) & (p[:, 3] != BATIMENT) & (p[:, 0] >= 0) & (p[:, 0] < longueur)
    ks, kh, centre = (p[o, 0] * 2).astype(int), (h[o] * 2).astype(int), np.abs(t[o]) < 1.1
    ns, nh = int(longueur * 2) + 2, 161
    tout, mil = np.zeros((ns, nh)), np.zeros((ns, nh))
    np.add.at(tout, (ks, kh), 1.0)
    np.add.at(mil, (ks[centre], kh[centre]), 1.0)
    it, im = (np.pad(q, ((1, 0), (1, 0))).cumsum(0).cumsum(1) for q in (tout, mil))
    i, j = np.meshgrid(np.arange(ns), np.arange(nh), indexing="ij")

    def boite(q, a, b, c, d):
        i0, i1 = np.clip(i + a, 0, ns), np.clip(i + b, 0, ns)
        j0, j1 = np.clip(j + c, 0, nh), np.clip(j + d, 0, nh)
        return q[i1, j1] - q[i0, j1] - q[i1, j0] + q[i0, j0]

    note = np.where(boite(im, -3, 4, -2, 3) >= 3,
                    boite(it, -3, 4, -2, 3) - 1.2 * np.maximum(boite(it, -3, 4, -9, -4) - 3, 0)
                    - 0.6 * (boite(it, -16, -9, -7, 4) + boite(it, 10, 17, -7, 4)), 0.0)
    out = []
    while len(out) < 60:
        a, b = divmod(int(note.argmax()), nh)
        if note[a, b] < 7:
            break
        out.append((a / 2 + 0.25, b / 2 + 0.25, float(note[a, b])))
        note[max(0, a - int(2 * ecart)):a + int(2 * ecart) + 1] = 0.0
    return out


def detecter(p, longueur: float, voie: float, axe=None) -> dict:
    """pylônes d'un monocâble : {"axe", "voie", "pylones": [{"d", "h", "pied", "note"}…]}, de l'aval vers l'amont.
    `axe` : (écart à l'aval, à l'amont) lu sur la vue en plan, si la recherche automatique s'est trompée (arbres)"""
    su, sz = sol_de(p)
    h = p[:, 2] - np.interp(p[:, 0], su, sz)
    c0, c1, w = (*axe, voie) if axe else brins(p, h, longueur, voie)
    t = p[:, 1] - (c0 + (c1 - c0) * p[:, 0] / longueur)
    trouves = tetes(p, h, t, longueur, w)
    notes = sorted((q[2] for q in trouves), reverse=True)[:12]
    seuil = max(10.0, 0.3 * float(np.median(notes))) if notes else 0.0
    out = []
    for s, ht, note in sorted(trouves):
        if note < seuil or not 5.0 < s < longueur - 4.0:
            continue
        zs, c = float(np.interp(s, su, sz)), c0 + (c1 - c0) * s / longueur
        z = _cable(p, h, s, c, w)
        haut = z - zs if z is not None else None
        g = (np.abs(p[:, 0] - s) < 3) & (np.abs(np.abs(p[:, 1] - c) - w / 2) < 0.8) & (np.abs(h - ht) < 3.5)
        if g.sum() >= 5:                                   # galets, au bout du bras : le câble y est posé
            hg = float(np.median(p[g, 2])) - zs
            if haut is None or abs(haut - hg) > 1.2:
                haut = hg
        elif haut is not None and abs(haut - ht) > 3.5:
            haut = None
        # fût : points au milieu, sous la tête, alignés avec elle
        m = (np.abs(t) < 0.9) & (h > 1) & (h < ht - 2) & (np.abs(p[:, 0] - s) < 0.6 * ht) & (p[:, 3] != BATIMENT)
        mieux = (0, 0.0)
        for k in np.arange(-0.2, 0.61, 0.05):
            m2 = np.abs(p[m, 0] - s - k * (ht - h[m])) < 0.6
            mieux = max(mieux, (len(np.unique(np.floor(h[m][m2]))), -abs(float(k)), float(k)))
        out.append({"d": round(s, 1), "h": None if haut is None else round(haut, 1),
                    "pied": round(s + mieux[2] * ht, 1) if mieux[0] >= 3 else None, "note": round(note)})
    return {"axe": [round(c0, 2), round(c1, 2)], "voie": round(w, 2), "pylones": out}


def figure(ligne, p, r, sortie: Path, dates, pas=600):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    longueur = float(ligne["profil"][-1][0])
    su, sz = sol_de(p)
    h = p[:, 2] - np.interp(p[:, 0], su, sz)
    t = p[:, 1] - (r["axe"][0] + (r["axe"][1] - r["axe"][0]) * p[:, 0] / longueur)
    veg, large = np.isin(p[:, 3], VEGETATION), ligne["famille"] in LARGES
    o = (np.abs(t) < r["voie"] / 2 + (4 if large else 1.6)) & (h > 0.7) & (h < 90)
    centre = np.abs(t) < (r["voie"] / 2 if large else 1.0)
    maxi = max(12.0, float(np.percentile(h[o], 99.95)) + 2) if o.any() else 12.0
    n = max(1, math.ceil((longueur - 30) / pas))
    fig, axes = plt.subplots(2 * n, 1, figsize=(15, 3.7 * n + 0.3), squeeze=False, height_ratios=[2, 1] * n)
    vues, plan = axes[::2], (h > 3.5) & (h < 90)
    for k in range(n):
        a, b = vues[k][0], axes[2 * k + 1][0]              # dessous : vue en plan, une tête de pylône est un trait en travers
        m = plan & (p[:, 0] >= k * pas - 20) & (p[:, 0] < (k + 1) * pas + 20)
        b.scatter(p[m, 0], p[m, 1], s=.8, c=h[m], cmap="turbo", vmin=3, vmax=25, lw=0)
        b.set(xlim=(k * pas - 20, (k + 1) * pas + 20), ylim=(-17, 17) if large else (-9, 9), xticks=range(k * pas, (k + 1) * pas + 1, 20), xticklabels=[])
        b.grid(alpha=.3)
        b.tick_params(labelsize=6, pad=1)
        z = o & (p[:, 0] >= k * pas - 20) & (p[:, 0] < (k + 1) * pas + 20)
        for m, coul, taille in ((z & veg & ~centre, "#a8d5a8", .8), (z & ~veg & ~centre, "#ff9030", 1.2),
                                (z & veg & centre, "#207020", 1.), (z & ~veg & centre, "k", 1.8)):
            a.plot(p[m, 0], h[m], ".", ms=taille, c=coul, mew=0)
        for q in ligne["pylones"]:
            a.axvline(float(q["d"]), c="b", lw=.7, alpha=.5)
        for q in r["pylones"]:
            if k * pas - 20 <= q["d"] < (k + 1) * pas + 20:
                a.axvline(q["d"], c="m", lw=.8, ls=":")
                a.text(q["d"], maxi * .97, "%.0f/%s" % (q["d"], q["h"]), fontsize=7, c="m", va="top")
        a.set(xlim=(k * pas - 20, (k + 1) * pas + 20), ylim=(0, maxi), xticks=range(k * pas, (k + 1) * pas + 1, 20))
        a.tick_params(labelsize=6, pad=1, axis="both")
        plt.setp(a.get_xticklabels(), rotation=90)
    vues[0][0].set_title("%s — %s, %s m, vol %s ; bleu : relevé, mauve : lu" % (
        ligne["cle"], ligne.get("annee") or "?", round(longueur), ", ".join(dates)), fontsize=8, pad=2)
    fig.tight_layout(pad=.3)
    fig.savefig(sortie, dpi=68)
    plt.close(fig)


# --- photo aérienne --------------------------------------------------------------------------------------------------
def bande(ligne, source, sortie, de=None, a=None, demi=22.0, pas=0.2, rangee=400):
    import requests
    from PIL import Image, ImageDraw
    from scipy.ndimage import map_coordinates
    url, couche, epsg = PHOTOS[source]
    axe = Axe(ligne, epsg)
    de = -20.0 if de is None else de
    a = axe.longueur + 20.0 if a is None else a
    n, large, haut = math.ceil((a - de) / rangee), int(rangee / pas), int(2 * demi / pas)
    image = Image.new("RGB", (large, n * (haut + 16)), "white")
    trait = ImageDraw.Draw(image)
    for r in range(n):
        y0 = r * (haut + 16)
        for c in range(0, rangee, 100):
            s = de + r * rangee + c + (np.arange(int(100 / pas)) + 0.5) * pas
            if s[0] > a:
                break
            x, y = axe.points(s[None, :], ((np.arange(haut) + 0.5) * pas - demi)[:, None])
            b = (x.min() - 2, y.min() - 2, x.max() + 2, y.max() + 2)
            rep = requests.get(url, params={
                "SERVICE": "WMS", "VERSION": "1.3.0", "REQUEST": "GetMap", "LAYERS": couche, "STYLES": "", "FORMAT": "image/jpeg",
                "CRS": "EPSG:%d" % epsg, "BBOX": "%f,%f,%f,%f" % b, "WIDTH": int((b[2] - b[0]) / pas),
                "HEIGHT": int((b[3] - b[1]) / pas)}, headers=AGENT, timeout=60)
            rep.raise_for_status()
            im = np.array(Image.open(io.BytesIO(rep.content)).convert("RGB"))
            time.sleep(PAUSE)
            ou = [(b[3] - y) / pas - 0.5, (x - b[0]) / pas - 0.5]
            im = np.stack([map_coordinates(im[..., k], ou, order=1, mode="nearest") for k in range(3)], -1)
            image.paste(Image.fromarray(im.astype("u1")), (int(c / pas), y0))
        for g in range(math.ceil((de + r * rangee) / 10) * 10, int(de + (r + 1) * rangee), 10):
            x = int((g - de - r * rangee) / pas)
            trait.line((x, y0 + haut, x, y0 + haut + (10 if g % 50 == 0 else 6)), fill="black")
            if g % 20 == 0:
                trait.text((x + 1, y0 + haut + 4), str(g), fill="black")
        for q in ligne["pylones"]:
            x = int((float(q["d"]) - de - r * rangee) / pas)
            if 0 <= x < large:
                trait.line((x, y0, x, y0 + 16), fill="red")
                trait.line((x, y0 + haut - 16, x, y0 + haut), fill="red")
    image.save(sortie)


def soleil(lat: float, lon: float, quand: datetime.datetime):
    """(hauteur, azimut depuis le nord) du soleil, degrés ; `quand` en temps universel (à 0,1° près)"""
    n = (quand - datetime.datetime(2000, 1, 1, 12)).total_seconds() / 86400.0
    g = math.radians((357.528 + 0.9856003 * n) % 360)
    lam = math.radians((280.460 + 0.9856474 * n) % 360 + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g))
    eps = math.radians(23.439 - 4e-7 * n)
    dec = math.asin(math.sin(eps) * math.sin(lam))
    asc = math.atan2(math.cos(eps) * math.sin(lam), math.cos(lam))
    ah = math.radians((280.46062 + 360.98564737 * n + lon) % 360) - asc
    la = math.radians(lat)
    haut = math.asin(math.sin(la) * math.sin(dec) + math.cos(la) * math.cos(dec) * math.cos(ah))
    az = math.atan2(-math.sin(ah), math.tan(dec) * math.cos(la) - math.sin(la) * math.cos(ah))
    return math.degrees(haut), math.degrees(az) % 360


def hauteur_ombre(longueur: float, hauteur_soleil: float, denivele: float = 0.0) -> float:
    """objet vertical ; `denivele` : altitude du sol au bout de l'ombre moins celle au pied"""
    return longueur * math.tan(math.radians(hauteur_soleil)) + denivele


def traces(ligne, pages: int):
    """écarts à l'axe des points GPS publics proches de la ligne : (nombre à moins de 12 m, milieu, dispersion)"""
    import re

    import requests
    axe = Axe(ligne, 3857)
    lat = [q[0] for q in (ligne["aval"], ligne["amont"])]
    lon = [q[1] for q in (ligne["aval"], ligne["amont"])]
    from pyproj import Transformer
    tr, pts = Transformer.from_crs(4326, 3857, always_xy=True), []
    for page in range(pages):
        r = requests.get("https://api.openstreetmap.org/api/0.6/trackpoints", headers=AGENT, timeout=60, params={
            "bbox": "%.5f,%.5f,%.5f,%.5f" % (min(lon) - 2e-4, min(lat) - 2e-4, max(lon) + 2e-4, max(lat) + 2e-4), "page": page})
        r.raise_for_status()
        lot = re.findall(r'<trkpt lat="([-\d.]+)" lon="([-\d.]+)"', r.text)
        pts += [tr.transform(float(b), float(a)) for a, b in lot]
        if len(lot) < 5000:
            break
        time.sleep(2.0)
    if not pts:
        return 0, None, None, []
    x, y = np.array(pts).T
    _, s, t = axe.a_plat(x, y, 12.0 / axe.k, 0.0)
    t = t * axe.k
    if not len(t):
        return 0, None, None, []
    return len(t), float(np.median(t)), float(np.percentile(np.abs(t - np.median(t)), 68)), s


def lire(releve: str, cle: str) -> dict:
    return json.loads((Path(releve) / (cle + ".json")).read_text(encoding="utf-8"))


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(dest="action", required=True)
    q = s.add_parser("lidar")
    q.add_argument("releve")
    q.add_argument("cles", nargs="+")
    q.add_argument("--cache", type=Path)
    q.add_argument("--figure", type=Path)
    q.add_argument("--axe", type=float, nargs=2, metavar=("AVAL", "AMONT"), help="écart de l'axe réel, lu sur la vue en plan")
    q = s.add_parser("bande")
    q.add_argument("releve")
    q.add_argument("cle")
    q.add_argument("--source", choices=sorted(PHOTOS), required=True)
    q.add_argument("--sortie", type=Path)
    q.add_argument("--de", type=float)
    q.add_argument("--a", type=float)
    q = s.add_parser("ombre")
    q.add_argument("--lat", type=float, required=True)
    q.add_argument("--lon", type=float, required=True)
    q.add_argument("--quand", type=datetime.datetime.fromisoformat, required=True, help="temps universel")
    q.add_argument("--longueur", type=float, required=True)
    q.add_argument("--denivele", type=float, default=0.0)
    q = s.add_parser("traces")
    q.add_argument("releve")
    q.add_argument("cle")
    q.add_argument("--pages", type=int, default=2)
    a = p.parse_args()
    if a.action == "ombre":
        haut, az = soleil(a.lat, a.lon, a.quand)
        print("soleil à %.1f° de haut, azimut %.0f° ; hauteur de l'objet : %.1f m" % (haut, az, hauteur_ombre(a.longueur, haut, a.denivele)))
        return 0
    if a.action == "bande":
        bande(lire(a.releve, a.cle), a.source, a.sortie or Path(a.cle + ".png"), a.de, a.a)
        return 0
    if a.action == "traces":
        n, milieu, disp, _ = traces(lire(a.releve, a.cle), a.pages)
        print("aucun point" if not n else "%d points à moins de 12 m ; milieu à %+.1f m de l'axe ; dispersion %.1f m" % (n, milieu, disp))
        return 0
    for cle in a.cles:
        ligne = lire(a.releve, cle)
        nu, dates = nuage(ligne, a.cache)
        longueur, voie = float(ligne["profil"][-1][0]), float(ligne.get("voie") or 5.0)
        if ligne["famille"] in LARGES:                     # deux porteurs, pylônes en treillis : lecture à l'œil, sur la figure
            r = {"axe": [0.0, 0.0], "voie": voie, "pylones": []}
            print("%s : à lire sur la figure (vol %s)" % (cle, ", ".join(dates)))
        else:
            r = detecter(nu, longueur, voie, a.axe)
            print(json.dumps({"cle": cle, "vol": dates, **r}, ensure_ascii=False))
        if a.figure:
            a.figure.mkdir(parents=True, exist_ok=True)
            figure(ligne, nu, r, a.figure / (cle + ".png"), dates)
    return 0


if __name__ == "__main__":
    sys.exit(main())
