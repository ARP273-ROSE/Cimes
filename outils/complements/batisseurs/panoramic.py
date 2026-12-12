"""Pylône suspendu des Flambeaux (télécabine Panoramic Mont-Blanc) : appui pendu à des câbles tendus entre le Grand et
le Petit Flambeau, au-dessus du glacier du Géant.

Cotes publiées (plan « Disposition de l'appui suspendu des Flambeaux », reportage 2451 de remontees-mecaniques.net) :
point d'appui à 3489 m, glacier dessous à 3446 m, ancrages au Grand Flambeau (3557 m) et au Petit Flambeau (3424 m),
à 147 m et 140,8 m de l'appui ; les câbles de suspension croisent la ligne à environ 42°. Trois câbles de suspension
(Structurae). Distance de l'appui à la gare de la Pointe Helbronner : 447 m (Structurae ; pylône de la carte à 447 m).
Photos du reportage (référence seulement) : deux cadres en acier rouillé, un par voie, chacun sur un long sabot à galets,
reliés par une poutre ; les câbles partent du haut des cadres.
Vidéos de la ligne (prises de l'utilisateur, hors dépôt) : un câble de retenue vertical, de l'appui au glacier.
ESTIMÉS : dimensions des cadres et des sabots, écart des voies (celui de la ligne dans le jeu, 8 m), section des câbles.

Usage : python3 outils/complements/batisseurs/panoramic.py [RELEVE] (puis outils/completer_station.py) ; RELEVE (relief
à 25 m, pour raccorder le rocher du Gros Rognon) : target/releves/vallee-de-chamonix par défaut.
"""
import array
import json
import math
import sys
from pathlib import Path

from montenvers import COMPLEMENT, Pieces

LIGNE = "tph12_panoramic_mont_blanc"
AVAL = (45.8460038, 6.9316539)       # Pointe Helbronner
AMONT = (45.8787696, 6.8879441)      # Aiguille du Midi
D_APPUI = 447.47                     # m de la gare aval (pylône 0 de la ligne)
Y_APPUI = 3489.0
Y_GLACIER = 3446.0                   # glacier sous l'appui (plan)
Y_GRAND, D_GRAND = 3557.0, 147.0     # Grand Flambeau : au sud de l'appui (relief du relevé : 3539 m à 147 m plein sud)
Y_PETIT, D_PETIT = 3424.0, 140.8     # Petit Flambeau : au nord
VOIE = 8.0
MATIERES = {"rouille": {"c": [0.45, 0.24, 0.15], "rug": 0.75, "metal": 0.3},
            "acier_sombre": {"c": [0.16, 0.16, 0.17], "rug": 0.5, "metal": 0.5},
            "beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9},
            "acier_gris": {"c": [0.55, 0.56, 0.57], "rug": 0.55, "metal": 0.5}}


def projeter(lat, lon):
    m_lat = 111320.0
    m_lon = 111320.0 * math.cos(math.radians(45.915))
    return (lon - 6.865) * m_lon, -(lat - 45.915) * m_lat


