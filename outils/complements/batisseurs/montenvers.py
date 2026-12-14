#!/usr/bin/env python3
"""Édifices du chemin de fer du Montenvers, écrits dans outils/complements/vallee-de-chamonix.json (clés « matieres »,
« edifices » ; les édifices d'autres clés sont gardés).

    python outils/complements/batisseurs/montenvers.py

En haut (1 913 m) : Grand Hôtel du Montenvers et sa véranda, ancien hôtel (1840), Temple de la Nature, gare d'arrivée
(trois corps à toits en croupe, verrière sur la voie). En bas : gare de Chamonix-Montenvers (bâtiment voyageurs à pavillon
central, halle des quais, remise des rames, atelier).

Sources :
- emprises et orientation : BD TOPO de l'IGN (licence ouverte), noms d'OpenStreetMap ;
- hauteurs d'égout et de faîtage, niveaux du sol : relevé LiDAR HD de l'IGN au mètre (MNT + hauteur du sursol, pack haute
  définition de la station), rectangle de chaque emprise, bande de 2 m le long des murs pour l'égout, 97e centile pour le
  faîtage ;
- aspect (granit en pierre de taille, volets rouges, toit de zinc en croupe, véranda vitrée sous terrasse ; enduit beige,
  chaînes d'angle et encadrements de granit, pavillon central à toit débordant de la gare d'en bas ; pignon en escalier et
  verrière de la gare d'en haut) : photographies publiques de Wikimedia Commons et Wikipédia (« Grand Hôtel du
  Montenvers » : cinq niveaux à flanc de montagne, toit à deux croupes, façade principale vers la Mer de Glace).
ESTIMÉ : nombre et pas des fenêtres, hauteur des étages, débords de toit, lucarnes, cheminées, verrière, mobilier de terrasse.

Repère d'un édifice (moteur_cimes/edifices_domaine.gd) : centre (x, z) du jeu, y = altitude du niveau 0, tourné de `cap`
degrés ; x local le long du bâtiment, z local en travers.
"""
import json
import math
from pathlib import Path

COMPLEMENT = Path(__file__).resolve().parent.parent / "vallee-de-chamonix.json"

MATIERES = {
    "granit": {"c": [0.62, 0.59, 0.54], "rug": 0.92}, "granit_gris": {"c": [0.50, 0.50, 0.49], "rug": 0.9},
    "moellons": {"c": [0.58, 0.55, 0.50], "rug": 0.95}, "chaux": {"c": [0.86, 0.85, 0.81], "rug": 0.95},
    "enduit_beige": {"c": [0.78, 0.69, 0.58], "rug": 0.9}, "zinc": {"c": [0.45, 0.47, 0.49], "rug": 0.45, "metal": 0.4},
    "tole_sombre": {"c": [0.26, 0.27, 0.29], "rug": 0.5, "metal": 0.4}, "tole_rouille": {"c": [0.47, 0.30, 0.20], "rug": 0.7, "metal": 0.2},
    "lames_brunes": {"c": [0.34, 0.27, 0.23], "rug": 0.8}, "volet_rouge": {"c": [0.66, 0.09, 0.07], "rug": 0.6},
    "cadre_blanc": {"c": [0.88, 0.88, 0.85], "rug": 0.6}, "cadre_brun": {"c": [0.33, 0.24, 0.22], "rug": 0.6},
    "toile": {"c": [0.95, 0.95, 0.92], "rug": 0.85}, "ardoise": {"c": [0.30, 0.31, 0.33], "rug": 0.7},
}


