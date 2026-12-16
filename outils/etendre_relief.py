#!/usr/bin/env python3
"""Élargit le relief d'un relevé sans refaire le relevé : bandes ajoutées à l'est, à l'ouest, au nord ou au sud.

    etendre_relief.py RELEVE [--est M] [--ouest M] [--nord M] [--sud M] [--source ign|terrarium] [--bande-exacte]

Le repère (origine du relevé) ne bouge pas : les remontées, pistes, bâtiments et édifices gardent leurs coordonnées.
Seuls changent relief.f32, relief.grille et le masque des pistes (moteur/pistes_masque.png), complété de vide pour
garder exactement la même correspondance pixel / mètre. Chaque bande est arrondie au multiple qui le permet.
--bande-exacte : chaque bande fait le nombre de cases demandé (arrondi à la case), le masque est complété d'un
nombre de pixels arrondi ; la correspondance pixel / mètre change alors un peu, l'écart le plus grand sur l'ancien
masque est donné (« decalage_masque_m ») et doit rester sous un pixel, sinon refus. Utile quand le multiple est
grand (Chamonix : 177 cases, 4,4 km, pour 2 km demandés).
Les hauteurs viennent de la même source que le relevé (IGN au pas du relief, valeur au centre de chaque case) ;
hors de France (IGN sans donnée), du relief mondial en tuiles. Une copie de l'ancien relief est gardée à côté
(relief.f32.avant-extension, relief.grille.avant-extension, pistes_masque.png.avant-extension, hors de moteur/).

Ensuite : refaire le paquet (cimes importer … --relief relief.f32,NX,NZ,X0,Z0,PAS).
"""
import argparse
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from releve_station import MASQUE_MAX, M_PAR_DEGRE, Repere, bilineaire, relief_ign, relief_terrarium  # noqa: E402


RACCORD = 40                   # cases sur lesquelles l'écart au bord de l'ancien relief s'éteint