def appui_suspendu() -> dict:
    a, b = projeter(*AVAL), projeter(*AMONT)
    long_ = math.dist(a, b)
    u = ((b[0] - a[0]) / long_, (b[1] - a[1]) / long_)      # le long de la ligne (x est, z sud)
    t = (-u[1], u[0])                                        # en travers
    o = (a[0] + u[0] * D_APPUI, a[1] + u[1] * D_APPUI)
    p = Pieces()

    def pt(s_long, s_trav, y):
        return [round(u[0] * s_long + t[0] * s_trav, 2), round(y, 2), round(u[1] * s_long + t[1] * s_trav, 2)]

    def barre(c, b_, r, m):
        p.append(dict(f="barre", c=c, b=b_, r=r, m=m))
    for s in (-1.0, 1.0):
        x = s * VOIE * 0.5
        # sabot à galets sous le cadre (le câble porteur y passe), poutre du sabot au-dessus
        barre(pt(-3.6, x, 0.15), pt(3.6, x, 0.15), 0.22, "acier_sombre")
        barre(pt(-3.2, x, 0.55), pt(3.2, x, 0.55), 0.32, "rouille")
        # cadre : quatre montants et deux étages de traverses
        for a_ in (-1.4, 1.4):
            for b_ in (-1.1, 1.1):
                barre(pt(a_, x + b_, 0.7), pt(a_, x + b_, 4.8), 0.14, "rouille")
        for y in (2.6, 4.8):
            for a_ in (-1.4, 1.4):
                barre(pt(a_, x - 1.1, y), pt(a_, x + 1.1, y), 0.13, "rouille")
            for b_ in (-1.1, 1.1):
                barre(pt(-1.4, x + b_, y), pt(1.4, x + b_, y), 0.13, "rouille")
        barre(pt(0.0, x, 4.8), pt(0.0, 0.0, 6.2), 0.2, "rouille")   # bras vers le point de suspension
    barre(pt(0.0, -VOIE * 0.5, 4.8), pt(0.0, VOIE * 0.5, 4.8), 0.28, "rouille")
    # trois câbles de suspension de chaque côté, écartés le long de la ligne, jusqu'aux ancrages sur les deux rochers
    for e in (-1.3, 0.0, 1.3):
        haut = [round(u[0] * e, 2), 6.2, round(u[1] * e, 2)]
        barre(haut, [round(u[0] * e, 2), Y_GRAND - Y_APPUI, D_GRAND], 0.06, "acier_sombre")
        barre(haut, [round(u[0] * e, 2), Y_PETIT - Y_APPUI, -D_PETIT], 0.06, "acier_sombre")
    # câble vertical de retenue, du bas de l'appui au glacier (vidéos de la ligne : un seul câble tendu à la verticale
    # sous l'appui, qui l'empêche de se soulever quand les trains passent), et sa traverse basse entre les deux sabots
    barre(pt(0.0, -VOIE * 0.5, 0.55), pt(0.0, VOIE * 0.5, 0.55), 0.18, "rouille")
    barre(pt(0.0, 0.0, 0.45), pt(0.0, 0.0, Y_GLACIER - Y_APPUI + 0.8), 0.05, "acier_sombre")
    p.boite([0.0, Y_GLACIER - Y_APPUI + 0.3, 0.0], [1.6, 1.2, 1.6], "beton", solide=False)
    for y, z in ((Y_GRAND - Y_APPUI, D_GRAND), (Y_PETIT - Y_APPUI, -D_PETIT)):
        p.boite([0.0, y - 1.5, z], [4.0, 2.0, 3.0], "beton", solide=False)
    return dict(cle="appui_suspendu_flambeaux", nom="Pylône suspendu des Flambeaux", x=round(o[0], 2), z=round(o[1], 2),
                y=Y_APPUI, cap=0.0, pieces=p)


