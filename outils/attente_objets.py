"""Objets de l'écran de chargement : gares, pylône, cabines, sapins, chamois, premier plan (voir dessin_attente.py)."""
import math

import numpy as np

from attente_pinceau import Couche, alpha, lisse, mix, rgb

# Géométrie de la ligne : LES MÊMES VALEURS dans moteur_cimes/attente_voie.gd (tests/test_ecran_attente.py les compare).
ANCRE = (208.0, 612.0)            # bout du câble porteur, au fond de la halle du bas
PYLONE = (770.0, 392.0)           # dessus du sabot du pylône
SABOT_HAUT = (1180.0, 258.0)      # dessus du sabot de la gare du haut ; le câble y devient un rail, vers la droite
RAIL_FIN = 1306.0
RAYON_PYLONE, RAYON_HAUT = 84.0, 70.0
LOIN = (7.0, -7.0)                # décalage à l'écran de la deuxième voie, derrière
SOL_BAS, SOL_HAUT = 688.0, 345.0  # quais
CAISSE = 1.18                     # échelle de la cabine
GALETS = (3.4, 10.2, 17.0, 23.8)  # demi-écarts des galets du chariot, le long du câble
R_GALET = 3.0
# Câble tracteur : poulies et galets (voir attente_voie.gd). Déviations : [voie proche, voie du fond], repère de la voie.
POULIE, DEVIATION = 18.0, 10.0
MOTRICE = (153.0, 662.0)
TENDEUR = (1354.0, 298.0)
DEV_BAS = ((181.0, 631.0), (138.0, 639.0))
DEV_HAUT = ((1326.0, 274.0), (1355.0, 274.0))
SOUS_SABOT, R_SUPPORT, DEMI_TRACTEUR = 8.8, 2.4, 0.45
GALETS_PYLONE = (-0.66, -0.57, -0.48, -0.39, -0.30, -0.21, -0.12, -0.03, 0.06)
GALETS_HAUT = (-0.58, -0.48, -0.38, -0.28, -0.18, -0.08, 0.02)
SUSPENTE = 7.0                    # rallonge de la suspente : le toit reste loin du câble dans la pente la plus raide

NOIR = rgb('#0a0e1c')
ACIER = rgb('#1b2238')
ACIER_L = rgb('#5b6a94')
NEIGE = rgb('#eef3ff')
NEIGE_O = rgb('#8fa3d6')
CHAUD = rgb('#ffcf86')


def rect(c, x0, y0, x1, y1, col, frange=True):
    c.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, frange)


def vert(y0, y1, haut, bas):
    """Dégradé vertical : couleur(x, y)."""
    return lambda x, y: mix(haut, bas, (y - y0) / ((y1 - y0) or 1.0))


def poutre(c, a, b, l, col=ACIER, clair=ACIER_L):
    """Profilé : corps sombre, arête prise par la lumière."""
    c.ligne([a, b], l, col)
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy) or 1.0
    nx, ny = dy / n, -dx / n
    if ny > 0 or (abs(ny) < 1e-6 and nx < 0):
        nx, ny = -nx, -ny
    k = l * 0.32
    c.ligne([(a[0] + nx * k, a[1] + ny * k), (b[0] + nx * k, b[1] + ny * k)], max(l * 0.22, 0.45), clair)


def sabot(c, x, y, R, a0, a1, galets, o, l):
    """Sabot : le porteur repose dans sa gorge ; dessous, les axes des galets qui portent le tracteur (galets : jeu)."""
    cy = y + R
    arc = [(x + (R - 1.4) * math.sin(a), cy - (R - 1.4) * math.cos(a)) for a in np.linspace(a0, a1, 22)]
    bas = [(x + (R - 6.8) * math.sin(a), cy - (R - 6.8) * math.cos(a)) for a in np.linspace(a1 - .05, a0 + .07, 16)]
    c.poly(arc + bas, o)
    c.ligne(arc, 1.2, l)
    for a in np.linspace(a0 + .1, a1 - .08, 8):
        c.ligne([(x + (R - 2.6) * math.sin(a), cy - (R - 2.6) * math.cos(a)), (x + (R - 6.4) * math.sin(a), cy - (R - 6.4) * math.cos(a))], .7, mix(o, l, .55))
    r = R - SOUS_SABOT - DEMI_TRACTEUR - R_SUPPORT
    for a in galets:                          # une chape par galet, puis le longeron qui les réunit
        c.ligne([(x + (r - 4.6) * math.sin(a), cy - (r - 4.6) * math.cos(a)), (x + r * math.sin(a), cy - r * math.cos(a))], 1.5, mix(o, l, .25))
    c.ligne([(x + (r - 4.6) * math.sin(a), cy - (r - 4.6) * math.cos(a)) for a in np.linspace(galets[0] - .03, galets[-1] + .03, 16)], 2.0, mix(o, l, .12))
    for a in (a0 + .10, a1 - .10):            # ce longeron pend au sabot
        c.ligne([(x + (R - 6) * math.sin(a), cy - (R - 6) * math.cos(a)), (x + (r - 5) * math.sin(a), cy - (r - 5) * math.cos(a))], 1.6, o)


# --- pylône -----------------------------------------------------------------------------------------------------------

def pylone(c, pres):
    """c : fût et sabot de la voie du fond ; pres : ce qui passe devant ses galets (sabot de notre voie, passerelle)."""
    xs, yt = PYLONE
    # le fût est sous le MILIEU du sabot, pas sous le sommet de son arc : la ligne monte vers la droite, l'arc penche
    a0, a1 = -0.68, 0.20
    x = xs + RAYON_PYLONE * (math.sin(a0) + math.sin(a1)) / 2
    pied, tete = 602.0, yt + 37.0
    # massif de béton et neige au pied
    for s in (-1, 1):
        c.poly([(x + s * 21, pied - 6), (x + s * 39, pied - 6), (x + s * 42, pied + 12), (x + s * 18, pied + 12)], rgb('#4b557c') if s < 0 else rgb('#2b335a'))
        c.poly(lisse([(x + s * 30 - 13, pied - 5), (x + s * 30, pied - 10), (x + s * 30 + 13, pied - 5), (x + s * 30, pied - 3)]), NEIGE)

    def bord(s, y, prof):
        """Demi-largeur du fût à la hauteur y ; prof : face arrière (perspective)."""
        f = max((y - tete) / (pied - tete), 0.0)
        return x + s * (8.5 + 21.5 * f ** 1.12) * (0.80 if prof else 1.0) + (3.4 if prof else 0.0)
    # panneaux qui raccourcissent vers le haut, comme un vrai treillis
    ys, n = [], 9
    q = 0.86
    tot = sum(q ** i for i in range(n))
    y = pied - 4
    for i in range(n + 1):
        ys.append(y)
        if i < n:
            y -= (pied - 4 - tete) * q ** i / tot
    for prof in (True, False):
        o = rgb('#121831') if prof else ACIER
        l = rgb('#2c365c') if prof else ACIER_L
        e = 0.7 if prof else 1.0
        for i in range(n):
            a, b = ys[i], ys[i + 1]
            ga, da, gb, db = bord(-1, a, prof), bord(1, a, prof), bord(-1, b, prof), bord(1, b, prof)
            m = (a + b) / 2
            c.ligne([(ga, a), (db, b)], 1.25 * e, o)
            c.ligne([(da, a), (gb, b)], 1.25 * e, mix(o, l, .45))
            c.ligne([(gb, b), (db, b)], 1.35 * e, o)
            if i < 4 and not prof:                # contre-fiches des grands panneaux
                xm = (ga + da) / 2
                c.ligne([(bord(-1, m, prof), m), (xm, m)], .8, o)
                c.ligne([(bord(1, m, prof), m), (xm, m)], .8, o)
                c.ligne([((ga * .5 + xm * .5), a * .5 + m * .5), (ga * .5 + da * .5, a)], .7, o)
                c.ligne([((da * .5 + xm * .5), a * .5 + m * .5), (ga * .5 + da * .5, a)], .7, o)
        for s in (-1, 1):
            pts = [(bord(s, y, prof), y) for y in ys]
            c.ligne(pts, 3.5 * e, o)
            if s < 0 or not prof:
                c.ligne([(px - 0.9, py) for px, py in pts], 0.8 * e, l if s < 0 else mix(o, l, .4))
    # échelle à crinoline, côté ombre
    for y in np.arange(tete + 4, pied - 8, 4.2):
        xe = bord(1, y, False) + 3.0
        c.ligne([(xe - 1.4, y), (xe + 1.4, y)], .5, rgb('#46527c'))
    for d in (-1.4, 1.4):
        c.ligne([(bord(1, y, False) + 3.0 + d, y) for y in ys], .55, rgb('#2a3358'))
    # feu rouge, sur un mât derrière les câbles
    poutre(c, (x + 3, yt - 13), (x + 3, tete), 1.5)
    c.halo(x + 3, yt - 15, 11, rgb('#ff5a48', .55), n=16, anneaux=5)
    c.disque(x + 3, yt - 14.5, 1.3, rgb('#ffb0a0'))
    # tête : caisson, consoles, passerelles
    c.poly([(x - 14, tete - 1), (x + 17, tete - 1), (x + 12.5, tete + 8), (x - 9, tete + 8)], ACIER)
    for c, dx, dy, o, l in ((c, LOIN[0], LOIN[1], rgb('#141a33'), rgb('#39456f')), (pres, 0, 0, ACIER, ACIER_L)):
        r = RAYON_PYLONE - SOUS_SABOT - DEMI_TRACTEUR - R_SUPPORT - 4.6      # le longeron des galets, porté par quatre jambes
        for a, xb in ((-0.60, -11), (-0.36, -5), (-0.12, 5), (0.06, 11)):
            poutre(c, (xs + dx + r * math.sin(a), yt + dy + RAYON_PYLONE - r * math.cos(a)), (x + dx * .4 + xb, tete + 3), 2.2, o, l)
        sabot(c, xs + dx, yt + dy, RAYON_PYLONE, a0, a1, GALETS_PYLONE, o, l)
    y = tete - 1
    c.ligne([(x - 34, y), (x + 34, y)], 1.8, ACIER)
    for d in np.arange(-34, 35, 8.5):
        c.ligne([(x + d, y), (x + d, y - 8)], .6, rgb('#3a4670'))
    for h in (4, 8):
        c.ligne([(x - 34, y - h), (x + 34, y - h)], .55, rgb('#4d5b8a'))
    c.poly(lisse([(x - 34, y - 1), (x - 20, y - 2.6), (x, y - 1.9), (x + 22, y - 2.8), (x + 34, y - 1), (x + 34, y - .2), (x - 34, y - .2)]), NEIGE)


