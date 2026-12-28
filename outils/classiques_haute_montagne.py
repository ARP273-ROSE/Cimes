#!/usr/bin/env python3
"""Classiques à skis absentes des bases ouvertes : tracées d'après le relief et la carte, donc ESTIMÉES.

    classiques_haute_montagne.py STATION [--relief DOSSIER_RELEVE | moteur] [--osm-chemins F] [--osm-forets F] [--seul NOM]

Lit outils/complements/donnees/classiques_haute_montagne.json : pour chaque classique, ses lieux de passage (nom, latitude,
longitude, d'où vient la place : « IGN » BD TOPO, « OSM » OpenStreetMap, « relief » point choisi sur le relief), dans
l'ordre des descriptions publiées. Entre deux lieux, cherche la ligne la plus skiable sur le relief IGN à 10 m (hors de
France : relief de la station) : pente, dévers, remontées, forêt hors chemin et barres coûtent. Écrit dans le même fichier
`trace` et `troncons` (longueur, dénivelé, pente la plus forte sur 30 m, confiance). outils/haute_montagne.py pose ensuite ces
tracés, comptés entièrement ESTIMÉS, avec « (tracé estimé) » dans leur nom : jamais présentés comme un relevé.

Confiance d'un tronçon : « bonne » s'il suit aux trois quarts un chemin, une piste ou un itinéraire cartographié sans passer
45° ;
« moyenne » si le relief ne laisse guère de choix facile à manquer (pente sous 35°, peu de forêt) ; « faible » sinon.
Sources permises : IGN, swisstopo, OpenStreetMap ; d'une description publiée on ne garde que des faits (ordre des lieux,
altitudes, orientation). Interdits : Google, Bing, Apple, Strava, trace d'autrui, site qui refuse la lecture automatique.
"""
import argparse
import json
import math
import sys
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
DONNEES = Path(__file__).resolve().parent / "complements" / "donnees" / "classiques_haute_montagne.json"
PAS = 10.0
MARGE = 500.0
WMS = "https://data.geopf.fr/wms-r/wms"
VOISINS = [(0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1),
           (1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)]


def lambert93(lat, lon):
    """Degrés vers la projection d'origine du relief IGN (Lambert 93, formule publiée par l'IGN)."""
    n, c, xs, ys, e = 0.7256077650, 11754255.426, 700000.0, 12655612.050, 0.08181919106
    f = np.radians(lat)
    iso = np.log(np.tan(np.pi / 4 + f / 2) * ((1 - e * np.sin(f)) / (1 + e * np.sin(f))) ** (e / 2))
    r, g = c * np.exp(-n * iso), n * np.radians(np.asarray(lon) - 3.0)
    return xs + r * np.sin(g), ys - r * np.cos(g)


def relief_fin(repere, x0, z0, nx, nz, cache: Path) -> np.ndarray:
    """Hauteurs IGN aux nœuds d'une grille au pas de PAS mètres ; NaN hors de France. Demandées à 5 m dans leur projection
    d'origine : en latitude et longitude, le service saute des lignes et dessine de fausses marches."""
    f = cache / ("rge_%d_%d_%d_%d.npy" % (x0, z0, nx, nz))
    if f.is_file():
        return np.load(f)
    lat, lon = repere.geo((x0 + np.arange(nx) * PAS)[None, :], (z0 + np.arange(nz) * PAS)[:, None])
    e, n = lambert93(lat, lon)
    p = 5.0
    e0, n1 = math.floor(e.min() / p - 2) * p, math.ceil(n.max() / p + 2) * p
    w, t = int((e.max() - e0) / p) + 4, int((n1 - n.min()) / p) + 4
    brut = np.full((t, w), np.nan, np.float32)
    for k in range(0, t, 2000):
        for i in range(0, w, 2000):
            tt, ww = min(2000, t - k), min(2000, w - i)
            q = {"SERVICE": "WMS", "VERSION": "1.3.0", "REQUEST": "GetMap", "LAYERS": "RGEALTI-MNT_PYR-ZIP_FXX_LAMB93_WMS", "STYLES": "",
                 "CRS": "EPSG:2154", "BBOX": "%.1f,%.1f,%.1f,%.1f" % (e0 + (i - 0.5) * p, n1 - (k + tt - 0.5) * p, e0 + (i + ww - 0.5) * p, n1 - (k - 0.5) * p),
                 "WIDTH": ww, "HEIGHT": tt, "FORMAT": "image/x-bil;bits=32"}
            r = urllib.request.Request(WMS + "?" + urllib.parse.urlencode(q), headers={"User-Agent": "station-builder/1.0"})
            with urllib.request.urlopen(r, timeout=120) as rep:
                b = rep.read(ww * tt * 4 + 1)
            if len(b) == ww * tt * 4:
                brut[k:k + tt, i:i + ww] = np.frombuffer(b, "<f4").reshape(tt, ww)
    brut[(brut < 1.0) | (brut > 9000.0)] = np.nan
    a, c = (e - e0) / p, (n1 - n) / p
    i, k = a.astype(int), c.astype(int)
    u, v = a - i, c - k
    h = (brut[k, i] * (1 - u) + brut[k, i + 1] * u) * (1 - v) + (brut[k + 1, i] * (1 - u) + brut[k + 1, i + 1] * u) * v
    np.save(f, h.astype(np.float32))
    return h


