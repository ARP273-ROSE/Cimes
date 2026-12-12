#!/usr/bin/env python3
"""Relief lointain d'un relevé : les montagnes autour du relief détaillé, à maille large, pour l'horizon.

    relief_lointain.py RELEVE [--marge M] [--pas M] [--net] [--photo [--brut DOSSIER]] [--eau]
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
--eau : les tuiles mondiales portent le fond de certains lacs, surtout des retenues relevées à l'étiage (lac des Dix :
59 m sous son niveau ; le Léman, lui, y est plat à 371 m) — lac « vidé » au loin. Dans l'emprise des lacs et retenues
d'OpenStreetMap (natural=water, water=lake ou reservoir, au moins EAU_SURFACE_MIN ; © les contributeurs
d'OpenStreetMap, ODbL), le relief est remonté au niveau de l'eau, jamais abaissé :
niveau = « ele » du lac s'il s'accorde avec sa rive, sinon le bas des altitudes relevées sur sa rive. --eau-osm
rejoue une réponse enregistrée (avec --brut : gardée dans ce dossier, eau_osm.json). Les lacs corrigés sont listés
dans le .json (« eau » : niveau, surface, nombre de nœuds remontés).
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


EAU_SURFACE_MIN = 0.5e6    # m² : plus petit lac traité (25 nœuds d'une maille de 200 m)
EAU_ECART_ELE = 40.0       # m : au-delà de cet écart à la rive relevée, le « ele » du lac n'est pas cru
EAU_FIN = 4                # sous-mailles par maille pour l'emprise (contour du lac au quart de maille)


def anneaux(troncons: list) -> list:
    """Anneaux fermés faits de tronçons [(lat, lon), …] mis bout à bout (membres d'une relation multipolygone)."""
    restants = [list(t) for t in troncons if len(t) >= 2]
    faits = []
    while restants:
        cours = restants.pop()
        while cours[0] != cours[-1]:
            for k, t in enumerate(restants):
                if t[0] == cours[-1]:
                    cours += t[1:]
                elif t[-1] == cours[-1]:
                    cours += t[-2::-1]
                else:
                    continue
                restants.pop(k)
                break
            else:
                break
        if cours[0] == cours[-1] and len(cours) >= 4:
            faits.append(cours)
    return faits


def lacs_osm(repere, x0: float, z0: float, x1: float, z1: float, rejoue: str | None, brut: str | None) -> list:
    """Lacs et retenues d'OpenStreetMap touchant [x0, x1] × [z0, z1] : [{"id", "ele", "rives": [[(x, z)…]…],
    "iles": [...], "surface"}], rives et îles dans le repère du relevé, surface en m² (îles déduites)."""
    import time
    import urllib.parse

    from releve_station import OVERPASS, chercher
    nord, ouest = repere.geo(x0, z0)
    sud, est = repere.geo(x1, z1)
    # (longueur de rive d'au moins 2,5 km : un disque de EAU_SURFACE_MIN a 2,5 km de tour — écarte les mares au service)
    # (emprise dans le filtre et non en tête de demande : les rives qui sortent de l'emprise viennent entières)
    filtre = '["natural"="water"]["water"~"^(lake|reservoir)$"](if: length() > 2500)(%f,%f,%f,%f)' % (sud, ouest, nord, est)
    demande = "[out:json][timeout:180];(way%s;relation%s;);out geom;" % (filtre, filtre)
    osm = None
    if rejoue:
        osm = json.loads(Path(rejoue).read_bytes())
    for essai in range(0 if rejoue else 6):          # (service public, parfois saturé : on passe au miroir suivant)
        try:
            osm = json.loads(chercher(OVERPASS[essai % len(OVERPASS)], urllib.parse.urlencode({"data": demande}).encode(), 240.0))
            break
        except (OSError, ValueError) as e:
            print("eau : essai %d manqué (%s)" % (essai + 1, e), file=sys.stderr)
            time.sleep(10 + 10 * essai)
    if not isinstance(osm, dict):
        raise SystemExit("eau : aucun service n'a répondu")
    if brut and not rejoue:
        Path(brut).mkdir(parents=True, exist_ok=True)
        (Path(brut) / "eau_osm.json").write_text(json.dumps(osm), encoding="utf-8")

    def points(geometrie) -> list:
        return [(float(q["lat"]), float(q["lon"])) for q in geometrie or [] if isinstance(q, dict) and "lat" in q and "lon" in q]

    def surface(anneau: list) -> float:
        x = np.array([q[0] for q in anneau])
        z = np.array([q[1] for q in anneau])
        return 0.5 * abs(float(np.dot(x, np.roll(z, -1)) - np.dot(z, np.roll(x, -1))))

    lacs = []
    for e in sorted((e for e in osm.get("elements", []) if isinstance(e, dict)), key=lambda e: (str(e.get("type")), e.get("id", 0))):
        if e.get("type") == "way":
            rives, iles = anneaux([points(e.get("geometry"))]), []
        elif e.get("type") == "relation":
            membres = [m for m in e.get("members", []) if isinstance(m, dict) and m.get("type") == "way"]
            rives = anneaux([points(m.get("geometry")) for m in membres if m.get("role") != "inner"])
            iles = anneaux([points(m.get("geometry")) for m in membres if m.get("role") == "inner"])
        else:
            continue
        rives = [[repere.local(lat, lon) for lat, lon in r] for r in rives]
        iles = [[repere.local(lat, lon) for lat, lon in r] for r in iles]
        aire = sum(surface(r) for r in rives) - sum(surface(r) for r in iles)
        if not rives or aire < EAU_SURFACE_MIN:
            continue
        try:
            ele = float(str((e.get("tags") or {}).get("ele", "")).replace(",", ".").replace("m", "").strip())
        except ValueError:
            ele = None
        lacs.append({"id": "%s/%s" % (e["type"], e.get("id")), "ele": ele, "rives": rives, "iles": iles, "surface": aire})
    return lacs


def niveaux_eau(lacs: list, h: np.ndarray, xs: np.ndarray, zs: np.ndarray, pas: float) -> None:
    """Niveau de l'eau de chaque lac (« niveau », None hors de la grille) : son « ele » s'il est à moins de
    EAU_ECART_ELE de la médiane du relief relevé sur sa rive, sinon le premier décile de la rive (sur un modèle sans
    fond de lac la rive ne descend pas sous l'eau : le bas de la rive est le niveau ; avec fond, il reste en dessous)."""
    for lac in lacs:
        # (rive échantillonnée tous les `pas` au plus : un bord droit n'a que deux sommets)
        rive = np.concatenate([np.concatenate([np.linspace(p0, p1, int(np.hypot(p1[0] - p0[0], p1[1] - p0[1]) // pas) + 2)[:-1]
                                               for p0, p1 in zip(r[:-1], r[1:])]) for r in lac["rives"]])
        dedans = (rive[:, 0] >= xs[0]) & (rive[:, 0] <= xs[-1]) & (rive[:, 1] >= zs[0]) & (rive[:, 1] <= zs[-1])
        lac["niveau"] = None
        if dedans.sum() < 8:
            continue
        sur_rive = bilineaire(h, (rive[dedans, 0] - xs[0]) / pas, (rive[dedans, 1] - zs[0]) / pas)
        ele = lac["ele"]
        if ele is not None and abs(ele - float(np.median(sur_rive))) <= EAU_ECART_ELE:
            lac["niveau"], lac["source"] = float(ele), "ele"
        else:
            lac["niveau"], lac["source"] = float(np.percentile(sur_rive, 10)), "rive"


def remonter_eau(lacs: list, h: np.ndarray, xs: np.ndarray, zs: np.ndarray, pas: float) -> list:
    """Relief `h` remonté (en place) au niveau de l'eau dans l'emprise des lacs ; rend le compte rendu des lacs
    corrigés : [{"id", "niveau", "source", "surface_km2", "noeuds", "creux_max"}]."""
    from PIL import Image, ImageDraw
    nz, nx = h.shape
    faits = []
    for lac in lacs:
        if lac.get("niveau") is None:
            continue
        # emprise au quart de maille : un pixel sur EAU_FIN tombe sur un nœud
        toile = Image.new("L", ((nx - 1) * EAU_FIN + 1, (nz - 1) * EAU_FIN + 1), 0)
        dessin = ImageDraw.Draw(toile)
        for anneau_, v in [(r, 1) for r in lac["rives"]] + [(r, 0) for r in lac["iles"]]:
            dessin.polygon([((x - xs[0]) / pas * EAU_FIN, (z - zs[0]) / pas * EAU_FIN) for x, z in anneau_], fill=v)
        sous = (np.asarray(toile)[::EAU_FIN, ::EAU_FIN] > 0) & (h < lac["niveau"])
        if not sous.any():
            continue
        faits.append({"id": lac["id"], "niveau": round(lac["niveau"], 1), "source": lac["source"],
                      "surface_km2": round(lac["surface"] / 1e6, 2), "noeuds": int(sous.sum()),
                      "creux_max": round(float(lac["niveau"] - h[sous].min()), 1)})
        h[sous] = lac["niveau"]
    return faits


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
    p.add_argument("--brut", help="dossier où garder les réponses des services de photo et de lacs (données non vérifiées)")
    p.add_argument("--eau", action="store_true",
                   help="relief remonté au niveau de l'eau dans les lacs d'OpenStreetMap (fond de lac des tuiles mondiales)")
    p.add_argument("--eau-osm", help="avec --eau : réponse du service de lacs déjà enregistrée (rejouable sans réseau)")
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
    tete = {"nx": nx, "nz": nz, "x0": x_min, "z0": z_min, "pas": a.pas}
    lacs = []
    if a.eau or a.eau_osm:
        # (niveaux pris une fois, sur ce relevé : les mêmes pour l'anneau fin)
        lacs = lacs_osm(repere, xs[0], zs[0], xs[-1], zs[-1], a.eau_osm, a.brut)
        niveaux_eau(lacs, h, xs, zs, a.pas)
        h = h.copy()
        tete["eau"] = remonter_eau(lacs, h, xs, zs, a.pas)
        print("eau : %d lacs d'au moins %.1f km², %d remontés (%d nœuds)" % (
            len(lacs), EAU_SURFACE_MIN / 1e6, len(tete["eau"]), sum(l["noeuds"] for l in tete["eau"])), file=sys.stderr)
    (dossier / "moteur").mkdir(exist_ok=True)
    (dossier / "moteur" / (nom + ".f32")).write_bytes(h.tobytes())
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
        tete_f = {"nx": nxf, "nz": nzf, "x0": xf, "z0": zf, "pas": a.pas_fin}
        if lacs:
            hf = hf.copy()
            tete_f["eau"] = remonter_eau(lacs, hf, xsf, zsf, a.pas_fin)
        (dossier / "moteur" / "relief_lointain_fin.f32").write_bytes(hf.tobytes())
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