# --- gares --------------------------------------------------------------------------------------------------------------
# Repère d'une gare : x = 0 à l'entrée de la halle, x > 0 vers l'intérieur ; y = 0 au quai, y < 0 au-dessus.
HALLE, BATI = 132.0, 238.0


def toit(x, haute):
    """Sous-face du toit : un seul grand pan, plus haut côté ligne."""
    return -121.0 + (x / BATI) * (30.0 if not haute else 26.0)


def poser_gare(c, haute):
    if haute:
        c.pousser(1174.0, SOL_HAUT)
    else:
        c.pousser(340.0, SOL_BAS, -1.0, 1.0)


def gare_fond(c, haute):
    """Ce qui est derrière les cabines : mur du fond éclairé, charpente, poulies, quai."""
    poser_gare(c, haute)
    m = 1 if haute else -1                       # sens du repère : la lune éclaire à gauche ou à droite
    fond_h, fond_b = rgb('#3b2c33'), rgb('#8a5a3d')
    xs = np.linspace(2, HALLE + 4, 9)
    c.poly([(x, toit(x, haute)) for x in xs] + [(HALLE + 4, 0), (2, 0)], lambda x, y: mix(mix(fond_h, fond_b, (y + 120) / 120), rgb('#2a2231'), max(0, 1 - x / 34) * .75))
    # grande verrière du fond : on voit la nuit à travers
    for k in range(5):
        x0 = 14 + k * 20
        c.poly([(x0, toit(x0, haute) + 15), (x0 + 17, toit(x0 + 17, haute) + 15), (x0 + 17, -46), (x0, -46)], vert(-105, -46, rgb('#1c2750'), rgb('#4d4470')))
        c.ligne([(x0 + 8.5, toit(x0 + 8, haute) + 15), (x0 + 8.5, -46)], .8, rgb('#55424a'))
        c.ligne([(x0, -76), (x0 + 17, -76)], .8, rgb('#55424a'))
        c.poly([(x0 + 3, -98), (x0 + 6, -98), (x0 + 1.5, -48), (x0, -48), (x0, -66)], rgb('#ffffff', .07))
    # soubassement lambrissé
    for x in np.arange(6, HALLE, 5.0):
        c.ligne([(x, -42), (x, -2)], .5, rgb('#5d3a2c'))
    c.ligne([(4, -44), (HALLE + 2, -44)], 1.6, rgb('#4a3030'))
    # charpente : fermes en treillis sous le toit
    for x in np.arange(6, HALLE + 2, 12.6):
        x2 = x + 12.6
        if x2 > HALLE + 6:
            break
        c.ligne([(x, toit(x, haute) + 2), (x2, toit(x2, haute) + 11)], 1.2, rgb('#2a2130'))
        c.ligne([(x, toit(x, haute) + 11), (x2, toit(x2, haute) + 2)], 1.2, rgb('#2a2130'))
    c.ligne([(2, toit(2, haute) + 11), (HALLE + 4, toit(HALLE + 4, haute) + 11)], 2.0, rgb('#35293a'))
    # lampes suspendues
    for x in (34, 74, 112):
        y = toit(x, haute) + 11
        c.halo(x, y + 9, 34, alpha(CHAUD, .50), n=24)
        c.poly([(x - 14, 0), (x + 14, 0), (x + 3, y + 8), (x - 3, y + 8)], [alpha(CHAUD, 0), alpha(CHAUD, 0), alpha(CHAUD, .26), alpha(CHAUD, .26)], False)
        c.ligne([(x, y), (x, y + 5)], .6, rgb('#1c1722'))
        c.poly([(x - 4, y + 8), (x + 4, y + 8), (x + 1.4, y + 5), (x - 1.4, y + 5)], rgb('#241d2a'))
        c.ellipse(x, y + 8.4, 3.2, 1.3, rgb('#fff3d2'))
    # voyageurs qui attendent sur le quai du fond
    for x, h, col in ((94, 27, '#3a2430'), (103, 25, '#26304f'), (113, 28, '#432a22'), (121, 24, '#2a2a3c')):
        voyageur(c, x, -3, h, rgb(col), m)
    # bout du porteur de la voie du fond : sa chape d'ancrage dans le mur
    if not haute:
        for d in (0, 7):
            c.poly([(HALLE, -81 - d), (HALLE, -71 - d), (HALLE - 7 * (d > 0) - 1, -74 - d), (HALLE - 7 * (d > 0) - 1, -78 - d)], rgb('#1b2238'))
    salle(c, haute)
    # quai : dalle, nez éclairé
    rect(c, -2, -3.5, HALLE + 4, 6, rgb('#2b2634'))
    c.ligne([(-2, -3.2), (HALLE + 4, -3.2)], 1.0, rgb('#c99a66'))
    c.tirer()


BAIE = (139.0, 211.0)                        # la grande baie de la salle des machines, dans le bâtiment


def haut_baie(x, haute):
    return toit(x, haute) + 9.0


def baie(haute, d=0.0):
    x0, x1 = BAIE[0] + d, BAIE[1] - d
    return [(x0, haut_baie(x0, haute) + d), (x1, haut_baie(x1, haute) + d), (x1, -3 - d), (x0, -3 - d)]


def salle(c, haute):
    """Salle des machines, vue par la baie : murs, éclairage et bâtis des poulies (les roues, le jeu les fait tourner)."""
    (x0, x1), o, l = BAIE, rgb('#2b2a3a'), rgb('#8d8696')

    def loc(p, k=0):                          # du repère du dessin à celui de la gare
        x, y = p[0] + LOIN[0] * k, p[1] + LOIN[1] * k
        return (x - 1174.0, y - SOL_HAUT) if haute else (340.0 - x, y - SOL_BAS)
    c.poly([(x0 - 4, toit(x0, haute)), (x1 + 4, toit(x1, haute)), (x1 + 4, 0), (x0 - 4, 0)], lambda x, y: mix(rgb('#7a5a48'), rgb('#c79a6a'), (y + 100) / 95))
    for y in range(-88, 0, 12):               # murs de blocs clairs
        c.ligne([(x0 - 3, y), (x1 + 3, y)], .5, rgb('#6a4a3c', .55))
    for j, y in enumerate(range(-88, 0, 12)):
        for x in np.arange(x0 + 6 * (j % 2), x1, 14):
            c.ligne([(x, y), (x, min(y + 12, -3))], .5, rgb('#6a4a3c', .45))
    rect(c, x0 - 3, -6, x1 + 3, 0, rgb('#3a3040'))
    xl = 176
    c.halo(xl, haut_baie(xl, haute) + 7, 52, alpha(rgb('#ffe9b8'), .60), n=28)
    c.ligne([(xl - 9, haut_baie(xl, haute) + 5), (xl + 9, haut_baie(xl, haute) + 5)], 1.8, rgb('#fff6d8'))
    g = loc(TENDEUR if haute else MOTRICE)
    pres, loin = (loc((DEV_HAUT if haute else DEV_BAS)[k], k) for k in (0, 1))
    # déviation de notre voie : console scellée dans le mur côté quai ; celle du fond : potence pendue à la charpente
    poutre(c, (x0 - 4, pres[1]), (pres[0] + 1, pres[1]), 3.4, o, l)
    poutre(c, (x0 - 4, pres[1] + 17), (pres[0] - 1, pres[1] + 1), 2.2, o, l)
    for d in (-5, 5):
        poutre(c, (loin[0] + d, toit(loin[0] + d, haute) + 4), (loin[0] + d * .3, loin[1]), 2.4, o, l)
    if haute:
        # renvoi : son axe coulisse entre deux guides, tiré par le contrepoids
        for d in (-7, 7):
            poutre(c, (g[0] + d, toit(g[0] + d, haute) + 4), (g[0] + d, -5), 2.2, o, l)
    else:
        # motrice : chevalet ancré au sol, réducteur et moteur à côté
        for d in (-12, 12):
            poutre(c, g, (g[0] + d, -5), 3.4, o, l)
        c.ligne([(g[0] - 8, g[1] + 13), (g[0] + 8, g[1] + 13)], 1.8, o)
        mx = 153.0
        rect(c, mx - 11, -9, mx + 12, -5, o)
        c.poly([(mx - 9, -23), (mx + 6, -23), (mx + 6, -9), (mx - 9, -9)], vert(-23, -9, rgb('#4f8f7c'), rgb('#254f49')))
        for k in range(6):
            c.ligne([(mx - 7.4 + k * 2.4, -21.6), (mx - 7.4 + k * 2.4, -10.4)], .6, rgb('#1d3f3c'))
        rect(c, mx + 6, -19, mx + 10, -12, rgb('#c9a34a'))
        c.poly(lisse([(mx - 4, -23), (mx - 4, -26), (mx + 1, -26), (mx + 1, -23)], 2), rgb('#254f49'))


