"""Gare de départ du téléphérique de l'Aiguille du Midi à Chamonix (premier tronçon, vers le Plan de l'Aiguille), dans
son état après la rénovation de 2009 (volume d'origine gardé, entouré de constructions basses).

D'après des photographies de la façade vers la ligne et du bâtiment d'accès côté place (hors dépôt : références
seulement, rien n'en est copié) :
- tour de gare bardée de bois rouge-brun à lames verticales, rives sombres, toit à un seul pan haut vers la ligne,
  très débordant, sous-face de bois ; grande baie ouverte sur toute la hauteur ;
- dans la baie, portique d'acier sombre à croisillons, passerelle sur la traverse haute et escalier raide entre les
  deux voies ; les cabines entrent par le bas de la baie, le quai se voit au travers ; salles hautes bardées de bois
  au-dessus du passage de chaque quai, coursive et escaliers contre le mur du fond ;
- lettrage rouge-orangé lumineux (allumé la nuit) sur trois lignes : « TÉLÉPHÉRIQUE », « AIGUILLE DU MIDI » en très
  grand, « 3842 m » ;
- ailes basses de part et d'autre : murs de pierre, façade vitrée derrière des lames de bois horizontales, toit plat
  débordant ; devant, deux portiques d'acier inclinés vers la ligne et un parvis dallé ;
- derrière la tour, côté place : bâtiment d'accès bas et large en pierre gris clair, baie vitrée sombre en bandeau,
  très grand toit plat en porte-à-faux à sous-face claire, volume d'angle vitré et bardé de bois avec l'entrée,
  inscriptions de lieu en lettres sombres ; esplanade dallée, bancs, bornes.
Aucun logo, pictogramme ni nom d'exploitant ; inscriptions de lieu en texte simple seulement.
Mesuré : bout aval de la ligne et son axe (relevé de la carte), niveau du quai du jeu (1 031,29 m, sol affiché presque
plat autour : 1 030,8 à 1 031,3 m sur 50 m).
ESTIMÉ (aucun plan) : toutes les cotes — baie de 18 m (les deux voies du jeu sont à 8 m, ESTIMÉ lui aussi), montants
de 1,8 m, égout à 17 m et haut du pan à 19,4 m, corps de 27 m, ailes de 11,5 × 14 m (4,6 m), salles hautes (2 × 11 m,
plancher à 4,2 m), bâtiment d'accès de 54 × 15 m et 7 m de haut, toit débordant de 7 m vers la place, lettrage
(1,1 / 1,8 / 1,4 m), place et sections de la charpente, des passerelles et des portiques.
Le quai, les voies, les cabines et la ligne de service ne bougent pas : rien de plein au gabarit des cabines (|x| > 7 m
dans la baie, escalier à |x| < 0,5 m entre les voies, passerelle au-dessus des chariots). Le moteur ne pose plus que le
quai (réglage « gare_batie » : « aval »).

Usage : python3 outils/complements/batisseurs/gare_aval_aiguille.py (puis outils/completer_station.py).
"""
import json
import math

from montenvers import COMPLEMENT, Pieces, emprise

