#!/usr/bin/env python3
"""Gares des télécabines monocâbles à va-et-vient de Paradiski, d'après photos (hors dépôt), orthophotographie et LiDAR HD de l'IGN.

FICHE. Un seul câble, porteur et tracteur ; deux trains de cabines à pinces serrées, un par voie, qui font la navette : ils
s'arrêtent à quai AVANT la roue et repartent en arrière. Ni lanceur, ni pneus, ni contour, ni rail : la roue tourne seule.
- Cabriolet (Poma, 2003) : 2 trains de 2 cabines de 16 places, 239 m, voie 5,70 m, roues de 4,90 m (aval, retour et tension) et
  4,40 m (amont, motrice). Quai ENTRE les deux voies, portes vers l'intérieur. En bas, tout est dans une grange de planches à deux
  pans ; en haut, longue nacelle blanche à bout vitré sur piliers de béton, dessous lambrissé, poste blanc à côté.
- Télébus (Poma, 1991) : 2 trains de 3 cabines de 12 places liées par des barres, 464 m, 5 m/s, câble de 45 mm. En bas motrice et
  tension dans un bloc de béton crème à toit de tôle blanche, au-dessus des quais ; en haut retour, roue à rayons à l'air libre sur
  un auvent ardoise, guichet dessous. Un quai entre les voies et un de chaque côté. Voie de 5,50 m et roues : ESTIMÉ (orthophoto).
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
        if abs(x) < 6.0 and z <= -4.0:
            return min(b, -1.1)                                        # tranchée relevée sous la sortie des cabines
        if abs(x) <= 8.0 and 0.0 <= z < 15.0:
            return min(b, -0.30)
        if -13.0 < x < -7.0 and 6.0 < z < 17.0:
            return min(max(b, -0.16), -0.12)                          # accès de plain-pied
        if x < -13.0:
            return min(b, 0.15 * (x + 13.0) - 0.14)                   # (rampe douce vers le sol du jeu, plus bas)
        if x > 8.0:
            return min(b, 0.10 + 0.12 * (x - 8.0))                    # (talus : le relief de la station est plus bas, il ferait un piton)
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


# --- Cabriolet --------------------------------------------------------------------------------------------------------

CAB = "tph32_cabriolet"
H = 3.80                                          # câble au-dessus du quai (suspente commune du jeu)
CAB_AVAL, CAB_AMONT = bouts((45.5718007, 6.8285396), (45.5705782, 6.8307266), 13.0, 9.7)
CAB_REGLES = dict(pulse=dict(groupe=2, trains=2, ecart=4.0, arret=5.2, acc=0.4, va_et_vient=True, monocable=True), longueur_gare=14.0, roues_gare=[4.9, 0, 4.4, 0],
                  quai_central=True, arche_accueil=False, gare_batie="les_deux", quai_bati="les_deux", quai_aval=2052.45, quai_amont=2135.55)
QC = 1.15                                         # demi-largeur du quai central


def pan_toit(p, x0, y0, x1, y1, z0, z1, e, m, dessus):
    """Pan de toit droit entre l'égout (x0, y0) et le faîte (x1, y1), de z0 à z1."""
    G.nappe(p, [(x0, z0, y0 + e, y0), (x0, z1, y0 + e, y0), (x1, z1, y1 + e, y1), (x1, z0, y1 + e, y1)], m, dessus)


def soffite(p, z0, z1, bord_x, y, m="mv_lambris"):
    """Dessous lambrissé en trois bandes : la suspente des cabines passe dans les deux fentes."""
    p.mur(-1.95, 1.95, z0, z1, y, y + 0.08, m, solide=False)
    for sx in (-1, 1):
        p.mur(sx * 3.45, sx * bord_x, z0, z1, y, y + 0.08, m, solide=False)
        for x in (1.95, 3.45):
            p.boite([sx * x, y - 0.10, (z0 + z1) / 2], [0.12, 0.30, z1 - z0], "mv_blanc")
        p.boite([sx * 1.1, y - 0.03, (z0 + z1) / 2], [0.14, 0.05, (z1 - z0) * 0.8], "sy_lampe")