# --- Gros Rognon : déviation du Panoramic sur l'arête rocheuse (coude de 8,9° de la ligne dans le jeu) ---------------
# Sources :
# - ligne : nœud OSM du pylône de déviation (complément `axe_pylones`), P2 du relevé à 3 289,68 m de la gare aval ;
# - bâtiment technique : BD TOPO de l'IGN (licence ouverte), BATIMENT0000000067599271 : emprise, sol à 3 528 m, hauteur
#   10 m, altitudes du toit aux sommets de l'emprise (3 533,8 à 3 538 m) ; un autre bâtiment de la BD TOPO, 25 m au
#   sud-ouest de la ligne, reste celui du décor ;
# - rocher : MNT du LiDAR HD de l'IGN (licence ouverte) au mètre, 120 × 120 points autour du nœud
#   (donnees/gros_rognon_mnt.f32, tiré du pack haute définition de la station : `extraire_mnt`). L'arête culmine à
#   3 537 m sous la ligne, 12 à 16 m avant le nœud, côté Helbronner ; le relief du jeu à 25 m l'arrondit vers 3 528 m ;
# - vidéos de la ligne (prises de l'utilisateur, hors dépôt) : petit bâtiment de béton gris à toit plat et garde-corps
#   sur l'arête, charpente d'acier ouverte à côté où passent câbles et cabines.
# - utilisateur : les deux voies entrent dans le bâtiment, écartées, et y tournent (cabines sous le niveau du rocher).
# ESTIMÉS : charpente de déviation (poteaux, sabots des porteurs, galets des tracteurs), niveaux et fenêtres du
# bâtiment, salle des voies au sud de l'emprise relevée (la BD TOPO n'a que la partie nord), hauteur du câble au coude
# (Y_GR_CABLE : la plus haute qui garde les cabines 0,6 m sous le dessous du toit, 3 537,4 m ; aucune cote publiée),
# tranchée des voies dans le rocher (l'arête du MNT, 3 537 m 12 à 16 m avant le nœud, est au niveau du toit : les
# cabines y passent 2,4 m au-dessus du fond creusé ; le relief de la station est caché dessous, pièce `relief` à
# `percer`). Mesures au banc_gabarit_cabines (PROGRESSION, point 4).
GROS_ROGNON = (45.868727, 6.904406)
FLAMBEAUX = (45.849104, 6.927962)    # nœud OSM de l'appui suspendu (premier point de `axe_pylones`)
D_GR = 3289.68                       # P2 du relevé (m de la gare aval)
Y_GR_CABLE_MOTEUR = 3551.54         # tête du P2 telle que le moteur l'estimait (garde au relief), profil PROFIL_GR
Y_GR_CABLE = 3536.0                  # tête du P2 abaissée : cabines dans le bâtiment, sous son toit (ESTIMÉ)
# salle des voies (ESTIMÉE : les deux voies entrent dans le bâtiment et y tournent, d'après l'utilisateur ; la BD TOPO
# n'en donne que la partie nord, de x -13,6 à -5) : de x SALLE_X0 à SALLE_X1, z SALLE_Z0 à SALLE_Z1, toit au plus haut
# du toit relevé (3 537,8 m), dessous du toit à SALLE_TOIT - 0,4 ; pignons percés d'un portail par voie
SALLE_X0, SALLE_X1, SALLE_Z0, SALLE_Z1, SALLE_TOIT = -13.6, 4.5, -7.3, 6.2, 3537.8
GARDE_TRANCHEE = 2.4                 # m sous la caisse la plus basse, au fond de la tranchée (garde d'avant : 2,35 m)
PERCE = (-32.0, 16.0, -18.0, 22.0)   # relief de la station caché sous le rocher fin (x0, x1, z0, z1 ; hors raccord)
Y_GR_SOL = 3528.0                    # sol du bâtiment (BD TOPO)
# tracteur près du coude, relevé dans le moteur (sonde de banc du 12/12/2026, câble à Y_GR_CABLE_MOTEUR) : abscisse le
# long de la corde depuis P2 (m), altitude (m), voie montée ; la descente est 0,1 à 0,3 m plus bas. Câble abaissé :
# même profil décalé de Y_GR_CABLE - Y_GR_CABLE_MOTEUR (bas des cabines au banc --profil décalé de même à 6 cm près)
PROFIL_GR = [(-44, 3530.9), (-36, 3534.6), (-28, 3538.3), (-20, 3542.1), (-14, 3544.9), (-10, 3546.8), (-6, 3548.7),
             (-4, 3549.6), (-2, 3550.6), (0, 3551.2), (2, 3551.3), (4, 3551.1), (8, 3550.6), (14, 3549.9), (20, 3549.2)]
# enveloppe d'une cabine au passage (même sonde, 400 s de marche pulsée, balancement compris), autour du tracteur :
# de 4,45 m dessous à 1,05 m dessus, 1,65 m de part et d'autre de la voie
CAB_BAS, CAB_HAUT, CAB_DEMI = 4.45, 1.05, 1.65
DY_PORTEUR = 0.55                    # porteur au-dessus du tracteur (moteur : LigneRemontee.DY_PORTEUR_PULSE)
BATI_GR = [(6.90450609, 45.86868361, 3537.7), (6.90453736, 45.86870597, 3536.3), (6.90451339, 45.86873204, 3536.3),
           (6.90460559, 45.86879467, 3533.8), (6.90466594, 45.86875381, 3534.2), (6.90463596, 45.86873141, 3534.6),
           (6.90464575, 45.86872386, 3534.7), (6.90455857, 45.86865925, 3538.0)]
