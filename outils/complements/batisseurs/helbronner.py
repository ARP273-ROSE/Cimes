"""Pointe Helbronner : gare amont du Skyway Monte Bianco et gare aval du Panoramic Mont-Blanc.

MESURÉ sur l'orthophotographie de l'IGN (échelle : la terrasse ronde, Ø 15,5 m) : corps du Panoramic 8 à 9 m de large pour 17 à
19 m de long, annexe de bois de 5,8 × 17 m au nord-est, aile basse de 7 × 11 m au sud-ouest ; terrasse ronde, verrière et avancées
du Skyway, et leur place par rapport au Panoramic. MESURÉ sur la coupe de la gare du Skyway (~14 px/m, cabines à quai = origine) :
avancées, sabots, roues, fosse, verrière, niveaux de 4,2 m, terrasse à 16 m des quais.
NIVEAUX. Publié : quais du Skyway à 3 451 m, terrasse à 3 466 m. Deux photos prises de loin, presque à l'horizontale (Dent du
Géant, aiguilles d'Entrèves), montrent le plancher du Panoramic AU MÊME niveau que les quais du Skyway (à 1 m près) et son toit
9 m plus haut, sous la terrasse ronde : les deux gares sont de plain-pied (3 462 m est l'altitude de la pointe, pas du plancher).
PLACE. L'orthophotographie est décalée d'environ 7,4 m par rapport à l'axe de la carte (baies du Panoramic contre sa ligne) ; le
même décalage est ôté au Skyway, dont le bout de ligne est alors 6 m au sud-ouest et 10 m plus bas sur la ligne que sur la carte
(réglage « amont_mesure »).
ESTIMÉ : entraxes gardés du jeu (4 m au Panoramic pour ~3,3 m ; 8 m au Skyway pour ~11 m), donc corps du Panoramic 1 m plus large
que mesuré et quais du Skyway resserrés ; intérieurs, passage couvert, escalier de sortie, arrière des blocs, couleurs à l'œil.

Usage : python3 helbronner.py (puis completer_station.py) : ne remplace que ces deux édifices, leurs matières et leurs réglages.
"""
import json
import math

import gares_sancy as G
import panoramic as P
from montenvers import COMPLEMENT

PANO, SKY = "tph12_panoramic_mont_blanc", "tph75_skyway_monte_bianco"
NIVEAU = 3451.0                                   # quais des deux gares (publié pour le Skyway)
SOL = -2.0                                        # terrain autour, sous le plancher (soubassement de pierre des photos)
SKY_AVAL = (45.8292632, 6.9497855)
L_ROND = 26.8                                     # de la cabine à quai au centre de la terrasse ronde (coupe)
DECAL_ORTHO = 7.4
H_SKY, PENTE_SKY = 7.86, 0.5375                   # porteur à vide au-dessus du quai, pente (banc_fonds_cables)
VOIE, BORD = 4.0, 1.64                            # demi-entraxe du Skyway, demi-largeur des baies
MATIERES_MAX = 95                                 # (edifices_domaine.gd : au-delà, les dernières matières sont ignorées, tout devient gris)
MATIERES = {
    "he_tole": {"c": [0.55, 0.57, 0.58], "rug": 0.5, "metal": 0.4, "lames": 0.45}, "he_toit": {"c": [0.62, 0.64, 0.66], "rug": 0.45, "metal": 0.45, "lames": 0.6},
    "he_blanc": {"c": [0.86, 0.88, 0.89], "rug": 0.5, "metal": 0.15},
   
    "he_pierre": {"c": [0.74, 0.71, 0.64], "rug": 0.95, "moellons": 0.28},
    "he_bois": {"c": [0.80, 0.52, 0.26], "rug": 0.8, "lames": 0.16, "couche": True},
   
}

_a, _b = P.projeter(*P.AVAL), P.projeter(*P.AMONT)


def _unite(a, b):
    n = math.dist(a, b)
    return ((b[0] - a[0]) / n, (b[1] - a[1]) / n)

U = _unite(_a, _b)                                # Panoramic, vers l'Aiguille du Midi
W = (-U[1], U[0])                                 # en travers, vers le nord-est
FACADE = (_a[0] + 13.0 * U[0], _a[1] + 13.0 * U[1])
ROND = tuple(_a[i] - 13.7 * U[i] + (DECAL_ORTHO - 13.3) * W[i] for i in (0, 1))
V = _unite(ROND, P.projeter(*SKY_AVAL))           # Skyway, vers la vallée
CABINES = (ROND[0] + L_ROND * V[0], ROND[1] + L_ROND * V[1])


def _vers_monde(o, fond, x, z):
    return (o[0] + x * fond[1] + z * fond[0], o[1] - x * fond[0] + z * fond[1])


def sky_vers_pano(x, z):
    """Point du repère du Skyway (x vers le sud-ouest, z vers le fond) dans celui du Panoramic (x nord-est, z vers le fond)."""
    q = _vers_monde(CABINES, (-V[0], -V[1]), x, z)
    d = (q[0] - FACADE[0], q[1] - FACADE[1])
    return (d[0] * W[0] + d[1] * W[1], -(d[0] * U[0] + d[1] * U[1]))


def pano_vers_sky(x, z):
    q = _vers_monde(FACADE, (-U[0], -U[1]), x, z)
    d = (q[0] - CABINES[0], q[1] - CABINES[1])
    return (d[0] * -V[1] + d[1] * V[0], -(d[0] * V[0] + d[1] * V[1]))


