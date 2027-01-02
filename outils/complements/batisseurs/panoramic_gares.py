#!/usr/bin/env python3
"""Machineries des deux gares de la télécabine Panoramic Mont-Blanc (Aiguille du Midi, motrice ; Pointe Helbronner, retour).

D'après les photos du reportage 2451 (référence seulement) : voie étroite, charpente d'acier sur un massif de béton au milieu
de la halle, chemin de roulement porté par des consoles, galets rouges du tracteur, roue à deux étages — gorge du tracteur
en bas, couronne du haut où roulent les chariots —, tambour où le câble porteur fait ses cinq tours d'ancrage. Aiguille du
Midi : acier gris, moteur vertical en cage jaune, arbre et courroie vers le tambour noir au-dessus de la roue. Helbronner
(état de 2017) : acier bleu nuit, tambour d'ancrage vert, roue jaune à couronne dentée, moteur hydraulique de secours, groupe
bleu, cabine de commande vitrée, portes noires au-dessus des baies. Publié : la voie s'élargit jusqu'au Gros Rognon.
ESTIMÉS : toutes les cotes ; voie de 4,0 m (deux baies d'Helbronner, à 3,7 m l'une de l'autre à l'échelle des cabines), arrêt
des trains sur la voie droite après la roue.

Usage : python3 panoramic_gares.py (après helbronner.py, sommet_aiguille_midi.py et acces_aiguille_midi.py).
"""
import json
import math

import gares_sancy as G
from montenvers import COMPLEMENT
from panoramic import AMONT, AVAL, LIGNE, projeter

VOIE, L_GARE, R = 4.0, 24.0, 2.0
AVANCE = 30.0                        # façade d'Helbronner devant le relevé : origine du repère
RENTRE = 7.0                         # m : le câble s'incline DANS la halle (photos : les cabines plongent dès la porte), nez à z = RENTRE. ESTIMÉ
APRES_ROUE = 8.0                     # m, du milieu du demi-tour au milieu du train arrêté
DY, RP = 0.55, 0.025                 # chemin de roulement au-dessus du tracteur, rayon du câble
MATIERES = {"pm_gris": {"c": [0.40, 0.42, 0.44], "rug": 0.45, "metal": 0.35}, "pm_nuit": {"c": [0.055, 0.065, 0.10], "rug": 0.45, "metal": 0.3},
            "pm_vert": {"c": [0.02, 0.24, 0.12], "rug": 0.45, "metal": 0.2}, "pm_jaune": {"c": [0.90, 0.60, 0.03], "rug": 0.4, "metal": 0.15},
            "pm_citron": {"c": [0.72, 0.72, 0.05], "rug": 0.4, "metal": 0.15}, "pm_rouge": {"c": [0.50, 0.03, 0.04], "rug": 0.4, "metal": 0.15},
            "pm_orange": {"c": [0.90, 0.16, 0.03], "rug": 0.5}, "pm_noir": {"c": [0.035, 0.035, 0.04], "rug": 0.75},
            "pm_cable": {"c": [0.16, 0.11, 0.08], "rug": 0.6, "metal": 0.5}, "pm_alu": {"c": [0.66, 0.67, 0.68], "rug": 0.45, "metal": 0.5},
            "pm_bleu": {"c": [0.03, 0.06, 0.42], "rug": 0.45, "metal": 0.15}, "pm_moteur": {"c": [0.10, 0.42, 0.13], "rug": 0.5, "metal": 0.15},
            "pm_massif": {"c": [0.40, 0.39, 0.36], "rug": 0.95, "crepi": 1.0}, "pm_beton": {"c": [0.50, 0.49, 0.47], "rug": 0.95, "crepi": 1.4},
            "pm_bardage": {"c": [0.27, 0.095, 0.06], "rug": 0.75, "metal": 0.2, "lames": 0.5}, "pm_blanc": {"c": [0.78, 0.78, 0.75], "rug": 0.8},
            "pm_vitre": {"c": [0.20, 0.26, 0.28, 0.35], "rug": 0.1, "metal": 0.2}, "pm_lampe": {"c": [1.0, 0.97, 0.88], "rug": 0.4, "emission": 1.8},
            "pm_ecran": {"c": [0.35, 0.60, 0.85], "rug": 0.3, "emission": 0.6}}