def grille(terrain, repere, pts, cache: Path):
    """(hauteurs, x0, z0) autour des lieux : relief fin là où il existe, relief de la station ailleurs."""
    x0 = math.floor((min(p[0] for p in pts) - MARGE) / PAS) * PAS
    z0 = math.floor((min(p[1] for p in pts) - MARGE) / PAS) * PAS
    nx = int((max(p[0] for p in pts) + MARGE - x0) / PAS) + 1
    nz = int((max(p[1] for p in pts) + MARGE - z0) / PAS) + 1
    fx = np.clip((x0 + np.arange(nx) * PAS - terrain.x0) / terrain.pas, 0, terrain.nx - 1.001)
    fz = np.clip((z0 + np.arange(nz) * PAS - terrain.z0) / terrain.pas, 0, terrain.nz - 1.001)
    i, k, u = fx.astype(int), fz.astype(int), (fx % 1)[None, :]
    v = (fz % 1)[:, None]
    g = terrain.h
    gros = (g[k][:, i] * (1 - u) + g[k][:, i + 1] * u) * (1 - v) + (g[k + 1][:, i] * (1 - u) + g[k + 1][:, i + 1] * u) * v
    fin = relief_fin(repere, x0, z0, nx, nz, cache)
    return np.where(np.isnan(fin), gros, fin).astype(np.float64), x0, z0


def _tracer(masque, l, x0, z0, r: int):
    from haute_montagne import points
    for x, z in points(l, PAS / 2):
        i, k = int(round((x - x0) / PAS)), int(round((z - z0) / PAS))
        if 0 <= k < masque.shape[0] and 0 <= i < masque.shape[1]:
            masque[max(0, k - r):k + r + 1, max(0, i - r):i + r + 1] = True


def _remplir(masque, anneau, x0, z0, valeur=True):
    from PIL import Image, ImageDraw
    im = Image.new("1", (masque.shape[1], masque.shape[0]))
    ImageDraw.Draw(im).polygon([((x - x0) / PAS, (z - z0) / PAS) for x, z in anneau], fill=1)
    masque[np.asarray(im)] = valeur