class Gare(G.P):
    def fer(self, a, b, l, h, m="pm_gris"):
        self.append(dict(f="barre", c=G.r2(a), b=G.r2(b), r=0.05, t=[l, h], m=m))

    def paroi(self, a, b, ya, yb, e, m, solide=True):
        """Mur droit de a à b (x, z), d'aplomb, de ya à yb."""
        n = math.dist(a, b)
        nx, nz = -(b[1] - a[1]) / n * e / 2, (b[0] - a[0]) / n * e / 2
        self.append(dict(f="prisme", c=[0, round(ya, 2), 0], h=round(yb - ya, 2), m=m, dessus=m, solide=solide,
                         pts=[G.r2(q) for q in ((a[0] + nx, a[1] + nz), (b[0] + nx, b[1] + nz), (b[0] - nx, b[1] - nz), (a[0] - nx, a[1] - nz))]))

    def bloc(self, pts, bas, m, dessus):
        """Volume plein : pts [x, z, hauteur du dessus]."""
        self.append(dict(f="prisme", c=[0, bas, 0], h=1.0, m=m, dessus=dessus, solide=True, pts=[G.r2((q[0], q[1], q[2] - bas)) for q in pts]))

    def disque(self, c, r, l, m):
        self.append(dict(f="barre", c=G.r2([c[0] - l / 2, c[1], c[2]]), b=G.r2([c[0] + l / 2, c[1], c[2]]), r=r, m=m))

    def garde_z(self, a, b, y, m="he_blanc"):
        G.garde4(self, a, b, y, m)


# ------------------------------------------------------------------------------------------------ Panoramic Mont-Blanc

XSO, XNE, XB, XA = -5.3, 4.6, 10.3, -12.3        # corps, bord de l'annexe de bois, bord de l'aile basse
ZF, H_TOIT, BAIE = 21.1, 8.6, 5.2                # fond de la halle, dessus du toit, hauteur des baies
LIEN = (-5.3, 0.7, 24.2)                         # passage couvert vers le Skyway : x0, x1, bout
PORTE_LIEN = (-5.0, -3.3)
SORTIE = (21.5, 22.7)


