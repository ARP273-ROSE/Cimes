#!/usr/bin/env python3
"""Gares du téléphérique de Charlannes (La Bourboule, 1975, à l'arrêt depuis 2012), d'après photos (hors dépôt).

Mesuré au LiDAR HD de l'IGN : toit-terrasse du bas à 5,6 m du sol (861,1 m), halle du haut de 14 m sur 16,5 m, faîte à
1 153,1 m, portiques devant elle à 1 150 m ; axe réel des deux voies, 2 m à côté du tracé de la carte. Les nez sont aux bouts
des rails (24 m devant l'axe des roues), pour que les roues tombent dans leurs halles.
ESTIMÉ : place exacte des roues, intérieurs, escaliers, mobilier, couleurs relevées à l'œil.

Usage : après gares_sancy.py (mêmes outils, même complément) ; seuls les édifices « charlannes_* » et les matières « ch_* »
sont remplacés, et les bouts de la ligne.
"""
import json
import math
from pathlib import Path

import gares_sancy as G

CLE = "tph6_charlannes"
FOND_BAS = (0.4717, -0.8817)                 # vers le fond de la gare du bas ; l'opposé en haut
A, B = (-5461.8313, -5623.1287), (-5839.8078, -4915.9000)      # bouts de la carte (axe des roues, à 2 m près)
SOLS = Path(G.SOL_SOMMET).parent


def nez(o, f, dx, dz):
    return round(o[0] + dx * f[1] + dz * f[0], 2), round(o[1] - dx * f[0] + dz * f[1], 2)


GARES = {
    "aval": dict(nez=nez(A, FOND_BAS, 2.0, -21.0), fond=FOND_BAS, y=861.1),
    "amont": dict(nez=nez(B, (-FOND_BAS[0], -FOND_BAS[1]), -1.7, -24.0), fond=(-FOND_BAS[0], -FOND_BAS[1]), y=1146.0),
}
H = 3.8                                       # câble en gare (suspente des cabines de 1975, banc_passage_ouvrages)
MATIERES = {
    "ch_vert": {"c": [0.08, 0.33, 0.27], "rug": 0.6}, "ch_vert_fonce": {"c": [0.05, 0.13, 0.11], "rug": 0.6, "metal": 0.2},
    "ch_blanc": {"c": [0.84, 0.82, 0.76], "rug": 0.95, "crepi": 1.8}, "ch_crepi": {"c": [0.80, 0.79, 0.75], "rug": 0.98, "crepi": 0.7},
    "ch_toit": {"c": [0.22, 0.12, 0.13], "rug": 0.55, "metal": 0.3, "lames": 0.30}, "ch_lames": {"c": [0.55, 0.33, 0.16], "rug": 0.8, "lames": 0.12},
    "ch_sol_rouge": {"c": [0.47, 0.27, 0.23], "rug": 0.95, "crepi": 3.0}, "ch_paves": {"c": [0.42, 0.36, 0.30], "rug": 0.95, "moellons": 0.28},
    "ch_brun": {"c": [0.20, 0.13, 0.11], "rug": 0.6}, "ch_vitre": {"c": [0.05, 0.06, 0.08, 0.62], "rug": 0.12, "metal": 0.3},
    "ch_rouge": {"c": [0.72, 0.10, 0.08], "rug": 0.6},
}