LIGNE = "tph68_tph_plan_de_l_aiguille"
O = (398.0, -349.1)              # bout aval de la ligne (nez de la gare du jeu)
AMONT = (1534.9, 1486.1)
QUAI = 1031.29                   # niveau du quai du jeu
DEMI_HALLE = 9.0                 # demi-largeur libre : quai du jeu (± 7 m), garde-corps, passage de 2 m le long des murs
MONTANT = 1.8
FOND = 27.0                      # mur du fond, depuis le nez
EGOUT, FAITE = 17.0, 19.4               # toit à un pan : bas au fond (égout), haut vers la ligne
DEBORD = 2.6                     # débord du toit vers la ligne
AILE = dict(l=11.5, z0=2.0, z1=16.0, h=4.6, monte=3.2, gradins=6)   # toit à un pan de 15° (photo), mur en 6 gradins
MEZZ = dict(l=2.0, y=4.2, h=4.0, z0=1.0, z1=12.0)   # salle haute au-dessus du passage du quai, de chaque côté
ACCES = dict(z0=27.6, z1=43.0, demi=27.0, h=7.0, angle=17.0)   # bâtiment d'accès derrière la tour (repère de la gare)
PORTE = (18.0, 22.0)             # portes latérales de la halle, derrière les ailes
MAT = {
    "pierre_sombre": {"c": [0.27, 0.22, 0.20], "rug": 0.95},
    "enduit_creme": {"c": [0.87, 0.83, 0.72], "rug": 0.92},
    "bois_toit": {"c": [0.50, 0.30, 0.20], "rug": 0.85},
    "tole_toit": {"c": [0.36, 0.34, 0.33], "rug": 0.6, "metal": 0.3},
    "acier_gris": {"c": [0.55, 0.56, 0.57], "rug": 0.55, "metal": 0.5},
    "beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9},
    "vitre": {"c": [0.10, 0.14, 0.18], "rug": 0.1, "metal": 0.5},
}


def cap_edifice() -> float:
    """Cap tel que +z de l'édifice aille vers le fond de la gare (à l'opposé de la ligne) et +x en travers."""
    n = math.dist(O, AMONT)
    ux, uz = (AMONT[0] - O[0]) / n, (AMONT[1] - O[1]) / n
    return round(math.degrees(math.atan2(ux, -uz)), 2)