def gare_panoramic(machines):
    """Halle, annexe, aile, toit-terrasse et passage ; `machines` : la machinerie (panoramic_gares.helbronner), même repère."""
    p = Gare()
    b, bl = "pm_blanc", "blanc_gris"
    # plancher, corniche de la façade sur ses corbeaux, soubassement de pierre
    p.mur(XSO, XNE, -0.9, ZF + 0.3, -0.35, -0.02, "pm_massif")
    for x in (-4.6, -3.3, 0.0, 3.3, 4.2):
        p.boite([x, -0.75, -0.45], [0.35, 0.4, 0.8], "pm_beton")
    p.mur(XSO, XNE, 0.05, ZF + 0.3, -9.0, -0.35, "he_pierre")
    # façade : deux baies hautes, portes noires relevées, fentes des porteurs
    trous = [(s * 2.0 - 1.25, s * 2.0 + 1.25, 0.0, BAIE) for s in (-1, 1)]
    G.mur_troue(p, "x", 0.0, 0.35, XSO, XNE, -0.02, H_TOIT, trous, b)
    p.mur(-0.45, 0.45, -1.2, 0.0, -0.35, 3.3, b)                                             # pile entre les baies, sous les derniers galets
    for s in (-1, 1):
        for e in (-1, 1):
            p.boite([s * 2.0 + e * 1.30, 0, -0.03], [0.10, BAIE + 0.1, 0.10], "pm_noir")
        p.boite([s * 2.0, BAIE, -0.03], [2.7, 0.12, 0.10], "pm_noir")
        p.boite([s * 2.0, 6.0, -0.02], [0.12, 0.5, 0.08], "pm_noir")
        p.boite([s * 3.35, 0.0, -0.70], [0.06, 1.1, 0.06], "pm_noir")
    # murs : sud-ouest plein, nord-est ouvert sur l'annexe, fond avec la porte du passage
    p.mur(XSO, XSO + 0.3, 0.35, ZF + 0.3, -0.02, H_TOIT, b)
    G.mur_troue(p, "z", XNE - 0.3, XNE, 0.35, ZF + 0.3, -0.02, H_TOIT, [(2.6, 7.4, -0.02, 2.9), (9.2, 15.2, -0.02, 2.9)], b)
    G.mur_troue(p, "x", ZF, ZF + 0.3, XSO + 0.3, XNE - 0.3, -0.02, H_TOIT, [(PORTE_LIEN[0], PORTE_LIEN[1], -0.02, 2.4)], b)
    # toit-terrasse : bandeau gris bleu, platelage, garde-corps à cadres
    p.mur(XSO + 0.3, XNE - 0.3, 0.35, ZF, H_TOIT - 0.35, H_TOIT, "pm_beton")
    for x0, x1, z0, z1 in ((XSO - 0.12, XNE + 0.12, -0.12, 0.3), (XSO - 0.12, XSO + 0.3, 0.3, ZF + 0.3), (XNE - 0.3, XNE + 0.12, 0.3, ZF + 0.3)):
        p.mur(x0, x1, z0, z1, H_TOIT, H_TOIT + 0.42, "he_tole")
    p.mur(XSO + 0.3, XNE - 0.3, 0.3, ZF + 0.3, H_TOIT, H_TOIT + 0.10, "pm_massif")
    for q0, q1 in (((XSO + 0.05, 0.1), (XNE - 0.1, 0.1)), ((XSO + 0.05, 0.1), (XSO + 0.05, 12.0)), ((XNE - 0.1, 0.1), (XNE - 0.1, 12.0))):
        G.garde4(p, q0, q1, H_TOIT + 0.42, "pm_noir", lisses=(0.15, 0.6, 1.05), poteau=1.7)
    # édicule blanc, cheminée jaune sur son pied
    p.mur(-3.6, 1.6, 12.6, 18.2, H_TOIT, 11.8, bl)
    p.mur(-3.8, 1.8, 12.4, 18.4, 11.8, 12.0, "he_blanc")
    for dx in (-0.6, 0.6):
        for dz in (-0.6, 0.6):
            p.barre([-4.2 + dx, H_TOIT, 14.6 + dz], [-4.2 + dx * 0.9, 12.6, 14.6 + dz * 0.9], 0.07, "pm_noir")
    for y in (10.0, 11.4):
        for k in range(4):
            c = [(-0.6, -0.6), (0.6, -0.6), (0.6, 0.6), (-0.6, 0.6)]
            p.barre([-4.2 + c[k][0], y, 14.6 + c[k][1]], [-4.2 + c[(k + 1) % 4][0], y, 14.6 + c[(k + 1) % 4][1]], 0.04, "pm_noir")
    p.cyl([-4.2, 12.6, 14.6], 0.75, 7.0, "pm_jaune")
    for y in (14.4, 16.6, 19.5):
        p.cyl([-4.2, y, 14.6], 0.79, 0.12, "pm_jaune")
    # annexe de bois, en encorbellement : plancher, clins, toit clair bombé, deux bandeaux vitrés
    za, zb = 0.6, 17.6
    p.mur(XNE, XB, za, zb, -0.35, -0.02, "platelage")
    arc = [(XNE, 6.9), (6.2, 6.55), (7.8, 5.85), (9.2, 4.95), (XB + 0.25, 3.95)]
    for (x0, y0), (x1, y1) in zip(arc, arc[1:]):
        G.nappe(p, [[x0, za - 0.25, y0, y0 - 0.16], [x1, za - 0.25, y1, y1 - 0.16], [x1, zb + 0.25, y1, y1 - 0.16], [x0, zb + 0.25, y0, y0 - 0.16]], "he_blanc")
        for z0, z1 in ((za, za + 0.15), (zb - 0.15, zb)):
            xe = min(x1, XB)
            ye = y0 + (y1 - y0) * (xe - x0) / (x1 - x0)
            p.prisme(-0.3, [[x0, z0, y0 + 0.16], [xe, z0, ye + 0.16], [xe, z1, ye + 0.16], [x0, z1, y0 + 0.16]], "he_bois", solide=True)
    G.mur_troue(p, "z", XB - 0.15, XB, za + 0.15, zb - 0.15, -0.3, 4.0, [(5.0, 8.0, 1.2, 2.3), (9.0, 12.0, 1.2, 2.3)], "he_bois")
    for z in (6.5, 10.5):
        p.boite([XB - 0.08, 1.2, z], [0.05, 1.1, 3.0], "vitre", solide=True)
    for z in (1.0, 5.2, 9.3, 13.4, 17.2):                                                     # contrefiches noires sous le plancher
        p.fer([XB - 0.3, -0.42, z], [XNE, -0.42, z], 0.12, 0.16, "pm_noir")
        p.fer([XB - 0.4, -0.45, z], [XNE + 0.1, -2.6, z], 0.10, 0.12, "pm_noir")
        p.fer([7.3, -0.45, z], [XNE + 0.1, -1.7, z], 0.08, 0.08, "pm_noir")
    # aile basse, au sud-ouest : toit en pente légère, porte vitrée sur un balcon
    z1 = 11.0
    p.bloc([[XSO, 0.25, 7.9], [XA, 0.25, 7.1], [XA, z1, 7.1], [XSO, z1, 7.9]], -7.0, b, "he_blanc")
    G.nappe(p, [[XSO, -0.1, 8.12, 7.92], [XA - 0.3, -0.1, 7.3, 7.1], [XA - 0.3, z1 + 0.3, 7.3, 7.1], [XSO, z1 + 0.3, 8.12, 7.92]], "he_blanc")
    p.boite([-6.5, 4.4, 0.24], [1.0, 1.0, 0.06], "vitre")
    p.boite([-6.7, 0.0, 0.24], [1.9, 2.5, 0.06], "vitre")
    p.mur(-9.6, XSO, -1.0, 0.25, -0.35, -0.02, "pm_massif")
    G.garde4(p, (-9.6, -0.95), (XSO, -0.95), 0.0, "pm_noir")
    # bords de la corniche, 2 m au-dessus de la neige : garde-corps hors des baies, paroi invisible pour le marcheur devant les baies
    # (les cabines passent)
    G.garde4(p, (-9.55, -0.9), (-9.55, 0.2), 0.0, "pm_noir")
    G.garde4(p, (XSO, -0.86), (-3.35, -0.86), 0.0, "pm_noir")
    G.garde4(p, (3.35, -0.86), (XNE - 0.05, -0.86), 0.0, "pm_noir")
    G.garde4(p, (XNE - 0.05, -0.86), (XNE - 0.05, 0.0), 0.0, "pm_noir")
    p.boite([0.0, 0.0, -0.86], [6.7, 1.1, 0.08], "pm_noir", solide=True, vu=False)
    for z in (3.0, 7.5):
        p.boite([XA - 0.02, 3.2, z], [0.06, 1.1, 1.4], "vitre")
    # passage couvert vers le Skyway, blanc, deux rangs de fenêtres, sortie au nord-est
    x0, x1, zl = LIEN
    p.mur(x0, x1, ZF + 0.3, zl, -9.0, -0.35, "pm_beton")
    p.mur(x0, x1, ZF + 0.3, zl, -0.35, -0.02, "pm_massif")
    p.mur(x0, x0 + 0.25, ZF + 0.3, 22.9, -0.02, 7.2, b)
    G.mur_troue(p, "z", x1 - 0.25, x1, ZF + 0.3, 22.9, -0.02, 7.2, [(SORTIE[0], SORTIE[1], -0.02, 2.4)], b)
    p.mur(x0 - 0.1, x1 + 0.1, ZF + 0.3, 22.9, 7.2, 7.5, "he_blanc")
    p.mur(x0 + 0.25, x1 - 0.25, ZF + 0.3, 22.9, 3.0, 3.2, bl)
    p.boite([x1 + 0.02, 4.4, 21.8], [0.06, 0.8, 1.6], "vitre")
    # palier de sortie et escalier vers l'arête (2 m)
    p.mur(x1, 5.0, 21.4, 22.75, -2.6, -0.02, "pm_beton")
    p.escalier(5.0, 22.08, -0.02, 11, (1, 0), 1.35, "pm_beton", pas=0.32, h=0.19)
    for z in (21.43, 22.7):
        G.garde4(p, (x1 + 0.1, z), (5.0, z), 0.0, "pm_noir")
        for hh in (0.55, 1.05):
            p.barre([5.0, hh, z], [8.5, hh - 2.1, z], 0.022, "pm_noir")
        p.boite([6.75, -2.1, z], [3.5, 3.45, 0.1], "pm_noir", solide=True, vu=False)           # (paroi invisible : les barres n'arrêtent pas)
    for z in (3.0, 9.0, 15.0):                                                                # éclairage de l'annexe
        p.boite([7.0, 4.6, z], [0.2, 0.08, 1.3], "pm_lampe")
    p.boite([-2.3, 2.9, 21.8], [1.4, 0.08, 0.2], "pm_lampe")
    # trajets à pied contrôlés (banc_chemin_pied) : quai du Skyway → halle du Panoramic → sortie
    quai, hall = sky_vers_pano(0.0, 0.0), [sky_vers_pano(0.0, z) for z in (5.0, 29.0)]
    lien = (-3.0, 21.8)
    tour = [quai, hall[0], hall[1], lien, (-4.15, 19.8), (-4.15, 4.0), (-4.15, 19.8), lien, (2.5, 22.08), (4.6, 22.08)]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="quai du Skyway, halle du Panoramic, sortie",
                  pts=[[round(x, 2), 0.0, round(z, 2)] for x, z in tour] + [[9.8, SOL, 22.08]]))
    for s, n in ((-1, "nord-est"), (1, "sud-ouest")):
        pts = [sky_vers_pano(s * 8.0, 0.0), sky_vers_pano(s * 8.0, 5.0), sky_vers_pano(0.0, 5.0), hall[1]]
        p.append(dict(f="chemin", c=[0, 0, 0], nom="quai du Skyway, %s" % n, pts=[[round(x, 2), 0.0, round(z, 2)] for x, z in pts]))
    p.extend(machines)
    return dict(cle="pm_gare_helbronner", nom="Panoramic Mont-Blanc, gare de la Pointe Helbronner", x=round(FACADE[0], 2), z=round(FACADE[1], 2),
                y=NIVEAU, cap=G.cap_de((-U[0], -U[1])), pieces=p)