def cabriolet_aval():
    p, w, z1 = G.P(), 6.4, 20.4
    y_e, y_f = 6.55, 9.75                                              # égout et faîte (LiDAR : 2 059,2 et 2 062,5 m)

    def haut(x):
        return y_f - abs(x) * (y_f - y_e) / 6.9 - 0.05
    # murs de planches ; le pignon des câbles reste ouvert devant les deux voies
    for sx in (-1, 1):
        # (longs pans, fenêtres carrées à croisillons)
        p.mur(sx * w, sx * (w - 0.18), 0.6, z1, -1.6, 0.0, "mv_beton")
        p.mur(sx * w, sx * (w - 0.18), 0.6, z1, 0.0, haut(w), "mv_planches")
        for z in (4.0, 8.0, 12.0, 16.0):
            for cote in (0, 1):
                x = sx * (w + 0.02 if cote == 0 else w - 0.20)
                p.boite([x, 1.45, z], [0.06, 1.75, 1.35], "mv_bois_clair")
                p.boite([x + (sx if cote == 0 else -sx) * 0.02, 1.55, z], [0.06, 1.55, 1.15], "mv_vitre")
                for dz in (-0.2, 0.2):
                    p.boite([x + (sx if cote == 0 else -sx) * 0.04, 1.55, z + dz], [0.05, 1.55, 0.05], "mv_bois_clair")
                for dy in (0.5, 1.02):
                    p.boite([x + (sx if cote == 0 else -sx) * 0.04, 1.55 + dy, z], [0.05, 0.05, 1.15], "mv_bois_clair")
        for z in (0.7, 6.0, 10.0, 14.0, z1 - 0.1):                     # poteaux ronds de l'ossature
            p.cyl([sx * (w - 0.40), -0.6, z], 0.17, haut(w - 0.4) + 0.6, "mv_bois")
    # pignon de la façade : deux portes ouvertes (sortie à x < 0, entrée à x > 0), trois fenêtres, enseignes
    for x0, x1, y0 in ((-w, -3.7, 0.0), (-2.1, 2.1, 0.0), (3.7, w, 0.0), (-3.7, -2.1, 2.45), (2.1, 3.7, 2.45)):
        p.append(dict(f="prisme", c=[0, y0, 0], h=1.0, m="mv_planches", dessus="mv_planches", solide=True,
                      pts=[G.r2(q) for q in ((x0, z1 - 0.18, haut(x0) - y0), (x1, z1 - 0.18, haut(x1) - y0), (x1, z1, haut(x1) - y0), (x0, z1, haut(x0) - y0))]))
    p.append(dict(f="prisme", c=[0, 7.0, 0], h=1.0, m="mv_planches", dessus="mv_planches", solide=False,
                  pts=[G.r2(q) for q in ((-2.1, z1 - 0.17, haut(2.1) - 7.0), (0, z1 - 0.17, haut(0) - 7.0), (2.1, z1 - 0.17, haut(2.1) - 7.0), (2.1, z1 - 0.01, haut(2.1) - 7.0), (0, z1 - 0.01, haut(0) - 7.0), (-2.1, z1 - 0.01, haut(2.1) - 7.0))]))
    for x, y in ((-2.9, 4.2), (0.0, 4.5), (2.9, 4.2)):
        p.boite([x, y - 0.08, z1 + 0.02], [1.25, 1.56, 0.06], "mv_bois_clair")
        p.boite([x, y, z1 + 0.04], [1.05, 1.40, 0.06], "mv_vitre")
        p.boite([x, y, z1 + 0.06], [0.05, 1.40, 0.05], "mv_bois_clair")
        for dy in (0.45, 0.92):
            p.boite([x, y + dy, z1 + 0.06], [1.05, 0.05, 0.05], "mv_bois_clair")
    p.panneau([0.0, 2.75, z1 + 0.05], 90, 2.6, 0.62, ["CABRIOLET - 37"], ht=0.30, encre=[0.12, 0.14, 0.18])
    p.panneau([2.9, 2.55, z1 + 0.05], 90, 1.9, 0.50, ["ENTRÉE"], ht=0.22, encre=[0.12, 0.14, 0.18])
    p.panneau([-2.9, 2.55, z1 + 0.05], 90, 1.9, 0.50, ["SORTIE"], ht=0.22, encre=[0.12, 0.14, 0.18])
    # pignon des câbles : planches au-dessus des ouvertures, vantaux repliés sur les côtés
    p.append(dict(f="prisme", c=[0, 5.1, 0], h=1.0, m="mv_planches", dessus="mv_planches", solide=False,
                  pts=[G.r2(q) for q in ((-w, 0.6, haut(w) - 5.1), (0, 0.6, haut(0) - 5.1), (w, 0.6, haut(w) - 5.1), (w, 0.78, haut(w) - 5.1), (0, 0.78, haut(0) - 5.1), (-w, 0.78, haut(w) - 5.1))]))
    for sx in (-1, 1):
        p.boite([sx * 5.55, -0.5, 0.5], [1.5, 5.6, 0.12], "mv_bois_clair", solide=True)
        # toit de lauzes sous la neige, débord et chevrons
        pan_toit(p, sx * 7.3, y_e - 0.18, 0.0, y_f, -0.4, z1 + 1.2, 0.26, "mv_bois", "mv_neige")
        for k in range(8):
            z = 0.2 + k * 2.95
            p.barre([sx * 7.25, y_e - 0.28, z], [0.0, y_f - 0.12, z], 0.09, "mv_bois")
    # quai entre les deux voies, réuni au plancher du fond ; piliers de béton de la charpente
    deck(p, -QC, QC, 0.9, 13.5)
    deck(p, -w + 0.2, w - 0.2, 13.5, z1 + 0.05)
    p.boite([0, -1.4, 6.7], [2 * QC - 0.2, 1.26, 11.6], "mv_beton", solide=True)
    for sx in (-1, 1):
        bord(p, sx * (QC - 0.08), 1.0, 13.2)
        p.boite([sx * 3.9, -1.3, 13.55], [4.9, 1.28, 0.14], "mv_beton", solide=True)
        V.lisse(p, (sx * 6.15, 13.70), (sx * (QC + 0.1), 13.70), 0.0, "mv_acier")
        p.boite([sx * 1.62, 0.25, 0.9], [0.30, 1.5, 0.06], "mv_bois")
    V.lisse(p, (-QC, 1.0), (QC, 1.0), 0.0, "mv_acier")
    for z, t in ((2.0, 0.75), (9.0, 0.75), (15.6, 0.95)):
        p.boite([0, 0.0, z], [t, H + 0.35, t], "mv_pilier", solide=True)
    # charpente au-dessus du lambris : poutres, traverses, galets de chaque voie
    soffite(p, 0.9, 11.6, 5.9, 3.52)
    p.mur(-5.9, 5.9, 11.6, z1 - 0.4, 3.52, 3.60, "mv_lambris", solide=False)
    for sx in (-1, 1):
        p.boite([sx * 1.55, H + 0.10, 6.6], [0.28, 0.45, 13.0], "mv_acier")
        for z in (1.9, 7.0):
            p.boite([sx * 2.30, H + 0.20, z], [1.3, 0.16, 0.2], "mv_acier")
            for k in range(4):
                p.barre([sx * 2.56, H - 0.23, z - 0.63 + 0.42 * k], [sx * 2.89, H - 0.23, z - 0.63 + 0.42 * k], 0.19, "mv_acier_sombre")
    # tourniquets orange, plan et consignes sur le pilier, barrière de sortie
    for x in (2.3, 3.1, 3.9):
        p.boite([x, 0.0, 16.6], [0.10, 0.85, 0.10], "mv_acier", solide=True)
        p.boite([x, 0.85, 16.6], [0.24, 0.20, 0.42], "mv_orange")
        p.barre([x, 0.85, 16.6], [x + 0.5, 0.80, 16.6], 0.02, "mv_acier")
    V.lisse(p, (-0.9, 15.9), (-0.9, 19.6), 0.0, "mv_acier")
    p.panneau([0.0, 1.1, 16.10], 90, 0.8, 1.7, ["CABRIOLET", "ARC 1950", "ARC 2000", "5 m/s"], ht=0.11, encre=[0.12, 0.14, 0.18])
    p.panneau([0.0, 1.25, 8.6], 270, 0.7, 0.7, ["NE PAS RESTER", "SUR LE QUAI", "MERCI"], ht=0.07)
    p.lampes([(-4.0, 17.5), (0.0, 18.0), (4.0, 17.5)], 3.44)

    def regle(x, z, b):
        if abs(x) < 7.0 and z < 13.5:
            return min(b, -1.25)
        if abs(x) < 7.4 and z < 21.0:
            return min(b, -0.30)
        if abs(x) < 9.0 and z < 28.0:
            return min(max(b, -0.10), 0.02)
        return b
    sol(p, "cabriolet_aval", 2052.45, regle)
    va = [[2.9, 0.0, 24.0], [2.9, 0.0, 19.4], [1.5, 0.0, 17.8], [0.85, 0.0, 14.2], [0.78, 0.0, 11.0], [0.74, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de l'esplanade à l'embarquement, Cabriolet", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de l'esplanade à l'autre bord du quai, Cabriolet", pts=[[-2.9, 0.0, 24.0], [-2.9, 0.0, 19.4], [-1.5, 0.0, 14.6], [-0.78, 0.0, 11.0], [-0.74, 0.0, 6.0]]))
    (x, z), f = CAB_AVAL
    return dict(cle="cabriolet_aval", nom="Cabriolet, gare aval", x=round(x, 2), z=round(z, 2), y=2052.45, cap=G.cap_de(f), pieces=p)