def gare() -> dict:
    p = Pieces()
    W = DEMI_HALLE

    def barre(a, b, r=0.09, m="acier_sombre"):
        p.append(dict(f="barre", c=[round(v, 2) for v in a], b=[round(v, 2) for v in b], r=r, m=m))

    def croix(a, b, h0, h1, r=0.05):
        """Croix de contreventement entre deux poteaux a et b (x, z), de h0 à h1."""
        barre([a[0], h0, a[1]], [b[0], h1, b[1]], r)
        barre([a[0], h1, a[1]], [b[0], h0, b[1]], r)

    # sol de la halle : passages le long des murs (le quai du jeu, ± 7 m, est entre les deux) et fond, de plain-pied
    for s in (-1, 1):
        p.boite([s * (W + 7.0) / 2, -0.6, 7.5], [W - 7.0, 0.6, 17.0], "beton")
    p.boite([0, -0.6, (16.0 + FOND) / 2], [2 * W, 0.6, FOND - 16.0], "beton")
    # toit à un seul pan, haut vers la ligne (photos de face et de trois quarts), débordant : pente de FAITE à EGOUT
    lt, zt = FOND + 0.8 + DEBORD, (FOND + 0.8 - DEBORD) / 2
    wt = 2 * (W + MONTANT) + 1.6
    z_av, z_ar = zt - lt / 2, zt + lt / 2

    def toit_y(z):
        return FAITE - (FAITE - EGOUT) * (z - z_av) / lt

    for s in (-1, 1):
        x = s * (W + 0.3)
        # montant en façade et mur latéral, bardés de bois rouge-brun (lames verticales : rangée de couvre-joints
        # sombres), ouvert par une porte au fond de la halle ; mur en trois tronçons qui suivent la pente du toit
        p.boite([s * (W + MONTANT / 2), -1.0, 0.2], [MONTANT, toit_y(1.6) + 0.8, 2.8], "bois_rouge")
        for z0, z1, y0 in ((1.6, PORTE[0], -1.0), (PORTE[0], PORTE[1], 2.6), (PORTE[1], FOND, -1.0)):
            p.boite([x, y0, (z0 + z1) / 2], [0.6, toit_y(z1) - 0.05 - y0, z1 - z0], "bois_rouge")
        p.fenetres([s * (W + 0.62), 0.0, (1.6 + FOND) / 2], 0.0 if s > 0 else 180.0, 56, 0.45, 0.07, EGOUT - 0.2,
                   "lames_brunes", saillie=0.05)
        p.fenetres([s * (W + MONTANT / 2), 0.0, -1.22], -90.0, 4, 0.45, 0.07, EGOUT, "lames_brunes", saillie=0.05)
        # rive sombre en biais le long du pan, de chaque côté
        barre([s * (wt / 2), FAITE - 0.25, z_av], [s * (wt / 2), EGOUT - 0.25, z_ar], 0.28, "brun_sombre")
        # aile basse : murs de pierre, façade vitrée vers la ligne derrière des lames de bois horizontales, toit plat
        # débordant à rive sombre
        l = AILE["l"]
        xa = s * (W + 0.6 + l / 2)
        za, la = (AILE["z0"] + AILE["z1"]) / 2, AILE["z1"] - AILE["z0"]
        p.boite([xa, -1.0, za], [l, AILE["h"] + 1.0, la], "moellons")
        p.boite([xa, AILE["h"], za - 0.3], [l + 1.2, 0.45, la + 1.8], "brun_sombre")
        p.fenetres([xa, 0.3, AILE["z0"]], -90.0, 5, 2.2, 2.0, 3.6, "vitre", cadre="acier_sombre", saillie=0.12)
        for k in range(9):
            p.boite([xa - s * 0.9, 0.55 + 0.42 * k, AILE["z0"] - 0.45], [l - 1.8, 0.12, 0.25], "lames_brunes", solide=False)
        p.boite([s * (W + 0.6 + l - 0.6), -1.0, AILE["z0"] - 0.4], [1.2, AILE["h"] + 1.0, 1.2], "moellons")
        # salle haute en encorbellement dans la baie, au-dessus du passage, vitrée vers le quai, bardée de bois
        xs = s * (W - MEZZ["l"] / 2)
        zs, ls = (MEZZ["z0"] + MEZZ["z1"]) / 2, MEZZ["z1"] - MEZZ["z0"]
        p.boite([xs, MEZZ["y"], zs], [MEZZ["l"], MEZZ["h"], ls], "bois_rouge")
        p.fenetres([s * (W - MEZZ["l"]), MEZZ["y"] + 1.4, zs], 180.0 if s > 0 else 0.0, 4, 3.0, 2.2, 1.6, "vitre",
                   cadre="acier_sombre", saillie=0.1)
        # coursive le long du mur, du palier de l'escalier à la salle haute, au-dessus des portes latérales
        zc0, zc1 = MEZZ["z1"], FOND - 2.4
        p.boite([s * (W - 0.7), MEZZ["y"] - 0.3, (zc0 + zc1) / 2], [1.4, 0.3, zc1 - zc0], "platelage")
        p.garde_droit((s * (W - 1.4), zc0), (s * (W - 1.4), zc1), MEZZ["y"], "acier_sombre")
        # escalier contre le mur du fond, du centre de la halle à la coursive (marches de 0,3 m, ESTIMÉES)
        nm = int(round(MEZZ["y"] / 0.3))
        foulee = (W - 1.4 - 1.0) / nm
        for k in range(nm):
            xk = s * (1.0 + foulee * (k + 0.5))
            p.boite([xk, 0.0, FOND - 1.5], [foulee + 0.02, 0.3 * (k + 1), 1.6], "beton")
        p.boite([s * (W - 0.7), 0.0, FOND - 1.5], [1.4, MEZZ["y"], 1.6], "beton")
        barre([s * 1.0, 1.05, FOND - 2.3], [s * (W - 1.4), MEZZ["y"] + 1.05, FOND - 2.3], 0.03)
        # garde-corps au bord du quai, devant le passage
        p.garde_droit((s * 7.2, 0.4), (s * 7.2, 6.0), 0.0, "acier_sombre")
        # parvis de plain-pied devant l'aile et le portique
        xp0, xp1 = s * 7.4, s * (W + 0.6 + l + 0.5)
        p.boite([(xp0 + xp1) / 2, -1.0, -3.5], [abs(xp1 - xp0), 1.0, 11.0], "dalles")
        p.garde_droit((xp0, -9.0), (xp1, -9.0), 0.0, "acier_sombre")
        # auvent du quai couvert : prolonge la salle haute au-dessus du passage, jusqu'au portique
        p.boite([s * (W - 0.4), MEZZ["y"] + MEZZ["h"] - 0.25, (MEZZ["z0"] - 3.5) / 2], [2.6, 0.25, MEZZ["z0"] + 3.5],
                "brun_sombre", solide=False)
    # mur du fond, bardé comme les côtés, jusque sous le pan
    p.boite([0, -1.0, FOND + 0.3], [2 * W + 1.2, toit_y(FOND + 0.6) - 0.05 + 1.0, 0.6], "bois_rouge")
    p.fenetres([0, 0.0, FOND + 0.62], 90.0, 46, 0.45, 0.07, EGOUT - 0.3, "lames_brunes", saillie=0.05)
    # pan du toit (pièce « relief » au pas de 2 m, dessinée seule) ; sous-face de bois au-dessus de la halle et sous le
    # débord ; rive sombre devant
    nx, nz = int(math.ceil(wt / 2.0)) + 1, int(math.ceil(lt / 2.0)) + 1
    h = []
    for j in range(nz):
        zj = zt - (nz - 1) + 2.0 * j
        h += [round(toit_y(zj), 2)] * nx
    p.append(dict(f="relief", c=[0.0, 0.0, round(zt, 2)], pas=2.0, n=[nx, nz], h=h, m="tole_toit", solide=False))
    p.boite([0, EGOUT - 0.18, zt], [wt, 0.18, lt], "bois_toit", solide=False)
    p.boite([0, toit_y(z_av + 1.5) - 0.45, z_av + 1.5], [wt, 0.12, 3.0], "bois_toit", solide=False)
    p.boite([0, FAITE - 0.75, z_av - 0.1], [wt + 0.6, 0.7, 0.3], "brun_sombre", solide=False)
    # portique d'acier sombre dans la baie (sans collision : rien de plein au gabarit des cabines)
    for z in (0.4, 4.4):
        # palée centrale entre les deux voies, palées de rive le long des murs
        for x in (-1.1, 1.1, -(W - 0.5), W - 0.5):
            barre([x, 0, z], [x, 13.0, z], 0.14)
        croix((-1.1, z), (1.1, z), 0.3, 4.5)
        croix((-1.1, z), (1.1, z), 4.7, 8.8)
        for y in (4.6, 9.0, 13.0):
            barre([-1.1, y, z], [1.1, y, z])
        for y in (10.6, 13.0):
            barre([-(W - 0.5), y, z], [W - 0.5, y, z], 0.16)
        for s in (-1, 1):
            croix((s * 1.1, z), (s * (W - 0.5), z), 10.7, 12.9)
    for x in (-1.1, 1.1, -(W - 0.5), W - 0.5):
        for y in (4.6, 9.0, 13.0):
            barre([x, y, 0.4], [x, y, 4.4])
        croix((x, 0.4), (x, 4.4), 9.1, 12.9)
    # passerelle de visite sur la traverse haute, au-dessus des câbles, et son garde-corps
    p.boite([0, 13.1, 2.4], [2 * W - 1.0, 0.12, 4.4], "acier_sombre", solide=False)
    for z in (0.3, 4.5):
        barre([-(W - 0.5), 14.2, z], [W - 0.5, 14.2, z], 0.035)
    # escalier raide entre les deux voies (|x| < 0,5 m), du sol de la halle à la passerelle
    ne, z_bas = 16, 15.0
    for s in (-1, 1):
        barre([s * 0.5, 0.0, z_bas], [s * 0.5, 13.1, 4.4], 0.06)
    for k in range(ne):
        yk = 13.1 * (k + 1) / (ne + 1)
        zk = z_bas - (z_bas - 4.4) * (k + 1) / (ne + 1)
        p.boite([0, yk - 0.05, zk], [1.0, 0.05, 0.35], "acier_sombre", solide=False)
    # poutres des sabots au-dessus de chaque voie, pendues aux traverses hautes, et butons vers le fond
    for s in (-1, 1):
        barre([s * 4.0, 10.6, -1.6], [s * 4.0, 10.6, 9.0], 0.20)
        barre([s * 4.0, 10.6, 9.0], [s * 4.0, 13.0, 15.0], 0.12)
        barre([s * (W - 0.5), 13.0, 4.4], [s * (W - 0.5), 16.8, 12.0], 0.10)
    # deux portiques d'acier inclinés vers la ligne, devant les montants, et leur bras tubulaire jusqu'à la baie
    for s in (-1, 1):
        xi, xe = s * (W + 0.4), s * (W + 3.6)
        for x in (xi, xe):
            barre([x, 0, -4.0], [x, 9.5, -7.0], 0.13)
        for hh in (3.2, 6.4, 9.5):
            z = -4.0 - 3.0 * hh / 9.5
            barre([xi, hh, z], [xe, hh, z], 0.08)
        for h0, h1 in ((0.2, 3.2), (3.2, 6.4), (6.4, 9.5)):
            z0, z1 = -4.0 - 3.0 * h0 / 9.5, -4.0 - 3.0 * h1 / 9.5
            barre([xi, h0, z0], [xe, h1, z1], 0.045)
            barre([xi, h1, z1], [xe, h0, z0], 0.045)
        barre([(xi + xe) / 2, 9.5, -7.0], [s * (W - 0.3), 15.5, -1.4], 0.07)
        for x in (xi, xe):
            p.boite([x, -0.4, -4.0], [0.8, 0.6, 0.8], "beton")
    # lettrage en relief rouge-orangé, lumineux la nuit, sur trois lignes au-dessus de la baie, lisible depuis la ligne
    # (texte des photos de la façade ; hauteurs ESTIMÉES ; aucun logo ni nom d'exploitant)
    orange = [1.0, 0.33, 0.10]
    for t, y, hl in (("TÉLÉPHÉRIQUE", EGOUT - 1.3, 1.1), ("AIGUILLE DU MIDI", EGOUT - 3.6, 1.8), ("3842 m", EGOUT - 5.5, 1.4)):
        p.append(dict(f="texte", c=[0.0, round(y, 2), -0.35], t=t, vers=-90.0, h=hl, couleur=orange, lumineux=True,
                      m="acier_sombre"))
    # bandeau sombre derrière les lettres (traverse de la charpente, pleine en façade)
    p.boite([0, EGOUT - 6.1, -0.15], [2 * W - 1.0, toit_y(0.0) - 0.4 - (EGOUT - 6.1), 0.2], "tole_toit", solide=False)
    acces(p)
    cap = cap_edifice()
    a = math.radians(cap)

    def centre(t):
        """Point de l'axe, t m derrière le nez (repère du jeu)."""
        return (O[0] - math.sin(a) * t, O[1] + math.cos(a) * t)

    # (rectangles retirés du bâti générique : gare et ailes ; bâtiment d'accès et début de l'esplanade)
    return dict(cle="gare_aval_aiguille_midi", nom="Gare de départ du téléphérique de l'Aiguille du Midi",
                x=O[0], z=O[1], y=QUAI, cap=cap, pieces=p,
                remplace=[emprise(centre(11.0), cap, 2 * (W + 0.6 + AILE["l"]) + 2.0, 36.0),
                          emprise(centre(ACCES["z0"] + 13.0), cap, 2 * ACCES["demi"] + 8.0, 26.0)])