# ------------------------------------------------------------------------------------------------ Skyway Monte Bianco

R_SELLE, R_TRAC, Z_SELLE, Z_TRAC = 1.75, 1.45, 5.9, 5.6
FIN_PORTEUR, Y_TRACTEUR = (18.3, -3.3), -9.6


def traces():
    """Bouts des câbles derrière la cabine : porteur sur sa selle puis droit vers la tomme du sous-sol, tracteur sur sa roue
    puis d'aplomb dans la fosse du contrepoids (coupe)."""
    G.GARES["he"], G.PENTES["he"] = dict(H=H_SKY), PENTE_SKY
    cp, por = G.enrouler("he", 0.0, (("roue", Z_SELLE, R_SELLE), ("point", *FIN_PORTEUR)))
    ct, tra = G.enrouler("he", G.DY_TRACTEUR, (("roue", Z_TRAC, R_TRAC), ("point", round(Z_TRAC + R_TRAC + G.R_CABLE + 0.01, 3), Y_TRACTEUR)))
    return cp[0], por, ct[0], tra


def y_cable(z):
    return H_SKY + PENTE_SKY * z


def sabot(p, s, cs, por, ct):
    """Sabot d'une voie : garnitures sous les deux porteurs, joues, poutre du côté intérieur sur une tour en V, selle, roue du
    tracteur, roues orange du câble de secours sur leurs portiques, passerelles."""
    x = s * VOIE
    zs = [-3.4, -1.0, 1.4, por[0][0]]
    for z0, z1 in zip(zs, zs[1:]):
        for e in (-0.35, 0.35):
            p.fer([x + e, y_cable(z0) - 0.075, z0], [x + e, y_cable(z1) - 0.075, z1], 0.09, 0.09, "pm_gris")
        for e in (-0.45, 0.45):
            p.fer([x + e, y_cable(z0) - 0.44, z0], [x + e, y_cable(z1) - 0.44, z1], 0.04, 0.64, "pm_gris")
    xi = x - s * 1.75
    p.fer([xi, y_cable(-3.0) - 0.95, -3.0], [xi, y_cable(5.4) - 0.95, 5.4], 0.30, 0.46, "pm_gris")
    for z in (-2.8, -0.4, 2.0, 4.0):
        y = y_cable(z)
        p.fer([xi, y - 0.86, z], [x - s * 0.43, y - 0.86, z], 0.20, 0.16, "pm_gris")
        p.disque([x, y - G.DY_TRACTEUR - 0.14, z], 0.12, 0.10, "pm_jaune")
    # selle : garniture courbe sous chaque porteur, joues rondes
    pts = [[por[0][0], y_cable(por[0][0])]] + [q for q in por[1:-1]]
    for e in (-0.35, 0.35):
        for q0, q1 in zip(pts, pts[1:]):
            p.fer([x + e, q0[1] - 0.06, q0[0]], [x + e, q1[1] - 0.06, q1[0]], 0.12, 0.10, "pm_jaune")
        p.disque([x + e, cs[1], cs[0]], R_SELLE - 0.12, 0.05, "pm_gris")
    p.append(dict(f="poulie", c=[x, round(ct[1], 3), ct[0]], axe=[1, 0, 0], r=R_TRAC, r_cable=R_TRAC + G.R_CABLE, rapport=1.0, l=0.16, style="roue",
                  m="pm_jaune", ligne=SKY, cote=s))
    p.disque([x, cs[1], cs[0]], 0.14, 4.2, "pm_noir")
    # tour en V : deux jambes de chaque côté de la voie, posées sur le plancher de la halle
    for xj in (xi, x + s * 1.95):
        for z in (4.0, 9.6):
            p.fer([xj, 0.0, z], [xj, cs[1], cs[0]], 0.34, 0.40, "pm_gris")
            p.boite([xj, 0.0, z + (cs[0] - z) * 0.1], [0.5, 2.2, 0.6], "pm_gris", solide=True, vu=False)
    # câble de secours : deux roues orange au-dessus, leurs portiques, plateforme à garde-corps
    for z, y, r in ((3.6, 13.3, 0.75), (8.3, 13.0, 0.75)):
        p.disque([x, y, z], r, 0.14, "pm_jaune")
        p.disque([x, y, z], 0.10, 0.7, "pm_noir")
        for e in (-0.3, 0.3):
            p.fer([x + e, y, z], [x + e, cs[1] + 1.0, cs[0] + (0.9 if z > 6 else -0.9)], 0.10, 0.16, "pm_gris")
    p.fer([x - 0.3, 14.3, 3.2], [x - 0.3, 14.3, 8.8], 0.14, 0.18, "pm_gris")
    p.fer([x - 0.3, 13.3, 3.6], [x - 0.3, 14.3, 3.6], 0.12, 0.14, "pm_gris")
    p.fer([x - 0.3, 13.0, 8.3], [x - 0.3, 14.3, 8.3], 0.12, 0.14, "pm_gris")
    xp = x + s * 1.3
    p.mur(xp - 0.45, xp + 0.45, 3.4, 9.4, 11.6, 11.68, "pm_gris", solide=False)
    for h in (0.55, 1.05):
        p.barre([xp + s * 0.42, 11.68 + h, 3.4], [xp + s * 0.42, 11.68 + h, 9.4], 0.022, "he_blanc")
    for k in range(5):
        p.barre([xp + s * 0.42, 11.68, 3.4 + 1.5 * k], [xp + s * 0.42, 12.73, 3.4 + 1.5 * k], 0.022, "he_blanc")
    p.fer([x + s * 1.95, cs[1], cs[0]], [xp + s * 0.3, 11.6, cs[0]], 0.14, 0.14, "pm_gris")