def salle_avant(c, haute):
    """Devant les roues : paliers, contrepoids du tracteur, cadre et reflets de la baie."""
    x0, x1 = BAIE
    if haute:
        gx, gy = TENDEUR[0] - 1174.0, TENDEUR[1] - SOL_HAUT
        c.ligne([(gx, gy), (gx, -21)], 3.0, rgb('#20222f'))
        c.ligne([(gx - .7, gy), (gx - .7, -21)], .7, rgb('#8d8696'))
        c.poly([(gx - 15, -22), (gx + 15, -22), (gx + 15, -6), (gx - 15, -6)], vert(-22, -6, rgb('#a9a6ae'), rgb('#6d6a78')))
        for y in (-18, -14, -10):
            c.ligne([(gx - 15, y), (gx + 15, y)], .6, rgb('#55525f'))
        c.ligne([(gx - 15, -21.6), (gx + 15, -21.6)], .8, rgb('#dcd8dc'))
    else:
        gx, gy = 340.0 - MOTRICE[0], MOTRICE[1] - SOL_BAS
    c.disque(gx, gy, 3.4, rgb('#20222f'), 20)
    c.disque(gx, gy, 2.0, rgb('#d8b274'), 16)
    for a, b, k in ((.10, .20, .10), (.24, .28, .09), (.70, .84, .07)):       # reflets
        q = [x0 + (x1 - x0) * u for u in (a, b)]
        c.poly([(q[0] + 14, haut_baie(q[0], haute)), (min(q[1] + 14, x1), haut_baie(q[1], haute)), (q[1] - 8, -3), (max(q[0] - 8, x0), -3)], rgb('#dfe8ff', k), False)
    p = baie(haute)
    c.ligne(p + [p[0]], 2.4, rgb('#1d1622'))
    c.ligne([p[0], p[1]], 3.0, rgb('#1d1622'))
    c.poly(lisse([(x0 - 2, -2.4), (x0 + 18, -4.4), (x0 + 48, -3.4), (x1 + 2, -2.4), (x1 + 1, -.6), (x0 - 1, -.6)], 4), NEIGE)


def poulie(c, r, corps, jante, bras=False):
    """Grande poulie, axe en (0, 0), r : rayon à l'axe du câble. bras=False : disque et jante ; True : ce qui se voit tourner."""
    if not bras:
        c.disque(0, 0, r + 1.5, mix(jante, NOIR, .55), 56)
        c.disque(0, 0, r + .7, jante, 56)
        c.disque(0, 0, r - .6, mix(jante, NOIR, .65), 56)          # gorge
        c.disque(0, 0, r - 2.0, corps, 52)
        return
    n = 6
    for k in range(n):                        # évidements entre les bras
        a = (k + .5) * math.tau / n
        d = .60 * r
        c.disque(d * math.cos(a), d * math.sin(a), .185 * r, mix(corps, NOIR, .72), 22)
        c.ligne([(.24 * r * math.cos(a + math.pi / n), .24 * r * math.sin(a + math.pi / n)), (.84 * r * math.cos(a + math.pi / n), .84 * r * math.sin(a + math.pi / n))],
                .075 * r, mix(corps, rgb('#ffffff'), .28))
    c.poly([(.70 * r * math.cos(a), .70 * r * math.sin(a)) for a in np.linspace(-.17, .17, 5)] + [(.87 * r * math.cos(a), .87 * r * math.sin(a)) for a in np.linspace(.17, -.17, 5)], rgb('#fff3d6'))   # repère peint
    c.disque(0, 0, .24 * r, mix(corps, NOIR, .35), 24)


def voyageur(c, x, y, h, col, sens=1):
    """Skieur debout, quelques traits : jambes, veste, casque, skis à la main."""
    c.poly(lisse([(x - .10 * h, y), (x - .09 * h, y - .42 * h), (x + .09 * h, y - .42 * h), (x + .11 * h, y), (x + .02 * h, y), (x, y - .33 * h), (x - .02 * h, y)], 3), mix(col, NOIR, .45))
    c.poly(lisse([(x - .14 * h, y - .40 * h), (x - .15 * h, y - .66 * h), (x - .07 * h, y - .80 * h), (x + .07 * h, y - .80 * h), (x + .15 * h, y - .66 * h), (x + .14 * h, y - .40 * h)], 4), col)
    c.disque(x, y - .89 * h, .088 * h, mix(col, rgb('#c98f66'), .55), 14)
    c.poly([(x + .095 * h * math.cos(a), y - .91 * h - .095 * h * math.sin(a)) for a in np.linspace(-.15, math.pi + .15, 10)], mix(col, NOIR, .3))
    c.ligne([(x + .19 * h * sens, y), (x + .23 * h * sens, y - 1.12 * h)], .045 * h, rgb('#191526'))


def fenetre(c, x, y, l, h, n=2, eclat=1.0, seed=0):
    """Baie éclairée : cadre, intérieur, croisillons, rideau, reflet."""
    c.halo(x + l / 2, y + h / 2, l * 1.25, alpha(CHAUD, .20 * eclat), ry=h * 1.5, n=20, anneaux=6)
    rect(c, x - 1.4, y - 1.4, x + l + 1.4, y + h + 1.4, rgb('#1d1622'))
    c.poly([(x, y), (x + l, y), (x + l, y + h), (x, y + h)], [mix(rgb('#7a4a30'), rgb('#ffe2a4'), eclat * f) for f in (.92, .80, .62, .74)])
    r = np.random.default_rng(seed)
    if r.random() < .75:                # quelqu'un derrière la vitre
        px = x + l * r.uniform(.25, .75)
        c.disque(px, y + h * .48, h * .11, rgb('#6b3d2a'), 12)
        c.poly(lisse([(px - h * .17, y + h), (px - h * .15, y + h * .66), (px, y + h * .58), (px + h * .15, y + h * .66), (px + h * .17, y + h)], 3), rgb('#6b3d2a'))
    c.poly([(x, y), (x + l * .13, y), (x + l * .07, y + h * .6), (x, y + h)], rgb('#b05a3c', .75))
    c.poly([(x + l, y), (x + l * .87, y), (x + l * .93, y + h * .6), (x + l, y + h)], rgb('#9a4c36', .75))
    for k in range(1, n):
        c.ligne([(x + l * k / n, y), (x + l * k / n, y + h)], 1.0, rgb('#2a1d25'))
    c.ligne([(x, y + h * .36), (x + l, y + h * .36)], .8, rgb('#2a1d25'))
    c.poly([(x + l * .30, y), (x + l * .46, y), (x + l * .22, y + h), (x + l * .06, y + h)], rgb('#ffffff', .13))
    c.poly(lisse([(x - 2.4, y + h + 1.2), (x + l * .3, y + h - .7), (x + l * .7, y + h - .2), (x + l + 2.4, y + h + 1.2), (x + l + 2, y + h + 2.6), (x - 2, y + h + 2.6)], 4), NEIGE)


