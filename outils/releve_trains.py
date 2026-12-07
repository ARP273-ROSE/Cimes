#!/usr/bin/env python3
"""Trains d'une station relevée : voie, arrêts, tunnels, crémaillère — depuis OpenStreetMap (ODbL).

  releve_trains.py RELEVE [--osm FICHIER] [--garder-osm FICHIER]

RELEVE est le dossier écrit par outils/releve_station.py (station.json, relief.grille, relief.f32). Écrit
RELEVE/moteur/trains.json, annexe que le paquet emporte telle quelle :

  {"trains": [{"cle", "nom", "cremaillere" ("" : voie à adhérence), "ecartement" (mm), "longueur" (m),
               "trace": [[x, z, y], …]   repère du jeu, y = altitude de la voie,
               "arrets": [{"nom", "d"}]  d = distance le long de la voie depuis son bout le plus bas,
               "tunnels": [[d0, d1], …], "source"}]}

Une ligne = une relation « route » ferroviaire de la carte ; ses voies sont mises bout à bout, la plus longue suite
est gardée, coupée au relief relevé. Deux relations qui parcourent la même voie (les deux sens, deux dessertes) ne
donnent qu'une ligne. L'altitude est celle du relief à 25 m, lissée sur 300 m (une voie ferrée n'a pas de marche) ;
en tunnel, la pente est tenue droite d'une tête à l'autre.
"""
import argparse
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

OVERPASS = ["https://overpass.openstreetmap.fr/api/interpreter", "https://overpass-api.de/api/interpreter"]
M_PAR_DEGRE = 111320.0
VOIES = ("rail", "narrow_gauge", "tram", "light_rail")
LONGUEUR_MINI = 800.0                 # m : en dessous, ce n'est pas une ligne (raccordement, voie de dépôt)


def texte(v, n=80) -> str:
    return "".join(c for c in str(v or "") if c.isprintable())[:n].strip()


def cle_de(nom: str) -> str:
    plat = unicodedata.normalize("NFKD", nom).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "_", plat).strip("_")[:40] or "train"


def chercher(url: str, corps: bytes) -> bytes:
    return urllib.request.urlopen(urllib.request.Request(url, data=corps, headers={"User-Agent": "cimes-releve/0.1"}), timeout=180).read()


def chaine(voies: list) -> list:
    """Les voies (listes de points [x, z, tunnel]) mises bout à bout : la plus longue suite. Le point de jonction
    est gardé des deux côtés : chacun porte la marque « tunnel » de sa voie."""
    def bout(a, b):
        return math.dist(a[:2], b[:2]) < 2.0

    reste, meilleure, meilleure_l = [v for v in voies if len(v) >= 2], [], 0.0
    while reste:
        suite = reste.pop(0)
        avance = True
        while avance:
            avance = False
            for k, v in enumerate(reste):
                if bout(suite[-1], v[0]):
                    suite = suite + v
                elif bout(suite[-1], v[-1]):
                    suite = suite + v[::-1]
                elif bout(suite[0], v[-1]):
                    suite = v + suite
                elif bout(suite[0], v[0]):
                    suite = v[::-1] + suite
                else:
                    continue
                reste.pop(k)
                avance = True
                break
        l = sum(math.dist(suite[k][:2], suite[k + 1][:2]) for k in range(len(suite) - 1))
        if l > meilleure_l:
            meilleure, meilleure_l = suite, l
    return meilleure


def simplifier(pts: list, tol: float) -> list:
    """Douglas-Peucker en plan, sans récursion."""
    garde, pile = {0, len(pts) - 1}, [(0, len(pts) - 1)]
    while pile:
        a, b = pile.pop()
        if b - a < 2:
            continue
        ax, az, bx, bz = pts[a][0], pts[a][1], pts[b][0], pts[b][1]
        l = math.hypot(bx - ax, bz - az) or 1e-9
        pire, ou = 0.0, -1
        for k in range(a + 1, b):
            d = abs((pts[k][0] - ax) * (bz - az) - (pts[k][1] - az) * (bx - ax)) / l
            if d > pire:
                pire, ou = d, k
        if pire > tol:
            garde.add(ou)
            pile += [(a, ou), (ou, b)]
    return [pts[k] for k in sorted(garde)]