def avancee(p, s):
    """Quai en porte-à-faux : s = 0 au milieu (embarquement), −1 et 1 dehors (débarquement) ; vitrages vers les cabines, ouverts
    devant les portes, pointe penchée vers la vallée, flanc incliné."""
    bord = VOIE - BORD if s == 0 else s * (VOIE + BORD)
    dehors = -bord if s == 0 else s * 10.6
    xa, xb = min(bord, dehors), max(bord, dehors)
    p.mur(xa, xb, -4.9, 3.4, -0.5, 0.0, "pm_massif")
    p.append(dict(f="prisme", c=[0, -1.7, 0], h=1.2, m="he_tole", dessus="he_tole", solide=False, pts=[G.r2(q) for q in ((xa, -4.2), (xb, -4.2), (xb, 3.4), (xa, 3.4))]))
    xt = [xa, xb] if s == 0 else ([xa - 0.9, xb] if s < 0 else [xa, xb + 0.9])                # toit de tôle, montant vers la halle
    for z0, y0, z1, y1 in ((-6.5, 4.1, 1.9, 5.3), (1.9, 5.3, 3.6, 5.8)):
        G.nappe(p, [[xt[0], z0, y0 + 0.2, y0], [xt[1], z0, y0 + 0.2, y0], [xt[1], z1, y1 + 0.2, y1], [xt[0], z1, y1 + 0.2, y1]], "he_toit")
    # pointe vitrée, penchée en avant
    G.nappe(p, [[xa, -6.4, 4.1, 4.0], [xb, -6.4, 4.1, 4.0], [xb, -4.9, 0.1, 0.0], [xa, -4.9, 0.1, 0.0]], "pm_vitre")
    p.mur(xa, xb, -5.0, -4.85, 0.0, 4.0, "pm_vitre", solide=True)
    p.pop()
    p.boite([(xa + xb) / 2, 0.0, -4.9], [xb - xa, 3.0, 0.1], "pm_vitre", solide=True, vu=False)
    n = max(2, round((xb - xa) / 1.7))
    for k in range(n + 1):
        x = xa + (xb - xa) * k / n
        p.fer([x, 0.0, -4.9], [x, 4.05, -6.4], 0.09, 0.12, "he_blanc")
    for u in (0.02, 0.3):
        p.fer([xa, 4.05 * u, -4.9 - 1.5 * u], [xb, 4.05 * u, -4.9 - 1.5 * u], 0.08, 0.08, "he_blanc")
    # vitrages le long des cabines
    for b, sens in ([(bord, -1), (-bord, 1)] if s == 0 else [(bord, s)]):
        x = b + sens * 0.24
        for z0, z1 in ((-4.9, -0.95), (0.95, 3.4)):
            p.mur(x - 0.03, x + 0.03, z0, z1, 0.0, 3.9, "pm_vitre")
            p.fer([x, 0.06, z0], [x, 0.06, z1], 0.10, 0.12, "he_blanc")
            p.fer([x, 1.05, z0], [x, 1.05, z1], 0.07, 0.07, "he_blanc")
        for z in (-4.9, -2.9, -0.95, 0.95, 3.35):
            p.boite([x, 0.0, z], [0.10, 4.35 if z < 0 else 5.0, 0.10], "he_blanc")
        p.mur(x - 0.03, x + 0.03, -0.95, 0.95, 2.45, 3.9, "pm_vitre")
        p.boite([x, 2.35, 0.0], [0.10, 0.12, 1.9], "he_blanc")
    if s:
        # flanc dehors : allège de tôle, vitrage penché à croisillons blancs, bandeau
        x0, x1 = s * 10.6, s * 11.4
        p.mur(s * 10.5, s * 10.62, -4.9, 12.0, 0.0, 0.8, "he_tole")
        p.boite([s * 10.56, 0.8, 3.55], [0.1, 2.2, 16.9], "pm_vitre", solide=True, vu=False)
        for z0, z1 in ((-5.2, 2.6), (3.6, 11.4)):
            G.nappe(p, [[x0, z0, 0.8, 0.72], [x1, z0, 3.8, 3.72], [x1, z1, 3.8, 3.72], [x0, z1, 0.8, 0.72]], "pm_vitre")
            m = 4
            for k in range(m):
                a, b = z0 + (z1 - z0) * k / m, z0 + (z1 - z0) * (k + 1) / m
                p.fer([x0, 0.8, a], [x1, 3.8, (a + b) / 2], 0.10, 0.12, "he_blanc")
                p.fer([x1, 3.8, (a + b) / 2], [x0, 0.8, b], 0.10, 0.12, "he_blanc")
        G.nappe(p, [[x0, 2.6, 0.8, 0.70], [x1, 2.6, 3.8, 3.70], [x1, 3.6, 3.8, 3.70], [x0, 3.6, 0.8, 0.70]], "he_tole")
        p.append(dict(f="prisme", c=[0, 3.75, 0], h=1.0, m="he_tole", dessus="he_toit", solide=False,
                      pts=[G.r2(q) for q in ((x1 - s * 0.05, -6.3, 0.5), (x1 + s * 0.05, -6.3, 0.5), (x1 + s * 0.05, 12.0, 2.6), (x1 - s * 0.05, 12.0, 2.6))]))