def sol(p, bout):
    """Terrain au mètre (LiDAR) autour de la gare, bord fondu dans le relief de la station."""
    d = json.loads((SOLS / ("charlannes_%s_sol.json" % bout)).read_text(encoding="utf-8"))
    nx, nz, x0, z0 = d["nx"], d["nz"], d["x0"], d["z0"]
    hs = []
    for j in range(nz):
        for i in range(nx):
            x, z, h = x0 + i, z0 + j, d["h"][j * nx + i]
            if bout == "aval" and -11.0 < x < 13.5 and 11.0 < z < 33.0:
                h = -0.25
            elif bout == "aval" and 10.0 < x and 22.0 < z < 30.0:
                h = min(max(h, -0.25), -0.06)                  # allée de plain-pied
            elif bout == "aval" and z <= 11.0:
                h = min(h, -0.35 + max(0.0, abs(x) - 5.0) * 0.5)      # passage des cabines, puis pelouse en pente douce (photos)
            elif bout == "aval" and x >= 13.5 and z > 11.0:
                h = min(h, 0.15 + max(0.0, z - 33.0) * 0.4)    # pelouse plate le long de l'allée (photos), sans les haies du relevé
            elif bout == "amont" and -8.0 < x < 8.0 and 13.5 < z < 33.0:
                h = min(h, -0.25)
            elif bout == "amont" and abs(x) < 7.0 and 33.0 <= z < 41.0:
                h = min(max(h, -0.35), -0.05)                  # sortie de plain-pied
            hs.append(round(h + 60.0, 2))
    p.append(dict(f="relief", c=G.r2([x0 + (nx - 1) / 2, -60.0, z0 + (nz - 1) / 2]), pas=1.0, n=[nx, nz], h=hs, m="sy_roche", m_plat="sy_neige",
                  fondu=5.0, percer=G.r2([x0, x0 + nx - 1, z0, z0 + nz - 1]), solide=True))