MNT_GR = Path(__file__).resolve().parent.parent / "donnees" / "gros_rognon_mnt.f32"
MNT_X0, MNT_Z0, MNT_N = 2991.5, 5091.0, 120     # coin nord-ouest dans le repère du jeu, pas de 1 m
MAT_ROCHE = {"roche": {"c": [0.70, 0.57, 0.40], "rug": 0.95}, "roche_grise": {"c": [0.50, 0.48, 0.45], "rug": 0.95},
             "neige": {"c": [0.94, 0.95, 0.98], "rug": 0.9}, "galets_rouges": {"c": [0.55, 0.12, 0.09], "rug": 0.6}}


def extraire_mnt(pack: Path, releve: Path) -> None:
    """Réécrit MNT_GR depuis le MNT au mètre du pack haute définition (_mnt.dat, grille du relevé divisée par 25)."""
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    nx = (int(g["nx"]) - 1) * 25 + 1
    i0, j0 = int(MNT_X0 - g["x0"]), int(MNT_Z0 - g["z0"])
    out = array.array("f")
    with open(pack / "_mnt.dat", "rb") as f:
        for j in range(MNT_N):
            f.seek(((j0 + j) * nx + i0) * 4)
            out.frombytes(f.read(MNT_N * 4))
    MNT_GR.write_bytes(out.tobytes())


def _repere_gr():
    """Repère du coude, celui du moteur : origine au P2 posé par le moteur (abscisse du relevé, décalage latéral calculé
    comme porte.gd), x le long de la corde vers l'Aiguille, z = +X de la ligne (côté de la voie montée)."""
    a, b = projeter(*AVAL), projeter(*AMONT)
    long_ = math.dist(a, b)
    u = ((b[0] - a[0]) / long_, (b[1] - a[1]) / long_)
    lat = (-u[1], u[0])
    la, lo = AVAL
    m_lon = 111320.0 * math.cos(math.radians(la))
    ub = ((AMONT[1] - lo) * m_lon, -(AMONT[0] - la) * 111320.0)
    nb = math.hypot(*ub)
    lat_m = (-ub[1] / nb, ub[0] / nb)

    def x_axe(p):
        w = ((p[1] - lo) * m_lon, -(p[0] - la) * 111320.0)
        return w[0] * lat_m[0] + w[1] * lat_m[1]
    x1, x2 = x_axe(FLAMBEAUX), x_axe(GROS_ROGNON)
    o = (a[0] + u[0] * D_GR + lat[0] * x2, a[1] + u[1] * D_GR + lat[1] * x2)
    pente_av, pente_am = (x2 - x1) / (D_GR - D_APPUI), -x2 / (long_ - D_GR)
    return o, u, lat, pente_av, pente_am


