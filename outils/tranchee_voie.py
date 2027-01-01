#!/usr/bin/env python3
"""Voie de funiculaire à l'air libre relevée au laser : profil des rails et terrain au mètre de sa tranchée.

Le relief d'une station est au pas de 25 m : ni la tranchée ni l'ouvrage d'une voie de 3 m de large n'y sont. Cet outil
lit le modèle de terrain LiDAR HD de l'IGN (donnée ouverte, 1 m) le long d'une voie droite et écrit un petit JSON :
  profil_rails  [[m en plan depuis l'aval, altitude des rails, altitude du sol sous l'axe], …] (réglage de la ligne)
  edifice       une pièce « relief » à bord fondu (EdificesDomaine) : le terrain au mètre de part et d'autre de la voie
à recopier dans outils/complements/STATION.json. Le sol est tenu GARDE sous les rails sur la largeur de la plateforme.

  tranchee_voie.py RELEVE.json SORTIE.json --station STATION.json --bas ALT --haut ALT [--de M --a M --evitement D0 D1]
"""
import argparse
import json
import math
import urllib.request

M_PAR_DEGRE = 111_320.0
URL = ("https://data.geopf.fr/wms-r?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap"
       "&LAYERS=IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93&STYLES=normal&CRS=EPSG:2154"
       "&BBOX={},{},{},{}&WIDTH={}&HEIGHT={}&FORMAT=image/x-bil;bits=32")
GARDE = 0.35          # rails au-dessus du sol de la tranchée (m)
DEMI_LARGEUR = 20     # terrain relevé de chaque côté de l'axe (m)
FONDU = 6.0           # bande où il rejoint le relief de la station (m)


