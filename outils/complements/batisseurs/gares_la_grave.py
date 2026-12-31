#!/usr/bin/env python3
"""Gares des téléphériques pulsés des Glaciers de la Meije (La Grave, 1976 et 1977), d'après photos et coupe (hors dépôt).

FICHE. Bicâbles à mouvement unidirectionnel, un porteur et un tracteur par voie, cabines de 6 places à PINCES FIXES (ni
lanceur, ni pneus, ni garage) : elles suivent le tracteur autour des roues, au quai comme en ligne ; montée à gauche, voie 6 m.
- Les deux tronçons : 6 trains de 4 cabines (24 par tronçon), un train toutes les 4 min, 440 p/h, 0,30 m/s en gare, sans arrêt.
- Tronçon 1 : 2 424 m, 6,5 m/s, porteurs de 45 mm, tracteur de 36 mm. P0 17C 2S, P1 (pylône-station, quais en escalier et deux
  postes vitrés) 2 × 4S, P2 8S, P3 6S, P4 17S. Pylônes et charpentes brun-gris.
- Tronçon 2 : 2 730 m, 7,5 m/s, porteurs de 44 mm. Pylônes numérotés 0 puis 5 à 10 : 24C, 6S, 8S, 8S, S 10C S, 11S, 11S, blanc cassé.
- En bas de chaque tronçon : roue motrice de 3,65 m couchée sur un massif blanc, porteurs tendus en sortie de gare (deux roues
  pleines et leur fosse). En haut : deux roues de renvoi de 2,80 m côte à côte sous un chariot de tension, contrepoids en puits.
MESURÉ au LiDAR HD de l'IGN : contours, faîtes et rives des toits, planchers, rails, portiques, sol au mètre
(donnees/grave_*_sol.json), place, hauteur et longueur des sabots de chaque pylône (outils/complements/oisans.json).
ESTIMÉ : épaisseurs, intérieurs, escaliers, ouvertures relevées à l'œil, couleurs.

Usage : python3 gares_la_grave.py — remplace les seuls édifices « grave_* » et les matières « gr_* » et « sy_* » du complément.
"""
import json
import math
from pathlib import Path

import gares_sancy as G

G.COMPLEMENT = Path(__file__).resolve().parent.parent / "oisans.json"
SOLS = Path(G.SOL_SOMMET).parent
LAT0, LON0 = 45.0725, 6.17
BOUTS = {"i": ((45.0443271, 6.3031722), (45.0261045, 6.2890575)), "ii": ((45.0261045, 6.2890575), (45.0101363, 6.26346))}     # carte
RECULS = {"i": (25.0, 31.0), "ii": (25.5, 24.0)}                      # gares_decalees du complément (nez au bout des rails)
H = 3.8                                                              # câble tracteur en gare, au-dessus du quai


def jeu(g):
    return (g[1] - LON0) * 111320.0 * math.cos(math.radians(LAT0)), -(g[0] - LAT0) * 111320.0


def ligne(k):
    """Nez aval, nez amont, direction vers l'amont (repère du jeu)."""
    a, b = jeu(BOUTS[k][0]), jeu(BOUTS[k][1])
    lg = math.hypot(b[0] - a[0], b[1] - a[1])
    u = ((b[0] - a[0]) / lg, (b[1] - a[1]) / lg)
    r = RECULS[k]
    return (a[0] + u[0] * r[0], a[1] + u[1] * r[0]), (b[0] - u[0] * r[1], b[1] - u[1] * r[1]), u


NEZ_I0, NEZ_I1, U_I = ligne("i")
NEZ_II0, NEZ_II1, U_II = ligne("ii")
MATIERES = {
    "gr_bardeau": {"c": [0.36, 0.21, 0.13], "rug": 0.9, "lames": 0.16, "couche": True}, "gr_osb": {"c": [0.66, 0.46, 0.24], "rug": 0.9, "crepi": 3.0},
    "gr_toit": {"c": [0.33, 0.29, 0.26], "rug": 0.55, "metal": 0.25, "lames": 0.42}, "gr_brun": {"c": [0.27, 0.235, 0.205], "rug": 0.65, "metal": 0.1},
    "gr_blanc": {"c": [0.86, 0.87, 0.86], "rug": 0.55, "metal": 0.1, "lames": 0.28}, "gr_toit_blanc": {"c": [0.80, 0.82, 0.83], "rug": 0.5, "metal": 0.2, "lames": 0.32},
    "gr_gris": {"c": [0.60, 0.62, 0.63], "rug": 0.6, "metal": 0.1, "lames": 0.28}, "gr_orange": {"c": [0.80, 0.42, 0.10], "rug": 0.8, "lames": 0.12},
    "gr_massif": {"c": [0.90, 0.90, 0.87], "rug": 0.9}, "gr_dalle": {"c": [0.47, 0.46, 0.44], "rug": 0.95, "crepi": 2.2},
    "gr_pierre": {"c": [0.60, 0.53, 0.42], "rug": 0.95, "moellons": 0.4}, "gr_vitre": {"c": [0.12, 0.15, 0.17, 0.55], "rug": 0.1, "metal": 0.2},
    "gr_moteur": {"c": [0.33, 0.35, 0.35], "rug": 0.5, "metal": 0.4}, "gr_bleu": {"c": [0.33, 0.42, 0.50], "rug": 0.7, "metal": 0.3},
    "gr_caillebotis": {"c": [0.35, 0.34, 0.33], "rug": 0.7, "metal": 0.5}, "gr_creme": {"c": [0.79, 0.76, 0.66], "rug": 0.95, "crepi": 1.8},
}
for _k in ("sy_roche", "sy_neige", "sy_blanc", "sy_noir", "sy_galva", "sy_lampe", "sy_rouge", "sy_vitre"):
    MATIERES[_k] = G.MATIERES[_k]


# --- pièces communes ------------------------------------------------------------------------------------------------------

def plan(p, pts, y0, y1, m, dessus=None, solide=True):
    p.append(dict(f="prisme", c=[0, round(y0, 2), 0], h=round(y1 - y0, 2), pts=[G.r2(q) for q in pts], m=m, dessus=dessus or m, solide=solide))


