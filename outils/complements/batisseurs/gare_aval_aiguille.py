"""Gare de départ du téléphérique de l'Aiguille du Midi à Chamonix (premier tronçon), état d'après la rénovation de 2009.

D'après des photographies des deux façades, du parvis couvert et du quai (références seulement, rien n'en est copié) :
- vers la ligne : portail étroit et haut bardé de mélèze clair à lames couchées, toit à un pan qui descend vers la
  ville, sous-face en lames ; grande baie OUVERTE où pendent des lettres découpées rouge-orangé sur une charpente
  claire ; devant, entre les deux voies, palée de treillis sombre sur un coin de béton ; de part et d'autre, sur
  chevalets, de longs tubes cintrés qui s'ouvrent vers le dehors et guident la cabine qui se balance ;
- deux quais de côté et un quai central, garde-corps sombres à grille et main courante de bois ; ailes basses de pierre
  grise, lames sombres, toit plat ;
- vers la ville : bâtiment bas de pierre grise à baie basse en bandeau, très grande dalle-auvent mince, passage ouvert
  vers un parvis couvert à poteaux de béton, guichets de bois ; on y entre à pied jusqu'aux quais.
Câbles (fiche technique) : porteurs ancrés en bas, retour fixe des tracteurs, aucun contrepoids. Derrière la cabine le
porteur descend dans sa pente (mesurée, banc_fonds_cables) jusqu'à sa tomme d'ancrage ; le tracteur passe sur sa
poulie, descend, et revient à l'autre voie par deux poulies basses : tout est tracé aux tangentes.
Voie de 6 m en gare : la voie est plus étroite à Chamonix qu'en ligne (fiche) ; valeur ESTIMÉE. Portail de 12,4 m sur
14 m, mesuré en prenant la cabine pour mètre (± 1 m). Le reste est ESTIMÉ (aucun plan), la machinerie aussi.

Usage : python3 outils/complements/batisseurs/gare_aval_aiguille.py, puis interieur_gares_midi.py, puis
outils/completer_station.py.
"""
import json
import math

import gares_sancy as gs
from gares_sancy import P, descente_machines, mur_troue, nappe, pan
from montenvers import COMPLEMENT, emprise

LIGNE = "tph68_tph_plan_de_l_aiguille"
O = (398.0, -349.1)              # bout aval de la ligne (cabine à quai)
AMONT = (1534.9, 1486.1)
QUAI, G = 1032.6, -1.31          # niveau du quai ; sol autour, sous le quai
CLES = ("gare_aval_aiguille_midi", "gare_aval_midi_accueil", "gare_aval_midi_quais")
V, BW = 3.0, 1.39                # demi-voie en gare, demi-baie de la cabine
VC = V - 0.2914                  # axe des câbles : la suspente porte à côté (ChariotMidi.DX_SUSPENTE)
H, PENTE = 7.86, -0.5817         # porteur au-dessus du quai, et sa pente derrière la cabine (banc_fonds_cables)
W, E = 5.6, 0.6                  # demi-halle, épaisseur des montants
ZA, ZP, ZF, ZM = 0.5, 3.6, 8.6, 20.0     # façade, fond des fosses, mur des machines, fond du bâtiment
YM = -4.9                        # sol de la salle des machines
FAITE, PAN = 12.7, 0.19          # haut du pan (bord côté ligne, z = -2.4) et sa pente
AILE, ZT, HA = 14.0, 24.0, 3.3   # bout des ailes, leur mur du fond, leur plafond
D, Z1 = 21.0, 43.0               # bâtiment de la ville : demi-largeur, façade
TR, PO = (12.0, 1.2), (16.5, 1.5)        # poulie du tracteur et tomme du porteur : recul, rayon
MAT = {
    "am_meleze": {"c": [0.62, 0.34, 0.17], "rug": 0.8, "lames": 0.14, "couche": True},
    "am_meleze_toit": {"c": [0.50, 0.24, 0.13], "rug": 0.85, "lames": 0.20},
    "am_pierre": {"c": [0.66, 0.66, 0.63], "rug": 0.95, "lames": 0.26, "couche": True},
    "am_noir": {"c": [0.13, 0.13, 0.14], "rug": 0.5, "metal": 0.4},
    "am_lisse": {"c": [0.72, 0.43, 0.20], "rug": 0.7},
    "am_clair": {"c": [0.70, 0.70, 0.67], "rug": 0.55, "metal": 0.3},
    "am_sous_face": {"c": [0.55, 0.47, 0.38], "rug": 0.6},
    "am_toit": {"c": [0.62, 0.62, 0.60], "rug": 0.6, "metal": 0.2},
    "am_grille": {"c": [0.20, 0.20, 0.21, 0.45], "rug": 0.6},
    "am_vitre": {"c": [0.20, 0.25, 0.28, 0.45], "rug": 0.1},
}
ORANGE, CLAIR = [1.0, 0.27, 0.08], [0.93, 0.93, 0.90]