_a, _b = projeter(*AVAL), projeter(*AMONT)


def unite(a, b):
    n = math.dist(a, b)
    return ((b[0] - a[0]) / n, (b[1] - a[1]) / n)


class Machine:
    """Repère : x en travers, y depuis le quai, z depuis le nez vers le fond de la halle (roue à z = 24)."""

    def __init__(self, h, acier, ancrage, roue, galet, console):
        self.h, self.a, self.an, self.r, self.g, self.c, self.p = h, acier, ancrage, roue, galet, console, G.P()

    def fer(self, a, b, t, m=None):
        self.p.append(dict(f="barre", c=G.r2(a), b=G.r2(b), r=0.05, t=list(t), m=m or self.a))

    def tourne(self, c, axe, r, l, m, style, rc, rapport):
        self.p.append(dict(f="poulie", c=[round(v, 3) for v in c], axe=axe, r=round(r, 3), r_cable=rc, rapport=rapport, l=l, style=style, m=m, ligne=LIGNE))

    def anneau(self, y, z, r, h, e, m, n=24):
        for k in range(n):
            a = 2 * math.pi * (k + 0.5) / n
            self.p.boite([r * math.cos(a), y, z + r * math.sin(a)], [e, h, 2 * r * math.tan(math.pi / n) + 0.02], m, cap=round(math.degrees(a), 2))

    def massif(self, m, z0=1.4, z1=24.6):
        self.p.mur(-0.95, 0.95, z0, z1, -0.3, 0.22, m)
        self.p.cyl([0, -0.3, z1], 0.95, 0.52, m, solide=True)
        self.p.boite([0, 0.22, (z0 + z1) / 2], [1.6, 2.0, z1 - z0], m, solide=True, vu=False)      # on ne traverse pas la charpente
        for s in (-1, 1):
            self.fer([s * 0.97, 0.10, z0], [s * 0.97, 0.10, z1], [0.05, 0.26])

    def charpente(self, zs):
        h = self.h
        for k, z in enumerate(zs):
            for s in (-1, 1):
                self.fer([s * 0.72, 0.22, z], [s * 0.72, h + 0.2, z], [0.10, 0.28])               # caisson : deux fers et leurs barrettes
                self.fer([s * 0.50, 0.22, z], [s * 0.50, h + 0.2, z], [0.10, 0.28])
                for y in (0.9, 1.9, 2.9):
                    self.p.boite([s * 0.61, y, z], [0.26, 0.26, 0.31], self.a)
                self.p.boite([s * 0.61, 0.22, z], [0.46, 0.05, 0.50], self.a)
                self.fer([s * 0.45, h + 0.24, z], [s * 1.90, h + 0.24, z], [0.16, 0.20])          # console du chemin de roulement
                self.fer([s * 0.75, h - 0.55, z], [s * 1.45, h + 0.14, z], [0.10, 0.10])
                self.p.boite([s * 1.97, h + 0.32, z], [0.16, 0.05, 0.34], self.c)
            self.fer([-0.6, h - 0.30, z], [0.6, h - 0.30, z], [0.20, 0.24])
            if k + 1 < len(zs):
                w = zs[k + 1]
                for s in (-1, 1):
                    self.fer([s * 0.61, h - 0.05, z], [s * 0.61, h - 0.05, w], [0.22, 0.30])
                    if k % 2 == 0:
                        self.fer([s * 0.61, 0.35, z + 0.2], [s * 0.61, h - 0.35, w - 0.2], [0.10, 0.18])
                        self.fer([s * 0.57, h - 0.35, z + 0.2], [s * 0.57, 0.35, w - 0.2], [0.08, 0.14])
                        self.p.boite([s * 0.61, h / 2 - 0.2, (z + w) / 2], [0.14, 0.42, 0.42], self.a)

    def chemin(self, orange=None, z0=-0.3):
        """Poutre du chemin de roulement, à l'aplomb de la voie, et galets du tracteur par paires sur leurs balanciers."""
        h, x = self.h, VOIE / 2
        ax = h - RP - 0.23
        for s in (-1, 1):
            self.fer([s * x, h + 0.42, z0], [s * x, h + 0.42, 23.9], [0.10, 0.14], self.c)
            self.fer([s * (x - 0.06), h + 0.34, z0], [s * (x - 0.06), h + 0.34, 23.9], [0.16, 0.03], self.c)
            for k in range(8):
                z = 1.3 + 2.65 * k
                if z - 0.6 < z0:
                    continue
                for dz in (-0.36, 0.36):
                    self.tourne([s * x, ax, z + dz], [1, 0, 0], 0.23, 0.10, self.g, "trous", 0.23, float(s))
                self.fer([s * (x - 0.13), ax, z - 0.48], [s * (x - 0.13), ax, z + 0.48], [0.03, 0.16], "pm_alu")
                self.fer([s * 0.72, ax + 0.02, z], [s * (x - 0.13), ax + 0.02, z], [0.10, 0.10])
        if orange:
            self.fer([x - 0.16, h + 0.62, orange[0]], [x - 0.16, h + 0.62, orange[1]], [0.05, 0.10], "pm_orange")

    def roue(self, bande, dessous):
        h, z = self.h, L_GARE
        self.tourne([0, h, z], [0, 1, 0], R - RP - 0.01, 0.12, self.r, dessous, R, -1.0)
        self.tourne([0, h - 0.15, z], [0, 1, 0], R - 0.05, 0.13, bande, "trous", R, -1.0)
        self.tourne([0, h + 0.24, z], [0, 1, 0], R - 0.42, 0.36, self.r, "nervures", R, -1.0)
        self.tourne([0, h + DY - 0.085, z], [0, 1, 0], R + 0.05, 0.09, self.r, "fenetres", R, -1.0)
        self.p.cyl([0, h - 0.95, z], 0.26, 0.72, self.a)                                       # palier
        self.p.cyl([0, h - 1.05, z], 0.55, 0.12, self.a)
        for a in (-1, 1):
            for b in (-1, 1):
                self.fer([a * 0.78, 0.22, z + b * 0.75], [a * 0.34, h - 1.0, z + b * 0.34], [0.20, 0.20])
                self.p.boite([a * 0.78, 0.22, z + b * 0.72], [0.34, 0.05, 0.34], self.a)
        for a in (-1, 1):
            self.fer([a * 0.62, 1.5, z - 0.58], [a * 0.62, 1.5, z + 0.58], [0.10, 0.14])
            self.fer([-0.62, 1.5, z + a * 0.58], [0.62, 1.5, z + a * 0.58], [0.10, 0.14])
            self.fer([a * 0.61, h - 0.5, z - 2.2], [a * 0.30, h - 0.7, z - 0.2], [0.18, 0.24])

    def tambour(self, z):
        """Ancrage du porteur : cinq tours sur un tambour couché, au-dessus du passage des chariots."""
        p, y, r = self.p, self.h + 1.28, 1.62
        p.cyl([0, y, z], r - 0.10, 0.62, self.an)
        for k in range(5):
            p.cyl([0, y + 0.10 + 0.085 * k, z], r, 0.07, "pm_cable")
        for dy in (-0.03, 0.60):
            self.anneau(y + dy, z, r - 0.02, 0.05, 0.16, self.an)
        for k in range(6):
            a = math.pi * k / 6
            self.fer([-1.5 * math.cos(a), y - 0.05, z - 1.5 * math.sin(a)], [1.5 * math.cos(a), y - 0.05, z + 1.5 * math.sin(a)], [0.10, 0.14], self.an)
        for s in (-1, 1):
            for b in (-1, 1):
                self.fer([s * 0.80, 0.22, z + b * 1.25], [s * 0.72, y - 0.12, z + b * 0.55], [0.22, 0.26], self.an)
                self.p.boite([s * 0.80, 0.22, z + b * 1.25], [0.4, 0.06, 0.5], self.an)
            self.fer([s * 0.76, 1.9, z - 0.95], [s * 0.76, 1.9, z + 0.95], [0.14, 0.18], self.an)
            self.fer([s * 0.77, 0.4, z - 1.15], [s * 0.74, 3.4, z + 0.68], [0.09, 0.14], self.an)
            p.barre([s * 1.88, self.h + DY, 0.1], [s * (r - 0.02), y + 0.15, z], 0.025, "pm_cable")

    def cage(self, z, m):
        """Moteur vertical, sa cage grillagée et l'arbre qui monte à la poulie de courroie."""
        p, d, h = self.p, 0.62, 1.85
        p.cyl([0, 0.45, z], 0.36, 0.95, "pm_moteur")
        for k in range(10):
            a = 2 * math.pi * k / 10
            p.boite([0.37 * math.cos(a), 0.5, z + 0.37 * math.sin(a)], [0.08, 0.8, 0.03], "pm_moteur", cap=round(math.degrees(a), 1))
        p.cyl([0, 0.22, z], 0.5, 0.23, self.a)
        p.cyl([0, 1.40, z], 0.22, 0.25, "pm_moteur")
        for s in (-1, 1):
            for k in range(8):
                v = -d + 2 * d * k / 7
                e = 0.022 if k in (0, 7) else 0.007
                p.barre([s * d, 0.24, z + v], [s * d, h, z + v], e, m)
                p.barre([v, 0.24, z + s * d], [v, h, z + s * d], e, m)
            for k in range(9):
                y = 0.26 + (h - 0.26) * k / 8
                e = 0.022 if k in (0, 8) else 0.007
                p.barre([s * d, y, z - d], [s * d, y, z + d], e, m)
                p.barre([-d, y, z + s * d], [d, y, z + s * d], e, m)


