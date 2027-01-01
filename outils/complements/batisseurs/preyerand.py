#!/usr/bin/env python3
"""Téléportage de Preyerand (Les Menuires, Poma, 1994) : va-et-vient à câble porteur, deux trains de trois cabines de 12 places.

FICHE. Un porteur et un tracteur par voie (48 mm), 8 m/s, 1 244 p/h, trajet en 53 s ; motrice en amont, poulie de 2,60 m dans un
abri de béton derrière la gare, tension hydraulique ; porteurs ancrés ; un seul pylône. Quais centraux, accès par l'arrière.
MESURÉ dans le nuage LiDAR HD de l'IGN : voie de 6,0 m et son axe (à gauche de la carte), hauteurs du câble, sabot du pylône
(19 m), ses pieds et sa tête, pas des cabines (2,50 m), paliers du quai aval (0,50 m tous les 2,50 m), quai amont, portiques.
PHOTOS (référence seulement) : portiques gris, caissons bleu-vert, bras d'ancrage cintrés, garde-corps de bois brun, abri.
ESTIMÉS : sections, roues de renvoi de la gare aval, intérieur de l'abri, accélération (0,6 m/s², d'après le trajet en 53 s).

Usage : python3 preyerand.py [sols.npy] — le nuage (d, x, z, classe) ne sert qu'à refaire les deux sols.
"""
import json
import math
import sys
from pathlib import Path

import gares_la_grave as V                      # (volumes)
import gares_monocables as M
import gares_sancy as G

COMPLEMENT = Path(__file__).resolve().parent.parent / "les-3-vallees.json"
SOLS = COMPLEMENT.parent / "donnees"
LIGNE = "tph36_preyerand"
LAT0, LON0 = 45.335, 6.59                                          # origine de la station
CARTE = (45.3270294, 6.5351097), (45.325504, 6.539131)             # bouts de la voie dans la carte
VOIE, H, DY = 6.0, 3.80, 0.55                                      # câble tracteur au-dessus du quai, porteur au-dessus de lui
X_AVAL, X_AMONT = -1.14, -2.24                                     # axe vrai, à droite de celui de la carte
AVANCE, NEZ_AMONT = 9.0, 343.0
QUAI_AVAL, QUAI_AMONT, PENTE = 1758.37, 1819.75, 0.235            # (pente du câble à la sortie du portique)
SOL_AVAL = 1758.15                                                 # zéro du dessin de la gare aval (le palier du milieu : plancher des cabines)
L_GARE, PALIERS = 10.9, (8.80, 6.30, 3.80)                         # fond de la gare ; milieu des cabines à quai
R_RENVOI, MOTRICE = 0.8, (41.0, -1.2, 2.6)
D_PYLONE, SOL_PYLONE = 228.5, 1802.7
K = 111320.0 * math.cos(math.radians(CARTE[0][0]))
_E, _N = (CARTE[1][1] - CARTE[0][1]) * K, (CARTE[1][0] - CARTE[0][0]) * 111320.0
LONG = math.hypot(_E, _N)
U = (_E / LONG, _N / LONG)
MATIERES = {
    "py_gris": {"c": [0.36, 0.39, 0.42], "rug": 0.5, "metal": 0.25}, "py_clair": {"c": [0.40, 0.42, 0.44], "rug": 0.55, "metal": 0.25},
    "py_pylone": {"c": [0.13, 0.18, 0.25], "rug": 0.55, "metal": 0.25}, "py_sarcelle": {"c": [0.03, 0.30, 0.27], "rug": 0.5, "metal": 0.15},
    "py_bleu": {"c": [0.05, 0.13, 0.38], "rug": 0.5, "metal": 0.15}, "py_galva": {"c": [0.58, 0.60, 0.61], "rug": 0.5, "metal": 0.5},
    "py_grille": {"c": [0.075, 0.075, 0.08], "rug": 0.9, "metal": 0.15, "lames": 0.06}, "py_noir": {"c": [0.05, 0.05, 0.055], "rug": 0.8},
    "py_bois": {"c": [0.17, 0.065, 0.035], "rug": 0.85, "lames": 0.14}, "py_miel": {"c": [0.42, 0.20, 0.07], "rug": 0.8, "lames": 0.13, "couche": True},
    "py_beton": {"c": [0.50, 0.49, 0.47], "rug": 0.95, "crepi": 1.3}, "py_orange": {"c": [0.92, 0.33, 0.04], "rug": 0.8},
    "py_blanc": {"c": [0.82, 0.83, 0.83], "rug": 0.6}, "py_rouge": {"c": [0.62, 0.04, 0.05], "rug": 0.55}, "py_toit": {"c": [0.20, 0.17, 0.15], "rug": 0.85},
    "py_vitre": {"c": [0.14, 0.18, 0.20, 0.45], "rug": 0.1, "metal": 0.2}, "py_cable": {"c": [0.15, 0.14, 0.13], "rug": 0.6, "metal": 0.5},
    "py_neige": G.MATIERES["sy_neige"], "py_lampe": {"c": [1.0, 0.97, 0.88], "rug": 0.4, "emission": 1.5}, "py_jaune": {"c": [0.85, 0.62, 0.05], "rug": 0.5},
    "py_miroir": {"c": [0.75, 0.80, 0.85], "rug": 0.05, "metal": 0.95},
}


def jeu(d, x):
    """Point (abscisse depuis le bout aval de la carte, écart à droite) dans le repère du jeu."""
    e, n = d * U[0] + x * U[1], d * U[1] - x * U[0]
    la, lo = CARTE[0][0] + n / 111320.0, CARTE[0][1] + e / K
    return (lo - LON0) * 111320.0 * math.cos(math.radians(LAT0)), -(la - LAT0) * 111320.0


def axe(d):
    return X_AVAL + (X_AMONT - X_AVAL) * d / LONG


def sens():
    a, b = jeu(0, X_AVAL), jeu(LONG, X_AMONT)
    n = math.dist(a, b)
    return (b[0] - a[0]) / n, (b[1] - a[1]) / n