def gare_avant(c, haute):
    """Ce qui passe devant les cabines : poteaux de la halle, bâtiment, toit enneigé."""
    poser_gare(c, haute)
    lune_ici = haute                             # façade du haut : la lune l'éclaire de gauche ; en bas, de droite
    b0, b1 = HALLE, BATI
    clair = 1.0 if haute else .82
    # --- bâtiment : soubassement de pierre, bardage de bois vertical, ouvert par la baie de la salle des machines
    x0, x1 = BAIE

    def bois(x, y):
        return mix(mix(rgb('#6e4532'), rgb('#432a28'), (x - b0) / (b1 - b0)), rgb('#2c1e26'), (y + 121) / -130 + .55)
    for xa, xb, bas in ((b0, x0, None), (x0, x1, 1), (x1, b1, None)):
        ys = (haut_baie(xa, haute), haut_baie(xb, haute)) if bas else (-34, -34)
        c.poly([(xa, toit(xa, haute)), (xb, toit(xb, haute)), (xb, ys[1]), (xa, ys[0])], bois, False)
    r = np.random.default_rng(3 + haute)
    for x in np.arange(b0 + 4.2, b1, 4.2):
        dedans = x0 < x < x1
        c.ligne([(x, toit(x, haute)), (x, haut_baie(x, haute) if dedans else -34)], .65, rgb('#2e1c1f'))
        if r.random() < .5 and not (x0 - 4.2 < x < x1):
            y = r.uniform(-90, -40)
            c.poly([(x, y), (x + 4.2, y), (x + 4.2, -34), (x, -34)], rgb('#1f1318', .22), False)

    def pierre(x, y):
        return mix(rgb('#5b5f7c'), rgb('#2f3352'), (x - b0) / (b1 - b0) * .7 + (y + 34) / 90)
    rect(c, b0, -34, x0, 6, pierre, False)
    rect(c, x1, -34, b1, 6, pierre, False)
    rect(c, x0, -3, x1, 6, pierre, False)
    for j, y in enumerate((-34, -26, -18, -10, -2)):       # appareil de pierre
        for xa, xb in ((b0, x0), (x1, b1)) if y < -3 else ((b0, b1),):
            x = xa + (j % 2) * 5
            while x < xb - 2:
                x2 = min(x + r.uniform(8, 16), xb - .6)
                c.poly(lisse([(x + .8, y + .8), (x2 - .8, y + .6), (x2 - .7, y + 7.2), (x + .8, y + 7.4)], 2), mix(rgb('#7a7f9e'), rgb('#343a5c'), r.uniform(.1, .95)))
                x = x2
    for xa, xb in ((b0 - 1, x0), (x1, b1 + 1)):
        c.ligne([(xa, -35), (xb, -35)], 2.4, rgb('#241a22'))
    c.poly(lisse([(x1, -36), (x1 + 12, -38), (b1, -36.2), (b1, -35.4), (x1, -35.4)], 4), NEIGE)
    salle_avant(c, haute)
    # poteau d'angle
    poutre(c, (b0, 6), (b0, toit(b0, haute)), 5.0, rgb('#231c2a'), rgb('#7c6a78'))
    # porte, sa lampe, une petite fenêtre
    d = x1 + 5
    rect(c, d, -27, d + 16, 5, rgb('#1d1622'))
    rect(c, d + 2, -25, d + 14, 5, vert(-25, 5, rgb('#c98a50'), rgb('#7b4a30')))
    c.ligne([(d + 8, -25), (d + 8, 5)], .8, rgb('#2a1d25'))
    fenetre(c, x1 + 5, -63, 17, 17, 2, clair, 27 + 7 * haute)
    c.halo(d + 8, -31, 20, alpha(CHAUD, .55), n=18, anneaux=6)
    c.disque(d + 8, -31, 1.7, rgb('#fff0c8'))
    # horloge sans marque
    c.disque(b1 - 11, toit(b1 - 11, haute) + 15, 6.4, rgb('#1d1622'), 26)
    c.disque(b1 - 11, toit(b1 - 11, haute) + 15, 5.3, rgb('#ffe9bd'), 26)
    hx, hy = b1 - 11, toit(b1 - 11, haute) + 15
    c.ligne([(hx, hy), (hx - 2.4, hy - 1.6)], .9, NOIR)
    c.ligne([(hx, hy), (hx + 1.0, hy - 4.2)], .7, NOIR)
    # --- halle : poteaux et garde-corps devant les cabines (fins : on voit la cabine à quai)
    for x in (3.0,):
        poutre(c, (x, 6), (x, toit(x, haute) + 2), 3.6, rgb('#231c2a'), rgb('#9a8290'))
        for s in (-1, 1):
            c.ligne([(x, toit(x, haute) + 22), (x + s * 15, toit(x + s * 15, haute) + 3)], 2.0, rgb('#2c2333'))
    # --- toit : panne de rive, débord, neige
    d0, d1 = -17.0, b1 + 13.0
    dessous = [(d0, toit(d0, haute)), (d1, toit(d1, haute))]
    c.poly([dessous[0], dessous[1], (d1, toit(d1, haute) - 7), (d0, toit(d0, haute) - 7)], vert(-130, -88, rgb('#4a3034'), rgb('#231820')))
    c.ligne([(d0, toit(d0, haute) - .4), (d1, toit(d1, haute) - .4)], 1.0, rgb('#8a5f48'))
    for x in np.arange(d0 + 8, d1, 15):
        c.poly([(x, toit(x, haute) + 3.4), (x + 3, toit(x + 3, haute) + 3.4), (x + 3, toit(x, haute) - 1), (x, toit(x, haute) - 1)], rgb('#1f1620'))
    # cheminée d'aération 
    x = b1 - 34
    y = toit(x, haute) - 16
    rect(c, x - 5, y - 13, x + 5, y + 3, vert(y - 13, y, rgb('#565d80'), rgb('#2a3052')))
    c.poly(lisse([(x - 7, y - 12), (x, y - 18), (x + 7, y - 12), (x, y - 11)], 4), NEIGE)
    # manteau de neige : épaisseur irrégulière, corniche au bord, ombre bleue dessous
    xs = np.linspace(d0 - 4, d1 + 3, 26)
    ep = [13 + 4.0 * math.sin(x * .045 + 1 + haute) + 2.2 * math.sin(x * .13 + 2 * haute) for x in xs]
    ep[0], ep[-1] = 5, 5
    haut = [(x, toit(x, haute) - 6 - e) for x, e in zip(xs, ep)]
    basn = [(x, toit(x, haute) - 6 + 1.6 * math.sin(x * .21)) for x in xs[::-1]]
    c.poly(lisse([(*haut[0],)] + haut[1:] + [(xs[-1] + 3, toit(xs[-1], haute) - 4)] + basn + [(xs[0] - 3, toit(xs[0], haute) - 4)], 3), rgb('#93a8dc'))
    milieu = [(x, toit(x, haute) - 6 - e * .36 + 1.2 * math.sin(x * .17)) for x, e in zip(xs, ep)]
    c.poly(lisse(haut + milieu[::-1], 3), lambda x, y: mix(rgb('#f7faff'), rgb('#cddbfa'), (x - d0) / (d1 - d0) if lune_ici else (d1 - x) / (d1 - d0) * 0 + max(0, x / d1) * .7))
    # glaçons
    for k in range(34):
        x = d0 + 3 + k * (d1 - d0 - 6) / 33 + r.uniform(-2, 2)
        h = r.uniform(2.5, 10.5) * (0.6 + .4 * math.sin(k * 1.1))
        y = toit(x, haute) - 5
        c.poly([(x - 1.0, y), (x + 1.0, y), (x + .1, y + h + 3)], [rgb('#dfe9ff', .95), rgb('#b9cbf5', .95), rgb('#f4f8ff', .9)])
    # mât d'anémomètre
    x = 18
    y = toit(x, haute) - 17
    c.ligne([(x, y + 3), (x, y - 24)], 1.2, rgb('#2b355c'))
    c.ligne([(x - 6, y - 20), (x + 6, y - 20)], .8, rgb('#2b355c'))
    c.disque(x - 6, y - 21, 1.3, rgb('#4b5a8a'))
    c.disque(x + 6, y - 21, 1.3, rgb('#4b5a8a'))
    # pied de quai, congère
    c.poly([(-8, 0), (b0, 0), (b0, 12), (-4, 12)], rgb('#20223c'))
    c.ligne([(-8, .4), (b0, .4)], 1.4, rgb('#b98d62'))
    for x in np.arange(4, b0, 9):
        c.ligne([(x, 1), (x, 12)], .5, rgb('#2f3357'))
    c.tirer()


def rail_haut(fond, c, pres):
    """Entrée de la gare du haut : le sabot, puis le rail horizontal où roule le chariot, pendu à la charpente."""
    x, y = SABOT_HAUT
    for mur, c, dx, dy, o, l, lieux in ((fond, c, LOIN[0], LOIN[1], rgb('#1a1826'), rgb('#4d4552'), (1187, 1222, 1257, 1292)),
                                        (pres, pres, 0, 0, rgb('#231f2e'), rgb('#8a7a80'), (1196, 1294))):
        for xh in lieux:
            mur.ligne([(xh + dx, SOL_HAUT + toit(xh + dx - 1174, True) + 6), (xh + dx, y + dy + 3)], 2.0, o)
        c.poly([(x + dx - 1, y + dy + 1.0), (RAIL_FIN + dx, y + dy + 1.0), (RAIL_FIN + dx, y + dy + 4.0), (x + dx - 1, y + dy + 4.0)], o)
        c.ligne([(x + dx, y + dy + 1.6), (RAIL_FIN + dx, y + dy + 1.6)], .6, l)
        poutre(c, (x + dx - 27, y + dy + 14), (x + dx + 2, y + dy + 34), 2.4, o, l)
        c.ligne([(x + dx + 2, y + dy + 34), (x + dx + 2, y + dy + 4)], 2.4, o)
        sabot(c, x + dx, y + dy, RAYON_HAUT, -0.60, 0.06, GALETS_HAUT, o, l)


def assise(c, haute):
    """Rocher et neige sous la gare du haut, congères sous celle du bas."""
    if haute:
        x0, y = 1166.0, SOL_HAUT + 6
        for x in np.linspace(x0 + 12, x0 + 240, 7):
            poutre(c, (x, y), (x + 3, y + 30), 4.2, rgb('#161b34'), rgb('#4f5d8b'))
        for x in np.linspace(x0 + 12, x0 + 202, 6):
            c.ligne([(x, y + 2), (x + 38, y + 27)], 1.3, rgb('#1b213c'))
        c.poly(lisse([(x0 + 4, y + 26), (x0 + 60, y + 18), (x0 + 130, y + 23), (x0 + 200, y + 16), (x0 + 250, y + 22), (x0 + 276, y + 46), (x0 + 190, y + 58), (x0 + 90, y + 50), (x0 - 8, y + 56)], 5),
               lambda x, yy: alpha(mix(rgb('#e6eeff'), rgb('#a9bbeb'), (yy - y - 14) / 30), 1.0 - max(0.0, min(1.0, (yy - y - 26) / 20))))
    else:
        c.poly(lisse([(66, 698), (92, 684), (130, 688), (190, 683), (240, 689), (300, 685), (356, 690), (420, 704), (300, 712), (150, 710)], 5),
               lambda x, yy: alpha(mix(rgb('#eaf0ff'), rgb('#a5b5e2'), (yy - 684) / 24), 1.0 - max(0.0, min(1.0, (yy - 692) / 14))))


# --- cabine -------------------------------------------------------------------------------------------------------------