def quai(p, ecl, y):
    for x, z in ecl:
        p.boite([x, y, z], [0.24, 0.08, 1.5], "pm_lampe")


def midi(h):
    m = Machine(h, "pm_gris", "pm_gris", "pm_jaune", "pm_rouge", "pm_gris")
    p = m.p
    m.massif("pm_massif")
    m.charpente([1.9, 7.4, 10.4, 13.4, 16.0, 19.0, 21.6])
    m.chemin((14.5, 20.5), RENTRE - 0.3)
    m.roue("pm_noir", "trous")
    m.tambour(4.6)
    m.cage(17.5, "pm_jaune")
    # arbre, poulie et courroie ; tambour noir à rayons jaunes au-dessus de la roue, couronne des diabolos entre les deux
    y = h + 1.15
    p.barre([0, 1.6, 17.5], [0, y + 0.75, 17.5], 0.09, "pm_jaune")
    m.tourne([0, y + 0.32, 17.5], [0, 1, 0], 0.42, 0.60, "pm_noir", "trous", 0.42, -3.0)
    m.tourne([0, y + 0.32, L_GARE], [0, 1, 0], 1.36, 0.16, "pm_jaune", "roue", R, -1.0)
    m.anneau(y, L_GARE, 1.42, 0.66, 0.05, "pm_noir", 28)
    for s in (-1, 1):
        m.fer([s * 0.43, y + 0.33, 17.5], [s * 1.43, y + 0.33, L_GARE - 0.2], [0.02, 0.56], "pm_noir")
    m.anneau(h + 0.74, L_GARE, 1.26, 0.05, 0.34, "pm_gris")
    for k in range(12):
        a = 2 * math.pi * k / 12
        c = [1.26 * math.cos(a), h + 0.79, L_GARE + 1.26 * math.sin(a)]
        p.cyl(c, 0.14, 0.04, "pm_rouge")
        p.cyl([c[0], c[1] + 0.04, c[2]], 0.09, 0.14, "pm_rouge")
        p.cyl([c[0], c[1] + 0.18, c[2]], 0.14, 0.04, "pm_rouge")
    p.barre([0, h + 0.4, L_GARE], [0, h + 2.3, L_GARE], 0.10, "pm_gris")
    # portique du haut : arbre de la roue et de la courroie tenus sous le plafond, pinces de frein
    for s in (-1, 1):
        m.fer([s * 0.61, h + 0.1, 19.0], [s * 0.61, h + 2.35, 19.0], [0.20, 0.24])
        m.fer([s * 0.61, h + 2.35, 17.0], [s * 0.61, h + 2.35, 25.6], [0.18, 0.26])
        m.fer([s * 0.61, h + 0.3, 21.6], [s * 0.61, h + 2.3, 19.2], [0.10, 0.14])
        p.boite([s * 1.35, h + 0.95, 21.9], [0.5, 0.36, 0.5], "pm_alu", cap=s * 35.0)
        p.cyl([s * 1.05, h + 1.3, 21.5], 0.11, 0.62, "pm_moteur")
    for z in (17.5, 19.0, 24.0, 25.5):
        m.fer([-0.8, h + 2.35, z], [0.8, h + 2.35, z], [0.18, 0.22])
    # armoire grise et son caillebotis, groupe hydraulique vert, compresseur, tableau
    p.mur(-0.80, 0.80, 8.0, 11.0, 0.22, 1.42, "pm_gris")
    p.boite([0, 1.42, 9.5], [1.55, 0.04, 2.9], "pm_noir")
    for s in (-1, 1):
        for z in (8.25, 9.45, 9.55, 10.75):
            p.boite([s * 0.81, 0.75, z], [0.05, 0.05, 0.14], "pm_alu")
    p.boite([0, 0.22, 20.2], [0.9, 0.5, 0.7], "pm_bleu")
    p.cyl([0.15, 0.72, 20.2], 0.20, 0.55, "pm_moteur")
    p.cyl([-0.25, 0.72, 20.3], 0.09, 0.85, "pm_moteur")
    p.barre([-0.5, 0.6, 14.6], [0.5, 0.6, 14.6], 0.24, "pm_gris")
    p.boite([0, 0.84, 14.6], [0.4, 0.28, 0.3], "pm_noir")
    # pupitre de commande bleu, côté embarquement
    for x0, x1, y0, y1, mm in ((-7.1, -5.9, 0.0, 0.82, "pm_bleu"), (-7.15, -5.85, 0.82, 0.88, "pm_alu"), (-7.1, -6.9, 0.88, 1.35, "pm_bleu")):
        p.mur(x0, x1, 5.6, 7.8, y0, y1, mm)
    for k in range(5):
        p.boite([-6.35, 0.88, 5.9 + 0.38 * k], [0.10, 0.03, 0.10], ("pm_rouge", "pm_moteur", "pm_jaune", "pm_noir", "pm_rouge")[k])
    p.boite([-6.88, 0.98, 6.7], [0.03, 0.28, 0.9], "pm_ecran")
    # poteaux de béton et baies hautes de la halle
    for s in (-1, 1):
        for z in (1.2, 5.0, 8.8):
            p.mur(s * 7.20, s * 7.50, z - 0.35, z + 0.35, 0.0, 8.0, "pm_beton")
    for z in (12.2, 22.0, 30.2):
        p.boite([0, 7.55, z], [15.0, 0.42, 0.34], "pm_beton")
    p.mur(-7.45, 7.45, 12.5, 31.0, 7.97, 8.02, "pm_beton", solide=False)                        # sous-face de la dalle
    # garde-corps au bord des deux fosses, où les cabines descendent déjà (fosse)
    for s in (-1, 1):
        for y in (0.55, 1.05):
            p.barre([s * 3.72, y, -0.7], [s * 3.72, y, RENTRE + 0.5], 0.025, "pm_gris")
        for k in range(6):
            z = -0.7 + k * (RENTRE + 1.2) / 5
            p.barre([s * 3.72, 0.0, z], [s * 3.72, 1.05, z], 0.03, "pm_gris")
        p.boite([s * 3.72, 0.0, (RENTRE - 0.2) / 2], [0.08, 1.1, RENTRE + 1.2], "pm_gris", solide=True, vu=False)
    quai(p, [(x, z) for x in (-4.6, 4.6) for z in (4.0, 14.5, 23.5)], 7.3)
    return p