class Gare(G.P):
    def fer(self, a, b, l, h, m="py_gris"):
        self.append(dict(f="barre", c=G.r2(a), b=G.r2(b), r=0.05, t=[l, h], m=m))

    def roue(self, c, axe_, r, l, m, style, rapport):
        self.append(dict(f="poulie", c=[round(v, 3) for v in c], axe=axe_, r=round(r, 3), r_cable=round(r, 3), rapport=rapport, l=l, style=style, m=m, ligne=LIGNE))

    def courbe(self, pts, l, h, m="py_gris"):
        for a, b in zip(pts, pts[1:]):
            self.fer(a, b, l, h, m)

    def train(self, x, pts, m="py_gris", r=0.24):
        """Galets sous le tracteur aux points (y du câble, z), portés par un flanc du côté de l'axe."""
        s = 1 if x > 0 else -1
        for y, z in pts:
            self.roue([x, y - r - 0.024, z], [1, 0, 0], r, 0.11, "py_galva", "trous", s)
            self.barre([x - s * 0.24, y - r - 0.024, z], [x, y - r - 0.024, z], 0.04, "py_noir")
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            self.fer([x - s * 0.19, y0 - r - 0.03, z0], [x - s * 0.19, y1 - r - 0.03, z1], 0.05, 0.20, m)

    def caisson(self, x, z0, z1, y0, y1, pente=0.0):
        """Coffre bleu-vert ouvert dessous, dans la pente du câble, au-dessus des derniers chariots."""
        def ym(z):
            return -pente * (z - (z0 + z1) / 2)
        for dx in (-0.42, 0.42):
            self.append(dict(f="prisme", c=[0, round(y0 - 0.4, 2), 0], h=1.0, m="py_sarcelle", dessus="py_sarcelle", solide=False,
                             pts=[[round(x + dx + e, 2), round(z, 2), round(y1 + ym(z) - y0 + 0.4, 2), round(ym(z) + 0.4, 2)]
                                  for e, z in ((-0.02, z0), (0.02, z0), (0.02, z1), (-0.02, z1))]))
        G.nappe(self, [[x + e, z, y1 + ym(z) + 0.03, y1 + ym(z) - 0.02] for e, z in ((-0.44, z0), (0.44, z0), (0.44, z1), (-0.44, z1))], "py_sarcelle")
        self.boite([x, y0 + ym(z1), z1], [0.84, y1 - y0, 0.04], "py_sarcelle")

    def garde_bleu(self, a, b, y):
        n = max(1, round(math.dist(a, b) / 1.1))
        for hh in (0.5, 1.0):
            self.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.022, "py_bleu")
        for k in range(n + 1):
            q = [a[i] + (b[i] - a[i]) * k / n for i in (0, 1)]
            self.barre([q[0], y, q[1]], [q[0], y + 1.0, q[1]], 0.022, "py_bleu")

    def palis(self, a, b, ya=0.0, yb=None, h=1.05):
        """Garde-corps des photos : poteaux, deux lisses, lames de bois brun verticales ; suit la pente. Paroi pour le marcheur."""
        yb = ya if yb is None else yb
        lon = math.dist(a, b)
        cap = round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 2)

        def pt(u, y):
            return [a[0] + (b[0] - a[0]) * u, ya + (yb - ya) * u + y, a[1] + (b[1] - a[1]) * u]
        n = max(1, round(lon / 1.6))
        for k in range(n + 1):
            self.barre(pt(k / n, -0.1), pt(k / n, h), 0.045, "py_noir")
        for hh in (0.16, h - 0.14):
            self.fer(pt(0, hh), pt(1, hh), 0.05, 0.05, "py_noir")
        self.fer(pt(0, h), pt(1, h), 0.13, 0.045, "py_bois")
        lames = max(2, int(lon / 0.19))
        for k in range(lames):
            self.boite(pt((k + 0.5) / lames, 0.10), [0.13, h - 0.18, 0.025], "py_bois", cap=cap)
        nx, nz = -(b[1] - a[1]) / lon * 0.04, (b[0] - a[0]) / lon * 0.04
        bas = min(ya, yb) - 0.1
        self.append(dict(f="prisme", c=[0, round(bas, 2), 0], h=1.0, m="py_bois", dessus="py_bois", solide=True, vu=False,
                         pts=[G.r2(q) for q in ((a[0] + nx, a[1] + nz, ya + 1.3 - bas), (b[0] + nx, b[1] + nz, yb + 1.3 - bas),
                                                (b[0] - nx, b[1] - nz, yb + 1.3 - bas), (a[0] - nx, a[1] - nz, ya + 1.3 - bas))]))

    def dalle(self, x0, x1, z0, z1, y, m="py_grille"):
        self.mur(x0, x1, z0, z1, y - 0.14, y, m)
        for x in (x0 + 0.06, x1 - 0.06):
            self.fer([x, y - 0.22, z0], [x, y - 0.22, z1], 0.10, 0.18)

    def marches(self, x0, x1, za, ya, zb, yb, n):
        """n marches de caillebotis de (za, ya) en haut à (zb, yb) en bas."""
        for k in range(n):
            y = ya + (yb - ya) * (k + 1) / (n + 1)
            z0, z1 = za + (zb - za) * k / n, za + (zb - za) * (k + 1) / n
            self.boite([(x0 + x1) / 2, yb - 0.3, (z0 + z1) / 2], [x1 - x0, y - yb + 0.3, abs(z1 - z0)], "py_grille", solide=True)
            self.boite([(x0 + x1) / 2, y - 0.035, z1], [x1 - x0, 0.04, 0.05], "py_galva")

    def sol(self, nom, regle):
        d = json.loads((SOLS / (nom + "_sol.json")).read_text(encoding="utf-8"))
        nx, nz, x0, z0 = d["nx"], d["nz"], d["x0"], d["z0"]
        hs = [round(regle(x0 + i, z0 + j, d["h"][j * nx + i]) + 60.0, 2) for j in range(nz) for i in range(nx)]
        self.append(dict(f="relief", c=G.r2([x0 + (nx - 1) / 2, -60.0, z0 + (nz - 1) / 2]), pas=1.0, n=[nx, nz], h=hs, m="py_neige", m_plat="py_neige",
                         fondu=4.0, percer=G.r2([x0, x0 + nx - 1, z0, z0 + nz - 1]), solide=True))

    def tourniquets(self, z, y, xs, vers):
        for x in xs:
            self.boite([x, y, z], [0.20, 1.0, 0.55], "py_clair", solide=True)
            self.boite([x, y + 1.0, z], [0.24, 0.05, 0.60], "py_noir")
            self.boite([x, y + 0.62, z + vers * 0.29], [0.13, 0.13, 0.02], "py_bleu")
            for t in (-0.5, 0.12):
                self.barre([x, y + 0.78, z + 0.05], [x + 0.36, y + 0.78 + t * 0.5, z + 0.05 + t * 0.2], 0.018, "py_galva")

    def panneau_ligne(self, x, y, z, vers, lignes, l=2.5, h=0.72):
        self.panneau([x, y, z], vers, l, h, lignes, fond="py_blanc", encre=[0.03, 0.08, 0.35], cadre="py_gris", ht=0.15)