def cap_edifice() -> float:
    """Cap tel que +z de l'édifice aille vers le fond de la gare (à l'opposé de la ligne) et +x en travers."""
    n = math.dist(O, AMONT)
    ux, uz = (AMONT[0] - O[0]) / n, (AMONT[1] - O[1]) / n
    return round(math.degrees(math.atan2(ux, -uz)), 2)


def cables():
    """Axes des organes et tracés [recul, hauteur, écart] du porteur et du tracteur."""
    gs.GARES["midi_aval"], gs.PENTES["midi_aval"] = dict(H=H), PENTE
    r = TR[1] + gs.R_CABLE
    yb = -3.2                                                  # axe des poulies basses
    cp, porteur = gs.enrouler("midi_aval", 0.0, (("roue", *PO), ("point", round(PO[0] + PO[1] + gs.R_CABLE, 3), -4.6)))
    ct, tracteur = gs.enrouler("midi_aval", gs.DY_TRACTEUR, (("roue", *TR), ("point", round(TR[0] + r, 3), yb)))
    z = round(TR[0] + r, 3)
    for k in range(1, 9):
        a = math.radians(90.0 * k / 8)
        tracteur.append([z, round(yb - r * math.sin(a), 3), round(r * (1 - math.cos(a)), 3)])
    tracteur.append([z, round(yb - r, 3), round(VC, 3)])
    return dict(tomme=cp[0][1], poulie=ct[0][1], bas=yb, z=z, r=r, porteur=porteur, tracteur=tracteur)


def toit_y(z):
    return FAITE - PAN * (z + 2.4)


def cable(z):
    return H + PENTE * z


def garde(p, a, b, y=0.0):
    """Garde-corps des photos : montants et lisses sombres, grille, main courante de bois ; paroi pleine au marcheur."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(1, round(lon / 1.6))
    lx, lz = abs(b[0] - a[0]), abs(b[1] - a[1])
    mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    for k in range(n + 1):
        p.boite([a[0] + (b[0] - a[0]) * k / n, y, a[1] + (b[1] - a[1]) * k / n], [0.06, 1.04, 0.06], "am_noir")
    for hh in (0.10, 0.78, 0.92):
        p.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.02, "am_noir")
    p.boite([mx, y + 0.12, mz], [lx or 0.015, 0.64, lz or 0.015], "am_grille")
    p.boite([mx, y + 1.04, mz], [lx or 0.13, 0.05, lz or 0.13], "am_lisse")
    p.boite([mx, y, mz], [lx or 0.10, 1.35, lz or 0.10], "am_noir", solide=True, vu=False)


def treillis(p, x0, x1, z0, z1, y0, y1, n, r=0.06):
    """Palée : quatre poteaux et leurs croix sur les quatre faces."""
    c = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    for x, z in c:
        p.boite([x, y0, z], [0.18, y1 - y0, 0.18], "am_noir", solide=True)
    for k in range(n + 1):
        y = y0 + (y1 - y0) * k / n
        for i in range(4):
            a, b = c[i], c[(i + 1) % 4]
            p.barre([a[0], y, a[1]], [b[0], y, b[1]], r, "am_noir")
            if k < n:
                yy = y0 + (y1 - y0) * (k + 1) / n
                p.barre([a[0], y, a[1]], [b[0], yy, b[1]], r * 0.7, "am_noir")
                p.barre([a[0], yy, a[1]], [b[0], y, b[1]], r * 0.7, "am_noir")


def corne(p, x, sens, ouverture, y0, haut, z0, long):
    """Tube cintré de guidage : part au droit de la caisse, monte vers la ligne et s'ouvre (sens : ±1)."""
    pts = []
    for k in range(13):
        t = k / 12
        pts.append([x + sens * ouverture * t ** 2.2, y0 + haut * t, z0 - long * t])
    for k in range(12):
        p.barre(pts[k], pts[k + 1], 0.085 - 0.03 * k / 11, "am_noir")
    return pts