def cabine(c, noel=False):
    """Repère : axe de la suspente au chariot = (0, 0) ; la caisse pend dessous. Échelle CAISSE au moment du dessin."""
    R_, R_O, R_L = rgb('#c8202b'), rgb('#7d1220'), rgb('#ef4a45')
    # lueur
    c.halo(0, 38 + SUSPENTE, 78, alpha(CHAUD, .20), ry=62, n=36, anneaux=8)
    # suspente : deux jambes, entretoises, moyeu
    for s in (-1, 1):
        c.ligne([(s * 1.6, 0), (s * 2.8, 11), (s * 13, 19 + SUSPENTE)], 2.1, ACIER)
        c.ligne([(s * 1.6 - .6, 0), (s * 2.8 - .6, 11), (s * 13 - .6, 19 + SUSPENTE)], .55, ACIER_L)
    c.ligne([(-6.4, 16), (6.4, 16)], 1.2, ACIER)
    c.disque(0, 0, 2.8, rgb('#2b355c'), 18)
    c.disque(0, 0, 1.3, rgb('#c2cdea'), 12)
    c.pousser(0, SUSPENTE)
    # toit : passerelle, trappe, amortisseurs
    c.ligne([(-19, 17.5), (19, 17.5)], .6, rgb('#5b6a94'))
    for x in (-19, -9.5, 9.5, 19):
        c.ligne([(x, 17.5), (x, 21)], .6, rgb('#3b4670'))
    # caisse
    caisse = lisse([(-23, 20.5), (0, 19.6), (23, 20.5), (26.4, 24, 0), (27.6, 34), (27.2, 50), (24.6, 57), (20, 59.6), (-20, 59.6), (-24.6, 57), (-27.2, 50), (-27.6, 34), (-26.4, 24)], 5)
    c.poly(caisse, lambda x, y: mix(mix(R_, R_O, (y - 40) / 24), R_L, max(0.0, (-x - 8) / 40) * (1 - max(0, (y - 44) / 14))))
    # vitrage d'un seul tenant, intérieur éclairé
    vit = lisse([(-23.5, 25), (23.5, 25), (25.2, 30), (25.4, 41.5), (24, 43.6), (-24, 43.6), (-25.4, 41.5), (-25.2, 30)], 3)
    c.poly(vit, rgb('#2a141c'))
    vit2 = lisse([(-22.8, 26), (22.8, 26), (24.2, 30), (24.4, 41), (23.2, 42.6), (-23.2, 42.6), (-24.4, 41), (-24.2, 30)], 3)
    c.poly(vit2, lambda x, y: mix(rgb('#fff0c4'), rgb('#e79a52'), (y - 26) / 17 + abs(x) / 90))
    c.ellipse(0, 26.8, 15, .9, rgb('#ffffff', .9))
    # voyageurs : casques, bonnets, skis debout
    for x, h, veste, coiffe in ((-20, 15.0, '#5c2b3c', '#2b2f52'), (-14.4, 13.2, '#2f4a6b', '#7a2a2a'), (-8.6, 15.4, '#6b4a28', '#e0d2bd'), (-2.4, 14.0, '#2e5a50', '#23233c'),
                                (4.6, 15.2, '#3a2c55', '#c0572f'), (10.0, 13.0, '#7a3b2a', '#2b3a5c'), (15.6, 15.0, '#25324f', '#d8b04a'), (20.6, 13.8, '#51283a', '#30304a')):
        y0 = 42.6
        c.poly(lisse([(x - 2.7, y0), (x - 2.5, y0 - h * .46), (x - 1.0, y0 - h * .60), (x + 1.0, y0 - h * .60), (x + 2.5, y0 - h * .46), (x + 2.7, y0)], 3), mix(rgb(veste), rgb('#7a3f22'), .25))
        c.disque(x, y0 - h * .73, 1.75, rgb('#c98a5e'), 12)
        c.poly([(x + 1.95 * math.cos(a), y0 - h * .76 - 1.95 * math.sin(a)) for a in np.linspace(-.1, math.pi + .1, 9)], rgb(coiffe))
    for x in (-17.4, -5.4, 7.4, 18.0):
        c.ligne([(x, 42.6), (x + .5, 27.4)], .7, rgb('#5a2d20'))
    # montants, porte, reflets
    for x in (-15.6, -7.8, 7.8, 15.6):
        c.ligne([(x, 25.6), (x, 42.8)], 1.1, rgb('#8f1822'))
    c.ligne([(0, 25.6), (0, 57.5)], .7, rgb('#5e0f1b'))
    for x in (-7.8, 7.8):
        c.ligne([(x, 43), (x, 57.5)], .6, rgb('#6b101d'))
    c.poly([(-22.5, 26), (-18.6, 26), (-22.6, 42.6), (-24.2, 41), (-24.2, 32)], rgb('#ffffff', .30))
    c.poly([(9.4, 26), (12.4, 26), (8.6, 42.6), (5.8, 42.6)], rgb('#ffffff', .20))
    c.poly([(13.4, 26), (14.3, 26), (10.5, 42.6), (9.7, 42.6)], rgb('#ffffff', .20))
    # filet clair, bas de caisse, main courante, feu
    c.poly([(-27.4, 45.4), (27.4, 45.4), (27.2, 48.2), (-27.2, 48.2)], lambda x, y: mix(rgb('#f7f1ea'), rgb('#b9a9b4'), (x + 27) / 54))
    c.ligne([(-26, 50.6), (26, 50.6)], .5, rgb('#5e0f1b', .8))
    c.poly(lisse([(-21, 57.8), (21, 57.8), (18, 61.6), (-18, 61.6)], 3), rgb('#1a1424'))
    c.ligne([(-25.6, 24.6), (-27.0, 34), (-26.8, 49)], .7, rgb('#ff9a8c', .9))
    # neige sur le toit
    c.poly(lisse([(-25.4, 21.4), (-21, 18.4), (-13, 17.4), (-5, 18.3), (4, 17.0), (13, 18.0), (21, 17.8), (25.6, 21.2), (24, 22.4), (12, 21.4), (0, 22.0), (-13, 21.3), (-24, 22.6)], 4),
           lambda x, y: mix(rgb('#ffffff'), rgb('#aebfe8'), (y - 17.4) / 5.5))
    for s in (-1, 1):
        c.ligne([(s * 13, 19), (s * 14.5, 21.5)], 2.6, ACIER)
    c.tirer()


def galet(c, bras=False):
    """Un galet, axe en (0, 0). bras=False : bandage et flasque ; True : ses trois évidements, qui se voient tourner."""
    if not bras:
        c.disque(0, 0, R_GALET, rgb('#0d1224'), 24)
        c.disque(0, 0, R_GALET - .8, rgb('#8390b8'), 22)
        return
    for k in range(3):
        a = k * math.tau / 3
        c.disque(1.25 * math.cos(a), 1.25 * math.sin(a), .62, rgb('#10162b') if k else rgb('#f2f5ff'), 12)
    c.disque(0, 0, .5, rgb('#10162b'), 10)


def paire(c):
    """Balancier d'une paire de galets ; repère : entre les deux, au droit du câble (y = 0 : dessus du câble)."""
    d = (GALETS[1] - GALETS[0]) / 2
    c.poly(lisse([(-d - 1.2, -R_GALET - .2), (-d, -R_GALET - 1.4), (0, -R_GALET - 3.8), (d, -R_GALET - 1.4), (d + 1.2, -R_GALET - .2), (0, -R_GALET - 1.0)], 3), rgb('#222b4a'))
    c.disque(0, -R_GALET - 2.4, .9, rgb('#93a2cc'), 10)


def balancier(c):
    """Relie deux paires de galets."""
    d = (GALETS[2] + GALETS[3] - GALETS[0] - GALETS[1]) / 4
    y = -R_GALET - 2.4
    c.poly(lisse([(-d - 1.6, y + 1), (-d - 1, y - 1.2), (0, y - 4.2), (d + 1, y - 1.2), (d + 1.6, y + 1), (0, y - 1.6)], 3), rgb('#1b2340'))
    c.ligne([(-d, y - 1), (0, y - 3.7), (d, y - 1)], .5, ACIER_L)
    c.disque(0, y - 2.6, 1.0, rgb('#93a2cc'), 10)


def chassis(c):
    """Longeron du chariot, d'un balancier à l'autre ; la suspente s'y accroche en (0, 0)."""
    d = (GALETS[2] + GALETS[1]) / 2
    y = -R_GALET - 5.0
    c.poly([(-d - 2, y + 1.6), (-d - 2, y - 1.4), (-6, y - 2.6), (6, y - 2.6), (d + 2, y - 1.4), (d + 2, y + 1.6), (6, y + 1.8), (3.4, 3.2), (-3.4, 3.2), (-6, y + 1.8)], rgb('#1b2340'))
    c.ligne([(-d - 2, y - 1.2), (-6, y - 2.3), (6, y - 2.3), (d + 2, y - 1.2)], .7, rgb('#7f90c0'))
    c.poly(lisse([(-d - 2, y - 1), (-9, y - 3.6), (0, y - 4.0), (9, y - 3.4), (d + 2, y - 1), (6, y - 2.2), (-6, y - 2.2)], 3), NEIGE)


# --- végétation -----------------------------------------------------------------------------------------------------------