def cloison(p, a, b, y0, ya, yb, m, e=0.16, solide=True):
    """Mur droit de a à b (x, z) dans n'importe quelle direction, de y0 à un dessus en pente (ya en a, yb en b)."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    nx, nz = -(b[1] - a[1]) / lon * e / 2, (b[0] - a[0]) / lon * e / 2
    p.append(dict(f="prisme", c=[0, round(y0, 2), 0], h=1.0, m=m, dessus=m, solide=solide,
                  pts=[G.r2(q) for q in ((a[0] + nx, a[1] + nz, ya - y0), (b[0] + nx, b[1] + nz, yb - y0), (b[0] - nx, b[1] - nz, yb - y0), (a[0] - nx, a[1] - nz, ya - y0))]))


def baie(p, a, b, y0, ya, yb, m, pas=1.2, bas=1.0):
    """Façade vitrée de a à b : vitre, montants, traverse à hauteur d'appui et lisse haute."""
    cloison(p, a, b, y0, ya, yb, "gr_vitre", 0.04)
    n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / pas))
    for k in range(n + 1):
        u = k / n
        x, z, h = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, ya + (yb - ya) * u
        p.barre([x, y0, z], [x, h, z], 0.05, m)
    p.barre([a[0], y0 + bas, a[1]], [b[0], y0 + bas, b[1]], 0.04, m)
    p.barre([a[0], ya, a[1]], [b[0], yb, b[1]], 0.07, m)