def hauteurs(repere: Repere, xs: np.ndarray, zs: np.ndarray, pas: float, source: str) -> np.ndarray:
    """Relief aux nœuds (xs, zs) du repère, rangées du nord au sud ; même échantillonnage que releve_station."""
    g_nord, g_ouest = repere.geo(xs[0] - pas, zs[0] - pas)
    g_sud, g_est = repere.geo(xs[-1] + pas, zs[-1] + pas)
    pas_lat, pas_lon = pas / 2 / M_PAR_DEGRE, pas / 2 / repere.m_lon
    lats = repere.lat - zs / M_PAR_DEGRE
    lons = repere.lon + xs / repere.m_lon
    fy = (g_nord - lats) / pas_lat
    fx = (lons - g_ouest) / pas_lon

    def echantillon(brut):
        return bilineaire(brut, fx[None, :].repeat(len(zs), 0), fy[:, None].repeat(len(xs), 1))

    h = echantillon(relief_ign(g_sud, g_ouest, g_nord, g_est, pas_lat, pas_lon)) if source == "ign" else None
    trous = np.ones((len(zs), len(xs)), dtype=bool) if h is None else (~np.isfinite(h) | (h < -500.0) | (h > 9000.0))
    if trous.any():
        # (hors de France, ou bord de la couverture IGN : relief mondial en tuiles)
        t = echantillon(relief_terrarium(g_sud, g_ouest, g_nord, g_est, pas_lat, pas_lon))
        h = t if h is None else np.where(trous, t, h)
    return h.astype("<f4")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("releve")
    for cote in ("est", "ouest", "nord", "sud"):
        p.add_argument("--" + cote, type=float, default=0.0, help="largeur ajoutée de ce côté (m), au moins")
    p.add_argument("--source", choices=["ign", "terrarium"], default="")
    p.add_argument("--bande-exacte", action="store_true",
                   help="bandes au nombre de cases demandé ; marge du masque arrondie au pixel, décalage signalé")
    a = p.parse_args()
    dossier = Path(a.releve)
    g = json.loads((dossier / "relief.grille").read_text())
    st = json.loads((dossier / "station.json").read_text())
    nx, nz, x0, z0, pas = int(g["nx"]), int(g["nz"]), float(g["x0"]), float(g["z0"]), float(g["pas"])
    origine = st["origine"]
    repere = Repere(float(origine["lat"]), float(origine["lon"]))
    source = a.source or ("ign" if str(st.get("pays", "")).upper() == "FR" else "terrarium")
    relief = np.frombuffer((dossier / "relief.f32").read_bytes(), dtype="<f4").reshape(nz, nx)
    f_masque = dossier / "moteur" / "pistes_masque.png"
    masque = None
    if f_masque.is_file():
        from PIL import Image
        masque = Image.open(f_masque)
    # (pas des bandes : un nombre entier de pixels du masque pour un nombre entier de cases du relief)
    pas_x, pas_z = 1, 1
    if masque is not None:
        pas_x = (nx - 1) // math.gcd(masque.width, nx - 1)
        pas_z = (nz - 1) // math.gcd(masque.height, nz - 1)
    if a.bande_exacte:
        pas_x, pas_z = 1, 1

    def cases(m: float, q: int) -> int:
        return 0 if m <= 0 else q * math.ceil(m / pas / q)

    e, o, n, s = cases(a.est, pas_x), cases(a.ouest, pas_x), cases(a.nord, pas_z), cases(a.sud, pas_z)
    if e + o + n + s == 0:
        print("rien à ajouter")
        return 0
    nx2, nz2 = nx + e + o, nz + n + s
    x02, z02 = x0 - o * pas, z0 - n * pas
    if max(nx2, nz2) * pas > 60000.0:
        raise SystemExit("relief de plus de 60 km de côté")
    decalage_m = 0.0
    if masque is not None:
        # marges du masque en pixels : exactes au multiple, arrondies sinon (--bande-exacte)
        rx, rz = masque.width / (nx - 1), masque.height / (nz - 1)
        mo, me, mn, ms = round(o * rx), round(e * rx), round(n * rz), round(s * rz)
        w2, h2 = masque.width + mo + me, masque.height + mn + ms

        def ecart(m0, w, n_av, n_ap, w_n, debut):
            # écart (m) entre la place d'un pixel de l'ancien masque dans la nouvelle emprise et sa vraie place
            px = np.arange(w + 1, dtype="f8")
            return float(np.abs((m0 + px) * (n_ap - 1) / w_n - (debut + px * (n_av - 1) / w)).max() * pas)

        decalage_m = max(ecart(mo, masque.width, nx, nx2, w2, o), ecart(mn, masque.height, nz, nz2, h2, n))
        if decalage_m > pas * min(1.0 / rx, 1.0 / rz) + 1e-6:
            raise SystemExit("masque des pistes : décalage de %.1f m, plus d'un pixel" % decalage_m)
    xs = x02 + np.arange(nx2) * pas
    zs = z02 + np.arange(nz2) * pas
    neuf = np.empty((nz2, nx2), dtype="<f4")
    neuf[n:n + nz, o:o + nx] = relief
    # bandes : nord et sud sur toute la largeur, puis est et ouest entre elles
    if n:
        neuf[:n, :] = hauteurs(repere, xs, zs[:n], pas, source)
    if s:
        neuf[n + nz:, :] = hauteurs(repere, xs, zs[n + nz:], pas, source)
    if o:
        neuf[n:n + nz, :o] = hauteurs(repere, xs[:o], zs[n:n + nz], pas, source)
    if e:
        neuf[n:n + nz, o + nx:] = hauteurs(repere, xs[o + nx:], zs[n:n + nz], pas, source)
    # raccord : l'ancien relief a pu être recalé (relief au mètre) ; l'écart au bord, mesuré sur la première case
    # nouvelle prolongée, est reporté sur la bande et s'éteint sur RACCORD cases (sinon une marche le long du bord)
    k = np.clip(1.0 - np.arange(RACCORD) / RACCORD, 0.0, 1.0).astype("<f4")
    if e:
        d = neuf[n:n + nz, o + nx - 1] - (2.0 * neuf[n:n + nz, o + nx] - neuf[n:n + nz, o + nx + 1])
        r = min(RACCORD, e)
        neuf[n:n + nz, o + nx:o + nx + r] += d[:, None] * k[None, :r]
    if o:
        d = neuf[n:n + nz, o] - (2.0 * neuf[n:n + nz, o - 1] - neuf[n:n + nz, o - 2])
        r = min(RACCORD, o)
        neuf[n:n + nz, o - r:o] += d[:, None] * k[None, :r][:, ::-1]
    if n:
        d = neuf[n, :] - (2.0 * neuf[n - 1, :] - neuf[n - 2, :])
        r = min(RACCORD, n)
        neuf[n - r:n, :] += k[:r][::-1, None] * d[None, :]
    if s:
        d = neuf[n + nz - 1, :] - (2.0 * neuf[n + nz, :] - neuf[n + nz + 1, :])
        r = min(RACCORD, s)
        neuf[n + nz:n + nz + r, :] += k[:r][:, None] * d[None, :]
    for nom in ("relief.f32", "relief.grille"):
        if not (dossier / (nom + ".avant-extension")).exists():
            shutil.copy2(dossier / nom, dossier / (nom + ".avant-extension"))
    (dossier / "relief.f32").write_bytes(neuf.tobytes())
    (dossier / "relief.grille").write_text(json.dumps({"nx": nx2, "nz": nz2, "x0": x02, "z0": z02, "pas": pas}))
    if masque is not None:
        # (copie hors de moteur/ : tout fichier de ce dossier entre dans le paquet)
        if not (dossier / (f_masque.name + ".avant-extension")).exists():
            shutil.copy2(f_masque, dossier / (f_masque.name + ".avant-extension"))
        from PIL import Image
        m2 = Image.new(masque.mode, (w2, h2), 0)
        m2.paste(masque, (mo, mn))
        if max(m2.size) > MASQUE_MAX:
            # (même plafond que le relevé : l'image entière est réduite, elle couvre toujours toute l'emprise)
            k = MASQUE_MAX / max(m2.size)
            m2 = m2.resize((round(m2.width * k), round(m2.height * k)), Image.LANCZOS)
        m2.save(f_masque, optimize=True)
    print(json.dumps({"nx": nx2, "nz": nz2, "x0": x02, "z0": z02, "pas": pas, "ajoute_m": [e * pas, o * pas, n * pas, s * pas],
                      "source": source, "decalage_masque_m": round(decalage_m, 2)}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