def gare_skyway():
    p = Gare()
    cs, por, ct, tra = traces()
    for s in (-1, 0, 1):
        avancee(p, s)
    for s in (-1, 1):
        sabot(p, s, cs, por, ct)
    # planchers ; deux trémies sous les tracteurs
    z0, zc, z1 = 3.4, 12.0, 31.3
    X, XC = 10.6, 9.0
    p.mur(-X, X, z0, 6.4, -0.5, 0.0, "pm_massif")
    for a, b in ((-X, -4.7), (-3.3, 3.3), (4.7, X)):
        p.mur(a, b, 6.4, 7.8, -0.5, 0.0, "pm_massif")
    p.mur(-X, X, 7.8, zc, -0.5, 0.0, "pm_massif")
    p.mur(-XC, XC, zc, z1, -0.5, 0.0, "pm_massif")
    # dessous : tour de béton creuse de la fosse, socle ancré dans la pointe
    for a, b, c, d in ((-6.3, 6.3, 5.4, 5.8), (-6.3, 6.3, 10.3, 10.7), (-6.3, -5.9, 5.8, 10.3), (5.9, 6.3, 5.8, 10.3)):
        p.mur(a, b, c, d, -26.0, -0.5, "pm_beton")
    p.mur(-5.9, 5.9, 5.8, 10.3, -14.1, -13.7, "pm_beton")
    p.mur(-8.4, 8.4, 10.7, z1, -22.0, -0.5, "pm_beton")
    p.append(dict(f="prisme", c=[0, -1.7, 0], h=1.2, m="he_tole", dessus="he_tole", solide=False, pts=[[-X, 3.4], [X, 3.4], [X, zc], [-X, zc]]))
    for s in (-1, 1):
        for z in (-3.6, 1.0):                                                                 # jambes de force sous les avancées
            p.fer([s * 8.4, -1.7, z], [s * 6.3, -7.5, 5.6], 0.30, 0.36, "pm_gris")
        p.append(dict(f="contrepoids", c=[s * VOIE, -13.4, round(tra[-1][0], 2)], r=0.55, h=2.6, m="pm_gris", ligne=SKY, brin="tracteur", cote=s,
                      gain=0.5, course=[-0.3, 1.2], haut=Y_TRACTEUR))
        # cage vitrée autour des câbles qui descendent dans la halle
        x0, x1 = s * 3.25, s * 4.75
        for a, b, c, d in ((x0, x0 + s * 0.05, 6.2, 16.6), (x1, x1 - s * 0.05, 6.2, 16.6), (x0, x1, 6.2, 6.25), (x0, x1, 16.55, 16.6)):
            p.mur(min(a, b), max(a, b), c, d, 0.0, 3.0, "pm_vitre")
        for z in (6.2, 9.7, 13.1, 16.6):
            for x in (x0, x1):
                p.boite([x, 0.0, z], [0.09, 3.05, 0.09], "he_blanc")
        for x in (x0, x1):
            p.fer([x, 3.05, 6.2], [x, 3.05, 16.6], 0.09, 0.09, "he_blanc")
        # fond des baies des cabines
        p.mur(min(s * 2.44, s * 5.56), max(s * 2.44, s * 5.56), 3.4, 3.46, 0.0, 5.7, "pm_vitre")
        for x in (s * 2.44, s * 4.0, s * 5.56):
            p.boite([x, 0.0, 3.43], [0.10, 5.75, 0.10], "he_blanc")
        for y in (0.05, 1.1, 3.0):
            p.fer([s * 2.44, y, 3.43], [s * 5.56, y, 3.43], 0.08, 0.08, "he_blanc")
        # toits de tôle de part et d'autre de la verrière, murs du corps
        a, b = s * 4.95, s * 11.5
        G.nappe(p, [[a, 3.6, 6.0, 5.8], [b, 3.6, 6.0, 5.8], [b, 12.2, 7.2, 7.0], [a, 12.2, 7.2, 7.0]], "he_toit")
        p.mur(min(s * 9.0, s * 11.4), max(s * 9.0, s * 11.4), zc - 0.15, zc, 0.0, 6.9, "he_tole")
        p.mur(min(s * 4.95, s * 9.0), max(s * 4.95, s * 9.0), zc - 0.15, zc, 4.2, 13.0, "he_tole")
        p.mur(min(s * 8.8, s * 9.0), max(s * 8.8, s * 9.0), zc, z1, 0.0, 13.0, "he_tole")
        p.mur(min(s * 4.95, s * 9.0), max(s * 4.95, s * 9.0), zc - 0.2, 21.4, 13.0, 13.3, "he_toit")
        # joues de la verrière
        G.pan(p, min(s * 4.85, s * 5.0), max(s * 4.85, s * 5.0), 6.8, 21.4, 5.9, 6.75, 16.6, "he_tole")
    # verrière solaire penchée vers la vallée : neuf travées, cadres blancs
    def yv(z):
        return 6.6 + (16.5 - 6.6) * (z - 6.8) / 14.6
    G.nappe(p, [[-4.85, 6.8, yv(6.8), yv(6.8) - 0.1], [4.85, 6.8, yv(6.8), yv(6.8) - 0.1], [4.85, 21.4, yv(21.4), yv(21.4) - 0.1], [-4.85, 21.4, yv(21.4), yv(21.4) - 0.1]], "vitre")
    for k in range(7):
        x = -4.85 + 9.7 * k / 6
        p.fer([x, yv(6.8) + 0.05, 6.8], [x, yv(21.4) + 0.05, 21.4], 0.14, 0.18, "he_blanc")
    for k in range(10):
        z = 6.8 + 14.6 * k / 9
        p.fer([-4.85, yv(z) + 0.03, z], [4.85, yv(z) + 0.03, z], 0.10, 0.12, "he_blanc")
    G.nappe(p, [[-4.95, 3.6, 6.0, 5.8], [4.95, 3.6, 6.0, 5.8], [4.95, 6.9, 6.75, 6.55], [-4.95, 6.9, 6.75, 6.55]], "he_toit")
    # étages derrière la halle haute : plafond du niveau des quais, garde-corps vitré, fond de bois, toit, mur arrière percé
    p.mur(-8.8, 8.8, 16.7, z1 - 0.2, 4.0, 4.3, "he_blanc")
    for a, b in ((-8.8, -4.95), (4.95, 8.8)):
        p.mur(a, b, zc, 16.7, 4.0, 4.3, "he_blanc")
    p.mur(-4.9, 4.9, 16.7, 16.76, 4.3, 5.4, "pm_vitre")
    p.mur(-4.85, 4.85, 21.4, 21.6, 4.3, 16.4, "he_bois")
    p.mur(-XC - 0.2, XC + 0.2, 21.4, z1 + 0.2, 13.0, 13.3, "he_toit")
    (xa, _), (xb, _) = pano_vers_sky(0.45, 23.0), pano_vers_sky(-5.05, 23.0)
    G.mur_troue(p, "x", z1 - 0.2, z1, -XC, XC, 0.0, 13.0, [(min(xa, xb), max(xa, xb), 0.0, 2.9)], "he_tole")
    # bloc nord-est (x < 0) : terrasse de bois sur le toit, grande baie ; bloc sud-ouest ; aile arrière
    ne = [(-9.0, 14.2), (-14.5, 15.5), (-16.0, 24.5), (-9.0, 28.5)]
    p.bloc([(x, z, 10.2) for x, z in ne], -14.0, "he_tole", "platelage")
    for a, b in zip(ne, ne[1:]):
        for hh in (0.5, 1.05):
            p.barre([a[0], 10.2 + hh, a[1]], [b[0], 10.2 + hh, b[1]], 0.025, "he_blanc")
        for k in range(6):
            q = [a[i] + (b[i] - a[i]) * k / 5 for i in (0, 1)]
            p.barre([q[0], 10.2, q[1]], [q[0], 11.25, q[1]], 0.03, "he_blanc")

    def baie(a, b, u0, u1, y0, y1, n, m):
        """Baie vitrée posée sur une face oblique, cadre et croisillons blancs."""
        lon = math.dist(a, b)
        nx, nz = (b[1] - a[1]) / lon * 0.06, -(b[0] - a[0]) / lon * 0.06
        if (nx * (a[0]) + nz * (a[1] - 20.0)) < 0:
            nx, nz = -nx, -nz

        def pt(u):
            return (a[0] + (b[0] - a[0]) * u / lon + nx, a[1] + (b[1] - a[1]) * u / lon + nz)
        p.paroi(pt(u0), pt(u1), y0, y1, 0.08, "vitre", solide=False)
        for k in range(n + 1):
            q = pt(u0 + (u1 - u0) * k / n)
            p.fer([q[0], y0, q[1]], [q[0], y1, q[1]], 0.18, 0.18, "he_blanc")
        for k in range(m + 1):
            y = y0 + (y1 - y0) * k / m
            p.fer([pt(u0)[0], y, pt(u0)[1]], [pt(u1)[0], y, pt(u1)[1]], 0.16, 0.16, "he_blanc")
    baie(ne[1], ne[2], 1.5, 7.3, 1.6, 8.2, 3, 4)
    so = [(9.0, 15.4, 9.4), (16.5, 19.4, 7.4), (13.5, 27.0, 7.4), (9.0, 27.0, 9.4)]
    p.bloc(so, -16.0, "he_tole", "he_toit")
    baie(so[1][:2], so[2][:2], 1.2, 6.6, 1.8, 6.2, 4, 2)
    p.bloc([(5.2, 31.4, 6.6), (9.0, 27.6, 6.6), (15.5, 33.0, 5.4), (13.6, 37.0, 5.4), (7.0, 34.6, 6.6)], -14.0, "he_tole", "he_toit")
    # terrasse ronde : poteau central, charpente blanche en étoile, platelage, garde-corps ; escalier blanc
    zr, yt = L_ROND, 16.0
    p.cyl([0, 13.3, zr], 1.5, yt - 13.7, "he_blanc")
    n = 20
    for k in range(n):
        a = 2 * math.pi * k / n
        c, d = math.cos(a), math.sin(a)
        p.fer([1.3 * c, 13.7, zr + 1.3 * d], [7.3 * c, yt - 0.42, zr + 7.3 * d], 0.14, 0.24, "he_blanc")
        p.fer([1.0 * c, yt - 0.42, zr + 1.0 * d], [7.6 * c, yt - 0.42, zr + 7.6 * d], 0.10, 0.18, "he_blanc")
        b = 2 * math.pi * (k + 1) / n
        p.fer([7.62 * c, yt - 0.42, zr + 7.62 * d], [7.62 * math.cos(b), yt - 0.42, zr + 7.62 * math.sin(b)], 0.16, 0.34, "he_blanc")
        p.fer([4.4 * c, yt - 0.5, zr + 4.4 * d], [4.4 * math.cos(b), yt - 0.5, zr + 4.4 * math.sin(b)], 0.12, 0.20, "he_blanc")
    p.cyl([0, yt - 0.3, zr], 7.75, 0.3, "he_toit", solide=True)
    p.append(dict(f="garde_corps", c=[0, yt, zr], r=7.65, h=1.15, m="he_blanc"))
    for k in range(13):
        a = math.pi * (0.55 + 0.055 * k)
        p.boite([8.6 * math.cos(a), 13.3 + 0.2 * (k + 1), zr + 8.6 * math.sin(a)], [1.2, 0.06, 0.42], "he_blanc", cap=round(math.degrees(a), 1))
    # mât blanc, éclairage
    p.barre([-7.6, 5.6, 2.8], [-7.6, 18.0, 2.8], 0.09, "he_blanc")
    for y in (9.0, 12.0, 15.0, 17.0):
        p.barre([-8.1, y, 2.8], [-7.1, y, 2.8], 0.03, "he_blanc")
    for z in (20.0, 24.0, 28.0):
        for x in (-4.5, 0.0, 4.5):
            p.boite([x, 3.9, z], [0.25, 0.08, 1.6], "pm_lampe")
    for x, y in ((0.0, 4.9), (-8.0, 4.9), (8.0, 4.9)):
        p.boite([x, 4.3, -1.0], [0.25, 0.08, 1.8], "pm_lampe")
    return dict(cle="gare_skyway_helbronner", nom="Gare Skyway de la Pointe Helbronner", x=round(CABINES[0], 2), z=round(CABINES[1], 2), y=NIVEAU,
                cap=G.cap_de((-V[0], -V[1])), pieces=p,
                remplace=[_contour([(-16, -6), (-16, 29), (16, 38), (16, -6)], CABINES, (-V[0], -V[1])), _contour([(-12.5, -1), (-12.5, 23), (10.5, 23), (10.5, -1)], FACADE, (-U[0], -U[1]))])