def acces(p: Pieces) -> None:
    """Bâtiment d'accès côté place, derrière la tour (photo prise de l'esplanade, la ligne monte dans l'axe au-dessus du
    toit) : corps bas de pierre gris clair à baie vitrée sombre en bandeau, très grand toit plat en porte-à-faux à
    sous-face claire, volume d'angle vitré et bardé de bois avec l'entrée (à droite vu de la place, +x), esplanade
    dallée, bancs, bornes ; inscriptions de lieu en lettres sombres, sans logo ni pictogramme. Cotes ESTIMÉES."""
    z0, z1, d, hc = ACCES["z0"], ACCES["z1"], ACCES["demi"], ACCES["h"]
    xd = ACCES["angle"]                                   # début du volume d'angle
    zc = (z0 + z1) / 2
    p.boite([(-d + xd) / 2, -1.5, zc], [d + xd, hc + 1.5, z1 - z0], "granit_gris")
    p.boite([(-d + xd) / 2 - 2.0, 0.6, z1 + 0.06], [d + xd - 10.0, 2.7, 0.12], "vitre", solide=False)
    # volume d'angle : vitré en bas (entrée), lames de bois horizontales en haut
    p.boite([(xd + d) / 2, -1.5, zc + 0.5], [d - xd, hc + 2.0, z1 - z0 + 1.0], "lames_brunes")
    p.boite([(xd + d) / 2, 0.0, z1 + 1.06], [d - xd - 0.6, 3.6, 0.1], "vitre", solide=False)
    p.boite([(xd + d) / 2 - 1.5, 0.0, z1 + 1.12], [2.4, 2.6, 0.08], "brun_sombre", solide=False)
    for k in range(6):
        p.boite([(xd + d) / 2, 3.9 + 0.45 * k, z1 + 1.12], [d - xd - 0.4, 0.14, 0.1], "bois_rouge", solide=False)
    # toit plat en porte-à-faux : dalle fine, débord de 7 m vers la place et de 4 m sur les côtés, sous-face claire
    p.boite([0, hc + 0.6, (z0 + z1 + 7.0) / 2], [2 * d + 8.0, 0.55, z1 - z0 + 7.0 + 1.0], "blanc_gris")
    p.boite([0, hc + 0.6, z0 - 0.5], [2 * d + 8.0, 0.6, 1.0], "blanc_gris")
    p.boite([0, hc, zc], [2 * d, 0.6, z1 - z0], "blanc_gris")
    # inscriptions de lieu, lettres sombres au-dessus de la baie (vers la place)
    sombre = [0.16, 0.15, 0.14]
    for t, y, hl in (("Chamonix Mont-Blanc", 5.9, 0.38), ("L'Aiguille du Midi", 5.05, 0.75),
                     ("Téléphérique de l'Aiguille du Midi", 4.35, 0.36), ("1035 – 3842 m", 3.8, 0.32)):
        p.append(dict(f="texte", c=[-6.0, y, round(z1 + 0.05, 2)], t=t, vers=90.0, h=hl, couleur=sombre, m="granit_gris"))
    # esplanade dallée devant, bancs le long de la façade, bornes au bord
    p.boite([0, -1.2, z1 + 14.0], [2 * d + 16.0, 1.2, 28.0], "dalles")
    for k in range(8):
        p.boite([-d + 6.0 + 4.2 * k, 0.0, z1 + 1.6], [2.2, 0.45, 0.6], "brun_sombre")
    for k in range(5):
        p.cyl([-d + 4.0 + (2 * d - 8.0) * k / 4, 0.0, z1 + 9.0], 0.18, 0.9, "acier_sombre")


SOURCE = (" Gare de départ du téléphérique de l'Aiguille du Midi (Chamonix), état d'après la rénovation de 2009 :"
          " tour bardée de bois rouge-brun à toit à un pan débordant, portique d'acier sombre, passerelle et escalier dans"
          " la baie, lettrage rouge-orangé lumineux sur trois lignes, ailes basses de pierre et de lames de bois, bâtiment"
          " d'accès côté place à grand toit plat en porte-à-faux et esplanade ; d'après des photographies (références hors"
          " dépôt) ; inscriptions de lieu en texte simple, sans logo ; toutes les cotes ESTIMÉES.")


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    neuf = gare()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    d.setdefault("cables", {}).setdefault(LIGNE, {})["gare_batie"] = "aval"
    if SOURCE not in d.get("sources", ""):
        d["sources"] = d.get("sources", "") + SOURCE
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    print("%-28s %3d pièces, cap %.2f°, emprise retirée %s" % (neuf["cle"], len(neuf["pieces"]), neuf["cap"], neuf["remplace"]))


if __name__ == "__main__":
    main()