def cab(z):
    """Tracteur dans la gare aval, au-dessus de SOL_AVAL."""
    return H + QUAI_AVAL - SOL_AVAL - PENTE * z


def bas(z):
    """Palier du quai aval sous une cabine arrêtée à z : 0,50 m tous les 2,50 m (laser), le palier du milieu au droit du plancher."""
    return -0.20 * z


def gare_aval():
    p = Gare()
    p.sol("preyerand_aval", lambda x, z, h: min(h, -2.88) if abs(x) < 3.4 and -2 < z < 19 else h)
    # quai central en gradins, une cabine par palier
    zs = [1.55, 5.05, 7.55, 10.05]
    for z0, z1, zc in ((zs[0], zs[1], PALIERS[2]), (zs[1], zs[2], PALIERS[1]), (zs[2], zs[3], PALIERS[0])):
        y = bas(zc)
        p.dalle(-1.88, 1.88, z0, z1, y)
        for x in (-1.5, 1.5):
            for z in (z0 + 0.3, z1 - 0.3):
                p.barre([x, -3.1, z], [x, y - 0.3, z], 0.05, "py_gris")
        if zc != PALIERS[2]:                                       # deux marches vers le palier du dessus
            for k in (1, 2):
                ym = y + 0.5 - 0.5 * k / 3
                p.mur(-1.88, 1.88, z0, z0 + 0.30 * k, y, ym, "py_grille")
                p.boite([0, ym - 0.035, z0 + 0.30 * k - 0.02], [3.76, 0.04, 0.05], "py_galva")
    p.dalle(-1.88, 1.88, -2.1, zs[0], -0.55)
    for x in (-1.5, 1.5):
        p.barre([x, -3.1, -1.8], [x, -0.8, -1.8], 0.05, "py_gris")
    for s in (-1, 1):
        p.palis((s * 1.84, 2.35), (s * 1.84, -2.05), -0.58)
        p.palis((s * 1.84, 10.1), (s * 1.95, 12.3), bas(PALIERS[0]), -2.75)
    p.palis((-1.84, -2.05), (1.84, -2.05), -0.55)
    p.marches(-1.85, 1.85, 10.05, bas(PALIERS[0]), 12.25, -2.80, 6)
    # guérite du bout du quai : blanche, soubassement rouge, toit à deux pans
    p.mur(-1.10, 1.10, -1.75, 0.15, -0.55, 0.35, "py_rouge")
    for x in (-1.05, 1.05):
        for z in (-1.70, 0.10):
            p.mur(x - 0.05, x + 0.05, z - 0.05, z + 0.05, 0.35, 1.55, "py_blanc", solide=False)
    p.mur(-1.06, 1.06, -1.71, 0.11, 0.35, 1.35, "py_vitre")
    p.mur(-1.10, 1.10, -1.75, 0.15, 1.35, 1.62, "py_blanc", solide=False)
    for s in (-1, 1):
        G.nappe(p, [[0, -2.0, 2.22, 2.12], [s * 1.35, -2.0, 1.66, 1.58], [s * 1.35, 0.4, 1.66, 1.58], [0, 0.4, 2.22, 2.12]][::s], "py_toit", "py_neige")
    # portique : deux larges caissons d'acier, traverses, garde-corps bleu
    for s in (-1, 1):
        p.mur(s * 2.35, s * 3.55, 11.55, 12.85, -3.4, 0.55, "py_gris")
        p.boite([s * 2.95, 0.55, 12.2], [1.36, 0.10, 1.46], "py_gris")
        p.boite([s * 2.95, -3.3, 12.2], [1.7, 0.62, 1.8], "py_beton", solide=True)
        # porteur : sabot cintré de la voie au massif d'ancrage, tendu par une chape
        y0, z0, r = cab(8.3) + DY, 8.3, 4.3
        a0 = math.atan(PENTE)
        arc = [[s * 3.0, y0 - r * (math.cos(a0) - math.cos(a0 + t)) - 0.13, z0 + r * (math.sin(a0 + t) - math.sin(a0))] for t in (0.9 * k / 9 for k in range(10))]
        p.courbe(arc, 0.14, 0.20, "py_clair")
        p.courbe([[q[0] - s * 0.09, q[1] - 0.22, q[2]] for q in arc], 0.04, 0.34)
        b = arc[-1]
        t = a0 + 0.9
        fin = [b[0], b[1] + 0.13 - 1.55 * math.sin(t), b[2] + 1.55 * math.cos(t)]
        p.courbe([[q[0], q[1] + 0.13, q[2]] for q in arc] + [fin], 0.05, 0.05, "py_cable")
        for u in (0.28, 0.40, 0.52, 0.64, 0.76):                   # mordaches
            p.boite([b[0], b[1] + 0.13 + (fin[1] - b[1] - 0.13) * u - 0.07, b[2] + (fin[2] - b[2]) * u], [0.20, 0.15, 0.14], "py_galva")
        for dx in (-0.09, 0.09):
            p.fer([fin[0] + dx, fin[1] + 0.25, fin[2] - 0.2], [fin[0] + dx, -2.55, fin[2] + 0.55], 0.03, 0.20, "py_clair")
        p.barre([fin[0] - 0.15, fin[1], fin[2]], [fin[0] + 0.15, fin[1], fin[2]], 0.07, "py_noir")
        p.mur(s * 2.3, s * 3.7, 13.9, 17.6, -3.4, -1.95, "py_beton")                                  # massif et murets
        # bras en porte-à-faux vers les dernières cabines, train de galets du tracteur, coffre bleu-vert
        for z in (11.6, 12.6):
            p.fer([s * 2.62, 0.6, z], [s * 2.62, cab(z) + 0.30, z - 0.5], 0.14, 0.26)
        p.fer([s * 2.62, 0.75, 11.5], [s * 2.62, cab(8.2) - 0.62, 8.4], 0.16, 0.34)
        p.fer([s * 2.62, cab(8.2) - 0.55, 8.2], [s * 2.62, cab(11.4) - 0.55, 11.4], 0.10, 0.22)
        p.fer([s * 2.62, cab(8.3) - 0.5, 8.45], [s * 2.62, cab(8.3) + 0.38, 8.45], 0.10, 0.20)
        p.fer([s * 2.62, cab(8.3) + 0.32, 8.45], [s * 2.97, cab(8.3) + 0.36, 8.45], 0.10, 0.10)
        p.train(s * 3.0, [(cab(z), z) for z in (8.15, 8.75, 9.35, 9.95, 10.5)])
        for z in (8.3, 9.7):
            p.fer([s * 2.62, cab(z) + 0.2, z], [s * 2.60, cab(z) + DY + 1.3, z], 0.06, 0.10)
        p.caisson(s * 3.0, 7.7, 10.1, cab(8.9) + DY + 0.55, cab(8.9) + DY + 1.5, PENTE)
        # renvoi du tracteur d'une voie à l'autre
        y = cab(L_GARE)
        p.roue([s * (3.0 - R_RENVOI), y, L_GARE], [0, 1, 0], R_RENVOI - 0.03, 0.12, "py_clair", "trous", -1.0)
        p.cyl([s * (3.0 - R_RENVOI), y - 0.62, L_GARE], 0.14, 0.95, "py_noir")
        p.boite([s * (3.0 - R_RENVOI), y - 0.72, L_GARE + 0.3], [0.5, 0.16, 1.5], "py_gris")
        for z in (11.75, 12.7):
            p.fer([s * 2.62, 0.9, z], [s * 0.35, 1.42, z], 0.10, 0.12)
    for z, y0, e in ((11.0, cab(L_GARE) - 1.02, 0.30), (11.9, 2.15, 0.34), (12.75, 1.30, 0.42)):
        p.boite([0, y0, z], [6.6, e, 0.28], "py_gris")
    p.boite([0, 2.50, 12.0], [5.6, 0.05, 1.5], "py_grille")
    for a, b in (((-2.8, 12.7), (-0.5, 12.7)), ((0.5, 12.7), (2.8, 12.7)), ((-2.8, 11.3), (2.8, 11.3)), ((-2.8, 11.3), (-2.8, 12.7)), ((2.8, 11.3), (2.8, 12.7))):
        p.garde_bleu(a, b, 2.5)
    for x in (-1.9, 1.9):
        p.boite([x, 0.98, 11.9], [0.45, 0.16, 0.30], "py_lampe")
    p.panneau_ligne(-0.7, 0.42, 12.95, 90, ["TÉLÉPREYERAND", "OUVERT DE 8H À 23H", "ACCÈS CENTRE STATION"])
    # entrée : tapis de caillebotis, barrières galvanisées, tourniquets, coffres de bois, matelas orange
    p.mur(-2.3, 2.3, 12.25, 17.8, -2.94, -2.80, "py_grille")
    p.tourniquets(13.3, -2.80, (-1.05, 0.25, 1.15), 1)
    for x, z0, z1 in ((-2.05, 14.0, 17.6), (0.45, 14.2, 16.4)):
        for hh in (0.45, 0.95):
            p.barre([x, -2.8 + hh, z0], [x, -2.8 + hh, z1], 0.028, "py_galva")
        for z in (z0, (z0 + z1) / 2, z1):
            p.barre([x, -2.8, z], [x, -1.85, z], 0.028, "py_galva")
        p.boite([x, -2.8, (z0 + z1) / 2], [0.08, 1.2, z1 - z0], "py_galva", solide=True, vu=False)
    for s in (-1, 1):
        p.boite([s * 1.98, -2.8, 13.35], [0.62, 1.15, 0.75], "py_miel", solide=True)
        p.boite([s * 1.98, -1.65, 13.35], [0.74, 0.06, 0.88], "py_bois")
    p.boite([3.35, -2.9, 15.9], [1.5, 1.95, 3.7], "py_orange", solide=True)
    # local technique enterré à droite
    p.mur(4.9, 8.3, 9.4, 16.8, -4.2, -0.55, "py_beton")
    p.boite([6.6, -0.55, 13.1], [3.9, 0.22, 7.9], "py_neige")
    p.boite([6.6, -2.9, 16.82], [1.0, 2.0, 0.06], "py_bois")
    V.chemin(p, "de la rue au quai du train", [[-0.4, -2.8, 24.0], [-0.4, -2.8, 13.9], [-0.4, -2.8, 12.6], [-0.4, bas(8.8), 9.3], [0.0, bas(8.8), 8.6],
                                              [0.0, bas(6.3), 6.4], [1.2, bas(6.3), 6.3]])
    return edifice("preyerand_aval", "Téléportage de Preyerand, gare aval", AVANCE, -1, SOL_AVAL, p)


