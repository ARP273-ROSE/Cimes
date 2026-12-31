#!/usr/bin/env python3
"""Gares des télécabines monocâbles à va-et-vient de Paradiski, d'après photos (hors dépôt), orthophotographie et LiDAR HD de l'IGN.

FICHE. Un seul câble, porteur et tracteur ; deux trains de cabines à pinces serrées, un par voie, qui font la navette : ils
s'arrêtent à quai AVANT la roue et repartent en arrière. Ni lanceur, ni pneus, ni contour, ni rail : la roue tourne seule.
- Télébuffette (Leitner, 2008) : 2 trains de 2 Diamond de 10 places, 6 m/s, voie 5,30 m, câble de 46 mm ; en bas retour et tension
  hydraulique (roue à rayons à l'air libre, poste de conduite en bois dessous), en haut motrice (salle grise à bande orange sur la
  roue cerclée de blanc).
MESURÉ (orthophotographie à 0,20 m, relief LiDAR) : axe et diamètre des roues, contour et niveau des quais, bout des charpentes,
pylônes. ESTIMÉ : épaisseurs, hauteurs des salles, serrurerie, couleurs relevées à l'œil.

Usage : python3 gares_monocables.py — remplace les seuls édifices et réglages de ces lignes, et les matières « mv_* » et « sy_* ».
"""
import json
import math
from pathlib import Path

import gares_la_grave as V                      # (cloison, baie, lisse, plan : mêmes outils)
import gares_sancy as G

G.COMPLEMENT = Path(__file__).resolve().parent.parent / "les-arcs-la-plagne.json"
SOLS = Path(G.SOL_SOMMET).parent
LAT0, LON0 = 45.535, 6.745
MATIERES = {
    "mv_neige": G.MATIERES["sy_neige"], "sy_lampe": G.MATIERES["sy_lampe"], "sy_blanc": G.MATIERES["sy_blanc"], "sy_noir": G.MATIERES["sy_noir"], "mv_beton": {"c": [0.52, 0.51, 0.48], "rug": 0.95, "crepi": 1.2},
    "mv_acier": {"c": [0.50, 0.53, 0.55], "rug": 0.5, "metal": 0.5}, "mv_acier_sombre": {"c": [0.30, 0.32, 0.34], "rug": 0.55, "metal": 0.4},
    "mv_grille": {"c": [0.10, 0.10, 0.11], "rug": 0.85, "metal": 0.2, "lames": 0.06}, "mv_jaune": {"c": [0.88, 0.70, 0.08], "rug": 0.6},
    "mv_bois": {"c": [0.50, 0.25, 0.10], "rug": 0.8, "lames": 0.14, "couche": True}, "mv_bois_clair": {"c": [0.66, 0.42, 0.20], "rug": 0.8, "lames": 0.15},
    "mv_vitre": {"c": [0.07, 0.09, 0.11, 0.6], "rug": 0.1, "metal": 0.3}, "mv_blanc": {"c": [0.88, 0.89, 0.89], "rug": 0.5, "metal": 0.1},
    "mv_gris": {"c": [0.27, 0.30, 0.33], "rug": 0.45, "metal": 0.2}, "mv_orange": {"c": [0.86, 0.45, 0.06], "rug": 0.5, "metal": 0.1},
    "mv_planches": {"c": [0.47, 0.30, 0.17], "rug": 0.9, "lames": 0.18}, "mv_lambris": {"c": [0.62, 0.37, 0.17], "rug": 0.6, "lames": 0.10, "couche": True},
    "mv_lauze": {"c": [0.36, 0.36, 0.36], "rug": 0.95, "crepi": 1.5}, "mv_pilier": {"c": [0.74, 0.74, 0.72], "rug": 0.9, "crepi": 0.6},
    "mv_tole": {"c": [0.82, 0.84, 0.86], "rug": 0.4, "metal": 0.3, "lames": 0.35, "couche": True}, "mv_creme": {"c": [0.80, 0.72, 0.54], "rug": 0.95, "crepi": 1.0},
    "mv_ardoise": {"c": [0.16, 0.20, 0.26], "rug": 0.6, "metal": 0.2}, "mv_dalle": {"c": [0.47, 0.46, 0.43], "rug": 0.95, "crepi": 1.6},
    "mv_bleu": {"c": [0.05, 0.22, 0.55], "rug": 0.5, "metal": 0.2}, "mv_rouge": {"c": [0.75, 0.07, 0.07], "rug": 0.6}, "mv_toit": {"c": [0.23, 0.22, 0.21], "rug": 0.8},
}


