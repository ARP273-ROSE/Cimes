"""Gares des deux téléphériques du Sancy (Le Mont-Dore) : l'actuel (clé tph56_sancy, 1961) et l'ancien (tph30_sancy_1,
1936), bas et haut. Quatre édifices, chacun dans le repère de sa gare : origine au nez de la gare, niveau 0 au quai,
+z vers le fond de la gare, +x en travers.

Disposition d'après deux reportages et leurs photographies (consultés le 26/12/2026, hors dépôt, rien n'en est copié) :
- Sancy, gare aval (motrice) : haute halle à piles de pierre sombre et murs enduits ocre, fronton de béton, toit à un
  pan ; quais à l'étage, écrans de bois clair au bord des voies, passerelle d'entretien des chariots au-dessus du
  quai central, sabot et butoir de fin de voie, fond bardé de bois, poste de conduite vitré, salle des machines
  derrière (poulies motrices des deux tracteurs, moteur, réducteur), pavillon d'entrée à toit de tôle sur le côté ;
- ancien Sancy, gare aval (motrice, tension des porteurs par contrepoids) : halle ouverte à pignon de béton portant
  une horloge, joues bardées de planches grises à rampant, intérieur chaulé, garde-corps bleus, salle d'attente ;
- gare amont, commune : deux halles accolées de béton enduit ocre, à hautes baies ouvertes sur le vide, quais au même
  niveau séparés par une barrière ; véhicule de secours sur une plate-forme au-dessus du quai central ; derrière, le
  restaurant de pierre sombre et son volume haut bardé de tôle, l'abri de béton des poulies de renvoi et du
  contrepoids des tracteurs, et les tommes d'ancrage des porteurs (tambours de béton où le câble s'enroule) à une
  dizaine de mètres.
Mesuré : nez, axe et niveau des quais dans le jeu (banc_altitude_gares du 26/12/2026) ; voie 8 m et 7 m (complément) ;
câble à 5,96 m et 5,66 m du quai (suspentes du jeu). Fiches : gare motrice en bas, tension des tracteurs par
contrepoids en haut, porteurs ancrés sur tommes en haut (Sancy) et tendus par contrepoids en bas (ancien Sancy).
ESTIMÉ : toutes les cotes des bâtiments (aucun plan), couleurs relevées à l'œil sur les photos, place des organes.

Le moteur ne pose que les quais (réglage « gare_batie » : « les_deux ») ; en haut, quais en porte-à-faux sur le vide
(« arrivee_pente » : « amont »), le porteur garde sa pente jusqu'à son ancrage.

Usage : python3 outils/complements/batisseurs/gares_sancy.py, puis outils/completer_station.py. Le complément n'est
PAS réécrit : seuls les édifices « sancy_tph_* » et les matières « sy_* » y sont remplacés, le reste du texte est gardé
tel quel (d'autres bâtisseurs et des retouches à la main y vivent).
"""
import json
import math
from pathlib import Path

COMPLEMENT = Path(__file__).resolve().parent.parent / "sancy.json"
S2, S1 = "tph56_sancy", "tph30_sancy_1"
# nez (x, z du jeu), sens vers le fond de la gare, niveau du quai (banc_altitude_gares)
GARES = {
    "s2_aval": dict(nez=(331.1, -731.1), fond=(0.0839, -0.9965), y=1340.3, voie=8.0, H=5.96),
    "s1_aval": dict(nez=(505.4, -672.4), fond=(0.2515, -0.9679), y=1337.7, voie=7.0, H=5.66),
    "s2_amont": dict(nez=(246.9, 268.8), fond=(-0.0839, 0.9965), y=1768.3, voie=8.0, H=5.96),
    "s1_amont": dict(nez=(261.3, 267.0), fond=(-0.2515, 0.9679), y=1768.3, voie=7.0, H=5.66),
}
MATIERES = {
    "sy_basalte": {"c": [0.40, 0.40, 0.41], "rug": 0.95, "moellons": 0.32}, "sy_ocre": {"c": [0.78, 0.71, 0.52], "rug": 0.92},
    "sy_beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9}, "sy_chaux": {"c": [0.88, 0.88, 0.85], "rug": 0.95},
    "sy_bois_clair": {"c": [0.74, 0.60, 0.38], "rug": 0.85, "lames": 0.14}, "sy_bois_brun": {"c": [0.42, 0.27, 0.16], "rug": 0.85, "lames": 0.14},
    "sy_bois_gris": {"c": [0.60, 0.58, 0.54], "rug": 0.92}, "sy_tole": {"c": [0.27, 0.28, 0.30], "rug": 0.5, "metal": 0.4},
    "sy_tole_claire": {"c": [0.58, 0.64, 0.70], "rug": 0.45, "metal": 0.5, "lames": 0.30}, "sy_galva": {"c": [0.66, 0.68, 0.70], "rug": 0.5, "metal": 0.6},
    "sy_bordeaux": {"c": [0.47, 0.06, 0.12], "rug": 0.5, "metal": 0.2}, "sy_bleu": {"c": [0.10, 0.33, 0.72], "rug": 0.5, "metal": 0.2},
    "sy_jaune": {"c": [0.92, 0.72, 0.05], "rug": 0.5}, "sy_rouge": {"c": [0.72, 0.08, 0.08], "rug": 0.5, "metal": 0.2},
    "sy_vitre": {"c": [0.20, 0.26, 0.30, 0.55], "rug": 0.1, "emission": 0.25}, "sy_lampe": {"c": [1.0, 0.93, 0.80], "rug": 0.5, "emission": 2.2},
    "sy_cable": {"c": [0.16, 0.15, 0.15], "rug": 0.6, "metal": 0.5}, "sy_sol": {"c": [0.45, 0.44, 0.42], "rug": 0.95},
    "sy_machine": {"c": [0.16, 0.36, 0.30], "rug": 0.5, "metal": 0.3}, "sy_porte": {"c": [0.12, 0.30, 0.62], "rug": 0.6},
    "sy_blanc": {"c": [0.93, 0.93, 0.90], "rug": 0.6}, "sy_noir": {"c": [0.07, 0.07, 0.08], "rug": 0.6},
    "sy_cadran": {"c": [0.95, 0.95, 0.90], "rug": 0.6, "emission": 0.7}, "sy_plan": {"c": [0.80, 0.86, 0.93], "rug": 0.6, "emission": 0.15},
    "sy_roche": {"c": [0.40, 0.40, 0.41], "rug": 0.97}, "sy_rouille": {"c": [0.36, 0.21, 0.14], "rug": 0.95, "metal": 0.3},
    "sy_roche_brune": {"c": [0.36, 0.31, 0.27], "rug": 0.97}, "sy_neige": {"c": [0.94, 0.95, 0.98], "rug": 0.9},
    "sy_caoutchouc": {"c": [0.05, 0.05, 0.05], "rug": 0.95}, "sy_joint_bois": {"c": [0.33, 0.32, 0.30], "rug": 0.95},
}
BLANC, SOMBRE = [0.95, 0.95, 0.92], [0.10, 0.10, 0.12]


def cap_de(fond) -> float:
    """Cap tel que +z de l'édifice suive `fond` et +x aille en travers."""
    return round(math.degrees(math.atan2(-fond[0], fond[1])), 2)


def r2(v):
    return [round(float(x), 2) for x in v]