def helbronner(h, cote):
    m = Machine(h, "pm_nuit", "pm_vert", "pm_citron", "pm_noir", "pm_nuit")
    p = m.p
    m.massif("pm_massif")
    m.charpente([8.6, 11.6, 14.6, 17.6, 21.4])
    m.chemin()
    for s in (-1, 1):                                                                         # consoles du premier tronçon sur l'ancrage vert
        for z in (1.6, 6.6):
            m.fer([s * 0.7, h + 0.24, z], [s * 1.90, h + 0.24, z], [0.16, 0.20], "pm_vert")
        m.fer([s * 0.72, h + 0.2, 1.4], [s * 0.72, h + 0.2, 8.6], [0.22, 0.30], "pm_vert")
        m.fer([s * 0.72, 0.22, 1.6], [s * 0.72, h + 0.2, 1.6], [0.24, 0.26], "pm_vert")
    m.roue("pm_noir", "fenetres")
    m.tambour(4.2)
    # couronne dentée sous la roue, moteur hydraulique et son pignon
    for k in range(40):
        a = 2 * math.pi * k / 40
        p.boite([1.10 * math.cos(a), h - 0.30, L_GARE + 1.10 * math.sin(a)], [0.10, 0.08, 0.08], "pm_noir", cap=round(math.degrees(a), 1))
    m.anneau(h - 0.30, L_GARE, 1.20, 0.08, 0.12, "pm_noir")
    for s in (-1, 1):
        p.cyl([s * 0.66, h - 0.86, L_GARE - 0.55], 0.20, 0.46, "pm_orange" if s > 0 else "pm_jaune")
        p.cyl([s * 0.66, h - 0.42, L_GARE - 0.55], 0.15, 0.13, "pm_alu")
        p.barre([s * 0.66, h - 0.86, L_GARE - 0.6], [s * 0.66, 1.3, 20.9], 0.02, "pm_orange" if s > 0 else "pm_noir")
    # groupe hydraulique bleu et sa bâche, second groupe (moteur thermique), vérins jaunes
    p.boite([0, 0.22, 22.4], [1.1, 0.14, 0.8], "pm_bleu")
    p.boite([0, 0.55, 22.4], [0.9, 0.55, 0.6], "pm_bleu")
    p.cyl([0.2, 1.10, 22.4], 0.15, 0.45, "pm_bleu")
    p.boite([-0.2, 1.10, 22.4], [0.3, 0.25, 0.3], "pm_alu")
    p.boite([0, 0.22, 13.0], [1.2, 0.35, 1.7], "pm_bleu")
    p.boite([0, 0.57, 12.7], [0.7, 0.75, 0.9], "pm_noir")
    p.boite([0, 0.57, 13.6], [0.6, 0.8, 0.45], "pm_bleu")
    for s in (-1, 1):
        p.barre([s * 0.40, h - 1.5, 19.6], [s * 0.40, h - 0.7, 19.6], 0.085, "pm_jaune")
        p.barre([s * 0.40, h - 0.7, 19.6], [s * 0.40, h - 0.35, 19.6], 0.045, "pm_alu")
    # galets de garde du porteur, au-dessus de la poutre ; cadre jaune d'entretien au-dessus de la roue
    for s in (-1, 1):
        for z in (15.0, 16.1):
            p.barre([s * 1.50, h + 1.22, z], [s * 1.60, h + 1.22, z], 0.22, "pm_cable")
            p.barre([s * 1.48, h + 1.22, z], [s * 1.62, h + 1.22, z], 0.07, "pm_alu")
        m.fer([s * 1.45, h + 0.98, 14.2], [s * 1.45, h + 0.98, 17.0], [0.10, 0.12])
        m.fer([s * 1.45, h + 0.34, 15.6], [s * 1.45, h + 0.98, 15.6], [0.10, 0.10])
        m.fer([s * 2.35, h + 1.9, 21.5], [s * 2.35, h + 1.9, 26.4], [0.08, 0.14], "pm_citron")
        m.fer([-2.35, h + 1.9, L_GARE + s * 2.4], [2.35, h + 1.9, L_GARE + s * 2.4], [0.08, 0.14], "pm_citron")
        for z in (21.7, 26.2):
            m.fer([s * 2.3, h + 1.9, z], [s * 2.3, 7.95, z], [0.08, 0.08], "pm_vert")
    for s in (-1, 1):                                                                         # lignes jaunes usées, au bord du passage des cabines
        p.boite([s * 3.15, -0.02, 12.0], [0.10, 0.025, 20.0], "pm_jaune")
    # cabine de commande vitrée à montants jaunes près de la baie, pupitre gris, côté embarquement
    x0, x1, z0, z1 = cote * 6.3, cote * 4.35, 3.6, 6.4
    xa, xb = min(x0, x1), max(x0, x1)
    for a, b, c, d in ((xa, xb, z0, z0 + 0.06), (xa, xb, z1 - 0.06, z1), (x1 - 0.03, x1 + 0.03, z0, z1)):
        p.mur(a, b, c, d, 0.0, 0.95, "pm_blanc")
        p.mur(a, b, c, d, 0.95, 2.35, "pm_vitre")
    for x in (xa, xb):
        for z in (z0, (z0 + z1) / 2, z1):
            p.boite([x, 0.0, z], [0.09, 2.45, 0.09], "pm_jaune")
    for y in (0.95, 2.35):
        for z in (z0, z1):
            m.fer([xa, y, z], [xb, y, z], [0.08, 0.08], "pm_jaune")
        m.fer([x1, y, z0], [x1, y, z1], [0.08, 0.08], "pm_jaune")
    p.mur(xa, xb, z0, z1, 2.42, 2.50, "pm_blanc", solide=False)
    xp = x1 + cote * 0.45
    p.boite([xp, 0.0, 5.0], [0.65, 0.85, 2.0], "pm_alu", solide=True)
    for k in range(4):
        p.boite([xp, 0.85, 4.3 + 0.42 * k], [0.34, 0.03, 0.28], ("pm_gris", "pm_ecran", "pm_gris", "pm_noir")[k])
    p.boite([x1 + cote * 1.35, 0.0, 5.0], [0.45, 0.48, 0.45], "pm_rouge")
    quai(p, [(x, z) for x in (-3.9, 3.9) for z in (3.0, 12.5, 22.0)], 7.6)
    return p