def gare_amont():
    p = Gare()
    yc, yp = H, H + DY
    p.sol("preyerand_amont", lambda x, z, h: min(h, -0.42) if 15.9 <= z <= 18.5 and -3.5 < x < 4.5 else (min(h, -0.3) if z < 16 and abs(x) < 4.6 else h))
    # quai central, puis plateforme jusqu'aux marches de la rue
    p.dalle(-1.88, 1.88, 1.2, 10.3, 0.0)
    p.dalle(-2.75, 2.75, 10.3, 16.0, 0.0)
    p.marches(-2.7, 2.7, 16.0, 0.0, 16.7, -0.42, 2)
    for z in (1.6, 4.6, 7.6, 10.4):
        for x in (-1.6, 1.6):
            p.barre([x, -6.0, z], [x, -0.3, z], 0.09, "py_gris")
        p.fer([-1.8, -0.36, z], [1.8, -0.36, z], 0.14, 0.18)
        if z < 10:
            for s in (-1, 1):
                p.barre([s * 1.6, -3.6, z], [s * 1.6, -0.5, z + 3.0], 0.05, "py_gris")
    p.palis((-1.84, 1.25), (1.84, 1.25))
    for s in (-1, 1):
        p.palis((s * 1.84, 1.25), (s * 1.84, 2.55))
        p.palis((s * 1.84, 10.15), (s * 2.70, 10.35))
    p.palis((2.72, 12.6), (2.72, 15.9))
    # (à droite de la ligne, le garde-corps s'ouvre sur la passerelle)
    p.palis((-2.72, 12.45), (-2.72, 13.3))
    p.palis((-2.72, 15.3), (-2.72, 15.9))
    # deux poteaux coudés vers l'extérieur, traverses, trains de galets, coffres bleu-vert
    for s in (-1, 1):
        x = s * 3.15
        p.mur(x - 0.42, x + 0.42, 10.75, 12.35, -5.0, 3.0, "py_clair")
        p.boite([s * 3.36, 1.75, 11.55], [0.95, 1.26, 1.62], "py_clair")
        p.boite([x, -5.0, 11.55], [1.5, 4.55, 2.2], "py_beton", solide=True)
        for z in (10.5, 12.7):                                     # longerons et pieds de la poutre des galets
            p.fer([s * 2.66, 2.9, z], [s * 2.66, yc + 0.42, z], 0.14, 0.22)
        p.fer([s * 2.66, yc - 0.55, 9.3], [s * 2.66, yc - 0.55, 14.6], 0.10, 0.24)
        p.fer([s * 2.66, 3.0, 11.0], [s * 2.66, yc - 0.45, 9.4], 0.12, 0.20)
        p.train(s * 3.0, [(yc, z) for z in (9.6, 10.25, 10.9)] + [(yc - 0.01, 11.6), (yc - 0.05, 12.35), (yc - 0.10, 13.1)], r=0.30)
        # sabot du porteur : de la voie à la descente vers l'abri
        q = [[s * 3.0, yp - 0.13, 9.1], [s * 3.0, yp - 0.13, 11.5], [s * 2.985, yp - 0.15, 12.8], [s * 2.93, yp - 0.21, 14.2]]
        p.courbe(q, 0.12, 0.20, "py_clair")
        p.courbe([[a[0] - s * 0.09, a[1] - 0.18, a[2]] for a in q], 0.04, 0.26)
        for z in (9.6, 12.9):
            p.fer([s * 2.66, yc + 0.30, z], [s * 2.95, yc + 0.33, z], 0.10, 0.10)
        p.courbe([[s * 3.0, yp, 8.9], [s * 3.0, yp, 11.5], [s * 2.985, yp - 0.02, 12.8], [s * 2.93, yp - 0.08, 14.2], [s * 2.05, 3.55, 37.2]], 0.05, 0.05, "py_cable")
        for z in (9.5, 10.6):
            p.fer([s * 2.66, yc + 0.2, z], [s * 2.62, yp + 1.4, z], 0.06, 0.10)
        p.caisson(s * 3.02, 8.6, 11.2, yp + 0.55, yp + 1.55)
        p.boite([s * 2.30, 2.66, 11.9], [0.66, 0.05, 2.4], "py_grille")                                # passerelle d'entretien
        for z in (10.75, 13.05):
            p.barre([s * 2.0, 2.7, z], [s * 2.0, 3.7, z], 0.022, "py_bleu")
        p.barre([s * 2.0, 3.7, 10.75], [s * 2.0, 3.7, 13.05], 0.022, "py_bleu")
        p.boite([s * 1.9, 2.45, 12.35], [0.34, 0.16, 0.22], "py_lampe")
    for z, y, e in ((10.55, 2.95, 0.22), (12.75, yc + 0.02, 0.24)):
        p.boite([0, y, z], [5.3, e, 0.26], "py_gris")
    for s in (-1, 1):
        p.fer([s * 2.6, 3.05, 10.6], [0, yc + 0.1, 12.7], 0.10, 0.12)
    p.panneau([0, 3.35, 10.38], 270, 0.9, 0.24, ["POMA"], fond="py_blanc", encre=[0.05, 0.05, 0.10], cadre="py_gris", ht=0.17)
    p.barre([-2.05, 3.45, 9.75], [-2.05, 3.45, 9.69], 0.36, "py_miroir")                              # miroir bombé
    p.barre([-2.05, 3.45, 9.80], [-2.05, 3.45, 9.75], 0.38, "py_noir")
    p.fer([-2.05, 3.45, 9.8], [-2.55, 3.1, 10.5], 0.05, 0.05)
    for x in (-1.15, 1.15):
        p.fer([x, yc, 12.9], [x, 2.95, 12.95], 0.05, 0.05)
    p.panneau_ligne(0.0, 2.40, 12.95, 90, ["TÉLÉPREYERAND", "OUVERT DE 8H À 23H", "ACCÈS QUARTIER DE PREYERAND"])
    p.tourniquets(14.9, 0.0, (-1.05, 0.25, 1.15), 1)
    for x in (-1.95, 1.98):
        for hh in (0.5, 1.0):
            p.barre([x - 0.68, hh, 14.9], [x + 0.68, hh, 14.9], 0.028, "py_galva")
        p.boite([x, 0.0, 14.9], [1.36, 1.2, 0.08], "py_galva", solide=True, vu=False)
    # cabine de conduite en bois, vers la rue
    p.mur(3.75, 6.05, 12.7, 15.1, -0.6, 0.85, "py_miel")
    p.mur(3.80, 6.00, 12.75, 15.05, 0.85, 1.95, "py_vitre")
    for x in (3.8, 6.0):
        for z in (12.75, 15.05):
            p.mur(x - 0.07, x + 0.07, z - 0.07, z + 0.07, 0.85, 1.95, "py_miel", solide=False)
    p.mur(3.75, 6.05, 12.7, 15.1, 1.95, 2.15, "py_miel", solide=False)
    for s in (-1, 1):
        G.nappe(p, [[4.9, 12.2, 2.92, 2.82], [4.9 + s * 1.55, 12.2, 2.22, 2.12], [4.9 + s * 1.55, 15.6, 2.22, 2.12], [4.9, 15.6, 2.92, 2.82]][::s], "py_toit", "py_neige")
    passerelle(p)
    abri(p, MOTRICE[0], H + MOTRICE[1], MOTRICE[2])
    V.chemin(p, "de la rue au quai du train", [[-0.4, -0.3, 23.0], [-0.4, -0.42, 17.6], [-0.4, 0.0, 15.7], [-0.4, 0.0, 13.9], [0.0, 0.0, 9.0], [1.2, 0.0, 6.3]])
    return edifice("preyerand_amont", "Téléportage de Preyerand, gare amont", NEZ_AMONT, 1, QUAI_AMONT, p)