def portail(p):
    # montants et flancs de mélèze ; au-dessus des ailes seulement, les quais s'ouvrent dessous
    for s in (-1, 1):
        x0, x1 = sorted((s * W, s * (W + E)))
        pan(p, x0, x1, ZA, ZA + 0.7, G - 0.6, toit_y(ZA), toit_y(ZA + 0.7), "am_meleze", solide=True)
        pan(p, x0, x1, ZA + 0.7, ZF, HA - 0.3, toit_y(ZA + 0.7), toit_y(ZF), "am_meleze", solide=True)
        pan(p, x0, x1, ZF, ZM, YM - 0.4, toit_y(ZF), toit_y(ZM), "am_meleze", solide=True)
        p.boite([s * (W + E / 2), HA - 0.6, (ZA + ZF) / 2], [E, 0.3, ZF - ZA], "am_noir")
        for z in (4.4, ZF - 0.15):
            p.boite([s * (W + E / 2), 0.0, z], [0.3, HA - 0.6, 0.3], "am_noir", solide=True)
        p.boite([s * (W + 0.3), G - 0.5, ZA - 0.03], [0.7, 0.9, 0.06], "am_noir")
        # rive du pan
        p.barre([s * (W + E + 0.5), toit_y(-2.4) + 0.05, -2.4], [s * (W + E + 0.5), toit_y(ZM + 0.6) + 0.05, ZM + 0.6], 0.13, "am_noir")
    xr = W + E + 0.5
    nappe(p, [(x, z, toit_y(z) + 0.30, toit_y(z)) for x, z in ((-xr, -2.4), (xr, -2.4), (xr, ZM + 0.6), (-xr, ZM + 0.6))], "am_meleze_toit", "am_toit")
    p.boite([0, toit_y(-2.4) - 0.08, -2.46], [2 * xr + 0.2, 0.44, 0.12], "am_toit")
    for z in (-1.6, 1.8, 5.2, 8.6, 12.0, 15.4, 18.8):                     # pannes sous les lames
        p.boite([0, toit_y(z) - 0.30, z], [2 * W + 0.1, 0.28, 0.16], "am_noir")
    # charpente claire et lettres DÉCOUPÉES pendues dans la baie ouverte
    zl = ZA - 0.55
    for y, x in ((12.0, 5.3), (10.3, 5.3), (8.85, 2.7), (7.5, 2.7), (5.95, 2.2)):
        p.boite([0, y, zl + 0.16], [2 * x, 0.12, 0.12], "am_clair")
    for s in (-1, 1):
        for x, y0, y1 in ((5.3, 9.5, toit_y(zl)), (1.9, 5.4, toit_y(zl)), (3.7, 9.5, toit_y(zl))):
            p.boite([s * x, y0, zl + 0.22], [0.12, y1 - y0, 0.12], "am_clair")
        p.barre([s * 1.9, 8.4, zl + 0.25], [s * 5.3, 9.6, zl + 0.25], 0.07, "am_clair")
        p.barre([s * 5.3, 9.6, zl + 0.25], [s * (W + 0.1), 8.2, ZA + 0.4], 0.07, "am_clair")
    for t, y, h, c in (("TELEPHERIQUE", 10.5, 1.35, ORANGE), ("AIGUILLE", 8.95, 1.15, ORANGE), ("DU MIDI", 7.65, 1.15, ORANGE),
                       ("3842 m", 6.15, 1.05, [1.0, 0.45, 0.05])):
        p.append(dict(f="texte", c=[0.0, y, round(zl - 0.3, 2)], t=t, vers=-90.0, h=h, couleur=c, lumineux=True))
    # passerelle d'entretien derrière les lettres, sous le toit, entre les chariots et le pan
    p.boite([0, 9.35, 3.2], [2 * W, 0.08, 1.4], "am_clair")
    for z in (2.5, 3.9):
        for y in (9.9, 10.4):
            p.barre([-W, y, z], [W, y, z], 0.03, "am_clair")
    p.append(dict(f="boite", c=[0, 4.9, 7.4], t=[2 * W, 0.25, 0.3], m="am_noir", solide=False))