class P(list):
    def boite(self, c, t, m, solide=False, **k):
        self.append(dict(f="boite", c=r2(c), t=r2(t), m=m, solide=solide, **k))

    def mur(self, x0, x1, z0, z1, y0, y1, m, solide=True):
        self.boite([(x0 + x1) / 2, y0, (z0 + z1) / 2], [abs(x1 - x0), y1 - y0, abs(z1 - z0)], m, solide=solide)

    def cyl(self, c, r, h, m, solide=False, **k):
        self.append(dict(f="cylindre", c=r2(c), r=r, h=round(h, 2), m=m, solide=solide, **k))

    def barre(self, a, b, r, m):
        self.append(dict(f="barre", c=r2(a), b=r2(b), r=r, m=m))

    def texte(self, c, t, vers, h, couleur=BLANC, lumineux=True):
        self.append(dict(f="texte", c=r2(c), t=t, vers=vers, h=h, couleur=couleur, lumineux=lumineux))

    def fen(self, c, vers, n, pas, l, h, m="sy_vitre", **k):
        self.append(dict(f="fenetres", c=r2(c), vers=vers, n=n, pas=round(pas, 2), l=l, h=h, m=m, **k))

    def prisme(self, y, pts, m, dessus=None, solide=False):
        self.append(dict(f="prisme", c=[0, round(y, 2), 0], pts=[r2(q) for q in pts], h=0.3, m=m, dessus=dessus or m, solide=solide))

    def garde(self, a, b, y, m, h=1.1):
        """Garde-corps de a à b (x, z) : lisse, sous-lisse, montants tous les 1,5 m."""
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 1.5))
        for hh in (h, h * 0.5):
            self.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.025, m)
        for k in range(n + 1):
            x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            self.barre([x, y, z], [x, y + h, z], 0.03, m)

    def escalier(self, x, z, y_haut, n, vers, larg, m, pas=0.30, h=0.18):
        """n marches qui descendent de (x, z, y_haut) dans le sens `vers` (dx, dz) ; pleines jusqu'en bas (on y marche)."""
        for k in range(n):
            d = (k + 0.5) * pas
            t = [larg if vers[0] == 0 else pas, (n - k) * h, larg if vers[1] == 0 else pas]
            self.boite([x + vers[0] * d, y_haut - n * h, z + vers[1] * d], t, m, solide=True)

    def panneau(self, c, vers, l, h, lignes, fond="sy_blanc", encre=SOMBRE, cadre="sy_noir", ht=0.16):
        """Panneau plat (signalétique sans marque) : cadre, fond, lignes de texte. `vers` : azimut de sa face, comme
        les fenêtres (0 : +x, 90 : +z, 180 : −x, 270 : −z) ; c : milieu du bas."""
        a = math.radians(vers)
        nx, nz = round(math.cos(a)), round(math.sin(a))
        t = [0.06 if nx else l, h, 0.06 if nz else l]
        tc = [0.04 if nx else l + 0.12, h + 0.12, 0.04 if nz else l + 0.12]
        self.boite([c[0] - nx * 0.02, c[1] - 0.06, c[2] - nz * 0.02], tc, cadre)
        self.boite(c, t, fond)
        for k, s in enumerate(lignes):
            y = c[1] + h - (k + 0.5) * h / len(lignes) - ht * 0.5
            self.texte([c[0] + nx * 0.05, y, c[2] + nz * 0.05], s, -90.0 if vers == 270 else float(vers), ht, encre, lumineux=False)

    def horloge(self, c, r, nz=-1):
        """Horloge de pignon (face tournée vers −z) : cadran clair éclairé, douze index, deux aiguilles. c : centre."""
        self.boite([c[0], c[1] - r - 0.08, c[2] + 0.02], [2 * r + 0.16, 2 * r + 0.16, 0.05], "sy_noir")
        self.boite([c[0], c[1] - r, c[2]], [2 * r, 2 * r, 0.06], "sy_cadran")
        for k in range(12):
            a = math.radians(30 * k)
            gros = k % 3 == 0
            w, h = (0.05, 0.14) if gros else (0.03, 0.08)
            self.boite([c[0] + (r - 0.12) * math.sin(a), c[1] + (r - 0.12) * math.cos(a) - h / 2, c[2] + nz * 0.04], [w, h, 0.02], "sy_noir")
        self.boite([c[0], c[1], c[2] + nz * 0.045], [0.05, r * 0.72, 0.02], "sy_noir")              # grande aiguille : midi
        self.boite([c[0] + r * 0.24, c[1] - 0.025, c[2] + nz * 0.045], [r * 0.48, 0.05, 0.02], "sy_noir")   # petite : trois heures

    def descente(self, x, z, y0, y1, m="sy_galva"):
        """Descente d'eau pluviale et ses colliers."""
        self.barre([x, y0, z], [x, y1, z], 0.05, m)
        for k in range(1, int((y1 - y0) / 2.5) + 1):
            self.boite([x, y0 + k * 2.5, z], [0.16, 0.05, 0.16], m)

    def lampes(self, pts, y):
        for x, z in pts:
            self.boite([x, y, z], [0.5, 0.08, 1.4], "sy_lampe")


def voies(p, g, garde, bois, z_cab):
    """Autour des deux voies : écrans de bois au bord du vide, passerelle d'entretien des chariots, butoirs."""
    v, H = g["voie"] / 2, g["H"]
    bw = 1.45
    for sx in (-1, 1):
        for sb in (-1, 1):
            xb = sx * v + sb * bw
            # écran de bois, du nez jusqu'avant les portes de la cabine ; garde-corps derrière elle
            p.boite([xb, 0.0, z_cab - 4.3], [0.10, 1.25, 2.6], bois)
            p.garde((xb, z_cab + 3.0), (xb, z_cab + 6.0), 0.0, garde)
        # butoir de fin de voie et sabot d'appui du chariot, sur une potence derrière la cabine
        p.boite([sx * v, 0.0, z_cab + 4.6], [0.5, H - 0.9, 0.5], "sy_beton", solide=True)
        p.boite([sx * v, H - 0.9, z_cab + 3.9], [0.7, 0.5, 2.0], garde)
        p.boite([sx * v, H + 0.02, z_cab + 2.25], [0.36, 0.30, 0.5], "sy_jaune")
        p.barre([sx * v, H + 0.17, z_cab + 2.5], [sx * v, H + 0.17, z_cab + 3.4], 0.07, "sy_noir")
    # passerelle d'entretien au-dessus du quai central : caillebotis, garde-corps, échelle
    yp = H - 1.3
    p.boite([0, yp, z_cab], [2 * (v - bw) - 0.3, 0.08, 6.0], "sy_galva")
    for sx in (-1, 1):
        xg = sx * (v - bw - 0.2)
        p.garde((xg, z_cab - 3.0), (xg, z_cab + 3.0), yp + 0.08, "sy_galva")
        for z in (z_cab - 2.8, z_cab + 2.8):
            p.barre([xg, 0, z], [xg, yp, z], 0.07, "sy_galva")
    for sx in (-0.25, 0.25):
        p.barre([sx, 0, z_cab + 3.25], [sx, yp + 1.1, z_cab + 3.05], 0.025, "sy_galva")
    for k in range(1, int(yp / 0.3) + 1):
        p.barre([-0.25, k * 0.3, z_cab + 3.25 - 0.2 * k * 0.3 / yp], [0.25, k * 0.3, z_cab + 3.25 - 0.2 * k * 0.3 / yp], 0.015, "sy_galva")


def machines(p, ligne, z, y, r=1.5):
    """Salle des machines : deux poulies motrices (une par tracteur de la voie de référence), arbre, réducteur, moteur."""
    for sx in (-1, 1):
        p.append(dict(f="poulie", c=r2([sx * 1.9, y + r + 0.5, z]), axe=[1, 0, 0], r=r, r_cable=r, rapport=sx * 1.0, l=0.22,
                      style="roue", m="sy_rouge", ligne=ligne, cote=1))
        p.boite([sx * 1.9, y, z], [0.5, r + 0.5, 0.9], "sy_machine")
    p.append(dict(f="poulie", c=r2([0, y + r + 0.5, z]), axe=[1, 0, 0], r=0.14, r_cable=r, rapport=1.0, l=3.6, style="arbre",
                  m="sy_galva", ligne=ligne, cote=1))
    p.boite([0, y, z], [1.3, r + 1.1, 1.5], "sy_machine")                    # réducteur
    p.boite([0, y, z + 2.2], [1.1, 1.3, 2.2], "sy_porte")                    # moteur
    p.append(dict(f="poulie", c=r2([0, y + 0.75, z + 1.0]), axe=[0, 0, 1], r=0.45, r_cable=r, rapport=12.0, l=0.25, style="disque",
                  m="sy_jaune", ligne=ligne, cote=1))                         # frein de service sur l'arbre rapide