def passerelle(p):
    """Escalier puis passerelle de bois sur poteaux, du quai au parc de stationnement (relevé au laser)."""
    larg = 1.7
    pts = [(-2.72, 14.3, 0.0), (-4.9, 14.0, -0.05), (-8.2, 7.2, -1.75), (-19.2, -27.0, -3.25)]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        lon = math.dist(a[:2], b[:2])
        nx, nz = -(b[1] - a[1]) / lon * larg / 2, (b[0] - a[0]) / lon * larg / 2
        fond = min(a[2], b[2]) - 0.22
        p.append(dict(f="prisme", c=[0, round(fond, 2), 0], h=0.3, m="py_bois", dessus="py_bois" if k != 1 else "py_grille", solide=True,
                      pts=[[round(x, 2), round(z, 2), round(y - fond, 3), round(y - 0.2 - fond, 3)] for x, z, y in
                           ((a[0] + nx, a[1] + nz, a[2]), (b[0] + nx, b[1] + nz, b[2]), (b[0] - nx, b[1] - nz, b[2]), (a[0] - nx, a[1] - nz, a[2]))]))
        if k:
            for s in (-1, 1):
                p.palis((a[0] + s * nx, a[1] + s * nz), (b[0] + s * nx, b[1] + s * nz), a[2], b[2])
        if k == 1:                                                 # nez de marche
            for i in range(1, 11):
                u = i / 11
                p.boite([a[0] + (b[0] - a[0]) * u, a[2] + (b[2] - a[2]) * u - 0.01, a[1] + (b[1] - a[1]) * u], [larg - 0.1, 0.05, 0.10], "py_galva",
                        cap=round(math.degrees(math.atan2(nz, nx)), 2))
        for u in ((0.0, 0.5, 1.0) if k == 1 else (0.25, 0.5, 0.75, 1.0) if k == 2 else ()):
            x, y, z = (a[i] + (b[i] - a[i]) * u for i in (0, 2, 1))
            for s in (-1, 1):
                p.barre([x + s * nx * 0.9, y - 7.0, z + s * nz * 0.9], [x + s * nx * 0.9, y - 0.2, z + s * nz * 0.9], 0.11, "py_bois")
            p.fer([x - nx, y - 0.3, z - nz], [x + nx, y - 0.3, z + nz], 0.14, 0.18, "py_bois")