class Pieces(list):
    def boite(self, c, t, m, **k):
        self.append(dict(f="boite", c=[round(x, 2) for x in c], t=[round(x, 2) for x in t], m=m, **k))

    def cyl(self, c, r, h, m, r2=None, **k):
        e = dict(f="cylindre", c=[round(x, 2) for x in c], r=r, h=round(h, 2), m=m, **k)
        if r2 is not None:
            e["r2"] = r2
        self.append(e)

    def toit(self, c, t, retrait, m, **k):
        self.append(dict(f="toit", c=[round(x, 2) for x in c], t=[round(x, 2) for x in t],
                         retrait=[round(x, 2) for x in retrait], m=m, **k))

    def fenetres(self, c, vers, n, pas, l, h, m="vitre", **k):
        self.append(dict(f="fenetres", c=[round(x, 2) for x in c], vers=vers, n=n, pas=round(pas, 2), l=l, h=h, m=m, **k))

    def garde_droit(self, a, b, y, m="garde"):
        """Garde-corps droit de a à b (x, z locaux) au niveau y : lisse, sous-lisse, montants."""
        dx, dz = b[0] - a[0], b[1] - a[1]
        lg = math.hypot(dx, dz)
        cap = -math.degrees(math.atan2(dx, dz))             # (une boîte tourne de -cap : son z suit a → b)
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        self.boite([mx, y + 1.0, mz], [0.06, 0.06, lg], m, cap=cap, solide=False)
        self.boite([mx, y, mz], [0.04, 1.0, lg], "verre", cap=cap, solide=False)


