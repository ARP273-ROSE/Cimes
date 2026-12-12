#!/usr/bin/env python3
"""Relief lointain d'un relevé : les montagnes autour du relief détaillé, à maille large, pour l'horizon.

    relief_lointain.py RELEVE [--marge M] [--pas M] [--net] [--photo [--brut DOSSIER]]
    relief_lointain.py RELEVE --horizon        (silhouettes lointaines, maille 1 à 1,5 km : relief_horizon.*)

Portée de l'horizon, calculée pour le lieu : du plus haut point où l'on monte (arrivée de la plus haute remontée,
h_haut), on voit par-dessus le relief moyen alentour (médiane du relief relevé, h_ref) jusqu'à la distance de
l'horizon géométrique, réfraction comprise : D = √(2·R'·(h_haut − h_ref)), R' = 6 371 km / (1 − 0,13). Bornée à
80 km au moins (consigne de l'utilisateur, 09/12/2026 : « tu peux faire 80 km ») et 200 km au plus ; maille ≈ D/150.

Sans lui, le moteur prolonge le bord du relief détaillé à plat jusqu'à l'horizon (plaine blanche derrière les
sommets du bord). Écrit RELEVE/moteur/relief_lointain.f32 (rangées du nord au sud, flottants 32 bits petit-boutistes)
et RELEVE/moteur/relief_lointain.json ({"nx", "nz", "x0", "z0", "pas"} dans le repère du relevé), que la porte du
moteur lit à la place du bord prolongé. Source : relief mondial en tuiles (toutes frontières), au pas demandé.

--net : le moteur maille l'anneau au pas du relevé et jusqu'à son bord (« pas_moteur » dans le .json) ; sans lui,
il garde sa maille de 250 m sur 30 km. --photo : photo aérienne de l'anneau (moteur/relief_lointain_photo.jpg,
ligne 0 au nord, bords = bords de la grille) prise à la mosaïque Sentinel-2 sans nuages de 2016 (10 m, EOX, CC BY 4.0),
à la place de la teinte selon l'altitude ; --brut garde les réponses du service dans un dossier à part.
--fin MARGE (avec --net) : anneau à deux mailles — relief_lointain_fin.f32/.json au pas --pas-fin sur MARGE autour
du relief détaillé (et sa photo relief_lointain_fin_photo.jpg avec --photo), --pas au-delà jusqu'au bord.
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


WMS_S2 = ("https://tiles.maps.eox.at/wms?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:4326"
          "&LAYERS=s2cloudless&FORMAT=image/jpeg")
PHOTO_MAX = 4096          # px de côté : le moteur ne garde pas plus (relief_builder, _ortho_l)
PHOTO_PAS_MIN = 20.0      # m par pixel : la mosaïque est à 10 m
BLOC = 1024


def photo(repere, x0: float, z0: float, x1: float, z1: float, sortie: Path, brut: str | None,
          px_min: float = PHOTO_PAS_MIN) -> None:
    """Photo aérienne de [x0, x1] × [z0, z1] (repère du relevé, bords de l'image = ces bords), en blocs de BLOC px."""
    import io
    import time

    from PIL import Image
    from releve_station import chercher
    px = max((x1 - x0) / PHOTO_MAX, (z1 - z0) / PHOTO_MAX, px_min)
    w, h = int(round((x1 - x0) / px)), int(round((z1 - z0) / px))
    px_x, px_z = (x1 - x0) / w, (z1 - z0) / h
    image = Image.new("RGB", (w, h))
    if brut:
        Path(brut).mkdir(parents=True, exist_ok=True)
    for j in range(0, h, BLOC):
        for i in range(0, w, BLOC):
            bw, bh = min(BLOC, w - i), min(BLOC, h - j)
            nord, ouest = repere.geo(x0 + i * px_x, z0 + j * px_z)
            sud, est = repere.geo(x0 + (i + bw) * px_x, z0 + (j + bh) * px_z)
            octets = chercher("%s&BBOX=%.8f,%.8f,%.8f,%.8f&WIDTH=%d&HEIGHT=%d" % (WMS_S2, sud, ouest, nord, est, bw, bh))
            if brut:
                (Path(brut) / ("s2_%05d_%05d.jpg" % (j, i))).write_bytes(octets)
            morceau = Image.open(io.BytesIO(octets))
            if morceau.size != (bw, bh):
                raise SystemExit("photo : bloc de taille inattendue")
            image.paste(morceau.convert("RGB"), (i, j))
            time.sleep(0.2)
    image.save(sortie, "JPEG", quality=85)
    print("photo : %d × %d px, %.1f m/px, %d Ko" % (w, h, px_x, sortie.stat().st_size >> 10), file=sys.stderr)


def releve(g: dict, repere, marge: float, pas: float):
    """Relief mondial en tuiles sur la grille détaillée élargie de `marge` (m) de chaque côté, au pas `pas` (m)."""
    x_min = float(g["x0"]) - marge
    z_min = float(g["z0"]) - marge
    x_max = float(g["x0"]) + (int(g["nx"]) - 1) * float(g["pas"]) + marge
    z_max = float(g["z0"]) + (int(g["nz"]) - 1) * float(g["pas"]) + marge
    nx = int(np.ceil((x_max - x_min) / pas)) + 1
    nz = int(np.ceil((z_max - z_min) / pas)) + 1
    xs = x_min + np.arange(nx) * pas
    zs = z_min + np.arange(nz) * pas
    g_nord, g_ouest = repere.geo(xs[0] - pas, zs[0] - pas)
    g_sud, g_est = repere.geo(xs[-1] + pas, zs[-1] + pas)
    pas_lat, pas_lon = pas / 2 / M_PAR_DEGRE, pas / 2 / repere.m_lon
    # (zoom des tuiles : un pixel de tuile au plus égal à la demi-maille, sans dépasser 400 tuiles)
    zoom = 13
    while zoom > 8 and 40_075_000.0 * np.cos(np.radians(repere.lat)) / (256 * 2 ** (zoom - 1)) <= pas / 2:
        zoom -= 1
    brut = relief_terrarium(g_sud, g_ouest, g_nord, g_est, pas_lat, pas_lon, zoom, tuiles_max=1600)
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
    return h, x_min, z_min, nx, nz, xs, zs


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve")
    p.add_argument("--marge", type=float, default=30000.0, help="au-delà du relief détaillé, de chaque côté (m)")
    p.add_argument("--pas", type=float, default=200.0, help="maille (m)")
    p.add_argument("--horizon", action="store_true",
                   help="silhouettes lointaines (du Mont Blanc on voit le Léman, les Écrins, Lyon) : 190 km, maille 1,5 km")
    p.add_argument("--net", action="store_true", help="le moteur maille l'anneau au pas du relevé, jusqu'à son bord")
    p.add_argument("--photo", action="store_true", help="photo aérienne réduite de l'anneau (Sentinel-2 2016)")
    p.add_argument("--fin", type=float, default=0.0,
                   help="avec --net : anneau à deux mailles, fin sur cette marge (m) au pas --pas-fin, --pas au-delà")
    p.add_argument("--pas-fin", type=float, default=50.0, help="maille de l'anneau fin (m)")
    p.add_argument("--brut", help="dossier où garder les réponses du service de photo (données non vérifiées)")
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
    if a.fin and (a.horizon or not a.net or not 25.0 <= a.pas_fin <= a.pas / 2.0 or not 2000.0 <= a.fin <= a.marge - 2 * a.pas):
        raise SystemExit("--fin : avec --net, --pas-fin de 25 m à la moitié de --pas, marge fine de 2 km à --marge moins 2 mailles")
    h, x_min, z_min, nx, nz, xs, zs = releve(g, repere, a.marge, a.pas)
    (dossier / "moteur").mkdir(exist_ok=True)
    (dossier / "moteur" / (nom + ".f32")).write_bytes(h.tobytes())
    tete = {"nx": nx, "nz": nz, "x0": x_min, "z0": z_min, "pas": a.pas}
    if a.net and not a.horizon:
        tete["pas_moteur"] = a.pas
    if a.photo and not a.horizon:
        # (anneau à deux mailles : la photo de la couronne grossière n'a pas besoin de plus d'un pixel par quart de maille)
        photo(repere, xs[0], zs[0], xs[-1], zs[-1], dossier / "moteur" / "relief_lointain_photo.jpg", a.brut,
              a.pas / 4.0 if a.fin else PHOTO_PAS_MIN)
        tete["photo"] = True
    if a.fin:
        # anneau fin (relief_lointain_fin.f32 + .json, même format) : le moteur le maille à son pas près du relief
        # détaillé, et la couronne grossière au-delà (porte.gd, _deduire_3d)
        hf, xf, zf, nxf, nzf, xsf, zsf = releve(g, repere, a.fin, a.pas_fin)
        (dossier / "moteur" / "relief_lointain_fin.f32").write_bytes(hf.tobytes())
        tete_f = {"nx": nxf, "nz": nzf, "x0": xf, "z0": zf, "pas": a.pas_fin}
        if a.photo:
            photo(repere, xsf[0], zsf[0], xsf[-1], zsf[-1], dossier / "moteur" / "relief_lointain_fin_photo.jpg",
                  a.brut + "_fin" if a.brut else None)
            tete_f["photo"] = True
        (dossier / "moteur" / "relief_lointain_fin.json").write_text(json.dumps(tete_f))
        print(json.dumps(dict(tete_f, min=float(hf.min()), max=float(hf.max()))))
    (dossier / "moteur" / (nom + ".json")).write_text(json.dumps(tete))
    print(json.dumps({"nx": nx, "nz": nz, "x0": x_min, "z0": z_min, "pas": a.pas, "min": float(h.min()), "max": float(h.max())}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