def sapin(c, x, y, h, graine, ton=0.0, neige=1.0, voile=None):
    """Épicéa : étages de branches tombantes, aiguilles en frange, neige posée sur chaque rameau. ton : 0 sombre → 1 clair."""
    r = np.random.default_rng(graine)
    ombre, corps, jour = (mix(rgb(a), rgb(b), ton) for a, b in (('#060c18', '#16243c'), ('#0b1a26', '#223a50'), ('#17313a', '#3b5a70')))
    nc, no = rgb('#eaf1ff'), rgb('#7f94cc')
    if voile:
        ombre, corps, jour, nc, no = (mix(q, rgb(voile[0]), voile[1]) for q in (ombre, corps, jour, nc, no))
    fin = h > 130 and -80 < x < 1700
    c.poly([(x - h * .017, y), (x + h * .017, y), (x + h * .004, y - h * .9), (x - h * .004, y - h * .9)], ombre)
    n = int(7 + h / 17) if fin else max(5, int(4 + h / 13))
    etages = [(k + .35) / n for k in range(n)]
    lune = 1 if x < 985 else -1
    for f in reversed(etages):
        yb = y - h * (1 - f) + h * .02
        demi = h * (.030 + .195 * f ** .82) * r.uniform(.88, 1.12)
        ep = h * (.045 + .060 * f)
        cotes = [(-1, r.uniform(.86, 1.1)), (1, r.uniform(.86, 1.1))]
        # rameaux qui viennent vers nous, au milieu
        if fin:
            cotes += [(r.uniform(-.55, -.25), .8), (r.uniform(.2, .55), .8), (r.uniform(-.15, .15), .75)]
        for s, g in cotes:
            L = demi * g * s
            chute = h * (.028 + .052 * f) * (1.0 if abs(s) == 1 else 1.55 - .85 * max(0.0, f - .8) / .2) * r.uniform(.85, 1.2)
            m = 6 if fin else 4
            dessus = [(x + L * t, yb - ep * .55 * (1 - t) + chute * t ** 1.5) for t in np.linspace(0, 1, m)]
            dessus[-1] = (dessus[-1][0], dessus[-1][1] - ep * .10)      # pointe un peu relevée
            dessous = []
            for t in np.linspace(.94, 0, m * 2):
                e = ep * (.30 + .85 * (1 - t) ** .6)
                dessous.append((x + L * t + r.uniform(-.02, .02) * demi, yb - ep * .55 * (1 - t) + chute * t ** 1.5 + e * (1.0 if len(dessous) % 2 else .52) * r.uniform(.8, 1.15)))
            col = mix(corps, jour, .8 if s * lune > .1 else .15)
            c.poly(dessus + dessous, lambda px, py, a=yb, e2=ep, k=col: mix(k, ombre, (py - a + e2 * .3) / (e2 * 1.7)))
            if neige > 0:
                q = neige * r.uniform(.8, 1.1)
                hautn = [(px, py - ep * .20 * math.sin(math.pi * min(1, i / (m - 1) * .9 + .12)) - .4) for i, (px, py) in enumerate(dessus)]
                basn = [(px, py + ep * q * (.34 if i % 2 else .13) * (1 - .55 * i / (m - 1))) for i, (px, py) in enumerate(dessus)]
                lit = .95 if s * lune > .1 else .35
                c.poly(hautn + basn[::-1], mix(no, nc, lit))
    # flèche
    c.poly([(x - h * .012, y - h * .95), (x + h * .012, y - h * .95), (x, y - h * 1.03)], corps)
    if neige:
        c.poly([(x - h * .011, y - h * .965), (x + h * .012, y - h * .962), (x + h * .001, y - h * 1.034)], nc)


def petit_sapin(c, x, y, h, col, neige, r):
    p = [(x, y - h)]
    n = 4
    for k in range(1, n + 1):
        f = k / n
        d = h * .21 * f * r.uniform(.85, 1.15)
        p += [(x + d, y - h * (1 - f * .93)), (x + d * .52, y - h * (1 - f * .93) - h * .015)]
    g = []
    for k in range(n, 0, -1):
        f = k / n
        d = h * .21 * f * r.uniform(.85, 1.15)
        g += [(x - d * .52, y - h * (1 - f * .93) - h * .015), (x - d, y - h * (1 - f * .93))]
    c.poly(p + g, col)
    if neige:
        lune = 1 if x < 985 else -1
        for k in range(1, n + 1):
            f = (k - .35) / n
            d = h * .15 * f
            yy = y - h * (1 - f * .93)
            c.poly([(x, yy - h * .085), (x + lune * d, yy), (x + lune * d * .45, yy - h * .02), (x - lune * d * .3, yy - h * .015)], neige)


def foret(c, xs, y_fn, h0, h1, n, graine, col_h, col_b, neige):
    r = np.random.default_rng(graine)
    P = sorted((y_fn(x) + r.uniform(-1, 1) ** 1 * 9, x) for x in r.uniform(xs[0], xs[1], n))
    for y, x in P:
        petit_sapin(c, x, y, r.uniform(h0, h1), mix(col_h, col_b, r.random()), alpha(neige, neige[3] * r.uniform(.5, 1)), r)


# --- animal, bonhomme --------------------------------------------------------------------------------------------------------

def chamois(c, x, y, e):
    """Chamois en livrée d'hiver, de profil, tourné vers la ligne ; sabots en y."""
    c.pousser(x, y, e)
    brun, ombre, noir = rgb('#38291f'), rgb('#1c1514'), rgb('#0f0c10')
    lum, creme, creme_o = rgb('#7c6a62'), rgb('#e6d6bd'), rgb('#a08d7c')

    def fondu(px, py, bas, h0):
        return mix(bas, robe(px, py), (-py - h0 + 16) / 18)     # (le haut du membre prend la teinte du tronc)

    def jambe_ar(dx, dy, col, bas):
        p = lisse([(30 + dx, -62), (46 + dx, -64), (57 + dx, -62), (56 + dx, -50), (59.5 + dx, -39), (61 + dx, -34), (57.5 + dx, -24), (55.5 + dx, -12), (56 + dx, -6), (54.5 + dx, -3 + dy),
                   (47.5 + dx, -3 + dy), (49.5 + dx, -8), (50.5 + dx, -22), (52.5 + dx, -32), (46 + dx, -42), (36 + dx, -52)], 5)
        c.poly(p, lambda px, py: mix(bas, col, (-py - 26) / 30) if col else fondu(px, py, bas, 48))
        c.poly([(47.8 + dx, -4 + dy), (54.8 + dx, -4 + dy), (55 + dx, 0 + dy), (45.2 + dx, 0 + dy)], noir)

    def jambe_av(dx, dy, col, bas):
        p = lisse([(-42 + dx, -64), (-22 + dx, -63), (-21.5 + dx, -56), (-24.5 + dx, -44), (-25.5 + dx, -34), (-26 + dx, -29), (-27.5 + dx, -18), (-27.5 + dx, -8), (-26.5 + dx, -3 + dy),
                   (-33.5 + dx, -3 + dy), (-32.8 + dx, -9), (-32.4 + dx, -20), (-33.4 + dx, -30), (-33.6 + dx, -36), (-36 + dx, -48), (-41 + dx, -60)], 5)
        c.poly(p, lambda px, py: mix(bas, col, (-py - 30) / 28) if col else fondu(px, py, bas, 48))
        c.poly([(-33.8 + dx, -4 + dy), (-26.4 + dx, -4 + dy), (-26.4 + dx, 0 + dy), (-36.2 + dx, 0 + dy)], noir)
    # ombre portée sur la neige
    c.ellipse(12, 1.5, 62, 4.2, rgb('#2a3770', .55))
    # membres du côté caché
    jambe_ar(-11, -2.6, mix(ombre, NOIR, .35), noir)
    jambe_av(12, -2.6, mix(ombre, NOIR, .35), noir)
    # queue
    c.poly(lisse([(55, -87), (62, -83), (63.5, -74), (60, -70), (56.5, -76)], 4), noir)
    # tronc et encolure
    corps = lisse([(-52, -148), (-45, -144), (-37.5, -132), (-30, -118), (-21, -108.5), (-8, -104), (10, -101), (28, -102), (44, -100), (54, -92), (58.5, -80), (57, -66), (48, -58), (34, -58),
                   (20, -56), (2, -53.5), (-16, -54), (-30, -58), (-42, -66), (-50, -79), (-54, -94), (-58, -108), (-63, -120), (-66, -130)], 6)

    def robe(px, py):
        # dos et flanc pris par la lune (de la gauche et d'en haut), ventre dans l'ombre
        h = (-py - 56) / 48
        g = mix(ombre, brun, h * 1.4)
        return mix(g, lum, max(0, h - .62) * .55 + max(0, (-px - 34) / 34) * .30)
    c.poly(corps, robe)
    # modelé doux : épaule, cuisse, flanc, ventre
    c.halo(-30, -88, 21, alpha(lum, .55), ry=22, n=24, anneaux=7, dur=2.0)
    c.halo(-16, -80, 10, alpha(noir, .45), ry=26, n=20, anneaux=6, dur=2.0)
    c.halo(38, -84, 21, alpha(lum, .42), ry=17, n=24, anneaux=7, dur=2.0)
    c.halo(23, -76, 9, alpha(noir, .45), ry=20, n=20, anneaux=6, dur=2.0)
    c.halo(4, -90, 24, alpha(lum, .22), ry=10, n=24, anneaux=6, dur=2.0)
    c.halo(-54, -112, 12, alpha(lum, .55), ry=26, n=20, anneaux=6, dur=2.0)
    for (px, py) in ((-8, -73), (0, -75), (8, -75), (15, -74)):        # côtes, à peine
        c.ligne([(px, py - 12), (px - 2.4, py), (px - 1.6, py + 9)], 1.4, alpha(noir, .10), .3)
    # raie noire du dos, poils plus longs au garrot
    c.poly(lisse([(-45, -144), (-37.5, -132.5), (-30, -118.5), (-21, -109), (-8, -104.6), (10, -101.6), (28, -102.4), (44, -100.4), (52, -94), (42, -96.4), (26, -98), (8, -97), (-8, -99), (-20, -103), (-29, -112),
                  (-38, -126)], 5), noir)
    r = np.random.default_rng(5)
    for t in np.linspace(0, 1, 64):                    # crins du dos
        px = -36 + 80 * t
        py = np.interp(px, [-37.5, -30, -21, -8, 10, 28, 44], [-132, -118, -108.5, -104, -101, -102, -100])
        l = 3.4 * (1 - .5 * t) * r.uniform(.7, 1.1)
        c.ligne([(px - .4, py + 1.6), (px + l * (.55 + .6 * t), py + .8 - l * .30 * (1 - t))], 1.5, noir, .2)
    for t in np.linspace(0, 1, 18):                    # poitrail
        px, py = np.interp(t, [0, .5, 1], [-57, -51, -40]), np.interp(t, [0, .5, 1], [-104, -80, -63])
        c.ligne([(px, py), (px - 1.2, py + 5.0 * r.uniform(.7, 1.2))], .9, mix(brun, ombre, r.random()), .2)
    # membres du côté visible
    jambe_ar(0, 0, None, ombre)
    jambe_av(0, 0, None, ombre)
    c.ligne([(-41, -62), (-35.6, -48), (-33.2, -36), (-32.2, -20), (-32.6, -9)], .8, alpha(lum, .75), .4)
    c.ligne([(44, -44), (51.6, -32.6), (49.8, -20), (48.9, -9)], .8, alpha(lum, .55), .4)
    # miroir clair de la croupe
    c.poly(lisse([(54.4, -88), (57.6, -82), (57.8, -72), (55.4, -66), (54, -72), (53.2, -81)], 5), mix(creme_o, creme, .1))
    # --- tête
    # oreille du fond, cornes (étui noir : droites, puis crochet net vers l'arrière)
    for dx, col in ((3.4, rgb('#17131a')), (0, rgb('#0b090d'))):
        axe = lisse([(-60.6 + dx, -151), (-61.0 + dx, -160), (-61.6 + dx, -170), (-61.0 + dx, -178.5), (-57.6 + dx, -183.4), (-53.0 + dx, -183.0), (-50.4 + dx, -178.8), (-50.2 + dx, -174.4)], 6, False)
        c.ligne(axe, 3.7, col, .7)
        c.ligne([(px - .75, py) for px, py in axe[:24]], .55, rgb('#6d6c86' if dx == 0 else '#3a3a50'), .3)
    for k in range(4):
        c.ligne([(-62.4, -154.5 - 3 * k), (-59.0, -155.0 - 3 * k)], .4, rgb('#4a4960'))
    c.poly(lisse([(-55, -150), (-52, -160, 1), (-47.5, -157), (-48.5, -149)], 5), ombre)
    tete = lisse([(-52, -147), (-55, -152), (-61, -154.5), (-66, -152), (-72, -146), (-79, -140), (-85.5, -135.4), (-88, -132), (-87.4, -128.4), (-84, -126.6), (-78, -126.2), (-71, -124.6),
                  (-64, -122), (-57, -124), (-52, -132)], 6)
    c.poly(tete, lambda px, py: mix(creme, creme_o, max(0, (px + 70) / 26) + max(0, (py + 130) / 14)))
    # bandeau sombre de la corne au mufle, à travers l'œil ; front et chanfrein clairs
    c.poly(lisse([(-54, -148.6), (-61, -148.4), (-68, -143.6), (-76, -137.6), (-85, -132.6), (-84.4, -130.4), (-76, -133.6), (-68, -137), (-60, -139.4), (-54, -140.4)], 5), rgb('#2a1d19'))
    c.poly(lisse([(-52, -148), (-58, -154.6), (-63, -153.4), (-60, -149.6), (-55, -146)], 4), rgb('#3a2a22'))
    # joue, gorge
    c.halo(-50.5, -129, 9.5, alpha(brun, 1.0), ry=17, n=24, anneaux=7, dur=1.7)
    c.halo(-58.6, -116, 4.4, alpha(creme_o, .75), ry=12, n=18, anneaux=6, dur=1.8)
    # œil, naseau, bouche
    c.ellipse(-66.4, -142.4, 2.3, 1.9, rgb('#0a0709'), 16, -.5)
    c.ellipse(-66.2, -142.3, 1.5, 1.2, rgb('#5c3413'), 14, -.5)
    c.ellipse(-66.4, -142.4, .9, 1.0, rgb('#050406'), 10)
    c.disque(-67.0, -143.1, .55, rgb('#ffffff'), 8)
    c.poly(lisse([(-88, -132.2), (-85.6, -134.4), (-83.4, -133), (-84.6, -130.4), (-87.4, -130)], 4), rgb('#141013'))
    c.ligne([(-87, -128.9), (-82, -128.9), (-77.6, -130.0)], .6, rgb('#4b352b'), .3)
    # oreille proche
    c.poly(lisse([(-53.6, -148.6), (-51.4, -158), (-46.6, -164.6, 1), (-43.4, -157.6), (-46, -149.4)], 5), brun)
    c.poly(lisse([(-52, -149.8), (-49.8, -157.4), (-46.9, -162), (-45.6, -156.6), (-48.2, -150.4)], 5), mix(creme_o, creme, .2))
    c.ligne([(-51, -150.4), (-48.4, -156), (-47.2, -160)], .8, alpha(brun, .8), .3)
    # liseré de lune
    c.ligne(lisse([(-87.8, -133), (-79, -140.8), (-72, -146.8), (-66, -152.6)], 5, False), .8, rgb('#dbe6ff', .85))
    c.ligne(lisse([(-65.4, -119), (-59.4, -107), (-55.6, -94), (-51.4, -79), (-43, -66)], 5, False), 1.0, rgb('#a9bbea', .55), .4)
    c.ligne(lisse([(-20, -109.6), (-8, -105.2), (10, -102.2), (28, -103.2), (43, -101)], 6, False), .9, rgb('#c3d2fb', .62), .4)
    c.tirer()


