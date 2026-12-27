#!/usr/bin/env python3
"""Relève une station depuis des données libres et écrit le dossier que lit `cimes importer`.

  releve_station.py --id ma-station --nom "Ma station" --pays FR --emprise SUD,OUEST,NORD,EST DOSSIER

Sources (créditées dans la station) :
  - remontées : OpenStreetMap (ODbL), par l'interface Overpass ;
  - relief : RGE ALTI de l'IGN (Licence Ouverte) en France, sinon les tuiles « terrarium »
    (mélange de modèles libres, ~30 m), au choix par --relief.

Écrit dans DOSSIER : station.json (descripteur), un fichier JSON par remontée, relief.f32, et
affiche la commande `cimes importer` à lancer. Tout ce qui n'est pas dans les sources est posé
par défaut et marqué ESTIMÉ dans `estime` (vitesse, espacement, voie, câble, pylônes).

Ce script est le seul du projet qui parle au réseau : l'outil `cimes` et le jeu ne font que lire
ce qu'il a écrit. Les réponses du réseau sont bornées en taille et contrôlées avant d'être écrites.
"""
import argparse
import io
import json
import math
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import haute_montagne  # noqa: E402 — voisins de ce fichier
import portees  # noqa: E402

M_PAR_DEGRE = 111_320.0
AGENT = "cimes-releve/0.1"
OVERPASS = ("https://overpass.openstreetmap.fr/api/interpreter", "https://overpass-api.de/api/interpreter",
            "https://overpass.kumi.systems/api/interpreter")
IGN = "https://data.geopf.fr/wms-r"
TERRARIUM = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"
REPONSE_MAX = 64 << 20
COTE_MAX_M = 40_000.0

# genre OpenStreetMap → (famille du cœur, préfixe de clé, places, vitesse m/s, espacement m, voie m, câble mm)
GENRES = {
    "chair_lift": ("telesiege_fixe", "tsf", 4, 2.3, 36.0, 6.0, 40.0),
    "gondola": ("telecabine", "tcd", 10, 6.0, 60.0, 6.0, 50.0),
    "mixed_lift": ("telesiege_debrayable", "tsd", 6, 5.0, 36.0, 6.0, 46.0),
    "cable_car": ("telepherique", "tph", 60, 10.0, 2000.0, 8.0, 50.0),
    "drag_lift": ("teleski", "tk", 1, 3.0, 18.0, 3.0, 18.0),
    "platter": ("teleski", "tk", 1, 3.0, 18.0, 3.0, 18.0),
    "j-bar": ("teleski", "tk", 1, 3.0, 18.0, 3.0, 18.0),
    "t-bar": ("teleski", "tk", 2, 3.0, 18.0, 3.0, 18.0),
    "rope_tow": ("teleski", "tk", 1, 2.0, 18.0, 3.0, 18.0),
    "magic_carpet": ("tapis", "tapis", 1, 0.7, 2.0, 0.0, 18.0),
    "funicular": ("funiculaire", "funi", 200, 8.0, 2000.0, 1.4, 40.0),
}
TYPES = {"telesiege_fixe": "télésiège fixe", "telesiege_debrayable": "télésiège débrayable",
         "telecabine": "télécabine", "telepherique": "téléphérique", "trois_s": "téléporté tricâble (3S)", "teleski": "téléski", "tapis": "tapis roulant",
         "funiculaire": "funiculaire"}


def chercher(url: str, donnees: bytes | None = None, delai: float = 120.0) -> bytes:
    """Réponse d'une adresse en https, bornée en taille."""
    if not url.startswith("https://"):
        raise SystemExit("adresse refusée (https exigé) : " + url)
    with urllib.request.urlopen(urllib.request.Request(url, data=donnees, headers={"User-Agent": AGENT}), timeout=delai) as r:
        corps = r.read(REPONSE_MAX + 1)
    if len(corps) > REPONSE_MAX:
        raise SystemExit("réponse trop grosse : " + url.split("?")[0])
    return corps


def texte(v, maxi: int = 120) -> str:
    return "".join(c for c in str(v or "") if c.isprintable())[:maxi]


def cle_de(nom: str) -> str:
    plat = unicodedata.normalize("NFKD", nom).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "_", plat).strip("_")[:40]


def nombre(v, mini: float, maxi: float):
    try:
        t = str(v).replace(",", ".").split()[0]
        x = float(t.split(":")[0]) + float(t.split(":")[1]) / 60.0 if t.count(":") == 1 else float(t)   # (« 6:40 »)
    except (ValueError, IndexError):
        return None
    return x if math.isfinite(x) and mini <= x <= maxi else None


class Repere:
    """Plan tangent local du cœur : x vers l'est, z vers le sud, en mètres."""

    def __init__(self, lat: float, lon: float):
        self.lat, self.lon = lat, lon
        self.m_lon = M_PAR_DEGRE * math.cos(math.radians(lat))

    def local(self, lat, lon):
        return (lon - self.lon) * self.m_lon, -(lat - self.lat) * M_PAR_DEGRE

    def geo(self, x, z):
        return self.lat - z / M_PAR_DEGRE, self.lon + x / self.m_lon