def quais(p):
    xb, xc = V + BW, V - BW                                    # bords des fosses, dehors et dedans
    zn = -4.6                                                  # bout des quais vers la ligne
    p.mur(-xc, xc, zn + 1.2, ZP, G - 0.5, 0.0, "beton")
    p.mur(-W, W, ZP, ZF, G - 0.5, 0.0, "beton")
    for s in (-1, 1):
        p.mur(s * xb, s * 9.2, zn, ZA, G - 0.5, 0.0, "beton")
        p.mur(s * xb, s * AILE, ZA, 12.0, G - 0.5, 0.0, "beton")
        p.mur(s * xc, s * xb, zn - 1.5, ZP, G - 0.6, G - 0.02, "beton")
        p.boite([s * V, -0.5, ZP - 0.1], [1.6, 0.32, 0.2], "am_noir")                  # butoir
        for x in (s * (xb + 0.15), s * (xc - 0.15)):                                 # garde-corps ouverts devant les portes
            garde(p, (x, (zn if abs(x) > V else zn + 1.2) + 0.1), (x, -0.85))
            garde(p, (x, 0.85), (x, ZP + 0.1))
        garde(p, (s * (xc - 0.15), ZP + 0.1), (s * (xb + 0.15), ZP + 0.1))
        garde(p, (s * (xb + 0.15), zn + 0.1), (s * 9.1, zn + 0.1))
        garde(p, (s * 9.1, zn + 0.1), (s * 9.1, ZA - 0.05))
        # tubes cintrés de guidage, sur leurs chevalets
        treillis(p, *sorted((s * 5.1, s * 6.5)), zn - 1.7, zn - 0.4, G - 0.3, 2.3, 2, 0.05)
        q = corne(p, s * (xb + 0.06), s, 2.9, 0.7, 6.4, -2.9, 4.4)
        for k in (2, 5):
            p.barre([s * 5.1, 2.3, zn - 0.4 - 0.5 * (k - 2) / 3], q[k], 0.05, "am_noir")
        p.barre([s * 6.5, 2.3, zn - 1.7], q[8], 0.05, "am_noir")
        q = corne(p, s * (xc - 0.06), -s, 0.75, 0.7, 5.4, -2.9, 3.2)
        p.barre([s * 0.85, 3.0, -4.0], q[5], 0.045, "am_noir")
    garde(p, (-xc + 0.15, zn + 1.3), (xc - 0.15, zn + 1.3))
    # palée centrale et coin de béton entre les deux voies
    treillis(p, -0.85, 0.85, -5.0, -3.6, G - 0.3, 5.1, 4)
    for s in (-1, 1):
        p.barre([s * 0.85, 5.1, -3.6], [s * 0.85, 9.35, 2.5], 0.08, "am_noir")
    p.prisme(G - 0.3, [[-1.3, -8.6, 0.32], [1.3, -8.6, 0.32], [1.3, -5.2, 1.5], [-1.3, -5.2, 1.5]], "beton", solide=True)
    for s in (-1, 1):
        for z in (-3.0, 1.9, 6.5):
            p.boite([s * (W + 1.6), HA - 0.07, z] if z > ZA else [s * (W - 0.1), 3.1, ZA + 0.35], [0.14, 0.06, 1.6], "eclairage")