def bonhomme(c, x, y, e):
    c.pousser(x, y, e)
    c.ellipse(-5, 0, 30, 4, rgb('#4a5ca0', .55))
    for cy, r in ((-19, 21.5), (-50, 15.5), (-74, 10.8)):
        c.disque(0, cy, r, rgb('#7f95cf'), 44)
        for k, (f, t) in enumerate(((.95, .35), (.86, .60), (.74, .8), (.58, .95), (.38, 1))):
            c.disque(r * (1 - f) * .80, cy - r * (1 - f) * .70, r * f, mix(rgb('#9fb2e2'), rgb('#ffffff'), t), 40)
    for s, pts in ((-1, [(-13, -54), (-24, -62), (-33, -73)]), (1, [(13, -54), (26, -58), (36, -66)])):
        c.ligne(pts, 2.0, rgb('#2c1d1c'), 1.0)
        bx, by = pts[-1]
        c.ligne([(bx - s * 4, by + 3), (bx - s * 1, by - 7)], 1.1, rgb('#2c1d1c'), .5)
        c.ligne([(bx - s * 3, by + 2), (bx + s * 5, by + 1)], 1.1, rgb('#2c1d1c'), .5)
    c.poly(lisse([(6, -63), (12, -62), (14, -50), (12, -40), (6, -41), (8, -52)], 4), rgb('#8e1723'))
    c.poly(lisse([(-11.6, -66), (0, -62.4), (11.6, -66.4), (12.4, -61.6), (0, -57.2), (-12, -61.4)], 5), rgb('#c8202b'))
    for k in range(4):
        c.ligne([(7 + k * 1.7, -40.5), (7 + k * 1.7, -37.4)], .7, rgb('#8e1723'))
    c.ellipse(0, -83.4, 14.5, 2.8, rgb('#12101a'))
    c.poly(lisse([(-8.6, -84, 1), (-7.8, -100, 1), (0, -101.4), (7.8, -100, 1), (8.6, -84, 1), (0, -82.6)], 4), lambda px, py: mix(rgb('#12101a'), rgb('#3a3c58'), (px + 2) / 16))
    c.poly([(-8.4, -88.4), (8.4, -88.4), (8.7, -85), (-8.7, -85)], rgb('#8e1723'))
    c.poly(lisse([(-8, -100), (0, -103.6), (8, -100), (0, -99)], 4), NEIGE)
    c.poly([(-1, -76.6), (0, -72.6), (-15.5, -72.6)], [rgb('#ff9a3c'), rgb('#d8641c'), rgb('#ffb060')])
    for px, py, r in ((-5, -78, 1.35), (3.4, -78.2, 1.35), (1, -55, 1.3), (1, -47, 1.3), (1, -30, 1.5), (1, -19, 1.5)):
        c.disque(px, py, r, rgb('#12101a'), 12)
    for k in range(5):
        a = .5 + k * .38
        c.disque(-1.6 + 5.6 * math.cos(a), -72.5 + 4.6 * math.sin(a), .75, rgb('#12101a'), 8)
    c.tirer()


def rocher(c):
    """Bloc à pans, facetté et éclairé comme les montagnes, neige sur les vires."""
    from attente_relief import bruit, facettes, grille, h3, m3, pas
    X, Z = grille(-190, 200, 11, 0, 230, 11, 77)
    bord = np.abs((X - 8) / 172.0) ** 3.2
    H = 176 * (1 - bord) - 0.0 * Z
    H = H - 168 * pas(24, 200, Z + 34 * bruit(X / 50.0, Z / 60.0, 5) + 30 * bord)
    # pans et vires : la pente se brise en marches
    H = H + 15 * bruit(X / 34.0, Z / 26.0, 6) * pas(18, 60, Z) + 8 * bruit(X / 15.0, Z / 12.0, 7) * pas(14, 40, Z)

    def teinte(x, y, h, n, e, creux, al):
        lit = pas(.25, .85, e + .06 * al)
        neige = pas(.62, .74, n[:, 1] + .05 * al) * pas(200, 60, y - 752) * .85
        col = m3(m3(h3('#10152d'), h3('#5a6695'), lit), m3(h3('#5266a6'), h3('#c3d1f6'), lit), neige)
        return m3(col, h3('#121834'), .75 * pas(840, 910, y))
    import dessin_attente
    dx, dy = c.m[-1][0, 2], c.m[-1][1, 2]
    facettes(c, X + dx, Z, H, dy + 180, .30, teinte, .06, face=330, ras=dessin_attente.RAS, doux=.30, sigma=.8)