def gare_s2_aval():
    g = GARES["s2_aval"]
    p = P()
    H, zf, zm = g["H"], 16.5, 27.0                    # fond de la halle, fond de la salle des machines
    xm, ht, hb = 8.3, 12.6, 10.2                      # mur extérieur, haut du toit devant / derrière
    # piles de pierre sombre au nez, murs ocre sur soubassement de pierre ; passage du pavillon d'entrée côté +x
    for sx in (-1, 1):
        p.mur(sx * xm - 1.1, sx * xm + 1.1, -1.2, 1.2, -9.0, hb, "sy_basalte")
        for z0, z1 in ((1.2, 12.0), (14.6, zm)) if sx > 0 else ((1.2, zm),):
            p.mur(sx * xm - 0.3, sx * xm + 0.3, z0, z1, -12.0, -3.2, "sy_basalte")
            p.mur(sx * xm - 0.3, sx * xm + 0.3, z0, z1, -3.2, 2.0, "sy_ocre")
            p.mur(sx * xm - 0.3, sx * xm + 0.3, z0, z1, 2.0, hb, "sy_ocre")
        p.fen([sx * (xm + 0.3), 4.2, 8.0], 0 if sx > 0 else 180, 3, 3.0, 1.2, 1.6, cadre="sy_beton")
    p.mur(xm - 0.3, xm + 0.3, 12.0, 14.6, 2.7, hb, "sy_ocre")
    # fronton de béton et enseigne lumineuse, au-dessus de la baie
    p.mur(-xm + 1.1, xm - 1.1, -1.2, -0.4, 8.6, hb, "sy_beton", solide=False)
    p.texte([0, 9.0, -1.25], "TÉLÉPHÉRIQUE DU SANCY", -90.0, 0.62, SOMBRE)
    p.texte([0, 8.72, -1.25], "LE MONT-DORE", -90.0, 0.26, SOMBRE)
    # toit à un pan, plus haut devant, débordant ; plafond au-dessus des câbles
    p.prisme(hb, [[-xm - 1.0, -2.2, ht - hb + 0.3], [xm + 1.0, -2.2, ht - hb + 0.3], [xm + 1.0, zm + 0.6, 0.3], [-xm - 1.0, zm + 0.6, 0.3]],
             "sy_ocre", dessus="sy_tole")
    # sous les quais, façade côté ligne : allège de béton et petites fenêtres
    # (quai à l'étage : le rez-de-chaussée est le hangar, portes de bois ; au-dessus, la rangée de petites fenêtres)
    p.mur(-xm + 1.1, xm - 1.1, -0.9, -0.5, -9.0, -0.5, "sy_beton", solide=True)
    p.fen([0, -2.3, -0.9], 270, 6, 2.2, 1.2, 0.9, cadre="sy_beton")
    p.fen([0, -4.45, -0.9], 270, 3, 4.4, 2.6, 1.7, m="sy_bois_brun", cadre="sy_beton")
    # balcon sous la baie : dalle en saillie sur consoles de béton, balustrade entre les passages des cabines (photos)
    v = g["voie"] / 2
    p.boite([0, -0.72, -1.75], [2 * xm - 2.2, 0.22, 1.3], "sy_beton")
    for k in range(9):
        p.boite([-xm + 1.5 + k * (2 * xm - 3.0) / 8, -1.25, -1.6], [0.28, 0.55, 0.9], "sy_beton")
    for x0, x1 in ((-xm + 1.2, -v - 1.7), (-v + 1.7, v - 1.7), (v + 1.7, xm - 1.2)):
        p.garde((x0, -2.3), (x1, -2.3), -0.5, "sy_beton", h=0.9)
    # volets-déflecteurs de bois clair dressés sur le balcon, de biais, de part et d'autre du passage de chaque cabine
    # (photos : trois grands panneaux, celui du milieu en V) ; cadre et écharpe de bois brun. Cotes ESTIMÉES.
    for xc, cap in ((-v - 2.55, 62.0), (-v + 2.55, -62.0), (v - 2.55, 62.0), (v + 2.55, -62.0)):
        p.boite([xc, -0.5, -2.75], [2.5, 2.7, 0.09], "sy_bois_clair", cap=cap)
        p.boite([xc, 2.2, -2.75], [2.6, 0.12, 0.14], "sy_bois_brun", cap=cap)
        p.boite([xc, -0.5, -2.75], [2.6, 0.12, 0.14], "sy_bois_brun", cap=cap)
        p.barre([xc, -0.4, -2.75], [xc * 0.98, -0.4, -1.3], 0.05, "sy_bois_brun")          # jambe de force vers le pignon
    # murs latéraux : bandeau de béton entre la pierre et l'enduit, chaînes de pierre, rive du toit, descentes d'eau,
    # soupiraux dans le soubassement
    for sx in (-1, 1):
        xe = sx * (xm + 0.32)
        for z0, z1 in ((1.2, 12.0), (14.6, zm)) if sx > 0 else ((1.2, zm),):
            p.boite([xe, 1.9, (z0 + z1) / 2], [0.10, 0.28, z1 - z0], "sy_beton")
        for z in (6.6, 20.6):
            p.boite([xe, 2.0, z], [0.14, hb - 2.0, 0.7], "sy_basalte")
        p.descente(sx * (xm + 0.42), zm - 0.4, -12.0, hb)
        p.fen([sx * (xm + 0.3), -3.4, 6.0 if sx > 0 else 12.0], 0 if sx > 0 else 180, 2 if sx > 0 else 5, 3.0, 1.0, 0.7, cadre="sy_beton")
        p.fen([sx * (xm + 0.3), 4.2, 21.0], 0 if sx > 0 else 180, 3, 2.4, 1.2, 1.6, cadre="sy_beton")
    p.boite([0, ht + 0.02, -2.25], [2 * xm + 2.1, 0.34, 0.12], "sy_tole")
    # signalétique sans marque : altitude de la gare, plan du domaine (cadre et fond, sans dessin), consignes
    p.panneau([-xm, 3.2, -1.26], 270, 1.5, 0.5, ["1 325 m"], ht=0.26)
    voies(p, g, "sy_bordeaux", "sy_bois_clair", 7.0)
    # fond de la halle : bardage de bois brun, poste de conduite vitré à l'étage, portes, sortie
    p.mur(-xm, xm, zf, zf + 0.3, -12.0, hb, "sy_bois_brun")
    p.fen([-3.6, 3.0, zf], 270, 3, 1.9, 1.5, 1.3, cadre="sy_bois_brun")
    p.fen([4.4, 3.0, zf], 270, 2, 1.9, 1.5, 1.3, cadre="sy_bois_brun")
    p.fen([0.0, 0.9, zf], 270, 2, 2.6, 2.3, 1.7, cadre="sy_galva")     # baie vitrée sur la salle des machines
    for x in (-6.4, 6.4):
        p.boite([x, 0.0, zf - 0.04], [1.0, 2.1, 0.08], "sy_bordeaux")
    p.texte([-6.4, 2.35, zf - 0.1], "SORTIE", -90.0, 0.22, [0.9, 0.1, 0.1])
    p.texte([6.4, 2.35, zf - 0.1], "ACCÈS AUX CABINES", -90.0, 0.2, BLANC)
    # salle des machines derrière le fond (éclairée) : plancher, mur du fond, organes
    p.mur(-xm, xm, zf + 0.3, zm, -0.4, 0.0, "sy_sol", solide=False)
    p.mur(-xm, xm, zm - 0.3, zm, -12.0, hb, "sy_ocre")
    p.fen([0, -8.6, zm], 90, 4, 3.6, 2.6, 3.0, m="sy_bois_brun", cadre="sy_beton")
    p.fen([0, -4.6, zm], 90, 6, 2.4, 1.2, 1.2, cadre="sy_beton")      # portes du hangar, au niveau bas
    p.fen([0, -1.6, zm], 90, 6, 2.4, 1.2, 1.2, cadre="sy_beton")
    p.fen([0, 3.4, zm], 90, 6, 2.4, 1.2, 1.4, cadre="sy_beton")
    machines(p, S2, zf + 4.2, 0.0)
    p.lampes([(-3.5, zf + 4.0), (3.5, zf + 4.0)], 4.6)
    p.boite([0, 4.7, (zf + zm) / 2], [2 * xm - 0.6, 0.12, zm - zf - 0.6], "sy_chaux")       # plafond de la salle
    # éclairage de la halle, sous le plafond
    p.lampes([(-5.9, 4.0), (5.9, 4.0), (0.0, 4.0), (-5.9, 11.0), (5.9, 11.0), (0.0, 12.5)], hb - 0.25)
    # massifs d'ancrage des porteurs, au fond de chaque voie
    for sx in (-1, 1):
        p.boite([sx * 4.0, 0.0, zf - 1.6], [1.6, H + 0.4, 1.6], "sy_beton", solide=True)
    # pavillon d'entrée, côté +x, AU SOL (reportage : « l'accès aux quais se fait par un escalier ») : cage d'escalier
    # haute à murs clairs sur soubassement de pierre, toit de tôle claire à deux pans, porte vitrée à cadre rouge ;
    # dedans, une volée droite de 30 marches monte du sol (6 m sous le quai) au quai par le passage du mur de la halle
    G = -6.0
    x0, x1, z0, z1 = xm + 0.3, xm + 8.3, 9.5, 17.5
    zmil, he = 13.3, 2.5
    p.mur(x0, x1, z0, z0 + 0.25, G - 2.5, he, "sy_ocre")
    p.mur(x0, x1, z1 - 0.25, z1, G - 2.5, he, "sy_ocre")
    for za, zb in ((z0, zmil - 1.3), (zmil + 1.3, z1)):
        p.mur(x1 - 0.25, x1, za, zb, G - 2.5, he, "sy_ocre")
    p.mur(x1 - 0.25, x1, zmil - 1.3, zmil + 1.3, G + 2.4, he, "sy_ocre", solide=False)
    for sz in (-1, 1):
        p.boite([x1 + 0.02, G, zmil + sz * 1.36], [0.12, 2.4, 0.12], "sy_rouge")
    p.boite([x1 + 0.02, G + 2.4, zmil], [0.12, 0.12, 2.84], "sy_rouge")
    for za, zb in ((z0, zmil - 1.25), (zmil + 1.25, z1)):                # sol du pavillon de part et d'autre de l'escalier
        p.mur(x0, x1, za, zb, G - 2.5, G, "sy_sol")
    p.mur(x1 - 0.7, x1, zmil - 1.25, zmil + 1.25, G - 2.5, G, "sy_sol")   # palier d'entrée
    p.mur(x0 - 0.6, x1 + 0.4, z0 - 0.02, z1 + 0.02, G - 2.5, G + 1.0, "sy_basalte", solide=False)      # soubassement de pierre
    p.append(dict(f="percement", c=r2([(x0 + x1) / 2, G - 1.0, (z0 + z1) / 2]), t=r2([x1 - x0 - 0.3, he - G + 1.0, z1 - z0 - 0.3])))
    p.append(dict(f="toit", c=r2([(x0 + x1) / 2, he, (z0 + z1) / 2]), t=r2([x1 - x0 + 0.8, 1.8, z1 - z0 + 0.8]),
                  retrait=r2([0, (z1 - z0) / 2 + 0.4]), m="sy_tole_claire"))
    p.escalier(xm - 0.7, zmil, 0.0, 30, (1, 0), 2.4, "sy_beton", pas=0.28, h=0.20)
    for dz in (-1.22, 1.22):                                             # mains courantes
        p.barre([xm - 0.7, 0.95, zmil + dz], [xm - 0.7 + 8.4, G + 0.95, zmil + dz], 0.03, "sy_rouge")
        for k in range(0, 8):
            xk = xm - 0.7 + 1.2 * k
            p.barre([xk, -1.2 * k / 1.4, zmil + dz], [xk, 0.95 - 1.2 * k / 1.4, zmil + dz], 0.025, "sy_rouge")
    p.texte([x1 + 0.05, G + 2.75, zmil], "ENTRÉE", 0.0, 0.26, SOMBRE)
    p.lampes([((x0 + x1) / 2, zmil)], he - 0.1)
    for sz in (-1, 1):                                                   # pignon : ferme de bois apparente
        p.barre([x1 + 0.3, he, zmil + sz * (z1 - z0) / 2], [x1 + 0.3, he + 1.75, (z0 + z1) / 2], 0.08, "sy_bois_brun")
    p.barre([x1 + 0.3, he, z0 - 0.3], [x1 + 0.3, he, z1 + 0.3], 0.08, "sy_bois_brun")
    p.panneau([x1 + 0.04, G + 1.0, z0 + 1.6], 0, 2.0, 0.42, ["CAISSES"], ht=0.22)
    p.panneau([x1 + 0.04, G + 0.9, z1 - 1.5], 0, 1.1, 1.3, ["HORAIRES", "TARIFS"], ht=0.13)
    p.fen([x1, G + 3.6, zmil], 0, 3, 2.4, 1.6, 1.4, cadre="sy_rouge")
    p.fen([(x0 + x1) / 2, G + 0.9, z0], 270, 3, 2.4, 1.6, 1.4, cadre="sy_rouge")
    p.fen([(x0 + x1) / 2, G + 0.9, z1], 90, 3, 2.4, 1.6, 1.4, cadre="sy_rouge")
    p.fen([(x0 + x1) / 2, G + 4.4, z0], 270, 3, 2.4, 1.6, 1.4, cadre="sy_rouge")
    p.fen([(x0 + x1) / 2, G + 4.4, z1], 90, 3, 2.4, 1.6, 1.4, cadre="sy_rouge")
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du parvis au quai central", pts=[[x1 + 4.0, G, zmil], [x1 - 0.4, G, zmil],
                  [xm - 1.2, 0.0, zmil], [5.0, 0.0, zmil], [0.0, 0.0, 12.5], [0.0, 0.0, 7.0]]))
    return dict(cle="sancy_tph_s2_aval", nom="Téléphérique du Sancy, gare aval", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


ZA_PORTE, ZB_PORTE, H_PORTE = 3.9, 6.1, 2.3          # portes des joues de l'ancienne gare aval (ESTIMÉ)


def gare_s1_aval():
    g = GARES["s1_aval"]
    p = P()
    H, zf, zm = g["H"], 15.5, 25.0
    xm, hp = 7.6, 10.6
    # joues bardées de planches grises, à rampant vers l'arrière, sur des piles au nez ; pignon de béton à horloge
    for sx in (-1, 1):
        p.mur(sx * xm - 0.9, sx * xm + 0.9, -1.0, 2.2, -2.0, hp, "sy_bois_gris")
        # (portes ouvertes au droit des escaliers d'accès : la joue était pleine, on n'entrait nulle part à pied —
        # banc_chemin_pied, 27/12/2026 ; hauteur et largeur ESTIMÉES)
        def rampant(z):
            return hp - (hp - 7.2) * (z - 2.2) / (zf - 2.2)
        for za, zb, yb in ((2.2, ZA_PORTE, -2.0), (ZA_PORTE, ZB_PORTE, H_PORTE), (ZB_PORTE, zf, -2.0)):
            p.prisme(yb, [[sx * xm - 0.3, za, rampant(za) - yb], [sx * xm + 0.3, za, rampant(za) - yb],
                          [sx * xm + 0.3, zb, rampant(zb) - yb], [sx * xm - 0.3, zb, rampant(zb) - yb]], "sy_bois_gris", solide=True)
            p.mur(sx * (xm - 0.32), sx * (xm - 0.30), za, zb, max(yb, 0.0), 7.0, "sy_chaux", solide=False)       # intérieur chaulé
        p.mur(sx * xm - 0.3, sx * xm + 0.3, ZA_PORTE, ZB_PORTE, -2.0, 0.0, "sy_beton")                  # seuil
        for z in (ZA_PORTE, ZB_PORTE):                                                                # montants
            p.boite([sx * xm, 0.0, z], [0.68, H_PORTE, 0.10], "sy_bois_brun")
        p.boite([sx * xm, H_PORTE - 0.02, (ZA_PORTE + ZB_PORTE) / 2], [0.68, 0.12, ZB_PORTE - ZA_PORTE + 0.1], "sy_bois_brun")
    p.mur(-xm + 0.9, xm - 0.9, -1.0, -0.5, 7.6, 9.0, "sy_beton", solide=False)
    p.prisme(9.0, [[-xm + 0.9, -1.0, 0.05], [0.0, -1.0, 1.9], [xm - 0.9, -1.0, 0.05], [xm - 0.9, -0.5, 0.05], [0.0, -0.5, 1.9], [-xm + 0.9, -0.5, 0.05]],
             "sy_beton")
    p.horloge([0, 9.85, -1.06], 0.62)
    # piles : soubassement chaulé (photos), couvertine de tôle ; rive du toit ; descentes d'eau
    for sx in (-1, 1):
        p.mur(sx * xm - 0.95, sx * xm + 0.95, -1.05, 2.25, -2.0, 1.6, "sy_chaux", solide=False)
        p.boite([sx * xm, hp, 0.6], [2.0, 0.10, 3.4], "sy_tole")
        p.descente(sx * (xm + 0.42), zf - 0.3, -2.0, 7.0)
        # bardage : couvre-joints horizontaux des joues (deux lisses), fenêtre haute
        for y in (3.2, 6.2):
            p.boite([sx * (xm + 0.32), y, (2.2 + zf) / 2], [0.05, 0.14, zf - 2.2], "sy_bois_gris")
        p.fen([sx * (xm + 0.3), 3.8, 9.0], 0 if sx > 0 else 180, 2, 3.2, 1.3, 1.1, cadre="sy_bois_brun")
    # bardage de planches grises posées À L'HORIZONTALE (photos : clins gris délavés sur les piles, les joues et le
    # bâtiment des machines ; le dessin calculé « lames » est vertical et donnait un carrelage) : matière unie et joints
    # d'ombre en creux tous les 0,8 m, hors des bandeaux de fenêtres. Pas ESTIMÉ.
    def clin(c, lx, lz):
        p.boite(c, [lx, 0.035, lz], "sy_joint_bois")
    for sx in (-1, 1):
        y = 2.4
        while y < hp - 0.3:
            clin([sx * xm, y, -1.01], 1.8, 0.02)                                     # pile, face
            for sf in (-1, 1):
                clin([sx * xm + sf * 0.91, y, 0.6], 0.02, 3.2)                       # pile, flancs
            z1 = zf if y <= 7.0 else 2.2 + (hp - 0.2 - y) / ((hp - 7.2) / (zf - 2.2))
            if z1 > 2.6:
                clin([sx * (xm + 0.31), y, (2.2 + z1) / 2], 0.02, z1 - 2.2)          # joue, dehors
            y += 0.8
    for y in (0.5, 2.75, 3.2, 5.05, 5.5, 5.95):
        clin([-2.0, y, zm + 0.01], 2 * xm + 4.0, 0.02)
        clin([-xm - 4.01, y, (zf + 0.3 + zm) / 2], 0.02, zm - zf - 0.3)
        clin([xm + 0.01, y, (zf + 0.3 + zm) / 2], 0.02, zm - zf - 0.3)
    # ancienne poulie motrice dressée en monument sur un socle de béton, au pied de la gare (photo) : jante, huit
    # rayons, moyeu, tout rouillé. Ø 3 m ESTIMÉ.
    xr, zr, yr, rr = xm + 7.5, -0.5, 2.45, 1.5
    p.boite([xr, -2.0, zr], [1.0, 2.9, 3.4], "sy_beton", solide=True)     # (le sol y est à peu près au niveau du quai)
    for k in range(20):
        a0, a1 = math.radians(18 * k), math.radians(18 * (k + 1))
        p.barre([xr, yr + rr * math.cos(a0), zr + rr * math.sin(a0)], [xr, yr + rr * math.cos(a1), zr + rr * math.sin(a1)], 0.09, "sy_rouille")
    for k in range(8):
        a0 = math.radians(45 * k + 22.5)
        p.barre([xr, yr + 0.2 * math.cos(a0), zr + 0.2 * math.sin(a0)], [xr, yr + rr * math.cos(a0), zr + rr * math.sin(a0)], 0.05, "sy_rouille")
    p.barre([xr - 0.3, yr, zr], [xr + 0.3, yr, zr], 0.24, "sy_rouille")
    for dz in (-0.9, 0.9):
        p.barre([xr, 0.9, zr + dz], [xr, yr, zr], 0.07, "sy_rouille")                     # béquilles
    # signalétique sans marque
    p.panneau([-xm, 2.2, -1.07], 270, 1.5, 0.5, ["1 325 m"], ht=0.26)
    p.panneau([xm + 0.33, 0.5, 9.0], 0, 2.4, 1.6, ["PLAN DES PISTES"], fond="sy_plan", ht=0.14)
    p.panneau([-xm - 0.33, 2.55, 5.0], 180, 2.6, 0.4, ["ACCÈS TÉLÉPHÉRIQUE N° 1"], fond="sy_rouge", encre=BLANC, ht=0.18)
    # rampes des escaliers d'accès, bleues comme les garde-corps des quais
    for sx in (-1, 1):
        for dz in (-1.15, 1.15):
            p.barre([sx * (xm + 0.9), 0.95, 5.0 + dz], [sx * (xm + 3.3), -0.49, 5.0 + dz], 0.03, "sy_bleu")
            for k in range(3):
                p.barre([sx * (xm + 0.9 + 1.2 * k), -0.72 * k, 5.0 + dz], [sx * (xm + 0.9 + 1.2 * k), 0.95 - 0.72 * k, 5.0 + dz], 0.03, "sy_bleu")
    p.texte([0, 8.05, -1.06], "TÉLÉPHÉRIQUE DU SANCY", -90.0, 0.5, SOMBRE)
    # toit à deux pans entre les joues, faîtage dans l'axe, en pente vers l'arrière comme elles ; il part DERRIÈRE le
    # pignon (il passait devant et cachait l'horloge) et son dessous fait le plafond de la halle ; les piles le dépassent
    p.prisme(7.05, [[-xm + 0.3, -0.5, 2.25], [0.0, -0.5, 4.15], [xm - 0.3, -0.5, 2.25], [xm - 0.3, zf, 0.35], [0.0, zf, 1.35], [-xm + 0.3, zf, 0.35]],
             "sy_chaux", dessus="sy_tole")
    voies(p, g, "sy_bleu", "sy_bois_clair", 7.0)
    # fond chaulé à soubassement brun-rouge, portes sombres, porte bleue de sortie ; salle d'attente derrière
    p.mur(-xm, xm, zf, zf + 0.3, -2.0, 9.2, "sy_chaux")
    p.mur(-xm + 0.3, xm - 0.3, zf - 0.03, zf, 0.0, 1.3, "sy_rouge", solide=False)
    for x in (-2.2, 0.0):
        p.boite([x, 0.0, zf - 0.05], [1.0, 2.2, 0.08], "sy_noir")
    p.boite([5.6, 0.0, zf - 0.05], [1.1, 2.2, 0.08], "sy_bleu")
    p.texte([5.6, 2.45, zf - 0.1], "SORTIE", -90.0, 0.22, SOMBRE, lumineux=False)
    p.fen([-5.2, 1.2, zf], 270, 1, 1.8, 1.5, 1.3, cadre="sy_bois_brun")
    # bâtiment de la machinerie et de la salle d'attente, bardé de planches grises, bandeau vitré
    p.mur(-xm - 4.0, xm, zf + 0.3, zm, -2.0, 6.2, "sy_bois_gris")
    p.append(dict(f="toit", c=r2([-2.0, 6.2, (zf + zm) / 2]), t=r2([2 * xm + 5.0, 1.6, zm - zf + 0.8]), retrait=r2([0, (zm - zf) / 2 + 0.4]),
                  m="sy_tole"))
    p.fen([-2.0, 1.0, zm], 90, 7, 2.3, 1.6, 1.5, cadre="sy_bois_brun")
    p.fen([-xm - 4.0, 1.0, (zf + zm) / 2], 180, 3, 2.4, 1.6, 1.5, cadre="sy_bois_brun")
    p.fen([-2.0, 3.6, zm], 90, 7, 2.3, 1.6, 1.2, cadre="sy_bois_brun")                 # bandeau vitré de l'étage (photos)
    p.fen([-xm - 4.0, 3.6, (zf + zm) / 2], 180, 3, 2.4, 1.6, 1.2, cadre="sy_bois_brun")
    p.mur(-xm - 4.05, xm + 0.05, zf + 0.25, zm + 0.05, -2.0, 0.2, "sy_chaux", solide=False)     # soubassement chaulé
    p.boite([-xm - 4.06, 0.2, zm - 1.6], [0.08, 2.1, 1.0], "sy_rouge")             # porte de service
    p.descente(-xm - 4.1, zm + 0.1, -2.0, 6.2)
    p.lampes([(-5.6, 4.0), (5.6, 4.0), (0.0, 4.0), (-5.6, 11.0), (5.6, 11.0), (0.0, 12.0)], 6.95)
    # contrepoids des porteurs (tension en gare aval), pendus dans deux puits ouverts au fond des voies ; machinerie
    for sx in (-1, 1):
        x = sx * g["voie"] / 2
        p.mur(x - 1.2, x + 1.2, zf - 2.6, zf - 2.4, 0.0, 1.1, "sy_beton", solide=True)
        p.append(dict(f="contrepoids", c=r2([x, 0.4, zf - 1.3]), r=0.9, h=2.4, m="sy_beton", ligne=S1, brin="porteur", cote=sx,
                      gain=1.0, course=[-1.2, 1.2], haut=H + 0.6))
        p.boite([x, H + 0.6, zf - 1.3], [0.5, 0.4, 2.0], "sy_bleu")
    # accès : quelques marches de chaque côté du nez, du terrain au quai (le relief affiché y est au niveau du quai,
    # relevé du 27/12/2026 : les marches sont sous la neige, le chemin part du terrain)
    for sx in (-1, 1):
        p.escalier(sx * (xm + 0.9), 5.0, 0.0, 8, (sx, 0), 2.4, "sy_beton")
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du terrain au quai central", pts=[[xm + 3.6, 0.1, 5.0], [xm + 0.9, 0.0, 5.0],
                  [5.9, 0.0, 5.0], [5.9, 0.0, 12.5], [0.0, 0.0, 12.5], [0.0, 0.0, 7.0]]))
    return dict(cle="sancy_tph_s1_aval", nom="Ancien téléphérique du Sancy, gare aval", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


# Gare amont commune aux deux téléphériques (reportages : « la gare amont, commune avec le téléphérique du Sancy n° 2 » ;
# plan relevé le 27/12/2026 sur la photo aérienne de l'IGN et l'emprise de la BD TOPO) : UN bâtiment, deux halles qui
# communiquent sans mur ni barrière, celle du Sancy II (toit plat) à l'ouest, celle de l'ancien (pignon) à l'est ; le
# restaurant de pierre entoure l'ancienne halle à l'est et derrière. Façade sur le vide : de larges trumeaux pleins et
# quatre baies hautes et étroites, SANS rien en travers (retour d'utilisateur du 27/12/2026 : « grosse barre
# horizontale devant les baies » — la poutre d'ancrage, supprimée ; quai central encombré, dégagé).
X_COMMUN = 7.15                 # limite entre les deux halles, repère du Sancy II
Z_NEZ, Z_FOND = -4.3, 16.0
DEMI_BAIE = 2.1
HAUT_BAIE = 9.6


def commun_s1(z1):
    """Abscisse, dans le repère de l'ancien téléphérique, de la limite des deux halles à la profondeur z1."""
    g2, g1 = GARES["s2_amont"], GARES["s1_amont"]
    f2, f1 = g2["fond"], g1["fond"]
    e2, e1 = (f2[1], -f2[0]), (f1[1], -f1[0])
    ox = (g1["nez"][0] - g2["nez"][0]) * e2[0] + (g1["nez"][1] - g2["nez"][1]) * e2[1] + z1 * (f1[0] * e2[0] + f1[1] * e2[1])
    return (X_COMMUN - ox) / (e1[0] * e2[0] + e1[1] * e2[1])


def s1_vers_s2(x, z):
    """Point du repère de l'ancien téléphérique, dans celui du Sancy II."""
    g2, g1 = GARES["s2_amont"], GARES["s1_amont"]
    f2, f1 = g2["fond"], g1["fond"]
    e2, e1 = (f2[1], -f2[0]), (f1[1], -f1[0])
    wx = g1["nez"][0] + x * e1[0] + z * f1[0] - g2["nez"][0]
    wz = g1["nez"][1] + x * e1[1] + z * f1[1] - g2["nez"][1]
    return wx * e2[0] + wz * e2[1], wx * f2[0] + wz * f2[1]


def facade_amont(p, g, xa, xb, hh, fen):
    """Façade sur le vide, de xa à xb : trois trumeaux pleins jusqu'au terrain, linteau, fenêtres du quai."""
    v = g["voie"] / 2
    for x0, x1 in ((xa, -v - DEMI_BAIE), (-v + DEMI_BAIE, v - DEMI_BAIE), (v + DEMI_BAIE, xb)):
        p.mur(x0, x1, Z_NEZ, Z_NEZ + 0.4, -10.0, hh, "sy_ocre")
        if fen and x1 - x0 > 1.3:
            p.fen([(x0 + x1) / 2, 1.0, Z_NEZ], 270, 1, 1.0, 0.9, 1.3, cadre="sy_beton")
    for sx in (-1, 1):
        p.mur(sx * v - DEMI_BAIE, sx * v + DEMI_BAIE, Z_NEZ, Z_NEZ + 0.4, HAUT_BAIE, hh, "sy_ocre", solide=False)
    # déflecteur de tôle claire au pied du trumeau central (photos)
    p.boite([0, -1.6, Z_NEZ - 0.16], [2 * (v - DEMI_BAIE) - 0.2, 2.3, 0.14], "sy_tole_claire")


def baies_amont(p, g, h_plafond):
    """Autour des cabines à quai : garde-corps bordeaux à soubassement plein (photos), butoirs, console d'ancrage."""
    v, H = g["voie"] / 2, g["H"]

    def barriere(xb, z0, z1):
        p.boite([xb, 0.05, (z0 + z1) / 2], [0.035, 0.5, z1 - z0], "sy_bordeaux")
        for y in (0.72, 0.92, 1.12):
            p.barre([xb, y, z0], [xb, y, z1], 0.028, "sy_bordeaux")
        for z in (z0, (z0 + z1) / 2, z1):
            p.boite([xb, 0.0, z], [0.07, 1.16, 0.07], "sy_bordeaux")
    for sx in (-1, 1):
        for sb in (-1, 1):
            barriere(sx * v + sb * 1.75, -3.85, -0.95)
            barriere(sx * v + sb * 1.75, 0.95, 3.1)
        p.boite([sx * v, -0.15, 3.17], [1.5, 0.75, 0.06], "sy_bordeaux")
        for dx in (-0.45, 0.45):
            p.barre([sx * v + dx, 0.25, 3.17], [sx * v + dx, 0.25, 2.93], 0.11, "sy_caoutchouc")
        # le sabot où passe le porteur (posé par le moteur, derrière la cabine) pend au plafond par deux tirants
        for z in (3.9, 5.1):
            p.barre([sx * v, H + 1.6, z], [sx * v, h_plafond(sx * v), z], 0.06, "sy_galva")


def fond_amont(p, g, xa, xb, hh, sortie):
    """Mur du fond, de xa à xb : porte de sortie ouverte au milieu, fentes hautes des porteurs et des tracteurs."""
    v = g["voie"] / 2
    z0, z1 = Z_FOND, Z_FOND + 0.3
    p.mur(xa, -1.1, z0, z1, -3.0, 3.4, "sy_ocre")
    p.mur(1.1, xb, z0, z1, -3.0, 3.4, "sy_ocre")
    p.mur(-1.1, 1.1, z0, z1, 2.3, 3.4, "sy_ocre")
    p.mur(-1.1, 1.1, z0, z1, -3.0, 0.0, "sy_beton")                        # seuil
    for x0, x1 in ((xa, -v - 0.5), (-v + 0.5, v - 0.5), (v + 0.5, xb)):
        if x1 - x0 > 0.1:
            p.mur(x0, x1, z0, z1, 3.4, hh, "sy_ocre")
    for sx in (-1, 1):
        p.mur(sx * v - 0.5, sx * v + 0.5, z0, z1, 9.4, hh, "sy_ocre", solide=False)
        p.boite([sx * 1.16, 0.0, z0 - 0.04], [0.12, 2.3, 0.10], "sy_bordeaux")
    p.boite([0.0, 2.3, z0 - 0.04], [2.44, 0.12, 0.10], "sy_bordeaux")
    p.texte([0.0, 2.55, z0 - 0.1], sortie, -90.0, 0.2, BLANC)


SOL_SOMMET = Path(__file__).resolve().parent / "sancy_sommet_sol.json"
# pente du dessous de la caisse à l'arrivée (m par m, banc_ligne_tph --haut du 26/12/2026)
PENTE_ARRIVEE = {"s2_amont": 0.62, "s1_amont": 0.46}


def _sol_sommet():
    """Altitude du relief affiché au sommet (relevé du banc_ligne_tph --grille, repère de la gare amont du Sancy II) :
    fonction (x, z du jeu) → altitude, bilinéaire."""
    d = json.loads(SOL_SOMMET.read_text(encoding="utf-8"))
    g = GARES["s2_amont"]
    f = g["fond"]
    ex = (f[1], -f[0])

    def sol(wx, wz):
        dx, dz = wx - g["nez"][0], wz - g["nez"][1]
        u = (dx * ex[0] + dz * ex[1] - d["x0"]) / d["pas"]
        w = (dx * f[0] + dz * f[1] - d["z0"]) / d["pas"]
        u = min(max(u, 0.0), d["nx"] - 1.001)
        w = min(max(w, 0.0), d["nz"] - 1.001)
        i, j = int(u), int(w)
        a, b = u - i, w - j
        h = d["h"]
        n = d["nx"]
        return ((h[j * n + i] * (1 - a) + h[j * n + i + 1] * a) * (1 - b)
                + (h[(j + 1) * n + i] * (1 - a) + h[(j + 1) * n + i + 1] * a) * b)
    return sol


def sol_sommet(p):
    """Devant et sous les deux halles, le terrain où les cabines arrivent : le relief du jeu garde un replat au niveau
    des quais jusqu'à 6 à 8 m devant le nez, que la caisse, montant dans la pente du câble, traversait (jusqu'à 3,4 m
    sous le sol, mesuré). UN rocher fin (repère de la gare du Sancy, il porte aussi les voies de l'ancien téléphérique)
    remplace le relief sur toute la largeur : un glacis continu, 1,8 m sous le dessous des caisses, de la pente de
    leur arrivée, sans arête entre les voies (quatre tranchées séparées, le 26/12 : aspect de rampes) ; il rejoint le
    relief là où celui-ci plonge plus vite que les cabines (16 à 21 m devant le nez), et par une paroi raide du côté
    du piton voisin. Neige sur le glacis (peu pentu), roche sur les parois. ESTIMÉ : garde, raideur des parois."""
    g2, g1 = GARES["s2_amont"], GARES["s1_amont"]
    sol = _sol_sommet()
    f2, f1 = g2["fond"], g1["fond"]
    e2, e1 = (f2[1], -f2[0]), (f1[1], -f1[0])
    k2, k1 = PENTE_ARRIVEE["s2_amont"], PENTE_ARRIVEE["s1_amont"]
    v1 = g1["voie"] / 2

    def glacis(z, k):
        return -2.2 - k * max(-z, 0.0) + 6.0 * max(z - 3.5, 0.0)
    pas, xa, xb, z0, z1 = 0.25, -9.0, 24.0, -22.0, 3.5
    nx, nz = int(round((xb - xa) / pas)) + 1, int(round((z1 - z0) / pas)) + 1
    hs = []
    for j in range(nz):
        z = z0 + j * pas
        for i in range(nx):
            x = xa + i * pas
            wx, wz = g2["nez"][0] + x * e2[0] + z * f2[0], g2["nez"][1] + x * e2[1] + z * f2[1]
            h0 = sol(wx, wz) - g2["y"]
            dx, dz = wx - g1["nez"][0], wz - g1["nez"][1]
            x1, zz1 = dx * e1[0] + dz * e1[1], dx * f1[0] + dz * f1[1]
            c2 = glacis(z, k2) + 4.0 * max(x - 9.0, 0.0)
            c1 = glacis(zz1, k1) + 4.0 * max(-v1 - 3.0 - x1, 0.0) + 3.0 * max(x1 - v1 - 4.0, 0.0)
            creux = max(h0 - min(c2, c1), 0.0) * min(max((z + 21.0) / 5.0, 0.0), 1.0)
            bord = i in (0, nx - 1) or j in (0, nz - 1)
            hs.append(h0 + 0.03 if bord else h0 - creux)
    # pied et crête des parois arrondis (deux passes 1-4-6-4-1 dans chaque sens, bords tenus) : l'arête vive, de biais dans
    # la maille, et la limite neige / roche qui la suit (une matière par facette) y faisaient des dents de scie de 0,5 m (essais du 27/12/2026)
    noyau = ((-2, 1), (-1, 4), (0, 6), (1, 4), (2, 1))
    for saut in (1, nx, 1, nx):
        av = hs[:]
        for j in range(2, nz - 2):
            for i in range(2, nx - 2):
                k = j * nx + i
                hs[k] = sum(w * av[k + d * saut] for d, w in noyau) / 16.0
    hs = [round(max(h + 40.0, 0.0), 3) for h in hs]          # (au millimètre : au centimètre, facettes visibles au pas de 0,25 m)
    p.append(dict(f="relief", c=r2([(xa + xb) / 2, -40.0, (z0 + z1) / 2]), pas=pas, n=[nx, nz], h=hs, m="sy_roche",
                  m_plat="sy_neige", percer=r2([xa, xb, z0, z1]), solide=True))


def gare_s2_amont():
    g = GARES["s2_amont"]
    p = P()
    v, H = g["voie"] / 2, g["H"]
    xa, xb, zf, hh = -v - 3.9, X_COMMUN, Z_FOND, 12.2
    facade_amont(p, g, xa, xb, hh, True)
    p.texte([0, 10.6, Z_NEZ - 0.06], "LE SANCY  1 780 m", -90.0, 0.6, SOMBRE)
    p.mur(xa, xa + 0.4, Z_NEZ, zf, -24.0, hh, "sy_ocre")
    p.fen([xa, 1.2, 6.0], 180, 3, 4.6, 1.8, 2.0, cadre="sy_beton")
    # côté de l'ancienne halle : rien qu'une retombée sous le toit et un poteau, on passe d'un quai à l'autre
    p.mur(xb - 0.3, xb, Z_NEZ, zf + 0.3, 9.8, hh, "sy_ocre", solide=False)
    p.boite([xb - 0.15, 0.0, 6.0], [0.4, 9.8, 0.4], "sy_ocre", solide=True)
    # l'ancienne halle est 4,3 m plus en avant : retour de mur devant la façade, et derrière elle jusqu'au fond
    za1, zf1 = s1_vers_s2(commun_s1(Z_NEZ), Z_NEZ)[1], s1_vers_s2(commun_s1(zf), zf)[1]
    p.mur(xb - 0.3, xb, za1 + 0.05, Z_NEZ, -10.0, 10.3, "sy_ocre")
    p.mur(xb - 0.3, xb, zf1, zf + 0.3, -3.0, 9.8, "sy_ocre")
    q = [(xb - 0.05, za1 + 0.4), s1_vers_s2(-6.2, Z_NEZ + 0.4), s1_vers_s2(-6.2, 1.0), (xb - 0.05, Z_NEZ + 0.4)]
    p.append(dict(f="prisme", c=[0, -0.45, 0], pts=[r2((x, z, 0.52)) for x, z in q], m="sy_beton", solide=True))
    # sol commun : il recouvre la rencontre des deux quais (deux dalles au même niveau clignoteraient)
    p.append(dict(f="prisme", c=[0, -0.45, 0], pts=[r2(q) for q in ((v + 1.75, Z_NEZ + 0.4, 0.52), (xb + 2.0, Z_NEZ + 0.4, 0.52),
                  (xb + 1.2, zf1 - 0.05, 0.52), (xb - 0.05, zf1 - 0.05, 0.52), (xb - 0.05, zf, 0.52), (v + 1.75, zf, 0.52))], m="sy_beton", solide=True))
    # toit plat débordant (photos), rive sombre
    p.boite([(xa + xb) / 2 - 0.4, hh, (zf + Z_NEZ) / 2], [xb - xa + 0.8, 0.35, zf - Z_NEZ + 1.6], "sy_beton")
    p.boite([(xa + xb) / 2 - 0.4, hh + 0.35, (zf + Z_NEZ) / 2], [xb - xa + 0.9, 0.12, zf - Z_NEZ + 1.7], "sy_tole")
    p.mur(xa, xb, 3.2, 3.6, -10.0, -0.5, "sy_beton", solide=False)          # soutènement sous les quais
    baies_amont(p, g, lambda x: hh)
    fond_amont(p, g, xa, xb, hh, "SORTIE")
    p.lampes([(-v - 2.4, 1.0), (0.0, 1.0), (-v - 2.4, 10.0), (0.0, 13.0), (v + 2.2, 10.0)], hh - 0.1)
    sol_sommet(p)
    # appentis derrière la halle (photo aérienne) : préau ouvert de la sortie, toit de tôle à un pan
    x0, x1, z0, z1 = -8.0, 2.6, zf + 0.3, zf + 4.4
    p.append(dict(f="prisme", c=[0, 3.0, 0], pts=[r2(q) for q in ((x0 - 0.4, z0, 1.1), (x1 + 0.4, z0, 1.1), (x1 + 0.4, z1 + 0.5, 0.2),
                  (x0 - 0.4, z1 + 0.5, 0.2))], m="sy_beton", dessus="sy_tole_claire", solide=False))
    p.mur(x0, -1.6, z0, z1, -24.0, 3.0, "sy_ocre")
    p.fen([-5.0, 1.0, z1], 90, 2, 2.8, 1.5, 1.1, cadre="sy_beton")
    # dalle de plain-pied jusqu'au local de renvoi et au plateau : le terrain y creuse de 1 m du côté ouest
    p.mur(-1.6, 4.6, z0, zf + 8.6, -4.0, 0.03, "sy_sol")
    p.garde((-1.5, z1), (-1.5, zf + 8.5), 0.03, "sy_bleu")
    p.boite([x1, 0.0, z1 - 0.1], [0.25, 3.2, 0.25], "sy_beton", solide=True)
    p.texte([0.4, 2.62, z1 + 0.52], "TÉLÉPHÉRIQUES", 90.0, 0.24, SOMBRE)
    # local de renvoi des tracteurs (reportage : « faute de place, renvoyés dans un petit local à l'extérieur ») et
    # fosse de leur contrepoids ; emprise de la photo aérienne
    xc, za = -1.4, zf + 8.6
    p.mur(xc - 3.6, xc + 3.6, za, za + 0.25, -3.0, 3.4, "sy_beton")
    p.mur(xc - 3.6, xc + 3.6, za + 7.75, za + 8.0, -3.0, 3.4, "sy_beton")
    for sx in (-1, 1):
        p.mur(xc + sx * 3.6 - 0.12, xc + sx * 3.6 + 0.12, za, za + 8.0, -3.0, 0.9, "sy_beton")
        p.mur(xc + sx * 3.6 - 0.12, xc + sx * 3.6 + 0.12, za, za + 8.0, 2.5, 3.4, "sy_beton", solide=False)
        p.fen([xc + sx * 3.72, 0.9, za + 4.0], 0 if sx > 0 else 180, 3, 2.3, 1.9, 1.6, cadre="sy_beton")
        p.append(dict(f="poulie", c=r2([xc + sx * 1.3, 1.75, za + 2.5]), axe=[1, 0, 0], r=1.45, r_cable=1.45, rapport=-sx * 1.0, l=0.2,
                      style="roue", m="sy_rouge", ligne=S2, cote=sx))
        for dx in (-0.14, 0.14):
            p.barre([sx * v + dx, 8.3, 4.2], [xc + sx * 1.3 + dx * 0.5, 3.15, za + 2.4], 0.014, "sy_cable")
    p.boite([xc, 3.4, za + 4.0], [8.4, 0.25, 9.2], "sy_beton")
    p.boite([xc + 1.3, 0.0, za - 0.04], [1.0, 2.1, 0.08], "sy_porte")
    p.boite([xc - 1.2, 1.4, za - 0.04], [1.2, 1.2, 0.08], "sy_porte")
    p.boite([xc, 3.3, za + 4.0], [0.4, 0.06, 1.2], "sy_lampe")
    p.append(dict(f="contrepoids", c=r2([xc, -2.4, za + 5.8]), r=0.9, h=2.4, m="sy_beton", ligne=S2, brin="tracteur", cote=1, gain=1.0,
                  course=[-1.2, 1.2], haut=3.2))
    # UNE tomme d'ancrage, derrière le local : les deux porteurs s'y enroulent (photos, photo aérienne)
    xt, zt = 0.0, 39.0
    p.prisme(-3.0, [[xt - 4.2, zt - 4.6, 3.1], [xt + 4.2, zt - 4.6, 3.1], [xt + 4.2, zt + 4.0, 4.0], [xt - 4.2, zt + 4.0, 4.0]], "sy_beton", solide=True)
    p.cyl([xt, 0.6, zt], 3.0, 1.3, "sy_beton", solide=True)
    for k in range(4):
        p.cyl([xt, 0.72 + 0.26 * k, zt], 3.06, 0.16, "sy_cable")
    for k in range(8):
        a = math.radians(45 * k + 20)
        p.boite([xt + 3.12 * math.cos(a), 0.6, zt + 3.12 * math.sin(a)], [0.16, 1.5, 0.16], "sy_noir", cap=round(-math.degrees(a), 1))
    for sx in (-1, 1):
        p.barre([sx * v, H + 2.6, 5.5], [xt + sx * 3.05, 1.5, zt - 0.4], 0.03, "sy_cable")
        p.boite([xt + sx * 3.05, 0.6, zt - 3.6], [0.45, 0.9, 0.45], "sy_bleu")
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la terrasse au quai central", pts=[[6.0, 0.0, z1 + 2.6], [1.0, 0.0, z1 + 2.0],
                  [0.0, 0.0, zf - 2.5], [0.0, 0.0, 4.5], [0.0, 0.0, 0.5]]))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du quai du Sancy II au quai de l'ancien", pts=[[0.0, 0.0, 8.0], [6.0, 0.0, 9.0],
                  [9.5, 0.0, 9.0]]))
    return dict(cle="sancy_tph_s2_amont", nom="Téléphérique du Sancy, gare amont", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


def gare_s1_amont():
    g = GARES["s1_amont"]
    p = P()
    v, H = g["voie"] / 2, g["H"]
    xb, zf = v + 3.9, Z_FOND
    h_faite, pente = 13.2, 0.38

    def h_toit(x):
        return h_faite - pente * abs(x)
    c0, c1 = commun_s1(Z_NEZ), commun_s1(zf)
    bas = h_toit(xb)
    facade_amont(p, g, c0, xb, bas, True)
    p.texte([0, 9.75, Z_NEZ - 0.06], "ANCIEN TÉLÉPHÉRIQUE", -90.0, 0.4, SOMBRE)
    # pignons au-dessus des murs, toit de tôle à deux pans qui s'arrête à la halle voisine
    for z0, z1, xg, m in ((Z_NEZ, Z_NEZ + 0.4, c0, "sy_ocre"), (zf, zf + 0.3, c1, "sy_tole_claire")):
        p.append(dict(f="prisme", c=[0, bas - 0.01, 0], m=m, solide=False, pts=[[round(x, 2), z, round(max(h_toit(x) - bas, 0.0) + 0.02, 2)] for x, z in
                      ((xg, z0), (0.0, z0), (xb, z0), (xb, z1), (0.0, z1), (xg, z1))]))
    za, zb = Z_NEZ - 0.8, zf + 0.8
    ca, cb = commun_s1(za), commun_s1(zb)
    e = 0.22
    # (un prisme par pan : dessous plat au niveau de l'égout — le plafond de la halle —, dessus en pente)
    for xs in (((ca, za), (0.0, za), (0.0, zb), (cb, zb)), ((0.0, za), (xb + 0.8, za), (xb + 0.8, zb), (0.0, zb))):
        p.append(dict(f="prisme", c=[0, round(bas - 0.3, 2), 0], m="sy_tole_claire", solide=False,
                      pts=[[round(x, 2), round(z, 2), round(h_toit(x) - bas + 0.3 + e, 2)] for x, z in xs]))
    p.mur(xb - 0.4, xb, Z_NEZ, zf, -6.0, bas, "sy_ocre")
    p.mur(c0, xb, 3.2, 3.6, -10.0, -0.5, "sy_beton", solide=False)
    baies_amont(p, g, lambda x: bas - 0.3)
    fond_amont(p, g, c1, xb, bas, "SORTIE  RESTAURANT")
    p.lampes([(0.0, 1.0), (v + 2.2, 1.0), (0.0, 12.0), (v + 2.2, 10.0)], bas - 0.4)
    # restaurant (photos, photo aérienne) : pierre sombre, larges fenêtres, toit débordant ; il longe la halle à l'est et
    # passe derrière elle ; un couloir le traverse dans l'axe de la porte de la halle
    x1, z0, z1 = xb + 5.6, zf + 0.3, zf + 6.0
    x0 = c1 + 0.4
    p.mur(x0, -1.1, z0, z1, -4.0, 3.4, "sy_basalte")
    p.mur(1.1, x1, z0, z1, -4.0, 3.4, "sy_basalte")
    p.mur(xb, x1, 2.0, z0, -4.0, 3.4, "sy_basalte")
    p.mur(-1.1, 1.1, z0, z1, -4.0, 0.0, "sy_sol")
    p.mur(-1.1, 1.1, z0, z1, 2.4, 3.4, "sy_chaux", solide=False)
    p.boite([0.0, 2.32, (z0 + z1) / 2], [0.4, 0.06, 1.2], "sy_lampe")
    for sx in (-1, 1):
        p.mur(sx * 1.08, sx * 1.10, z0, z1, 0.0, 2.4, "sy_chaux", solide=False)
        p.boite([sx * 1.16, 0.0, z1 + 0.02], [0.12, 2.3, 0.10], "sy_bordeaux")
    p.boite([0.0, 2.3, z1 + 0.02], [2.44, 0.12, 0.10], "sy_bordeaux")
    p.texte([0.0, 2.55, z1 + 0.06], "TÉLÉPHÉRIQUES", 90.0, 0.22, BLANC)
    # toit du restaurant : une aile derrière, une aile à l'est, qui s'arrêtent AUX murs de la halle (elles la traversaient)
    p.mur(x0, x1 + 0.8, z0, z1 + 0.9, 3.4, 3.65, "sy_tole", solide=False)
    p.mur(xb, x1 + 0.8, 1.2, z0, 3.4, 3.65, "sy_tole", solide=False)
    p.fen([(1.1 + x1) / 2 + 0.6, 0.9, z1], 90, 4, 2.7, 2.0, 1.5, cadre="sy_bois_brun")
    p.fen([x1, 0.9, (2.0 + z1) / 2], 0, 6, 3.1, 2.2, 1.5, cadre="sy_bois_brun")
    p.fen([(xb + x1) / 2, 0.9, 2.0], 270, 2, 2.5, 1.8, 1.5, cadre="sy_beton")
    p.texte([x1 - 3.0, 2.72, z1 + 0.05], "RESTAURANT", 90.0, 0.34, BLANC)
    p.barre([x1 - 0.8, 0.6, z1 + 0.3], [x1 - 0.8, 4.6, z1 + 0.3], 0.18, "sy_galva")
    # terrasse à l'est (photo aérienne) : dalle de plain-pied et garde-corps
    p.mur(x1, x1 + 8.0, 5.0, z1 + 1.0, -3.0, 0.35, "sy_sol")
    for a, b in (((x1 + 0.2, 5.0), (x1 + 8.0, 5.0)), ((x1 + 8.0, 5.0), (x1 + 8.0, z1 + 1.0))):
        p.garde(a, b, 0.35, "sy_bois_brun")
    p.panneau([-3.0, 1.2, z1 + 0.04], 90, 2.2, 0.8, ["PUY DE SANCY", "1 886 m"], ht=0.16)
    # poulies de renvoi des tracteurs dans la halle (reportage), bleues, contre le fond
    for sx in (-1, 1):
        p.append(dict(f="poulie", c=r2([sx * v, H - 1.2, zf - 1.5]), axe=[1, 0, 0], r=1.1, r_cable=1.1, rapport=-sx * 1.0, l=0.18,
                      style="roue", m="sy_bleu", ligne=S1, cote=sx))
        p.boite([sx * v, 0.0, zf - 1.5], [0.4, H - 1.2, 0.5], "sy_beton", solide=True)
        for dx in (-0.14, 0.14):
            p.barre([sx * v + dx, 7.6, 4.2], [sx * v + dx * 0.5, H - 0.12, zf - 1.6], 0.012, "sy_cable")
    # tomme d'ancrage d'origine, au pied du restaurant : les deux porteurs sortent par-dessus le toit
    xt, zt = -1.0, z1 + 9.0
    p.cyl([xt, -1.4, zt], 2.3, 2.6, "sy_beton", solide=True)
    for k in range(4):
        p.cyl([xt, 0.0 + 0.26 * k, zt], 2.36, 0.16, "sy_cable")
    for sx in (-1, 1):
        p.barre([sx * v, H + 2.4, 5.5], [xt + sx * 2.35, 0.8, zt - 0.3], 0.026, "sy_cable")
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du plateau au quai central de l'ancien téléphérique", pts=[[3.0, 0.0, z1 + 3.0], [0.0, 0.0, z1 + 2.0],
                  [0.0, 0.0, zf - 2.5], [0.0, 0.0, 4.5], [0.0, 0.0, 0.5]]))
    return dict(cle="sancy_tph_s1_amont", nom="Ancien téléphérique du Sancy, gare amont", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


def _valeur(texte, cle):
    """Étendue (début, fin) de la valeur de la clé de premier niveau `cle` dans le texte du complément, ou None."""
    dec = json.JSONDecoder()
    i = texte.index("{") + 1
    while True:
        while texte[i] in " \t\r\n,":
            i += 1
        if texte[i] == "}":
            return None
        k, j = dec.raw_decode(texte, i)
        j = texte.index(":", j) + 1
        while texte[j] in " \t\r\n":
            j += 1
        _, fin = dec.raw_decode(texte, j)
        if k == cle:
            return j, fin
        i = fin


def ecrire(neufs):
    """Remplace dans le complément les seuls édifices « sancy_tph_* » et matières « sy_* », par édition du texte."""
    texte = COMPLEMENT.read_text(encoding="utf-8")                # (relu juste avant d'écrire)
    lignes = [json.dumps(dict(e, pieces=list(e["pieces"])), ensure_ascii=False, separators=(",", ":")) for e in neufs]
    dec = json.JSONDecoder()
    et = _valeur(texte, "edifices")
    if et is None:
        fin = texte.rstrip().rindex("}")
        texte = texte[:fin].rstrip() + ',\n "edifices": [\n  ' + ",\n  ".join(lignes) + "\n ]\n" + texte[fin:]
    else:
        gardes, i = [], et[0] + 1
        while True:
            while texte[i] in " \t\r\n,":
                i += 1
            if texte[i] == "]":
                break
            e, j = dec.raw_decode(texte, i)
            if not str(e.get("cle", "")).startswith("sancy_tph_"):
                gardes.append(texte[i:j])
            i = j
        texte = texte[:et[0]] + "[\n  " + ",\n  ".join(gardes + lignes) + "\n ]" + texte[et[1]:]
    mt = _valeur(texte, "matieres")
    mats = ",\n  ".join('"%s": %s' % (k, json.dumps(v)) for k, v in MATIERES.items())
    if mt is None:
        fin = texte.rstrip().rindex("}")
        texte = texte[:fin].rstrip() + ',\n "matieres": {\n  ' + mats + "\n }\n" + texte[fin:]
    else:
        gardes, i = [], mt[0] + 1
        while True:
            while texte[i] in " \t\r\n,":
                i += 1
            if texte[i] == "}":
                break
            k, j = dec.raw_decode(texte, i)
            j = texte.index(":", j) + 1
            _, fin = dec.raw_decode(texte, j + len(texte[j:]) - len(texte[j:].lstrip()))
            if not k.startswith("sy_"):
                gardes.append(texte[i:fin])
            i = fin
        texte = texte[:mt[0]] + "{\n  " + ",\n  ".join(gardes + [mats]) + "\n }" + texte[mt[1]:]
    json.loads(texte)
    COMPLEMENT.write_text(texte, encoding="utf-8")


def main() -> None:
    neufs = [gare_s2_aval(), gare_s1_aval(), gare_s2_amont(), gare_s1_amont()]
    ecrire(neufs)
    for e in neufs:
        print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