def machines(p, c):
    """Ancrages et retour, derrière une cloison vitrée ; porte ouverte et escalier."""
    zt, rt = TR
    trous = [(s * VC - 0.5, s * VC + 0.5, cable(ZF) - 0.85, cable(ZF) + 0.5) for s in (-1, 1)]
    trous += [(-5.55, -4.65, 0.0, 2.1), (-1.9, 1.9, 0.9, 2.3)]
    mur_troue(p, "x", ZF, ZF + 0.25, -W, W, YM, toit_y(ZF), trous, "am_meleze")
    p.boite([0, 0.9, ZF + 0.12], [3.8, 1.4, 0.04], "am_vitre", solide=True)
    p.mur(-W, W, ZF + 0.25, ZM, YM - 0.4, YM, "beton")
    p.mur(-W, W, ZM - 0.3, ZM, YM, toit_y(ZM), "am_meleze")
    descente_machines(p, -5.1, ZF + 0.3, 0.0, YM, 0.28)
    p.append(dict(f="percement", c=[0.0, YM - 2.0, round((ZF + ZM) / 2, 2)], t=[2 * W, 9.0, round(ZM - ZF, 2)], creux=True))
    for s in (-1, 1):
        p.append(dict(f="poulie", c=gs.r2([s * VC, c["poulie"], zt]), axe=[1, 0, 0], r=rt, r_cable=rt, rapport=s * 1.0, l=0.16, style="trous",
                      m="jaune_secours", ligne=LIGNE, cote=1))
        gs.chevalet(p, s * VC, c["poulie"], zt, YM, "am_noir", dx=0.34, dz=0.95)
        # poulie basse : renvoie le brin vers l'autre voie
        xb = s * (VC - c["r"])
        p.append(dict(f="poulie", c=gs.r2([xb, c["bas"], c["z"]]), axe=[0, 0, 1], r=rt, r_cable=rt, rapport=1.0, l=0.16, style="trous",
                      m="jaune_secours", ligne=LIGNE, cote=1))
        for dz in (-0.42, 0.42):
            p.boite([xb, YM, c["z"] + dz], [0.34, c["bas"] - YM + 0.2, 0.16], "am_noir", solide=True)
        # tomme d'ancrage : tambour de béton, douves de bois, tours morts du porteur, culot
        yt, zo, ro = c["tomme"], *PO
        p.boite([s * VC, YM, zo], [1.3, yt - YM, 2.2], "beton", solide=True)
        p.append(dict(f="poulie", c=gs.r2([s * VC, yt, zo]), axe=[1, 0, 0], r=ro - 0.03, r_cable=ro, rapport=0.0001, l=1.1, style="disque", m="am_lisse",
                      ligne=LIGNE, cote=1))
        for k in range(3):
            for j in range(24):
                a, b = (math.radians(15 * (j + d)) for d in (0, 1))
                x = s * VC + 0.10 * (k + 1)
                p.barre([x, yt + 1.53 * math.sin(a), zo + 1.53 * math.cos(a)], [x, yt + 1.53 * math.sin(b), zo + 1.53 * math.cos(b)], 0.025, "cable_machine")
    for x in (-2.6, 2.6):
        p.boite([x, 3.6, 13.0], [0.16, 0.08, 6.0], "eclairage")