def relief_ign(sud, ouest, nord, est, pas_deg_lat, pas_deg_lon) -> np.ndarray:
    """Hauteurs (rangées du nord au sud) sur une grille régulière en degrés, par morceaux."""
    n_lat = int(math.ceil((nord - sud) / pas_deg_lat)) + 1
    n_lon = int(math.ceil((est - ouest) / pas_deg_lon)) + 1
    h = np.empty((n_lat, n_lon), dtype=np.float32)
    bloc = 1024
    for k0 in range(0, n_lat, bloc):
        for i0 in range(0, n_lon, bloc):
            nk, ni = min(bloc, n_lat - k0), min(bloc, n_lon - i0)
            # (le service rend la valeur au centre de chaque case : la case est centrée sur le nœud)
            haut = nord - (k0 - 0.5) * pas_deg_lat
            gauche = ouest + (i0 - 0.5) * pas_deg_lon
            requete = urllib.parse.urlencode({
                "SERVICE": "WMS", "VERSION": "1.3.0", "REQUEST": "GetMap", "STYLES": "", "CRS": "EPSG:4326",
                "LAYERS": "ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES", "FORMAT": "image/x-bil;bits=32",
                "BBOX": "%.9f,%.9f,%.9f,%.9f" % (haut - nk * pas_deg_lat, gauche, haut, gauche + ni * pas_deg_lon),
                "WIDTH": ni, "HEIGHT": nk})
            brut = chercher(IGN + "?" + requete)
            if len(brut) != nk * ni * 4:
                raise SystemExit("relief IGN : réponse inattendue (%d octets, %d attendus)" % (len(brut), nk * ni * 4))
            h[k0:k0 + nk, i0:i0 + ni] = np.frombuffer(brut, dtype="<f4").reshape(nk, ni)
    return h


def recaler_sur_hd(relief: np.ndarray, tuiles: Path, portee_m: float = 500.0):
    """Le relief à 25 m recalé sur le relevé au mètre d'un pack haute définition (tuiles de 2000 nœuds au pas de 1 m,
    celles de outils/pack_hd_station.py). Les tuiles libres s'écartent de plusieurs dizaines de mètres en haute
    montagne : remontées et pistes posées dessus ne tomberaient pas sur le sol du pack. Chaque nœud couvert prend la
    médiane des altitudes au mètre autour de lui (un retour parasite du LiDAR n'y pèse pas) ; au-delà de la
    couverture, la correction du bord s'éteint sur PORTEE_M, sans marche. Rend le relief et le bilan."""
    from scipy import ndimage
    nz, nx = relief.shape
    ni, nj, t, k = (nz - 1) * 25 + 1, (nx - 1) * 25 + 1, 2000, 25
    decalages = (-10, -5, 0, 5, 10)
    piles = np.full((len(decalages) ** 2, nz, nx), np.nan, "f4")
    for ti in range(0, ni, t):
        for tj in range(0, nj, t):
            f = tuiles / ("%05d_%05d.bin" % (ti, tj))
            if not f.exists():
                continue
            h, w = min(t, ni - ti), min(t, nj - tj)
            tuile = np.fromfile(f, "<f4").reshape(h, w)
            tuile = np.where((tuile > -500.0) & (tuile < 9000.0), tuile, np.nan)
            for n, (oi, oj) in enumerate((oi, oj) for oi in decalages for oj in decalages):
                r0, c0 = (oi - ti) % k, (oj - tj) % k
                bloc = tuile[r0::k, c0::k]
                i0, j0 = (ti + r0 - oi) // k, (tj + c0 - oj) // k
                bloc = bloc[: nz - i0, : nx - j0]
                piles[n, i0:i0 + bloc.shape[0], j0:j0 + bloc.shape[1]] = bloc
    with np.errstate(all="ignore"):
        import warnings
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            hd = np.nanmedian(piles, axis=0)
    del piles
    couvert = np.isfinite(hd)
    if not couvert.any():
        raise SystemExit("--relief-hd : aucune tuile de relief au mètre dans %s" % tuiles)
    ecart = np.where(couvert, hd - relief, 0.0)
    distance, (pi, pj) = ndimage.distance_transform_edt(~couvert, return_indices=True)
    correction = ecart[pi, pj] * np.exp(-distance * 25.0 / portee_m)
    bilan = {"couvert_pct": round(100.0 * float(couvert.mean()), 1),
             "ecart_type_m": round(float(ecart[couvert].std()), 1), "ecart_maxi_m": round(float(np.abs(ecart[couvert]).max()), 1)}
    return (relief + correction).astype("<f4"), bilan


