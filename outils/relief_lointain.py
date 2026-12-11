#!/usr/bin/env python3
"""Relief lointain d'un relevé : les montagnes autour du relief détaillé, à maille large, pour l'horizon.

    relief_lointain.py RELEVE [--marge M] [--pas M]
    relief_lointain.py RELEVE --horizon        (silhouettes lointaines, maille 1 à 1,5 km : relief_horizon.*)

Portée de l'horizon, calculée pour le lieu : du plus haut point où l'on monte (arrivée de la plus haute remontée,
h_haut), on voit par-dessus le relief moyen alentour (médiane du relief relevé, h_ref) jusqu'à la distance de
l'horizon géométrique, réfraction comprise : D = √(2·R'·(h_haut − h_ref)), R' = 6 371 km / (1 − 0,13). Bornée à
80 km au moins (consigne de l'utilisateur, 09/12/2026 : « tu peux faire 80 km ») et 200 km au plus ; maille ≈ D/150.

Sans lui, le moteur prolonge le bord du relief détaillé à plat jusqu'à l'horizon (plaine blanche derrière les
sommets du bord). Écrit RELEVE/moteur/relief_lointain.f32 (rangées du nord au sud, flottants 32 bits petit-boutistes)
et RELEVE/moteur/relief_lointain.json ({"nx", "nz", "x0", "z0", "pas"} dans le repère du relevé), que la porte du
moteur lit à la place du bord prolongé. Source : relief mondial en tuiles (toutes frontières), au pas demandé.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from releve_station import M_PAR_DEGRE, Repere, bilineaire, relief_terrarium  # noqa: E402


def grille(dossier: Path) -> dict:
    """relief.grille ; l'ancien format carré ({"noeuds", "x0", "z0", "pas"}) rendu en {"nx", "nz", …}."""
    g = json.loads((dossier / "relief.grille").read_text())
    if "nx" not in g and "noeuds" in g:
        g["nx"] = g["nz"] = g["noeuds"]
    return g


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve")
    p.add_argument("--marge", type=float, default=30000.0, help="au-delà du relief détaillé, de chaque côté (m)")
    p.add_argument("--pas", type=float, default=200.0, help="maille (m)")
    p.add_argument("--horizon", action="store_true",
                   help="silhouettes lointaines (du Mont Blanc on voit le Léman, les Écrins, Lyon) : 190 km, maille 1,5 km")
    a = p.parse_args()
    dossier = Path(a.releve)
    nom = "relief_lointain"
    if a.horizon:
        nom = "relief_horizon"
        g0 = grille(dossier)
        rel = np.frombuffer((dossier / "relief.f32").read_bytes(), dtype="<f4")
        h_ref = float(np.median(rel[np.isfinite(rel)]))
        h_haut = h_ref
        for f in dossier.glob("*.json"):
            try:
                lg = json.loads(f.read_text(encoding="utf-8"))
                h_haut = max(h_haut, float(lg["altitude_aval"]) + float(lg["profil"][-1][1]))
            except (KeyError, ValueError, TypeError, IndexError):
                continue
        portee = min(max((2.0 * 7.32e6 * max(h_haut - h_ref, 0.0)) ** 0.5, 80000.0), 200000.0)
        a.pas = 1000.0 if portee <= 110000.0 else 1500.0
        # (portée comptée depuis le milieu du relief détaillé)
        demi = max(int(g0["nx"]), int(g0["nz"])) * float(g0["pas"]) / 2.0
        a.marge = max(portee - demi, 20000.0)
        print("horizon : point haut %.0f m, relief moyen %.0f m → portée %.0f km, maille %.0f m"
              % (h_haut, h_ref, portee / 1000.0, a.pas), file=sys.stderr)
    dossier = Path(a.releve)
    g = grille(dossier)
    st = json.loads((dossier / "station.json").read_text())
    repere = Repere(float(st["origine"]["lat"]), float(st["origine"]["lon"]))
    if not a.horizon and (not 50.0 <= a.pas <= 400.0 or not 1000.0 <= a.marge <= 60000.0):
        raise SystemExit("--pas de 50 à 400 m, --marge de 1 à 60 km")
    x_min = float(g["x0"]) - a.marge
    z_min = float(g["z0"]) - a.marge
    x_max = float(g["x0"]) + (int(g["nx"]) - 1) * float(g["pas"]) + a.marge
    z_max = float(g["z0"]) + (int(g["nz"]) - 1) * float(g["pas"]) + a.marge
    nx = int(np.ceil((x_max - x_min) / a.pas)) + 1
    nz = int(np.ceil((z_max - z_min) / a.pas)) + 1
    xs = x_min + np.arange(nx) * a.pas
    zs = z_min + np.arange(nz) * a.pas
    g_nord, g_ouest = repere.geo(xs[0] - a.pas, zs[0] - a.pas)
    g_sud, g_est = repere.geo(xs[-1] + a.pas, zs[-1] + a.pas)
    pas_lat, pas_lon = a.pas / 2 / M_PAR_DEGRE, a.pas / 2 / repere.m_lon
    # (zoom des tuiles : un pixel de tuile au plus égal à la demi-maille, sans dépasser 400 tuiles)
    zoom = 13
    while zoom > 8 and 40_075_000.0 * np.cos(np.radians(repere.lat)) / (256 * 2 ** (zoom - 1)) <= a.pas / 2:
        zoom -= 1
    brut = relief_terrarium(g_sud, g_ouest, g_nord, g_est, pas_lat, pas_lon, zoom)
    trous = ~np.isfinite(brut) | (brut < -500.0) | (brut > 9000.0)
    if trous.mean() > 0.2:
        raise SystemExit("relief lointain : %d %% sans donnée" % round(100 * trous.mean()))
    if trous.any():
        brut = brut.copy()
        brut[trous] = float(np.min(brut[~trous]))
    lats = repere.lat - zs / M_PAR_DEGRE
    lons = repere.lon + xs / repere.m_lon
    fy = (g_nord - lats) / pas_lat
    fx = (lons - g_ouest) / pas_lon
    h = bilineaire(brut, fx[None, :].repeat(nz, 0), fy[:, None].repeat(nx, 1)).astype("<f4")
    (dossier / "moteur").mkdir(exist_ok=True)
    (dossier / "moteur" / (nom + ".f32")).write_bytes(h.tobytes())
    (dossier / "moteur" / (nom + ".json")).write_text(
        json.dumps({"nx": nx, "nz": nz, "x0": x_min, "z0": z_min, "pas": a.pas}))
    print(json.dumps({"nx": nx, "nz": nz, "x0": x_min, "z0": z_min, "pas": a.pas, "min": float(h.min()), "max": float(h.max())}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