def graphe(h, chemins, foret, raide: float):
    """Coût de chaque pas de la grille : longueur, pente au-delà de 30°, dévers, remontée, forêt ; interdit au-delà de
    `raide` + 12° (barre), très cher entre les deux."""
    from scipy.sparse import coo_matrix
    nz, nx = h.shape
    n = np.arange(nz * nx).reshape(nz, nx)
    gz, gx = np.gradient(h, PAS)
    pente = np.hypot(gx, gz)
    lim = math.tan(math.radians(raide))
    barre = math.tan(math.radians(min(raide + 12.0, 72.0)))
    milieu = np.where(chemins, 0.65, np.where(foret, 2.6, 1.0))
    milieu = milieu * (1.0 + 2.0 * np.maximum(pente - 0.65, 0.0) + 30.0 * np.maximum(pente - lim, 0.0) + 60.0 * (pente > barre))
    lignes, cols, couts = [], [], []
    for dk, di in VOISINS:
        a = (slice(max(0, -dk), nz - max(0, dk)), slice(max(0, -di), nx - max(0, di)))
        b = (slice(max(0, dk), nz - max(0, -dk)), slice(max(0, di), nx - max(0, -di)))
        d = PAS * math.hypot(dk, di)
        p = (h[a] - h[b]) / d                                       # descente positive
        s = 0.5 * (pente[a] + pente[b])
        devers = np.sqrt(np.maximum(s * s - p * p, 0.0))
        c = d * 0.5 * (milieu[a] + milieu[b]) * (1.0 + 9.0 * np.maximum(-p, 0.0) + 40.0 * np.maximum(-p - 0.45, 0.0)
                                                 + 1.5 * np.maximum(devers - 0.5, 0.0) + 40.0 * np.maximum(p - barre, 0.0))
        lignes.append(n[a].ravel())
        cols.append(n[b].ravel())
        couts.append(c.ravel())
    return coo_matrix((np.concatenate(couts), (np.concatenate(lignes), np.concatenate(cols))), (nz * nx, nz * nx)).tocsr()


def lisser(l, tours=2):
    for _ in range(tours):
        l = [l[0]] + [((a[0] + 2 * b[0] + c[0]) / 4, (a[1] + 2 * b[1] + c[1]) / 4) for a, b, c in zip(l, l[1:], l[2:])] + [l[-1]]
    return l