def abri(p, zm, y, dm):
    """Abri de la motrice : béton brut, demi-enterré, grandes portes de bois ouvertes sur la poulie et son entraînement."""
    x0, x1, z0, z1, s, h = -2.8, 2.2, 37.2, 45.2, 0.55, 4.15
    p.mur(x0, x1, z0, z1, s - 3.0, s, "py_beton")
    p.mur(x0, x0 + 0.3, z0, z1, s, h, "py_beton")
    p.mur(x1 - 0.3, x1, z0, z1, s, h, "py_beton")
    p.mur(x0, x1, z1 - 0.3, z1, s, h, "py_beton")
    p.boite([(x0 + x1) / 2, h, (z0 + z1) / 2 + 0.1], [x1 - x0 + 0.3, 0.28, z1 - z0 + 0.5], "py_beton", solide=True)
    p.boite([(x0 + x1) / 2, h + 0.28, (z0 + z1) / 2 + 0.3], [x1 - x0 + 0.1, 0.30, z1 - z0], "py_neige")
    p.mur(x0 + 0.3, x1 - 0.3, z0 + 0.02, z0 + 0.14, 3.72, h, "py_bois")
    for sx, xg in ((-1, x0 + 0.3), (1, x1 - 0.3)):                 # vantaux ouverts contre la façade
        xv = xg + sx * 1.12
        p.boite([xv, s, z0 - 0.12], [2.15, 3.1, 0.08], "py_bois", solide=True)
        p.boite([xv, s + 2.0, z0 - 0.17], [0.95, 0.85, 0.03], "py_vitre")
        for yy in (s + 0.3, s + 1.5):
            p.boite([xv, yy, z0 - 0.18], [2.0, 0.12, 0.03], "py_noir")
    # poulie motrice, réducteur dessous, arbre, moteur à courant continu, frein à disque, vérin de tension
    p.roue([0, y, zm], [0, 1, 0], dm / 2 - 0.03, 0.16, "py_jaune", "nervures", -1.0)
    p.cyl([0, s + 0.30, zm], 0.42, y - s - 0.45, "py_bleu")
    p.boite([0, s, zm], [1.7, 0.32, 1.9], "py_gris", solide=True)
    p.boite([0, s + 0.32, zm + 0.1], [0.95, 0.62, 1.1], "py_bleu", solide=True)
    for sx in (-1, 1):
        p.fer([sx * 0.95, s + 0.1, z0 + 1.0], [sx * 0.95, s + 0.1, z1 - 0.6], 0.16, 0.20, "py_gris")       # chemin du chariot de tension
        p.boite([sx * (dm / 2 - 0.05), y - 0.16, zm + 0.5], [0.26, 0.32, 0.42], "py_rouge")                # freins de poulie
        p.fer([sx * (dm / 2 - 0.05), s + 0.1, zm + 0.5], [sx * (dm / 2 - 0.05), y - 0.16, zm + 0.5], 0.12, 0.14)
    p.barre([0, s + 0.62, zm + 0.6], [0, s + 0.62, zm + 1.75], 0.07, "py_galva")
    p.roue([0, s + 0.62, zm + 1.45], [0, 0, 1], 0.26, 0.03, "py_galva", "disque", 4.0)
    p.boite([0.0, s + 0.50, zm + 1.45], [0.62, 0.24, 0.16], "py_rouge")
    p.barre([0, s + 0.66, zm + 1.75], [0, s + 0.66, zm + 2.95], 0.36, "py_bleu")
    for k in range(6):
        p.barre([0, s + 0.66, zm + 1.95 + 0.16 * k], [0, s + 0.66, zm + 2.0 + 0.16 * k], 0.385, "py_bleu")
    p.boite([0, s, zm + 2.35], [0.9, 0.30, 1.1], "py_gris", solide=True)
    p.barre([-0.55, s + 0.28, z0 + 0.9], [-0.55, s + 0.28, zm - 1.4], 0.10, "py_rouge")
    p.barre([-0.55, s + 0.28, zm - 1.4], [-0.55, s + 0.28, zm - 0.7], 0.05, "py_galva")
    p.boite([x0 + 0.62, s, zm + 2.2], [0.6, 1.9, 1.7], "py_clair", solide=True)                          # variateur
    for k in range(3):
        p.boite([x0 + 0.935, s + 1.35, zm + 1.65 + 0.5 * k], [0.02, 0.22, 0.26], "py_noir")
    p.boite([x1 - 0.62, s, z0 + 1.0], [0.6, 1.0, 0.8], "py_bleu", solide=True)                           # centrale hydraulique
    for z in (z0 + 1.5, zm + 1.4):
        p.boite([(x0 + x1) / 2, h - 0.12, z], [1.3, 0.08, 0.18], "py_lampe")