def peindre_halle(e, cap, tours):
    """Halle de l'Aiguille : bardage rouillé en haut, béton projeté en bas (photos), au lieu des panneaux clairs."""
    n = 0
    for q in e["pieces"]:
        if q.get("f") == "boite" and q.get("cap") is not None and abs(q["cap"] - cap) < 0.03 and q.get("m") in ("blanc_gris", "pm_beton", "pm_bardage"):
            q["m"] = "pm_bardage" if q["c"][1] >= tours - 0.05 else "pm_beton"
            n += 1
    return n


def fosse(e, cap):
    """Dalle de la halle de l'Aiguille, ouverte sous les deux voies près de la façade : les cabines y descendent déjà."""
    P = e["pieces"]
    k = next((i for i, q in enumerate(P) if q.get("f") == "boite" and q.get("cap") is not None and abs(q["cap"] - cap) < 0.03 and q["t"] == [15.4, 25.96, 32.2]), None)
    if k is None:
        return
    q = P.pop(k)
    a = math.radians(cap)
    z0, z1, zf = -16.1, 16.1, 16.1 - 1.0 - RENTRE - 0.6             # (repère de la dalle : façade en +z)
    for xa, xb, za, zb, h in ((-7.7, 7.7, z0, zf, 25.96), (-7.7, -3.6, zf, z1, 25.96), (3.6, 7.7, zf, z1, 25.96), (-0.95, 0.95, zf, z1, 25.96),
                              (-3.6, -0.95, zf, z1, 23.4), (0.95, 3.6, zf, z1, 23.4)):
        x, z = (xa + xb) / 2, (za + zb) / 2
        c = [round(q["c"][0] + x * math.cos(a) - z * math.sin(a), 3), q["c"][1], round(q["c"][2] + x * math.sin(a) + z * math.cos(a), 3)]
        P.insert(k, {**q, "c": c, "t": [round(xb - xa, 3), h, round(zb - za, 3)]})


