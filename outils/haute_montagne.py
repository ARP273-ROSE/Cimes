#!/usr/bin/env python3
"""Itinéraires de haute montagne d'une station (couleur 5 : ni balisés, ni sécurisés, ni damés), sans rien écrire à la main.

    haute_montagne.py RELEVE [--complement STATION.json] [--osm REPONSE.json] [--garder-osm F] [--suisse DOSSIER]

Appelé par releve_station.py pour toute nouvelle station, relançable seul sur un relevé existant. Sources :
  - OpenStreetMap (ODbL) : ski de randonnée (piste:type=skitour), descentes hors-piste (freeride sans numéro ni relation
    de piste), relations route=piste et route=ski ; refuges, routes et glaciers ;
  - « Itinéraires à ski » de swisstopo (données ouvertes, source à citer), en Suisse et sur ses bords (Chablais,
    Mont-Blanc, Cervin) : --suisse, ou téléchargés dans target/suisse_ski s'ils touchent l'emprise.
Interdits : Strava, Google, Bing, Apple, traces privées, topo-guides et sites protégés.

Un itinéraire est continu : tronçons recollés, trous comblés, parois contournées, bas prolongé jusqu'à une remontée, une
piste, un refuge, une route ou un autre itinéraire. Tout mètre ajouté est compté ESTIMÉ dans le bilan. Un tracé qui sort
de l'emprise est coupé au dernier endroit d'où l'on peut repartir. Écrit :
  RELEVE/moteur/pistes.json      les tracés de couleur 5 (remplacés ; le reste du fichier est gardé)
  RELEVE/moteur/glaciers.json    contours des glaciers (carte des pistes)
  RELEVE/moteur/itineraires_principaux.json  noms montrés d'office sur la carte (les autres au bouton ▲)
  outils/haute_montagne_bilans.json  les nombres, station par station
  RELEVE/haute_montagne.bilan    le détail, tracé par tracé (étape obligatoire : `controler`)
Complément (corrections seulement) : « haute_montagne » (voies OpenStreetMap forcées), « haute_montagne_exclus »
(identifiants de voie, ou noms, écartés), « haute_montagne_recalages » ([[lat, lon du tracé], [lat, lon voulus]] : tracé
poussé hors d'une marche du relief fin ; d'après `banc_ski_itineraire.gd --marches` ; compté ESTIMÉ),
« haute_montagne_fins » ({nom: {"source", "points": [[lat, lon]…]}} : vraie sortie du tracé, tirée d'une donnée ouverte, à la
place du raccord automatique).
Classiques absentes de ces bases : outils/classiques_haute_montagne.py les trace d'après le relief et la carte ; posées ici,
comptées entièrement ESTIMÉES.
"""
import argparse
import heapq
import json
import math
import sqlite3
import struct
import sys
import time
import urllib.parse
import zipfile
from pathlib import Path

import numpy as np

HAUTE_MONTAGNE = 5
ESSAI = "pas encore skiée"
SORTIE_GARE = 40.0            # une classique part de là, pas du bout du câble (dans la gare, on ne chausse pas) ; ESTIMÉ
ESTIME = " (tracé estimé)"        # dans le nom même : carte et panneaux le disent
CLASSIQUES = Path(__file__).resolve().parent / "complements" / "donnees" / "classiques_haute_montagne.json"
SUISSE_URL = "https://data.geo.admin.ch/ch.swisstopo-karto.skitouren/skitouren/skitouren_2056.gpkg.zip"
SUISSE_EMPRISE = (45.32, 5.22, 48.25, 11.26)       # sud, ouest, nord, est de la couche
TROU_NOMME = 150.0      # m, trou comblé entre deux tronçons d'un même itinéraire (relation ou nom)
TROU_ANONYME = 10.0     # m, entre voies sans nom
MINI = 300.0            # m, tracé le plus court gardé
RACCORD = 60.0          # m, un bout plus près que cela d'un lieu desservi est arrivé
DROIT = 400.0           # m, prolongement en ligne droite
CHEMIN = 3000.0         # m, prolongement cherché dans le relief
PENTE_PAROI = 1.3       # tangente (52°) : paroi, contournée ou coupée
PENTE_CHEMIN = 0.9      # tangente (42°) la plus raide d'un tracé ESTIMÉ
CASE = 25.0
PRINCIPAUX = 16         # noms montrés d'office sur la carte ; les autres au bouton


def requete(boite: str) -> str:
    return ('[out:json][timeout:170];(way["piste:type"~"skitour"](X);way["piste:type"="downhill"]["piste:difficulty"="freeride"](X););'
            'out body geom;rel["route"~"^(piste|ski)$"](X);out body geom(X);(way["natural"="glacier"](X);rel["natural"="glacier"](X););'
            'out body geom(X);nwr["tourism"~"^(alpine_hut|wilderness_hut)$"](X);out tags center;'
            'way["highway"~"^(primary|secondary|tertiary|unclassified|residential)$"](X);out skel geom;').replace("X", boite)


def lv95(e: float, n: float):
    """Coordonnées suisses LV95 → latitude, longitude (formules approchées de swisstopo, au mètre)."""
    y, x = (e - 2_600_000) / 1e6, (n - 1_200_000) / 1e6
    lon = 2.6779094 + 4.728982 * y + 0.791484 * y * x + 0.1306 * y * x * x - 0.0436 * y ** 3
    lat = 16.9023892 + 3.238272 * x - 0.270978 * y * y - 0.002528 * x * x - 0.0447 * y * y * x - 0.0140 * x ** 3
    return lat * 100 / 36, lon * 100 / 36