# --- premier plan ----------------------------------------------------------------------------------------------------------

def interp(pts):
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return lambda x: float(np.interp(x, xs, ys))


def pente(c, pts, bas, haut_col, bas_col, ep=70.0, n=6):
    """Champ de neige : crête douce, éclairé au sommet, bleu dans l'ombre."""
    L = lisse(pts, n, False)
    xs, ys = np.array([p[0] for p in L]), np.array([p[1] for p in L])
    P, C, T = [], [], []
    niveaux = (0.0, .12, .35, 1.0, None)
    for f in niveaux:
        for x, y in zip(xs, ys):
            P.append((x, bas if f is None else y + ep * f))
            C.append(bas_col if f is None else mix(haut_col, bas_col, f ** .7))
    m = len(xs)
    for j in range(len(niveaux) - 1):
        for k in range(m - 1):
            a = j * m + k
            T += [(a, a + 1, a + m + 1), (a, a + m + 1, a + m)]
    c.brut(np.hstack([P, np.zeros((len(P), 2)), C]), T)
    c.ligne(list(zip(xs, ys)), 1.2, mix(haut_col, rgb('#ffffff'), .5))


def eperon(c, x, y):
    """Rocher du chamois, coiffé de neige."""
    c.pousser(x, y)
    rocher(c)
    c.poly(lisse([(-104, 34), (-90, 14), (-66, 0), (-30, -5), (10, -3), (50, -5), (86, 4), (112, 18), (134, 42), (112, 34), (92, 24), (74, 30), (56, 16), (30, 22), (8, 12), (-14, 24), (-34, 13), (-54, 27), (-74, 20)], 5),
           lambda px, py: mix(rgb('#f4f8ff'), rgb('#92a6dc'), max(0, (py - 2) / 34) + max(0, px / 260)))
    c.tirer()


def traces(c, pts, col):
    """Trace de deux skis qui serpente."""
    L = lisse(pts, 10, False)
    for d in (-1.6, 1.6):
        c.ligne([(x + d * (1 + (y - 780) / 120), y) for x, y in L], .6, col, 1.8)


def avant(c):
    # lisière sombre au pied des versants, brume, puis champs de neige
    f1 = interp([(-700, 770), (0, 774), (300, 770), (520, 752), (760, 742), (1000, 736), (1300, 730), (2300, 720)])
    foret(c, (-700, 2300), lambda x: f1(x) - 18, 24, 40, 260, 61, rgb('#1c2447'), rgb('#232d54'), rgb('#7486bd', .55))
    foret(c, (-700, 2300), f1, 32, 54, 230, 62, rgb('#121936'), rgb('#182142'), rgb('#8294ca', .75))
    c.nappe(np.arange(-700, 2301, 60), [690, 730, 765, 800, 840], lambda x, y: rgb('#6f7fb8', max(0, 1 - abs(y - 768) / 72) * (.34 + .14 * math.sin(x * .011) + .10 * math.sin(x * .027 + 1))))
    pente(c, [(-700, 800), (-350, 782), (-60, 792), (150, 774), (340, 786), (520, 772), (720, 790), (940, 776), (1140, 794), (1380, 778), (1640, 796), (1950, 780), (2300, 800)], 1320, rgb('#aebfec'), rgb('#4d5e9c'))
    traces(c, [(430, 779), (462, 789), (420, 801), (452, 813)], rgb('#6f82bd', .8))
    r = np.random.default_rng(9)
    for x, y, h in ((-560, 838, 190), (-430, 858, 240), (-300, 832, 170), (-160, 862, 260), (1752, 858, 250), (1880, 836, 190), (1990, 866, 270), (2140, 840, 200), (2240, 870, 280),
                    (706, 822, 118), (1042, 826, 134), (1096, 840, 104), (268, 812, 84), (902, 806, 78), (858, 812, 96)):
        ombre_portee(c, x, y, h)
        sapin(c, x, y, h, int(h * 7 + x) % 9999, .35 if h < 140 else .15)
    ombre_portee(c, 520, 826, 214)
    sapin(c, 520, 826, 214, 77, .25)
    bonhomme(c, 618, 838, .92)
    eperon(c, 1338, 752)
    chamois(c, 1336, 751, 1.13)
    for x, y, h, g in ((188, 872, 150, 5), (96, 868, 262, 11), (1062, 880, 122, 6), (1558, 888, 312, 12)):
        ombre_portee(c, x, y, h)
        sapin(c, x, y, h, g, .08)
    sapin(c, -8, 910, 410, 13, 0)
    sapin(c, 1664, 912, 400, 14, 0)
    pente(c, [(-700, 880), (-380, 862), (-120, 884), (160, 862), (400, 880), (640, 862), (880, 884), (1100, 868), (1300, 888), (1600, 870), (1900, 886), (2300, 866)], 1320, rgb('#8d9fd4'), rgb('#33407a'), 60)


def ombre_portee(c, x, y, h):
    s = -1 if x < 985 else 1
    c.poly(lisse([(x - 4, y - 2), (x + s * h * .22, y - 5), (x + s * h * .5, y + 3), (x + s * h * .2, y + 7), (x - 2, y + 4)], 4), rgb('#33427f', .45))


# --- décorations de fin d'année --------------------------------------------------------------------------------------------

AMPOULES = ('#ff5a48', '#ffcf5a', '#5ce08a', '#6fb4ff')


def guirlandes(c):
    """Le fil, sous le débord des toits. Les ampoules s'animent à part (ampoules())."""
    for haute in (False, True):
        poser_gare(c, haute)
        c.ligne(_fil(haute), .7, rgb('#101a18'))
        c.tirer()


def sapin_noel(c):
    r = np.random.default_rng(4)
    x, y, h = 520, 826, 214
    for k in range(5):
        f = .26 + k * .15
        L = [(x + (t - .5) * h * .40 * f ** .85, y - h * (1 - f) + h * (.045 + .035 * math.sin(math.pi * t))) for t in np.linspace(0, 1, 12)]
        c.ligne(L, 1.5, rgb('#d9b25a', .85))
    for k in range(20):
        f = r.uniform(.22, .92)
        px, py = x + r.uniform(-.42, .42) * h * .40 * f ** .85, y - h * (1 - f) + h * .06
        col = rgb(('#c8202b', '#e2b04a', '#d8dff5')[k % 3])
        c.disque(px, py, 3.0, mix(col, NOIR, .35), 16)
        c.disque(px - .4, py - .5, 2.4, col, 14)
        c.disque(px - 1.0, py - 1.2, .8, rgb('#ffffff', .85), 8)
    sx, sy = x, y - h * 1.055
    c.halo(sx, sy, 34, rgb('#ffe08a', .60), n=24)
    e = [(sx + (9.5 if k % 2 == 0 else 4.0) * math.sin(k * math.pi / 5), sy - (9.5 if k % 2 == 0 else 4.0) * math.cos(k * math.pi / 5)) for k in range(10)]
    c.poly(e, rgb('#ffd765'))
    for k in range(0, 10, 2):
        c.poly([(sx, sy), e[k], e[(k + 1) % 10]], rgb('#fff3c0'))


def _fil(haute):
    n = 7
    a, b = -14.0, BATI + 10.0
    return [(a + (b - a) * u, toit(a + (b - a) * u, haute) + 4 + 7.5 * math.sin(math.pi * ((u * n) % 1.0 if u < 1 else 0))) for u in np.linspace(0, 1, 85)]


def ampoules():
    """[x, y, rayon, éclat, r, v, b, 0 toit | 1 sapin]"""
    out = []
    for haute in (False, True):
        for k, (x, y) in enumerate(_fil(haute)[2::4]):
            X, Y = (1174.0 + x, SOL_HAUT + y) if haute else (340.0 - x, SOL_BAS + y)
            out.append((X, Y + 1.5, 2.1, 1.0, *rgb(AMPOULES[k % 4])[:3], 0))
    r = np.random.default_rng(8)
    x, y, h = 520, 826, 214
    for k in range(26):
        f = r.uniform(.14, .95)
        out.append((x + r.uniform(-.46, .46) * h * .40 * f ** .85, y - h * (1 - f) + h * .055, 1.9, 1.0, *rgb(AMPOULES[k % 4])[:3], 1))
    return out


def objets():
    d = {n: Couche() for n in ('fond_gares', 'milieu', 'milieu_pres', 'facades', 'avant', 'noel_gares', 'noel', 'cabine', 'galet', 'galet_bras', 'paire', 'balancier', 'chassis',
                              'poulie', 'poulie_bras', 'deviation', 'deviation_bras')}
    assise(d['fond_gares'], True)
    assise(d['fond_gares'], False)
    gare_fond(d['fond_gares'], False)
    gare_fond(d['fond_gares'], True)
    pylone(d['milieu'], d['milieu_pres'])
    rail_haut(d['fond_gares'], d['milieu'], d['milieu_pres'])
    gare_avant(d['facades'], False)
    gare_avant(d['facades'], True)
    avant(d['avant'])
    guirlandes(d['noel_gares'])
    guirlandes(d['noel'])
    sapin_noel(d['noel'])
    cabine(d['cabine'])
    paire(d['paire'])
    for bras, fin in ((False, ''), (True, '_bras')):
        galet(d['galet' + fin], bras)
        poulie(d['poulie' + fin], POULIE, rgb('#b3262b'), rgb('#e0a83a'), bras)
        poulie(d['deviation' + fin], DEVIATION, rgb('#c3c9d6'), rgb('#7f879c'), bras)
    balancier(d['balancier'])
    chassis(d['chassis'])
    return d