def lisse(p, a, b, y, m="gr_brun", h=1.05):
    """Garde-corps de a à b dans n'importe quelle direction, et sa paroi pour le marcheur."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(1, int(round(lon / 1.4)))
    for hh in (0.35, 0.70, h):
        p.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.025, m)
    for k in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        p.barre([x, y, z], [x, y + h, z], 0.03, m)
    cap = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    p.boite([(a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2], [lon, 1.3, 0.08], m, solide=True, vu=False, cap=round(cap, 2))


class Repere:
    """Pièces écrites dans le repère d'une gare (nez, +z vers son fond), rendues dans celui de l'édifice."""

    def __init__(self, o=(0.0, 0.0), f=(0.0, 1.0)):
        self.o, self.f = o, f
        self.cap = round(math.degrees(math.atan2(-f[0], f[1])), 2)

    def __call__(self, x, z):
        return self.o[0] + x * self.f[1] + z * self.f[0], self.o[1] - x * self.f[0] + z * self.f[1]

    def bloc(self, p, c, t, m, solide=False):
        x, z = self(c[0], c[2])
        k = {"cap": self.cap} if abs(self.cap) > 0.01 else {}
        p.boite([x, c[1], z], t, m, solide=solide, **k)

    def fer(self, p, a, b, r, m):
        (xa, za), (xb, zb) = self(a[0], a[2]), self(b[0], b[2])
        p.barre([xa, a[1], za], [xb, b[1], zb], r, m)


def portique(p, r, z, m, sol):
    """Entrée des cabines : palée étroite entre les voies, traverse sous les rails, jambes de force, bandes de guidage basses."""
    for sx in (-1, 1):
        for dz in (0.0, 1.5):
            r.bloc(p, [sx * 0.75, sol, z + dz], [0.2, H + 1.0 - sol, 0.2], m, True)
            r.fer(p, [sx * 0.75, H - 0.6, z + dz], [sx * 2.75, H + 0.85, z + dz], 0.07, m)
        r.fer(p, [sx * 0.75, sol + 0.3, z], [sx * 0.75, H, z + 1.5], 0.05, m)
        r.fer(p, [sx * 0.75, H, z], [sx * 0.75, sol + 0.3, z + 1.5], 0.05, m)
        r.bloc(p, [sx * 0.95, 0.75, z + 1.6], [0.08, 0.34, 4.6], "gr_gris")
    y = sol + 0.4
    while y < H - 1.2:
        for dz in (0.0, 1.5):
            r.fer(p, [-0.75, y, z + dz], [0.75, y + 1.4, z + dz], 0.045, m)
            r.fer(p, [0.75, y, z + dz], [-0.75, y + 1.4, z + dz], 0.045, m)
        y += 1.5
    for dz in (0.0, 1.5):
        r.bloc(p, [0, H + 0.95, z + dz], [6.4, 0.22, 0.18], m)


def motrice(p, r, m):
    """Massif blanc de la motrice entre les deux voies ; dessus, moteur, courroies, réducteur et freins ; la roue est au jeu."""
    r.bloc(p, [0, 0.0, 21.4], [1.25, 2.95, 5.6], "gr_massif", True)
    r.bloc(p, [0, 0.0, 12.6], [1.6, 2.6, 4.2], "gr_massif", True)
    r.bloc(p, [0, 2.0, 16.7], [1.3, 0.6, 4.4], "gr_massif", True)
    r.bloc(p, [0, 2.6, 15.4], [1.9, 0.24, 9.6], m)
    r.bloc(p, [0, 2.84, 12.2], [1.1, 1.0, 1.7], "gr_moteur")              # moteur de secours et moteur électrique
    r.bloc(p, [0.15, 2.84, 14.6], [0.9, 0.95, 1.5], "gr_moteur")
    r.bloc(p, [-0.1, 2.84, 17.2], [1.2, 1.3, 1.2], "gr_brun")             # réducteur
    r.bloc(p, [0.0, 4.15, 17.2], [0.5, 0.35, 0.5], "gr_moteur")
    for sx in (-1, 1):
        r.fer(p, [sx * 0.55, 3.3, 15.4], [sx * 0.55, 3.5, 16.6], 0.09, "sy_rouge")          # freins rouges
        r.bloc(p, [sx * 0.92, 0.55, 17.0], [0.05, 0.26, 13.4], "sy_galva", True)             # glissière basse des cabines
        for z in (11.0, 14.0, 17.0, 20.0, 23.0):
            r.bloc(p, [sx * 0.88, 0.0, z], [0.07, 0.6, 0.07], "sy_galva")
        # charpente qui tient la roue et les rails, du massif au toit
        for z in (10.2, 19.4):
            r.bloc(p, [sx * 0.75, 0.0 if z < 11 else 2.95, z], [0.2, 5.1 - (0.0 if z < 11 else 2.95), 0.2], m)
    r.bloc(p, [0, 4.75, 22.0], [0.9, 0.35, 5.4], m)
    r.bloc(p, [0, 0.55, 24.35], [1.8, 0.26, 0.05], "sy_galva", True)


def renvoi(p, r, m):
    """Chariot de tension suspendu : cadre, deux paliers au-dessus des roues, câbles vers le puits du contrepoids, palée des rails."""
    for sx in (-1, 1):
        r.bloc(p, [sx * 1.6, 4.45, 22.6], [0.22, 0.30, 7.0], m)
        r.bloc(p, [sx * 3.15, 4.85, 21.0], [0.16, 0.26, 9.0], m)             # rails du chariot
        r.fer(p, [sx * 1.6, 4.6, 19.2], [sx * 1.0, 4.6, 14.0], 0.022, "sy_noir")
        r.fer(p, [sx * 1.0, 4.6, 14.0], [sx * 1.0, 0.0, 13.7], 0.022, "sy_noir")
        r.bloc(p, [sx * 1.0, 4.35, 13.9], [0.12, 0.6, 0.6], "sy_blanc")
        for z in (12.6, 15.0):
            r.bloc(p, [sx * 0.62, 0.0, z], [0.22, 5.2, 0.22], m, True)
        r.fer(p, [sx * 0.62, 0.3, 12.6], [sx * 0.62, 4.0, 15.0], 0.05, m)
        r.bloc(p, [sx * 1.05, 0.62, 15.6], [0.07, 0.28, 11.0], "gr_gris", True)      # bande de guidage des caisses
        for z in (11.0, 15.0, 19.0):
            r.bloc(p, [sx * 0.98, 0.0, z], [0.08, 0.66, 0.08], "sy_galva")
    for z in (19.4, 22.6, 25.8):
        r.bloc(p, [0, 4.75, z], [6.5, 0.22, 0.2], m)
    r.bloc(p, [0, 0.62, 21.1], [2.1, 0.28, 0.07], "gr_gris", True)
    r.bloc(p, [0, 0.0, 13.8], [1.9, 0.10, 2.0], "gr_caillebotis")
    r.bloc(p, [0, 0.0, 17.6], [1.0, 0.95, 0.7], "gr_moteur", True)


def longerons(p, r, m, z0=0.0, z1=19.0, serre=False):
    for sx in (-1, 1):
        r.bloc(p, [sx * 3.0, H + 0.95, (z0 + (10.0 if serre else z1)) / 2], [0.16, 0.26, (10.0 if serre else z1) - z0], m)
    for z in ((6.0, 9.5) if serre else (6.0, 10.0, 14.0, 18.0)):
        r.bloc(p, [0, H + 1.18, z], [6.3, 0.2, 0.16], m)


def terrain(p, nom, regle):
    d = json.loads((SOLS / ("grave_%s_sol.json" % nom)).read_text(encoding="utf-8"))
    nx, nz, x0, z0 = d["nx"], d["nz"], d["x0"], d["z0"]
    h = d["h"]
    for _ in range(2):                                        # (ressauts d'un mètre adoucis : en dents de scie à cette maille)
        h = [sum(h[min(max(j + b, 0), nz - 1) * nx + min(max(i + a, 0), nx - 1)] for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2)) / 25.0
             for j in range(nz) for i in range(nx)]
    hs = [round(regle(x0 + i, z0 + j, h[j * nx + i]) + 60.0, 2) for j in range(nz) for i in range(nx)]
    p.append(dict(f="relief", c=G.r2([x0 + (nx - 1) / 2, -60.0, z0 + (nz - 1) / 2]), pas=1.0, n=[nx, nz], h=hs, m="sy_roche", m_plat="sy_neige",
                  fondu=5.0, percer=G.r2([x0, x0 + nx - 1, z0, z0 + nz - 1]), solide=True))


def chemin(p, nom, pts):
    p.append(dict(f="chemin", c=[0, 0, 0], nom=nom, pts=[G.r2(q) for q in pts]))


def tour(r, s=1):
    """Quai d'un train qui s'arrête au sommet de la roue : le long des cabines d'un côté, derrière elles, puis de l'autre."""
    return [[r(s * x, z)[0], 0.0, r(s * x, z)[1]] for x, z in ((4.6, 22.2), (3.4, 27.5), (0.0, 28.1), (-3.4, 27.5), (-4.6, 22.2))]


def edifice(cle, nom, o, f, y, p):
    return dict(cle=cle, nom=nom, x=round(o[0], 2), z=round(o[1], 2), y=y, cap=G.cap_de(f), pieces=p)


# --- gare aval : chalet de bardeaux sous un grand toit de tôle, aile des caisses, garages dessous ------------------------------

def gare_aval():
    p, r = G.P(), Repere()
    z0, z1 = 4.5, 32.0                                       # façade des cabines, pignon vitré (LiDAR)

    def faite(z):
        return 9.65 - 3.5 * (z - z0) / (z1 - z0)

    def demi(z):
        return 10.0 - 3.0 * (z - z0) / (z1 - z0)
    rive = 1.15
    for sx in (-1, 1):
        bas0, bas1 = (sx * demi(z0), z0), (sx * demi(z1), z1)
        # versants (à droite, l'aile coupe le toit : le versant y reste entier, dessous il est ouvert), puis repli de bardeaux
        noue = [(26.4, 6.85, 1.72), (22.0, 1.7, 6.10), (17.6, 7.9, 1.72)] if sx > 0 else []        # (ouvert sous l'aile, jusqu'aux noues)
        q = [(0.0, z0, faite(z0)), (0.0, 17.6, faite(17.6)), (0.0, 22.0, faite(22.0)), (0.0, 26.4, faite(26.4)), (0.0, z1, faite(z1)), (bas1[0], z1, rive)]
        q += [(demi(26.4), 26.4, rive)] + [(x, z, y) for z, x, y in noue] + [(demi(17.6), 17.6, rive)] if sx > 0 else []
        G.nappe(p, [(x, z, y, y - 0.3) for x, z, y in q + [(bas0[0], z0, rive)]], "gr_osb", "gr_toit")
        for (za, zb) in (((z0, 17.6), (26.4, z1)) if sx > 0 else ((z0, z1),)):
            G.nappe(p, [(sx * demi(za), za, rive - 0.05, rive - 0.3), (sx * demi(zb), zb, rive - 0.05, rive - 0.3), (sx * (demi(zb) - 1.7), zb, -0.3, -0.5), (sx * (demi(za) - 1.7), za, -0.3, -0.5)],
                    "gr_bardeau", "gr_bardeau")
        # bandeaux de bardeaux des deux pignons (photo : cadre large qui suit les rampants)
        for z, e in ((z0, -0.12), (z1, 0.12)):
            f, d = faite(z), demi(z)
            for k in range(6):
                x_a, x_b = sx * d * k / 6, sx * d * (k + 1) / 6
                ya, yb = f - (f - rive) * k / 6, f - (f - rive) * (k + 1) / 6
                q = [(x_a, z, ya - 0.02, ya - 1.25), (x_b, z, yb - 0.02, max(yb - 1.25, -0.45)), (x_b, z + e, yb - 0.02, max(yb - 1.25, -0.45)), (x_a, z + e, ya - 0.02, ya - 1.25)]
                G.nappe(p, q, "gr_bardeau")
    plan(p, [(-8.2, 5.0), (8.2, 5.0), (7.2, 17.6), (7.2, 26.4), (5.6, 31.8), (-5.6, 31.8), (-7.2, 18.0)], -0.45, 0.0, "gr_brun", "gr_dalle")
    # dessous : murs de pierre des garages et poteaux de bois
    p.mur(-5.2, 5.2, 8.0, 8.35, -4.6, -0.45, "gr_pierre")
    p.mur(-5.2, 5.2, 30.6, 30.95, -4.6, -0.45, "gr_pierre")
    p.mur(-5.2, -4.85, 8.0, 30.9, -4.6, -0.45, "gr_pierre")
    p.mur(4.85, 5.2, 8.0, 30.9, -4.6, -0.45, "gr_pierre")
    for z in (6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.5):
        for sx in (-1, 1):
            p.boite([sx * (demi(z) - 2.2), -4.6, z], [0.3, 4.15, 0.3], "gr_brun", solide=True)
    # pignon du fond : grande verrière dans son cadre
    f1 = faite(z1)
    for sx in (-1, 1):
        baie(p, (0.0, z1 - 0.35), (sx * 4.9, z1 - 0.35), 0.0, f1 - 1.3, 1.75, "gr_brun", 1.25)
    # intérieur : cloisons de bois à gauche (local, bureau), charpente à arbalétriers
    cloison(p, (-7.4, 6.4), (-6.2, 26.5), 0.0, 2.5, 2.5, "gr_bardeau")
    for z, l in ((9.5, 1.3), (14.0, 1.0), (19.0, 1.3)):
        x = -7.4 + 1.2 * (z - 6.4) / 20.1 + 0.10
        p.boite([x, 1.0 if l > 1.1 else 0.0, z], [0.06, 1.1 if l > 1.1 else 2.1, l], "gr_vitre" if l > 1.1 else "gr_osb")
    for z in (9.0, 14.5, 28.8):
        f, d = faite(z) - 0.42, demi(z)
        for sx in (-1, 1):
            p.barre([0, f, z], [sx * (d - 0.9), rive + 0.35, z], 0.13, "gr_brun")
        p.barre([-1.9, f - 1.45, z], [1.9, f - 1.45, z], 0.09, "gr_brun")
        p.barre([0, f, z], [0, f - 1.45, z], 0.07, "gr_brun")
    for z in (8.0, 13.0):
        p.boite([5.2, 3.75, z], [0.9, 0.05, 1.5], "sy_lampe")                                       # fenêtres de toit
    # aile des caisses : faîte en travers, pignon ouvert sur l'esplanade
    za, zb, zc, xe = 17.4, 22.0, 26.6, 15.0
    for sz, zr in ((-1, za), (1, zb + 4.6)):
        G.nappe(p, [(xe, zb, 6.15, 5.87), (1.7, zb, 6.15, 5.87), (7.9 if sz < 0 else 6.85, zr, 1.7, 1.42), (xe, zr, 1.7, 1.42)], "gr_osb", "gr_toit")
        cloison(p, (7.3, zr - sz * 0.5), (xe - 0.4, zr - sz * 0.5), -0.4, 2.0, 2.0, "gr_bardeau")
        for x_ in (xe,):
            G.nappe(p, [(x_, zb, 6.13, 4.95), (x_, zr, 1.68, 0.55), (x_ + 0.12, zr, 1.68, 0.55), (x_ + 0.12, zb, 6.13, 4.95)], "gr_bardeau")
        p.boite([xe - 0.4, 0.0, zb + sz * 2.6], [0.2, 4.0, 0.2], "gr_brun", solide=True)
    plan(p, [(7.2, 17.6), (16.4, 17.6), (16.4, 26.4), (7.2, 26.4)], -0.6, 0.0, "gr_pierre", "gr_dalle")
    p.mur(7.6, 12.4, 24.3, 24.4, 0.0, 1.05, "gr_bardeau")                                          # caisses
    p.mur(7.6, 12.4, 24.3, 24.4, 1.05, 2.3, "gr_vitre")
    p.mur(7.5, 12.5, 24.2, 26.2, 2.3, 2.42, "gr_osb", solide=False)
    p.texte([10.0, 2.5, 24.15], "CAISSES", -90.0, 0.26, G.BLANC, lumineux=False)
    p.texte([xe + 0.16, 4.1, zb], "TÉLÉPHÉRIQUE", 0.0, 0.34, G.BLANC, lumineux=False)
    # passerelle de bois orange le long de l'aile, côté parking, jardinières fleuries
    plan(p, [(6.6, 27.4), (19.0, 27.4), (19.0, 29.6), (6.0, 29.6)], -0.3, 0.0, "gr_brun", "gr_caillebotis")
    for a, b in (((6.2, 29.55), (19.0, 29.55)),):
        lisse(p, a, b, 0.0, "gr_orange")
        cloison(p, a, b, 0.05, 1.0, 1.0, "gr_orange", 0.08, False)
        p.boite([12.6, 1.0, 29.7], [12.4, 0.22, 0.24], "gr_orange")
        p.boite([12.6, 1.2, 29.7], [12.2, 0.14, 0.20], "sy_rouge")
    for x in (8.0, 13.0, 18.0):
        p.boite([x, -4.6, 29.2], [0.3, 4.3, 0.3], "gr_brun", solide=True)
    # au bord du vide, devant les cabines
    for a, b in (((-8.1, 5.15), (-4.4, 5.15)), ((4.4, 5.15), (8.1, 5.15)), ((-1.6, 5.15), (1.6, 5.15))):
        lisse(p, a, b, 0.0)
    motrice(p, r, "gr_brun")
    longerons(p, r, "gr_brun", 0.0, serre=True)
    p.panneau([-0.03, 1.2, 24.5], 90, 1.1, 0.7, ["BIENVENUE"], ht=0.13)
    p.lampes([(-4.6, 10.0), (4.6, 16.0), (0.0, 28.8), (11.0, 22.0)], 4.4)

    def regle(x, z, h):
        if 14.0 < x and 16.5 < z < 31.0:
            return min(max(h, -0.12), -0.04 if x < 17 else 0.15)
        if -8.5 < x < 14.0 and 4.0 < z < 33.0:
            return min(h, -1.2)
        return h
    terrain(p, "aval", regle)
    aller = [[24.0, 0.1, 22.0], [17.0, 0.0, 22.0], [8.5, 0.0, 22.0], [6.2, 0.0, 22.0]] + tour(r)
    chemin(p, "de l'esplanade à l'embarquement, La Grave", aller)
    chemin(p, "du débarquement à l'esplanade, La Grave", aller[::-1])
    f = (-U_I[0], -U_I[1])
    return edifice("grave_aval", "Téléphérique des Glaciers de la Meije, gare de La Grave", NEZ_I0, f, 1465.35, p)


# --- gare intermédiaire : une seule halle de tôle blanche pour les deux tronçons ------------------------------------------------

def gare_inter():
    p, r1 = G.P(), Repere()
    # nez du tronçon 2 dans le repère du nez amont du tronçon 1
    ex, ez = (U_I[1], -U_I[0]), U_I
    d = (NEZ_II0[0] - NEZ_I1[0], NEZ_II0[1] - NEZ_I1[1])
    o2 = (d[0] * ex[0] + d[1] * ex[1], d[0] * ez[0] + d[1] * ez[1])
    f2 = (-(U_II[0] * ex[0] + U_II[1] * ex[1]), -(U_II[0] * ez[0] + U_II[1] * ez[1]))
    r2 = Repere(o2, f2)
    # toit en losange allongé (LiDAR) : faîte d'une pointe à l'autre, rives en contrebas
    A, B, C, D, E, F, K, L = (-0.3, 11.1), (11.9, 21.3), (11.9, 37.5), (2.4, 51.8), (-7.5, 56.3), (-12.5, 45.8), (-8.9, 34.8), (-8.7, 18.6)

    def fa(z):
        u = (z - A[1]) / (E[1] - A[1])
        return (A[0] + (E[0] - A[0]) * u, z), 7.30 - 0.45 * u
    hr = {B: 3.85, C: 3.85, D: 4.6, F: 4.0, K: 3.7, L: 3.7}
    for cote in ((B, C, D), (L, K, F)):
        for k, q in enumerate(cote):
            (fx, fz), fy = fa(q[1])
            if k == 0:
                G.nappe(p, [(A[0], A[1], 7.30, 7.05), (fx, fz, fy, fy - 0.25), (q[0], q[1], hr[q], hr[q] - 0.25)], "gr_gris", "gr_toit_blanc")
            else:
                s = cote[k - 1]
                (gx, gz), gy = fa(s[1])
                G.nappe(p, [(gx, gz, gy, gy - 0.25), (fx, fz, fy, fy - 0.25), (q[0], q[1], hr[q], hr[q] - 0.25), (s[0], s[1], hr[s], hr[s] - 0.25)], "gr_gris", "gr_toit_blanc")
            if k == 2:
                G.nappe(p, [(fx, fz, fy, fy - 0.25), (E[0], E[1], 6.85, 6.60), (q[0], q[1], hr[q], hr[q] - 0.25)], "gr_gris", "gr_toit_blanc")
    # planchers sur socle blanc ; à droite l'escalier d'accès descend entre la halle et l'annexe
    plan(p, [(-0.3, 11.6), (8.9, 19.2), (8.9, 34.8), (-8.7, 34.8), (-8.5, 18.8)], -7.5, 0.0, "gr_creme", "gr_dalle")
    plan(p, [(-8.7, 34.8), (8.9, 34.8), (8.9, 41.8), (2.3, 51.4), (-7.3, 55.6), (-12.1, 45.8)], -5.5, 0.0, "gr_creme", "gr_dalle")
    plan(p, [(8.9, 19.2), (11.7, 21.5), (11.7, 33.2), (8.9, 33.2)], -6.5, 0.0, "gr_creme", "gr_dalle")
    y_b = -2.88
    p.escalier(10.3, 33.2, 0.0, 16, (0, 1), 2.3, "gr_bleu")
    plan(p, [(8.95, 38.0), (11.8, 38.0), (13.2, 42.0), (13.2, 45.5), (8.95, 45.5)], y_b - 2.0, y_b, "gr_creme", "gr_dalle")
    for x in (9.05, 11.5):
        p.barre([x, 1.0, 33.2], [x, y_b + 1.0, 38.0], 0.03, "sy_galva")
        for k in range(5):
            p.barre([x, -y_b * -k / 4, 33.2 + 1.2 * k], [x, 1.0 + y_b * k / 4, 33.2 + 1.2 * k], 0.025, "sy_galva")
    lisse(p, (8.85, 33.4), (8.85, 41.6), 0.0, "gr_gris")
    # murs de tôle blanche, bas gris ; ouverts aux deux bouts sur les câbles
    def mur(a, b, ya, yb, bas=0.0, haut_gris=1.0):
        cloison(p, a, b, bas, haut_gris, haut_gris, "gr_gris")
        cloison(p, a, b, haut_gris, ya, yb, "gr_blanc")
    mur((11.75, 21.6), (11.75, 37.4), 3.65, 3.65, -5.0, -1.4)
    mur((5.6, 16.2), (11.7, 21.4), 5.2, 3.65)
    mur((-5.6, 16.0), (-8.6, 18.8), 5.0, 3.5)
    mur((-8.6, 18.8), (-8.8, 34.8), 3.5, 3.5)
    mur((-8.8, 34.8), (-12.2, 45.7), 3.5, 3.8)
    mur((8.8, 41.8), (3.6, 49.6), 4.0, 4.4)
    cloison(p, (11.75, 37.5), (8.85, 41.8), y_b + 2.35, 3.7, 4.0, "gr_blanc")                          # linteau de l'entrée
    p.boite([11.75, y_b, 38.2], [0.2, 2.35, 0.2], "gr_blanc", solide=True)
    p.texte([11.2, y_b + 2.75, 40.6], "PEYROU D'AMONT  2416 m", 34.0, 0.24, G.SOMBRE, lumineux=False)
    for z in (25.0, 27.2, 29.4, 31.6):                                                             # bandeau de fenêtres
        p.boite([11.86, 1.5, z], [0.06, 0.85, 1.7], "gr_vitre")
    for k in range(4):
        u = 0.25 + 0.17 * k
        x, z = -8.8 - 3.4 * u, 34.8 + 10.9 * u
        p.boite([x - 0.1, 1.5, z], [0.10, 0.85, 1.4], "gr_vitre", cap=17.3)
    # annexe blanche à droite de l'entrée (LiDAR), terrasse basse
    p.append(dict(f="prisme", c=[0, -7.0, 0], h=5.0, m="gr_blanc", dessus="gr_toit_blanc", solide=True,
                  pts=[G.r2(q) for q in ((14.2, 21.8, 9.6), (13.6, 35.2, 11.4), (19.2, 36.6, 9.4), (20.4, 23.2, 8.2))]))
    # charpente : fermes sous le toit
    for z in (22.0, 28.5, 35.0, 41.5, 47.0):
        (fx, _), fy = fa(z)
        xg = -8.3 if z < 34.8 else -8.3 - 3.4 * (z - 34.8) / 11.0
        xd = 11.4 if z < 37.5 else 11.4 - 9.4 * (z - 37.5) / 14.3
        p.barre([fx, fy - 0.42, z], [xd, 3.55 if z < 37.5 else 4.1, z], 0.11, "gr_brun")
        p.barre([fx, fy - 0.42, z], [xg, 3.45, z], 0.11, "gr_brun")
        p.barre([fx - 2.6, fy - 1.42, z], [fx + 2.6, fy - 1.3, z], 0.07, "gr_brun")
    # poste du conducteur, vitré, contre le mur de droite
    p.mur(8.7, 11.6, 24.0, 24.1, 0.0, 1.05, "gr_bardeau")
    p.mur(8.7, 8.8, 24.0, 29.0, 0.0, 1.05, "gr_bardeau")
    p.mur(8.7, 8.8, 24.0, 29.0, 1.05, 2.4, "gr_vitre")
    p.mur(8.7, 11.6, 24.0, 24.1, 1.05, 2.4, "gr_vitre")
    p.mur(8.7, 11.6, 28.9, 29.0, 0.0, 2.4, "gr_bardeau")
    # tronçon 1, arrivée ; tronçon 2, départ
    renvoi(p, r1, "gr_brun")
    longerons(p, r1, "gr_brun")
    portique(p, r1, 3.0, "gr_brun", -8.5)
    motrice(p, r2, "gr_brun")
    longerons(p, r2, "gr_gris", 0.0, serre=True)
    # bords du vide
    lisse(p, (-1.5, 12.9), (1.4, 13.2), 0.0)
    lisse(p, (4.6, 15.8), (5.6, 16.6), 0.0)
    lisse(p, (-12.0, 46.2), (-11.2, 48.2), 0.0)
    a, b = r2(-1.4, 1.2), r2(1.4, 1.2)
    p.panneau([8.64, 1.3, 26.4], 180, 1.8, 0.6, ["TRONÇON 2  GLACIER"], ht=0.15)
    p.lampes([(6.2, 25.0), (6.4, 38.0), (-6.4, 27.0), (-7.0, 41.0), (0.0, 29.0)], 3.4)

    def regle(x, z, h):
        if x > 8.0 and 37.0 < z < 56.0:                       # palier de neige devant la porte, fondu tout autour
            q = max(0.0, x - 14.6) / 9.0 + max(0.0, z - 47.0) / 8.0
            return h + (min(max(h, y_b - 0.18), y_b - 0.10) - h) * max(0.0, 1.0 - q)
        if 8.0 < x < 13.0 and 30.0 < z <= 37.0:
            return min(h, y_b - 0.4)
        if -12.5 < x < 12.0 and 11.0 < z < 57.0:
            return min(h, -0.8)
        return h
    terrain(p, "inter", regle)
    bas = [[11.8, y_b + 0.15, 47.0], [11.3, y_b, 44.5], [10.3, y_b, 40.6], [10.3, y_b, 38.2], [10.3, 0.0, 33.0], [7.6, 0.0, 32.0]]
    un = [[6.4, 0.0, 27.0]] + tour(r1)
    deux = [[5.6, 0.0, 34.4]] + tour(r2, -1)
    chemin(p, "de la neige à l'embarquement du tronçon 1, Peyrou d'Amont", bas + un)
    chemin(p, "du débarquement du tronçon 1 à la neige, Peyrou d'Amont", (bas + un)[::-1])
    chemin(p, "de la neige à l'embarquement du tronçon 2, Peyrou d'Amont", bas + deux)
    chemin(p, "du débarquement du tronçon 2 à la neige, Peyrou d'Amont", (bas + deux)[::-1])
    chemin(p, "d'un tronçon à l'autre, Peyrou d'Amont", [un[1], un[0], [6.6, 0.0, 31.0]] + deux)
    return edifice("grave_inter", "Téléphériques des Glaciers de la Meije, gare de Peyrou d'Amont", NEZ_I1, U_I, 2420.15, p)


# --- gare amont : losange blanc dont une pointe touche terre, façade vitrée au sud ----------------------------------------------

def gare_amont():
    p, r = G.P(), Repere()
    A, S, T, B, C, D = (0.3, 9.7), (13.1, 21.5), (0.3, 36.5), (-10.8, 23.8), (-10.8, 13.8), (-5.2, 13.8)
    hf, hb = 7.35, 3.05

    def gauche(x):
        return hf - (hf - hb) * (0.3 - x) / 11.1

    def droite(x):
        return hf - (hf - 0.12) * (x - 0.3) / 12.8
    G.nappe(p, [(*A, hf, hf - 0.25), (*S, 0.12, 0.0), (*T, hf, hf - 0.25)], "gr_gris", "gr_toit_blanc")
    G.nappe(p, [(*A, hf, hf - 0.25), (*T, hf, hf - 0.25), (*B, hb, hb - 0.25), (*C, hb, hb - 0.25), (*D, gauche(-5.2), gauche(-5.2) - 0.25)], "gr_gris", "gr_toit_blanc")
    plan(p, [(0.3, 10.3), (12.4, 21.5), (0.3, 35.6), (-10.6, 23.7), (-10.6, 14.0), (-5.2, 14.0)], -6.5, 0.0, "gr_blanc", "gr_dalle")

    def mur(a, b, m="gr_blanc", y0=0.0):
        h = [(gauche(q[0]) if q[0] < 0.3 else droite(q[0])) - 0.27 for q in (a, b)]
        cloison(p, a, b, y0, h[0], h[1], m)
    mur((-10.65, 13.95), (-10.65, 23.7))
    mur((-10.65, 23.7), (0.2, 35.7))
    mur((-10.65, 13.95), (-5.4, 13.95))
    mur((5.4, 14.7), (11.6, 20.6))
    p.fen([-8.2, 1.3, 13.84], 270, 1, 1.0, 0.8, 0.8, cadre="gr_gris")
    # façade du glacier : vitrages à montants sombres, porte au milieu
    def f(u):
        x, z = 0.3 + 12.1 * u, 35.7 - 14.2 * u
        return (x, z), droite(x) - 0.27
    for u0, u1 in ((0.0, 0.40), (0.56, 0.84)):
        (a, ha), (b, hb2) = f(u0), f(u1)
        baie(p, a, b, 0.0, ha, hb2, "gr_brun", 1.1)
    (a, ha), (b, hb2) = f(0.40), f(0.56)
    baie(p, a, b, 2.3, ha, hb2, "gr_brun", 1.1, 0.02)
    # escalier de service à la pointe, charpente, poste du conducteur
    for z in (15.5, 20.5, 25.5, 30.5):
        xd = 0.3 + (12.0 * (z - 10.3) / 11.2 if z < 21.5 else 12.0 * (35.6 - z) / 14.1)
        xg = -10.4 if z < 23.7 else -10.4 + 10.6 * (z - 23.7) / 12.0
        p.barre([0.3, hf - 0.42, z], [xd - 0.8, droite(xd - 0.8) - 0.4, z], 0.11, "gr_brun")
        p.barre([0.3, hf - 0.42, z], [xg + 0.3, gauche(xg + 0.3) - 0.4, z], 0.11, "gr_brun")
    p.mur(-10.4, -6.6, 24.0, 24.1, 0.0, 2.4, "gr_bardeau")
    p.mur(-6.7, -6.6, 17.0, 24.0, 0.0, 1.0, "gr_bardeau")
    p.mur(-6.7, -6.6, 17.0, 24.0, 1.0, 2.4, "gr_vitre")
    p.mur(-10.4, -6.6, 16.9, 17.0, 0.0, 2.4, "gr_bardeau")
    p.mur(-10.4, -6.6, 16.9, 24.1, 2.4, 2.5, "gr_bardeau", solide=False)
    renvoi(p, r, "gr_brun")
    longerons(p, r, "gr_brun")
    portique(p, r, 0.6, "gr_brun", -5.2)
    lisse(p, (-1.5, 12.2), (1.7, 12.2), 0.0)
    lisse(p, (-5.3, 14.1), (-4.6, 14.1), 0.0)
    (a, _), (b, _) = f(0.40), f(0.56)
    p.texte([(a[0] + b[0]) / 2 + 0.12, 2.45, (a[1] + b[1]) / 2 + 0.12], "GLACIERS DE LA MEIJE  3200 m", 40.4, 0.2, G.BLANC, lumineux=False)
    p.lampes([(6.0, 24.0), (-4.8, 27.0), (0.3, 31.0)], 2.9)
    dalle = [f(0.36)[0], f(0.60)[0], (10.6, 32.8), (7.6, 35.4)]
    plan(p, dalle, -0.8, 0.0, "gr_dalle", "gr_caillebotis")

    def regle(x, z, h):
        bord = 21.5 + (12.4 - x) * 14.2 / 12.1
        if x > 2.0 and bord + 0.4 < z < bord + 11.0:
            return min(max(h, -0.35), -0.06)
        if -11.0 < x < 12.8 and 9.0 < z < 37.0:
            return min(h, -0.5)
        return h
    terrain(p, "amont", regle)
    aller = [[13.5, -0.1, 35.5], [8.8, 0.0, 31.6], [6.1, 0.0, 28.9], [5.3, 0.0, 26.0]] + tour(r)
    chemin(p, "du glacier à l'embarquement, Glaciers de la Meije", aller)
    chemin(p, "du débarquement au glacier, Glaciers de la Meije", aller[::-1])
    return edifice("grave_amont", "Téléphérique des Glaciers de la Meije, gare des Ruillans", NEZ_II1, U_II, 3196.95, p)


# --- P1, pylône-station : jambes, quais en escalier et postes vitrés (les sabots sont au jeu) ------------------------------------

def pylone_station():
    """Repère : z = 0 au milieu du pylône, +z vers l'amont ; niveau zéro = palier du bas."""
    p, y0 = G.P(), 1725.2
    o = (NEZ_I0[0] + U_I[0] * 769.0, NEZ_I0[1] + U_I[1] * 769.0)

    def cable(z):                                             # tracteur (LiDAR : rail du porteur, 0,55 m plus haut)
        return 7.9 + 0.405 * z

    def sol(z):
        return -7.0 + 0.42 * z if z < 12 else -1.9 + 0.15 * (z - 12)
    m = "gr_brun"
    # deux palées de quatre jambes évasées, sous les poutres de la tête
    pieds = {}
    for z, zp in ((-5.2, -2.6), (5.2, 6.4)):
        for sx in (-1, 1):
            haut, bas = [sx * 1.25, cable(z) - 0.75, z], [sx * 2.9, sol(zp) - 0.5, zp]
            p.barre(bas, haut, 0.15, m)
            p.boite([bas[0], bas[1] - 0.9, bas[2]], [1.3, 1.7, 1.3], "gr_dalle")
            pieds[(z, sx)] = (bas, haut)

    def entre(q, u):
        return [q[0][k] + (q[1][k] - q[0][k]) * u for k in range(3)]
    for z in (-5.2, 5.2):
        a, b = pieds[(z, -1)], pieds[(z, 1)]
        for u0, u1 in ((0.05, 0.42), (0.42, 0.74), (0.74, 1.0)):
            p.barre(entre(a, u0), entre(b, u1), 0.07, m)
            p.barre(entre(b, u0), entre(a, u1), 0.07, m)
            p.barre(entre(a, u1), entre(b, u1), 0.08, m)
    for sx in (-1, 1):
        a, b = pieds[(-5.2, sx)], pieds[(5.2, sx)]
        for u0, u1 in ((0.05, 0.5), (0.5, 1.0)):
            p.barre(entre(a, u0), entre(b, u1), 0.07, m)
            p.barre(entre(b, u0), entre(a, u1), 0.07, m)
            p.barre(entre(a, u1), entre(b, u1), 0.08, m)
    # quais : une marche de tôle tous les 45 cm, au niveau des cabines, du palier du bas à celui du haut
    n, z_b, z_h = 40, -9.0, 9.4
    for sx in (-1, 1):
        for k in range(n):
            z = z_b + (z_h - z_b) * (k + 0.5) / n
            p.boite([sx * 4.65, cable(z) - H - 0.10, z], [1.15, 0.08, 0.47], "gr_caillebotis", solide=True)
        ya, yb = cable(z_b) - H, cable(z_h) - H
        for x in (4.05, 5.25):
            p.barre([sx * x, ya - 0.25, z_b], [sx * x, yb - 0.25, z_h], 0.10, m)
        for hh in (0.5, 1.05):
            p.barre([sx * 5.25, ya + hh, z_b], [sx * 5.25, yb + hh, z_h], 0.03, m)
        for k in range(13):
            z = z_b + (z_h - z_b) * k / 12
            p.barre([sx * 5.25, cable(z) - H - 0.2, z], [sx * 5.25, cable(z) - H + 1.05, z], 0.03, m)
        # béquilles
        for z in (-8.6, -2.6, 3.4, 9.0):
            for x in (4.1, 5.2):
                p.barre([sx * x, sol(z) - 0.6, z], [sx * x, cable(z) - H - 0.2, z], 0.07, m)
            p.barre([sx * 4.1, sol(z) + 0.4, z], [sx * 5.2, cable(z) - H - 0.4, z], 0.04, m)
        p.barre([sx * 4.1, cable(-2.6) - H - 1.6, -2.6], [sx * 1.6, cable(-2.6) - H - 2.4, -2.6], 0.08, m)
        # poste vitré du bas, au bout du quai (LiDAR : 2 m de côté, à 6,5 m de l'axe)
        x, z = sx * 6.3, -11.6
        y = cable(z_b) - H
        p.boite([sx * 5.9, y - 0.12, -10.6], [3.4, 0.12, 3.4], "gr_caillebotis", solide=True)
        p.boite([x, y, z], [1.9, 1.1, 1.9], "gr_gris", solide=True)
        p.boite([x, y + 1.1, z], [1.86, 1.0, 1.86], "gr_vitre", solide=True)
        p.boite([x, y + 2.1, z], [2.1, 0.12, 2.1], "gr_gris")
        for ax in (-0.93, 0.93):
            for az in (-0.93, 0.93):
                p.boite([x + ax, y + 1.1, z + az], [0.08, 1.0, 0.08], "gr_brun")
        for ax in (-0.8, 0.8):
            p.barre([x + ax, sol(z) - 0.6, z], [x + ax, y - 0.1, z], 0.08, m)
    # passerelle du palier haut au sol, côté amont ; elle relie aussi les deux quais, sous les cabines
    y = cable(z_h) - H
    p.escalier(4.65, z_h + 0.1, y, 26, (0, 1), 1.15, "gr_caillebotis")
    return edifice("grave_p1", "Téléphérique des Glaciers de la Meije, pylône-station P1", o, U_I, y0, p)


def main() -> None:
    neufs = [gare_aval(), gare_inter(), gare_amont(), pylone_station()]
    for e in neufs:
        G.separer(e["pieces"])
    G.ecrire(neufs, "grave_", MATIERES, ("gr_", "sy_"))
    for e in neufs:
        print("%-14s %3d pièces  x %.2f z %.2f" % (e["cle"], len(e["pieces"]), e["x"], e["z"]))


if __name__ == "__main__":
    main()