def _lignes_gpkg(b: bytes) -> list:
    """Géométrie GeoPackage (ligne simple ou multiple, 2 à 4 dimensions) → [[(e, n), …], …]."""
    def lire(p):
        ordre = "<" if g[p] == 1 else ">"
        t, n = struct.unpack_from(ordre + "II", g, p + 1)
        p += 9
        dim = 2 + {0: 0, 1: 1, 2: 1, 3: 2}.get(t // 1000, 0)
        if t % 1000 == 2:
            v = struct.unpack_from(ordre + "%dd" % (n * dim), g, p)
            return [[v[i:i + 2] for i in range(0, n * dim, dim)]], p + 8 * n * dim
        out = []
        for _ in range(n):
            q, p = lire(p)
            out += q
        return out, p
    g = b[8 + (0, 32, 48, 48, 64)[b[3] >> 1 & 7]:]
    return lire(0)[0]


def suisse(dossier: Path, boite) -> list:
    """Itinéraires à ski de swisstopo touchant la boîte (sud, ouest, nord, est) : [nom, [(lat, lon), …], référence]."""
    s, o, n, e = boite
    if e < SUISSE_EMPRISE[1] or o > SUISSE_EMPRISE[3] or n < SUISSE_EMPRISE[0] or s > SUISSE_EMPRISE[2]:
        return []
    f = dossier / "ski_routes_2056.gpkg"
    if not f.is_file():
        from releve_station import chercher
        dossier.mkdir(parents=True, exist_ok=True)
        zip_ = dossier / "skitouren.zip"
        zip_.write_bytes(chercher(SUISSE_URL, delai=600))
        with zipfile.ZipFile(zip_) as z:
            f.write_bytes(z.read("ski_routes_2056.gpkg"))
        zip_.unlink()
    out = []
    with sqlite3.connect("file:%s?mode=ro" % f, uri=True) as base:
        # (seulement les tracés de swisstopo et du Club alpin suisse : la couche en porte d'autres, de tiers, écartées
        # par prudence ; sans numéro, le nom vaut « pas d'information disponible »)
        for rang, geom, nom, cible, ref in base.execute(
                "select fid, geom, coalesce(name_fr, name), target_name, route_nr from ski_routes_2056"
                " where discipline='ski_tour' and source='swisstopo_sac'"):
            nom = nom if ref else ""
            for l in _lignes_gpkg(geom):
                pts = [lv95(*q) for q in l]
                if any(s < a < n and o < b < e for a, b in pts):
                    nom, cible = nom or "", cible or ""
                    out.append([(cible if not nom or cible in nom and len(nom) > 60 else nom if not cible or cible in nom
                                 else "%s · %s" % (cible, nom))[:80], pts, "swisstopo %s" % (ref or "rang %d" % rang)])
    return out


def longueur(l) -> float:
    return sum(math.dist(a, b) for a, b in zip(l, l[1:]))


def points(l, pas=20.0):
    """Ligne rééchantillonnée au pas donné, sommets compris."""
    out = [tuple(l[0])]
    for a, b in zip(l, l[1:]):
        n = max(1, int(math.ceil(math.dist(a, b) / pas)))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(1, n + 1)]
    return out


def enchainer(lignes, trou: float) -> list:
    """Recolle des tronçons bout à bout, le plus proche d'abord : [(ligne, mètres comblés)]."""
    parts = [([tuple(q) for q in l], 0.0) for l in lignes if len(l) > 1]
    while len(parts) > 1:
        mieux = None
        for i in range(len(parts)):
            for j in range(i + 1, len(parts)):
                for a, b in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
                    d = math.dist(parts[i][0][a], parts[j][0][b])
                    if d <= trou and (mieux is None or d < mieux[0]):
                        mieux = (d, i, j, a, b)
        if mieux is None:
            break
        d, i, j, a, b = mieux
        (l1, c1), (l2, c2) = parts[i], parts[j]
        l1, l2 = (l1[::-1] if a == 0 else l1), (l2[::-1] if b == -1 else l2)
        parts[i] = (l1 + (l2[1:] if d < 0.5 else l2), c1 + c2 + (d if d > 5.0 else 0.0))
        del parts[j]
    return parts