def jeu(la, lo):
    return (lo - LON0) * 111320.0 * math.cos(math.radians(LAT0)), -(la - LAT0) * 111320.0


def bouts(aval, amont, avance, recul):
    """Nez des deux gares (repère du jeu) et direction du fond de chacune ; avance, recul : du bout de la carte au nez."""
    a, b = jeu(*aval), jeu(*amont)
    lg = math.hypot(b[0] - a[0], b[1] - a[1])
    u = ((b[0] - a[0]) / lg, (b[1] - a[1]) / lg)
    return ((a[0] + u[0] * avance, a[1] + u[1] * avance), (-u[0], -u[1])), ((b[0] - u[0] * recul, b[1] - u[1] * recul), u)


def sol(p, nom, y, regle):
    """Terrain au mètre (LiDAR), retouché par regle(x, z, h) sous la gare, bord fondu dans le relief de la station."""
    d = json.loads((SOLS / (nom + "_sol.json")).read_text(encoding="utf-8"))
    nx, nz, x0, z0 = d["nx"], d["nz"], d["x0"], d["z0"]
    hs = [round(regle(x0 + i, z0 + j, d["h"][j * nx + i]) + 60.0, 2) for j in range(nz) for i in range(nx)]
    p.append(dict(f="relief", c=G.r2([x0 + (nx - 1) / 2, -60.0, z0 + (nz - 1) / 2]), pas=1.0, n=[nx, nz], h=hs, m="mv_neige", m_plat="mv_neige",
                  fondu=5.0, percer=G.r2([x0, x0 + nx - 1, z0, z0 + nz - 1]), solide=True))


def deck(p, x0, x1, z0, z1, m="mv_grille", e=0.16):
    p.mur(x0, x1, z0, z1, -e, 0.0, m)


