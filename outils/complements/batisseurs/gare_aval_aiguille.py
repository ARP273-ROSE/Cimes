"""Gare de départ du téléphérique de l'Aiguille du Midi à Chamonix (premier tronçon, vers le Plan de l'Aiguille).

Silhouette d'après une photographie de la façade avant (prise de face, hors dépôt : référence seulement, rien n'en est
copié) : haut corps à pignon, toit à deux pans de faible pente débordant vers la ligne, sous-face en bois ; deux
montants de maçonnerie sombre de part et d'autre d'une grande baie ouverte sur toute la hauteur ; dans la baie, une
charpente d'acier gris (portiques, croix de contreventement) porte les sabots et les câbles, les cabines sortent par
le bas de la baie ; de chaque côté, une aile basse à l'enduit crème sous un toit de faible pente ; devant, deux
portiques d'acier inclinés vers la ligne. Inscriptions en texte simple seulement (nom de la ligne, altitudes de départ et
d'arrivée), sans logo ni nom d'exploitant.
Mesuré : bout aval de la ligne et son axe (relevé de la carte), niveau du quai du jeu (1 031,29 m, sol affiché presque
plat autour : 1 030,8 à 1 031,3 m sur 50 m).
ESTIMÉS (aucun plan ; proportions lues sur la photographie, puis élargies : les deux voies du jeu sont à 8 m l'une de
l'autre, ESTIMÉ lui aussi, la baie doit laisser passer les deux cabines) : toutes les cotes — largeur de la baie (18 m),
montants (1,8 m), égout (17 m) et faîte (19,8 m), profondeur du corps (27 m), ailes (11,5 × 14 m, 4,6 m à l'égout),
place et sections de la charpente et des portiques, portes latérales au fond de la halle.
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
AILE = dict(l=11.5, z0=2.0, z1=16.0, h=4.6)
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
        # aile basse à l'enduit crème, toit de faible pente, bandeau de fenêtres vers la ligne
        xa = s * (W + 0.6 + AILE["l"] / 2)
        za, la = (AILE["z0"] + AILE["z1"]) / 2, AILE["z1"] - AILE["z0"]
        p.boite([xa, -1.0, za], [AILE["l"], AILE["h"] + 1.0, la], "enduit_creme")
        p.toit([xa, AILE["h"], za], [AILE["l"] + 1.0, 1.3, la + 1.2], [(AILE["l"] + 1.0) / 2, 0.0], "tole_toit")
        p.fenetres([xa, 1.4, AILE["z0"]], -90.0, 4, 2.4, 1.3, 1.5, "vitre")
    # mur du fond et son pignon (trois assises en retrait sous le toit)
    p.boite([0, -1.0, FOND + 0.3], [2 * W + 1.2, EGOUT + 1.0, 0.6], "pierre_sombre")
    for k in range(3):
        h = (FAITE - EGOUT) / 3
        p.boite([0, EGOUT + k * h, FOND + 0.3], [(2 * W + 1.2) * (1 - (k + 0.5) / 3), h, 0.6], "pierre_sombre")
    # toit à deux pans, faîte dans l'axe de la ligne, débordant vers la ligne ; sous-face en bois
    lt, zt = FOND + 0.8 + DEBORD, (FOND + 0.8 - DEBORD) / 2
    wt = 2 * (W + MONTANT) + 1.6
    p.boite([0, EGOUT - 0.18, zt], [wt, 0.18, lt], "bois_toit", solide=False)
    p.toit([0, EGOUT, zt], [wt, FAITE - EGOUT, lt], [wt / 2, 0.0], "tole_toit")
    for k in range(4):
        # (le moteur ferme le pignon dans la matière du toit : habillage de bois devant, en quatre assises)
        h = (FAITE - EGOUT) / 4
        p.boite([0, EGOUT + k * h, zt - lt / 2 - 0.06], [wt * (1 - (k + 0.5) / 4), h, 0.1], "bois_toit", solide=False)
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
          " (nom, altitudes), sans logo ; toutes"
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