def gros_rognon(releve: Path) -> dict:
    o, u, lat, pente_av, pente_am = _repere_gr()
    cap = math.degrees(math.atan2(u[1], u[0]))

    def monde(x, z):
        return o[0] + u[0] * x + lat[0] * z, o[1] + u[1] * x + lat[1] * z

    def local(w):
        dx, dz = w[0] - o[0], w[1] - o[1]
        return dx * u[0] + dz * u[1], dx * lat[0] + dz * lat[1]

    def zv(s, x):                    # axe de la voie (s = +1 montée, -1 descente)
        return s * VOIE * 0.5 + (pente_av if x < 0.0 else pente_am) * x

    def yc(x):                       # tracteur, altitude
        for (xa, ya), (xb, yb) in zip(PROFIL_GR, PROFIL_GR[1:]):
            if x <= xb:
                return ya + (yb - ya) * min(max((x - xa) / (xb - xa), 0.0), 1.0) + Y_GR_CABLE - Y_GR_CABLE_MOTEUR
        return PROFIL_GR[-1][1] + Y_GR_CABLE - Y_GR_CABLE_MOTEUR

    brut = array.array("f")
    brut.frombytes(MNT_GR.read_bytes())

    def mnt(x, z):
        wx, wz = monde(x, z)
        fx, fz = wx - MNT_X0, wz - MNT_Z0
        i, j = min(max(int(fx), 0), MNT_N - 2), min(max(int(fz), 0), MNT_N - 2)
        a_, b_ = fx - i, fz - j
        return ((brut[j * MNT_N + i] * (1 - a_) + brut[j * MNT_N + i + 1] * a_) * (1 - b_)
                + (brut[(j + 1) * MNT_N + i] * (1 - a_) + brut[(j + 1) * MNT_N + i + 1] * a_) * b_)
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    r25 = array.array("f")
    r25.frombytes((releve / "relief.f32").read_bytes())

    def sol25(x, z):                 # relief du jeu à 25 m, celui qu'on voit sans pack haute définition
        wx, wz = monde(x, z)
        fx, fz = (wx - g["x0"]) / g["pas"], (wz - g["z0"]) / g["pas"]
        i, j = int(fx), int(fz)
        a_, b_ = fx - i, fz - j
        n = int(g["nx"])
        return ((r25[j * n + i] * (1 - a_) + r25[j * n + i + 1] * a_) * (1 - b_)
                + (r25[(j + 1) * n + i] * (1 - a_) + r25[(j + 1) * n + i + 1] * a_) * b_)

    p = Pieces()

    def y(alt):
        return alt - Y_GR_SOL

    def barre(c, b_, r, m):
        p.append(dict(f="barre", c=[round(v, 2) for v in c], b=[round(v, 2) for v in b_], r=r, m=m))

    # 1. rocher émergé : MNT au mètre, un point sur 2 m, raccordé au relief du jeu sur les 8 m du bord ; sous le passage
    #    des cabines (voie ± enveloppe + 2 m), jamais plus haut que 0,6 m sous la caisse la plus basse
    # (bâtiment : emprise de la BD TOPO dans ce repère, de x -13,6 à -5,0, z 2,3 à 16,7 ; toit en gradins d'après les
    #  altitudes de ses sommets ; le rocher fin passe sous ses toits, sinon il les perce — vu au banc_modele)
    CORPS = ((-13.5, -8.8, 2.4, 6.2, 3537.8), (-13.2, -5.2, 6.2, 9.6, 3536.3), (-12.6, -5.1, 9.6, 16.5, 3534.4))
    pas, bord = 2.0, 8.0
    xs = [-40.0 + pas * i for i in range(33)]
    zs = [-26.0 + pas * j for j in range(29)]
    hs, rabotes = [], 0
    for z in zs:
        for x in xs:
            h = mnt(x, z)
            d = min(x - xs[0], xs[-1] - x, z - zs[0], zs[-1] - z)
            if d < bord:
                t = d / bord
                h = sol25(x, z) + (h - sol25(x, z)) * t * t * (3 - 2 * t)
            for x0, x1, z0, z1, toit in CORPS:
                if x0 - pas < x < x1 + pas and z0 - pas < z < z1 + pas:
                    h = min(h, toit - 0.6)
            if SALLE_X0 - pas < x < SALLE_X1 + pas and SALLE_Z0 - pas < z < SALLE_Z1 + pas:
                h = min(h, Y_GR_SOL)
            for s in (-1, 1):
                if abs(z - zv(s, x)) < CAB_DEMI + 2.0 and h > yc(x) - CAB_BAS - GARDE_TRANCHEE:
                    h = yc(x) - CAB_BAS - GARDE_TRANCHEE
                    rabotes += 1
            hs.append(h)
    base = math.floor(min(hs)) - 1.0
    # (relief de la station caché dessous hors du raccord : la tranchée des voies passe sous lui, jusqu'à 7 m)
    p.append(dict(f="relief", c=[round((xs[0] + xs[-1]) / 2, 2), y(base), round((zs[0] + zs[-1]) / 2, 2)], pas=pas,
                  n=[len(xs), len(zs)], h=[round(h - base, 1) for h in hs], m="roche", m_plat="neige", m_variante="roche_grise",
                  percer=list(PERCE)))
    # 2. bâtiment technique, pris dans le rocher jusqu'à 2 m sous son sol
    emp = [local(projeter(la_, lo_)) for lo_, la_, _ in BATI_GR]
    assert all(-14.0 < q[0] < -4.5 and 2.0 < q[1] < 17.0 for q in emp), emp
    bas = y(Y_GR_SOL - 2.0)
    for x0, x1, z0, z1, toit in CORPS[1:]:
        p.boite([(x0 + x1) / 2, bas, (z0 + z1) / 2], [x1 - x0, y(toit) - bas, z1 - z0], "beton")
        p.boite([(x0 + x1) / 2, y(toit), (z0 + z1) / 2], [x1 - x0 + 0.3, 0.25, z1 - z0 + 0.3], "beton", solide=False)
    # (le MNT, qui passe sur le bâtiment, ne le laisse dépasser que de 2 à 4 m : un rang de fenêtres côté Aiguille et
    #  côté nord-est, une porte côté Aiguille)
    p.fenetres([-5.1, y(3532.5), 12.4], 0, 3, 2.3, 1.1, 1.0)
    p.fenetres([-8.85, y(3532.5), 16.5], 90, 3, 2.3, 1.1, 1.0)
    p.boite([-5.16, y(3533.8), 7.6], [0.08, 2.1, 1.0], "acier_sombre", solide=False)
    p.garde_droit((-12.6, 16.6), (-5.1, 16.6), y(3534.65))
    p.garde_droit((-5.0, 9.6), (-5.0, 16.6), y(3534.65))
    # salle des voies : toit, longs pans, pignons percés d'un portail par voie (cabine ± 0,5 m, balancement compris)
    ep = 0.3
    fond = min(yc(SALLE_X0) - CAB_BAS - 1.5, Y_GR_SOL - 2.0)
    sx, sz = (SALLE_X0 + SALLE_X1) / 2, (SALLE_Z0 + SALLE_Z1) / 2
    p.boite([sx, y(SALLE_TOIT - 0.4), sz], [SALLE_X1 - SALLE_X0 + 2 * ep, 0.4, SALLE_Z1 - SALLE_Z0 + 2 * ep], "beton")
    p.boite([sx, y(SALLE_TOIT), sz], [SALLE_X1 - SALLE_X0 + 2 * ep + 0.3, 0.25, SALLE_Z1 - SALLE_Z0 + 2 * ep + 0.3], "beton",
            solide=False)
    for zm in (SALLE_Z0 - ep / 2, SALLE_Z1 + ep / 2):
        p.boite([sx, y(fond), zm], [SALLE_X1 - SALLE_X0 + 2 * ep, SALLE_TOIT - 0.4 - fond, ep], "beton")
    for xm in (SALLE_X0 - ep / 2, SALLE_X1 + ep / 2):
        # (cabine longue de 2,5 m sur une voie en pente : bas et haut pris 1,5 m de part et d'autre du pignon)
        portes = sorted((zv(s_, xm) - CAB_DEMI - 0.5, zv(s_, xm) + CAB_DEMI + 0.5,
                         min(yc(xm - 1.5), yc(xm + 1.5)) - CAB_BAS - GARDE_TRANCHEE,
                         max(yc(xm - 1.5), yc(xm + 1.5)) + CAB_HAUT + 0.5) for s_ in (-1, 1))
        za = SALLE_Z0 - ep
        haut = SALLE_TOIT - 0.4
        for z0, z1, y0, y1 in portes + [(SALLE_Z1 + ep, SALLE_Z1 + ep, haut, haut)]:
            if z0 > za:
                p.boite([xm, y(fond), (za + z0) / 2], [ep, haut - fond, z0 - za], "beton")
            if z1 > z0:
                if y0 > fond:
                    p.boite([xm, y(fond), (z0 + z1) / 2], [ep, y0 - fond, z1 - z0], "beton")
                if y1 < haut:
                    p.boite([xm, y(y1), (z0 + z1) / 2], [ep, haut - y1, z1 - z0], "beton")
            za = z1
    # 3. charpente de déviation au coude (P2) : deux portiques en travers des deux voies, poteaux hors du gabarit des
    #    cabines (±2,1 m de chaque voie), traverses au-dessus des chariots ; console côté intérieur de chaque voie (le bras
    #    en C des cabines est à l'extérieur) portant le sabot du porteur et la batterie de galets rouges du tracteur, le
    #    long de la voie coudée. Le moteur ne dessine plus son pylône générique (pylones_batis).
    portiques = (-5.0, 3.5)
    for xp in portiques:
        zs_p = [zv(s, xp) + e for s in (-1, 1) for e in (-2.1, 2.1)]
        for zp in zs_p:                   # (poteaux du sol de la salle au dessous du toit, qui fait traverse)
            barre([xp, y(Y_GR_SOL - 1.0), zp], [xp, y(SALLE_TOIT - 0.4), zp], 0.2, "acier_gris")
        for s in (-1, 1):
            zi = zv(s, xp) - s * 2.1
            for dy, r in ((DY_PORTEUR - 0.13, 0.07), (-0.45, 0.07)):
                barre([xp, y(yc(xp) + dy), zi], [xp, y(yc(xp) + dy), zv(s, xp) - s * 0.15], r, "acier_sombre")
            # (croix de Saint-André dans le plan des poteaux, sous le gabarit des cabines)
            for e in (-2.1, 2.1):
                ze = zv(s, xp) + e
                barre([xp, y(Y_GR_SOL), ze], [xp, y(yc(xp) - CAB_BAS - 0.8), zv(s, xp) - e], 0.1, "acier_gris")
    for s in (-1, 1):
        # sabot du porteur (dessous, du côté intérieur) et poutre des galets, en deux tronçons de part et d'autre du coude
        for dy, dz, r, m in ((DY_PORTEUR - 0.13, -0.02, 0.08, "acier_sombre"), (-0.45, -0.25, 0.08, "acier_sombre")):
            pts = [portiques[0], 0.0, portiques[1]]
            for xa, xb in zip(pts, pts[1:]):
                barre([xa, y(yc(xa) + dy), zv(s, xa) + s * dz], [xb, y(yc(xb) + dy), zv(s, xb) + s * dz], r, m)
        # galets rouges sous le tracteur, un tous les 0,9 m, axe en travers (vidéos : galets rouges des machineries)
        xg = portiques[0] + 0.5
        while xg < portiques[1] - 0.4:
            zg = zv(s, xg) - s * 0.10
            yg = y(yc(xg) - 0.19)
            barre([xg, yg, zg - 0.07], [xg, yg, zg + 0.07], 0.12, "galets_rouges")
            barre([xg, y(yc(xg) - 0.45), zv(s, xg) - s * 0.25], [xg, yg, zg], 0.03, "acier_sombre")
            xg += 0.9
    # bâti générique du décor (BD TOPO) retiré dans l'emprise du bâtiment
    wx = [projeter(la_, lo_)[0] for lo_, la_, _ in BATI_GR]
    wz = [projeter(la_, lo_)[1] for lo_, la_, _ in BATI_GR]
    print("Gros Rognon : rocher %d × %d points (%d rabotés sous les cabines), base %.0f m ; repère (%.2f, %.2f), cap %.2f°"
          % (len(xs), len(zs), rabotes, base, o[0], o[1], cap))
    return dict(cle="gare_gros_rognon", nom="Gros Rognon (déviation du Panoramic)", x=round(o[0], 2), z=round(o[1], 2),
                y=Y_GR_SOL, cap=round(cap, 3), pieces=p,
                remplace=[[round(min(wx) - 1.5, 1), round(min(wz) - 1.5, 1), round(max(wx) + 1.5, 1), round(max(wz) + 1.5, 1)]])


def main() -> None:
    releve = Path(sys.argv[1]) if len(sys.argv) > 1 else COMPLEMENT.parents[2] / "target" / "releves" / "vallee-de-chamonix"
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in list(MATIERES.items()) + list(MAT_ROCHE.items()):
        d.setdefault("matieres", {}).setdefault(k, v)
    for neuf in (appui_suspendu(), gros_rognon(releve)):
        d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
        print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))
    c = d.setdefault("cables", {}).setdefault(LIGNE, {})
    c["pylones_batis"] = [0, 1]               # appui suspendu, charpente du Gros Rognon
    c["alt_cables"] = [[0, Y_APPUI], [1, Y_GR_CABLE]]     # câble à l'appui : 3489 m (plan) ; au Gros Rognon, ESTIMÉ
    lg = d.setdefault("lignes", {}).setdefault(LIGNE, {})
    lg["hauteurs_pylones"] = "estimer"
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