def cabriolet_amont():
    p, z0, z1 = G.P(), 0.0, 16.8
    # nacelle : profil à huit pans (bas étroit, milieu large), flancs et dessus de tôle blanche, bout vitré
    prof = [(-2.6, 3.60), (-4.6, 4.55), (-4.6, 6.10), (-3.5, 7.25), (3.5, 7.25), (4.6, 6.10), (4.6, 4.55), (2.6, 3.60)]
    for (xa, ya), (xb, yb) in ((prof[1], prof[2]), (prof[2], prof[3]), (prof[3], prof[4]), (prof[4], prof[5]), (prof[5], prof[6])):
        if abs(xa - xb) < 0.01:
            p.mur(xa - 0.05, xa + 0.05, z0, z1, min(ya, yb), max(ya, yb), "mv_tole")
        else:
            G.nappe(p, [(xa, z0, ya + 0.05, ya - 0.05), (xa, z1, ya + 0.05, ya - 0.05), (xb, z1, yb + 0.05, yb - 0.05), (xb, z0, yb + 0.05, yb - 0.05)], "mv_tole", "mv_neige" if abs(xa + xb) < 0.1 else "mv_tole")
    # dessous lambrissé, avec les deux fentes des suspentes
    p.mur(-1.95, 1.95, z0, z1, 3.52, 3.60, "mv_lambris", solide=False)
    for sx in (-1, 1):
        G.nappe(p, [(sx * 3.45, z0, 3.95, 3.87), (sx * 3.45, z1, 3.95, 3.87), (sx * 4.6, z1, 4.58, 4.50), (sx * 4.6, z0, 4.58, 4.50)], "mv_lambris", "mv_lambris")
        p.boite([sx * 1.95, 3.42, 8.4], [0.12, 0.30, z1], "mv_blanc")
        p.boite([sx * 3.45, 3.80, 8.4], [0.12, 0.22, z1], "mv_blanc")
        p.boite([sx * 1.1, 3.49, 8.4], [0.14, 0.05, 13.0], "sy_lampe")
        # deux vitres sombres du bout arrière, une grande baie en petits carreaux au milieu
        p.texte([sx * 4.68, 5.05, 8.4], "Cabriolet", 0.0 if sx > 0 else 180.0, 0.85, [0.08, 0.09, 0.11], lumineux=False)
    for z, dz in ((z1, 0.0), (z0, 0.0)):
        p.append(dict(f="prisme", c=[0, 3.60, 0], h=1.0, m="mv_vitre" if z == z1 else "mv_gris", dessus="mv_gris", solide=False,
                      pts=[G.r2(q) for q in ((-4.55, z - 0.03, 2.5), (-3.45, z - 0.03, 3.6), (3.45, z - 0.03, 3.6), (4.55, z - 0.03, 2.5), (4.55, z + 0.03, 2.5), (3.45, z + 0.03, 3.6), (-3.45, z + 0.03, 3.6), (-4.55, z + 0.03, 2.5))] if z == z1 else
                      [G.r2(q) for q in ((-4.5, z - 0.03, 2.5), (-3.45, z - 0.03, 3.6), (3.45, z - 0.03, 3.6), (4.5, z - 0.03, 2.5), (4.5, z + 0.03, 2.5), (3.45, z + 0.03, 3.6), (-3.45, z + 0.03, 3.6), (-4.5, z + 0.03, 2.5))]))
    for (xa, ya), (xb, yb) in zip(prof, prof[1:] + prof[:1]):                                     # cadre blanc et montants du bout vitré
        p.barre([xa, ya, z1 + 0.04], [xb, yb, z1 + 0.04], 0.13, "mv_blanc")
    for x in (-3.4, -1.3, 0.0, 1.3, 3.4):
        p.boite([x, 3.6, z1 + 0.05], [0.12, 3.62, 0.08], "mv_blanc")
    for y in (4.7, 5.8):
        p.boite([0.0, y, z1 + 0.05], [8.9 if y < 5 else 8.8, 0.10, 0.08], "mv_blanc")
    # piliers : béton clair devant et au milieu, pilier habillé de brun à l'entrée
    p.boite([0, -7.0, 1.6], [1.15, 10.5, 1.3], "mv_pilier", solide=True)
    p.boite([0, -2.0, 8.6], [0.95, 5.5, 0.95], "mv_pilier", solide=True)
    p.boite([0, 0.0, 15.4], [0.95, 3.5, 0.95], "mv_pilier", solide=True)
    p.boite([0, 0.0, 15.90], [0.80, 2.9, 0.06], "mv_bois")
    p.boite([0, 1.0, 15.95], [0.5, 0.7, 0.12], "mv_blanc")
    p.panneau([0.0, 2.35, 15.95], 90, 1.0, 0.75, ["CABRIOLET-37", "ENTRÉE"], ht=0.13, encre=[0.12, 0.14, 0.18])
    for sx in (-1, 1):                                                 # jambes obliques d'acier du nez, au-dessus de la pente (photos)
        p.barre([sx * 0.9, -7.5, 3.4], [sx * 1.7, 3.6, 0.6], 0.22, "mv_acier")
        p.boite([sx * 1.55, H + 0.10, 6.8], [0.28, 0.45, 13.0], "mv_acier")
        for z in (1.9, 7.0):
            for k in range(4):
                p.barre([sx * 2.56, H - 0.23, z - 0.63 + 0.42 * k], [sx * 2.89, H - 0.23, z - 0.63 + 0.42 * k], 0.19, "mv_acier_sombre")
    # quai entre les voies, puis plancher ouvert vers la station
    deck(p, -QC, QC, 0.9, 13.5)
    deck(p, -4.4, 4.4, 13.5, 18.2)
    for z in (4.4, 7.4, 10.4):
        for sx in (-1, 1):
            p.boite([sx * 1.1, -5.0, z], [0.18, 4.84, 0.18], "mv_acier_sombre")
    V.lisse(p, (-QC, 1.0), (QC, 1.0), 0.0, "mv_acier")
    for sx in (-1, 1):
        bord(p, sx * (QC - 0.08), 1.0, 13.2)
        V.lisse(p, (sx * 4.35, 13.70), (sx * (QC + 0.1), 13.70), 0.0, "mv_acier")
        V.lisse(p, (sx * 4.35, 13.70), (sx * 4.35, 16.4), 0.0, "mv_acier")
        p.boite([sx * 2.9, -2.4, 13.55], [2.9, 2.38, 0.14], "mv_beton", solide=True)
    # poste de conduite blanc, vitré, à côté du quai, et l'armoire qui le suit
    x0, x1, za, zb = 5.0, 7.6, 9.6, 12.4
    p.mur(x0, x1, za, zb, -2.2, 0.0, "mv_beton")
    for a, b, c, d in ((x0, x1, za, za + 0.1), (x0, x0 + 0.1, za, zb), (x1 - 0.1, x1, za, zb), (x0, x1, zb - 0.1, zb)):
        p.mur(a, b, c, d, 0.0, 1.0, "mv_blanc")
        p.mur(a, b, c, d, 1.0, 2.15, "mv_vitre")
        p.mur(a, b, c, d, 2.15, 2.45, "mv_blanc", solide=False)
    for x in (x0, x1):
        for z in (za, zb):
            p.boite([x, 0.0, z], [0.14, 2.45, 0.14], "mv_blanc")
    p.boite([(x0 + x1) / 2, 2.45, (za + zb) / 2], [2.9, 0.12, 3.1], "mv_blanc", dessus="mv_neige")
    p.boite([6.3, -0.2, 14.0], [2.5, 2.5, 2.9], "mv_blanc", solide=True)
    # échelle galvanisée du bout, mât des projecteurs, panneau d'information
    for d in (-0.35, 0.35):
        p.barre([3.6 + d, 0.0, 18.9], [2.3 + d, 5.2, z1 + 0.2], 0.05, "mv_acier")
    for k in range(17):
        u = (k + 0.5) / 17
        p.barre([3.6 - 1.3 * u - 0.35, 5.2 * u, 18.9 - 1.9 * u], [3.6 - 1.3 * u + 0.35, 5.2 * u, 18.9 - 1.9 * u], 0.03, "mv_acier")
    p.barre([-0.6, 7.2, z1 - 0.3], [-0.6, 9.4, z1 - 0.3], 0.06, "mv_acier")
    for dx in (-0.45, 0.45):
        p.boite([-0.6 + dx, 9.3, z1 - 0.3], [0.45, 0.35, 0.25], "mv_acier_sombre")
    p.boite([-3.4, 0.0, 19.8], [0.9, 1.5, 0.10], "mv_gris", solide=True)
    p.panneau([-3.4, 0.35, 19.9], 90, 0.8, 1.1, ["CABRIOLET - 37", "ARC 2000", "ARC 1950"], ht=0.10, encre=[0.12, 0.14, 0.18])

    def regle(x, z, b):
        if abs(x) < 4.6 and z < 13.5:
            return min(b, -1.6)
        if abs(x) < 4.8 and z < 18.3:
            return min(b, -0.30)
        if -6.0 < x < 9.0 and 18.3 <= z < 26.0:
            return min(max(b, -0.10), 0.06)
        if 4.6 < x < 8.0 and 9.0 < z < 16.0:
            return min(b, -0.15)
        if z >= 26.0:
            return min(b, -0.13 * (z - 26.0))                         # (rampe douce vers le sol du jeu, plus bas)
        return b
    sol(p, "cabriolet_amont", 2135.55, regle)
    va = [[1.4, 0.0, 21.5], [1.4, 0.0, 17.4], [1.05, 0.0, 14.0], [0.78, 0.0, 11.0], [0.74, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la station à l'embarquement, Cabriolet", pts=[[-q[0], q[1], q[2]] for q in va]))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la station à l'autre bord du quai, Cabriolet", pts=va))
    (x, z), f = CAB_AMONT
    return dict(cle="cabriolet_amont", nom="Cabriolet, gare amont", x=round(x, 2), z=round(z, 2), y=2135.55, cap=G.cap_de(f), pieces=p)


# --- Télébus ----------------------------------------------------------------------------------------------------------

BUS = "3s_telebus"
BUS_AVAL, BUS_AMONT = bouts((45.5073542, 6.6785053), (45.5063018, 6.6840141), 8.0, 16.2)
BUS_REGLES = dict(pulse=dict(groupe=3, trains=2, ecart=4.0, arret=5.2, acc=0.4, va_et_vient=True, monocable=True), longueur_gare=14.0, roues_gare=[5.5, 0, 5.5, 0],
                  arche_accueil=False, gare_batie="les_deux", quai_bati="les_deux", quai_aval=1975.05, quai_amont=2055.75)
BLEU = [0.05, 0.22, 0.50]


def quais_bus(p, z1, dehors_g, dehors_d, m="mv_dalle"):
    """Quai du milieu et quais de chaque côté, bordés de hachures noires et jaunes ; lisses au bout, côté vide."""
    deck(p, -1.15, 1.15, 1.0, z1, m, 0.25)
    p.boite([0, -1.6, (1.2 + z1) / 2], [1.9, 1.35, z1 - 1.4], "mv_beton", solide=True)
    V.lisse(p, (-0.95, 1.05), (0.95, 1.05), 0.0, "mv_acier")
    for sx, d in ((-1, dehors_g), (1, dehors_d)):
        deck(p, sx * 4.32, sx * d, 1.0, z1, m, 0.25)
        p.boite([sx * 4.6, -1.6, (1.2 + z1) / 2], [0.4, 1.35, z1 - 1.4], "mv_beton", solide=True)
        bord(p, sx * 1.07, 1.1, z1 - 0.6)
        bord(p, sx * 4.40, 1.1, z1 - 0.6)
        V.lisse(p, (sx * 4.65, 1.05), (sx * (d - 0.05), 1.05), 0.0, "mv_acier")
        V.lisse(p, (sx * (d - 0.05), 1.05), (sx * (d - 0.05), z1), 0.0, "mv_acier")
        p.boite([sx * 2.75, -1.6, z1 + 0.06], [3.2, 1.58, 0.14], "mv_beton", solide=True)
        V.lisse(p, (sx * 1.2, z1 + 0.15), (sx * 4.3, z1 + 0.15), 0.0, "mv_acier")
        for x in (2.05, 3.45):                                         # guides bas des caisses, dans la fosse
            p.barre([sx * x, -0.55, 0.2], [sx * x, -0.55, z1 - 0.2], 0.05, "mv_acier")


def voies_bus(p, z1, toit, pente):
    """Charpente de galets au-dessus des deux voies et ses deux petits toits."""
    for sx in (-1, 1):
        p.boite([sx * 1.75, H + 0.15, z1 / 2], [0.24, 0.42, z1 + 1.0], "mv_acier")
        for z in (1.7, 4.4, 7.1, 9.8):
            p.boite([sx * 2.30, H + 0.24, z], [1.0, 0.14, 0.18], "mv_acier")
            for k in range(4):
                p.barre([sx * 2.46, H - 0.23, z - 0.63 + 0.42 * k], [sx * 2.79, H - 0.23, z - 0.63 + 0.42 * k], 0.19, "mv_acier_sombre")
        G.nappe(p, [(sx * 1.9, 1.2, H + 1.45, H + 1.37), (sx * 1.9, z1, H + 1.45, H + 1.37), (sx * 3.7, z1, H + 1.45 - pente, H + 1.37 - pente), (sx * 3.7, 1.2, H + 1.45 - pente, H + 1.37 - pente)], toit, toit)
        for z in (1.6, 5.0, 8.4):
            p.barre([sx * 1.75, H + 0.3, z], [sx * 1.95, H + 1.38, z], 0.05, "mv_acier")
            p.barre([sx * 1.75, H + 0.4, z], [sx * 3.5, H + 1.42 - pente, z], 0.04, "mv_acier")
    for k in range(5):
        z = 0.2 + k * 2.4
        p.boite([0, H + 0.22, z], [3.5, 0.20, 0.16], "mv_acier")
        if k < 4:
            p.barre([-1.7, H + 0.32, z], [1.7, H + 0.32, z + 2.4], 0.05, "mv_acier")
    p.boite([0, H + 0.42, 4.4], [1.5, 0.05, 9.0], "mv_acier_sombre")
    for sx in (-1, 1):
        V.lisse(p, (sx * 0.75, 0.0), (sx * 0.75, 8.8), H + 0.45, "mv_acier")


def telebus_aval():
    p, z1 = G.P(), 13.4
    quais_bus(p, z1, 6.3, 6.8)
    voies_bus(p, 13.4, "mv_tole", 0.45)
    # pilier crème à chapiteau devant les quais, poteau de la caméra
    p.boite([0, -2.2, 1.9], [0.75, 5.0, 0.75], "mv_creme", solide=True)
    p.boite([0, 2.8, 1.9], [1.5, 0.75, 0.95], "mv_creme", solide=True)
    for sx in (-1, 1):
        p.barre([sx * 0.5, 3.5, 1.9], [sx * 1.7, H + 0.15, 1.9], 0.10, "mv_acier")
    p.panneau([0.0, 1.55, 2.32], 90, 0.7, 0.5, ["QUAI D'EMBARQUEMENT"], ht=0.05)
    # plancher derrière les cabines, sous le bloc de la motrice
    deck(p, -6.3, 6.8, z1, 26.4, "mv_dalle", 0.25)
    p.mur(-6.2, 6.7, z1 + 0.2, 26.3, -1.6, -0.25, "mv_beton")
    V.lisse(p, (-6.25, z1), (-6.25, 26.35), 0.0, "mv_acier")
    V.lisse(p, (-6.25, 26.35), (3.4, 26.35), 0.0, "mv_acier")
    V.lisse(p, (6.75, z1), (6.75, 26.35), 0.0, "mv_acier")
    # pied : murs crème, porte et guichet ; deux poteaux devant
    p.mur(-2.5, 2.5, 17.6, 26.2, 0.0, 2.9, "mv_creme")
    for sx in (-1, 1):
        p.boite([sx * 1.9, 0.0, 14.6], [0.55, 2.9, 0.55], "mv_creme", solide=True)
        p.boite([sx * 2.52, 0.0, 24.0], [0.06, 2.1, 1.0], "mv_blanc")
    p.boite([0.9, 0.0, 17.58], [0.95, 2.1, 0.08], "mv_blanc")
    p.boite([-1.0, 1.05, 17.57], [1.6, 1.05, 0.08], "mv_vitre")
    p.boite([2.53, 1.05, 19.6], [0.08, 1.05, 2.2], "mv_vitre")
    p.panneau([2.6, 0.9, 21.9], 0, 0.9, 1.4, ["TÉLÉBUS", "PLAGNE CENTRE", "PLAGNE VILLAGES"], ht=0.08, encre=BLEU)
    # bloc en encorbellement : évasé dessous, bandeau crème, rive blanche
    plan = [(-4.1, 13.7), (4.1, 13.7), (4.1, 24.2), (2.4, 26.9), (-2.4, 26.9), (-4.1, 24.2)]
    bas = [(-2.9, 14.2), (2.9, 14.2), (2.9, 23.8), (1.9, 26.1), (-1.9, 26.1), (-2.9, 23.8)]
    V.plan(p, plan, 3.35, 4.75, "mv_creme", solide=False)
    V.plan(p, bas, 2.75, 3.36, "mv_creme", solide=False)
    V.plan(p, [(x * 1.06, 20.3 + (z - 20.3) * 1.04) for x, z in plan], 4.60, 4.98, "mv_blanc", solide=False)
    # toit de tôle blanche à pans, chien-assis vitré vers les quais
    hx, za, zb, yh, ye = 1.5, 15.0, 22.6, 7.50, 4.98
    for sx in (-1, 1):
        G.nappe(p, [(sx * 4.3, 13.5, ye + 0.05, ye - 0.05), (sx * 4.3, 24.4, ye + 0.05, ye - 0.05), (sx * hx, zb, yh, yh - 0.1), (sx * hx, za, yh, yh - 0.1)], "mv_tole", "mv_tole")
        G.nappe(p, [(sx * 4.3, 24.4, ye + 0.05, ye - 0.05), (sx * 2.5, 27.1, ye + 0.05, ye - 0.05), (sx * hx * 0.9, zb, yh, yh - 0.1), (sx * hx, zb - 0.02, yh, yh - 0.1)], "mv_tole", "mv_tole")
        p.texte([sx * 4.42, 4.66, 19.0], "Télébus", 0.0 if sx > 0 else 180.0, 0.26, BLEU, lumineux=False)
    G.nappe(p, [(-2.5, 27.1, ye + 0.05, ye - 0.05), (2.5, 27.1, ye + 0.05, ye - 0.05), (hx * 0.9, zb, yh, yh - 0.1), (-hx * 0.9, zb, yh, yh - 0.1)], "mv_tole", "mv_tole")
    p.mur(-hx, hx, za, zb, yh - 0.10, yh + 0.04, "mv_neige", solide=False)
    p.append(dict(f="prisme", c=[0, ye, 0], h=1.0, m="mv_blanc", dessus="mv_blanc", solide=False,
                  pts=[G.r2(q) for q in ((-4.2, 13.75, 0.05), (-hx, 14.9, yh - ye - 0.05), (hx, 14.9, yh - ye - 0.05), (4.2, 13.75, 0.05), (4.2, 13.85, 0.05), (hx, 15.0, yh - ye - 0.05), (-hx, 15.0, yh - ye - 0.05), (-4.2, 13.85, 0.05))]))
    p.boite([0, 5.45, 14.86], [2.5, 1.55, 0.10], "mv_vitre")
    for x in (-1.25, 0.0, 1.25):
        p.boite([x, 5.4, 14.80], [0.08, 1.65, 0.08], "mv_blanc")
    p.boite([2.2, 6.0, 25.4], [0.9, 0.8, 0.9], "mv_acier_sombre")                    # prise d'air du local
    # escalier de béton du bas de la place, ses rampes
    p.escalier(5.2, 26.4, 0.0, 6, (0, 1), 2.9, "mv_dalle", pas=0.34, h=0.17)
    for x in (3.65, 6.75):
        p.barre([x, 1.05, 26.4], [x, 0.05, 28.5], 0.03, "mv_acier")
        for k in range(3):
            p.barre([x, -0.3 * k - 0.2, 26.4 + k * 1.0], [x, 1.05 - 0.48 * k, 26.4 + k * 1.0], 0.03, "mv_acier")
    p.panneau([5.6, 0.2, 0.6], 270, 2.2, 0.8, ["DÉCHAUSSEZ ICI", "TAKE OFF HERE"], fond="mv_bleu", encre=[0.95, 0.96, 0.97], ht=0.22)

    def regle(x, z, b):
        if abs(x) < 4.4 and z < 13.4:
            return min(b, -1.45)
        if -6.2 < x < 6.8 and 1.5 < z < 26.2:
            return -0.08                                               # sous la dalle, dans son épaisseur
        if -6.6 < x < 7.0 and 0.5 < z < 26.4:
            return min(b, -0.30)
        if 3.0 < x < 8.0 and 26.4 <= z < 33.0:
            return min(max(b, -1.04), -1.0)
        return b
    sol(p, "telebus_aval", 1975.05, regle)
    va = [[5.2, -1.0, 31.0], [5.2, -1.0, 29.0], [5.2, 0.0, 25.9], [4.9, 0.0, 18.0], [5.5, 0.0, 13.0], [5.0, 0.0, 8.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la place à l'embarquement, Télébus", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la place au quai du milieu, Télébus", pts=va[:3] + [[4.6, 0.0, 16.0], [0.0, 0.0, 15.8], [0.0, 0.0, 12.0], [0.6, 0.0, 8.0]]))
    (x, z), f = BUS_AVAL
    return dict(cle="telebus_aval", nom="Télébus, gare aval", x=round(x, 2), z=round(z, 2), y=1975.05, cap=G.cap_de(f), pieces=p)


def telebus_amont():
    p, z1 = G.P(), 13.4
    quais_bus(p, z1, 6.3, 6.3)
    voies_bus(p, 11.6, "mv_ardoise", 0.55)
    # gros massif de béton, tube incliné du nez
    p.mur(-6.1, 6.1, 5.0, 19.3, -6.5, -1.6, "mv_beton")
    p.barre([0, -8.0, 0.4], [0, H - 0.1, 1.6], 0.42, "mv_acier")
    p.boite([0, H - 0.35, 1.6], [3.4, 0.35, 0.6], "mv_acier")
    p.boite([0, 0.0, 11.6], [1.1, H - 0.1, 1.7], "mv_pilier", solide=True)
    p.boite([0, H + 0.12, 11.4], [2.6, 0.75, 1.9], "mv_beton")                        # massif de la roue
    # sol sous l'auvent, garde-corps, réverbères à deux boules
    deck(p, -6.3, 6.3, z1, 19.4, "mv_dalle", 0.25)
    p.mur(-6.1, 6.1, z1 + 0.2, 19.3, -1.6, -0.25, "mv_beton")
    for sx in (-1, 1):
        V.lisse(p, (sx * 6.25, z1), (sx * 6.25, 18.2), 0.0, "mv_acier")
        V.lisse(p, (sx * 3.6, 19.35), (sx * 1.2, 19.35), 0.0, "mv_acier")
        p.barre([sx * 6.5, -1.0, 5.0], [sx * 6.5, 3.1, 5.0], 0.05, "mv_acier")
        for dz in (-0.28, 0.28):
            p.boite([sx * 6.5, 3.1, 5.0 + dz], [0.30, 0.30, 0.30], "sy_lampe")
    # auvent ardoise à huit pans sous la roue, bandeau blanc de face, poteaux sombres
    plan = [(-2.6, 13.6), (2.6, 13.6), (4.7, 15.0), (4.7, 17.8), (2.7, 19.8), (-2.7, 19.8), (-4.7, 17.8), (-4.7, 15.0)]
    V.plan(p, plan, 2.72, 3.30, "mv_ardoise", dessus="mv_neige", solide=False)
    p.boite([0, 2.74, 19.82], [5.4, 0.54, 0.05], "mv_blanc")
    p.texte([-0.3, 2.86, 19.86], "Télébus", 90.0, 0.30, BLEU, lumineux=False)
    for x, z in ((4.2, 15.3), (4.2, 17.5), (2.4, 19.3)):
        for sx in (-1, 1):
            p.boite([sx * x, 0.0, z], [0.20, 2.75, 0.20], "mv_ardoise", solide=True)
    # guichet crème à soubassement brun, vitres, plan
    p.mur(-1.4, 1.4, 14.3, 16.8, 0.0, 0.95, "mv_bois")
    p.mur(-1.4, 1.4, 14.3, 16.8, 0.95, 2.72, "mv_creme", solide=True)
    p.boite([1.41, 1.0, 15.5], [0.06, 1.15, 1.6], "mv_vitre")
    p.boite([-1.41, 0.0, 15.8], [0.06, 2.05, 0.9], "mv_blanc")
    p.panneau([0.0, 1.05, 16.84], 90, 1.5, 1.2, ["TÉLÉBUS", "PLAGNE VILLAGES", "PLAGNE CENTRE"], ht=0.12, encre=BLEU)

    def regle(x, z, b):
        if abs(x) < 4.4 and z < 13.4:
            return -1.7 if z > 4.5 else min(b, -1.7)
        if abs(x) < 6.2 and 4.5 < z < 19.2:
            return -0.30
        if abs(x) < 6.6 and z < 19.4:
            return min(b, -0.30)
        if abs(x) < 8.0 and 19.4 <= z < 27.0:
            return min(max(b, -0.12), 0.05)
        return b
    sol(p, "telebus_amont", 2055.75, regle)
    va = [[-5.3, 0.0, 22.5], [-5.4, 0.0, 18.0], [-5.5, 0.0, 13.0], [-5.0, 0.0, 8.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la rue à l'embarquement, Télébus", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la rue à l'autre quai, Télébus", pts=[[-q[0], q[1], q[2]] for q in va]))
    (x, z), f = BUS_AMONT
    return dict(cle="telebus_amont", nom="Télébus, gare amont", x=round(x, 2), z=round(z, 2), y=2055.75, cap=G.cap_de(f), pieces=p)


# --- réglages ---------------------------------------------------------------------------------------------------------

LIGNES = {
    CAB: dict(reglages=CAB_REGLES, avance=13.0, recul=9.7, voie=5.7, prefixe="cabriolet_", gares=(cabriolet_aval, cabriolet_amont)),
    BUS: dict(reglages=BUS_REGLES, avance=8.0, recul=16.2, voie=5.5, prefixe="telebus_", gares=(telebus_aval, telebus_amont)),
    BUF: dict(reglages=BUF_REGLES, avance=10.0, recul=5.3, voie=5.3, couloirs=[[True, 45.0, 0.10, 1.0]], prefixe="telebuffette_", gares=(buffette_aval, buffette_amont)),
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
    # sortie des cabines : tranchée relevée que la maille de 25 m de la station remplit
    couloirs = [c for c in d.get("couloirs_cable", []) if c[0] not in LIGNES] + [[cle] + c for cle, l in LIGNES.items() for c in l.get("couloirs", [])]
    if couloirs and "couloirs_cable" not in d:
        texte = texte.replace('"gares_decalees": {', '"couloirs_cable": [],\n "gares_decalees": {', 1)
    if couloirs:
        a, b = G._valeur(texte, "couloirs_cable")
        texte = texte[:a] + json.dumps(couloirs, ensure_ascii=False) + texte[b:]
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