def relever(releve: Path, osm: dict) -> list:
    station = json.loads((releve / "station.json").read_text(encoding="utf-8"))
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    nx, nz, pas, x0, z0 = int(g["nx"]), int(g["nz"]), float(g["pas"]), float(g["x0"]), float(g["z0"])
    relief = np.fromfile(releve / "relief.f32", "<f4").reshape(nz, nx)
    lat_o, lon_o = float(station["origine"]["lat"]), float(station["origine"]["lon"])
    m_lon = M_PAR_DEGRE * math.cos(math.radians(lat_o))
    bord_x, bord_z = (nx - 1) * pas / 2 - 2 * pas, (nz - 1) * pas / 2 - 2 * pas

    def local(la, lo):
        return (lo - lon_o) * m_lon, (lat_o - la) * M_PAR_DEGRE

    def hauteur(x, z):
        fx, fz = min(max((x - x0) / pas, 0.0), nx - 1.001), min(max((z - z0) / pas, 0.0), nz - 1.001)
        i, j = int(fz), int(fx)
        v, u = fz - i, fx - j
        return float(relief[i, j] * (1 - u) * (1 - v) + relief[i, j + 1] * u * (1 - v) + relief[i + 1, j] * (1 - u) * v + relief[i + 1, j + 1] * u * v)

    voies, arrets_carte = {}, []
    for e in osm.get("elements", []):
        t = e.get("tags", {})
        if e.get("type") == "way" and t.get("railway") in VOIES and "geometry" in e:
            voies[e["id"]] = e
        elif e.get("type") == "node" and t.get("railway") in ("station", "halt", "tram_stop", "stop") and t.get("name"):
            arrets_carte.append((local(e["lat"], e["lon"]), texte(t["name"], 60)))
    lignes = []
    for rel in sorted((e for e in osm.get("elements", []) if e.get("type") == "relation"), key=lambda e: e["id"]):
        membres = [voies[m["ref"]] for m in rel.get("members", []) if m.get("type") == "way" and m.get("ref") in voies
                   and "platform" not in m.get("role", "")]
        membres = [v for v in membres if v["tags"].get("service") not in ("yard", "siding", "spur", "crossover")]
        if not membres:
            continue
        morceaux, cran, ecart = [], {}, {}
        for v in membres:
            tunnel = v["tags"].get("tunnel") not in (None, "no")
            morceaux.append([[*local(q["lat"], q["lon"]), tunnel] for q in v["geometry"]])
            l = sum(math.dist(morceaux[-1][k][:2], morceaux[-1][k + 1][:2]) for k in range(len(morceaux[-1]) - 1))
            r = v["tags"].get("rack", "no")
            cran[r] = cran.get(r, 0.0) + l
            ecart[v["tags"].get("gauge", "")] = ecart.get(v["tags"].get("gauge", ""), 0.0) + l
        suite = chaine(morceaux)
        # coupée au relief relevé : la plus longue partie d'un seul tenant à l'intérieur
        dedans, parts, cour = [abs(q[0]) < bord_x and abs(q[1]) < bord_z for q in suite], [], []
        for q, ok in zip(suite, dedans):
            if ok:
                cour.append(q)
            elif cour:
                parts.append(cour)
                cour = []
        if cour:
            parts.append(cour)
        if not parts:
            continue
        suite = max(parts, key=len)
        longueur = sum(math.dist(suite[k][:2], suite[k + 1][:2]) for k in range(len(suite) - 1))
        if longueur < LONGUEUR_MINI:
            continue
        ids = {v["id"] for v in membres}
        avec_cran = sum(l for r, l in cran.items() if r != "no")
        genre_cran = max((r for r in cran if r != "no"), key=lambda r: cran[r], default="") if avec_cran > 0.3 * sum(cran.values()) else ""
        lignes.append({"rel": rel["id"], "nom": texte(rel.get("tags", {}).get("name") or rel.get("tags", {}).get("ref") or "Train"),
                       "ids": ids, "suite": suite, "longueur": longueur, "cremaillere": "oui" if genre_cran == "yes" else genre_cran,
                       "ecartement": int(float(max(ecart, key=ecart.get) or 0)) if re.fullmatch(r"\d+", max(ecart, key=ecart.get) or "") else 0})
    # une seule ligne par voie : la plus longue d'abord, les autres si elles apportent au moins 40 % de voie nouvelle
    # (jugé sur le tracé, pas sur les voies : deux dessertes prennent souvent chacune une voie d'une double voie)
    gardees, deja = [], np.empty((0, 2))
    for l in sorted(lignes, key=lambda l: -l["longueur"]):
        pts = np.array([q[:2] for q in l["suite"]], dtype=float)
        if len(deja):
            pres = [float(np.min(np.hypot(deja[:, 0] - q[0], deja[:, 1] - q[1]))) < 30.0 for q in pts[::max(1, len(pts) // 200)]]
            if np.mean(pres) > 0.6:
                continue
        # (points resserrés à 20 m pour que la comparaison suivante ne dépende pas du découpage de la carte)
        dense = [pts[0]]
        for q in pts[1:]:
            n = max(1, int(math.dist(dense[-1], q) / 20.0))
            dense += [dense[-1] + (q - dense[-1]) * k / n for k in range(1, n + 1)]
        deja = np.vstack([deja, np.array(dense)])
        gardees.append(l)
    trains, cles = [], set()
    for l in gardees:
        suite = l["suite"]
        # points tous les 10 m au plus, pour porter altitude et tunnels
        fin = [suite[0]]
        for q in suite[1:]:
            p = fin[-1]
            n = max(1, int(math.ceil(math.dist(p[:2], q[:2]) / 10.0)))
            fin += [[p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n, q[2] and p[2] if k < n else q[2]] for k in range(1, n + 1)]
        if hauteur(*fin[0][:2]) > hauteur(*fin[-1][:2]):
            fin = fin[::-1]
        d = np.concatenate([[0.0], np.cumsum([math.dist(fin[k][:2], fin[k + 1][:2]) for k in range(len(fin) - 1)])])
        y = np.array([hauteur(q[0], q[1]) for q in fin])
        sous = np.array([bool(q[2]) for q in fin])
        tunnels, k = [], 0
        while k < len(fin):
            if sous[k]:
                a = k
                while k + 1 < len(fin) and sous[k + 1]:
                    k += 1
                a0, b0 = max(a - 1, 0), min(k + 1, len(fin) - 1)
                y[a0:b0 + 1] = np.interp(d[a0:b0 + 1], [d[a0], d[b0]], [y[a0], y[b0]])
                tunnels.append([round(float(d[a0]), 1), round(float(d[b0]), 1)])
            k += 1
        # lissage sur 300 m (moyenne glissante le long de la voie), deux passes
        for _ in range(2):
            lisse = y.copy()
            for k in range(len(fin)):
                a, b = np.searchsorted(d, d[k] - 150.0), np.searchsorted(d, d[k] + 150.0)
                lisse[k] = y[a:b + 1].mean()
            y = lisse
        pts = [[fin[k][0], fin[k][1], float(y[k]), float(d[k])] for k in range(len(fin))]
        gardes = simplifier(pts, 1.0)
        arrets = []
        for (ax, az), nom in arrets_carte:
            k = int(np.argmin([(q[0] - ax) ** 2 + (q[1] - az) ** 2 for q in pts]))
            if math.dist(pts[k][:2], (ax, az)) < 60.0 and all(abs(a["d"] - pts[k][3]) > 150.0 for a in arrets):
                arrets.append({"nom": nom, "d": round(pts[k][3], 1)})
        arrets.sort(key=lambda a: a["d"])
        cle = ("crem_" if l["cremaillere"] else "train_") + cle_de(l["nom"])
        while cle in cles:
            cle += "_2"
        cles.add(cle)
        pente = np.abs(np.diff(y)) / np.maximum(np.diff(d), 1e-6)
        trains.append({"cle": cle, "nom": l["nom"], "cremaillere": l["cremaillere"], "ecartement": l["ecartement"],
                       "longueur": round(float(d[-1]), 1), "denivelee": round(float(y[-1] - y[0]), 1),
                       "pente_maxi_pct": round(100.0 * float(np.percentile(pente, 99)), 1),
                       "trace": [[round(q[0], 2), round(q[1], 2), round(q[2], 2)] for q in gardes],
                       "arrets": arrets, "tunnels": tunnels, "source": "OpenStreetMap, relation %d" % l["rel"],
                       "estime": ["altitude de la voie (relief à 25 m lissé)", "rames", "horaire", "vitesse"]})
    return trains


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve")
    p.add_argument("--osm", default="", help="réponse Overpass déjà enregistrée (JSON)")
    p.add_argument("--garder-osm", default="", help="enregistre la réponse du service dans ce fichier")
    a = p.parse_args()
    releve = Path(a.releve)
    osm = None
    if a.osm:
        osm = json.loads(Path(a.osm).read_bytes())
    else:
        station = json.loads((releve / "station.json").read_text(encoding="utf-8"))
        g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
        lat_o, lon_o = float(station["origine"]["lat"]), float(station["origine"]["lon"])
        dz = (int(g["nz"]) - 1) * float(g["pas"]) / 2 / M_PAR_DEGRE
        dx = (int(g["nx"]) - 1) * float(g["pas"]) / 2 / (M_PAR_DEGRE * math.cos(math.radians(lat_o)))
        boite = "%f,%f,%f,%f" % (lat_o - dz, lon_o - dx, lat_o + dz, lon_o + dx)
        demande = ('[out:json][timeout:120];relation["route"~"^(train|railway|tram|light_rail)$"](%s);out body;'
                   'way(r)["railway"];out tags geom;node["railway"~"^(station|halt|tram_stop)$"](%s);out body;') % (boite, boite)
        for essai in range(6):
            try:
                osm = json.loads(chercher(OVERPASS[essai % len(OVERPASS)], urllib.parse.urlencode({"data": demande}).encode()))
                break
            except (OSError, ValueError) as e:
                print("trains : essai %d manqué (%s)" % (essai + 1, e), file=sys.stderr)
                time.sleep(10 + 10 * essai)
    if not isinstance(osm, dict):
        raise SystemExit("trains : aucun service n'a répondu")
    if a.garder_osm:
        Path(a.garder_osm).write_text(json.dumps(osm), encoding="utf-8")
    trains = relever(releve, osm)
    sortie = releve / "moteur" / "trains.json"
    sortie.parent.mkdir(parents=True, exist_ok=True)
    if trains:
        sortie.write_text(json.dumps({"trains": trains}, ensure_ascii=False), encoding="utf-8")
    else:
        sortie.unlink(missing_ok=True)
    for t in trains:
        print("  %-36s %-6s %6.0f m  %+5.0f m  pente %4.1f %%  %d arrêts  %d tunnels  %d points" % (
            t["cle"], t["cremaillere"] or "-", t["longueur"], t["denivelee"], t["pente_maxi_pct"], len(t["arrets"]),
            len(t["tunnels"]), len(t["trace"])))
    print(json.dumps({"trains": len(trains)}))


if __name__ == "__main__":
    main()