def _contour(pts, o, fond):
    """Emprise où les bâtiments de la carte sont remplacés ([lat, lon])."""
    out = []
    for x, z in pts:
        q = _vers_monde(o, fond, x, z)
        out.append([round(45.915 - q[1] / 111320.0, 6), round(6.865 + q[0] / (111320.0 * math.cos(math.radians(45.915))), 6)])
    return out

SOURCE = (" Pointe Helbronner (02/01/2027) : gares du Skyway et du Panoramic refaites d'après l'orthophotographie de l'IGN, la coupe et"
          " les photographies publiques des deux appareils (consultées, rien n'en est copié) ; quais du Skyway publiés à 3451 m, terrasse"
          " à 3466 m ; plancher du Panoramic au même niveau, lu sur deux photos de loin ; intérieurs et passage ESTIMÉS.")


def reglages(d):
    k = d["cables"][SKY]
    k.pop("garde_corps", None)
    _, por, _, tra = traces()
    k.update(gare_batie="amont", quai_bati="amont", arrivee_pente="amont", quai_amont=NIVEAU, fond_porteur_amont=por, fond_tracteur_amont=tra)
    d["lignes"][SKY]["amont_mesure"] = [round(45.915 - CABINES[1] / 111320.0, 7), round(6.865 + CABINES[0] / (111320.0 * math.cos(math.radians(45.915))), 7)]
    d["cables"][PANO].update(quai_aval=NIVEAU, arche_accueil=False)            # (l'arche du jeu tombait dans la halle du Skyway)
    d["couloirs_cable"] = [q for q in d["couloirs_cable"] if not (q[0] == PANO and q[1])]       # (la gare domine l'arête : rien à creuser)
    d["paliers"] = [q for q in d["paliers"] if q[0][0][0] != PANO] + [[[[PANO, True, 0.0, False]], NIVEAU + SOL, 13.0, 30.0]]