def palissade(p, a, b, y=0.0, h=1.05, m="mv_bois"):
    """Garde-corps de planches ajourées entre deux lisses (photos), et sa paroi pour le marcheur."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    cap = round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 2)
    n = max(2, int(lon / 0.21))
    for k in range(n):
        u = (k + 0.5) / n
        p.boite([a[0] + (b[0] - a[0]) * u, y + 0.08, a[1] + (b[1] - a[1]) * u], [0.15, h - 0.16, 0.035], m, cap=cap)
    p.boite([(a[0] + b[0]) / 2, y + h - 0.10, (a[1] + b[1]) / 2], [lon, 0.05, 0.12], "mv_blanc", cap=cap)
    p.barre([a[0], y + 0.10, a[1]], [b[0], y + 0.10, b[1]], 0.03, "mv_acier")
    p.boite([(a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2], [lon, 1.35, 0.08], m, solide=True, vu=False, cap=cap)


def bord(p, x, z0, z1):
    """Nez de quai : bande noire et jaune le long des cabines."""
    n = int((z1 - z0) / 0.3)
    for k in range(0, n, 2):
        p.mur(x - 0.05, x + 0.05, z0 + k * 0.3, z0 + k * 0.3 + 0.3, 0.0, 0.012, "mv_jaune", solide=False)


def charpente(p, h, voie, z1, z_pilier, sol_y, larg=1.5, prof=2.6, passerelle=True):
    """Pilier de béton entre les voies et poutres d'acier qu'il porte : consoles en V, trains de galets et guides de chaque voie."""
    x = voie / 2
    p.boite([0, sol_y, z_pilier], [larg, h - 1.55 - sol_y, prof], "mv_beton", solide=True)
    p.boite([0, h - 1.55, z_pilier], [larg + 0.6, 0.75, prof + 0.5], "mv_beton", solide=True)
    for sx in (-1, 1):
        p.boite([sx * 0.95, h + 0.12, z1 / 2 - 0.2], [0.26, 0.42, z1 + 0.6], "mv_acier")
        for z in (z_pilier - prof * 0.45, z_pilier + prof * 0.45):
            p.barre([sx * 0.75, h - 0.85, z], [sx * 1.0, h + 0.2, z], 0.13, "mv_acier")
        for z in (0.9, z1 - 2.6):                                      # trains de quatre galets sous le câble
            p.boite([sx * (x - 0.62), h + 0.15, z], [0.9, 0.16, 0.2], "mv_acier")
            p.boite([sx * (x - 0.30), h - 0.32, z], [0.07, 0.22, 1.7], "mv_acier")
            for k in range(4):
                p.barre([sx * (x - 0.26), h - 0.23, z - 0.63 + 0.42 * k], [sx * (x + 0.05), h - 0.23, z - 0.63 + 0.42 * k], 0.19, "mv_acier_sombre")
            q = [(z - 0.95 + 1.9 * i / 8, h + 0.15 + 0.85 * math.sin(math.pi * i / 8)) for i in range(9)]    # arceau de garde
            for (za, ya), (zb, yb) in zip(q, q[1:]):
                p.barre([sx * (x - 0.45), ya, za], [sx * (x - 0.45), yb, zb], 0.045, "mv_acier")
    for z in (0.0, z_pilier, z1 - 0.4):
        p.boite([0, h + 0.14, z], [2.0, 0.30, 0.24], "mv_acier")
    if passerelle:
        p.boite([0, h + 0.56, z1 * 0.42], [1.7, 0.05, z1 * 0.8], "mv_acier_sombre")
        for sx in (-1, 1):
            V.lisse(p, (sx * 0.85, z1 * 0.02), (sx * 0.85, z1 * 0.82), h + 0.6, "mv_acier")


def echelle(p, x, z, y0, y1, m="mv_acier"):
    for d in (-0.2, 0.2):
        p.barre([x + d, y0, z], [x + d, y1 + 0.9, z + 0.25], 0.025, m)
    for k in range(int((y1 - y0) / 0.3)):
        u = 0.3 * k / (y1 + 0.9 - y0)
        p.barre([x - 0.2, y0 + 0.2 + 0.3 * k, z + 0.25 * u], [x + 0.2, y0 + 0.2 + 0.3 * k, z + 0.25 * u], 0.014, m)


def portillon(p, x, z, axe):
    """Borne et bras d'un passage : lecteur jaune et gris, bras d'acier."""
    p.boite([x, 0.0, z], [0.22, 1.0, 0.42] if axe == "x" else [0.42, 1.0, 0.22], "mv_acier_sombre", solide=True)
    p.boite([x, 1.0, z], [0.26, 0.16, 0.46] if axe == "x" else [0.46, 0.16, 0.26], "mv_jaune")


# --- Télébuffette -----------------------------------------------------------------------------------------------------

BUF = "3s_telebuffette"
H_DIAMOND = 4.65                                  # câble au-dessus du quai (suspente Diamond du jeu)
BUF_AVAL, BUF_AMONT = bouts((45.554265, 6.7284211), (45.5533717, 6.7317976), 10.0, 5.3)
BUF_REGLES = dict(vehicule="cabine_sigma_diamond", pulse=dict(groupe=2, trains=2, ecart=4.0, arret=5.2, acc=0.4, va_et_vient=True, monocable=True), longueur_gare=10.0, roues_gare=[5.3, 0, 5.3, 0],
                  arche_accueil=False, gare_batie="les_deux", quai_bati="les_deux", quai_aval=1373.45, quai_amont=1436.45)


def buffette_aval():
    p, h = G.P(), H_DIAMOND
    charpente(p, h, 5.3, 10.0, 4.4, -1.3)
    for sx in (-1, 1):                                                 # capots blancs au-dessus des cabines (orthophoto)
        p.boite([sx * 2.9, h + 1.05, 3.7], [1.25, 0.10, 6.0], "mv_blanc")
        for z in (1.2, 3.7, 6.2):
            p.barre([sx * 1.0, h + 0.5, z], [sx * 2.9, h + 1.05, z], 0.04, "mv_acier")
    # centrale hydraulique de la tension : armoire bleue et coffret blanc, sur la passerelle
    p.boite([-0.35, h + 0.6, 1.5], [0.75, 1.45, 1.1], "mv_bleu")
    p.boite([0.45, h + 0.6, 1.4], [0.45, 1.15, 0.7], "mv_blanc")
    p.barre([0, h + 0.35, 5.0], [0, h + 0.35, 8.2], 0.11, "mv_acier_sombre")                    # vérin de tension
    echelle(p, 0.0, -0.75, -1.2, h + 0.5)
    # quais en caillebotis de part et d'autre des cabines, réunis derrière la roue
    for sx in (-1, 1):
        deck(p, sx * 3.80, sx * 7.5, 0.5, 14.6)
        bord(p, sx * 3.88, 0.6, 10.6)
        for z in (1.0, 5.0, 9.0):
            p.boite([sx * 5.6, -1.6, z], [3.4, 1.44, 0.18], "mv_acier_sombre")
        palissade(p, (sx * 4.30, 0.55), (sx * 7.45, 0.55))
    deck(p, -3.80, 3.80, 10.9, 14.6)
    p.boite([0, -1.2, 10.85], [7.6, 1.18, 0.12], "mv_beton", solide=True)
    palissade(p, (7.45, 0.55), (7.45, 14.55))
    palissade(p, (7.45, 14.55), (-7.45, 14.55))
    palissade(p, (-7.45, 0.55), (-7.45, 8.2))
    palissade(p, (-7.45, 12.2), (-7.45, 14.55))
    for sx in (-1, 1):                                                 # derrière les cabines : lisses, le quai se ferme avant la roue
        V.lisse(p, (sx * 1.75, 10.95), (sx * 3.80, 10.95), 0.0, "mv_acier")
    # tapis d'accès, à plat sur la neige, et ses deux passages
    deck(p, -10.4, -7.5, 7.4, 14.6, "mv_grille", 0.10)
    for z in (8.5, 10.2, 11.9):
        portillon(p, -7.1, z, "z")
    # poste de conduite en bois sous la roue : bardage, vitres d'angle, porte blanche, auvent bordé de bois
    x0, x1, z0, z1 = -1.45, 1.45, 11.1, 13.5
    for a, b, c, d in ((x0, x1, z0, z0 + 0.1), (x0, x0 + 0.1, z0, z1), (x1 - 0.1, x1, z0, z1), (x0, x1, z1 - 0.1, z1)):
        p.mur(a, b, c, d, 0.0, 1.05, "mv_bois")
        p.mur(a, b, c, d, 1.05, 2.05, "mv_vitre")
        p.mur(a, b, c, d, 2.05, 2.35, "mv_bois", solide=False)
    for x in (x0, x1):
        for z in (z0, z1):
            p.boite([x, 0.0, z], [0.16, 2.35, 0.16], "mv_bois")
    p.boite([0.6, 0.0, z1 + 0.01], [0.85, 2.05, 0.08], "mv_blanc")
    p.boite([0.6, 1.05, z1 + 0.03], [0.6, 0.8, 0.08], "mv_vitre")
    p.boite([0.0, 2.35, 12.5], [3.6, 0.38, 3.8], "mv_bois_clair")
    p.boite([0.0, 2.73, 12.5], [3.4, 0.04, 3.6], "mv_toit")
    p.boite([-0.6, 0.0, 12.0], [1.1, 0.95, 0.55], "mv_gris")                       # pupitre
    # barrières de la file, plan de la remontée
    for z in (12.6,):
        for sx in (-1, 1):
            V.lisse(p, (sx * 3.9, z), (sx * 5.2, z), 0.0, "mv_acier")
    p.panneau([-7.38, 1.25, 6.4], 0, 1.3, 0.9, ["TÉLÉBUFFETTE", "2 × 10 PLACES"], ht=0.15, encre=[0.80, 0.38, 0.05])
    p.barre([-5.9, 0, 14.3], [-5.9, 3.6, 14.3], 0.05, "mv_acier")                  # mât de la caméra
    p.boite([-5.9, 3.6, 14.15], [0.14, 0.14, 0.40], "mv_blanc")

    def regle(x, z, b):
        if abs(x) < 3.9 and -4.0 < z < 11.0:
            return min(b, -1.25)                                       # passage des cabines
        if abs(x) <= 8.0 and 0.0 <= z < 15.0:
            return min(b, -0.30)
        if -13.0 < x < -7.0 and 6.0 < z < 17.0:
            return min(max(b, -0.16), -0.12)                          # accès de plain-pied
        return b
    sol(p, "telebuffette_aval", 1373.45, regle)
    va = [[-12.5, -0.05, 11.0], [-9.0, 0.0, 11.05], [-6.6, 0.0, 11.05], [-5.6, 0.0, 9.0], [-4.9, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'embarquement, Télébuffette", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'autre quai, Télébuffette", pts=va[:3] + [[-5.6, 0.0, 13.9], [5.6, 0.0, 13.9], [5.6, 0.0, 9.0], [4.9, 0.0, 6.0]]))
    (x, z), f = BUF_AVAL
    return dict(cle="telebuffette_aval", nom="Télébuffette, gare aval", x=round(x, 2), z=round(z, 2), y=1373.45, cap=G.cap_de(f), pieces=p)


def buffette_amont():
    p, h = G.P(), H_DIAMOND
    charpente(p, h, 5.3, 10.0, 3.6, -3.2, larg=1.7, prof=3.4, passerelle=False)
    for sx in (-1, 1):
        p.boite([sx * 2.9, h + 1.05, 4.0], [1.25, 0.10, 6.4], "mv_blanc")
        for z in (1.4, 4.0, 6.6):
            p.barre([sx * 1.0, h + 0.5, z], [sx * 2.9, h + 1.05, z], 0.04, "mv_acier")
    # capot blanc de la roue : bandeau en demi-cercle, puis droit le long de la salle
    tour = [(3.05, 7.4)] + [(3.05 * math.cos(math.pi * k / 16), 10.0 + 3.05 * math.sin(math.pi * k / 16)) for k in range(17)] + [(-3.05, 7.4)]
    p.append(dict(f="prisme", c=[0, round(h + 0.42, 2), 0], h=0.14, pts=[G.r2(q) for q in tour], m="mv_blanc", dessus="mv_neige", solide=False))
    for a, b in zip(tour, tour[1:]):
        lon = math.hypot(b[0] - a[0], b[1] - a[1])
        p.boite([(a[0] + b[0]) / 2, h - 0.12, (a[1] + b[1]) / 2], [lon + 0.03, 0.56, 0.05], "mv_blanc", cap=round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 2))
    # salle de la motrice : bande orange, vitrage sombre à montants, toit bombé
    x1, z0, z1, y0 = 1.25, 3.6, 11.0, h + 0.58
    p.mur(-x1, x1, z0, z1, y0, y0 + 0.62, "mv_orange", solide=False)
    p.append(dict(f="prisme", c=[0, round(y0 + 0.62, 2), 0], h=1.0, pts=[[-x1, z0, 1.0], [x1, z0, 1.0], [x1, z1, 1.0], [-x1, z1, 1.0]], m="mv_gris", dessus="mv_gris", solide=False))
    p.mur(-0.85, 0.85, z0 + 0.1, z1 - 0.1, y0 + 1.60, y0 + 1.80, "mv_gris", solide=False)
    for sx in (-1, 1):
        p.mur(sx * (x1 - 0.01), sx * (x1 + 0.02), z0 + 0.35, z1 - 0.35, y0 + 0.72, y0 + 1.52, "mv_vitre", solide=False)
        for k in range(7):
            p.boite([sx * (x1 + 0.03), y0 + 0.66, z0 + 0.35 + k * 1.115], [0.04, 0.92, 0.07], "mv_gris")
        p.texte([sx * (x1 + 0.03), y0 + 0.14, 6.0], "Télébuffette", 0.0 if sx > 0 else 180.0, 0.36, [0.96, 0.96, 0.94], lumineux=False)
    p.mur(-0.8, 0.8, z1 - 0.01, z1 + 0.02, y0 + 0.72, y0 + 1.5, "mv_gris", solide=False)
    p.texte([0.0, y0 + 0.14, z1 + 0.03], "Télébuffette", 90.0, 0.32, [0.96, 0.96, 0.94], lumineux=False)
    # freins de poulie jaunes sous la roue, plate-forme d'entretien suspendue
    for sx in (-1, 1):
        p.barre([0.0, h - 0.62, 7.6], [sx * 1.9, h - 0.50, 8.4], 0.07, "mv_jaune")
        p.boite([sx * 2.05, h - 0.62, 8.5], [0.35, 0.30, 0.45], "mv_jaune")
    echelle(p, 0.0, 6.1, 0.0, h + 0.2)
    # quais : caillebotis sur poteaux, le devant au-dessus de la pente
    for sx in (-1, 1):
        deck(p, sx * 3.80, sx * 7.4, 0.8, 13.0)
        bord(p, sx * 3.88, 0.9, 10.6)
        for z in (1.2, 5.0, 9.0):
            for x in (4.1, 7.1):
                p.boite([sx * x, -3.4, z], [0.16, 3.26, 0.16], "mv_acier_sombre")
            p.boite([sx * 5.6, -0.36, z], [3.5, 0.20, 0.14], "mv_acier_sombre")
        palissade(p, (sx * 4.30, 0.85), (sx * 7.35, 0.85), m="mv_bois_clair")
        palissade(p, (sx * 7.35, 0.85), (sx * 7.35, 12.95), m="mv_bois_clair")
        palissade(p, (sx * 7.35, 12.95), (sx * 6.4, 12.95), m="mv_bois_clair")
        V.lisse(p, (sx * 1.0, 10.95), (sx * 3.80, 10.95), 0.0, "mv_acier")
        for x in (4.5, 6.3):
            portillon(p, sx * x, 12.7, "x")
    deck(p, -3.80, 3.80, 10.9, 13.0)
    p.boite([0, -1.6, 10.85], [7.6, 1.58, 0.12], "mv_beton", solide=True)
    palissade(p, (-4.2, 12.95), (4.2, 12.95), m="mv_bois_clair")
    p.boite([0.0, 0.0, 11.9], [1.0, 1.35, 0.6], "mv_blanc", solide=True)                 # armoire de commande au pied de la roue
    p.panneau([0.0, 1.45, 12.95], 90, 1.8, 0.9, ["TÉLÉBUFFETTE", "VERS LE BAS DES COCHES"], ht=0.13, encre=[0.80, 0.38, 0.05])

    def regle(x, z, b):
        if abs(x) < 3.9 and z < 10.9:
            return min(b, -1.7)
        if abs(x) <= 8.0 and 0.0 <= z < 13.0:
            return min(b, -0.30)
        if abs(x) <= 9.0 and 13.0 <= z < 18.0:
            return min(max(b, -0.14), 0.02 + (z - 13.0) * 0.06)
        return b
    sol(p, "telebuffette_amont", 1436.45, regle)
    va = [[5.4, 0.05, 16.5], [5.4, 0.0, 12.7], [5.4, 0.0, 9.0], [4.9, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'embarquement du haut, Télébuffette", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'autre quai du haut, Télébuffette", pts=[[-q[0], q[1], q[2]] for q in va]))
    (x, z), f = BUF_AMONT
    return dict(cle="telebuffette_amont", nom="Télébuffette, gare amont", x=round(x, 2), z=round(z, 2), y=1436.45, cap=G.cap_de(f), pieces=p)


# --- réglages ---------------------------------------------------------------------------------------------------------

LIGNES = {
    BUF: dict(reglages=BUF_REGLES, avance=10.0, recul=5.3, voie=5.3, prefixe="telebuffette_", gares=(buffette_aval, buffette_amont)),
}


def poser(texte, groupe, cle, valeur):
    """Pose groupe → cle = valeur dans le texte du complément, sans réécrire le reste (groupe : chemin de clés séparées par « / »)."""
    dec = json.JSONDecoder()
    deb = 0
    for g in groupe.split("/"):
        deb += G._valeur(texte[deb:], g)[0]
    v = G._valeur(texte[deb:], cle)
    js = json.dumps(valeur, ensure_ascii=False)
    if v is None:
        i = deb + 1
        return texte[:i] + "\n   %s: %s," % (json.dumps(cle), js) + texte[i:]
    dec.raw_decode(texte, deb + v[0])
    return texte[:deb + v[0]] + js + texte[deb + v[1]:]


def main() -> None:
    texte = G.COMPLEMENT.read_text(encoding="utf-8")
    d = json.loads(texte)
    for cle, l in LIGNES.items():
        texte = poser(texte, "cables", cle, l["reglages"])
        texte = poser(texte, "lignes", cle, dict(d["lignes"][cle], voie=l["voie"]))
        texte = poser(texte, "gares_decalees/avances_aval", cle, l["avance"])
        texte = poser(texte, "gares_decalees/reculs_amont", cle, l["recul"])
    json.loads(texte)
    G.COMPLEMENT.write_text(texte, encoding="utf-8")
    for cle, l in LIGNES.items():
        neufs = [g() for g in l["gares"]]
        for e in neufs:
            G.separer(e["pieces"])
        G.ecrire(neufs, l["prefixe"], MATIERES, ("mv_", "sy_"))
        for e in neufs:
            print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