def relief_terrarium(sud, ouest, nord, est, pas_deg_lat, pas_deg_lon, z: int = 13, tuiles_max: int = 400) -> np.ndarray:
    from PIL import Image
    n = 2 ** z

    def tuile(lat, lon):
        y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
        return (lon + 180.0) / 360.0 * n, y

    x0, y0 = (int(v) for v in tuile(nord, ouest))
    x1, y1 = (int(v) for v in tuile(sud, est))
    if (x1 - x0 + 1) * (y1 - y0 + 1) > tuiles_max:
        raise SystemExit("emprise trop grande pour le relief en tuiles")
    mosaique = np.empty(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), dtype=np.float32)
    for ty in range(y0, y1 + 1):
        for tx in range(x0, x1 + 1):
            rvb = np.asarray(Image.open(io.BytesIO(chercher(TERRARIUM.format(z=z, x=tx, y=ty)))).convert("RGB"), dtype=np.float32)
            if rvb.shape != (256, 256, 3):
                raise SystemExit("tuile de relief inattendue")
            mosaique[(ty - y0) * 256:(ty - y0 + 1) * 256, (tx - x0) * 256:(tx - x0 + 1) * 256] = \
                rvb[:, :, 0] * 256.0 + rvb[:, :, 1] + rvb[:, :, 2] / 256.0 - 32768.0
    lats = nord - np.arange(int(math.ceil((nord - sud) / pas_deg_lat)) + 1) * pas_deg_lat
    lons = ouest + np.arange(int(math.ceil((est - ouest) / pas_deg_lon)) + 1) * pas_deg_lon
    py = ((1 - np.arcsinh(np.tan(np.radians(lats))) / math.pi) / 2 * n - y0) * 256.0 - 0.5
    px = ((lons + 180.0) / 360.0 * n - x0) * 256.0 - 0.5
    return bilineaire(mosaique, px[None, :].repeat(len(py), 0), py[:, None].repeat(len(px), 1))


def bilineaire(grille: np.ndarray, fx: np.ndarray, fy: np.ndarray) -> np.ndarray:
    fx = np.clip(fx, 0.0, grille.shape[1] - 1.001)
    fy = np.clip(fy, 0.0, grille.shape[0] - 1.001)
    i, k = fx.astype(np.int64), fy.astype(np.int64)
    u, v = (fx - i).astype(np.float32), (fy - k).astype(np.float32)
    return (grille[k, i] * (1 - u) * (1 - v) + grille[k, i + 1] * u * (1 - v)
            + grille[k + 1, i] * (1 - u) * v + grille[k + 1, i + 1] * u * v)


LARGEUR_PISTE = 30.0        # m, largeur damée d'une piste donnée par son axe (OpenStreetMap ne donne que l'axe)
COULEURS = {"novice": 0, "easy": 1, "intermediate": 2, "advanced": 3, "expert": 3}
# Itinéraire : descente balisée et sécurisée mais non damée (piste:difficulty=freeride portant un numéro ou membre
# d'une relation route=piste) — Stockhorn, Triftji, Grieschumme à Zermatt. Couleur 4 dans pistes.json. Un nom seul ne
# suffit pas : à Chamonix, les voies freeride nommées sont la Vallée Blanche, les couloirs, l'arête de l'Aiguille du
# Midi (haute montagne, ni balisée ni sécurisée : couleur 5 par la clé « haute_montagne » du complément).
ITINERAIRE = 4
# Haute montagne : descente ni balisée ni sécurisée ni damée (Vallée Blanche, couloirs de l'Aiguille du Midi), couleur 5.
# Seulement par la clé « haute_montagne » du complément : la carte ne la distingue pas du hors-piste.
HAUTE_MONTAGNE = 5
MASQUE_MAX = 4096


def simplifier(pts, tol):
    """Douglas-Peucker, sans récursion."""
    if len(pts) < 3:
        return pts
    garder = [False] * len(pts)
    garder[0] = garder[-1] = True
    pile = [(0, len(pts) - 1)]
    while pile:
        i, j = pile.pop()
        a, b = pts[i], pts[j]
        dx, dz = b[0] - a[0], b[1] - a[1]
        long = math.hypot(dx, dz) or 1e-9
        dmax, imax = 0.0, -1
        for k in range(i + 1, j):
            d = abs(dz * (pts[k][0] - a[0]) - dx * (pts[k][1] - a[1])) / long
            if d > dmax:
                dmax, imax = d, k
        if dmax > tol:
            garder[imax] = True
            pile += [(i, imax), (imax, j)]
    return [q for q, g in zip(pts, garder) if g]


def en_relation_piste(osm: dict) -> dict:
    """Voies membres d'une relation route=piste de la réponse → nom de la relation (un itinéraire balisé peut n'être
    nommé que là)."""
    return {m.get("ref"): texte(e.get("tags", {}).get("name") or e.get("tags", {}).get("piste:name") or "", 80)
            for e in osm.get("elements", []) if e.get("type") == "relation" and e.get("tags", {}).get("route") == "piste"
            for m in e.get("members", []) if m.get("type") == "way"}


def hors_service(tags: dict) -> bool:
    """Voie abandonnée ou désaffectée (aussi « piste:abandoned » : Gazelle aux Portes du Soleil)."""
    return any(tags.get(c) in ("yes", "disused", "abandoned")
               for c in ("disused", "abandoned", "piste:disused", "piste:abandoned"))


def itineraire(tags: dict, voie: int, en_relation: dict, inclus=frozenset()) -> bool:
    """Voie « freeride » non damée que l'on garde comme itinéraire : balisée (numéro de la carte de la station, ou
    membre d'une relation de piste) ou incluse à la main (« itineraires_inclus » du complément), et toujours en
    service. Sans aucun de ces signes, c'est du hors-piste : écartée, même nommée. Abandonnée ou désaffectée :
    écartée, même incluse."""
    if tags.get("piste:difficulty") != "freeride" or tags.get("piste:grooming", "").startswith(("classic", "mogul")):
        return False
    if hors_service(tags):
        return False
    return any(texte(tags.get(c)) for c in ("ref", "piste:ref")) or voie in en_relation or voie in inclus