# tracteur du jeu au droit du pylône, tous les mètres depuis 204 m du nez aval (relevé dans le jeu après réglage de la hauteur
# sur le laser : à 10 cm de l'arc mesuré) ; le sabot et les galets dessinés le suivent
TRACTEUR = [1819.38, 1819.70, 1820.02, 1820.33, 1820.64, 1820.93, 1821.20, 1821.46, 1821.70, 1821.92, 1822.12, 1822.31, 1822.48, 1822.63, 1822.765,
            1822.88, 1822.98, 1823.065, 1823.13, 1823.18, 1823.21, 1823.22, 1823.22, 1823.205, 1823.19]


def cable_pylone(z):
    """Porteur au droit du pylône (z vers l'amont, du pied), au-dessus du sol du pylône."""
    u = z + D_PYLONE - AVANCE - 204.0
    k = max(0, min(len(TRACTEUR) - 2, int(u)))
    return TRACTEUR[k] + (TRACTEUR[k + 1] - TRACTEUR[k]) * (u - k) + DY - SOL_PYLONE


def pylone():
    p = Gare()
    m = "py_pylone"
    zs = [-12.5 + 19.0 * k / 12 for k in range(13)]
    tete = 19.6

    def pied(s, a, u):
        return [s * (2.6 + (0.62 - 2.6) * u), -0.6 + (tete + 0.6) * u, a * 0.25 + ((-6.0 if a < 0 else 1.2) - a * 0.25) * u]
    for s in (-1, 1):
        p.boite([s * 2.6, -3.5, 0], [1.1, 3.9, 1.5], "py_beton", solide=True)
        for a in (-1, 1):
            p.fer(pied(s, a, 0.0), pied(s, a, 1.0), 0.26, 0.26, m)
        us = (0.10, 0.28, 0.45, 0.61, 0.76, 0.90)
        for k, u in enumerate(us):                                 # flancs
            p.fer(pied(s, -1, u), pied(s, 1, u), 0.10, 0.10, m)
            if k:
                p.fer(pied(s, -1 if k % 2 else 1, us[k - 1]), pied(s, 1 if k % 2 else -1, u), 0.09, 0.09, m)
    vs = (0.06, 0.30, 0.52, 0.72, 0.90)
    for a in (-1, 1):                                              # faces
        for k, u in enumerate(vs):
            p.fer(pied(-1, a, u), pied(1, a, u), 0.12, 0.12, m)
            if k:
                p.fer(pied(-1, a, vs[k - 1]), pied(1, a, u), 0.09, 0.09, m)
                p.fer(pied(1, a, vs[k - 1]), pied(-1, a, u), 0.09, 0.09, m)

    # tête : deux chevalets en T au bout des montants, deux longerons, consoles portant les sabots
    def yh(z):
        return cable_pylone(z) - DY - 0.95
    for z in (-6.0, 1.2):
        y = yh(z) - 0.15
        p.fer([-2.9, y, z], [2.9, y, z], 0.26, 0.36, m)
        for s in (-1, 1):
            p.fer([s * 0.62, min(y, tete) - 0.3, z], [s * 0.62, 23.75, z], 0.20, 0.20, m)
            p.fer([s * 0.9, y - 1.2, z], [s * 2.3, y - 0.1, z], 0.12, 0.14, m)
            p.fer([s * 0.62, 23.5, z], [s * 2.5, y + 0.2, z], 0.10, 0.12, m)
            p.fer([-s * 0.62, 21.6, z], [s * 0.62, 23.5, z], 0.09, 0.09, m)
        p.fer([-1.7, 23.75, z], [1.7, 23.75, z], 0.20, 0.24, m)
    for s in (-1, 1):
        p.fer([s * 1.55, 23.75, -6.4], [s * 1.55, 23.75, 1.6], 0.14, 0.18, m)
        p.fer([s * 0.62, yh(-6.0), -6.0], [s * 0.62, yh(1.2), 1.2], 0.16, 0.22, m)
        x = s * 3.0
        for z0, z1 in zip(zs, zs[1:]):
            a, b = cable_pylone(z0), cable_pylone(z1)
            p.fer([x, a - 0.095, z0], [x, b - 0.095, z1], 0.11, 0.14, "py_clair")                     # sabot sous le porteur
            p.fer([x - s * 0.075, a - 0.30, z0], [x - s * 0.075, b - 0.30, z1], 0.035, 0.40, m)       # âme, côté de l'axe
            p.fer([x - s * 0.34, a - DY - 0.42, z0], [x - s * 0.34, b - DY - 0.42, z1], 0.16, 0.34, m)  # longeron des galets
        for z in zs[1:-1:2]:
            y = cable_pylone(z)
            p.fer([x - s * 0.34, y - DY - 0.42, z], [x - s * 0.34, y - 0.38, z], 0.08, 0.12, m)
            p.fer([x - s * 0.34, y - 0.42, z], [x - s * 0.07, y - 0.36, z], 0.08, 0.08, m)
        p.train(x, [(cable_pylone(z) - DY, z) for z in (-11.6 + 1.15 * k for k in range(16))], m, r=0.20)
        q = [-10.5, -6.0, -2.4, 1.2, 5.0]                          # passerelle le long des galets
        for z0, z1 in zip(q, q[1:]):
            a, b = cable_pylone(z0) - DY - 1.15, cable_pylone(z1) - DY - 1.15
            p.fer([x - s * 0.85, a, z0], [x - s * 0.85, b, z1], 0.60, 0.05, "py_grille")
            for hh in (0.55, 1.05):
                p.barre([x - s * 1.15, a + hh, z0], [x - s * 1.15, b + hh, z1], 0.02, "py_galva")
            p.barre([x - s * 1.15, a, z0], [x - s * 1.15, a + 1.05, z0], 0.02, "py_galva")
    for k in range(int(tete / 0.32)):                              # échelle sur un montant
        u = (k * 0.32 + 0.9) / (tete + 0.6)
        if u < 0.97:
            q = pied(1, 1, u)
            p.barre([q[0] - 0.2, q[1], q[2] + 0.2], [q[0] + 0.2, q[1], q[2] + 0.2], 0.014, "py_galva")
    o = jeu(D_PYLONE, axe(D_PYLONE))
    return dict(cle="preyerand_pylone", nom="Téléportage de Preyerand, pylône", x=round(o[0], 2), z=round(o[1], 2), y=SOL_PYLONE, cap=G.cap_de(sens()), pieces=p)