def ailes(p):
    """Ailes basses : du parvis couvert aux quais, sept marches au milieu."""
    # (le terrain et sa neige affleuraient au-dessus des sols)
    p.append(dict(f="percement", c=gs.r2([0.0, G - 2.0, (ZF + Z1) / 2]), t=gs.r2([2 * D - 0.4, 6.0, Z1 - ZF - 0.4])))
    p.append(dict(f="percement", c=gs.r2([0.0, G - 2.0, (ZA + ZF) / 2]), t=gs.r2([2 * AILE - 0.4, 6.0, ZF - ZA])))
    for s in (-1, 1):
        x0, x1 = W + E, AILE
        xm, l = s * (x0 + x1) / 2, x1 - x0
        p.mur(s * W, s * x1, 12.0, ZT, G - 0.5, G, "dalles")
        p.escalier(xm, 12.0, 0.0, 7, (0, 1), l, "beton", pas=0.32, h=-G / 7)
        p.mur(s * (x1 - 0.35), s * x1, ZA, ZT, G - 0.6, HA, "am_pierre")
        p.mur(s * (x1 - 0.37), s * (x1 - 0.35), ZA + 0.3, ZT - 0.3, G, HA - 0.3, "am_meleze", solide=False)
        # façade vers la ligne : pierre, et lames sombres devant une vitre ; passage ouvert sur la terrasse
        mur_troue(p, "x", ZA, ZA + 0.35, *sorted((s * x0, s * x1)), G - 0.6, HA, [(*sorted((s * 6.6, s * 8.8)), 0.0, 2.4)], "am_pierre")
        for k in range(8):
            p.boite([s * 11.4, 0.5 + 0.32 * k, ZA - 0.08], [4.4, 0.10, 0.16], "lames_brunes")
        p.boite([xm + s * 0.3, HA, (ZA + ZT) / 2 - 0.4], [l + 1.4, 0.35, ZT - ZA + 1.0], "am_noir")
        p.boite([xm, HA - 0.06, (ZA + ZT) / 2], [l, 0.05, ZT - ZA - 0.4], "am_sous_face")
        for z in (6.0, 12.0, 18.0):
            p.boite([xm, HA - 0.10, z], [0.16, 0.05, 2.4], "eclairage")
        for y in (0.9,):
            p.barre([s * (x1 - 0.5), y, 12.0], [s * (x1 - 0.5), y + G, 14.24], 0.03, "am_lisse")
        for k in range(3):                                     # bancs
            p.boite([s * (x1 - 0.8), G, 16.0 + 2.6 * k], [0.45, 0.45, 1.9], "am_lisse", solide=True)
        p.panneau([s * (x0 + 0.03), 0.9, 7.2], 0 if s > 0 else 180, 1.5, 0.5, ["QUAI 1" if s < 0 else "QUAI 2"], fond="am_noir", encre=CLAIR, cadre="am_noir", ht=0.26)
    # mur de pierre du parvis : une entrée par aile, panneau au-dessus
    trous = [(-10.9, -8.7, G, G + 2.5), (8.7, 10.9, G, G + 2.5)]
    mur_troue(p, "x", ZT, ZT + 0.4, -D, D, G - 0.6, HA + 0.3, trous, "am_pierre")
    for s, t in ((-1, "DÉPART"), (1, "SORTIE")):
        p.boite([s * 9.8, G + 2.5, ZT + 0.5], [2.6, 0.55, 0.2], "am_noir")
        p.texte([s * 9.8, G + 2.66, ZT + 0.62], t, 90.0, 0.26, CLAIR)
        for dx in (-1.15, 1.15):
            p.boite([s * 9.8 + dx, G, ZT + 0.2], [0.10, 2.5, 0.46], "am_noir")


