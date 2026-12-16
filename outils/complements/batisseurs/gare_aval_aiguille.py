"""Gare de départ du téléphérique de l'Aiguille du Midi à Chamonix (premier tronçon, vers le Plan de l'Aiguille).

Silhouette d'après une photographie de la façade avant (prise de face, hors dépôt : référence seulement, rien n'en est
copié) : haut corps à pignon, toit à deux pans de faible pente débordant vers la ligne, sous-face en bois ; deux
montants de maçonnerie sombre de part et d'autre d'une grande baie ouverte sur toute la hauteur ; dans la baie, une
charpente d'acier gris (portiques, croix de contreventement) porte les sabots et les câbles, les cabines sortent par
le bas de la baie ; de chaque côté, une aile basse à l'enduit crème sous un toit à un seul pan (haut contre le corps,
bas vers l'extérieur) ; dans la baie, au-dessus du passage de chaque quai, une salle haute crème en encorbellement ;
devant, deux portiques d'acier inclinés vers la ligne, garde-corps verts au bord du quai. Inscriptions en texte simple seulement (nom de la ligne, altitudes de départ et
d'arrivée), sans logo ni nom d'exploitant.
Mesuré : bout aval de la ligne et son axe (relevé de la carte), niveau du quai du jeu (1 031,29 m, sol affiché presque
plat autour : 1 030,8 à 1 031,3 m sur 50 m).
ESTIMÉS (aucun plan ; proportions lues sur la photographie, puis élargies : les deux voies du jeu sont à 8 m l'une de
l'autre, ESTIMÉ lui aussi, la baie doit laisser passer les deux cabines) : toutes les cotes — largeur de la baie (18 m),
montants (1,8 m), égout (17 m) et faîte (19,8 m), profondeur du corps (27 m), ailes (11,5 × 14 m, 4,6 m à l'égout),
place et sections de la charpente et des portiques, portes latérales au fond de la halle ; ajoutés le 16/12/2026 : pan
des ailes (15°, 3,2 m de montée), façade vitrée des ailes vers la ligne (mur-rideau de 3,6 m), salles hautes (2 × 11 m,
plancher à 4,2 m) couvrant le passage du quai et prolongées d'un auvent, coursive et escalier contre le mur du fond
(marches de 0,3 m), parvis dallé de plain-pied devant les ailes. Le quai, les voies, les cabines et la ligne de service
ne bougent pas : tout est hors du gabarit des cabines (|x| > 7 m dans la baie).
Le moteur ne pose plus que le quai (réglage « gare_batie » : « aval ») ; la halle est vide au gabarit des cabines et
des câbles (rien de plein entre les montants, charpente sans collision).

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
EGOUT, FAITE = 17.0, 19.8
DEBORD = 2.6                     # débord du toit vers la ligne
AILE = dict(l=11.5, z0=2.0, z1=16.0, h=4.6, monte=3.2, gradins=6)   # toit à un pan de 15° (photo), mur en 6 gradins
MEZZ = dict(l=2.0, y=4.2, h=4.0, z0=1.0, z1=12.0)   # salle haute au-dessus du passage du quai, de chaque côté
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

    def barre(a, b, r=0.09, m="acier_gris"):
        p.append(dict(f="barre", c=[round(v, 2) for v in a], b=[round(v, 2) for v in b], r=r, m=m))

    def croix(a, b, h0, h1, r=0.05):
        """Croix de contreventement entre deux poteaux a et b (x, z), de h0 à h1."""
        barre([a[0], h0, a[1]], [b[0], h1, b[1]], r)
        barre([a[0], h1, a[1]], [b[0], h0, b[1]], r)

    # sol de la halle : passages le long des murs (le quai du jeu, ± 7 m, est entre les deux) et fond, de plain-pied
    for s in (-1, 1):
        p.boite([s * (W + 7.0) / 2, -0.6, 7.5], [W - 7.0, 0.6, 17.0], "beton")
    p.boite([0, -0.6, (16.0 + FOND) / 2], [2 * W, 0.6, FOND - 16.0], "beton")
    for s in (-1, 1):
        x = s * (W + 0.3)
        # montant de maçonnerie en façade, puis mur latéral, ouvert par une porte au fond de la halle
        p.boite([s * (W + MONTANT / 2), -1.0, 0.2], [MONTANT, EGOUT + 1.0, 2.8], "pierre_sombre")
        p.boite([x, -1.0, (1.6 + PORTE[0]) / 2], [0.6, EGOUT + 1.0, PORTE[0] - 1.6], "pierre_sombre")
        p.boite([x, -1.0, (PORTE[1] + FOND) / 2], [0.6, EGOUT + 1.0, FOND - PORTE[1]], "pierre_sombre")
        p.boite([x, 2.6, (PORTE[0] + PORTE[1]) / 2], [0.6, EGOUT - 2.6, PORTE[1] - PORTE[0]], "pierre_sombre")
        # aile basse à l'enduit crème sous un toit à un seul pan, haut contre le corps, bas vers l'extérieur (photo) ;
        # mur du pignon en gradins sous le pan, rives de bois en biais devant et derrière
        x0a, l = s * (W + 0.6), AILE["l"]
        xa = s * (W + 0.6 + l / 2)
        za, la = (AILE["z0"] + AILE["z1"]) / 2, AILE["z1"] - AILE["z0"]
        p.boite([xa, -1.0, za], [l, AILE["h"] + 1.0, la], "enduit_creme")
        n = AILE["gradins"]
        for k in range(n):
            # (largeur telle que le haut du gradin reste 5 cm sous le pan, qui fait 12,5 m)
            lk = 12.5 * (AILE["monte"] - 0.25 - (k + 1) * AILE["monte"] / n) / AILE["monte"]
            if lk < 0.5:
                break
            p.boite([x0a + s * lk / 2, AILE["h"] + k * AILE["monte"] / n, za], [lk, AILE["monte"] / n, la], "enduit_creme")
        # pan du toit : nappe de 2 × NZ points au pas de 2,5 m (pièce « relief », dessinée seule, sans collision)
        nz = int(round((la + 1.6) / 2.5)) + 1
        bas, haut = AILE["h"] - 0.2, AILE["h"] + AILE["monte"] - 0.2
        lt_a = 2.5 * 5                                  # 12,5 m : débord de 1 m vers l'extérieur
        h = []
        for j in range(nz):
            for i in range(6):
                u = i / 5 if s > 0 else 1 - i / 5        # 0 contre le corps, 1 au bord extérieur
                h.append(round(haut - (haut - bas) * u, 2))
        p.append(dict(f="relief", c=[round(x0a + s * lt_a / 2, 2), 0.0, round(za, 2)], pas=2.5, n=[6, nz], h=h,
                      m="tole_toit", solide=False))
        for zr in (za - 2.5 * (nz - 1) / 2, za + 2.5 * (nz - 1) / 2):
            barre([x0a, haut + 0.05, zr], [x0a + s * lt_a, bas + 0.05, zr], 0.22, "bois_toit")
        # façade vitrée du hall, vers la ligne : mur-rideau sur toute la hauteur de l'aile, meneaux d'acier
        p.fenetres([xa, 0.3, AILE["z0"]], -90.0, 5, 2.2, 2.0, 3.6, "verre", cadre="acier_sombre", saillie=0.12)
        # salle haute en encorbellement dans la baie, au-dessus du passage, vitrée vers le quai (photo : volume
        # crème à affiches au-dessus du quai de droite, même chose à gauche) ; elle couvre le passage du quai
        xs = s * (W - MEZZ["l"] / 2)
        zs, ls = (MEZZ["z0"] + MEZZ["z1"]) / 2, MEZZ["z1"] - MEZZ["z0"]
        p.boite([xs, MEZZ["y"], zs], [MEZZ["l"], MEZZ["h"], ls], "enduit_creme")
        p.fenetres([s * (W - MEZZ["l"]), MEZZ["y"] + 1.4, zs], 180.0 if s > 0 else 0.0, 4, 3.0, 2.2, 1.6, "verre",
                   cadre="acier_sombre", saillie=0.1)
        # panneau d'affichage uni (sans image ni texte) sur la face de la salle tournée vers la ligne
        p.boite([xs, MEZZ["y"] + 1.2, MEZZ["z0"] - 0.08], [MEZZ["l"] - 0.6, 2.6, 0.08], "verre_bleu", solide=False)
        # coursive le long du mur, du palier de l'escalier à la salle haute, au-dessus des portes latérales
        zc0, zc1 = MEZZ["z1"], FOND - 2.4
        p.boite([s * (W - 0.7), MEZZ["y"] - 0.3, (zc0 + zc1) / 2], [1.4, 0.3, zc1 - zc0], "platelage")
        p.garde_droit((s * (W - 1.4), zc0), (s * (W - 1.4), zc1), MEZZ["y"], "treillis_vert")
        # escalier contre le mur du fond, du centre de la halle à la coursive (marches de 0,3 m, ESTIMÉES)
        nm = int(round(MEZZ["y"] / 0.3))
        foulee = (W - 1.4 - 1.0) / nm
        for k in range(nm):
            xk = s * (1.0 + foulee * (k + 0.5))
            p.boite([xk, 0.0, FOND - 1.5], [foulee + 0.02, 0.3 * (k + 1), 1.6], "beton")
        p.boite([s * (W - 0.7), 0.0, FOND - 1.5], [1.4, MEZZ["y"], 1.6], "beton")
        barre([s * 1.0, 1.05, FOND - 2.3], [s * (W - 1.4), MEZZ["y"] + 1.05, FOND - 2.3], 0.03, "treillis_vert")
        for k in range(0, nm + 1, 3):
            xk = s * (1.0 + foulee * k)
            barre([xk, 0.3 * k, FOND - 2.3], [xk, 0.3 * k + 1.05, FOND - 2.3], 0.025, "treillis_vert")
        # garde-corps vert au bord du quai, devant le passage (photo)
        p.garde_droit((s * 7.2, 0.4), (s * 7.2, 6.0), 0.0, "treillis_vert")
        # parvis de plain-pied devant l'aile et le portique : dalle au niveau du quai, rebord de béton
        xp0, xp1 = s * 7.4, s * (W + 0.6 + l + 0.5)
        p.boite([(xp0 + xp1) / 2, -0.6, -3.5], [abs(xp1 - xp0), 0.6, 11.0], "dalles")
        p.garde_droit((xp0, -9.0), (xp1, -9.0), 0.0, "treillis_vert")
        # auvent du quai couvert : prolonge la salle haute au-dessus du passage, jusqu'au portique
        p.boite([s * (W - 0.4), MEZZ["y"] + MEZZ["h"] - 0.25, (MEZZ["z0"] - 3.5) / 2], [2.6, 0.25, MEZZ["z0"] + 3.5],
                "tole_toit", solide=False)
    # mur du fond et son pignon triangulaire (pièce « toit » de 0,6 m d'épaisseur, faîte au milieu)
    p.boite([0, -1.0, FOND + 0.3], [2 * W + 1.2, EGOUT + 1.0, 0.6], "pierre_sombre")
    p.toit([0, EGOUT, FOND + 0.3], [2 * W + 1.2, FAITE - EGOUT - 0.05, 0.6], [W + 0.6, 0.0], "pierre_sombre")
    # toit à deux pans, faîte dans l'axe de la ligne, débordant vers la ligne ; sous-face en bois
    lt, zt = FOND + 0.8 + DEBORD, (FOND + 0.8 - DEBORD) / 2
    wt = 2 * (W + MONTANT) + 1.6
    p.boite([0, EGOUT - 0.18, zt], [wt, 0.18, lt], "bois_toit", solide=False)
    p.toit([0, EGOUT, zt], [wt, FAITE - EGOUT, lt], [wt / 2, 0.0], "tole_toit")
    # (le moteur ferme le pignon dans la matière du toit : habillage de bois devant, triangle de 0,12 m, et planche de
    # rive en biais sur chaque rampant)
    p.toit([0, EGOUT - 0.18, zt - lt / 2 - 0.07], [wt + 0.1, FAITE - EGOUT + 0.2, 0.12], [wt / 2 + 0.05, 0.0], "bois_toit",
           solide=False)
    for s in (-1, 1):
        barre([s * (wt / 2 + 0.05), EGOUT - 0.1, zt - lt / 2 - 0.1], [0.0, FAITE + 0.02, zt - lt / 2 - 0.1], 0.2, "bois_toit")
    # charpente d'acier dans la baie (sans collision : rien de plein au gabarit des cabines)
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
        for h in (3.2, 6.4, 9.5):
            z = -4.0 - 3.0 * h / 9.5
            barre([xi, h, z], [xe, h, z], 0.08)
        for h0, h1 in ((0.2, 3.2), (3.2, 6.4), (6.4, 9.5)):
            z0, z1 = -4.0 - 3.0 * h0 / 9.5, -4.0 - 3.0 * h1 / 9.5
            barre([xi, h0, z0], [xe, h1, z1], 0.045)
            barre([xi, h1, z1], [xe, h0, z0], 0.045)
        barre([(xi + xe) / 2, 9.5, -7.0], [s * (W - 0.3), 15.5, -1.4], 0.07, "enduit_creme")
        for x in (xi, xe):
            p.boite([x, -0.4, -4.0], [0.8, 0.6, 0.8], "beton")
    # inscriptions en texte simple sur la traverse de façade, au-dessus de la baie, lisibles depuis la ligne (lettres
    # rouges comme sur la photographie ; texte, hauteur et place ESTIMÉS ; aucun logo ni nom d'exploitant)
    rouge = [0.78, 0.10, 0.08]
    for t, y, h in (("TÉLÉPHÉRIQUE", EGOUT - 1.0, 1.0), ("AIGUILLE DU MIDI", EGOUT - 2.6, 1.4), ("3842 m", EGOUT - 4.3, 1.2)):
        p.append(dict(f="texte", c=[0.0, round(y, 2), -0.35], t=t, vers=-90.0, h=h, couleur=rouge, m="acier_gris"))
    # départ, intermédiaire et arrivée, en petits caractères clairs sous l'altitude
    p.append(dict(f="texte", c=[0.0, round(EGOUT - 5.6, 2), -0.35], t="Départ 1035 m · Plan de l'Aiguille 2317 m · Arrivée 3842 m",
                  vers=-90.0, h=0.35, couleur=[0.93, 0.92, 0.88], m="acier_gris"))
    # bandeau sombre derrière les lettres (traverse de la charpente, pleine en façade)
    p.boite([0, EGOUT - 6.1, -0.15], [2 * W - 1.0, 5.9, 0.2], "tole_toit", solide=False)
    cap = cap_edifice()
    a = math.radians(cap)
    # (centre du rectangle retiré du bâti générique : 9 m derrière le nez, ailes comprises)
    c = (O[0] - math.sin(a) * 11.0, O[1] + math.cos(a) * 11.0)
    return dict(cle="gare_aval_aiguille_midi", nom="Gare de départ du téléphérique de l'Aiguille du Midi",
                x=O[0], z=O[1], y=QUAI, cap=cap, pieces=p,
                remplace=[emprise(c, cap, 2 * (W + 0.6 + AILE["l"]) + 2.0, 36.0)])


SOURCE = (" Gare de départ du téléphérique de l'Aiguille du Midi (Chamonix) : silhouette d'après une photographie de la"
          " façade (référence hors dépôt) — pignon, toit débordant à sous-face de bois, deux montants de maçonnerie sombre,"
          " baie ouverte, charpente d'acier, ailes basses, deux portiques inclinés ; inscriptions en texte simple"
          " (nom, altitudes), sans logo ; ailes à toit d'un seul pan et façade vitrée, salles hautes au-dessus du passage"
          " des quais, auvent, coursive et escalier au fond de la halle, parvis ; toutes"
          " les cotes ESTIMÉES (baie élargie à l'écart des voies du jeu, 8 m, lui-même estimé).")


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
