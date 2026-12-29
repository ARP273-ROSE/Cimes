#!/usr/bin/env python3
"""Pays de chaque morceau d'une station : de quoi compter bâtiments et arbres de chaque côté d'une frontière.

    frontieres.py ID SUD,OUEST,NORD,EST [ID EMPRISE …]     complète outils/frontieres.json (réseau : Overpass, Nominatim)

Les limites de pays (relations « admin_level=2 » d'OpenStreetMap, ODbL) qui traversent l'emprise la découpent en morceaux ;
le pays de chacun est demandé au service. Une emprise sans limite n'a qu'un pays. Lu par outils/controler_station.py, sans réseau.
Demande shapely (écriture seulement).
"""
import json
import sys
import time
import urllib.parse
from pathlib import Path

TABLE = Path(__file__).resolve().parent / "frontieres.json"
CARTE = "https://overpass.openstreetmap.fr/api/interpreter"
ADRESSES = "https://nominatim.openstreetmap.org/reverse"
MARGE = 0.02                  # degrés ajoutés autour de l'emprise
SIMPLE = 0.0003               # degrés (~ 25 m) : tolérance du tracé gardé


def lire_table(table: Path = TABLE) -> dict:
    try:
        return json.loads(Path(table).read_text(encoding="utf-8")).get("stations", {})
    except (OSError, ValueError):
        return {}


def dedans(lat: float, lon: float, contour: list) -> bool:
    """Point dans un contour [[lat, lon], …] (règle pair-impair)."""
    oui = False
    for (a0, o0), (a1, o1) in zip(contour, contour[1:] + contour[:1]):
        if (a0 > lat) != (a1 > lat) and lon < o0 + (lat - a0) * (o1 - o0) / (a1 - a0):
            oui = not oui
    return oui


def pays_en(morceaux: list, lat: float, lon: float) -> str:
    """Code du pays du point ; vide hors de l'emprise relevée."""
    return next((c for c, contour in morceaux if dedans(lat, lon, contour)), "")


def demander(url: str, donnees: bytes | None = None) -> dict:
    """Réponse JSON d'un service de la carte (taille bornée par releve_station.chercher), rappelé s'il est occupé."""
    import releve_station as R
    for attente in (1.5, 15, 60):          # (au plus une demande par seconde, règle du service)
        time.sleep(attente)
        try:
            return json.loads(R.chercher(url, donnees))
        except (OSError, ValueError) as e:
            print("  service en échec :", url.split("/")[2], e, file=sys.stderr)
    raise SystemExit("le service de carte ne répond pas")


def relever(sud: float, ouest: float, nord: float, est: float) -> list:
    """[[code du pays, contour]] des morceaux de l'emprise."""
    from shapely.geometry import LineString, box
    from shapely.ops import polygonize, unary_union
    cadre = box(ouest - MARGE, sud - MARGE, est + MARGE, nord + MARGE)
    o, s, e, n = cadre.bounds
    zone = f"({s:.5f},{o:.5f},{n:.5f},{e:.5f})"
    q = f'[out:json][timeout:120];rel["boundary"="administrative"]["admin_level"="2"]{zone}->.r;way(r.r){zone};out geom;'
    r = demander(CARTE, urllib.parse.urlencode({"data": q}).encode())
    traits = [LineString([(q["lon"], q["lat"]) for q in w["geometry"]]) for w in r.get("elements", [])
              if w.get("type") == "way" and len(w.get("geometry") or []) > 1]
    fond = unary_union([cadre.exterior, *[t.simplify(SIMPLE).intersection(cadre) for t in traits]])
    morceaux = []
    for p in polygonize(fond):
        if p.area < 1e-6:
            continue
        q = p.representative_point()
        code = str(demander(f"{ADRESSES}?format=json&zoom=3&lat={q.y:.6f}&lon={q.x:.6f}").get("address", {}).get("country_code", "")).upper()
        if len(code) != 2:
            raise SystemExit(f"pays inconnu en {q.y:.4f}, {q.x:.4f}")
        morceaux.append([code, [[round(y, 5), round(x, 5)] for x, y in p.exterior.coords[:-1]]])
    return morceaux


def main(args: list) -> int:
    if len(args) < 2 or len(args) % 2:
        raise SystemExit(__doc__)
    for ident, emprise in zip(args[::2], args[1::2]):
        t = lire_table()
        t[ident] = relever(*(float(v) for v in emprise.split(",")))
        TABLE.write_text(json.dumps({"source": "Limites de pays : © les contributeurs d'OpenStreetMap, ODbL 1.0 (outils/frontieres.py)",
                                     "stations": dict(sorted(t.items()))}, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
        print(ident, [(c, len(k)) for c, k in t[ident]])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