def ville(p):
    """Bâtiment bas de pierre, dalle-auvent mince, parvis couvert à poteaux, passage, esplanade."""
    y0, hp = G - 0.8, G + 4.9
    p.mur(-D, D, ZT + 0.4, Z1 + 28.0, G - 1.2, G - 0.005, "dalles")
    # corps de la façade (à gauche vu de la ville) et aile d'angle vitrée à droite du passage
    p.mur(-D, 7.0, 36.0, Z1, y0, hp - 0.45, "am_pierre")
    p.boite([-7.0, G + 0.75, Z1 + 0.02], [22.0, 1.05, 0.08], "vitre")
    for k in range(12):
        p.boite([-18.0 + 2.0 * k, G + 0.72, Z1 + 0.05], [0.06, 1.1, 0.06], "am_noir")
    p.mur(13.0, D - 1.0, 35.0, Z1 - 0.8, y0, hp - 0.45, "am_noir")
    p.boite([16.5, G + 0.1, Z1 - 0.77], [6.6, 3.6, 0.06], "vitre")
    for k in range(5):
        p.boite([13.3 + 1.6 * k, G, Z1 - 0.74], [0.08, 3.8, 0.06], "am_noir")
    for k in range(11):
        p.boite([D - 0.95, G + 0.4 + 0.36 * k, 38.5], [0.12, 0.12, 7.0], "lames_brunes")
    # dalle-auvent : 0,35 m au bord, un peu relevée vers la ville
    xe, za, zb = D + 2.5, ZT - 1.5, Z1 + 5.0
    nappe(p, [(x, z, hp + d + 0.38, hp + d) for x, z, d in ((-xe, za, 0.0), (xe, za, 0.0), (xe, zb, 0.55), (-xe, zb, 0.55))], "am_sous_face", "am_toit")
    p.boite([0, hp + 0.55, zb + 0.03], [2 * xe, 0.40, 0.08], "am_toit")
    p.boite([-7.0, hp - 0.45, 39.5], [27.4, 0.75, 6.4], "am_noir")
    for x in (-18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0):                  # poteaux de béton du parvis
        p.boite([x, G, 30.0], [0.42, hp + 0.15 - G, 0.42], "beton", solide=True)
    for x in (-15.0, -9.0, -3.0, 3.0, 9.0, 15.0):
        for z in (27.0, 33.0):
            p.boite([x, hp - 0.0, z], [1.5, 0.05, 0.16], "eclairage")
    # guichets de bois sous l'auvent, file balisée
    p.mur(-14.0, -2.0, 34.6, 36.0, G, G + 1.05, "am_meleze")
    p.boite([-8.0, G + 1.05, 34.55], [12.2, 0.06, 0.4], "am_noir")
    p.boite([-8.0, G + 1.1, 35.9], [12.0, 1.7, 0.06], "vitre")
    p.mur(-14.0, -2.0, 34.9, 36.0, G + 2.8, G + 3.6, "am_meleze", solide=False)
    p.texte([-8.0, G + 3.05, 34.84], "CAISSES", -90.0, 0.34, CLAIR)
    for x in (-13.0, -10.5, -8.0, -5.5, -3.0):
        p.cyl([x, G, 32.4], 0.03, 1.0, "am_noir")
    p.boite([-8.0, G + 0.9, 32.4], [10.0, 0.06, 0.02], "panneau_bleu")
    # inscriptions de lieu sur la pierre, en lettres sombres (sans logo d'exploitant)
    for t, y, h in (("Chamonix Mont-Blanc", 3.75, 0.24), ("L'Aiguille du Midi", 3.05, 0.55), ("Téléphérique de l'Aiguille du Midi", 2.6, 0.24), ("1035 – 3842 m", 2.2, 0.22)):
        p.append(dict(f="texte", c=[-4.0, round(G + y, 2), round(Z1 + 0.05, 2)], t=t, vers=90.0, h=h, couleur=[0.12, 0.12, 0.12], m="am_pierre"))
    for k in range(5):
        p.cyl([-16.0 + 8.0 * k, G, Z1 + 11.0], 0.16, 0.9, "am_noir", solide=True)
    # talus de neige damée autour de la dalle de l'esplanade (son chant se voyait)
    y, zz, e = G - 2.0, Z1 + 28.0, 6.0
    h, b = 1.97, 0.1
    for q in ([[-D, zz, h], [D, zz, h], [D, zz + e, b], [-D, zz + e, b]], [[D, ZT, h], [D + e, ZT, b], [D + e, zz, b], [D, zz, h]],
              [[-D, zz, h], [-D - e, zz, b], [-D - e, ZT, b], [-D, ZT, h]], [[D, zz, h], [D + e, zz, b], [D, zz + e, b]], [[-D, zz, h], [-D, zz + e, b], [-D - e, zz, b]]):
        p.append(dict(f="prisme", c=[0, round(y, 2), 0], pts=q, m="neige"))