def voies_du_complement(chemin) -> dict:
    """Voies OpenStreetMap classées à la main dans le complément de la station : « itineraires_inclus » (gardées
    comme itinéraires malgré la règle) et « haute_montagne » (couleur 5), listes d'identifiants de voie, chacun
    justifié dans « sources » où il doit figurer. Fichier ou clé absents : aucune."""
    voies = {"itineraires_inclus": frozenset(), "haute_montagne": frozenset()}
    if not chemin or not Path(chemin).is_file():
        return voies
    try:
        complement = json.loads(Path(chemin).read_text(encoding="utf-8"))
    except ValueError as e:
        raise SystemExit("complément illisible : %s (%s)" % (chemin, e))
    if not isinstance(complement, dict):
        return voies
    sources = complement.get("sources", "")
    for cle in voies:
        liste = complement.get(cle, [])
        if not isinstance(liste, list) or not all(isinstance(v, int) and not isinstance(v, bool) and v > 0 for v in liste):
            raise SystemExit("%s : liste d'identifiants de voie OpenStreetMap (entiers positifs) attendue" % cle)
        sans_source = [v for v in liste if not isinstance(sources, str) or not re.search(r"(?<!\d)%d(?!\d)" % v, sources)]
        if sans_source:
            raise SystemExit("%s : voie(s) %s sans source (identifiant absent de « sources »)"
                             % (cle, ", ".join(map(str, sans_source))))
        voies[cle] = frozenset(liste)
    deux = voies["itineraires_inclus"] & voies["haute_montagne"]
    if deux:
        raise SystemExit("voie(s) %s à la fois dans itineraires_inclus et haute_montagne" % ", ".join(map(str, sorted(deux))))
    return voies