class Terrain:
    """Relief du relevé, lieux d'où l'on repart et cases déjà couvertes par un tracé."""

    def __init__(self, relief: np.ndarray, x0: float, z0: float, pas: float):
        self.h, self.x0, self.z0, self.pas = relief, x0, z0, pas
        self.nz, self.nx = relief.shape
        self.pris = np.zeros(relief.shape, bool)              # couvert par une piste ou un itinéraire
        self.pistes = np.zeros(relief.shape, bool)            # dont pistes balisées
        self.lieux = {}                                       # case → [(x, z, genre)]

    def dedans(self, q, marge=100.0) -> bool:
        return (self.x0 + marge < q[0] < self.x0 + (self.nx - 1) * self.pas - marge
                and self.z0 + marge < q[1] < self.z0 + (self.nz - 1) * self.pas - marge)

    def case(self, q):
        return int(round((q[1] - self.z0) / self.pas)), int(round((q[0] - self.x0) / self.pas))

    def alt(self, q) -> float:
        fx = min(max((q[0] - self.x0) / self.pas, 0.0), self.nx - 1.001)
        fz = min(max((q[1] - self.z0) / self.pas, 0.0), self.nz - 1.001)
        i, k = int(fx), int(fz)
        u, v = fx - i, fz - k
        h = self.h
        return float((h[k, i] * (1 - u) + h[k, i + 1] * u) * (1 - v) + (h[k + 1, i] * (1 - u) + h[k + 1, i + 1] * u) * v)

    def couvrir(self, l, rayon: float):
        r = int(rayon // self.pas)
        for q in points(l):
            k, i = self.case(q)
            if 0 <= k < self.nz and 0 <= i < self.nx:
                self.pris[max(0, k - r):k + r + 1, max(0, i - r):i + r + 1] = True

    def couvert(self, q, grille=None) -> bool:
        k, i = self.case(q)
        return 0 <= k < self.nz and 0 <= i < self.nx and bool((self.pris if grille is None else grille)[k, i])

    def ajouter_lieux(self, l, genre: str):
        for q in points(l):
            self.lieux.setdefault((int(q[0] // 100), int(q[1] // 100)), []).append((q[0], q[1], genre))

    def proche(self, q, r: float, sauf=()):
        n, mieux = int(r // 100) + 1, None
        cx, cz = int(q[0] // 100), int(q[1] // 100)
        for a in range(cx - n, cx + n + 1):
            for b in range(cz - n, cz + n + 1):
                for x, z, g in self.lieux.get((a, b), ()):
                    d = math.dist(q, (x, z))
                    if d <= r and g not in sauf and (mieux is None or d < mieux[0]):
                        mieux = (d, (x, z), g)
        return mieux

    def parois(self, l) -> list:
        """Indices des points d'une ligne à 10 m où la pente le long du tracé passe PENTE_PAROI sur 30 m."""
        h = [self.alt(q) for q in l]
        return [i for i in range(1, len(l) - 1)
                if abs(h[min(i + 2, len(l) - 1)] - h[max(i - 1, 0)]) > PENTE_PAROI * 30.0]

    def chemin(self, depart, but, maxi: float, montee: float = 0.35):
        """Chemin le moins raide sur la grille, de `depart` jusqu'à une case où `but(k, i)` est vrai ; None si aucun."""
        d0 = self.case(depart)
        if not (0 <= d0[0] < self.nz and 0 <= d0[1] < self.nx):
            return None
        file, cout, venu, long_ = [(0.0, d0)], {d0: 0.0}, {}, {d0: 0.0}
        while file:
            c, u = heapq.heappop(file)
            if c > cout[u]:
                continue
            if u != d0 and but(*u):
                l = [u]
                while l[-1] in venu:
                    l.append(venu[l[-1]])
                return [(self.x0 + i * self.pas, self.z0 + k * self.pas) for k, i in l[::-1]]
            for dk, di in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                v = (u[0] + dk, u[1] + di)
                if not (4 <= v[0] < self.nz - 4 and 4 <= v[1] < self.nx - 4):
                    continue
                d = self.pas * math.hypot(dk, di)
                p = float(self.h[v] - self.h[u]) / d
                if p > montee or p < -PENTE_CHEMIN or long_[u] + d > maxi:
                    continue
                n = c + d * (1.0 + 12.0 * max(p, 0.0) + 3.0 * max(-p - 0.5, 0.0))
                if n < cout.get(v, math.inf):
                    cout[v], venu[v], long_[v] = n, u, long_[u] + d
                    heapq.heappush(file, (n, v))
        return None


def contourner(t: Terrain, l):
    """Coupe ou contourne les parois : [(ligne, mètres refaits)]."""
    l = points(l, 10.0)
    mauvais = t.parois(l)
    if not mauvais:
        return [(l, 0.0)]
    groupes = [[mauvais[0], mauvais[0]]]
    for i in mauvais[1:]:
        if i - groupes[-1][1] <= 8:
            groupes[-1][1] = i
        else:
            groupes.append([i, i])
    morceaux, courant, refait, debut = [], [], 0.0, 0
    for a, b in groupes:
        a, b = max(0, a - 3), min(len(l) - 1, b + 3)
        courant += l[debut:a + 1]
        if a > 0 and b < len(l) - 1:
            haut, bas = (l[a], l[b]) if t.alt(l[a]) >= t.alt(l[b]) else (l[b], l[a])
            cible = t.case(bas)
            c = t.chemin(haut, lambda k, i, cc=cible: (k, i) == cc, 4.0 * math.dist(haut, bas) + 200.0)
            if c:
                courant += c[1:-1] if haut == l[a] else c[1:-1][::-1]
                refait += longueur(c)
                debut = b
                continue
        if len(courant) > 1:
            morceaux.append((courant, refait))
        courant, refait, debut = [], 0.0, b
    courant += l[debut:]
    if len(courant) > 1:
        morceaux.append((courant, refait))
    return morceaux


def descentes(t: Terrain, l, creux=60.0) -> list:
    """Descente recollée par ses bas ou par ses hauts (« V ») : coupée aux creux et aux bosses de plus de `creux` m."""
    h = [t.alt(q) for q in l]
    coupes, i0, sens, ext = [], 0, 0, 0
    for i in range(1, len(l)):
        if sens >= 0 and h[i] > h[ext] or sens <= 0 and h[i] < h[ext]:
            sens, ext = (1 if h[i] > h[i0] else -1) if sens == 0 and abs(h[i] - h[i0]) > creux else sens, i
        elif sens and abs(h[i] - h[ext]) > creux:
            coupes.append(ext)
            sens, i0, ext = -sens, ext, i
    bornes = [0] + coupes + [len(l) - 1]
    return [l[a:b + 1] for a, b in zip(bornes, bornes[1:]) if b > a]


def decouper_emprise(t: Terrain, l) -> list:
    """Parties dans l'emprise, chacune avec (coupée au début, coupée à la fin)."""
    out, cour, avant = [], [], False
    for q in points(l, 20.0):
        if t.dedans(q):
            if not cour:
                debut = avant
            cour.append(q)
        else:
            if cour:
                out.append((cour, debut, True))
            cour, avant = [], True
    if cour:
        out.append((cour, debut, False))
    return out


def recaler(l, places) -> tuple:
    """Tracé écarté d'une marche du relief fin où il tombait à côté du passage : `places` = [(point du tracé, point voulu)].
    Tout tracé à moins de 25 m du premier est poussé d'autant, à fond sur 40 m puis de moins en moins sur 80 m. Rend la
    ligne et les mètres déplacés."""
    deplaces = 0.0
    for p, q in places:
        if min((math.dist(a, p) for a in points(l, 10.0)), default=math.inf) > 25.0:
            continue
        fin = points(l, 10.0)
        s, ab = 0.0, [0.0]
        for a, b in zip(fin, fin[1:]):
            s += math.dist(a, b)
            ab.append(s)
        c = ab[min(range(len(fin)), key=lambda i: math.dist(fin[i], p))]
        f = [min(1.0, max(0.0, (120.0 - abs(v - c)) / 80.0)) for v in ab]
        l = [(a[0] + (q[0] - p[0]) * k, a[1] + (q[1] - p[1]) * k) for a, k in zip(fin, f)]
        deplaces += min(240.0, s)
    return l, deplaces


def _simplifier(l, tol=4.0):
    from releve_station import simplifier
    if len(l) > 3 and tuple(l[0]) == tuple(l[-1]):          # (contour fermé : deux moitiés, sinon il se réduit à un point)
        m = len(l) // 2
        return _simplifier(l[:m + 1], tol)[:-1] + _simplifier(l[m:], tol)
    return simplifier([tuple(q) for q in l], tol)


def _dans(q, anneau) -> bool:
    x, z, dedans = q[0], q[1], False
    for (x1, z1), (x2, z2) in zip(anneau, anneau[1:] + anneau[:1]):
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            dedans = not dedans
    return dedans


def geometrie(e: dict, repere) -> list:
    """Géométrie d'une voie en mètres, coupée aux points que la réponse ne donne pas."""
    out, cour = [], []
    for q in (e.get("geometry") or []) + [None]:
        if isinstance(q, dict) and "lat" in q:
            cour.append(repere.local(q["lat"], q["lon"]))
        else:
            if len(cour) > 1:
                out.append(cour)
            cour = []
    return out


def _sans_debut(l, m: float):
    """La ligne sans ses `m` premiers mètres."""
    for i in range(len(l) - 1):
        d = math.dist(l[i], l[i + 1])
        if d > m:
            return [tuple(a + (b - a) * m / d for a, b in zip(l[i], l[i + 1]))] + list(l[i + 1:])
        m -= d
    return l


def itineraires(osm: dict, ch: list, terrain: Terrain, repere, pistes: list, remontees: list, inclus=frozenset(),
                forces=frozenset(), exclus=frozenset(), recalages=(), fins=None,
                classiques=()) -> dict:
    """Cœur de l'étape, sans réseau. `pistes` : [nom, couleur, axe] déjà posées (couleur 5 ignorée) ; `remontees` :
    [[aval, amont], …] en mètres ; `inclus` : voies gardées comme itinéraires balisés (couleur 4, donc pas ici) ;
    `ch` : itinéraires de swisstopo. Rend {"traces": [[nom, 5, axe]…], "detail", "glaciers", "manques"}."""
    from releve_station import en_relation_piste, hors_service, itineraire, texte
    for p in pistes:
        if p[1] != HAUTE_MONTAGNE:
            axe = list(zip(p[2][::2], p[2][1::2]))
            terrain.couvrir(axe, 0.0)
            terrain.ajouter_lieux(axe, "piste")
    terrain.pistes = terrain.pris.copy()
    for a, b in remontees:
        for q in (a, b):
            terrain.ajouter_lieux([q, q], "remontée")
    voies, relations, glaciers = {}, [], []
    for e in osm.get("elements", []):
        tags = e.get("tags", {})
        if tags.get("tourism") in ("alpine_hut", "wilderness_hut"):
            c = e.get("center") or e
            if "lat" in c:
                q = repere.local(c["lat"], c["lon"])
                terrain.ajouter_lieux([q, q], "refuge")
        elif tags.get("natural") == "glacier":
            sources = [e] if e["type"] == "way" else [m for m in e.get("members", []) if m.get("role") != "inner"]
            for l, _ in enchainer([g for s in sources for g in geometrie(s, repere)], 5.0):
                l = _simplifier(l, 15.0)
                if len(l) > 3 and any(terrain.dedans(q, 0.0) for q in l):
                    glaciers.append([(round(x, 1), round(z, 1)) for x, z in l])
        elif e.get("type") == "relation":
            relations.append(e)
        elif e.get("type") == "way" and "piste:type" in tags:
            voies[e["id"]] = e
        elif e.get("type") == "way":
            for g in geometrie(e, repere):
                terrain.ajouter_lieux(g, "route")

    # --- groupes : un itinéraire = une relation, un nom, ou des voies anonymes qui se touchent ---------------------
    en_rel = en_relation_piste(osm)
    rando = {m["ref"] for r in relations if "skitour" in r["tags"].get("piste:type", "") for m in r.get("members", []) if m.get("type") == "way"}

    def surface(e) -> bool:                   # (contour d'un domaine, pas un tracé : « La Grave »)
        t, g = e["tags"], e.get("geometry") or [{}]
        return t.get("area") == "yes" or "landuse" in t or (g[0] == g[-1] and t.get("piste:type") == "downhill")

    def bonne(e):
        t = e["tags"]
        if e["id"] in exclus or texte(t.get("name") or t.get("piste:name") or "") in exclus or hors_service(t):
            return False
        if surface(e):
            return False
        if e["id"] in forces or "skitour" in t.get("piste:type", ""):
            return True
        return (t.get("piste:type") == "downhill" and t.get("piste:difficulty") == "freeride"
                and not t.get("piste:grooming", "").startswith(("classic", "mogul"))
                and not itineraire(t, e["id"], {k: v for k, v in en_rel.items() if k not in rando}, inclus))

    def recoller(lignes, trou, descente: bool):
        out = enchainer(lignes, trou)
        return [(d, c) for l, c in out for d in descentes(terrain, points(l))] if descente else out

    groupes, prises, coupees = [], set(), 0
    for r in relations:
        genre, nom = r["tags"].get("piste:type", ""), texte(r["tags"].get("name") or r["tags"].get("piste:name") or "", 80)
        if "skitour" not in genre and not (genre == "downhill" and r["tags"].get("piste:difficulty") == "freeride"
                                           and not r["tags"].get("ref") and not r["tags"].get("piste:ref")):
            continue
        if nom in exclus or r["id"] in exclus:
            continue
        nom = nom.split(":", 1)[1].strip() if nom.lower().startswith("skitour:") else nom
        lignes = [g for m in r.get("members", []) if m.get("type") == "way" and m["ref"] not in exclus for g in geometrie(m, repere)
                  if not surface(voies.get(m["ref"], {"tags": {"piste:type": genre}, "geometry": g}))]
        if lignes:
            groupes.append((nom, recoller(lignes, TROU_NOMME, genre == "downhill"), "OpenStreetMap, relation %d" % r["id"]))
            prises |= {m["ref"] for m in r.get("members", []) if m.get("type") == "way"}
    noms, anonymes = {}, []
    for e in voies.values():
        if e["id"] in prises or not bonne(e):
            continue
        nom = texte(e["tags"].get("name") or e["tags"].get("piste:name") or "", 80)
        if nom:
            noms.setdefault(nom, []).append(e)
        else:
            anonymes.append(e)
    for nom, es in noms.items():
        groupes.append((nom, recoller([g for e in es for g in geometrie(e, repere)], TROU_NOMME,
                                      all(e["tags"]["piste:type"] == "downhill" for e in es)),
                        "OpenStreetMap, voie(s) " + ", ".join(str(e["id"]) for e in es)))
    nommes = [(n, l, c, s) for n, ls, s in groupes for l, c in ls]
    nommes.sort(key=lambda q: -longueur(q[1]))
    gardes = {s for _, _, s in groupes if any(str(v) in s.replace(",", " ").split() for v in forces)}
    suisses = sorted(((n, [repere.local(*q) for q in l], 0.0, s) for n, l, s in ch if n not in exclus),
                     key=lambda q: (not q[0], -longueur(q[1])))
    sans_nom = sorted((("", l, c, "OpenStreetMap, voies sans nom " + ", ".join(
        str(e["id"]) for e in anonymes if any(math.dist(g[0], q) < 1.0 for g in geometrie(e, repere) for q in l)))
        for genre in (True, False) for l, c in recoller([g for e in anonymes if (e["tags"]["piste:type"] == "downhill") == genre
                                                         for g in geometrie(e, repere)], TROU_ANONYME, genre)), key=lambda q: -longueur(q[1]))

    # --- chaque tracé : emprise, parois, déjà couvert, raccords -------------------------------------------------------
    traces, detail, manques, neufs = [], [], [], 0.0
    for nom, ligne, comble, source in nommes + suisses + sans_nom:
        dedans = decouper_emprise(terrain, ligne)
        for partie, c0, c1 in dedans:
            coupe = c0 or c1
            if terrain.alt(partie[0]) < terrain.alt(partie[-1]):
                partie, c0, c1 = partie[::-1], c1, c0                  # (axe dans le sens de la descente)
            if c1:                                                     # (bas coupé au bord : dernier endroit d'où repartir)
                n = len(partie)
                while n > 1 and not (terrain.proche(partie[n - 1], RACCORD) or terrain.couvert(partie[n - 1])):
                    n -= 1
                partie = partie[:n]
            if coupe:
                coupees += 1
            mini = 60.0 if source in gardes else MINI
            if len(partie) < 2 or longueur(partie) < mini:
                if coupe:
                    manques.append([nom, source, "sort de l'emprise, rien à garder dedans"])
                continue
            for morceau, refait in ([(partie, 0.0)] if source in gardes else contourner(terrain, partie)):
                # parties neuves (le reste suit une piste ou un itinéraire déjà tracé), rattachées à l'ancien
                neuf, cour = [], []
                for i, q in enumerate(morceau):
                    if terrain.couvert(q):
                        if cour:
                            neuf.append(cour + [q])
                        cour = []
                    else:
                        if not cour and i:
                            cour = [morceau[i - 1]]
                        cour.append(q)
                if cour:
                    neuf.append(cour)
                inedit = sum(longueur(l) for l in neuf)
                if nom and (source in gardes or inedit >= max(MINI, 0.1 * longueur(morceau))):
                    # itinéraire nommé : complet, même là où il en suit un autre ; seuls ses bouts sur une piste sont ôtés
                    d, f = 0, len(morceau)
                    while source not in gardes and d < f - 2 and terrain.couvert(morceau[d + 1], terrain.pistes):
                        d += 1
                    while source not in gardes and f > d + 2 and terrain.couvert(morceau[f - 2], terrain.pistes):
                        f -= 1
                    neuf = [morceau[d:f]]
                for l in neuf:
                    if longueur(l) < mini:
                        continue
                    if terrain.alt(l[0]) < terrain.alt(l[-1]):
                        l = l[::-1]
                    if nom in (fins or {}):
                        n = min(range(len(l)), key=lambda k: math.dist(l[k], fins[nom][0]))
                        l = l[:n + 1] + fins[nom]
                    ajoute, bas = 0.0, l[-1]
                    p = terrain.proche(bas, RACCORD)
                    fin = "piste" if terrain.couvert(bas, terrain.pistes) else "itinéraire" if terrain.couvert(bas) else p[2] if p else ""
                    if not fin:
                        loin = terrain.proche(bas, DROIT)
                        if loin and abs(terrain.alt(bas) - terrain.alt(loin[1])) < 0.5 * loin[0] and not terrain.parois(points([bas, loin[1]], 10.0)):
                            l, ajoute, fin = l + [loin[1]], loin[0], loin[2]
                        else:
                            c = terrain.chemin(bas, lambda k, i: terrain.pris[k, i] or terrain.proche(
                                (terrain.x0 + i * terrain.pas, terrain.z0 + k * terrain.pas), 25.0) is not None, CHEMIN)
                            if c:
                                p = terrain.proche(c[-1], RACCORD)
                                l, ajoute, fin = l + c[1:], longueur(c), p[2] if p else "itinéraire"
                    l, recale = recaler(l, recalages)
                    ajoute += recale
                    glace = 0.0
                    boites = [(g, min(q[0] for q in g), max(q[0] for q in g), min(q[1] for q in g), max(q[1] for q in g)) for g in glaciers] \
                        if not detail else boites
                    for a, b in zip(l, l[1:]):
                        if any(x1 <= a[0] <= x2 and z1 <= a[1] <= z2 and _dans(a, g) for g, x1, x2, z1, z2 in boites):
                            glace += math.dist(a, b)
                    axe = _simplifier(l)
                    traces.append([nom, HAUTE_MONTAGNE, [round(v, 1) for q in axe for v in q]])
                    detail.append({"nom": nom, "source": source, "m": round(longueur(l)), "haut": round(terrain.alt(l[0])),
                                   "bas": round(terrain.alt(l[-1])), "fin": fin or "sans raccord", "coupe_emprise": coupe,
                                   "glacier_m": round(glace), "estime_m": round(comble + refait + ajoute)})
                    if not fin:
                        manques.append([nom, source, "bas sans raccord trouvé à moins de %d m" % CHEMIN])
                    neufs += inedit / len(neuf) + ajoute if nom else longueur(l)
                    terrain.couvrir(l, 50.0)
                    terrain.ajouter_lieux(l, "itinéraire")
    # --- classiques absentes des bases ouvertes : tracées d'après le relief et la carte, entièrement estimées -------------
    for c in classiques:
        if "trace" not in c and "impossible" not in c:
            raise SystemExit("« %s » sans tracé : lancer outils/classiques_haute_montagne.py" % c["nom"])
        if "trace" not in c:
            manques.append([c["nom"], "description publiée", c["impossible"]])
            continue
        ligne = [repere.local(*q) for q in c["trace"]]
        if c["passages"][0][0].startswith("arrivée "):
            ligne = _sans_debut(ligne, SORTIE_GARE)
        for l, _, coupe in decouper_emprise(terrain, ligne):
            if longueur(l) < 300.0:
                continue
            nom = c["nom"] + ESTIME
            traces.append([nom, HAUTE_MONTAGNE, [round(v, 1) for q in _simplifier(l, 3.0) for v in q]])
            m = longueur(l)
            detail.append({"nom": nom, "source": "Relief et carte (estimé)", "m": round(m), "haut": round(max(terrain.alt(q) for q in l)),
                           "bas": round(terrain.alt(l[-1])), "fin": c["passages"][-1][0], "coupe_emprise": coupe, "glacier_m": 0,
                           "estime_m": round(m), "depart": c["depart"], "essai": c.get("essai", ESSAI), "manque": c.get("manque", "")})
            neufs += m
    return {"traces": traces, "detail": detail, "glaciers": glaciers, "manques": manques,
            "bilan": {"cherche": True, "traces": len(traces), "km": round(neufs / 1000.0, 1),
                      "km_estimes": round(sum(min(d["estime_m"], d["m"]) for d in detail) / 1000.0, 1),
                      "nommes": sum(1 for d in detail if d["nom"]), "sur_glacier": sum(1 for d in detail if d["glacier_m"] > 100),
                      "glaciers": len(glaciers), "coupes_a_l_emprise": sum(1 for d in detail if d["coupe_emprise"]),
                      "sans_raccord": sum(1 for d in detail if d["fin"] == "sans raccord"),
                      "openstreetmap": sum(1 for d in detail if d["source"].startswith("Open")),
                      "swisstopo": sum(1 for d in detail if d["source"].startswith("swiss")),
                      "classiques_estimees": sum(1 for d in detail if d["source"].startswith("Relief")),
                      "resultat": "%d tracé%s" % (len(traces), "s" if len(traces) > 1 else "") if traces else "cherché, rien trouvé"}}


def principaux(detail: list) -> list:
    """Noms des itinéraires montrés d'office sur la carte : les plus grands dénivelés, ceux qu'OpenStreetMap nomme d'abord
    (la couche suisse nomme chaque variante). Vide si la station en a assez peu pour tout montrer."""
    if len(detail) <= PRINCIPAUX:
        return []
    note = {}
    for d in detail:
        if d["nom"] and not d["nom"].endswith(ESTIME):
            note[d["nom"]] = max(note.get(d["nom"], 0), d["haut"] - d["bas"] + (1500 if d["source"].startswith("Open") else 0))
    return sorted(note, key=lambda n: (-note[n], n))[:PRINCIPAUX] + sorted({d["nom"] for d in detail if d["nom"].endswith(ESTIME)})


def controler(releve: Path) -> dict:
    """Refuse un relevé dont l'étape haute montagne n'a pas été faite ; zéro tracé n'est admis que si le bilan dit
    « cherché, rien trouvé »."""
    f = Path(releve) / "haute_montagne.bilan"
    if not f.is_file():
        raise SystemExit("%s : étape haute montagne pas faite (outils/haute_montagne.py %s)" % (releve, releve))
    b = json.loads(f.read_text(encoding="utf-8")).get("bilan", {})
    if b.get("cherche") is not True or (not b.get("traces") and b.get("resultat") != "cherché, rien trouvé"):
        raise SystemExit("%s : bilan de haute montagne incomplet" % releve)
    return b


def poser(releve: Path, osm: dict, ch: list, terrain: Terrain, repere, pistes: list, remontees: list, complement: dict,
          sortie_pistes: Path = None, station: str = "") -> dict:
    """Calcule et écrit. Par défaut les tracés vont dans moteur/pistes.json, à la place des anciens de couleur 5."""
    voulus = lambda c: frozenset(v for v in complement.get(c, []) if isinstance(v, (int, str)))    # noqa: E731
    r = itineraires(osm, ch, terrain, repere, pistes, remontees, voulus("itineraires_inclus"), voulus("haute_montagne"),
                    voulus("haute_montagne_exclus"),
                    [[repere.local(*a) for a in place] for place in complement.get("haute_montagne_recalages", [])],
                    {n: [repere.local(*a) for a in f["points"]] for n, f in complement.get("haute_montagne_fins", {}).items()},
                    json.loads(CLASSIQUES.read_text(encoding="utf-8")).get(station, []) if CLASSIQUES.is_file() else [])
    moteur = (sortie_pistes or releve / "moteur" / "pistes.json").parent
    moteur.mkdir(parents=True, exist_ok=True)
    releve.mkdir(parents=True, exist_ok=True)
    toutes = [p for p in pistes if p[1] != HAUTE_MONTAGNE] + r["traces"] if sortie_pistes is None else r["traces"]
    toutes.sort(key=lambda q: (q[0] == "", q[0], q[1]))
    ecrire = lambda f, d: f.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")   # noqa: E731
    if toutes:
        ecrire(sortie_pistes or moteur / "pistes.json", toutes)
    g = moteur / "glaciers.json"
    g.unlink(missing_ok=True)
    if r["glaciers"]:
        ecrire(g, [[v for q in l for v in q] for l in r["glaciers"]])
    p = moteur / "itineraires_principaux.json"
    p.unlink(missing_ok=True)
    if principaux(r["detail"]):
        ecrire(p, principaux(r["detail"]))
    r["bilan"]["date"] = time.strftime("%Y-%m-%d")
    (releve / "haute_montagne.bilan").write_text(json.dumps({k: r[k] for k in ("bilan", "manques", "detail")}, ensure_ascii=False, indent=1),
                                                 encoding="utf-8")
    return r["bilan"]


def interroger(boite: str) -> dict:
    from releve_station import OVERPASS, chercher
    for essai in range(8):
        try:
            d = json.loads(chercher(OVERPASS[essai % len(OVERPASS)], urllib.parse.urlencode({"data": requete(boite)}).encode(), 200))
            if d.get("remark"):
                raise ValueError(d["remark"])
            return d
        except (OSError, ValueError) as e:
            print("haute montagne : essai %d manqué (%s)" % (essai + 1, e), file=sys.stderr)
            time.sleep(10 + 10 * essai)
    raise SystemExit("haute montagne : aucun service n'a répondu")


def noter(station: str, bilan: dict, f: Path = Path(__file__).resolve().parent / "haute_montagne_bilans.json"):
    """Bilan court de la station dans le dépôt : tests/test_haute_montagne.py refuse une station sans lui."""
    tout = json.loads(f.read_text(encoding="utf-8")) if f.is_file() else {}
    tout[station] = bilan
    f.write_text("{\n" + ",\n".join(" %s: %s" % (json.dumps(k), json.dumps(tout[k], ensure_ascii=False)) for k in sorted(tout)) + "\n}\n",
                 encoding="utf-8")


def _variant(r: bytes, p: int = 0):
    """Tableau de Godot (listes, textes, nombres) : (valeur, position suivante)."""
    t = struct.unpack_from("<I", r, p)[0]
    genre, long_ = t & 0xFFFF, t >> 16 & 1
    p += 4
    if genre == 28:
        n, out = struct.unpack_from("<I", r, p)[0] & 0x7FFFFFFF, []
        p += 4
        for _ in range(n):
            v, p = _variant(r, p)
            out.append(v)
        return out, p
    if genre == 4:
        n = struct.unpack_from("<I", r, p)[0]
        return r[p + 4:p + 4 + n].decode(), p + 4 + (n + 3) // 4 * 4
    if genre in (2, 3):
        return struct.unpack_from("<" + {(2, 0): "i", (2, 1): "q", (3, 0): "f", (3, 1): "d"}[genre, long_], r, p)[0], p + 4 + 4 * long_
    raise SystemExit("pistes.bin : type %d inattendu" % genre)


def station_du_moteur(moteur: Path):
    """La station rangée dans le moteur lui-même (Tignes), sans relevé : relief en image, pistes en binaire."""
    import zstandard
    from PIL import Image
    tables = json.loads((moteur / "data" / "station" / "domaine.json").read_text(encoding="utf-8"))["tables"]
    r, lieu = tables["RELIEF"], tables["LIEU"]
    im = np.asarray(Image.open(moteur / "textures" / "relief_hauteurs.png").convert("RGB"), np.float32)
    h = r["h_base"] + (256.0 * im[..., 0] + im[..., 1]) * r["h_echelle"]
    pas = (r["x_est"] - r["x_ouest"]) / (r["nx"] - 1)
    brut = (moteur / "data" / "station" / "pistes.bin").read_bytes()
    pistes = _variant(zstandard.ZstdDecompressor().decompress(brut[4:], max_output_size=1 << 26))[0]
    return h, r["x_ouest"], r["z_nord"], pas, (lieu["latitude"], lieu["longitude"]), [p for p in pistes if len(p[2]) >= 4]


def main() -> int:
    from releve_station import Repere
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve", type=Path, help="relevé, ou dossier « moteur » pour la station qui y est rangée (Tignes)")
    p.add_argument("--id", default="tignes-val-disere", help="nom de la station du dossier « moteur »")
    p.add_argument("--essai", action="store_true", help="ne met pas à jour outils/haute_montagne_bilans.json")
    p.add_argument("--complement", type=Path)
    p.add_argument("--osm", type=Path, help="réponse déjà enregistrée, au lieu d'interroger le service")
    p.add_argument("--garder-osm", type=Path)
    p.add_argument("--suisse", type=Path, default=Path(__file__).resolve().parent.parent / "target" / "suisse_ski")
    a = p.parse_args()
    if (a.releve / "project.godot").is_file():
        h, x0, z0, pas, lieu, pistes = station_du_moteur(a.releve)
        repere = Repere(*lieu)
        nord, ouest = repere.geo(x0, z0)
        sud, est = repere.geo(x0 + (h.shape[1] - 1) * pas, z0 + (h.shape[0] - 1) * pas)
        osm = json.loads(a.osm.read_bytes()) if a.osm else interroger("%f,%f,%f,%f" % (sud, ouest, nord, est))
        f_c = Path(__file__).resolve().parent / "complements" / (a.id + ".json")
        plus = a.releve / "data" / "station" / "pistes_plus.json"
        b = poser(a.releve.resolve().parent / "target" / "haute_montagne_moteur", osm, suisse(a.suisse, (sud, ouest, nord, est)),
                  Terrain(h, x0, z0, pas), repere, pistes, [],
                  json.loads(f_c.read_text(encoding="utf-8")) if f_c.is_file() else {}, plus, a.id)
        if not a.essai:
            noter(a.id, b)
        print(a.id, json.dumps(b, ensure_ascii=False))
        return 0
    station = json.loads((a.releve / "station.json").read_text(encoding="utf-8"))
    g = json.loads((a.releve / "relief.grille").read_text(encoding="utf-8"))
    nx, nz = g.get("nx", g.get("noeuds")), g.get("nz", g.get("noeuds"))
    relief = np.fromfile(a.releve / "relief.f32", "<f4").reshape(nz, nx)
    repere = Repere(station["origine"]["lat"], station["origine"]["lon"])
    nord, ouest = repere.geo(g["x0"], g["z0"])
    sud, est = repere.geo(g["x0"] + (nx - 1) * g["pas"], g["z0"] + (nz - 1) * g["pas"])
    osm = json.loads(a.osm.read_bytes()) if a.osm else interroger("%f,%f,%f,%f" % (sud, ouest, nord, est))
    if a.garder_osm:
        a.garder_osm.write_text(json.dumps(osm), encoding="utf-8")
    f_c = a.complement or Path(__file__).resolve().parent / "complements" / (station["id"] + ".json")
    complement = json.loads(f_c.read_text(encoding="utf-8")) if f_c.is_file() else {}
    pistes = json.loads((a.releve / "moteur" / "pistes.json").read_text(encoding="utf-8")) if (a.releve / "moteur" / "pistes.json").is_file() else []
    remontees = []
    for f in sorted(a.releve.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if isinstance(d, dict) and d.get("aval") and d.get("amont"):
            remontees.append([repere.local(*d["aval"]), repere.local(*d["amont"])])
    b = poser(a.releve, osm, suisse(a.suisse, (sud, ouest, nord, est)), Terrain(relief, g["x0"], g["z0"], g["pas"]), repere,
              pistes, remontees, complement, station=station["id"])
    if b["swisstopo"]:
        s = "© swisstopo — itinéraires à ski"
        if not any(c.get("source") == s for c in station["credits"]):
            station["credits"].append({"source": s, "licence": "Données ouvertes de swisstopo, source à citer"})
            (a.releve / "station.json").write_text(json.dumps(station, ensure_ascii=False, indent=1), encoding="utf-8")
    if not a.essai:
        noter(station["id"], b)
    print(station["id"], json.dumps(b, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