def barreaux(p, a, b, y, m="ch_vert", h=1.05):
    """Garde-corps à barreaux serrés (photos), avec sa paroi pour le marcheur."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(2, int(lon / 0.24))
    for hh in (0.12, h):
        p.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.03, m)
    for k in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        p.barre([x, y, z], [x, y + h, z], 0.026 if k % 8 == 0 else 0.010, m)
    p.boite([(a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2], [max(abs(b[0] - a[0]), 0.10), 1.35, max(abs(b[1] - a[1]), 0.10)], m, solide=True, vu=False)


def rails(p, y0, y1, za, zb):
    """Longerons verts au-dessus des deux voies : ils portent le rail des chariots."""
    for sx in (-1, 1):
        p.boite([sx * 3.0, y0, (za + zb) / 2], [0.18, y1 - y0, zb - za], "ch_vert_fonce")


def couronne(p):
    """Couronne du demi-tour : elle porte le rail des chariots autour de la roue."""
    q = [(3.0 * math.cos(math.pi * k / 14), 24.0 + 3.0 * math.sin(math.pi * k / 14)) for k in range(15)]
    for (xa, za), (xb, zb) in zip(q, q[1:]):
        p.barre([xa, H + 0.86, za], [xb, H + 0.86, zb], 0.07, "ch_vert_fonce")


def gare_aval():
    g, p = GARES["aval"], G.P()
    toit = 5.20
    c = [(-10.0, 12.6), (7.6, 12.6), (10.6, 31.4), (-7.0, 31.4)]                         # contour (LiDAR)
    p.append(dict(f="prisme", c=[0, -1.2, 0], h=1.2, pts=[G.r2(q) for q in c], m="ch_sol_rouge", solide=True))
    p.append(dict(f="prisme", c=[0, toit, 0], h=0.38, pts=[G.r2(q) for q in ((-10.5, 12.0), (8.2, 12.0), (11.2, 31.9), (-7.5, 31.9))], m="ch_blanc", dessus="sy_neige", solide=True))
    bord = [(-10.4, 12.1), (8.1, 12.1), (11.1, 31.8), (-7.4, 31.8)]
    for k in range(4):                                                                # terrasse : bandeau et garde-corps verts
        a, b = bord[k], bord[(k + 1) % 4]
        for hh in (0.10, 0.45, 0.75, 1.05):
            p.barre([a[0], toit + 0.38 + hh, a[1]], [b[0], toit + 0.38 + hh, b[1]], 0.03, "ch_vert")
        for i in range(12):
            x, z = a[0] + (b[0] - a[0]) * i / 12, a[1] + (b[1] - a[1]) * i / 12
            p.barre([x, toit + 0.2, z], [x, toit + 1.45, z], 0.03, "ch_vert")
    # murs : le fond et le côté de la pente sont pleins ; le côté de l'allée et celui des câbles sont ouverts sur poteaux
    p.append(dict(f="prisme", c=[0, -1.2, 0], h=toit + 1.2, pts=[G.r2(q) for q in ((-10.0, 12.6), (-9.7, 12.6), (-6.7, 31.4), (-7.0, 31.4))], m="ch_blanc", solide=True))
    p.mur(-7.0, 7.0, 31.1, 31.4, -1.2, toit, "ch_blanc")
    p.fen([-3.6, 2.7, 31.1], 270, 2, 0.9, 0.8, 1.3, cadre="ch_brun")
    for x, z, l in ((-9.6, 12.9, 0.6), (-5.3, 12.9, 0.9), (5.1, 12.9, 0.6), (7.3, 12.9, 0.45), (8.6, 19.5, 0.35), (10.1, 28.6, 0.35), (7.0, 31.2, 0.4)):
        p.boite([x, 0.0, z], [l, toit, 0.5], "ch_blanc", solide=True)
    # local au coin de la pente, porte grise
    p.mur(-9.2, -5.6, 13.2, 13.4, 0.0, 2.7, "ch_blanc")
    p.mur(-5.75, -5.55, 13.2, 17.0, 0.0, 2.7, "ch_blanc")
    p.mur(-9.0, -5.55, 16.8, 17.0, 0.0, 2.7, "ch_blanc")
    p.mur(-9.2, -5.55, 13.2, 17.0, 2.7, 2.85, "ch_brun", solide=False)
    p.boite([-7.3, 0.0, 17.03], [0.95, 2.1, 0.06], "sy_galva")
    # poste du conducteur : bas blanc, vitres à montants noirs
    for x0, x1, z0, z1 in ((5.0, 7.6, 14.2, 14.3), (5.0, 5.1, 14.2, 20.2), (5.0, 8.4, 20.1, 20.2)):
        p.mur(x0, x1, z0, z1, 0.0, 1.05, "sy_blanc")
        p.mur(x0, x1, z0, z1, 1.05, 2.3, "ch_vitre")
        p.mur(x0 - 0.02, x1 + 0.02, z0 - 0.02, z1 + 0.02, 2.3, 2.5, "ch_brun", solide=False)
    for k in range(6):
        p.boite([5.05, 0.0, 14.25 + 1.18 * k], [0.13, 2.3, 0.08], "sy_noir")
    # massif de la machine sous la roue motrice, tôle vert très sombre
    p.boite([0.0, 0.0, 24.0], [1.7, 3.35, 3.2], "ch_vert_fonce", solide=True)
    p.boite([0.0, 0.0, 24.0], [1.9, 0.12, 3.6], "ch_rouge")
    p.boite([0.0, 0.45, 20.6], [1.3, 0.30, 3.6], "sy_galva", solide=True)                 # glissière d'acier entre les voies
    for z in (19.2, 21.8):
        p.boite([0.0, 0.0, z], [0.14, 0.75, 0.14], "ch_vert_fonce")
    rails(p, H + 0.78, toit, 0.2, 24.0)
    couronne(p)
    for z in (13.6, 17.0, 20.4):
        p.boite([0, H + 0.95, z], [6.2, 0.22, 0.16], "ch_vert_fonce")
    p.lampes([(-6.4, 22.0), (0.0, 15.0), (6.6, 25.0)], toit - 0.1)
    # guichet sous l'auvent, côté allée ; enseigne en simples lettres
    p.boite([9.9, 0.0, 22.2], [2.2, 2.4, 3.4], "sy_blanc", solide=True)
    p.boite([10.1, 2.4, 22.2], [3.0, 0.5, 4.6], "sy_blanc")
    p.fen([11.0, 1.0, 22.2], 0, 3, 1.05, 0.95, 1.2, cadre="ch_brun")
    p.texte([11.63, 2.5, 22.2], "TÉLÉCABINE DE CHARLANNES", 0.0, 0.26, G.SOMBRE, lumineux=False)
    # file : barrières vertes à barreaux autour de la roue, ouverture côté montée
    barreaux(p, (5.0, 25.6), (5.0, 29.2), 0.0)
    barreaux(p, (5.0, 29.2), (-4.8, 29.2), 0.0)
    p.panneau([-3.0, 1.0, 31.1], 270, 1.2, 1.5, ["DERNIÈRE", "DESCENTE", "18H00"], ht=0.17, encre=[0.65, 0.08, 0.06])
    p.panneau([4.9, 0.55, 27.4], 0, 1.4, 0.45, ["EMBARQUEMENT"], ht=0.13, encre=[0.65, 0.08, 0.06])
    # allée rouge entre ses garde-corps verts
    p.mur(10.4, 21.0, 24.4, 28.2, -0.6, 0.0, "ch_sol_rouge")
    for z in (24.5, 28.1):
        barreaux(p, (12.4, z), (21.0, z), 0.0)
    # flèche verte de la terrasse voisine (8,8 m au LiDAR)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.barre([6.6 + sx * 1.5, toit, 29.6 + sz * 1.5], [6.6, 8.9, 29.6], 0.07, "ch_vert")
    for y, l in ((6.4, 1.02), (7.5, 0.55)):
        for s in (-1, 1):
            p.barre([6.6 - l, y, 29.6 + s * l], [6.6 + l, y, 29.6 + s * l], 0.05, "ch_vert")
            p.barre([6.6 + s * l, y, 29.6 - l], [6.6 + s * l, y, 29.6 + l], 0.05, "ch_vert")
    sol(p, "aval")
    aller = [[17.0, 0.0, 26.3], [9.0, 0.0, 26.3], [7.0, 0.0, 24.4], [6.6, 0.0, 21.6], [4.3, 0.0, 21.2]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de l'allée à l'embarquement, Charlannes", pts=aller))
    return dict(cle="charlannes_aval", nom="Téléphérique de Charlannes, gare aval", x=g["nez"][0], z=g["nez"][1], y=g["y"], cap=G.cap_de(g["fond"]), pieces=p)


def gare_amont():
    g, p = GARES["amont"], G.P()
    z0, z1 = 15.5, 32.0

    def bas(z):                                                # bas du rampant : au sol côté vide, sur le mur côté plateau (photos)
        return 0.15 + 2.55 * (z - z0) / (z1 - z0)

    def xb(z):
        return 6.0 + (6.2 - bas(z)) / 3.6
    p.mur(-6.9, 6.9, z0, z1 + 0.6, -4.0, 0.0, "ch_paves")
    for sx in (-1, 1):
        q = [(6.45, z0, bas(z0) + 0.12), (6.8, z0, bas(z0) + 0.05), (6.8, z1, bas(z1) + 0.05), (6.45, z1, bas(z1) + 0.12)]
        p.append(dict(f="prisme", c=[0, -4.0, 0], pts=[G.r2((sx * x, z, 4.0 + h)) for x, z, h in q], h=4.0, m="ch_crepi", solide=True))
        # rampants raides, puis pans du dessus
        G.nappe(p, [(sx * 6.0, z0 - 0.6, 6.32, 5.85), (sx * 6.0, z1 + 2.4, 6.32, 5.85), (sx * xb(z1 + 0.0), z1 + 1.2, bas(z1) + 0.3, bas(z1) - 0.25), (sx * xb(z0), z0 - 0.6, bas(z0) + 0.3, 0.02)],
                "ch_lames", "ch_toit")
        G.nappe(p, [(sx * 2.6, z0 - 0.6, 7.10, 6.85), (sx * 2.6, z1 + 2.8, 7.10, 6.85), (sx * 6.02, z1 + 2.4, 6.32, 6.07), (sx * 6.02, z0 - 0.6, 6.32, 6.07)], "ch_lames", "ch_toit")
        # rive violette et tôle de façade
        p.barre([sx * 2.6, 7.0, z1 + 2.85], [sx * 6.05, 6.22, z1 + 2.45], 0.16, "ch_toit")
        p.barre([sx * 6.05, 6.22, z1 + 2.45], [sx * xb(z1), bas(z1), z1 + 1.25], 0.14, "ch_toit")
    p.boite([0, 6.88, (z0 + z1 + 2.2) / 2], [5.24, 0.24, z1 - z0 + 3.4], "ch_lames")
    p.boite([0, 7.12, (z0 + z1 + 2.2) / 2], [5.24, 0.03, z1 - z0 + 3.4], "ch_toit")
    p.boite([0, 6.84, z1 + 2.85], [5.3, 0.32, 0.12], "ch_toit")
    # façade vitrée côté plateau : portes aux deux bouts, linteau de béton, verrière sombre jusqu'au toit
    p.mur(-3.9, 3.9, z1 - 0.06, z1, 0.0, 2.35, "ch_vitre")
    p.boite([0, 1.0, z1 - 0.03], [7.8, 0.10, 0.12], "sy_blanc")
    for x in (-6.4, -5.5, -3.9, -1.95, 0.0, 1.95, 3.9, 5.5, 6.4):
        p.boite([x, 0.0, z1 - 0.03], [0.09, 2.4, 0.11], "ch_brun", solide=True)
    for sx in (-1, 1):
        p.mur(sx * 5.5, sx * 6.45, z1 - 0.06, z1, 0.0, 2.35, "ch_vitre")
        p.boite([sx * 5.5, 0.0, z1 + 0.42], [0.06, 2.2, 0.85], "ch_brun")                    # battant ouvert
    p.boite([0, 2.35, z1 - 0.05], [13.2, 0.5, 0.34], "ch_blanc")
    p.append(dict(f="prisme", c=[0, 2.85, 0], h=1.0, pts=[G.r2(q) for q in ((-6.6, z1 - 0.06, 0.3), (-5.95, z1 - 0.06, 3.1), (-2.6, z1 - 0.06, 4.0), (2.6, z1 - 0.06, 4.0), (5.95, z1 - 0.06, 3.1),
                  (6.6, z1 - 0.06, 0.3), (6.6, z1, 0.3), (5.95, z1, 3.1), (2.6, z1, 4.0), (-2.6, z1, 4.0), (-5.95, z1, 3.1), (-6.6, z1, 0.3))], m="ch_vitre", solide=False))
    p.texte([0.0, 2.48, z1 + 0.16], "TÉLÉCABINE DE CHARLANNES", 90.0, 0.22, G.SOMBRE, lumineux=False)
    # charpente de béton entre les deux voies : deux files de poteaux et leurs poutres, sous la roue de renvoi
    for z in (17.2, 21.6, 26.4):
        for sx in (-1, 1):
            p.boite([sx * 1.15, 0.0, z], [0.55, 3.5, 0.55], "ch_blanc", solide=True)
        p.boite([0, 3.05, z], [2.85, 0.5, 0.5], "ch_blanc")
    for sx in (-1, 1):
        p.boite([sx * 1.15, 3.05, 21.8], [0.5, 0.48, 8.6], "ch_blanc")
        # glissières d'acier sur poteaux verts, le long des voies
        p.boite([sx * 1.62, 0.42, 21.8], [0.06, 0.32, 8.4], "sy_galva", solide=True)
        for z in (18.0, 20.2, 23.0, 25.6):
            p.boite([sx * 1.55, 0.0, z], [0.12, 0.78, 0.12], "ch_vert_fonce")
    p.boite([0, 0.42, 27.0], [3.2, 0.32, 0.06], "sy_galva", solide=True)
    # portiques de béton devant la halle : pieds, têtes en console, chapeau et longerons verts ; échelle à crinoline
    for k, z in enumerate((-0.78, 6.6, 12.4)):
        for sx in (-1, 1):
            p.boite([sx * 1.05, -7.0, z], [0.55, 7.0 + H - 0.7, 0.8], "sy_beton", solide=True)
            p.barre([sx * 1.05, H - 1.0, z], [sx * 1.75, H + 0.35, z], 0.26, "sy_beton")
        p.boite([0, H + 0.42, z], [4.2, 0.60, 0.7], "sy_beton")
        p.boite([0, H + 1.02, z], [6.4, 0.24, 0.9], "ch_vert")
        if k != 1:
            for dx in (-0.22, 0.22):
                p.barre([dx, -3.0, z - 0.5], [dx, H + 1.4, z - 0.5], 0.025, "ch_vert_fonce")
            for i in range(26):
                p.barre([-0.22, -2.6 + 0.3 * i, z - 0.5], [0.22, -2.6 + 0.3 * i, z - 0.5], 0.014, "ch_vert_fonce")
    rails(p, H + 0.78, H + 1.02, 0.2, 24.0)
    couronne(p)
    for a in (20, 55, 90, 125, 160):                           # tirants de la couronne au toit
        x, z = 3.0 * math.cos(math.radians(a)), 24.0 + 3.0 * math.sin(math.radians(a))
        p.barre([x, H + 0.86, z], [x, 6.75 if abs(x) < 2.6 else 6.6, z], 0.04, "ch_vert_fonce")
    for z in (17.2, 21.6):
        p.boite([0, H + 1.02, z], [6.2, 0.22, 0.2], "ch_vert_fonce")
    # au bord du vide : garde-corps bas de part et d'autre des voies
    for sx in (-1, 1):
        G.garde4(p, (sx * 4.5, z0 + 0.15), (sx * 6.4, z0 + 0.15), 0.0, "ch_vert_fonce")
    G.garde4(p, (-1.3, z0 + 0.15), (1.3, z0 + 0.15), 0.0, "ch_vert_fonce")
    p.panneau([-6.44, 1.1, 27.6], 0, 0.9, 1.3, ["TÉLÉCABINE", "DE CHARLANNES", "6 PLACES"], ht=0.10, encre=[0.10, 0.15, 0.40])
    p.panneau([-6.44, 1.1, 26.3], 0, 1.1, 0.8, ["DÉBUT", "D'EMBARQUEMENT"], ht=0.11, encre=[0.65, 0.08, 0.06])
    p.lampes([(-4.9, 20.0), (4.9, 20.0), (0.0, 29.8)], 5.9)
    p.mur(-6.9, 6.9, z1, z1 + 2.6, -3.0, 0.0, "sy_sol")
    sol(p, "amont")
    aller = [[4.7, -0.05, 35.5], [4.7, 0.0, 32.6], [4.9, 0.0, 30.0], [5.4, 0.0, 26.0], [5.4, 0.0, 19.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du plateau à l'embarquement, Charlannes", pts=aller))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du débarquement au plateau, Charlannes", pts=aller[::-1]))
    return dict(cle="charlannes_amont", nom="Téléphérique de Charlannes, gare amont", x=g["nez"][0], z=g["nez"][1], y=g["y"], cap=G.cap_de(g["fond"]), pieces=p)


def regler():
    """Bouts de la ligne et place du pylône (lignes_ajoutees), réglages des gares (cables), par édition du texte."""
    texte = G.COMPLEMENT.read_text(encoding="utf-8")

    def geo(x, z):
        return "%.7f, %.7f" % (45.535 - z / G.M_PAR_DEGRE, 2.81 + x / 77976.7026)
    e = (FOND_BAS[1], -FOND_BAS[0])
    pyl = (-5461.8313 - FOND_BAS[0] * 712.0 + 1.8 * e[0], A[1] - FOND_BAS[1] * 712.7 + 1.8 * e[1])       # pieds au LiDAR
    for cle, (x, z), ouvre in (("aval", GARES["aval"]["nez"], '['), ("amont", GARES["amont"]["nez"], '['), ("pylones_geo", pyl, '[[')):
        deb = texte.index('"%s": {' % CLE, G._valeur(texte, "lignes_ajoutees")[0])
        k = texte.index('"%s": ' % cle, deb)
        j = k + len(cle) + 4
        _, fin = json.JSONDecoder().raw_decode(texte, j)
        texte = texte[:j] + ouvre + geo(x, z) + "]" * len(ouvre) + texte[fin:]
    deb = texte.index('"%s":' % CLE, G._valeur(texte, "cables")[0]) + len(CLE) + 4
    d, fin = json.JSONDecoder().raw_decode(texte, deb)
    d.update(arche_accueil=False, gare_batie="les_deux", quai_bati="les_deux", quai_aval=GARES["aval"]["y"], quai_amont=GARES["amont"]["y"])
    texte = texte[:deb] + "{\n" + ",\n".join("   %s: %s" % (json.dumps(c), json.dumps(v, ensure_ascii=False)) for c, v in d.items()) + "\n  }" + texte[fin:]
    json.loads(texte)
    G.COMPLEMENT.write_text(texte, encoding="utf-8")


def main() -> None:
    regler()
    neufs = [gare_aval(), gare_amont()]
    for e in neufs:
        G.separer(e["pieces"])
    G.ecrire(neufs, "charlannes_", MATIERES, "ch_")
    for e in neufs:
        print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