def main() -> None:
    import panoramic_gares as M
    brut = COMPLEMENT.read_text(encoding="utf-8")
    d = json.loads(brut)
    reglages(d)
    d["gares_decalees"]["avances_aval"][PANO] = M.AVANCE - (M.L_HELB - M.L_GARE + M.RENTRE)
    neufs = {e["cle"]: e for e in (gare_skyway(), gare_panoramic(M.helbronner(M.H_CABLE, 1)))}
    for e in neufs.values():
        G.separer(e["pieces"])
        e["pieces"] = list(e["pieces"])
        print("%-26s %4d pièces" % (e["cle"], len(e["pieces"])))
    d["edifices"] = [neufs.get(e["cle"], e) for e in d["edifices"]]
    d["matieres"] = {k: v for k, v in d["matieres"].items() if not k.startswith("he_")} | MATIERES | M.MATIERES
    vues = {v for e in d["edifices"] for q in e["pieces"] for v in q.values() if isinstance(v, str)}
    d["matieres"] = {k: v for k, v in d["matieres"].items() if k in vues}
    if len(d["matieres"]) > MATIERES_MAX:
        raise SystemExit("%d matières, %d au plus" % (len(d["matieres"]), MATIERES_MAX))
    if SOURCE not in d["sources"]:
        d["sources"] += SOURCE
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + ("\n" if brut.endswith("\n") else ""), encoding="utf-8")


if __name__ == "__main__":
    main()