def main() -> None:
    import numpy as np
    from pyproj import Transformer
    a = argparse.ArgumentParser()
    a.add_argument("releve"); a.add_argument("sortie")
    a.add_argument("--station", required=True)
    a.add_argument("--bas", type=float, required=True); a.add_argument("--haut", type=float, required=True)
    a.add_argument("--de", type=float, default=14.0); a.add_argument("--a", type=float, default=0.0)
    a.add_argument("--appui", type=float, nargs=2, default=(26.0, 12.0), help="profil tenu au laser de … m à … m du bout amont")
    a.add_argument("--evitement", type=float, nargs=2, default=(0.0, 0.0)); a.add_argument("--entraxe", type=float, default=0.0)
    a.add_argument("--lissage", type=float, default=3000.0, help="poids de la courbure")
    o = a.parse_args()
    d = json.load(open(o.releve, encoding="utf-8"))
    orig = json.load(open(o.station, encoding="utf-8"))["origine"]

    def monde(q):
        return np.array([(q[1] - orig["lon"]) * M_PAR_DEGRE * math.cos(math.radians(orig["lat"])), -(q[0] - orig["lat"]) * M_PAR_DEGRE])
    A, B = monde(d["aval"]), monde(d["amont"])
    L = float(np.hypot(*(B - A))); u = (B - A) / L; droite = np.array([-u[1], u[0]])
    T = Transformer.from_crs(4326, 2154, always_xy=True)

    def lambert(p):
        lon = orig["lon"] + p[..., 0] / (M_PAR_DEGRE * math.cos(math.radians(orig["lat"])))
        return np.stack(T.transform(lon, orig["lat"] - p[..., 1] / M_PAR_DEGRE), -1)
    E = lambert(np.stack([A, B]))
    x0, y0 = np.floor(E.min(0) - 60); x1, y1 = np.ceil(E.max(0) + 60)
    w, h = int(x1 - x0), int(y1 - y0)
    assert w * h < 4_000_000
    req = urllib.request.Request(URL.format(x0, y0, x1, y1, w, h), headers={"User-Agent": "python"})
    with urllib.request.urlopen(req, timeout=60) as rep:
        brut = rep.read(w * h * 4 + 1)
    assert len(brut) == w * h * 4, "réponse inattendue du service"
    Z = np.frombuffer(brut, "<f4").reshape(h, w)

    def sol(s, k):
        q = lambert(A + np.multiply.outer(s, u) + np.multiply.outer(k, droite))
        i = (y1 - q[..., 1]) - 0.5; j = (q[..., 0] - x0) - 0.5
        ii = np.floor(i).astype(int); jj = np.floor(j).astype(int); f, g = i - ii, j - jj
        return (Z[ii, jj] * (1 - g) + Z[ii, jj + 1] * g) * (1 - f) + (Z[ii + 1, jj] * (1 - g) + Z[ii + 1, jj + 1] * g) * f

    # profil : moindres carrés, courbure pénalisée, bouts imposés
    s = np.arange(0.0, L + 0.5, 1.0); s[-1] = L; n = len(s)
    axe = np.mean([sol(s, np.full(n, k)) for k in (-0.5, 0.0, 0.5)], 0)
    poids = ((s > o.appui[0]) & (s < L - o.appui[1])).astype(float)
    poids[0] = poids[-1] = 1e5
    cible = axe + GARDE; cible[0] = o.bas; cible[-1] = o.haut
    D = np.diff(np.eye(n), 2, axis=0)
    rails = np.linalg.solve(np.diag(poids) + o.lissage * D.T @ D, poids * cible)
    pente = np.gradient(rails, s)
    ec = (rails - cible)[poids == 1.0]
    print(f"voie {L:.1f} m, rails {rails[0]:.2f} -> {rails[-1]:.2f}, pente {pente.min()*100:.1f} à {pente.max()*100:.1f} %, "
          f"écart au laser {ec.min():+.2f} à {ec.max():+.2f} m, longueur des rails {np.hypot(np.diff(s), np.diff(rails)).sum():.1f} m")
    for k in range(0, 48, 6):
        print(f"  {k:3d} m : rails {rails[k]:.1f} ({pente[k]*100:.0f} %), sol {axe[k]:.1f}")

    # terrain : local x à droite en montant, -z vers l'amont ; premier rang au nord du repère (donc à l'amont)
    fin = o.a or L - 14.0
    nz = int(round(fin - o.de)) + 1; nx = 2 * DEMI_LARGEUR + 1
    ss = o.de + np.arange(nz)[::-1].astype(float); kk = np.arange(nx) - float(DEMI_LARGEUR)
    G, K = np.meshgrid(ss, kk, indexing="ij")
    H = sol(G, K)
    r = np.interp(G, s, rails) - GARDE
    dedans = np.zeros_like(ss)
    if o.evitement[1] > o.evitement[0]:
        dedans = np.clip(np.minimum(ss - o.evitement[0] + 12, o.evitement[1] + 12 - ss) / 12.0, 0, 1) * o.entraxe * 0.5
    demi = 1.6 + dedans[:, None]
    hors = np.maximum(np.abs(K) - demi, 0.0)
    avant = H.copy()
    H = np.minimum(H, r + hors * 1.2)                       # jamais au-dessus des rails ; talus à 50° au plus près
    print(f"terrain {nx} x {nz} m, recreusé de {float((avant - H).max()):.2f} m au plus, {int((avant - H > 0.3).sum())} points")
    bas = math.floor(float(H.min())) - 3.0
    c = A + u * (o.de + fin) * 0.5
    ed = {"cle": d["cle"] + "_tranchee", "nom": "Tranchée de la voie, " + d["nom"], "x": round(float(c[0]), 2), "z": round(float(c[1]), 2), "y": bas,
          "cap": round(math.degrees(math.atan2(u[0], -u[1])), 3),
          "pieces": [{"f": "relief", "c": [0.0, 0.0, 0.0], "pas": 1.0, "n": [nx, nz], "m": "sy_roche", "m_plat": "sy_neige", "solide": True,
                      "fondu": FONDU, "percer": [-DEMI_LARGEUR + 0.5, DEMI_LARGEUR - 0.5, -(nz - 1) / 2 + 0.5, (nz - 1) / 2 - 0.5],
                      "h": [round(float(v) - bas, 2) for v in H.ravel()]}]}
    pts = sorted(set(list(range(0, n - 1, 4)) + [n - 1]))
    json.dump({"profil_rails": [[round(float(s[k]), 1), round(float(rails[k]), 2), round(float(min(axe[k], rails[k] - GARDE)), 2)] for k in pts],
               "edifice": ed}, open(o.sortie, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