def tracer(classique, terrain, repere, osm_chemins, osm_forets, cache: Path):
    """Rend (ligne, tronçons)."""
    from scipy.sparse.csgraph import dijkstra
    from haute_montagne import longueur, points
    pts = [repere.local(p[1], p[2]) for p in classique["passages"]]
    h, x0, z0 = grille(terrain, repere, pts, cache)
    nz, nx = h.shape
    for j, p in enumerate(classique["passages"]):
        if p[3].endswith("sommet"):                                  # (le nom est posé à côté : point le plus haut à 80 m)
            k, i = int(round((pts[j][1] - z0) / PAS)), int(round((pts[j][0] - x0) / PAS))
            c = h[k - 8:k + 9, i - 8:i + 9]
            dk, di = np.unravel_index(int(np.argmax(c)), c.shape)
            pts[j] = (x0 + (i - 8 + di) * PAS, z0 + (k - 8 + dk) * PAS)
    boite = (x0, z0, x0 + nx * PAS, z0 + nz * PAS)
    dedans = lambda l: any(boite[0] <= x <= boite[2] and boite[1] <= z <= boite[3] for x, z in l)     # noqa: E731
    chemins, foret = np.zeros((nz, nx), bool), np.zeros((nz, nx), bool)
    for l in osm_chemins:
        if dedans(l):
            _tracer(chemins, l, x0, z0, 1)
    for a in osm_forets:
        if dedans(a):
            _remplir(foret, a, x0, z0)
    m = graphe(h, chemins, foret, classique.get("raide", 40.0))
    case = lambda q: (int(round((q[1] - z0) / PAS)), int(round((q[0] - x0) / PAS)))                   # noqa: E731
    ligne, troncons = [pts[0]], []
    for (a, b), lieu in zip(zip(pts, pts[1:]), classique["passages"][1:]):
        (k0, i0), (k1, i1) = case(a), case(b)
        _, pred = dijkstra(m, indices=k0 * nx + i0, return_predecessors=True, min_only=False)
        u, c = k1 * nx + i1, []
        while u >= 0:
            c.append((x0 + (u % nx) * PAS, z0 + (u // nx) * PAS))
            u = pred[u]
        c = c[::-1]
        ligne += c[1:]
        p = points(lisser(c), PAS)
        alt = [float(h[case(q)]) for q in p]
        fort = max((abs(alt[j + 3] - alt[j]) / 30.0 for j in range(len(alt) - 3)), default=0.0)
        suivi = sum(bool(chemins[case(q)]) for q in p) / len(p)
        bois = sum(bool(foret[case(q)] and not chemins[case(q)]) for q in p) / len(p)
        deg = math.degrees(math.atan(fort))
        troncons.append({"vers": lieu[0], "m": round(longueur(p)), "altitudes": [round(alt[0]), round(alt[-1])],
                         "remonte_m": round(sum(max(0.0, w - v) for v, w in zip(alt, alt[1:]))), "pente_max": round(deg),
                         "confiance": "bonne" if suivi > 0.75 and deg < 45.0 else "moyenne" if deg < 35.0 and bois < 0.25 else "faible"})
    return lisser(ligne), troncons


def fond_osm(f_ch, f_fo, repere):
    """(chemins et pistes, contours de forêt) en mètres, d'après deux réponses enregistrées du service Overpass."""
    from haute_montagne import geometrie
    ch, fo = [], []
    for e in json.loads(Path(f_ch).read_bytes())["elements"] if f_ch else []:
        t = e.get("tags", {})
        if e["type"] == "way" and ("highway" in t or t.get("piste:type") in ("downhill", "skitour")) and "aerialway" not in t:
            ch += geometrie(e, repere)
    for e in json.loads(Path(f_fo).read_bytes())["elements"] if f_fo else []:
        for v in [e] if e["type"] == "way" else [m for m in e.get("members", []) if m.get("role") != "inner" and "geometry" in m]:
            fo += [g for g in geometrie(v, repere) if len(g) > 3 and math.dist(g[0], g[-1]) < 1.0]
    return ch, fo


def main() -> int:
    from haute_montagne import Terrain, _simplifier, station_du_moteur
    from releve_station import Repere
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("station")
    p.add_argument("--relief", type=Path)
    p.add_argument("--osm-chemins", type=Path)
    p.add_argument("--osm-forets", type=Path)
    p.add_argument("--seul")
    p.add_argument("--cache", type=Path, default=Path(__file__).resolve().parent.parent / "target" / "classiques")
    a = p.parse_args()
    a.cache.mkdir(parents=True, exist_ok=True)
    r = a.relief or Path(__file__).resolve().parent.parent / "target" / "releves" / a.station
    if (r / "project.godot").is_file():
        h, x0, z0, pas, lieu, _ = station_du_moteur(r)
        repere, terrain = Repere(*lieu), Terrain(h, x0, z0, pas)
    else:
        g, o = json.loads((r / "relief.grille").read_text()), json.loads((r / "station.json").read_text(encoding="utf-8"))["origine"]
        nx, nz = g.get("nx", g.get("noeuds")), g.get("nz", g.get("noeuds"))
        repere = Repere(o["lat"], o["lon"])
        terrain = Terrain(np.fromfile(r / "relief.f32", "<f4").reshape(nz, nx), g["x0"], g["z0"], g["pas"])
    ch, fo = fond_osm(a.osm_chemins, a.osm_forets, repere)
    tout = json.loads(DONNEES.read_text(encoding="utf-8"))
    for c in tout[a.station]:
        if "passages" not in c or a.seul and a.seul not in c["nom"]:
            continue
        l, c["troncons"] = tracer(c, terrain, repere, ch, fo, a.cache)
        c["trace"] = [[round(v, 6) for v in repere.geo(*q)] for q in _simplifier(l, 3.0)]
        print(c["nom"])
        for t in c["troncons"]:
            print("   %-34s %5d m  %d → %d  +%d  %d°  %s" % (t["vers"][:34], t["m"], *t["altitudes"], t["remonte_m"], t["pente_max"], t["confiance"]))
    ecrire(tout)
    return 0


def ecrire(tout: dict, f: Path = DONNEES):
    f.write_text("{\n" + ",\n".join(" %s: [\n%s\n ]" % (json.dumps(s), ",\n".join("  " + json.dumps(c, ensure_ascii=False) for c in tout[s]))
                                    for s in sorted(tout)) + "\n}\n", encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