def main():
    G.COMPLEMENT = COMPLEMENT
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    cab = d["cables"][LIGNE]
    d.setdefault("lignes", {}).setdefault(LIGNE, {})["voie"] = VOIE
    cab.pop("voie", None)
    cab["largeurs_voie"] = [[0, 6.9], [1, 8.0]]
    cab["machines_baties"] = True
    cab["quai_bati"] = "les_deux"
    cab["pulse"]["apres_roue"] = APRES_ROUE
    cab["longueur_gare"] = L_GARE - RENTRE
    d["gares_decalees"]["avances_aval"][LIGNE] = AVANCE - RENTRE
    d["gares_decalees"]["reculs_amont"][LIGNE] = -RENTRE
    u = unite(_a, _b)
    e = next(q for q in d["edifices"] if q["cle"] == "aiguille_du_midi")
    cap_h = -math.degrees(math.atan2(-u[0], -u[1]))
    n = peindre_halle(e, cap_h, 182.5)
    fosse(e, cap_h)
    for q in next(q for q in d["edifices"] if q["cle"] == "gare_skyway_helbronner")["pieces"]:      # béton gris de la caisse (photos)
        if q.get("m") == "blanc_gris" and q["c"][0] < -38.0:
            q["m"] = "pm_beton"
    nez = (_a[0] + u[0] * AVANCE, _a[1] + u[1] * AVANCE)
    h = H_CABLE
    neufs = [dict(cle="pm_gare_helbronner", nom="Panoramic Mont-Blanc, machinerie de la Pointe Helbronner", x=round(nez[0], 2), z=round(nez[1], 2),
                  y=Y_HELB, cap=G.cap_de((-u[0], -u[1])), pieces=helbronner(h, -1)),
             dict(cle="pm_gare_midi", nom="Panoramic Mont-Blanc, machinerie de l'Aiguille du Midi", x=round(_b[0], 2), z=round(_b[1], 2),
                  y=cab["quai_amont"], cap=G.cap_de(u), pieces=midi(h))]
    for q in neufs:
        G.separer(q["pieces"])
    d["edifices"] = [q for q in d["edifices"] if not q["cle"].startswith("pm_gare_")] + neufs
    d["matieres"] = {k: v for k, v in d["matieres"].items() if not k.startswith("pm_")} | MATIERES
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + FIN, encoding="utf-8")
    print([(q["cle"], len(q["pieces"]), q["x"], q["z"], q["cap"]) for q in neufs], n, "murs repeints")
    # halle d'Helbronner dans ce repère : ce qui reste libre de part et d'autre de la voie
    sk = next(q for q in d["edifices"] if q["cle"] == "gare_skyway_helbronner")
    c = math.radians(sk["cap"])
    for l, w in ((-57.1, -3.0), (-57.1, 17.0), (-32.0, -3.0), (-32.0, 17.0)):
        for s in (1,):
            X, Z = sk["x"] + l * math.cos(c) - s * w * math.sin(c), sk["z"] + l * math.sin(c) + s * w * math.cos(c)
            r = (X - nez[0], Z - nez[1])
            print("halle l %.0f w %.0f → x %.1f z %.1f" % (l, w, r[0] * -u[1] + r[1] * u[0], -(r[0] * u[0] + r[1] * u[1])))


_brut = COMPLEMENT.read_text(encoding="utf-8")
FIN = "\n" if _brut.endswith("\n") else ""
H_CABLE = 3.80                       # tracteur au-dessus du quai (LigneRemontee.H_CABLE_GARE)
Y_HELB = 3462.93

if __name__ == "__main__":
    main()
