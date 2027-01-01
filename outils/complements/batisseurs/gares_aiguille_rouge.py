"""Gares du téléphérique de l'Aiguille Rouge (Les Arcs, 1981 ; clé tph70_aiguille_rouge) : deux édifices, chacun dans le
repère de sa gare — origine au milieu des cabines à quai, niveau 0 au quai, +x à droite en montant, z vers l'aval.

Mesuré au LiDAR HD de l'IGN (2025) : quais (2 679,4 et 3 212,3 m), contours, tour, contrefiches, garde-corps, passerelle,
toit. Allure d'après des photographies publiques (consultées, rien n'en est copié). ESTIMÉ : intérieur et machinerie de la
gare basse, poulies et passage du tracteur, éclairage.
Le moteur ne pose que les câbles et les portillons (« quai_bati »). Usage : python3 <ce fichier> [complément.json] :
seuls les édifices « ar_tph_* » et les matières « ar_* » y sont remplacés, le reste du texte est gardé tel quel.
"""
import json
import math
import re
import sys
from pathlib import Path

LIGNE = "tph70_aiguille_rouge"
M_PAR_DEGRE = 111320.0
ORIGINE = (45.535, 6.745)
AVAL, AMONT = (45.554457, 6.8362138), (45.5516603, 6.8474821)
AVANCE, RECUL = 1.0, 7.0          # milieu des cabines à quai, depuis les deux bouts de la fiche
VOIE_AVAL, VOIE_AMONT = 8.7, 7.6  # entraxe des voies à chaque gare
MATIERES = {
    "ar_acier": {"c": [0.13, 0.135, 0.145], "rug": 0.55, "metal": 0.4},
    "ar_acier_gris": {"c": [0.36, 0.38, 0.40], "rug": 0.5, "metal": 0.5},
    "ar_galva": {"c": [0.62, 0.64, 0.66], "rug": 0.5, "metal": 0.6},
    "ar_treillis": {"c": [0.60, 0.62, 0.64, 0.28], "rug": 0.6, "metal": 0.3},
    "ar_caillebotis": {"c": [0.30, 0.31, 0.32], "rug": 0.8, "metal": 0.3},
    "ar_beton": {"c": [0.60, 0.59, 0.56], "rug": 0.92, "crepi": 2.4},
    "ar_sol": {"c": [0.42, 0.41, 0.40], "rug": 0.95},
    "ar_bois": {"c": [0.52, 0.42, 0.31], "rug": 0.9, "lames": 0.14},
    "ar_planches": {"c": [0.58, 0.50, 0.40], "rug": 0.9, "lames": 0.14, "couche": True},
    "ar_bois_rouge": {"c": [0.45, 0.13, 0.08], "rug": 0.85, "lames": 0.16},
    "ar_bardage": {"c": [0.085, 0.088, 0.095], "rug": 0.6, "metal": 0.25, "lames": 0.18},
    "ar_ecran": {"c": [0.10, 0.22, 0.42], "rug": 0.3, "emission": 0.8},
    "ar_noir": {"c": [0.05, 0.05, 0.055], "rug": 0.7},
    "ar_interieur": {"c": [0.70, 0.70, 0.68], "rug": 0.9},
    "ar_neige": {"c": [0.93, 0.95, 0.98], "rug": 0.95},
    "ar_roche": {"c": [0.40, 0.36, 0.31], "rug": 0.95},
    "ar_vitre": {"c": [0.35, 0.45, 0.52, 0.35], "rug": 0.1},
    "ar_lampe": {"c": [1.0, 0.95, 0.86], "rug": 0.5, "emission": 2.2},
    "ar_blanc": {"c": [0.92, 0.92, 0.92], "rug": 0.6},
    "ar_vert": {"c": [0.03, 0.42, 0.20], "rug": 0.6}, "ar_rouge": {"c": [0.75, 0.05, 0.06], "rug": 0.6},
    "ar_machine": {"c": [0.20, 0.30, 0.42], "rug": 0.5, "metal": 0.3},
    "ar_cable": {"c": [0.16, 0.15, 0.15], "rug": 0.6, "metal": 0.5},
}


class Gare:
    """Pièces posées en (x, y, d) : d croît vers l'amont."""

    def __init__(self):
        self.p = []

    def boite(self, m, x0, x1, y0, y1, d0, d1, **k):
        self.p.append({"f": "boite", "c": [r((x0 + x1) / 2), r(y0), r(-(d0 + d1) / 2)],
                       "t": [r(abs(x1 - x0)), r(y1 - y0), r(abs(d1 - d0))], "m": m, **k})

    def barre(self, m, a, b, e=0.16, h=None):
        """Profilé droit de a à b : section e × h (h dans le plan vertical) ; h = 0 : tube de rayon e."""
        q = {"f": "barre", "c": [r(a[0]), r(a[1]), r(-a[2])], "b": [r(b[0]), r(b[1]), r(-b[2])], "m": m}
        if h == 0:
            q["r"] = e
        else:
            q["r"] = r(min(e / 2, 4.0))
            q["t"] = [e, h or e]
        self.p.append(q)

    def prisme(self, m, pts, y0, h, dessus=None, **k):
        q = {"f": "prisme", "c": [0, r(y0), 0], "pts": [[r(v[0]), r(-v[1])] + [r(h2) for h2 in v[2:]] for v in pts],
             "h": r(h), "m": m, **k}
        if dessus:
            q["dessus"] = dessus
        self.p.append(q)

    def garde(self, *pts, y=0.0, h=1.38, plein="ar_treillis", m="ar_galva"):
        """Garde-corps le long d'une ligne brisée (x, d) : poteaux, deux lisses, panneau plein. 1,38 m (ESTIMÉ) : à pied, le skieur du jeu se
        hisse sur tout rebord de 1,25 m au plus et passait dans la fosse des cabines."""
        for (xa, da), (xb, db) in zip(pts, pts[1:]):
            l = math.hypot(xb - xa, db - da)
            n = max(1, round(l / 1.8))
            for k in range(n + 1):
                x, d = xa + (xb - xa) * k / n, da + (db - da) * k / n
                self.barre(m, (x, y, d), (x, y + h, d), 0.05)
            for v in (h, 0.12):
                self.barre(m, (xa, y + v, da), (xb, y + v, db), 0.05)
            cap = math.degrees(math.atan2(-(db - da), xb - xa))
            self.p.append({"f": "boite", "c": [r((xa + xb) / 2), r(y + 0.16), r(-(da + db) / 2)],
                           "t": [r(l), r(h - 0.22), 0.05], "cap": r(cap), "m": plein})

    def croix(self, m, a, b, c, d, e=0.10):
        """Deux diagonales d'un panneau a-b (bas) c-d (haut)."""
        self.barre(m, a, d, e)
        self.barre(m, b, c, e)

    def texte(self, t, x, y, d, vers, h, couleur=(1, 1, 1), lumineux=False):
        self.p.append({"f": "texte", "t": t, "c": [r(x), r(y), r(-d)], "vers": vers, "h": h,
                       "couleur": list(couleur), **({"lumineux": True} if lumineux else {})})

    def poulie(self, x, y, d, axe, ray, l, cote, style="roue", m="ar_acier_gris", rapport=1.0, r_cable=None):
        self.p.append({"f": "poulie", "c": [r(x), r(y), r(-d)], "axe": axe, "r": ray, "r_cable": r_cable or ray,
                       "rapport": rapport, "l": l, "style": style, "m": m, "ligne": LIGNE, "cote": cote})