def gare() -> list:
    """Trois édifices (le jeu borne le nombre de pièces de chacun) : la tour, les ailes et la ville, les quais."""
    p, c = P(), cables()
    portail(p)
    machines(p, c)
    tour, p = p, P()
    quais(p)
    bords, p = p, P()
    ailes(p)
    ville(p)
    for s, nom in ((-1, "quai 1"), (1, "quai 2")):
        pts = [[10.0, G, Z1 + 8.0], [10.0, G, 32.5], [s * 9.8, G, 27.0], [s * 9.8, G, 15.0], [s * 9.8, 0.0, 11.0], [s * 7.7, 0.0, 6.5], [s * 7.7, 0.0, -1.0], [s * 5.4, 0.0, 0.0]]
        p.append(dict(f="chemin", c=[0, 0, 0], nom="de l'esplanade au " + nom, pts=pts))
        p.append(dict(f="chemin", c=[0, 0, 0], nom="du %s à l'esplanade" % nom, pts=pts[::-1]))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du quai 1 au quai central", pts=[[-7.7, 0, 1.5], [-7.7, 0, 6.5], [0, 0, 6.5], [0, 0, 0]]))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="salle des machines", pts=[[0, 0, 6.5], [-5.1, 0, 7.6], [-5.1, 0, 9.3], [-5.1, YM, 17.6], [0, YM, 18.9]]))
    cap = cap_edifice()
    a = math.radians(cap)

    def centre(t):
        return (O[0] - math.sin(a) * t, O[1] + math.cos(a) * t)
    commun = dict(x=O[0], z=O[1], y=QUAI, cap=cap)
    return [dict(cle=CLES[0], nom="Gare de départ du téléphérique de l'Aiguille du Midi", **commun, pieces=tour, remplace=[emprise(centre(11.0), cap, 46.0, 36.0)]),
            dict(cle=CLES[1], nom="Gare de départ de l'Aiguille du Midi, accueil côté ville", **commun, pieces=p, remplace=[emprise(centre(40.6), cap, 62.0, 26.0)]),
            dict(cle=CLES[2], nom="Gare de départ de l'Aiguille du Midi, quais", **commun, pieces=bords)]


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    neufs = gare()
    d["matieres"].update(MAT)
    for q in [q for e in neufs for q in e["pieces"]]:                                      # matières « sy_* » des outils communs
        for k in ("m", "dessus", "cadre"):
            if str(q.get(k, "")).startswith("sy_"):
                d["matieres"].setdefault(q[k], gs.MATIERES[q[k]])
    k = next(i for i, q in enumerate(d["edifices"]) if q.get("cle") == CLES[0])
    d["edifices"][k] = neufs[0]
    d["edifices"] = [q for q in d["edifices"] if q.get("cle") not in CLES[1:]] + neufs[1:]
    c = cables()
    d["cables"][LIGNE].update(voie_aval=2 * V, arrivee_pente="aval", quai_bati="aval", quai_aval=QUAI,
                              fond_porteur_aval=c["porteur"], fond_tracteur_aval=c["tracteur"])
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print([(e["cle"], len(e["pieces"])) for e in neufs], {k: c[k] for k in ("tomme", "poulie", "bas", "z")}, len(c["porteur"]), len(c["tracteur"]))


if __name__ == "__main__":
    main()