def annexes_moteur(osm: dict, repere: "Repere", dossier: Path, x0: float, z0: float, cote_x: float, cote_z: float,
                   inclus=frozenset(), haute_montagne=frozenset()) -> dict:
    """Fichiers que le moteur 3D lit en plus du relief et des lignes, dans ses formats : pistes (tracés et neige
    damée) et bâtiments. Tout vient de la carte ; rien n'est écrit pour ce qu'elle ne porte pas."""
    from PIL import Image, ImageDraw, ImageFilter
    dossier.mkdir(parents=True, exist_ok=True)
    # (seulement ce que cette étape écrit : le dossier reçoit aussi le sol à 5 m et le décor du pack haute définition)
    for nom in ("pistes.json", "pistes_masque.png", "bati.bin"):
        (dossier / nom).unlink(missing_ok=True)
    px_m = min(0.25, MASQUE_MAX / max(cote_x, cote_z))          # 4 m par pixel, moins fin sur un grand domaine
    larg_px, haut_px = max(64, round(cote_x * px_m)), max(64, round(cote_z * px_m))

    def pix(q):
        return (q[0] - x0) * px_m, (q[1] - z0) * px_m

    masque = Image.new("L", (larg_px, haut_px), 0)
    dessin = ImageDraw.Draw(masque)
    pistes, surfaces, batiments, itineraires, hautes = [], 0, bytearray(), 0, 0
    en_relation = en_relation_piste(osm)
    for e in osm.get("elements", []):
        tags = e.get("tags", {})
        if e.get("type") != "way":
            continue
        # (hors-piste écarté ; mais une voie damée notée « freeride » est une piste : le milieu du Point de Vue aux
        #  Grands Montets l'est sur la carte, la piste s'interrompait ; et une voie freeride balisée est un itinéraire)
        haute = tags.get("piste:type") == "downhill" and e.get("id") in haute_montagne and not hors_service(tags)
        balise = haute or (tags.get("piste:type") == "downhill" and itineraire(tags, e.get("id"), en_relation, inclus))
        if tags.get("piste:type") == "downhill" and (balise or tags.get("piste:difficulty") != "freeride"
                                                     or tags.get("piste:grooming", "").startswith(("classic", "mogul"))):
            pts = [repere.local(q["lat"], q["lon"]) for q in e.get("geometry", []) if isinstance(q, dict) and "lat" in q]
            pts = [q for q in pts if abs(q[0]) < 60_000 and abs(q[1]) < 60_000]
            if len(pts) < 2:
                continue
            axe = simplifier(pts, 4.0)
            if balise:
                # (non damé : tracé seul, pas de neige damée dans le masque ; une surface n'a pas d'axe, écartée)
                nv = e.get("nodes") or [0, 1]
                if not (len(nv) > 2 and nv[0] == nv[-1] and tags.get("area") == "yes"):
                    pistes.append([texte(tags.get("name") or tags.get("piste:name") or en_relation.get(e.get("id")) or "", 80),
                                   HAUTE_MONTAGNE if haute else ITINERAIRE, [round(v, 1) for q in axe for v in q]])
                    hautes += haute
                    itineraires += not haute
                continue
            noeuds_voie = e.get("nodes", [])
            if len(noeuds_voie) > 2 and noeuds_voie[0] == noeuds_voie[-1] and tags.get("area") == "yes":
                dessin.polygon([pix(q) for q in pts], fill=255)
                surfaces += 1
                continue
            largeur = max(2, int(round(LARGEUR_PISTE * px_m)))
            dessin.line([pix(q) for q in pts], fill=255, width=largeur, joint="curve")
            for q in (pts[0], pts[-1]):
                u, v = pix(q)
                dessin.ellipse((u - largeur / 2, v - largeur / 2, u + largeur / 2, v + largeur / 2), fill=255)
            pistes.append([texte(tags.get("name") or tags.get("piste:name") or "", 80), COULEURS.get(tags.get("piste:difficulty"), -1),
                           [round(v, 1) for q in axe for v in q]])
        elif "building" in tags and isinstance(e.get("bounds"), dict):
            b = e["bounds"]
            try:
                (xa, za), (xb, zb) = repere.local(b["maxlat"], b["minlon"]), repere.local(b["minlat"], b["maxlon"])
            except (KeyError, TypeError):
                continue
            x, z = (xa + xb) / 2, (za + zb) / 2
            if abs(x - x0 - cote_x / 2) < cote_x / 2 and abs(z - z0 - cote_z / 2) < cote_z / 2 and len(batiments) < 6 * 200_000:
                batiments += int(round(x)).to_bytes(2, "little", signed=True) + int(round(z)).to_bytes(2, "little", signed=True) \
                    + (2 if (xb - xa) * (zb - za) > 400.0 else 1).to_bytes(2, "little", signed=True)
    bilan = {"pistes": len(pistes), "itineraires": itineraires, "haute_montagne": hautes, "surfaces_damees": surfaces, "batiments": len(batiments) // 6}
    if pistes or surfaces:
        pistes.sort(key=lambda q: (q[0] == "", q[0], q[1]))
        (dossier / "pistes.json").write_text(json.dumps(pistes, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        masque.filter(ImageFilter.GaussianBlur(1.2)).save(dossier / "pistes_masque.png", optimize=True)
    if batiments:
        (dossier / "bati.bin").write_bytes(bytes(batiments))
    return bilan


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("dossier")
    p.add_argument("--id", required=True, help="identifiant : minuscules, chiffres et tirets")
    p.add_argument("--nom", required=True)
    p.add_argument("--nom-en", default="")
    p.add_argument("--pays", required=True, help="code à deux lettres")
    p.add_argument("--emprise", required=True, help="SUD,OUEST,NORD,EST en degrés : là où sont les remontées")
    p.add_argument("--marge", type=float, default=600.0, help="relief gardé autour de l'emprise (m)")
    p.add_argument("--pas", type=float, default=25.0, help="maille du relief (m)")
    p.add_argument("--relief", choices=["ign", "terrarium"], default="")
    p.add_argument("--relief-hd", default="", metavar="DOSSIER",
                   help="dossier d'un pack haute définition déjà téléchargé (DOSSIER/mnt) : le relief à 25 m y est recalé")
    p.add_argument("--osm", default="", help="réponse Overpass déjà enregistrée (JSON), au lieu d'interroger le service")
    p.add_argument("--garder-osm", default="", help="enregistre la réponse du service dans ce fichier")
    p.add_argument("--osm-haute-montagne", default="", help="réponse de l'étape haute montagne déjà enregistrée (sinon --osm sert aussi)")
    p.add_argument("--fuseau", default="Europe/Paris")
    p.add_argument("--nommer", action="append", default=[], metavar="VOIE=NOM",
                   help="nom d'une remontée que la carte ne nomme pas (numéro de voie OpenStreetMap)")
    p.add_argument("--version", default="2026.12.1")
    p.add_argument("--complement", default="", metavar="STATION.json",
                   help="complément de la station (clés « itineraires_inclus », « haute_montagne ») ; défaut : outils/complements/<id>.json s'il existe")
    a = p.parse_args()
    a.noms = dict(v.split("=", 1) for v in a.nommer if "=" in v)
    if not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", a.id) or len(a.id) > 48:
        raise SystemExit("--id : minuscules, chiffres et tirets")
    try:
        sud, ouest, nord, est = (float(v) for v in a.emprise.split(","))
    except ValueError:
        raise SystemExit("--emprise : SUD,OUEST,NORD,EST")
    if not (-85 < sud < nord < 85 and -180 <= ouest < est <= 180):
        raise SystemExit("--emprise : bornes incohérentes")
    repere = Repere((sud + nord) / 2, (ouest + est) / 2)
    cote_x, cote_z = (est - ouest) * repere.m_lon + 2 * a.marge, (nord - sud) * M_PAR_DEGRE + 2 * a.marge
    if max(cote_x, cote_z) > COTE_MAX_M or not 5.0 <= a.pas <= 100.0:
        raise SystemExit("emprise de plus de 40 km de côté, ou maille hors de 5 à 100 m")
    source = a.relief or ("ign" if a.pays.upper() == "FR" else "terrarium")
    dossier = Path(a.dossier)
    dossier.mkdir(parents=True, exist_ok=True)

    # --- relief : grille en mètres aux dimensions de l'emprise, calée sur le coin nord-ouest ---------------------
    nx, nz = int(math.ceil(cote_x / a.pas)) + 1, int(math.ceil(cote_z / a.pas)) + 1
    x0, z0 = -(nx - 1) * a.pas / 2, -(nz - 1) * a.pas / 2
    xs = x0 + np.arange(nx) * a.pas
    zs = z0 + np.arange(nz) * a.pas
    g_nord, g_ouest = repere.geo(xs[0] - a.pas, zs[0] - a.pas)
    g_sud, g_est = repere.geo(xs[-1] + a.pas, zs[-1] + a.pas)
    pas_lat, pas_lon = a.pas / 2 / M_PAR_DEGRE, a.pas / 2 / repere.m_lon
    brut = (relief_ign if source == "ign" else relief_terrarium)(g_sud, g_ouest, g_nord, g_est, pas_lat, pas_lon)
    trous = ~np.isfinite(brut) | (brut < -500.0) | (brut > 9000.0)
    if trous.mean() > 0.2:
        raise SystemExit("relief : %d %% de la zone sans donnée (source %s)" % (round(100 * trous.mean()), source))
    if trous.any():
        brut = brut.copy()
        brut[trous] = float(np.min(brut[~trous]))
    lats = repere.lat - zs / M_PAR_DEGRE
    lons = repere.lon + xs / repere.m_lon
    fy = (g_nord - lats) / pas_lat
    fx = (lons - g_ouest) / pas_lon
    relief = bilineaire(brut, fx[None, :].repeat(nz, 0), fy[:, None].repeat(nx, 1)).astype("<f4")
    recale = None
    if a.relief_hd:
        if a.pas != 25.0:
            raise SystemExit("--relief-hd : maille de 25 m attendue")
        relief, recale = recaler_sur_hd(relief, Path(a.relief_hd) / "mnt")
    (dossier / "relief.f32").write_bytes(relief.tobytes())

    def hauteur(x: float, z: float) -> float:
        return float(bilineaire(relief, np.array([[(x - x0) / a.pas]]), np.array([[(z - z0) / a.pas]]))[0, 0])

    # --- remontées ------------------------------------------------------------------------------------------------
    boite = "%f,%f,%f,%f" % (sud, ouest, nord, est)
    # (pistes et bâtiments : sur tout le relief relevé, pas seulement là où sont les remontées)
    r_nord, r_ouest = repere.geo(xs[0], zs[0])
    r_sud, r_est = repere.geo(xs[-1], zs[-1])
    large = "%f,%f,%f,%f" % (r_sud, r_ouest, r_nord, r_est)
    demande = ('[out:json][timeout:90];(way["aerialway"](%s);way["railway"="funicular"](%s););out body;>;out body qt;'
               'way["piste:type"="downhill"](%s);out body geom;way._["piste:difficulty"="freeride"];rel(bw)["route"="piste"];out body;'
               'way["building"](%s);out tags bb;') % (boite, boite, large, large)
    osm = None
    if a.osm:                        # (réponse déjà enregistrée : relevé rejouable sans réseau)
        osm = json.loads(Path(a.osm).read_bytes())
    for essai in range(0 if a.osm else 8):          # (service public, parfois saturé : on passe au miroir suivant)
        try:
            osm = json.loads(chercher(OVERPASS[essai % len(OVERPASS)], urllib.parse.urlencode({"data": demande}).encode()))
            break
        except (OSError, ValueError) as e:
            print("remontées : essai %d manqué (%s)" % (essai + 1, e), file=sys.stderr)
            time.sleep(10 + 10 * essai)
    if not isinstance(osm, dict):
        raise SystemExit("remontées : aucun service n'a répondu")
    if a.garder_osm:
        Path(a.garder_osm).write_text(json.dumps(osm), encoding="utf-8")
    noeuds = {e["id"]: e for e in osm.get("elements", []) if e.get("type") == "node"}
    for ancien in dossier.glob("*.json"):
        ancien.unlink()
    faites, ecartees, cles = [], [], set()
    bord_x, bord_z = (nx - 1) * a.pas / 2 - 2 * a.pas, (nz - 1) * a.pas / 2 - 2 * a.pas
    for voie in sorted((e for e in osm.get("elements", []) if e.get("type") == "way"), key=lambda e: e["id"]):
        tags = voie.get("tags", {})
        if "piste:type" in tags or "building" in tags:
            continue
        genre = "funicular" if tags.get("railway") == "funicular" else tags.get("aerialway", "")
        chantier = genre == "construction" and tags.get("construction:aerialway") in GENRES
        if chantier:                  # (en construction : relevé comme les autres, et marqué — le futur du domaine)
            genre = tags["construction:aerialway"]
        nom = texte(a.noms.get(str(voie["id"])) or tags.get("name") or tags.get("ref") or "")
        hors_service = (any(tags.get(c) in ("yes", "disused", "abandoned") for c in ("disused", "abandoned"))
                        or tags.get("opening_hours") in ("off", "closed")
                        or re.search(r"stillgelegt|d[ée]mont|dismess|abandon|ancien t", nom, re.I))
        if genre in GENRES and hors_service:
            ecartees.append((nom or str(voie["id"]), "hors service"))
            continue
        if genre not in GENRES:
            if genre not in ("station", "pylon", "goods", "zip_line", "construction"):
                ecartees.append((nom or str(voie["id"]), "genre « %s » non repris" % texte(genre, 30)))
            continue
        pts = [noeuds[i] for i in voie.get("nodes", []) if i in noeuds]
        if len(pts) < 2:
            continue
        famille, prefixe, places, vitesse, espacement, largeur, cable = GENRES[genre]
        estime = ["voie", "diametre_cable", "hauteur des pylônes", "balanciers"]
        if chantier:
            estime.append("en construction")
        occ = nombre(tags.get("aerialway:occupancy"), 1, 500)
        if occ:
            places = int(occ)
        else:
            estime.append("places")
        dit_3s = re.search(r"\b3S\b|tric[âa]ble", " ".join(str(v) for v in tags.values()), re.I)
        if genre == "gondola" and (dit_3s or places >= 20):
            # (tricâble débrayable : deux porteurs et un tracteur, grandes cabines en boucle — ni une télécabine ni un
            # va-et-vient ; une télécabine de vingt places et plus n'existe qu'en tricâble)
            famille, prefixe, vitesse, largeur, cable = "trois_s", "3s", 7.5, 10.0, 56.0
            if not dit_3s:
                estime.append("tricâble (déduit des places)")
        # (detachable=no de la carte prime sur les places et les bulles ; la fiche de la remontée prime sur tout :
        # fiches_remontees.py poser)
        if genre == "chair_lift" and tags.get("aerialway:detachable") != "no" and (
                tags.get("aerialway:detachable") == "yes" or tags.get("aerialway:bubble") == "yes" or places >= 6):
            famille, prefixe, vitesse = "telesiege_debrayable", "tsd", 5.0
            if tags.get("aerialway:detachable") != "yes":
                estime.append("débrayable (déduit des places ou des bulles)")
        a_xz, b_xz = repere.local(pts[0]["lat"], pts[0]["lon"]), repere.local(pts[-1]["lat"], pts[-1]["lon"])
        if max(abs(a_xz[0]), abs(b_xz[0])) > bord_x or max(abs(a_xz[1]), abs(b_xz[1])) > bord_z:
            ecartees.append((nom, "hors du relief relevé"))
            continue
        if hauteur(*a_xz) > hauteur(*b_xz):
            a_xz, b_xz, pts = b_xz, a_xz, pts[::-1]
        longueur = math.dist(a_xz, b_xz)
        if longueur < 60.0:
            ecartees.append((nom, "moins de 60 m"))
            continue
        ux, uz = (b_xz[0] - a_xz[0]) / longueur, (b_xz[1] - a_xz[1]) / longueur
        h_aval = hauteur(*a_xz)
        m = max(2, int(math.ceil(longueur / a.pas)))
        profil = [[round(longueur * k / m, 2), round(hauteur(a_xz[0] + ux * longueur * k / m, a_xz[1] + uz * longueur * k / m) - h_aval, 2)]
                  for k in range(m + 1)]
        duree = nombre(tags.get("aerialway:duration") or tags.get("duration"), 0.3, 60)
        # (longueur / durée : une moyenne, gares comprises, toujours sous la vitesse nominale — un plancher au plus, pas
        # une vitesse ; prise telle quelle, elle donnait des débrayables à 4,39 m/s et des fixes à 1,64)
        if duree and vitesse < longueur / (duree * 60.0) <= 12.0:
            vitesse = round(longueur / (duree * 60.0), 2)
        estime.append("vitesse")
        debit = nombre(tags.get("aerialway:capacity"), 50, 20000) or 0.0
        if debit and famille not in ("telepherique", "funiculaire", "tapis"):
            espacement = min(max(round(vitesse * 3600.0 * places / debit, 1), 6.0), 400.0)
        else:
            estime.append("espacement")
        # pylônes relevés (nœuds marqués), projetés sur l'axe ; sinon posés à pas régulier
        ds = sorted(d for d in ((x - a_xz[0]) * ux + (z - a_xz[1]) * uz
                                for x, z in (repere.local(q["lat"], q["lon"]) for q in pts[1:-1]
                                             if q.get("tags", {}).get("aerialway") == "pylon"))
                    if 15.0 < d < longueur - 15.0)
        if not ds and famille not in ("tapis", "funiculaire"):
            if famille in ("telepherique", "trois_s"):
                # grandes portées : un pylône seulement là où le terrain l'impose (outils/portees.py)
                ds = portees.pylones(profil)
            else:
                travee = 90.0 if famille == "teleski" else 130.0
                ds = [k * longueur / max(1, round(longueur / travee)) for k in range(1, max(1, round(longueur / travee)))]
            estime.append("position des pylônes")
        pylones, precedent = [], 0.0
        for d in ds:
            if d - precedent >= 10.0:
                pylones.append({"d": round(d, 2), "montee": [[8, "S"]], "descente": [[6, "S"]]})
                precedent = d
        base = "%s%s_%s" % (prefixe, places if prefixe in ("tsd", "tsf", "tcd", "tph") else "", cle_de(nom) or voie["id"])
        cle, rang = base[:60], 2
        while cle in cles:
            cle, rang = "%s_%d" % (base[:57], rang), rang + 1
        cles.add(cle)
        fiche = {
            "cle": cle, "nom": nom or cle, "famille": famille, "type": "%s%s" % (TYPES[famille], " %d places" % places if places > 1 else ""),
            "constructeur": texte(tags.get("manufacturer") or tags.get("operator:manufacturer") or ""),
            "station": texte(a.nom), "quartier": "", "annee": int(nombre(tags.get("start_date", "")[:4], 1850, 2100) or 0),
            "vitesse": vitesse, "places": places, "debit": debit, "espacement": espacement, "voie": largeur,
            "diametre_cable": cable, "sens_droite": True,
            "aval": [round(v, 7) for v in repere.geo(*a_xz)], "amont": [round(v, 7) for v in repere.geo(*b_xz)],
            "altitude_aval": round(h_aval, 2), "profil": profil, "pylones": pylones,
            "axe": [[round(q["lat"], 7), round(q["lon"], 7)] for q in pts],     # (virages : outils/axes_remontees.py)
            "source": "OpenStreetMap, voie %d" % voie["id"], "estime": estime,
        }
        (dossier / (cle + ".json")).write_text(json.dumps(fiche, ensure_ascii=False, indent=1), encoding="utf-8")
        faites.append((cle, famille, round(longueur), round(profil[-1][1]), len(pylones)))

    if a.complement and not Path(a.complement).is_file():
        raise SystemExit("--complement : fichier introuvable : " + a.complement)
    voies = voies_du_complement(a.complement or Path(__file__).resolve().parent / "complements" / (a.id + ".json"))
    annexes = annexes_moteur(osm, repere, dossier / "moteur", x0, z0, (nx - 1) * a.pas, (nz - 1) * a.pas,
                             voies["itineraires_inclus"], voies["haute_montagne"])
    # --- itinéraires de haute montagne : cherchés pour toute station, sans liste à écrire (outils/haute_montagne.py) -----
    if a.osm_haute_montagne:
        osm_hm = json.loads(Path(a.osm_haute_montagne).read_bytes())
    else:
        osm_hm = osm if a.osm else haute_montagne.interroger(large)
    f_pistes = dossier / "moteur" / "pistes.json"
    f_c = Path(a.complement or Path(__file__).resolve().parent / "complements" / (a.id + ".json"))
    couche_ch = Path(__file__).resolve().parent.parent / "target" / "suisse_ski"
    bilan_hm = haute_montagne.poser(
        dossier, osm_hm, [] if a.osm else haute_montagne.suisse(couche_ch, (r_sud, r_ouest, r_nord, r_est)),
        haute_montagne.Terrain(relief, x0, z0, a.pas), repere,
        json.loads(f_pistes.read_text(encoding="utf-8")) if f_pistes.is_file() else [],
        [[repere.local(*json.loads((dossier / (f[0] + ".json")).read_text(encoding="utf-8"))[c]) for c in ("aval", "amont")] for f in faites],
        json.loads(f_c.read_text(encoding="utf-8")) if f_c.is_file() else {})
    if not a.osm:
        haute_montagne.noter(a.id, bilan_hm)
    annexes["haute_montagne"] = bilan_hm["traces"]
    annexes["bilan_haute_montagne"] = bilan_hm

    credits = [{"source": "© les contributeurs d'OpenStreetMap", "licence": "ODbL 1.0"},
               {"source": "IGN — RGE ALTI", "licence": "Licence Ouverte Etalab 2.0"} if source == "ign" else
               {"source": "Tuiles de relief Mapzen/AWS (SRTM, EU-DEM et autres modèles libres)", "licence": "Sources ouvertes, voir leur notice"}]
    if bilan_hm["swisstopo"]:
        credits.append({"source": "© swisstopo — itinéraires à ski", "licence": "Données ouvertes de swisstopo, source à citer"})
    if recale:                        # (le relief vient alors aussi des relevés au mètre du pack)
        if (Path(a.relief_hd) / "mnt_l93").is_dir():
            credits.append({"source": "IGN — LiDAR HD", "licence": "Licence Ouverte Etalab 2.0"})
        if (Path(a.relief_hd) / "ch_mnt").is_dir():
            credits.append({"source": "© swisstopo — swissALTI3D", "licence": "Données ouvertes de swisstopo, source à citer"})
    station = {"format": 1, "id": a.id, "nom": {"fr": texte(a.nom), "en": texte(a.nom_en or a.nom)}, "pays": a.pays.upper(),
               "version": a.version, "origine": {"lat": round(repere.lat, 7), "lon": round(repere.lon, 7)},
               "fuseau": a.fuseau, "ouverture": 540, "fermeture": 990, "credits": credits}
    (dossier / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": x0, "z0": z0, "pas": a.pas}), encoding="utf-8")
    (dossier / "station.json").write_text(json.dumps(station, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({"station": a.id, "relief": {"source": source, "recale_sur_hd": recale, "noeuds": [nx, nz], "pas": a.pas, "mini": round(float(relief.min()), 1),
                                                  "maxi": round(float(relief.max()), 1), "trous_combles": int(trous.sum())},
                      "remontees": len(faites), "ecartees": ecartees, "moteur": annexes}, ensure_ascii=False, indent=1))
    for f in faites:
        print("  %-44s %-22s %5d m  %+5d m  %2d pylônes" % f)
    print("\ncimes importer %s SORTIE.cimes --relief %s,%d,%d,%s,%s,%s --moteur %s --cle FICHIER_DE_CLE"
          % (dossier, dossier / "relief.f32", nx, nz, x0, z0, a.pas, dossier / "moteur"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