def r(v):
    return round(float(v), 3)


SOL = json.loads((Path(__file__).resolve().parent.parent / "donnees" / "aiguille_rouge_sol.json").read_text(encoding="utf-8"))


def sol(gare, x, z):
    """Hauteur du terrain relevé au-dessus du quai (point le plus proche)."""
    s = SOL[gare]
    i, j = min(max(round(x - s["x0"]), 0), s["nx"] - 1), min(max(round(z - s["z0"]), 0), s["nz"] - 1)
    return s["h"][j * s["nx"] + i]


def terrain(g, gare, regle):
    """Terrain au mètre (MNT LiDAR HD, IGN) autour d'une gare, à la place du relief de la station (points tous les 25 m, 5 m
    sur PC) ; il le rejoint sur « fondu » m. regle(x, z, h) : hauteur retenue sous les planchers et devant les portes."""
    s = SOL[gare]
    hs = [round(regle(s["x0"] + k % s["nx"], s["z0"] + k // s["nx"], h) + 80.0, 2) for k, h in enumerate(s["h"])]
    xa, za = s["x0"], s["z0"]
    xb, zb = xa + s["nx"] - 1, za + s["nz"] - 1
    g.p.append({"f": "relief", "c": [(xa + xb) / 2, -80.0, (za + zb) / 2], "pas": 1.0, "n": [s["nx"], s["nz"]], "h": hs, "m": "ar_roche",
                "m_plat": "ar_neige", "fondu": s["fondu"], "percer": [xa, xb, za, zb], "solide": True})


def haut() -> list:
    g = Gare()
    # d de la fiche (LiDAR) → d du repère : + 7 ; x : + 0,12 (voies recentrées)
    D = lambda d: d + RECUL
    A, G, S = "ar_acier", "ar_acier_gris", "ar_caillebotis"
    e = 0.14                                    # épaisseur d'un quai
    pied = lambda x, d: sol("amont", x, -D(d))  # terrain sous un appui

    def regle(x, z, h):
        d = -z - RECUL
        if 14.0 <= d <= 21.0 and -10.0 <= x <= 6.0:          # sous la terrasse ; seuil de la sortie
            return min(h, -0.75) if x > -9.0 else min(max(h, -0.5), -0.33)
        if -11.0 <= d <= 15.0 and -8.5 <= x <= 7.5:          # sous les quais et la coursive
            return min(h, -0.7)
        return h
    terrain(g, "amont", regle)
    # --- quais en caillebotis : quai central, palier en travers, coursive de gauche, coursives d'entretien
    g.boite(S, -1.85, 1.85, -e, 0, D(-10), D(-2.5))
    for sx in (-1, 1):                          # seuils devant les portes (56 cm de vide jusqu'à la cabine : on y tombait) ; ESTIMÉ
        x0, x1 = sorted((sx * 1.85, sx * 2.30))
        g.boite(S, x0, x1, -e, 0, -0.95, 0.95)
    g.boite(S, -7.7, 6.6, -e, 0, D(-2.5), D(1.0))
    g.boite(S, -7.6, -5.4, -e, 0, D(1.0), D(15.0))
    for x0, x1 in ((-6.15, -5.75), (5.75, 6.15)):
        g.boite(S, x0, x1, -e, 0, D(-10), D(-2.5))
    for d in (-9.8, -7.4, -5.0, -2.7, 0.8):     # solives
        x = 1.8 if d < -2.6 else 7.0
        g.barre(A, (-x, -e - 0.13, D(d)), (x, -e - 0.13, D(d)), 0.12, 0.24)
    for x in (-1.7, 1.7):
        g.barre(A, (x, -e - 0.40, D(-10)), (x, -e - 0.40, D(1)), 0.16, 0.30)
    for x in (-7.5, -5.5):
        g.barre(A, (x, -e - 0.2, D(1)), (x, -e - 0.2, D(15)), 0.12, 0.36)
    # garde-corps ; devant les portes, ce sont les chaînettes du moteur
    for s in (-1, 1):
        g.garde((s * 1.80, D(-10)), (s * 1.80, D(-8.1)))
        g.garde((s * 1.80, D(-5.9)), (s * 1.80, D(-2.5)), (s * 5.8, D(-2.5)))
        g.garde((s * 6.15, D(-10)), (s * 6.15, D(-2.5)))
    g.garde((-1.80, D(-10)), (1.80, D(-10)))
    g.garde((-6.15, D(-2.5)), (-7.65, D(-2.5)), (-7.65, D(15)))
    g.garde((-5.4, D(1)), (-5.4, D(15)))
    g.garde((-5.4, D(1)), (5.2, D(1)))
    g.garde((6.15, D(-2.5)), (6.6, D(-2.5)), (6.6, D(-1.7)))
    # --- glissières de guidage évasées devant les fosses
    for x0, x1 in ((-5.85, -7.4), (-1.77, -1.0), (1.77, 1.0), (5.85, 7.4)):
        for y in (-0.55, -1.0):
            g.barre("ar_bois", (x0, y, D(-3)), (x0, y, D(-10)), 0.10, 0.22)
            g.barre("ar_bois", (x0, y, D(-10)), ((x0 + x1) / 2, y - 1.0, D(-12.3)), 0.10, 0.22)
            g.barre("ar_bois", ((x0 + x1) / 2, y - 1.0, D(-12.3)), (x1, y - 2.6, D(-14)), 0.10, 0.22)
    # --- piles sous le quai : quatre jambes inclinées, entretoises et croix
    for x in (-6.1, -1.62, 1.62, 6.1):
        g.barre(A, (x, pied(x, -4.5) + 0.3 if abs(x) > 3 else -3.1, D(-4.5 if abs(x) > 3 else -7)), (x, -e, D(-7.2)), 0.30)
    g.barre(A, (-6.1, -3.0, D(-6.6)), (6.1, -3.0, D(-6.6)), 0.24)
    g.barre(A, (-6.1, -7.0, D(-5.7)), (6.1, -7.0, D(-5.7)), 0.20)
    for s in (-1, 1):
        g.croix(A, (s * 6.1, -7.0, D(-5.7)), (s * 1.2, -7.0, D(-5.7)), (s * 6.1, -3.1, D(-6.6)), (s * 1.2, -3.1, D(-6.6)), 0.14)
        g.barre(A, (s * 6.1, -3.0, D(-6.6)), (s * 3.77, -3.3, D(0.3)), 0.16)
        g.boite("ar_beton", s * 6.1 - 0.7, s * 6.1 + 0.7, pied(s * 6.1, -4.5) - 1.2, pied(s * 6.1, -4.5) + 0.35, D(-5.3), D(-3.7))
    # --- tour : deux pans de charpente dans le plan des voies, reliés par des entretoises
    X = 3.77
    PX = VOIE_AMONT / 2
    for s in (-1, 1):
        x = s * X
        for d in (0.4, 1.7):
            g.barre(A, (x, -6.3, D(d)), (x, 13.6 if d > 1 else 11.6, D(d)), 0.26)
        for y0, y1 in ((-6.3, -3.3), (-3.3, 0), (2.9, 5.2), (5.2, 7.6), (7.6, 10.2)):
            g.barre(A, (x, y0, D(0.4)), (x, y1, D(1.7)), 0.09)
            g.barre(A, (x, y1, D(0.4)), (x, y1, D(1.7)), 0.09)
        g.boite("ar_beton", x - 1.0, x + 1.0, min(-8.4, pied(x, 0) - 1.0), -6.3, D(-0.4), D(2.6))
        # jambe de force qui passe derrière la cabine à quai, sous le sabot
        g.barre(A, (x, 0, D(-2.3)), (x, 9.0, D(-5.9)), 0.24)
        for y, d in ((3.0, -3.5), (5.2, -4.4), (7.4, -5.3)):
            g.barre(A, (x, y, D(d)), (x, y, D(0.4)), 0.12)
        g.barre(A, (x, 3.0, D(-3.5)), (x, 5.2, D(0.4)), 0.09)
        g.barre(A, (x, 5.2, D(-4.4)), (x, 7.4, D(0.4)), 0.09)
        g.barre(A, (x, 7.4, D(-5.3)), (x, 10.2, D(0.4)), 0.09)
        # contrefiche arrière : deux membrures et leur treillis, jusqu'au massif
        h0, h1 = (x, 11.6, D(0.6)), (x, 0.6, D(9.8))
        b0, b1 = (x, 11.9, D(2.0)), (x, 0.6, D(11.4))
        g.barre(G, h0, h1, 0.18)
        g.barre(G, b0, b1, 0.18)
        for k in range(9):
            t0, t1 = k / 9, (k + 1) / 9
            u, v = (h0, b0) if k % 2 == 0 else (b0, h0)
            ub, vb = (h1, b1) if k % 2 == 0 else (b1, h1)
            g.barre(G, [u[i] + (ub[i] - u[i]) * t0 for i in range(3)], [v[i] + (vb[i] - v[i]) * t1 for i in range(3)], 0.07)
        # sabot : poutre courbe sous les deux porteurs, entre les bras de la suspente
        n = len(SELLE) - 1
        for k in range(n):
            (da, ya), (db, yb) = SELLE[k], SELLE[k + 1]
            g.barre("ar_noir", (s * PX, ya - 0.36, da), (s * PX, yb - 0.36, db), 0.78, 0.55)
            if k < n - 1:
                g.barre(A, (s * PX, ya - 0.95, da), (s * PX, yb - 0.95, db), 0.30, 0.70)
        # coursive d'entretien au-dedans du sabot, chandelle et mât de tête
        for k in range(0, n - 1, 2):
            (da, ya), (db, yb) = SELLE[k], SELLE[min(k + 2, n)]
            g.barre(G, (s * 2.7, ya - 0.3, da), (s * 2.7, yb - 0.3, db), 0.55, 0.06)
            g.barre(G, (s * 2.42, ya + 0.75, da), (s * 2.42, yb + 0.75, db), 0.05)
        g.barre(A, (x, 11.6, D(1.0)), (x, 14.3, D(1.0)), 0.34)
        g.boite(G, x - 0.45, x + 0.45, 14.1, 14.35, D(0.3), D(1.9))
        g.barre(G, (x, 14.0, D(1.0)), (0, 11.7, D(1.0)), 0.10)
    # entretoises d'une voie à l'autre (niveaux et croix du relevé)
    for y, d in ((3.1, -3.4), (6.5, -4.9), (9.9, -5.9), (3.7, 1.0), (7.6, 1.0), (11.6, 1.0), (11.6, -1.6), (-3.3, 0.6)):
        g.barre(A, (-X, y, D(d)), (X, y, D(d)), 0.18)
    g.croix(A, (-X, 3.8, D(-4.0)), (X, 3.8, D(-4.0)), (-X, 6.4, D(-4.9)), (X, 6.4, D(-4.9)))
    g.croix(A, (-X, 6.6, D(-4.9)), (X, 6.6, D(-4.9)), (-X, 9.9, D(-5.9)), (X, 9.9, D(-5.9)))
    g.croix(A, (-X, 7.7, D(1.0)), (X, 7.7, D(1.0)), (-X, 11.5, D(1.0)), (X, 11.5, D(1.0)))
    g.croix(A, (-X, 3.8, D(1.0)), (X, 3.8, D(1.0)), (-X, 7.5, D(1.0)), (X, 7.5, D(1.0)))
    g.croix(A, (-X, -6.2, D(0.6)), (X, -6.2, D(0.6)), (-X, -3.4, D(0.6)), (X, -3.4, D(0.6)), 0.14)
    # (rien d'une voie à l'autre devant d = −6,5 : les bras de la suspente y passent, les sabots sont en porte-à-faux)
    g.boite(S, -3.4, 3.4, 11.62, 11.7, D(-1.6), D(1.2), solide=False)      # plate-forme de tête
    for d in (-1.6, 1.2):
        g.barre("ar_galva", (-3.4, 12.7, D(d)), (3.4, 12.7, D(d)), 0.05)
    # échelle de la tour
    for x in (-2.95, -2.5):
        g.barre(G, (x, 0, D(0.4)), (x, 11.6, D(0.4)), 0.05)
    for k in range(1, 23):
        g.barre(G, (-2.95, k * 0.5, D(0.4)), (-2.5, k * 0.5, D(0.4)), 0.03)
    # --- massif d'ancrage : contrepoids de béton en gradin et tommes
    g.prisme("ar_beton", [(-5.2, D(2.8), 0.6), (5.2, D(2.8), 0.6), (5.2, D(6.0), 5.0), (-5.2, D(6.0), 5.0)], -8.4, 1.0)
    g.prisme("ar_beton", [(-5.2, D(6.0), 5.0), (5.2, D(6.0), 5.0), (5.2, D(10.0), 6.4), (-5.2, D(10.0), 6.4)], -8.4, 1.0)
    g.boite("ar_beton", -5.2, 5.2, -4.0, 0.0, D(10.0), D(13.0))
    g.prisme("ar_beton", [(-1.7, D(3.4)), (1.7, D(3.4)), (1.0, D(4.6)), (-1.0, D(4.6))], -1.0, 5.0)
    for x in (-4.5, -3.4, 3.4, 4.5):                                     # attaches des porteurs
        g.barre("ar_galva", (x, 0.0, D(12.1)), (x, 1.15, D(11.4)), 0.17, 0)
    # --- poulies de renvoi du tracteur, face à l'amont, au milieu de la tour
    for s in (-1, 1):
        g.poulie(s * 2.05, 4.3, D(2.4), [0, 0, 1], 1.55, 0.22, s, rapport=float(s))
        g.barre(G, (s * 2.05, 4.3, D(1.7)), (s * 2.05, 4.3, D(2.8)), 0.14, 0)
    g.barre(A, (-X, 4.3, D(1.9)), (X, 4.3, D(1.9)), 0.20)
    # --- terrasse, sortie, passerelle panoramique (2018)
    g.boite("ar_planches", -9.0, 5.0, -0.44, -0.30, D(15), D(20))
    for x in (-1.6, 2.2):                                                # tables de pique-nique (photos)
        g.boite("ar_blanc", x - 0.95, x + 0.95, 0.40, 0.47, D(17.2), D(17.9))
        for d in (16.75, 18.35):
            g.boite("ar_blanc", x - 0.95, x + 0.95, 0.10, 0.16, D(d) - 0.15, D(d) + 0.15)
        for dx in (-0.7, 0.7):
            g.barre("ar_acier_gris", (x + dx, -0.3, D(17.55)), (x + dx, 0.40, D(17.55)), 0.08)
            g.barre("ar_acier_gris", (x + dx, 0.05, D(16.75)), (x + dx, 0.05, D(18.35)), 0.06)
    for x in (-7.62, -5.44):                                             # écrans noirs de la coursive (photos)
        g.boite("ar_noir", x - 0.03, x + 0.03, 0.02, 2.25, D(4.0), D(8.5))
    g.boite("ar_beton", -9.0, 5.0, -3.6, -0.46, D(15.3), D(19.8))
    g.garde((-5.4, D(15)), (5.0, D(15)), (5.0, D(20)), y=-0.3, plein="ar_bois_rouge")
    g.garde((-7.65, D(15)), (-9.0, D(15)), y=-0.3, plein="ar_bois_rouge")
    g.boite(S, -7.6, -5.4, -0.31, -0.15, D(14.9), D(15.3))
    passerelle(g, (6.3, D(-0.4)), (21.0, D(15.0)), True)
    passerelle(g, (13.4, D(12.2)), (23.0, D(4.5)), False)
    for x, d in ((10.5, 4.0), (14.6, 8.6), (19.0, 13.0)):
        for s in (-1, 1):
            y = min(sol("amont", x + s * 0.8, -D(d - s * 0.8)) - 0.6, -0.9)
            g.barre(A, (x + s * 0.8, y, D(d - s * 0.8)), (x + s * 0.8, -0.3, D(d - s * 0.8)), 0.20)
    # --- panneau de sortie, téléphone de quai, projecteurs
    for x in (-7.5, -5.5):
        g.barre("ar_galva", (x, 0, D(4.0)), (x, 2.75, D(4.0)), 0.07)
    g.boite("ar_blanc", -7.55, -5.45, 2.3, 2.72, D(3.97), D(4.03), solide=False)
    g.boite("ar_vert", -6.85, -6.5, 2.34, 2.68, D(3.95), D(4.05), solide=False)
    g.boite("ar_rouge", -6.48, -6.13, 2.34, 2.68, D(3.95), D(4.05), solide=False)
    g.texte("SORTIE", -7.18, 2.42, D(3.955), 90, 0.17, (0.1, 0.1, 0.1))
    g.boite("ar_blanc", -1.0, 1.0, 1.95, 2.45, D(0.32), D(0.36), solide=False)
    g.texte("AIGUILLE ROUGE", 0, 2.2, D(0.31), 90, 0.17, (0.75, 0.05, 0.06))
    g.texte("3226 m", 0, 1.99, D(0.31), 90, 0.15, (0.1, 0.1, 0.1))
    for x in (-3.6, 0.0, 3.6):
        g.boite("ar_lampe", x - 0.30, x + 0.30, 2.86, 2.95, D(-3.5), D(-3.3), solide=False)
    for x in (-X, X):
        g.boite("ar_lampe", x - 0.2, x + 0.2, 11.3, 11.42, D(-1.9), D(-1.7), solide=False)
    # trajet à pied : du quai central à la terrasse
    g.p.append({"f": "chemin", "c": [0, 0, 0], "nom": "Aiguille Rouge : quai du haut, terrasse",
                "pts": [[x, y, r(-D(d))] for x, y, d in ((0, 0, -7), (0, 0, -1), (-6.5, 0, -0.8), (-6.5, 0, 14.6), (-6.5, -0.3, 17.5), (-8.6, -0.3, 19.0), (-11.0, -0.4, 19.0))]})
    return g.p


def passerelle(g, a, b, debut):
    """Passerelle droite de 2,3 m de large, en caillebotis, garde-corps des deux côtés."""
    l = math.hypot(b[0] - a[0], b[1] - a[1])
    u = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
    n = (-u[1], u[0])
    cap = math.degrees(math.atan2(-u[1], u[0]))
    y = -0.02 if debut else -0.035
    g.p.append({"f": "boite", "c": [r((a[0] + b[0]) / 2), r(y - 0.12), r(-(a[1] + b[1]) / 2)], "t": [r(l), 0.12, 2.3], "cap": r(cap), "m": "ar_caillebotis"})
    q = lambda t, s: (a[0] + u[0] * t + n[0] * s, a[1] + u[1] * t + n[1] * s)
    for s in (-1.12, 1.12):
        # (ouvert au départ et au croisement des deux branches)
        coupes = [(1.6, 13.0), (16.6, l)] if debut else [(1.7, l)]
        if debut and s > 0:
            coupes = [(1.6, l)]
        for t0, t1 in coupes:
            g.garde(q(t0, s), q(t1, s), y=y)
        p0, p1 = q(0.3, s), q(l, s)
        g.barre("ar_acier", (p0[0], y - 0.32, p0[1]), (p1[0], y - 0.32, p1[1]), 0.14, 0.38)
    g.garde(q(l, -1.12), q(l, 1.12), y=y)


Y_DEV = 3.78                      # gare basse : dessus de la poulie qui dévie le tracteur (d = −9,55)


# Selle du haut (repère de la gare) : dessus de la poutre, sous l'axe des porteurs ; recul des points donnés au moteur
SELLE = []
FOND_PORTEUR_AMONT = [[2.5], [4.0, 11.13], [5.5, 11.72], [7.0, 11.98], [8.2, 11.85], [9.4, 11.2], [18.6, 1.0]]


def selle(pente_amont, H):
    SELLE.clear()
    SELLE.extend([(d, H + pente_amont * d - 0.05) for d in (-3.2, -1.4, 0.6, 2.4)])
    SELLE.extend([(q[0], q[1] - 0.05) for q in FOND_PORTEUR_AMONT[1:6]])


def bas() -> list:
    g = Gare()
    # d de la fiche → d du repère : − 1 ; x : + 0,68 (voies recentrées)
    D = lambda d: d - AVANCE
    V = VOIE_AVAL / 2
    A, B, T = "ar_acier", "ar_beton", "ar_bardage"
    XG, XD = -7.7, 7.0                          # murs
    DF = 5.0                                    # front (d de la fiche)
    toit = lambda d: 3.6 + 11.0 * (d + 21.0) / 27.0          # sous-face du toit au-dessus du quai (2 683 → 2 694 m)
    # contour (LiDAR) : flancs droits, fond en pointe — la façade d'entrée va en biais de P à Q, le retour de Q à R
    P, Q, R = (XG, -17.0), (3.9, -22.6), (XD, -17.5)
    LF = math.hypot(Q[0] - P[0], Q[1] - P[1])
    u = ((Q[0] - P[0]) / LF, (Q[1] - P[1]) / LF)
    n = (u[1], -u[0])                           # vers la place (dehors)
    ici = lambda t, o: (P[0] + u[0] * t + n[0] * o, P[1] + u[1] * t + n[1] * o)
    capf = math.degrees(math.atan2(-u[1], u[0]))
    vf = math.degrees(math.atan2(-n[1], n[0]))

    def pan(m, contour, bas_, haut_, **k):      # volume entre deux surfaces (hauteurs au-dessus du quai, par sommet), base à −8
        pts = [(x, D(d), haut_(x, d) + 8.0, bas_(x, d) + 8.0) for x, d in contour]
        g.prisme(m, pts, -8.0, 1.0, **k)

    def facade(m, t0, t1, o0, o1, y0, y1, **k):  # pièce droite de la façade d'entrée, de t0 à t1, entre deux retraits
        c = ici((t0 + t1) / 2, (o0 + o1) / 2)
        g.p.append({"f": "boite", "c": [r(c[0]), r(y0), r(-D(c[1]))], "t": [r(t1 - t0), r(y1 - y0), r(abs(o1 - o0))], "cap": r(capf), "m": m, **k})

    plat = lambda y: (lambda x, d: y)
    sous = lambda x, d: toit(d)
    # --- sols : hall et quai central à l'étage du quai, fosses ouvertes sur le vide
    pan("ar_sol", [P, Q, R, (XD, -2.6), (XG, -2.6)], plat(-0.4), plat(0.0))
    g.boite("ar_sol", -2.4, 2.4, -0.4, 0, D(-2.6), D(4.6))
    g.boite("ar_sol", XG, -6.3, -0.4, 0, D(-2.6), D(4.6))
    g.boite("ar_sol", 6.3, XD, -0.4, 0, D(-2.6), D(4.6))
    g.boite(B, XG, XD, -4.2, -3.8, D(-3.0), D(11.0))
    g.boite(B, XG, XD, -4.2, -0.4, D(-3.0), D(-2.6))
    g.boite(B, -2.3, 2.3, -3.8, -0.4, D(-2.6), D(4.5))
    g.boite(B, XG, -6.35, -3.8, -0.4, D(-2.6), D(4.5))
    g.boite(B, 6.35, XD, -3.8, -0.4, D(-2.6), D(4.5))
    # étage bas (le terrain est 5 m plus bas à droite) : soubassement creux, salle des machines dessous le hall
    g.boite(B, XG, XD, -7.0, -4.1, D(-17.0), D(-3.0))
    g.boite(B, XG, XG + 0.3, -4.1, -0.4, D(-17.0), D(-3.0))
    pan(B, [P, Q, R], plat(-7.0), plat(-0.4))
    g.boite(B, XG, XD, -6.5, -4.2, D(-3.0), D(10.9))

    def regle(x, z, h):
        d = -z + AVANCE
        t, o = (x - P[0]) * u[0] + (d - P[1]) * u[1], (x - P[0]) * n[0] + (d - P[1]) * n[1]
        if XG - 0.3 < x < XD + 0.3 and o < 0.0 and d < 11.0 and (x < Q[0] or d > Q[1] + (x - Q[0]) * 1.65):
            bord = min(x - XG, -o) if d < -3.0 else min(x - XG, 9.0)
            if bord < 1.2 and d < 3.0:                       # (la pente vers le sous-sol reste derrière le mur)
                return min(h, -0.12 if d < -3.0 else -0.5)
            return min(h, -4.3 if d < -3.0 else -4.05)        # sous la gare
        if 0.0 <= o < 7.0 and -3.0 < t < 10.0 and h > -2.0:   # devant l'entrée : de plain-pied
            return h + (-0.05 - h) * min(1.0, (7.0 - o) / 3.5)
        if -14.0 < x <= XG - 0.3 and -11.0 < d < -2.5 and h > -2.0:
            return h + (-0.05 - h) * min(1.0, (x + 14.0) / 3.5)
        return h
    terrain(g, "aval", regle)
    for s in (-1, 1):
        g.garde((s * 2.35, D(-2.6)), (s * 2.35, D(-0.1)))
        g.garde((s * 2.35, D(2.1)), (s * 2.35, D(4.5)))
        g.garde((s * 2.35, D(-2.65)), (s * 6.35, D(-2.65)))
        g.garde((s * 6.35, D(-2.65)), (s * 6.35, D(4.5)))
    g.garde((-2.35, D(4.5)), (2.35, D(4.5)))
    g.garde((-6.35, D(4.5)), (XG + 0.2, D(4.5)))
    for x0, x1 in ((-6.38, -7.9), (-2.32, -1.2), (2.32, 1.2), (6.38, 7.9)):
        for y in (-0.55, -1.05):
            g.barre("ar_bois", (x0, y, D(-2.4)), (x0, y, D(4.6)), 0.10, 0.22)
            g.barre("ar_bois", (x0, y, D(4.6)), ((x0 + x1) / 2, y, D(7.0)), 0.10, 0.22)
            g.barre("ar_bois", ((x0 + x1) / 2, y, D(7.0)), (x1, y, D(9.0)), 0.10, 0.22)
            g.barre(A, ((x0 + x1) / 2, -3.8, D(7.0)), ((x0 + x1) / 2, y, D(7.0)), 0.14)
    # --- murs bardés de noir, dessus en pente, relevés de 1,3 m au-dessus du toit
    rive = lambda x, d: toit(d) + 1.35
    flanc = lambda x0, x1, d0, d1, y0, m=T: pan(m, [(x0, d0), (x1, d0), (x1, d1), (x0, d1)], plat(y0), rive)
    G0 = XG - 0.3
    flanc(G0, XG, -17.0, -12.5, 3.6)                            # au-dessus du vitrage de l'angle
    flanc(G0, XG, -12.5, -9.4, -0.6)
    flanc(G0, XG, -9.4, -4.0, 3.0)                              # passage vers la place
    flanc(G0, XG, -4.0, DF, -3.9)
    flanc(XD, XD + 0.3, -17.5, -14.0, -5.2)
    flanc(XD, XD + 0.3, -14.0, -6.0, -1.3)                      # au-dessus des fenêtres de la salle des machines
    flanc(XD, XD + 0.3, -6.0, DF, -5.2)
    g.boite(T, XD, XD + 0.3, -5.2, -2.9, D(-14.0), D(-6.0))
    g.boite("ar_vitre", XD + 0.10, XD + 0.16, -2.9, -1.3, D(-14.0), D(-6.0))
    for d in (-12.0, -10.0, -8.0):
        g.boite("ar_noir", XD + 0.05, XD + 0.24, -2.9, -1.3, D(d) - 0.05, D(d) + 0.05)
    g.boite("ar_acier_gris", XD + 0.30, XD + 0.34, -4.7, -2.6, D(-5.4), D(-4.4))           # porte de service
    pan(T, [Q, (Q[0] + 0.25, Q[1] - 0.2), (XD + 0.3, -17.6), (XD, -17.4)], plat(-5.2), rive)
    # vitrage de l'angle, poteau
    g.boite("ar_vitre", XG - 0.18, XG - 0.12, 0, 3.6, D(-16.9), D(-12.5))
    for k in range(5):
        g.boite("ar_noir", G0, XG, 0, 3.6, D(-16.98 + k * 1.1), D(-16.86 + k * 1.1))
    for d in (-9.3, -4.1):
        g.boite("ar_noir", G0 + 0.02, XG, 0, 3.0, D(d) - 0.12, D(d) + 0.12)
    # --- façade d'entrée en biais (photos) : bandeau noir en pente, dessous qui descend de 3,7 à 1,3 m, enseigne sur un
    # panneau noir, écran, passage ouvert, mur clair en retrait
    pan(T, [ici(-0.1, 0.0), ici(LF + 0.1, 0.0), ici(LF + 0.1, 0.3), ici(-0.1, 0.3)],
        lambda x, d: 3.7 - 2.4 * (P[1] - d) / (P[1] - Q[1]), lambda x, d: toit(d) + 1.35)
    facade("ar_noir", 0.0, 0.25, -0.3, 0.0, 0, 3.6)
    facade("ar_noir", 0.9, 4.0, -0.75, -0.6, 0, 3.05)
    facade("ar_ecran", 1.35, 3.55, -0.6, -0.56, 0.95, 2.15, solide=False)
    facade("ar_noir", 8.3, 8.5, -1.0, -0.8, 0, 2.0)
    pan("ar_blanc", [ici(8.5, -1.0), ici(LF - 0.7, -1.0), ici(LF - 0.7, -0.8), ici(8.5, -0.8)], plat(0.0), lambda x, d: toit(d))
    c = ici(2.45, -0.57)
    g.texte("Aiguille Rouge", c[0], 2.42, D(c[1]), vf, 0.34, (0.95, 0.95, 0.95), True)
    # --- toit d'un seul pan, neige
    pan("ar_noir", [P, Q, R, (XD, 6.0), (XG, 6.0)], sous, lambda x, d: toit(d) + 0.3)
    pan("ar_neige", [(XG + 0.15, -16.8), (Q[0], -22.0), (XD - 0.2, -17.3), (XD - 0.2, 3.4), (XG + 0.4, 2.2)], lambda x, d: toit(d) + 0.3, lambda x, d: toit(d) + 0.62)
    g.boite(T, G0, XD + 0.3, toit(6.0) - 0.9, toit(6.0) + 1.0, D(5.95), D(6.25), solide=False)
    for d in (-16.0, -11.0, -6.0, -1.0, 3.8):                  # portiques de charpente
        for x in (XG + 0.18, XD - 0.18):
            g.boite(A, x - 0.14, x + 0.14, 0, toit(d) - 0.05, D(d) - 0.14, D(d) + 0.14)
        g.barre(A, (XG, toit(d) - 0.25, D(d)), (XD, toit(d) - 0.25, D(d)), 0.20, 0.42)
    # --- ancrage des porteurs : tambours de béton au bout du hall, derrière une barrière (ESTIMÉ)
    for s in (-1, 1):
        g.boite(B, s * V - 0.8, s * V + 0.8, 0, 2.2, D(-13.4), D(-11.6))
        for dx in (-0.275, 0.275):
            g.barre("ar_galva", (s * V + dx, 2.75, D(-11.95)), (s * V + dx, 2.2, D(-12.9)), 0.14, 0)
        # tracteur : poulie de déviation, il plonge par une trémie vers la salle des machines
        g.poulie(s * V, Y_DEV - 0.75, D(-9.55), [1, 0, 0], 0.75, 0.14, s)
        g.barre(A, (s * V - 0.5, Y_DEV - 0.75, D(-9.55)), (s * V + 0.5, Y_DEV - 0.75, D(-9.55)), 0.10)
        for dx in (-0.5, 0.5):
            g.barre(A, (s * V + dx, 0, D(-9.55)), (s * V + dx, Y_DEV - 0.6, D(-9.55)), 0.16)
        g.boite("ar_noir", s * V - 0.2, s * V + 0.2, 0.0, 0.03, D(-10.6), D(-10.0), solide=False)
        for da, db in ((-9.0, -9.0), (-13.5, -13.5)):
            g.garde((s * 3.3, D(da)), (s * 5.4, D(db)))
        g.garde((s * 3.3, D(-13.5)), (s * 3.3, D(-9.0)))
        g.garde((s * 5.4, D(-13.5)), (s * 5.4, D(-9.0)))
        # --- salle des machines, à l'étage bas (ESTIMÉ) : poulie motrice, réducteur, moteur
        g.poulie(s * V, -2.35, D(-11.6), [1, 0, 0], 1.25, 0.24, s)
        g.poulie(s * (V - 0.75), -2.35, D(-11.6), [1, 0, 0], 0.13, 1.9, s, style="arbre", r_cable=1.25)
        g.boite("ar_machine", s * 2.45 - 0.55, s * 2.45 + 0.55, -4.1, -1.8, D(-12.3), D(-10.9))
    g.boite("ar_machine", -1.35, 1.35, -3.7, -2.5, D(-12.15), D(-11.05))
    g.boite("ar_blanc", -6.6, -3.6, -4.1, -2.0, D(-16.8), D(-16.2))
    for d in (-14.0, -8.0):
        g.boite("ar_lampe", -3.0, 5.5, -0.60, -0.50, D(d) - 0.08, D(d) + 0.08, solide=False)
    # --- poste de conduite sur le quai central (ESTIMÉ)
    g.boite("ar_noir", -1.15, 1.15, 0, 1.0, D(-7.6), D(-5.6))
    g.boite("ar_vitre", -1.12, 1.12, 1.0, 2.25, D(-7.57), D(-5.63))
    g.boite("ar_noir", -1.2, 1.2, 2.25, 2.4, D(-7.65), D(-5.55), solide=False)
    # --- file d'attente, panneau du quai, éclairage
    g.garde((-2.6, D(-10.0)), (0.9, D(-10.0)), h=1.1)
    g.garde((-0.9, D(-12.0)), (2.6, D(-12.0)), h=1.1)
    g.boite("ar_blanc", -1.0, 1.0, 2.6, 3.1, D(-7.69), D(-7.65), solide=False)
    g.texte("AIGUILLE ROUGE  3226 m", 0, 2.77, D(-7.70), 90, 0.15, (0.75, 0.05, 0.06))
    for d in (-15.5, -12.5, -8.5, -4.3):
        g.boite("ar_lampe", -3.0, 3.0, toit(d) - 0.62, toit(d) - 0.52, D(d) - 0.08, D(d) + 0.08, solide=False)
    facade("ar_lampe", 4.3, 8.0, -0.5, -0.35, 1.92, 1.98, solide=False)
    for x in (-6.4, 6.4):
        g.boite("ar_lampe", x - 0.2, x + 0.2, toit(4.0) - 0.75, toit(4.0) - 0.6, D(4.0), D(4.3), solide=False)
    a, b = ici(6.0, 3.0), ici(6.0, -2.5)
    g.p.append({"f": "chemin", "c": [0, 0, 0], "nom": "Aiguille Rouge : entrée, quai du bas",
                "pts": [[r(x), y, r(-D(d))] for x, y, d in ((a[0], 0, a[1]), (b[0], 0, b[1]), (1.8, 0, -14.6), (1.9, 0, -13.0), (-1.9, 0, -11.2), (-2.6, 0, -8.6), (-1.8, 0, -4.3), (0, 0, -3.4), (0, 0, 1))]})
    g.p.append({"f": "chemin", "c": [0, 0, 0], "nom": "Aiguille Rouge : quai du bas, sortie sur la place",
                "pts": [[x, 0, r(-D(d))] for x, d in ((0, 1), (0, -3.6), (-2.6, -5.0), (-6.5, -7), (-9.5, -7))]})
    return g.p


def place(bout, recul, vers_ligne):
    """Origine d'une gare : bout de la fiche déplacé le long de la ligne."""
    k = M_PAR_DEGRE * math.cos(math.radians(ORIGINE[0]))
    p = lambda q: ((q[1] - ORIGINE[1]) * k, -(q[0] - ORIGINE[0]) * M_PAR_DEGRE)
    a, b = p(AVAL), p(AMONT)
    l = math.hypot(b[0] - a[0], b[1] - a[1])
    u = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
    o = p(bout)
    cap = -math.degrees(math.atan2(-u[0], -u[1]))
    return r(o[0] + u[0] * recul * vers_ligne), r(o[1] + u[1] * recul * vers_ligne), r(cap)


def main():
    f = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "les-arcs-la-plagne.json"
    selle(0.708, 8.52)
    x0, z0, cap = place(AVAL, AVANCE, 1)
    x1, z1, _ = place(AMONT, RECUL, -1)
    eds = [{"cle": "ar_tph_aval", "nom": "Téléphérique de l'Aiguille Rouge, gare aval", "x": x0, "z": z0, "y": 2679.4, "cap": cap, "pieces": bas()},
           {"cle": "ar_tph_amont", "nom": "Téléphérique de l'Aiguille Rouge, gare amont", "x": x1, "z": z1, "y": 3212.3, "cap": cap, "pieces": haut()}]
    for e in eds:
        print(e["cle"], len(e["pieces"]), "pièces", e["x"], e["z"], e["cap"])
    c = json.loads(f.read_text(encoding="utf-8"))
    j = lambda v: json.dumps(v, ensure_ascii=False)
    t = f.read_text(encoding="utf-8")
    t = re.sub(r',\n "ar_gares_debut": 0,.*?"ar_gares_fin": 0', "", t, flags=re.S)
    if "edifices" in json.loads(t) or "matieres" in json.loads(t):
        raise SystemExit("le complément a déjà ses édifices : bloc à fondre à la main")
    # (les matières et les gares des autres bâtisseurs du domaine, rangées dans le même bloc, sont gardées)
    eds += [e for e in c.get("edifices", []) if e["cle"] not in {x["cle"] for x in eds}]
    matieres = {**MATIERES, **{k: v for k, v in c.get("matieres", {}).items() if k not in MATIERES}}
    bloc = ',\n "ar_gares_debut": 0,\n "matieres": {\n  ' + ",\n  ".join('"%s": %s' % (k, j(v)) for k, v in matieres.items()) + "\n },\n"
    bloc += ' "edifices": [\n' + ",\n".join("  " + j({k: v for k, v in e.items() if k != "pieces"})[:-1] + ', "pieces": [\n   '
                                         + ",\n   ".join(j(p) for p in e["pieces"]) + "]}" for e in eds) + "\n ],\n \"ar_gares_fin\": 0"
    t = t.rstrip()
    assert t.endswith("}")
    t = t[:-1].rstrip() + bloc + "\n}\n"
    json.loads(t)
    f.write_text(t, encoding="utf-8")


if __name__ == "__main__":
    main()