def edifice(cle, nom, d, s, y, p):
    o, u = jeu(d, axe(d)), sens()
    return dict(cle=cle, nom=nom, x=round(o[0], 2), z=round(o[1], 2), y=y, cap=G.cap_de((s * u[0], s * u[1])), pieces=p)


def refaire_sols(nuage):
    import numpy as np
    from scipy.spatial import cKDTree
    d, x, z, c = np.load(nuage).T[:4]
    g = c == 2
    arbre, zz = cKDTree(np.c_[d[g], x[g]]), z[g]
    for nom, nez, s, y, x0, x1, z0, z1 in (("aval", AVANCE, -1, SOL_AVAL, -9, 10, -8, 27), ("amont", NEZ_AMONT, 1, QUAI_AMONT, -9, 9, -6, 47)):
        h = []
        for j in range(z0, z1 + 1):
            for i in range(x0, x1 + 1):
                absc = min(nez + s * j, 377.0)                     # (fin du nuage : le dernier rang est gardé jusqu'au fond de l'abri)
                _, k = arbre.query([absc, axe(absc) - s * i], k=8)
                h.append(round(float(np.median(zz[k])) - y, 2))
        (SOLS / ("preyerand_%s_sol.json" % nom)).write_text(json.dumps(dict(nx=x1 - x0 + 1, nz=z1 - z0 + 1, x0=x0, z0=z0, h=h), separators=(",", ":")), encoding="utf-8")


def main() -> None:
    G.COMPLEMENT = COMPLEMENT
    if len(sys.argv) > 1:
        refaire_sols(sys.argv[1])
    t = COMPLEMENT.read_text(encoding="utf-8")
    ligne = {"famille": "telecabine", "places": 12, "voie": VOIE, "decalage_aval_droite": round(X_AVAL - X_AMONT, 2), "decalage_droite": X_AMONT,
             "pylones_carte": [225.5], "hauteurs_pylones": [20.0]}
    cable = {"pulse": {"groupe": 3, "trains": 2, "ecart": 2.5, "arret": 20.0, "acc": 0.6, "va_et_vient": True}, "longueur_gare": L_GARE, "quai_central": True,
             "pente_quai_aval": PENTE, "motrice_deportee": list(MOTRICE), "roues_gare": [2 * R_RENVOI, VOIE - 2 * R_RENVOI, VOIE, 0], "machines_baties": True,
             "gare_batie": "les_deux", "quai_bati": "les_deux", "quai_aval": QUAI_AVAL, "quai_amont": QUAI_AMONT, "arche_accueil": False,
             "alt_cables": [[0, 1823.35, True]], "pylones_batis": [0], "sabots_batis": [[0, 19.0]]}
    t = M.poser(M.poser(t, "lignes", LIGNE, ligne), "cables", LIGNE, cable)
    t = M.poser(t, "gares_decalees/avances_aval", LIGNE, AVANCE)
    t = M.poser(t, "gares_decalees/reculs_amont", LIGNE, round(LONG - NEZ_AMONT, 2))
    COMPLEMENT.write_text(t, encoding="utf-8")
    neufs = [gare_aval(), pylone(), gare_amont()]
    for e in neufs:
        G.separer(e["pieces"])
    G.ecrire(neufs, "preyerand_", MATIERES, "py_")
    for e in neufs:
        print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