def mur_fenetres(p, L, W, y0, etages, h_etage, pas, l, h, allege=0.9, **k):
    """Rangées de fenêtres sur les quatre faces d'un corps L × W centré en (0, 0), niveau du premier plancher y0."""
    for e in range(etages):
        y = y0 + e * h_etage + allege
        nl = max(int((L - 2.0) // pas), 1)
        nw = max(int((W - 2.0) // pas), 1)
        for vers, c, n in ((90, [0, y, W / 2], nl), (270, [0, y, -W / 2], nl), (0, [L / 2, y, 0], nw), (180, [-L / 2, y, 0], nw)):
            p.fenetres(c, vers, n, (L - 2.0) / n if vers in (90, 270) else (W - 2.0) / n, l, h, **k)


def en_local(o, cap, x, z):
    """Point (x, z) du jeu dans le repère d'un édifice d'origine o tourné de cap degrés (x local le long de cap)."""
    a = math.radians(cap)
    dx, dz = x - o[0], z - o[1]
    return dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)


def emprise(o, cap, L, W, marge=1.5):
    """Rectangle du jeu [x0, z0, x1, z1] qui couvre le corps L × W : le bâti générique du décor y est retiré."""
    a = math.radians(cap)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    xs, zs = [], []
    for sl in (-1, 1):
        for sw in (-1, 1):
            xs.append(o[0] + u[0] * sl * L / 2 + v[0] * sw * W / 2)
            zs.append(o[1] + u[1] * sl * L / 2 + v[1] * sw * W / 2)
    return [round(min(xs) - marge, 1), round(min(zs) - marge, 1), round(max(xs) + marge, 1), round(max(zs) + marge, 1)]


# --- Grand Hôtel du Montenvers -------------------------------------------------------------------------------------
GH = dict(c=(4045.30, -2050.03), L=30.4, W=12.7, cap=-58.93, sol=1903.6, egout=1920.95, faite=1924.19)


def grand_hotel() -> dict:
    p = Pieces()
    L, W = GH["L"], GH["W"]
    y_bas = 1904.0 - GH["sol"]                        # niveau 1 (pignon nord-est et arrière) : sol bas du relevé
    eg, fa = GH["egout"] - GH["sol"], GH["faite"] - GH["sol"]
    # soubassement noyé dans la pente, puis quatre niveaux de granit et la corniche
    p.boite([0, y_bas - 3.0, 0], [L, eg - y_bas + 3.0, W], "granit")
    p.boite([0, eg - 0.35, 0], [L + 0.5, 0.35, W + 0.5], "granit_gris", solide=False)
    for sx in (-1, 1):                                # chaînes d'angle
        for sz in (-1, 1):
            p.boite([sx * (L / 2 - 0.3), y_bas, sz * (W / 2 - 0.3)], [0.75, eg - y_bas - 0.3, 0.75], "granit_gris", solide=False)
    # toit de zinc à deux croupes, débord de 0,6 m
    p.toit([0, eg, 0], [L + 1.2, fa - eg, W + 1.2], [W / 2 + 0.6, W / 2 + 0.6], "zinc")
    # fenêtres à volets rouges : quatre niveaux de 3,6 m (ESTIMÉ), dix travées en long, trois en pignon
    h_et = (eg - y_bas - 0.5) / 4.0
    for e in range(4):
        y = y_bas + e * h_et + 1.0
        p.fenetres([0, y, W / 2], 90, 10, (L - 3.0) / 10, 1.05, 1.7, cadre="cadre_blanc", volets="volet_rouge", saillie=0.08)
        p.fenetres([0, y, -W / 2], 270, 10, (L - 3.0) / 10, 1.05, 1.7, cadre="cadre_blanc", volets="volet_rouge", saillie=0.08)
        if e > 0:                                     # (pignon sud-ouest : véranda au premier niveau)
            p.fenetres([-L / 2, y, 0], 180, 3, 3.2, 1.05, 1.7, cadre="cadre_blanc", volets="volet_rouge", saillie=0.08)
        p.fenetres([L / 2, y, 0], 0, 3, 3.2, 1.05, 1.7, cadre="cadre_blanc", volets="volet_rouge", saillie=0.08)
    # bandeau d'enseigne sous la corniche, face à la Mer de Glace (sans texte)
    p.boite([0, eg - 1.35, W / 2 + 0.05], [12.0, 0.7, 0.1], "cadre_blanc", solide=False)
    # lucarnes et souches de cheminée
    pente = (fa - eg) / (W / 2 + 0.6)
    for k in range(-3, 4):
        if k == 0:
            continue
        for sz in (-1, 1):
            z = sz * (W / 2 - 1.2)
            y = eg + (W / 2 + 0.6 - abs(z)) * pente - 0.2
            p.boite([k * 3.6, y - 0.6, z], [1.2, 1.5, 1.4], "zinc", solide=False)
            p.fenetres([k * 3.6, y - 0.4, z + sz * 0.72], 90 if sz > 0 else 270, 1, 1.0, 0.7, 0.9, cadre="cadre_blanc")
            p.toit([k * 3.6, y + 0.9, z], [1.4, 0.6, 1.6], [0.7, 0], "zinc")
    for x in (-8.5, 0.0, 8.5):
        p.boite([x, fa - 1.5, 0.8], [0.9, 2.6, 1.6], "granit_gris")
    # véranda vitrée du pignon sud-ouest, terrasse à garde-corps au-dessus (annexe de la BD TOPO : 13,0 × 5,3 m,
    # dessus relevé à 1 914,4 m)
    ya = 1910.0 - GH["sol"]
    yt = 1914.4 - GH["sol"]
    xa = -L / 2 - 2.65
    p.boite([xa, ya - 2.5, 0], [5.3, 2.5, 13.0], "granit")
    p.boite([xa, ya, 0], [5.3, yt - ya - 0.4, 13.0], "vitre")
    for k in range(9):
        p.boite([xa - 2.66, ya, -6.0 + k * 1.5], [0.12, yt - ya - 0.4, 0.12], "acier_sombre", solide=False)
    p.boite([xa, yt - 0.4, 0], [5.5, 0.4, 13.2], "acier_sombre")
    p.boite([xa, yt, 0], [5.3, 0.06, 13.0], "platelage", solide=False)
    p.garde_droit((xa - 2.65, -6.5), (xa - 2.65, 6.5), yt)
    p.garde_droit((xa - 2.65, -6.5), (-L / 2, -6.5), yt)
    p.garde_droit((xa - 2.65, 6.5), (-L / 2, 6.5), yt)
    # terrasse de plain-pied face à la Mer de Glace : platelage, garde-corps, parasols
    zt = W / 2 + 4.5
    y_ter = 1906.9 - GH["sol"]
    p.boite([-3.0, y_ter - 0.3, zt], [20.0, 0.3, 9.0], "platelage")
    p.garde_droit((-13.0, zt + 4.5), (7.0, zt + 4.5), y_ter)
    for k in range(5):
        x, z = -11.0 + k * 4.2, zt + (1.2 if k % 2 else -1.2)
        p.cyl([x, y_ter, z], 0.04, 2.3, "galva", solide=False)
        p.cyl([x, y_ter + 2.0, z], 1.6, 0.5, "toile", r2=0.05, solide=False)
        p.boite([x, y_ter, z], [0.9, 0.75, 0.9], "lames_brunes", solide=False)
    return dict(cle="grand_hotel_montenvers", nom="Grand Hôtel du Montenvers", x=GH["c"][0], z=GH["c"][1], y=GH["sol"],
                cap=GH["cap"], pieces=p, remplace=[emprise(GH["c"], GH["cap"], GH["L"] + 12.0, GH["W"] + 4.0)])


# --- ancien hôtel du Montenvers (1840) ----------------------------------------------------------------------------
AH = dict(c=(4042.49, -2007.7), L=13.2, W=8.5, cap=-62.36, sol=1914.0, egout=1921.2, faite=1923.7)


def ancien_hotel() -> dict:
    p = Pieces()
    L, W = AH["L"], AH["W"]
    eg, fa = AH["egout"] - AH["sol"], AH["faite"] - AH["sol"]
    p.boite([0, -1.5, 0], [L, eg + 1.5, W], "moellons")
    p.toit([0, eg, 0], [L + 0.8, fa - eg, W + 0.8], [W / 2 + 0.4, W / 2 + 0.4], "zinc")
    for e, y in enumerate((1.4, 4.4)):
        for vers, c, n, pas in ((90, [0, y, W / 2], 4, 2.8), (270, [0, y, -W / 2], 4, 2.8), (0, [L / 2, y, 0], 2, 3.0), (180, [-L / 2, y, 0], 2, 3.0)):
            p.fenetres(c, vers, n, pas, 0.9, 1.4, cadre="granit_gris", volets="volet_rouge", saillie=0.06)
    p.boite([-L / 2 + 1.6, fa - 1.6, -1.0], [0.9, 2.4, 0.9], "moellons")
    return dict(cle="ancien_hotel_montenvers", nom="Ancien hôtel du Montenvers", x=AH["c"][0], z=AH["c"][1], y=AH["sol"],
                cap=AH["cap"], pieces=p, remplace=[emprise(AH["c"], AH["cap"], L, W)])


# --- Temple de la Nature (1795) : petite maison de pierre blanchie, toit à deux pans, cheminée ------------------------
TN = dict(c=(4037.24, -1993.74), cap=-127.93, sol=1918.5, egout=1921.0, faite=1923.1, decalage=-1.4)


def temple() -> dict:
    p = Pieces()
    L, W = 6.4, 5.2                                   # (le haut relevé tient sur 6 m ; l'emprise BD TOPO, 10,8 m, déborde)
    eg, fa = TN["egout"] - TN["sol"], TN["faite"] - TN["sol"]
    p.boite([0, -1.0, 0], [L, eg + 1.0, W], "chaux")
    p.boite([0, 1.0, 0], [L + 0.12, 0.18, W + 0.12], "moellons", solide=False)       # (cordon de pierre)
    p.toit([0, eg, 0], [L + 0.5, fa - eg, W + 0.5], [0, W / 2 + 0.25], "ardoise")
    p.boite([L / 2 - 0.9, fa - 1.4, 0], [0.9, 2.4, 0.9], "chaux")
    p.fenetres([L / 2, eg - 1.4, 0], 0, 1, 1.0, 0.8, 0.9, cadre="lames_brunes")
    p.fenetres([0, 0.0, W / 2], 90, 1, 1.0, 1.0, 2.0, m="lames_brunes")
    a = math.radians(TN["cap"])
    x, z = TN["c"][0] + TN["decalage"] * math.cos(a), TN["c"][1] + TN["decalage"] * math.sin(a)
    return dict(cle="temple_nature_montenvers", nom="Temple de la Nature", x=round(x, 2), z=round(z, 2), y=TN["sol"],
                cap=TN["cap"], pieces=p, remplace=[emprise((x, z), TN["cap"], 10.8, 6.6)])


# --- gare du Montenvers (1 913 m) -----------------------------------------------------------------------------------
# trois corps alignés le long de la voie (BD TOPO), quai à 1 913,8 m (relevé) ; le corps du milieu, à deux niveaux et
# pignons à redans (buffet de la gare), dépasse les deux autres ; verrière sur poteaux d'acier côté voie.
GM = dict(c=(4070.61, -1864.95), cap=-100.18, quai=1913.8)
CORPS_GARE = [  # (nom, centre du jeu, L, W, égout, faîte)
    ("nord", (4066.48, -1878.55), 14.0, 12.8, 1917.4, 1918.7),
    ("milieu", (4070.61, -1864.95), 14.3, 9.3, 1922.3, 1924.6),
    ("sud", (4071.59, -1849.58), 16.5, 12.9, 1917.8, 1920.6),
]
AUVENT = dict(c=(4063.23, -1863.55), L=18.1, W=5.8, haut=1919.9)


def gare_haut() -> dict:
    p = Pieces()
    q = GM["quai"]
    remplace = []
    for nom, c, L, W, eg, fa in CORPS_GARE:
        x, z = en_local(GM["c"], GM["cap"], *c)
        e, f = eg - q, fa - q
        p.boite([x, -2.0, z], [L, e + 2.0, W], "moellons")
        if nom == "milieu":
            p.toit([x, e, z], [L + 0.6, f - e, W + 0.6], [0, W / 2 + 0.3], "zinc")
            for sx in (-1, 1):                         # pignons à redans, au-dessus des pans du toit
                for k, (dz, dy) in enumerate(((3.6, 0.9), (2.2, 1.7), (0.9, 2.5))):
                    p.boite([x + sx * (L / 2 - 0.25), e, z], [0.5, dy + 0.3, 2 * dz], "moellons", solide=False)
            for y in (1.2, 4.6):
                p.fenetres([x, y, z - W / 2], 270, 4, 3.0, 1.0, 1.5, cadre="granit_gris", volets="lames_brunes")
                p.fenetres([x, y, z + W / 2], 90, 4, 3.0, 1.0, 1.5, cadre="granit_gris", volets="lames_brunes")
        else:
            p.toit([x, e, z], [L + 1.0, max(f - e, 0.6), W + 1.0], [W / 2 + 0.5, W / 2 + 0.5], "zinc")
            p.fenetres([x, 1.0, z - W / 2], 270, 4, 3.0, 1.1, 1.6, cadre="granit_gris")
            p.fenetres([x, 1.0, z + W / 2], 90, 4, 3.0, 1.1, 1.6, cadre="granit_gris")
        remplace.append(emprise(c, GM["cap"], L, W))
    # verrière sur la voie : poutres d'acier, vitrage, poteaux tous les 4,5 m ; auvent de bois devant le buffet
    x, z = en_local(GM["c"], GM["cap"], *AUVENT["c"])
    L, W, h = AUVENT["L"], AUVENT["W"], AUVENT["haut"] - q
    p.boite([x, h, z], [L, 0.08, W], "verre", solide=False)
    for k in range(5):
        xk = x - L / 2 + 0.3 + k * (L - 0.6) / 4
        p.boite([xk, h - 0.5, z], [0.2, 0.5, W + 0.4], "acier_sombre", solide=False)
        p.boite([xk, 0.0, z - W / 2], [0.22, h, 0.22], "acier_sombre")
        p.boite([xk, h - 1.2, z - W / 2 + 0.9], [0.1, 1.2, 1.8], "acier_sombre", solide=False)
    for sz in (-1, 1):
        p.boite([x, h - 0.3, z + sz * W / 2], [L, 0.3, 0.18], "acier_sombre", solide=False)
    remplace.append(emprise(AUVENT["c"], GM["cap"], L, W))
    return dict(cle="gare_montenvers", nom="Gare du Montenvers – Mer de Glace", x=GM["c"][0], z=GM["c"][1], y=q,
                cap=GM["cap"], pieces=p, remplace=remplace)


# --- gare de Chamonix-Montenvers (1 042 m) --------------------------------------------------------------------------
GC = dict(c=(801.31, -848.56), cap=-40.86, sol=1042.6)
# bâtiment voyageurs 32,9 × 10,8 m, le long du profil relevé : ailes d'extrémité (faîtage 1 052), corps intermédiaires
# (1 055), pavillon central (1 058,9), symétriques à 1,2 m près ; façade principale côté place (z local < 0)
TRAVEES_BV = [  # (centre x local, longueur, égout, faîtage, niveaux)
    (-13.7, 6.0, 1048.6, 1052.0, 2), (-6.5, 8.4, 1049.6, 1055.1, 2), (0.3, 5.2, 1053.2, 1058.9, 3), (7.0, 8.2, 1049.6, 1055.1, 2), (13.9, 5.6, 1048.6, 1052.0, 2),
]
HALLE = dict(c=(808.35, -840.35), L=32.9, W=11.9, egout=1049.6)
REMISE = dict(c=(786.33, -793.37), L=77.5, W=18.9, egout=1047.7, faite=1051.6, faite_z=-1.5)
ATELIER = dict(c=(817.72, -764.17), L=19.4, W=9.7, egout=1054.6, faite=1056.4)


def gare_bas() -> dict:
    p = Pieces()
    s = GC["sol"]
    W = 10.8
    remplace = [emprise(GC["c"], GC["cap"], 32.9, W)]
    for x, L, eg, fa, niv in TRAVEES_BV:
        e, f = eg - s, fa - s
        p.boite([x, -0.5, 0], [L, e + 0.5, W], "enduit_beige")
        p.boite([x, -0.5, 0], [L + 0.06, 1.1, W + 0.06], "granit_gris", solide=False)          # (soubassement)
        deb = 1.4 if niv == 3 else 0.6
        # (pavillon : croupes sur ses quatre faces ; corps intermédiaires : long pan continu, pignons cachés par les voisins ;
        #  ailes d'extrémité : croupes)
        rx = min(L, W) / 2 + deb if (niv == 3 or abs(x) > 12.0) else 0.0
        p.toit([x, e, 0], [L + 2 * deb, f - e, W + 2 * deb], [rx, W / 2 + deb], "tole_sombre")
        if niv == 3:                                   # avant-toit sur consoles et chaînes de granit du pavillon
            p.boite([x, e - 0.5, 0], [L + 0.4, 0.5, W + 0.4], "cadre_brun", solide=False)
            for sx in (-1, 1):
                for sz in (-1, 1):
                    p.boite([x + sx * (L / 2 - 0.35), 0.6, sz * (W / 2 - 0.35)], [0.8, e - 1.1, 0.8], "granit_gris", solide=False)
            p.boite([x, 3.9, -W / 2 - 0.04], [L - 0.4, 0.25, 0.12], "cadre_blanc", solide=False)          # (bandeau)
        n = 2 if L < 7 else 3
        for k in range(niv):
            y = 0.0 if k == 0 else 0.9 + k * 3.4
            hf = 2.6 if k == 0 else 1.7
            for vers, zf in ((270, -W / 2), (90, W / 2)):
                p.fenetres([x, y, zf], vers, n, (L - 1.6) / n, 1.2 if k == 0 else 1.0, hf, m="vitre", cadre="granit_gris")
        if niv == 2:                                   # lucarnes à pignon dans le toit, côté place
            for k in range(n if L > 7 else 1):
                xk = x + (k - (n - 1) / 2) * (L - 1.6) / n if L > 7 else x
                p.boite([xk, e, -W / 2 + 0.9], [1.4, 1.9, 1.2], "enduit_beige", solide=False)
                p.fenetres([xk, e + 0.2, -W / 2 + 0.3], 270, 1, 1.0, 0.8, 1.2, cadre="cadre_brun")
                p.toit([xk, e + 1.9, -W / 2 + 0.9], [1.8, 0.9, 1.6], [0.9, 0], "tole_sombre")
    # halle des quais : toit à faible pente sur poteaux, adossée au bâtiment voyageurs (dessus relevé à 1 049,6 m)
    x, z = en_local(GC["c"], GC["cap"], *HALLE["c"])
    e = HALLE["egout"] - s
    p.toit([x, e, z], [HALLE["L"], 0.8, HALLE["W"]], [0, HALLE["W"] / 2], "tole_sombre")
    for k in range(8):
        p.boite([x - HALLE["L"] / 2 + 1.0 + k * (HALLE["L"] - 2.0) / 7, 0, z + HALLE["W"] / 2 - 0.6], [0.3, e, 0.3], "acier_sombre")
    p.boite([x, e - 0.6, z + HALLE["W"] / 2 - 0.6], [HALLE["L"], 0.6, 0.3], "acier_sombre", solide=False)
    # (quai : entre le bâtiment voyageurs et la voie — la voie du jeu passe dans l'axe de la halle, à 10,3–10,8 m de l'axe
    #  du bâtiment ; posé 1 m avant l'axe de la halle, le quai était sur la voie et la rame le traversait sur 31 m)
    p.boite([x, 0, z - 3.6], [HALLE["L"] - 2.0, 0.9, 3.5], "beton")
    remplace.append(emprise(HALLE["c"], GC["cap"], HALLE["L"], HALLE["W"]))
    # remise des rames (quatre voies) : longs pans de tôle, faîtage décalé (relevé), bandes vitrées en toiture
    x, z = en_local(GC["c"], GC["cap"], *REMISE["c"])
    L, Wr = REMISE["L"], REMISE["W"]
    e, f = REMISE["egout"] - s, REMISE["faite"] - s
    p.boite([x, -0.3, z], [L, e + 0.3, Wr], "lames_brunes")
    p.boite([x, -0.3, z], [L + 0.05, 1.4, Wr + 0.05], "beton", solide=False)
    zf = REMISE["faite_z"]
    for sz, larg in ((-1, Wr / 2 + zf), (1, Wr / 2 - zf)):
        p.toit([x, e, z + zf + sz * larg / 2], [L + 0.6, f - e, larg + 0.4], [0, larg / 2 + 0.2], "tole_rouille")
    for k in range(6):
        p.boite([x - L / 2 + 6.0 + k * (L - 12.0) / 5, f - 0.9, z + zf + 3.0], [3.0, 0.35, 4.0], "verre", solide=False)
    for k in range(4):
        p.fenetres([x - L / 2, 0.0, z - Wr / 2 + 2.4 + k * 4.7], 180, 1, 1.0, 3.6, 4.4, m="lames_brunes", cadre="cadre_brun")
    remplace.append(emprise(REMISE["c"], GC["cap"], L, Wr))
    # atelier des locomotives
    x, z = en_local(GC["c"], GC["cap"], *ATELIER["c"])
    L, Wa = ATELIER["L"], ATELIER["W"]
    e, f = ATELIER["egout"] - s, ATELIER["faite"] - s
    p.boite([x, 1.6, z], [L, e - 1.6, Wa], "enduit_beige")
    p.boite([x, -0.5, z], [L, 2.1, Wa], "granit_gris")
    p.toit([x, e, z], [L + 0.8, f - e, Wa + 0.8], [0, Wa / 2 + 0.4], "tole_sombre")
    p.fenetres([x, 3.0, z + Wa / 2], 90, 5, 3.4, 1.4, 2.4, cadre="cadre_brun")
    p.fenetres([x, 3.0, z - Wa / 2], 270, 5, 3.4, 1.4, 2.4, cadre="cadre_brun")
    remplace.append(emprise(ATELIER["c"], GC["cap"], L, Wa))
    return dict(cle="gare_chamonix_montenvers", nom="Gare de Chamonix-Montenvers", x=GC["c"][0], z=GC["c"][1], y=s,
                cap=GC["cap"], pieces=p, remplace=remplace)


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    d.setdefault("matieres", {}).update(MATIERES)
    neufs = [grand_hotel(), ancien_hotel(), temple(), gare_haut(), gare_bas()]
    cles = {e["cle"] for e in neufs}
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") not in cles] + neufs
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    for e in neufs:
        print("%-28s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
