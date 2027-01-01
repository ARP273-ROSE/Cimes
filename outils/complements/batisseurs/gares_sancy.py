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
Mesuré : emprise, faîtes, terrain et altitude des quais au LiDAR HD et à la BD TOPO de l'IGN (30/12/2026 ; quais du
haut à 1 778,2 m : le RGE ALTI, lissé sur les arêtes, donne 6 à 10 m de moins) ; câble à 5,96 m et 5,66 m du quai
(suspentes du jeu). Fiches : gare motrice en bas, tension des tracteurs par contrepoids en haut, porteurs ancrés en bas
dans la salle des machines et sur tommes en haut (Sancy), tendus par contrepoids en bas (ancien Sancy).
ESTIMÉ : voies de 6,0 m et 5,4 m, intérieurs, mobilier des entrées, place des organes, couleurs relevées à l'œil.
Terrain au pas de 1 m autour des gares et du pylône : sancy_sommet_sol.json, sancy_aval_sol.json, sancy_pylone_sol.json
(LiDAR HD, licence ouverte).

Le moteur ne pose que les quais (« gare_batie » : « les_deux », « quai_bati ») ; les câbles vont en ligne droite à la
salle des machines en bas, au renvoi et à la tomme en haut (« fond_porteur_* », « fond_tracteur_* »).

Usage : python3 outils/complements/batisseurs/gares_sancy.py, puis outils/completer_station.py. Le complément n'est
PAS réécrit : seuls les édifices « sancy_tph_* » et les matières « sy_* » y sont remplacés, le reste du texte est gardé
tel quel (d'autres bâtisseurs et des retouches à la main y vivent).
"""
import json
import math
from pathlib import Path

M_PAR_DEGRE = 111320.0            # celui du jeu (remontees_domaine.gd, M_LAT) ; avec un autre, la gare tombe à côté de ses cabines
COMPLEMENT = Path(__file__).resolve().parent.parent / "sancy.json"
S2, S1 = "tph56_sancy", "tph30_sancy_1"
# nez (x, z du jeu), sens vers le fond de la gare, niveau du quai (banc_altitude_gares)
GARES = {
    "s2_aval": dict(nez=(331.7, -738.13), fond=(0.0839, -0.9965), y=1340.3, voie=6.0, H=5.96),
    "s1_aval": dict(nez=(505.0, -670.95), fond=(0.2515, -0.9679), y=1340.7, voie=5.4, H=5.66),
    "s2_amont": dict(nez=(246.4, 274.81), fond=(-0.0839, 0.9965), y=1778.2, voie=6.0, H=5.96),
    "s1_amont": dict(nez=(258.2, 279.11), fond=(-0.2515, 0.9679), y=1778.2, voie=5.4, H=5.66, bw=1.24),
}
# pente du porteur derrière la cabine à quai (m par m, à vide, vers le fond de la gare), mesurée : banc_fonds_cables.gd
PENTES = {"s2_aval": -0.3010, "s1_aval": -0.3760, "s2_amont": 0.5650, "s1_amont": 0.4073}
PENTE_AVAL = {"s2_aval": 0.301, "s1_aval": 0.376}
DY_TRACTEUR = 0.32                                            # tracteurs sous le porteur (Y_TRACTEUR_TPH du jeu)
R_CABLE = 0.02


def enrouler(gare, dy, suite):
    """Tracé d'un câble derrière la cabine : il arrive droit dans la pente du porteur (dy m dessous) et passe SUR des
    poulies ou des selles, toujours à leur tangente : aucun coude sans appui. suite : ("roue", z, R) pour la première,
    posée sous le câble, puis ("roue", z, R, y) ou ("point", z, y). Rend les centres, et les points [recul, hauteur]."""
    h0, p = GARES[gare]["H"] - dy, PENTES[gare]
    a = math.atan(p)
    _, zc, rr = suite[0]
    rr += R_CABLE
    yc = h0 + p * (zc - rr * math.sin(a)) - rr * math.cos(a)
    centres, pts = [(zc, round(yc, 3))], [[round(zc - rr * math.sin(a), 3)]]
    for s in suite[1:]:
        r1 = s[2] + R_CABLE if s[0] == "roue" else 0.0
        z1, y1 = s[1], (s[3] if s[0] == "roue" else s[2])
        d = math.hypot(z1 - zc, y1 - yc)
        b = math.atan2(y1 - yc, z1 - zc) - math.asin((rr - r1) / d)          # pente du brin suivant (tangente commune)
        while b > a + 1e-6:
            b -= 2 * math.pi
        n = max(1, math.ceil((a - b) / math.radians(7.0)))
        for k in range(1, n + 1):
            t = a + (b - a) * k / n
            pts.append([round(zc - rr * math.sin(t), 3), round(yc + rr * math.cos(t), 3)])
        if s[0] == "roue":
            pts.append([round(z1 - r1 * math.sin(b), 2), round(y1 + r1 * math.cos(b), 2)])
            centres.append((z1, y1))
        else:
            pts.append([z1, y1])
        zc, yc, rr, a = z1, y1, r1, b
    return centres, pts


def trace(gare, cable):
    """Les organes sur lesquels passe chaque câble dans sa gare."""
    return enrouler(gare, DY_TRACTEUR if cable == "tracteur" else 0.0, {
        ("s2_aval", "tracteur"): (("roue", 14.6, 1.45), ("point", 9.6, -2.3)),
        ("s1_aval", "porteur"): (("roue", 12.0, 1.1), ("point", 13.12, -0.8)),
        ("s1_aval", "tracteur"): (("roue", 15.2, 1.2), ("point", 10.0, -2.9)),
        ("s2_amont", "porteur"): (("roue", 6.75, 2.2), ("point", 37.0, 0.82)),
        ("s2_amont", "tracteur"): (("roue", 6.75, 2.0), ("roue", 25.0, 1.22, 1.95), ("point", 26.24, -0.4)),
        ("s1_amont", "porteur"): (("roue", 9.6, 2.2), ("point", 29.5, 0.62)),
        ("s1_amont", "tracteur"): (("roue", 6.4, 1.1), ("point", 7.52, 2.9)),
    }[(gare, cable)])


SOL_SOMMET = Path(__file__).resolve().parent.parent / "donnees" / "sancy_sommet_sol.json"
MATIERES = {
    "sy_basalte": {"c": [0.40, 0.40, 0.41], "rug": 0.95, "moellons": 0.32}, "sy_pierre": {"c": [0.66, 0.62, 0.56], "rug": 0.95, "moellons": 0.32},
    "sy_facade": {"c": [0.62, 0.57, 0.48], "rug": 0.94, "crepi": 2.2}, "sy_ocre": {"c": [0.78, 0.71, 0.52], "rug": 0.92, "crepi": 1.6},
    "sy_beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9, "crepi": 2.4}, "sy_chaux": {"c": [0.88, 0.88, 0.85], "rug": 0.95, "crepi": 1.6},
    "sy_bois_clair": {"c": [0.74, 0.60, 0.38], "rug": 0.85, "lames": 0.14}, "sy_bois_brun": {"c": [0.42, 0.27, 0.16], "rug": 0.85, "lames": 0.14},
    "sy_bois_gris": {"c": [0.60, 0.58, 0.54], "rug": 0.92}, "sy_tole": {"c": [0.27, 0.28, 0.30], "rug": 0.5, "metal": 0.4},
    "sy_tole_claire": {"c": [0.58, 0.64, 0.70], "rug": 0.45, "metal": 0.5, "lames": 0.30}, "sy_galva": {"c": [0.66, 0.68, 0.70], "rug": 0.5, "metal": 0.6},
    "sy_bordeaux": {"c": [0.47, 0.06, 0.12], "rug": 0.5, "metal": 0.2}, "sy_bleu": {"c": [0.10, 0.33, 0.72], "rug": 0.5, "metal": 0.2},
    "sy_jaune": {"c": [0.92, 0.72, 0.05], "rug": 0.5}, "sy_rouge": {"c": [0.72, 0.08, 0.08], "rug": 0.5, "metal": 0.2},
    "sy_vitre": {"c": [0.20, 0.26, 0.30, 0.55], "rug": 0.1, "emission": 0.25}, "sy_lampe": {"c": [1.0, 0.93, 0.80], "rug": 0.5, "emission": 2.2},
    "sy_cable": {"c": [0.16, 0.15, 0.15], "rug": 0.6, "metal": 0.5}, "sy_sol": {"c": [0.45, 0.44, 0.42], "rug": 0.95, "crepi": 2.4},
    "sy_machine": {"c": [0.16, 0.36, 0.30], "rug": 0.5, "metal": 0.3}, "sy_porte": {"c": [0.12, 0.30, 0.62], "rug": 0.6},
    "sy_blanc": {"c": [0.93, 0.93, 0.90], "rug": 0.6}, "sy_noir": {"c": [0.07, 0.07, 0.08], "rug": 0.6},
    "sy_cadran": {"c": [0.95, 0.95, 0.90], "rug": 0.6, "emission": 0.7}, "sy_plan": {"c": [0.80, 0.86, 0.93], "rug": 0.6, "emission": 0.15},
    "sy_roche": {"c": [0.31, 0.31, 0.33], "rug": 0.97, "crepi": 5.0}, "sy_rouille": {"c": [0.36, 0.21, 0.14], "rug": 0.95, "metal": 0.3},
    "sy_roche_brune": {"c": [0.30, 0.285, 0.275], "rug": 0.97, "crepi": 5.0}, "sy_neige": {"c": [0.94, 0.95, 0.98], "rug": 0.9},
    "sy_ardoise": {"c": [0.27, 0.32, 0.29], "rug": 0.8, "lames": 0.35, "couche": True}, "sy_orange": {"c": [0.72, 0.42, 0.18], "rug": 0.85, "lames": 0.18},
    "sy_quai": {"c": [0.52, 0.51, 0.48], "rug": 0.95, "crepi": 2.0}, "sy_bois_fond": {"c": [0.36, 0.22, 0.13], "rug": 0.85, "lames": 0.16},
    "sy_clins": {"c": [0.62, 0.60, 0.56], "rug": 0.95, "lames": 0.19, "couche": True}, "sy_brun_rouge": {"c": [0.40, 0.14, 0.09], "rug": 0.7, "crepi": 1.6},
    "sy_carreau": {"c": [0.62, 0.58, 0.50], "rug": 0.6, "crepi": 1.2}, "sy_sombre": {"c": [0.25, 0.23, 0.21], "rug": 0.6, "crepi": 1.2}, "sy_vert": {"c": [0.35, 0.62, 0.12], "rug": 0.6},
    "sy_vert_moteur": {"c": [0.33, 0.42, 0.26], "rug": 0.38, "metal": 0.15}, "sy_gris_machine": {"c": [0.40, 0.43, 0.44], "rug": 0.45, "metal": 0.25},
    "sy_cuivre": {"c": [0.33, 0.18, 0.11], "rug": 0.5, "metal": 0.4}, "sy_gris_mur": {"c": [0.42, 0.42, 0.43], "rug": 0.9, "crepi": 1.5},
    "sy_acier_sombre": {"c": [0.20, 0.21, 0.23], "rug": 0.5, "metal": 0.5},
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


# --- outils communs -----------------------------------------------------------------------------------------------------

def garde4(p, a, b, y, m, lisses=(0.30, 0.55, 0.80, 1.08), poteau=1.6, plinthe=None):
    """Garde-corps de quai de a à b (x, z), lisses horizontales et poteaux ; une paroi invisible arrête le marcheur (les
    barres sont sans collision)."""
    lon = math.hypot(b[0] - a[0], b[1] - a[1])
    for hh in lisses:
        p.barre([a[0], y + hh, a[1]], [b[0], y + hh, b[1]], 0.022, m)
    n = max(1, int(round(lon / poteau)))
    for k in range(n + 1):
        x, z = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        p.boite([x, y, z], [0.055, lisses[-1] + 0.03, 0.055], m)
    if plinthe:
        p.boite([(a[0] + b[0]) / 2, y + 0.02, (a[1] + b[1]) / 2], [abs(b[0] - a[0]) or 0.02, 0.14, abs(b[1] - a[1]) or 0.02], plinthe)
    p.boite([(a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2], [abs(b[0] - a[0]) or 0.10, 1.35, abs(b[1] - a[1]) or 0.10], m, solide=True, vu=False)


def mur_troue(p, axe, w0, w1, u0, u1, y0, y1, trous, m, solide=True):
    """Mur d'épaisseur w0..w1 ; axe « x » : il court selon x (u = x, épaisseur selon z), « z » : l'inverse. trous :
    [(u0, u1, y0, y1)], rangés par u croissant, sans recouvrement."""
    def bloc(a, b, ya, yb):
        if b - a > 0.02 and yb - ya > 0.02:
            if axe == "x":
                p.mur(a, b, w0, w1, ya, yb, m, solide)
            else:
                p.mur(w0, w1, a, b, ya, yb, m, solide)
    u = u0
    for a, b, ya, yb in sorted(trous):
        bloc(u, a, y0, y1)
        bloc(a, b, y0, ya)
        bloc(a, b, yb, y1)
        u = b
    bloc(u, u1, y0, y1)


def pan(p, axe_x0, axe_x1, z0, z1, bas, haut0, haut1, m, dessus=None, solide=False):
    """Volume de x0 à x1 et z0 à z1, du niveau `bas` à un dessus en pente (haut0 à z0, haut1 à z1)."""
    p.prisme(bas, [[axe_x0, z0, haut0 - bas], [axe_x1, z0, haut0 - bas], [axe_x1, z1, haut1 - bas], [axe_x0, z1, haut1 - bas]], m, dessus=dessus, solide=solide)


def nappe(p, pts, m, dessus=None):
    """Dalle en pente (toit, plafond) : pts [x, z, dessus, dessous] ; dessous et dessus suivent la pente."""
    bas = min(q[3] for q in pts)
    p.append(dict(f="prisme", c=[0, round(bas, 2), 0], pts=[[round(q[0], 2), round(q[1], 2), round(q[2] - bas, 3), round(q[3] - bas, 3)] for q in pts],
                  h=0.3, m=m, dessus=dessus or m, solide=False))


def porte_bleue(p, c, axe, l, h, m, m2, croix=True):
    """Vantail plein à écharpes (photos), posé contre un mur ; axe : « x » si le mur court selon x."""
    t = [l, h, 0.06] if axe == "x" else [0.06, h, l]
    p.boite(c, t, m)
    e = 0.05
    for s in (-1, 1) if croix else ():
        a = [c[0] - s * l * 0.42, c[1] + 0.12, c[2] - e] if axe == "x" else [c[0] - e, c[1] + 0.12, c[2] - s * l * 0.42]
        b = [c[0] + s * l * 0.42, c[1] + h - 0.12, c[2] - e] if axe == "x" else [c[0] - e, c[1] + h - 0.12, c[2] + s * l * 0.42]
        p.barre(a, b, 0.035, m2)


def descente_machines(p, x, z, y0, y1, pas):
    """Derrière la porte ouverte de la salle des machines : palier de 1 m, marches de 0,2 m, main courante côté salle."""
    n = int(round((y0 - y1) / 0.2))
    p.mur(x - 0.5, x + 0.5, z - 0.3, z + 1.0, y1, y0, "sy_beton")
    p.escalier(x, z + 1.0, y0, n, (0, 1), 0.9, "sy_beton", pas=pas, h=(y0 - y1) / n)
    zb = z + 1.0 + n * pas
    for sx in (-1, 1):                                            # parois pour le marcheur : on tombait de côté
        p.boite([x + sx * 0.52, y0, z + 0.45], [0.06, 1.2, 1.3], "sy_bleu", solide=True, vu=False)
        for k in range(3):
            u = (k + 0.5) / 3
            p.boite([x + sx * 0.52, y0 + (y1 - y0) * (k + 1) / 3, z + 1.0 + n * pas * u], [0.06, 1.2 + (y0 - y1) / 3, n * pas / 3], "sy_bleu", solide=True, vu=False)
    for h in (0.5, 1.0):
        p.barre([x + 0.47, y0 + h, z + 0.05], [x + 0.47, y0 + h, z + 1.0], 0.024, "sy_bleu")
        p.barre([x + 0.47, y0 + h, z + 1.0], [x + 0.47, y1 + h, zb], 0.024, "sy_bleu")
    for k in range(6):
        u = k / 5.0
        p.barre([x + 0.47, y0 + (y1 - y0) * u, z + 1.0 + n * pas * u], [x + 0.47, y0 + (y1 - y0) * u + 1.0, z + 1.0 + n * pas * u], 0.022, "sy_bleu")


def chevalet(p, x, y, z, ys, m, dx=0.36, dz=0.95, haut=0.0):
    """Bâti boulonné d'une roue d'axe x (photos) : de chaque côté un longeron à l'axe, deux poteaux, une écharpe, le palier."""
    for s in (-1, 1):
        xx = x + s * dx
        p.boite([xx, y - 0.19, z], [0.10, 0.20, 2 * dz + 0.3], m)
        for a in (-0.105, 0.105):                                 # semelles du longeron, en I
            p.boite([xx, y - 0.09 + a - 0.01, z], [0.17, 0.02, 2 * dz + 0.3], m)
        p.boite([xx, y - 0.06, z], [0.13, 0.20, 0.34], "sy_acier_sombre")                 # palier
        for sz in (-1, 1):
            p.boite([xx, ys, z + sz * dz], [0.12, y - 0.19 - ys, 0.14], m, solide=True)
            p.boite([xx, ys, z + sz * dz], [0.30, 0.03, 0.34], m)
            p.barre([xx, ys + 0.10, z + sz * dz], [xx, y - 0.22, z + sz * 0.15], 0.045, m)
            for k in range(2):
                p.boite([xx + s * 0.088, y - 0.15 + 0.09 * k, z + sz * dz], [0.02, 0.035, 0.035], "sy_acier_sombre")
    for sz in (-1, 1):                                            # traverses au pied et en tête
        p.boite([x, ys + 0.03, z + sz * dz], [2 * dx, 0.12, 0.12], m)


def moteur_ancien(p, x, y, z, m, long=1.0, r=0.42, grille=True):
    """Machine à courant continu couchée le long de x (photos) : carcasse bombée à nervures, collecteur ouvert sous ses
    bras, pattes, boîte à bornes, anneau de levage, bout d'arbre et son plateau d'accouplement."""
    yc = y + r + 0.10
    a = x - long / 2
    for u0, u1, k in ((0.00, 0.06, 0.62), (0.06, 0.16, 0.86), (0.16, 0.24, 0.97), (0.24, 0.74, 1.0), (0.74, 0.80, 1.07), (0.80, 0.90, 0.94)):
        p.barre([a + u0 * long, yc, z], [a + u1 * long, yc, z], r * k, m)
    p.barre([a - 0.30 * long, yc, z], [a, yc, z], r * 0.36, "sy_cuivre")                 # collecteur
    for k in range(4):                                            # porte-balais et bras du palier
        t = math.radians(45 + 90 * k)
        p.barre([a - 0.34 * long, yc + r * 0.5 * math.sin(t), z + r * 0.5 * math.cos(t)], [a + 0.03, yc + r * 0.62 * math.sin(t), z + r * 0.62 * math.cos(t)], 0.045, m)
    p.barre([a - 0.42 * long, yc, z], [a - 0.30 * long, yc, z], r * 0.52, m)
    p.barre([a - 0.62 * long, yc, z], [a + 1.12 * long, yc, z], 0.045, "sy_galva")
    for u in (-0.56, 1.04):
        p.barre([a + u * long - 0.05, yc, z], [a + u * long + 0.05, yc, z], 0.13, "sy_galva")
    for sz in (-1, 1):
        p.boite([a + 0.49 * long, y, z + sz * r * 0.80], [long * 0.46, 0.09, 0.20], m)
        p.boite([a + 0.49 * long, y + 0.08, z + sz * r * 0.72], [long * 0.40, 0.26, 0.10], m)
    p.boite([a + 0.50 * long, yc - 0.13, z - r - 0.07], [0.30, 0.26, 0.16], m)            # boîte à bornes
    p.barre([a + 0.49 * long, yc + r, z], [a + 0.49 * long, yc + r + 0.09, z], 0.030, "sy_galva")
    if grille:                                                    # persiennes de ventilation
        for k in range(5):
            t = math.radians(40 + 25 * k)
            p.boite([a + 0.85 * long, yc + r * 0.96 * math.sin(t) - 0.02, z + r * 0.96 * math.cos(t)], [0.07, 0.05, 0.05], "sy_noir")


def verriere(p, axe, w, u0, u1, y0, y1, m, pas=0.45):
    """Verrière à petits carreaux : vitre et fers croisés ; w : place de la vitre en travers du mur."""
    def pt(u, y):
        return [u, y, w] if axe == "x" else [w, y, u]
    p.boite(pt((u0 + u1) / 2, y0), [u1 - u0, y1 - y0, 0.02] if axe == "x" else [0.02, y1 - y0, u1 - u0], "sy_vitre", solide=False)
    n = max(1, int(round((u1 - u0) / pas)))
    for k in range(n + 1):
        u = u0 + (u1 - u0) * k / n
        p.barre(pt(u, y0), pt(u, y1), 0.022 if 0 < k < n else 0.05, m)
    n = max(1, int(round((y1 - y0) / (pas * 1.1))))
    for k in range(n + 1):
        y = y0 + (y1 - y0) * k / n
        p.barre(pt(u0, y), pt(u1, y), 0.022 if 0 < k < n else 0.05, m)


# --- gare aval du n° 2 ----------------------------------------------------------------------------------------------------
# Cotes : emprise BD TOPO et LiDAR (halle de 13,3 m × 26 m ; toit à 1350,7 m devant, 1342,5 m derrière ; sol à 1337,2 m
# devant, 1329 à 1333 m derrière ; quai à 1340,3 m) ; le reste à l'échelle des photos : ESTIMÉ.

def gare_s2_aval():
    g = GARES["s2_aval"]
    p = P()
    H, v = g["H"], g["voie"] / 2
    bw = 1.29                                                  # demi-largeur des fosses (jeu de 4 cm autour de la cabine)
    xm, za, zf, zm = 6.65, -7.3, 9.0, 18.7                      # murs, façade, fond de halle, fond des machines
    zq = 3.0                                                   # fond des fosses, derrière la cabine à quai
    G = -3.1                                                   # sol devant (1337,2 m)

    def toit(z):
        return 10.4 - 0.31 * (z - za)

    def cable(z):
        return H - PENTE_AVAL["s2_aval"] * z
    ya = trace("s2_aval", "tracteur")[0][0][1]                       # axe des poulies des tracteurs, à la tangente
    # quais : trois avancées et le palier du fond ; leur épaisseur fait les bords des fosses, béton brut
    for x0, x1 in ((-xm + 0.35, -v - bw), (-v + bw, v - bw), (v + bw, xm - 0.35)):
        p.mur(x0, x1, za + 0.25, zq, -1.6, 0.0, "sy_quai")
    p.mur(-xm + 0.35, xm - 0.35, zq, zf, -1.6, 0.0, "sy_quai")
    for sx in (-1, 1):                                         # fond des fosses, 1,3 m sous le quai, ouvertes sur le devant
        p.mur(sx * v - bw, sx * v + bw, za + 0.25, zq, -1.6, -1.3, "sy_beton")
        p.boite([sx * v, -0.12, zq - 0.02], [2 * bw - 0.1, 0.12, 0.05], "sy_jaune")              # nez de quai
        for dx in (-0.55, 0.55):                               # tampons de fin de fosse
            p.boite([sx * v + dx, -0.75, zq - 0.10], [0.30, 0.42, 0.20], "sy_caoutchouc")
        for s2 in (-1, 1):                                     # bord de quai : cornière d'acier
            p.boite([sx * v + s2 * (bw + 0.04), -0.10, (za + zq) / 2 + 0.1], [0.06, 0.10, zq - za - 0.4], "sy_galva")
    # garde-corps bordeaux à quatre lisses, le long et au fond des fosses, ouverts devant les portes des cabines
    for sx in (-1, 1):
        for s2 in (-1, 1):
            x = sx * v + s2 * (bw + 0.15)
            garde4(p, (x, za + 0.6), (x, -0.85), 0.0, "sy_bordeaux")
            garde4(p, (x, 0.85), (x, zq + 0.12), 0.0, "sy_bordeaux")
        garde4(p, (sx * v - bw - 0.15, zq + 0.12), (sx * v + bw + 0.15, zq + 0.12), 0.0, "sy_bordeaux")
    for x0, x1 in ((-xm + 0.35, -v - bw - 0.15), (-v + bw + 0.15, v - bw - 0.15), (v + bw + 0.15, xm - 0.35)):
        garde4(p, (x0, za + 0.6), (x1, za + 0.6), 0.0, "sy_bordeaux")
    # trois grands écrans de planches claires en avant du nez : aux deux bords, et au milieu en V, tenus par des tubes rouges
    for (xa_, za_), (xb_, zb_) in (((-v - bw - 0.30, za - 0.2), (-v - bw - 1.25, za - 3.2)), ((v + bw + 0.30, za - 0.2), (v + bw + 1.25, za - 3.2)),
                                 ((-v + bw + 0.25, za - 0.2), (-0.10, za - 3.0)), ((v - bw - 0.25, za - 0.2), (0.10, za - 3.0))):
        lon = math.hypot(xb_ - xa_, zb_ - za_)
        cap = -math.degrees(math.atan2(zb_ - za_, xb_ - xa_))
        xc, zc = (xa_ + xb_) / 2, (za_ + zb_) / 2
        p.boite([xc, -0.75, zc], [lon, 2.05, 0.08], "sy_bois_clair", cap=round(-cap, 1))
        for y in (-0.55, 0.95):
            p.barre([xa_, y, za_ + 0.02], [xb_, y, zb_ + 0.02], 0.05, "sy_rouge")
        p.barre([xb_, -0.6, zb_], [xa_ + (0.5 if xa_ > 0 else -0.5) * (1 if abs(xa_) > 3 else -1), -0.9, za + 0.1], 0.05, "sy_rouge")
        p.barre([xb_, 0.9, zb_], [xa_, 2.4, za + 0.1], 0.025, "sy_rouge")
    # piles de pierre sombre de part et d'autre de la baie unique, soubassement de pierre, petites fenêtres sous le quai
    for sx in (-1, 1):
        p.mur(sx * 4.95, sx * (xm + 0.12), za, za + 1.1, -10.0, toit(za) - 0.1, "sy_basalte")
    p.mur(-4.95, 4.95, za, za + 0.25, -10.0, -2.35, "sy_basalte")
    p.mur(-4.95, 4.95, za, za + 0.25, -2.35, -0.55, "sy_beton")
    p.fen([0, -2.05, za], 270, 9, 1.02, 0.72, 0.85, m="sy_vitre", cadre="sy_beton")
    p.boite([0, -0.58, za - 0.35], [9.9, 0.18, 0.9], "sy_beton")                                      # balcon
    p.mur(-4.95, 4.95, za + 0.05, za + 0.35, toit(za) - 0.75, toit(za) - 0.05, "sy_beton", solide=False)     # poutre de rive
    # murs de côté enduits d'ocre, à rampant ; passage du pavillon d'entrée dans celui de l'est
    PZ0, PZ1, PH = 3.15, 4.75, 2.25
    for sx in (-1, 1):
        x0, x1 = sorted((sx * (xm - 0.35), sx * xm))
        coupes = [(za + 1.1, PZ0, None), (PZ0, PZ1, PH), (PZ1, zm, None)] if sx > 0 else [(za + 1.1, zm, None)]
        for z0, z1, y in coupes:
            pan(p, x0, x1, z0, z1, -0.2 if y is None else y, toit(z0), toit(z1), "sy_ocre", solide=True)
        p.mur(x0 - 0.04, x1 + 0.04, za + 1.1, zm, -12.0, -0.2, "sy_basalte")
        p.boite([sx * (xm + 0.02), -0.32, (za + zm) / 2 + 0.5], [0.10, 0.24, zm - za - 1.2], "sy_beton")
        p.fen([sx * xm, 3.1, 0.5 if sx < 0 else -2.6], 0 if sx > 0 else 180, 3 if sx < 0 else 1, 2.6, 1.2, 1.1, cadre="sy_beton")
        p.fen([sx * xm, -2.6, 12.5], 0 if sx > 0 else 180, 3, 2.2, 1.1, 1.2, cadre="sy_beton")
        p.mur(sx * (xm - 0.36), sx * (xm - 0.40), za + 1.1, PZ0 if sx > 0 else zf, 0.0, 1.15, "sy_bois_brun", solide=False)  # lambris
        p.descente(sx * (xm + 0.10), zm - 0.4, -12.0, toit(zm))
    # toit de tôle à un pan, dans la pente des câbles ; pannes de bois apparentes
    e = 0.24
    nappe(p, [(x, z, toit(z) + e, toit(z)) for x, z in ((-xm - 0.7, za - 1.3), (xm + 0.7, za - 1.3), (xm + 0.7, zm + 0.7), (-xm - 0.7, zm + 0.7))], "sy_bois_brun", "sy_tole")
    for k in range(6):
        z = za + 2.4 + 2.6 * k
        p.boite([0, toit(z) - 0.62, z], [2 * xm - 0.7, 0.24, 0.14], "sy_bois_brun")
    p.boite([0, toit(za - 1.3) - 0.10, za - 1.33], [2 * xm + 1.5, 0.36, 0.08], "sy_tole")
    # fond de la halle : planches brunes de biais, percées au passage des câbles qui viennent DROIT de la salle des
    # machines ; porte de sortie à gauche, fenêtres
    trous = [(-5.6, -4.7, 0.0, 2.15), (-v - 0.45, -v + 0.45, cable(zf) - 0.75, cable(zf) + 0.45), (v - 0.45, v + 0.45, cable(zf) - 0.75, cable(zf) + 0.45)]
    mur_troue(p, "x", zf, zf + 0.25, -xm + 0.35, xm - 0.35, 0.0, toit(zf + 0.3), trous, "sy_bois_fond")
    for sx in (-1, 1):
        for dx in (-0.50, 0.50):                              # cadres des passages
            p.boite([sx * v + dx, cable(zf) - 0.80, zf - 0.04], [0.10, 1.30, 0.10], "sy_bois_brun")
        for y in (cable(zf) - 0.85, cable(zf) + 0.45):
            p.boite([sx * v, y, zf - 0.04], [1.10, 0.10, 0.10], "sy_bois_brun")
        # caisson rouge effilé, scellé dans le mur, qui porte l'amortisseur jaune où vient buter le chariot : le câble
        # passe au-dessus, sans s'y poser
        for dx in (-0.24, 0.24):
            pb = [[zf + 0.1, 0.0], [zf + 0.1, 0.0]]
            a, b = [sx * v + dx, cable(zf) - 0.62, zf + 0.1], [sx * v + dx, cable(3.6) - 0.50, 3.6]
            p.barre(a, b, 0.07, "sy_rouge")
            p.barre([sx * v + dx, cable(zf) - 0.95, zf + 0.1], b, 0.05, "sy_rouge")
        p.boite([sx * v, cable(3.6) - 0.60, 3.55], [0.62, 0.24, 0.16], "sy_rouge")
        for dx in (-0.24, 0.24):
            p.barre([sx * v + dx, cable(3.5) - 0.48, 3.5], [sx * v + dx, cable(2.9) - 0.48, 2.9], 0.085, "sy_jaune")
            p.barre([sx * v + dx, cable(2.9) - 0.48, 2.9], [sx * v + dx, cable(2.7) - 0.48, 2.7], 0.06, "sy_noir")
    p.fen([1.0, 1.15, zf], 270, 2, 1.45, 1.15, 1.0, cadre="sy_bois_brun")
    p.fen([-1.05, 1.15, zf], 270, 1, 1.45, 1.15, 1.0, cadre="sy_bois_brun")
    # porte de la salle des machines, laissée OUVERTE (demande du 01/01/2027) : vantail rabattu dedans, palier, volée
    # droite jusqu'aux poulies motrices. Escalier ESTIMÉ (aucune photo).
    porte_bleue(p, [-5.66, 0.0, zf + 0.72], "z", 0.9, 2.1, "sy_bois_brun", "sy_noir", croix=False)
    descente_machines(p, -5.15, zf + 0.25, 0.0, -3.4, 0.25)
    p.boite([-4.35, 0.75, zf - 0.05], [0.34, 1.9, 0.05], "sy_rouge")                                  # panneau debout
    for k, c in enumerate("SORTIE"):
        p.texte([-4.35, 2.25 - 0.25 * k, zf - 0.09], c, -90.0, 0.20, BLANC, lumineux=False)
    p.panneau([5.2, 0.95, zf], 270, 1.3, 1.0, ["PLAN", "DES PISTES"], fond="sy_plan", ht=0.13)
    p.panneau([xm - 0.35, 1.0, 6.6], 180, 1.1, 1.3, ["HORAIRES", "TARIFS", "CONSIGNES"], ht=0.11)
    # passerelle galvanisée d'entretien des chariots, sur quatre poteaux au-dessus du quai central, échelle à crinoline
    yp = 4.05
    p.boite([0, yp, 0.0], [2.5, 0.06, 5.2], "sy_galva")
    for sx in (-1, 1):
        for y in (0.55, 1.05):
            p.barre([sx * 1.2, yp + y, -2.6], [sx * 1.2, yp + y, 2.6], 0.022, "sy_galva")
            p.barre([-1.2, yp + y, sx * 2.6], [1.2, yp + y, sx * 2.6], 0.022, "sy_galva")
        for z in (-2.6, -1.3, 0.0, 1.3, 2.6):
            p.barre([sx * 1.2, yp, z], [sx * 1.2, yp + 1.05, z], 0.022, "sy_galva")
        for z in (-2.45, 2.45):
            p.boite([sx * 1.12, 0.0, z], [0.12, yp, 0.12], "sy_galva", solide=True)
            p.barre([sx * 1.12, yp - 0.9, z], [sx * 1.12, yp - 0.05, z - (0.85 if z > 0 else -0.85)], 0.03, "sy_galva")
    for sx in (-0.22, 0.22):
        p.barre([sx, 0.0, 2.95], [sx, yp + 1.05, 2.70], 0.025, "sy_galva")
    for k in range(1, 14):
        p.barre([-0.22, 0.3 * k, 2.95 - 0.018 * k], [0.22, 0.3 * k, 2.95 - 0.018 * k], 0.014, "sy_galva")
    p.boite([0, 0.0, 3.0], [0.6, 2.3, 0.03], "sy_galva", solide=True)                                  # porte grillagée de l'échelle
    # couloirs de rappel bordeaux sur le palier : on arrive de la porte de l'est, on se range vers le quai central
    garde4(p, (-0.9, 5.7), (3.6, 5.7), 0.0, "sy_bordeaux")
    p.boite([4.1, 0.0, 5.7], [0.30, 1.05, 0.34], "sy_galva", solide=True)                               # contrôle des forfaits
    p.boite([4.1, 1.05, 5.7], [0.22, 0.16, 0.26], "sy_rouge")
    p.lampes([(-5.3, -2.0), (5.3, -2.0), (-5.3, 6.0), (5.3, 6.0), (0.0, 6.4)], 4.6)
    # salle des machines, 3,4 m sous le quai : porteurs scellés dans leurs massifs, deux poulies motrices, moteur
    ys = -3.4
    p.mur(-xm + 0.35, xm - 0.35, zf + 0.25, zm, ys - 0.3, ys, "sy_sol")
    p.mur(-xm + 0.35, xm - 0.35, zf, zf + 0.25, ys, -1.6, "sy_beton")
    p.mur(-xm, xm, zm - 0.3, zm, -12.0, toit(zm) - 0.05, "sy_ocre")
    for sx in (-1, 1):
        p.boite([sx * v, ys, 17.4], [1.5, cable(16.6) - ys + 0.45, 1.6], "sy_beton", solide=True)
        p.boite([sx * v, cable(16.5) - 0.28, 16.5], [0.5, 0.56, 0.24], "sy_noir")                      # culot d'ancrage
        p.append(dict(f="poulie", c=r2([sx * v, ya, 14.6]), axe=[1, 0, 0], r=1.45, r_cable=1.45, rapport=sx * 1.0, l=0.42,
                      style="nervures", m="sy_rouge", ligne=S2, cote=1))
        chevalet(p, sx * v, ya, 14.6, ys, "sy_gris_machine", dx=0.42, dz=1.30)
    p.append(dict(f="poulie", c=r2([0, ya, 14.6]), axe=[1, 0, 0], r=0.13, r_cable=1.45, rapport=1.0, l=2 * v, style="arbre",
                  m="sy_galva", ligne=S2, cote=1))
    p.boite([0, ys, 14.6], [1.05, ya - ys + 0.45, 1.3], "sy_gris_machine", solide=True)
    p.boite([0, ya + 0.45, 14.6], [0.85, 0.10, 1.1], "sy_gris_machine")
    for dx in (-0.55, 0.55):
        p.barre([dx, ya, 14.6], [dx * 1.16, ya, 14.6], 0.27, "sy_gris_machine")
    p.boite([0, ys, 12.2], [1.9, 0.18, 1.0], "sy_gris_machine", solide=True)
    moteur_ancien(p, 0.15, ys + 0.18, 12.2, "sy_bleu", long=1.1, r=0.40)
    p.append(dict(f="poulie", c=r2([0, ys + 0.7, 13.5]), axe=[0, 0, 1], r=0.42, r_cable=1.45, rapport=12.0, l=0.22, style="disque", m="sy_jaune",
                  ligne=S2, cote=1))
    p.boite([xm - 0.9, ys, 13.5], [0.6, 2.0, 3.4], "sy_tole_claire", solide=True)                      # armoires électriques
    p.lampes([(-1.6, 12.6), (1.6, 12.6)], 1.9)
    p.fen([0, -2.2, zm], 90, 4, 2.6, 1.2, 1.2, cadre="sy_beton")
    p.fen([0, -8.0, zm], 90, 3, 3.6, 2.4, 2.4, m="sy_bois_brun", cadre="sy_beton")
    # pavillon d'entrée, à l'est, au sol : toit de tôle bleutée à deux pans, portes vitrées rouges, caisse ; escalier
    # droit de 17 marches le long de la halle jusqu'au palier du quai
    x0, x1, z0, z1, he, hf = xm, 13.4, -4.5, 8.5, 1.7, 4.5
    zfa = (z0 + z1) / 2
    p.mur(x0, x1, z0, z1, G - 5.0, G, "sy_sol")
    p.mur(x0 + 0.02, x1 + 0.12, z0 - 0.12, z1 + 0.12, G - 5.0, G - 0.05, "sy_basalte", solide=False)
    mur_troue(p, "x", z0, z0 + 0.25, x0, x1, G, he, [(7.2, 8.7, G + 0.7, G + 2.4), (9.2, 11.4, G, G + 2.4), (11.8, 13.0, G + 0.7, G + 2.4)], "sy_ocre")
    for a, b in ((7.2, 8.7), (11.8, 13.0)):
        verriere(p, "x", z0 + 0.12, a, b, G + 0.7, G + 2.4, "sy_rouge", pas=0.75)
    mur_troue(p, "x", z1 - 0.25, z1, x0, x1, G, he, [(9.0, 12.4, G + 0.9, G + 2.3)], "sy_ocre")
    verriere(p, "x", z1 - 0.12, 9.0, 12.4, G + 0.9, G + 2.3, "sy_rouge", pas=0.85)
    mur_troue(p, "z", x1 - 0.25, x1, z0 + 0.25, z1 - 0.25, G, he, [(5.2, 7.4, G + 0.9, G + 2.3)], "sy_ocre")
    verriere(p, "z", x1 - 0.12, 5.2, 7.4, G + 0.9, G + 2.3, "sy_rouge", pas=0.75)
    p.append(dict(f="prisme", c=[0, he, 0], m="sy_bois_brun", solide=False, pts=[r2(q) for q in ((x1 - 0.25, z0, 0.02), (x1, z0, 0.02), (x1, zfa, hf - he), (x1, z1, 0.02),
                  (x1 - 0.25, z1, 0.02), (x1 - 0.25, zfa, hf - he))]))
    for za_, zb_ in ((z0 - 0.6, zfa), (zfa, z1 + 0.6)):
        def f(z):
            return hf + 0.05 - (hf - he) * abs(z - zfa) / ((z1 - z0) / 2)
        nappe(p, [(x, z, f(z) + 0.16, f(z)) for x, z in ((x0, za_), (x1 + 0.6, za_), (x1 + 0.6, zb_), (x0, zb_))], "sy_bois_brun", "sy_tole_claire")
    for sx in (9.2, 11.4):                                    # portes vitrées rouges, les deux vantaux ouverts vers dedans
        p.boite([sx, G, z0 + 0.12], [0.10, 2.4, 0.30], "sy_rouge")
        s = 1 if sx < 10 else -1
        for dz, h in ((0.30, 2.3), (1.22, 2.3)):
            p.boite([sx + s * 0.05, G, z0 + dz], [0.05, h, 0.06], "sy_rouge")
        for y in (0.02, 0.95, 2.22):
            p.boite([sx + s * 0.05, G + y, z0 + 0.76], [0.05, 0.08, 0.92], "sy_rouge")
        p.boite([sx + s * 0.05, G + 0.10, z0 + 0.76], [0.02, 2.12, 0.86], "sy_vitre", solide=False)
    p.boite([10.3, G + 2.4, z0 + 0.12], [2.3, 0.12, 0.30], "sy_rouge")
    p.texte([10.3, G + 2.75, z0 - 0.05], "TÉLÉPHÉRIQUE DU SANCY", -90.0, 0.30, SOMBRE, lumineux=False)
    # marches et parvis devant les portes
    p.mur(8.6, 12.0, z0 - 2.4, z0, G - 4.0, G, "sy_beton")
    habiller_entree(p, (9.2, 11.4), z0, G, (8.6, 12.0), ["TÉLÉPHÉRIQUE DU SANCY", "1325 m - 1780 m", "CAISSE À L'INTÉRIEUR"], 7.9)
    # escalier
    p.escalier(7.72, 2.9, 0.0, 17, (0, -1), 1.75, "sy_beton", pas=0.28, h=-G / 17)
    p.mur(x0, 8.65, 2.9, 4.95, G, 0.0, "sy_beton")
    for y in (0.95,):
        p.barre([8.55, G + y, 2.9 - 17 * 0.28], [8.55, y, 2.9], 0.03, "sy_rouge")
        p.barre([6.75, G + y, 2.9 - 17 * 0.28], [6.75, y, 2.9], 0.03, "sy_rouge")
    for k in range(0, 18, 3):
        p.barre([8.55, G - G * k / 17, 2.9 - (17 - k) * 0.28], [8.55, G - G * k / 17 + 0.95, 2.9 - (17 - k) * 0.28], 0.022, "sy_rouge")
    for k in range(5):                                         # paroi pour le marcheur le long de l'escalier
        y_, z_ = G - G * k / 5, 2.9 - 17 * 0.28 * (1 - (k + 0.5) / 5)
        p.boite([8.58, y_, z_], [0.06, 1.1 - G / 5, 17 * 0.28 / 5], "sy_rouge", solide=True, vu=False)
    garde4(p, (8.6, 2.9), (8.6, 4.9), 0.0, "sy_rouge")
    garde4(p, (6.7, 4.9), (8.6, 4.9), 0.0, "sy_rouge")
    for z in (PZ0 - 0.05, PZ1 + 0.05):                        # encadrement du passage vers le quai
        p.boite([xm - 0.17, 0.0, z], [0.44, PH, 0.10], "sy_bordeaux")
    p.boite([xm - 0.17, PH - 0.04, (PZ0 + PZ1) / 2], [0.44, 0.12, PZ1 - PZ0 + 0.2], "sy_bordeaux")
    p.texte([xm + 0.06, PH + 0.16, (PZ0 + PZ1) / 2], "ACCÈS AUX CABINES", 0.0, 0.16, SOMBRE, lumineux=False)
    # caisse : comptoir et cloison vitrée à droite de l'entrée
    p.mur(11.7, 11.95, -0.6, 4.6, G, G + 1.05, "sy_bois_brun")
    p.mur(11.5, 12.05, -0.6, 4.6, G + 1.05, G + 1.10, "sy_bois_clair", solide=False)
    verriere(p, "z", 11.82, -0.6, 4.6, G + 1.1, G + 2.3, "sy_bois_brun", pas=1.3)
    p.mur(11.7, 11.95, -0.6, 4.6, G + 2.3, G + 2.7, "sy_bois_brun", solide=False)
    p.texte([11.66, G + 2.40, 2.0], "CAISSE", 180.0, 0.20, BLANC, lumineux=False)
    p.panneau([10.8, G + 1.0, z1 - 0.25], 270, 1.4, 1.1, ["TARIFS", "HORAIRES", "MÉTÉO"], ht=0.12) if False else None
    p.lampes([(9.6, 0.0), (9.6, 5.0)], he + 0.1)
    p.append(dict(f="percement", c=r2([0, -1.3, (za + zf) / 2]), t=r2([2 * xm - 0.8, 8.0, zf - za])))
    p.append(dict(f="percement", c=r2([(x0 + x1) / 2, G + 0.02, zfa]), t=r2([x1 - x0 - 0.2, 5.5, z1 - z0 - 0.2])))
    p.append(dict(f="percement", c=r2([0, ys, (zf + zm) / 2]), t=r2([2 * xm - 0.8, 6.0, zm - zf - 0.5])))
    sol_aval(p, "s2", [(-xm - 0.6, xm + 0.6, za - 0.4, zm + 0.6, -5.2), (x0 - 0.2, x1 + 0.6, z0 - 0.6, z1 + 0.6, G - 0.4)],
             [(8.0, 12.6, z0 - 7.0, z0, G - 0.06)], [(0.6, 0.4), (0.4, 0.5)], [(7.8, 12.8, z0 - 3.0, z0)])
    p.append(dict(f="depart", c=r2([10.3, G, z0 - 3.0]), vers=90.0, nom="Téléphérique du Sancy", ligne=S2))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du parvis au quai central", pts=[[10.3, G, z0 - 3.4], [10.3, G, -2.9], [7.72, G, -2.7], [7.72, 0.0, 3.6], [5.9, 0.0, 3.95],
                  [5.2, 0.0, 4.4], [0.0, 0.0, 4.5], [0.75, 0.0, 3.2], [0.75, 0.0, 0.0]]))
    p.append(dict(p[-1], nom="du quai central au parvis", pts=p[-1]["pts"][::-1]))
    return dict(cle="sancy_tph_s2_aval", nom="Téléphérique du Sancy, gare aval", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


# --- gare aval du n° 1 ----------------------------------------------------------------------------------------------------
# Cotes : LiDAR et ortho (halle de 11,5 m, façade 5 m devant la cabine à quai, toit de 1349,8 à 1343 m ; aile d'entrée à
# l'est ; sol à 1339,5 m ; quai à 1340,7 m), photo de façade (pignon, piles de 1,7 m, baie de 8 m) ; le reste ESTIMÉ.

def gare_s1_aval():
    g = GARES["s1_aval"]
    p = P()
    H, v = g["H"], g["voie"] / 2
    bw = 1.24
    xe, xi, za, zf, zm = 5.75, 4.05, -5.0, 8.2, 18.0             # dehors des piles, baie, façade, fond de halle, fond du bâtiment
    zq, B = 3.0, -1.2                                          # fond des fosses ; sol de la halle et de l'aile (terrain)
    hp = 9.6                                                   # haut des piles

    def rive(z):                                               # bas du toit, dans la pente des câbles
        return 8.0 - 0.31 * (z - za)

    def cable(z):
        return H - PENTE_AVAL["s1_aval"] * z
    ya = trace("s1_aval", "tracteur")[0][0][1]                       # axe des poulies des tracteurs, à la tangente
    yp = trace("s1_aval", "porteur")[0][0][1]
    # piles : planches grises à l'horizontale sur un socle blanc
    for sx in (-1, 1):
        p.mur(sx * xi, sx * xe, za, za + 2.6, 0.2, hp, "sy_clins")
        p.mur(sx * (xi - 0.05), sx * (xe + 0.05), za - 0.05, za + 2.65, -5.0, 0.2, "sy_chaux")
        p.boite([sx * (xi + xe) / 2, hp, za + 1.3], [1.9, 0.08, 2.8], "sy_tole")
        # murs de côté, à rampant : clins gris dehors, chaux dedans à bas brun-rouge
        zz = [(za + 2.6, 5.3, None), (5.3, 6.7, 1.0), (6.7, zf, None)] if sx > 0 else [(za + 2.6, zf, None)]
        for z0, z1, y in zz:
            for xa_, xb_, m in ((xe - 0.15, xe, "sy_clins"), (xe - 0.35, xe - 0.15, "sy_chaux")):
                a, b = sorted((sx * xa_, sx * xb_))
                pan(p, a, b, z0, z1, -5.0 if y is None else y, rive(z0), rive(z1), m, solide=True)
            if y is None:
                p.mur(sx * (xe - 0.36), sx * (xe - 0.38), z0, z1, B, 0.3, "sy_brun_rouge", solide=False)
        p.descente(sx * (xe + 0.08), zf - 0.2, -5.0, rive(zf))
    # pignon triangulaire blanc et son horloge, à l'heure du jeu ; poutre d'acier sous le pignon
    p.prisme(8.0, [[-xi, za + 0.10, 0.75], [0.0, za + 0.10, 2.25], [xi, za + 0.10, 0.75], [xi, za + 0.40, 0.75], [0.0, za + 0.40, 2.25], [-xi, za + 0.40, 0.75]], "sy_chaux")
    p.append(dict(f="horloge", c=r2([0.0, 9.05, za + 0.05]), r=0.62, vers=-90.0, m="sy_cadran", cadre="sy_noir", aiguilles="sy_noir"))
    # toit à deux pans, faîtage dans l'axe
    for sx in (-1, 1):
        nappe(p, [(x, z, rive(z) + d + 0.18, rive(z) + d) for x, z, d in ((0.0, za + 0.4, 1.6), (sx * (xe + 0.25), za + 0.4, 0.0), (sx * (xe + 0.25), zf + 0.3, 0.0), (0.0, zf + 0.3, 1.6))],
              "sy_chaux", "sy_tole")
    # quai central seul, sur piliers blancs ; escalier de six marches vers le bas de la halle ; fosses ouvertes devant
    p.mur(-v + bw, v - bw, za + 0.2, zq, -0.35, 0.0, "sy_quai")
    for z in (za + 0.45, -1.6, 1.0, zq - 0.25):
        p.boite([0.0, -3.4, z], [2 * (v - bw) - 0.5, 3.06, 0.45], "sy_chaux", solide=True)
    p.mur(-xe + 0.35, xe - 0.35, za + 0.2, zq, -3.6, -2.9, "sy_beton")                                  # fond des fosses
    p.mur(-xe + 0.35, xe - 0.35, zq, zf, -5.0, B, "sy_sol")                                             # sol de la halle
    p.escalier(0.0, zq, 0.0, 6, (0, 1), 1.7, "sy_beton", pas=0.30, h=0.20)
    for sx in (-1, 1):
        xg = sx * (v - bw - 0.15)
        # garde-corps noirs et bleus le long des fosses, ouverts devant les portes
        garde4(p, (xg, za + 0.5), (xg, -0.85), 0.0, "sy_bleu", lisses=(0.38, 0.72, 1.06))
        garde4(p, (xg, 0.85), (xg, zq), 0.0, "sy_bleu", lisses=(0.38, 0.72, 1.06))
        garde4(p, (sx * 0.95, zq + 0.12), (sx * (xe - 0.4), zq + 0.12), B, "sy_noir", lisses=(0.38, 0.72, 1.06))
        for y in (0.55, 1.0):                                  # rampes de l'escalier
            p.barre([sx * 0.88, y, zq], [sx * 0.88, B + y, zq + 1.8], 0.024, "sy_bleu")
        for k in range(4):
            p.barre([sx * 0.88, B * k / 3, zq + 0.6 * k], [sx * 0.88, B * k / 3 + 1.0, zq + 0.6 * k], 0.024, "sy_bleu")
        p.boite([sx * v, -0.72, zq - 0.12], [1.5, 0.30, 0.24], "sy_caoutchouc")
        # (guides d'entrée de bois, courbes : posés par le moteur — GuidesGare, réglage « guide_aval » de la ligne)
    garde4(p, (-v + bw + 0.15, za + 0.5), (v - bw - 0.15, za + 0.5), 0.0, "sy_bleu", lisses=(0.38, 0.72, 1.06))
    # écran de planches brunes au nez, entre les deux cabines, sur son pilier blanc
    p.boite([0.0, -0.25, za - 0.30], [1.15, 1.25, 0.10], "sy_bois_brun")
    for sx in (-1, 1):
        p.boite([sx * 0.95, -0.25, za + 0.15], [0.95, 1.25, 0.10], "sy_bois_brun", cap=sx * 65.0)
    p.boite([0.0, -4.0, za + 0.05], [1.2, 3.7, 0.55], "sy_chaux", solide=True)
    # fond chaulé : les câbles sortent DROIT de la salle des machines par deux ouvertures à cadre de bois
    t = [(sx * v - 0.55, sx * v + 0.55, cable(zf) - 0.95, cable(zf) + 0.45) for sx in (-1, 1)] + [(-5.08, -4.12, B, B + 2.1)]
    mur_troue(p, "x", zf, zf + 0.3, -xe + 0.35, xe - 0.35, B, rive(zf) + 0.2, t, "sy_chaux")
    p.mur(-xe + 0.35, -5.08, zf - 0.03, zf, B, 0.3, "sy_brun_rouge", solide=False)
    p.mur(-4.12, xe - 0.35, zf - 0.03, zf, B, 0.3, "sy_brun_rouge", solide=False)
    for sx in (-1, 1):
        for dx in (-0.62, 0.62):
            p.boite([sx * v + dx, cable(zf) - 1.02, zf - 0.05], [0.14, 1.54, 0.12], "sy_bois_brun")
        for y in (cable(zf) - 1.08, cable(zf) + 0.45):
            p.boite([sx * v, y, zf - 0.05], [1.38, 0.14, 0.12], "sy_bois_brun")
        # manchons à ressort sur le porteur et les tracteurs, juste devant le mur
        a, b = 6.4, 7.5
        p.barre([sx * v, cable(a), a], [sx * v, cable(b), b], 0.055, "sy_bleu")
        for k in range(8):
            z = a - 0.9 + 0.1 * k
            p.barre([sx * v, cable(z), z], [sx * v, cable(z + 0.045), z + 0.045], 0.050, "sy_noir")
    p.fen([0.0, 0.2, zf], 270, 1, 1.0, 1.7, 0.7, cadre="sy_bois_brun")
    # porte de la salle des machines, laissée OUVERTE (demande du 01/01/2027)
    for dx in (-0.52, 0.52):
        p.boite([-4.6 + dx, B, zf + 0.13], [0.08, 2.14, 0.38], "sy_noir")
    p.boite([-4.6, B + 2.1, zf + 0.13], [1.12, 0.08, 0.38], "sy_noir")
    p.boite([-5.12, B, zf + 0.76], [0.06, 2.1, 0.92], "sy_noir")
    descente_machines(p, -4.6, zf + 0.3, B, -3.2, 0.28)
    p.panneau([-2.2, B + 1.0, zf], 270, 1.0, 1.35, ["CONSIGNES", "DE", "SÉCURITÉ"], cadre="sy_bois_brun", ht=0.10) if False else None
    p.boite([2.0, B + 0.9, zf - 0.05], [1.15, 1.45, 0.05], "sy_bois_brun")                              # panneau de bois
    p.boite([2.0, B + 0.98, zf - 0.08], [0.98, 1.29, 0.05], "sy_bois_clair")
    p.cyl([3.6, B, zf - 0.45], 0.24, 0.85, "sy_vert")
    p.lampes([(0.0, 5.6), (0.0, -2.0)], 5.0)
    # machinerie et contrepoids des porteurs derrière le mur (tension en bas)
    ys = -3.2
    p.mur(-xe + 0.2, xe - 0.2, zf + 0.3, zm, ys - 0.4, ys, "sy_sol")
    for sx in (-1, 1):
        x0, x1 = sorted((sx * xe, sx * (xe - 0.2)))
        pan(p, x0, x1, zf, zm, -5.0, rive(zf) + 0.1, 2.6, "sy_clins", solide=True)
        p.fen([sx * xe, 0.4, 13.0], 0 if sx > 0 else 180, 2, 3.2, 1.8, 1.2, cadre="sy_bois_brun")
        p.append(dict(f="poulie", c=r2([sx * v, yp, 12.0]), axe=[1, 0, 0], r=1.1, r_cable=1.1, rapport=0.0001, l=0.16, style="fenetres",
                      m="sy_jaune", ligne=S1, cote=sx))
        chevalet(p, sx * v, yp, 12.0, ys, "sy_bleu", dx=0.98, dz=0.75)
        p.append(dict(f="contrepoids", c=r2([sx * v, -2.6, 13.1]), r=0.8, h=1.8, m="sy_beton", ligne=S1, brin="porteur", cote=sx, gain=1.0,
                      course=[-0.5, 0.5], haut=yp))
        p.append(dict(f="poulie", c=r2([sx * v, ya, 15.2]), axe=[1, 0, 0], r=1.2, r_cable=1.2, rapport=sx * 1.0, l=0.40, style="trous",
                      m="sy_jaune", ligne=S1, cote=1))
        chevalet(p, sx * v, ya, 15.2, ys, "sy_bleu", dx=0.40, dz=1.05)
    # arbre commun aux deux roues, réducteur gris au milieu, frein à volant ; derrière, sur son châssis bleu, le groupe :
    # deux machines vertes en ligne, leur accouplement clair et la cuve brune (photos) ; moteur gris à grille à côté
    p.append(dict(f="poulie", c=r2([0.0, ya, 15.2]), axe=[1, 0, 0], r=0.09, r_cable=1.2, rapport=1.0, l=2 * v - 0.7, style="arbre", m="sy_galva", ligne=S1, cote=1))
    p.boite([0.0, ys, 15.2], [0.95, ya - ys + 0.42, 1.25], "sy_gris_machine", solide=True)
    p.boite([0.0, ya + 0.42, 15.2], [0.75, 0.10, 1.05], "sy_gris_machine")
    for dx in (-0.50, 0.50):
        p.barre([dx, ya, 15.2], [dx * 1.16, ya, 15.2], 0.24, "sy_gris_machine")
        for k in range(8):
            t = math.radians(45 * k)
            p.boite([dx * 1.10, ya - 0.015 + 0.19 * math.sin(t), 15.2 + 0.19 * math.cos(t)], [0.05, 0.03, 0.03], "sy_galva")
    p.append(dict(f="poulie", c=r2([0.0, ys + 0.62, 16.05]), axe=[0, 0, 1], r=0.34, r_cable=1.2, rapport=14.0, l=0.16, style="disque", m="sy_jaune", ligne=S1, cote=1))
    for dz in (-0.36, 0.36):
        p.boite([0.1, ys, 17.1 + dz], [4.3, 0.20, 0.16], "sy_bleu", solide=True)
    for dx in (-1.95, 0.0, 2.15):
        p.boite([dx, ys + 0.02, 17.1], [0.16, 0.16, 0.90], "sy_bleu")
    moteur_ancien(p, -0.85, ys + 0.20, 17.1, "sy_vert_moteur", long=1.05)
    moteur_ancien(p, 1.20, ys + 0.20, 17.1, "sy_vert_moteur", long=0.85, r=0.36)
    p.cyl([0.28, ys + 0.20, 16.72], 0.16, 0.52, "sy_cuivre")
    p.cyl([0.28, ys + 0.70, 16.72], 0.19, 0.04, "sy_cuivre")
    p.boite([-4.95, ys, 15.9], [0.5, 1.9, 2.2], "sy_bleu", solide=True)                                 # armoires
    for k in range(3):
        p.boite([-4.69, ys + 0.12, 15.2 + 0.7 * k], [0.02, 1.66, 0.62], "sy_bleu")
        p.boite([-4.67, ys + 0.95, 15.42 + 0.7 * k], [0.03, 0.14, 0.03], "sy_noir")
    for k in range(3):                                            # poutres du plafond, bas de mur gris
        p.boite([0.0, 2.35 + 0.30 * (2 - k), 10.6 + 2.5 * k], [2 * xe - 0.6, 0.24, 0.20], "sy_chaux")
    for s in (-1, 1):
        p.boite([s * (xe - 0.23), ys, 13.1], [0.03, 1.3, 9.2], "sy_gris_mur")
    p.mur(-xe, xe, zm - 0.25, zm, -5.0, 2.6, "sy_clins")
    p.fen([0.0, 0.2, zm], 90, 4, 2.4, 1.6, 1.3, cadre="sy_bois_brun")
    def r_m(z):
        return rive(zf) + 0.1 + (2.6 - rive(zf) - 0.1) * (z - zf) / (zm - zf)
    for sx in (-1, 1):
        nappe(p, [(x, z, r_m(z) + d + 0.15, r_m(z) + d) for x, z, d in ((0.0, zf + 0.3, 1.15), (sx * (xe + 0.25), zf + 0.3, 0.0), (sx * (xe + 0.25), zm + 0.4, 0.0), (0.0, zm + 0.4, 1.15))],
              "sy_bois_gris", "sy_tole")
    p.lampes([(0.0, 12.0)], 2.2)
    # aile d'entrée, à l'est : terrasse, porte à deux vantaux, salle d'attente à carrelage en damier, murs brun-rouge et
    # blancs, verrières à petits carreaux, guichet ; porte bleue vers la halle
    x0, x1, z0, z1, h1, h0 = xe, 11.2, 0.6, 9.4, B + 2.75, B + 2.75     # toit en appentis, haut contre la halle
    p.mur(x0, x1, z0, z1, -5.0, B - 0.06, "sy_sol")
    nx, nz = 9, 14
    for i in range(nx):
        for j in range(nz):
            if (i + j) % 2 == 0:
                cx, cz = x0 + (i + 0.5) * (x1 - x0) / nx, z0 + (j + 0.5) * (z1 - z0) / nz
                p.boite([cx, B - 0.02, cz], [(x1 - x0) / nx, 0.02, (z1 - z0) / nz], "sy_sombre")
    p.mur(x0, x1, z0, z1, B - 0.06, B - 0.02, "sy_carreau", solide=True)

    def mur_deux_tons(axe, w0, w1, u0, u1, trous, ht):
        """Clins gris dehors ; dedans, brun-rouge jusqu'à 1,4 m, blanc au-dessus."""
        ep = 0.12 if w1 > w0 else -0.12
        mur_troue(p, axe, min(w0, w0 + ep), max(w0, w0 + ep), u0, u1, B - 3.0, ht, trous, "sy_clins")
        bas = [(a, b, ya, min(yb, B + 1.4)) for a, b, ya, yb in trous if ya < B + 1.4]
        haut = [(a, b, max(ya, B + 1.4), yb) for a, b, ya, yb in trous if yb > B + 1.4]
        mur_troue(p, axe, min(w0 + ep, w1), max(w0 + ep, w1), u0, u1, B, B + 1.4, bas, "sy_brun_rouge", solide=False)
        mur_troue(p, axe, min(w0 + ep, w1), max(w0 + ep, w1), u0, u1, B + 1.4, ht, haut, "sy_chaux", solide=False)
    porte = (7.6, 9.2, B, B + 2.25)
    mur_deux_tons("x", z0, z0 + 0.22, x0, x1, [porte, (9.6, 10.9, B + 0.95, B + 2.3)], h1)
    mur_deux_tons("x", z1, z1 - 0.22, x0, x1, [(8.0, 10.6, B + 0.95, B + 2.3)], h1)
    mur_deux_tons("z", x1, x1 - 0.22, z0 + 0.22, z1 - 0.22, [(1.6, 4.6, B + 0.95, B + 2.3), (5.4, 8.4, B + 0.95, B + 2.3)], h1)
    verriere(p, "x", z0 + 0.10, 9.6, 10.9, B + 0.95, B + 2.3, "sy_brun_rouge")
    verriere(p, "x", z1 - 0.10, 8.0, 10.6, B + 0.95, B + 2.3, "sy_brun_rouge")
    for a, b in ((1.6, 4.6), (5.4, 8.4)):
        verriere(p, "z", x1 - 0.10, a, b, B + 0.95, B + 2.3, "sy_brun_rouge")
    p.mur(xe, xe + 0.02, z0 + 0.2, 5.25, B, B + 1.4, "sy_brun_rouge", solide=False)
    p.mur(xe, xe + 0.02, z0 + 0.2, 5.25, B + 1.4, h0, "sy_chaux", solide=False)
    p.mur(xe, xe + 0.02, 6.75, z1 - 0.2, B, B + 1.4, "sy_brun_rouge", solide=False)
    p.mur(xe, xe + 0.02, 6.75, z1 - 0.2, B + 1.4, h0, "sy_chaux", solide=False)
    p.mur(x0, x1 - 0.22, z0 + 0.22, z1 - 0.22, h1, h1 + 0.12, "sy_chaux", solide=False)                  # plafond
    ye, yh = h1 + 0.75, h1 + 2.0                               # étage : allège de planches, vitrage, linteau
    for y0, y1, m in ((h1, ye, "sy_clins"), (yh, yh + 0.25, "sy_clins")):
        p.mur(x0, x1, z0, z0 + 0.2, y0, y1, m, solide=False)
        p.mur(x0, x1, z1 - 0.2, z1, y0, y1, m, solide=False)
        p.mur(x1 - 0.2, x1, z0 + 0.2, z1 - 0.2, y0, y1, m, solide=False)
    verriere(p, "x", z0 + 0.1, x0, x1, ye, yh, "sy_brun_rouge", pas=0.42)
    verriere(p, "x", z1 - 0.1, x0, x1, ye, yh, "sy_brun_rouge", pas=0.42)
    verriere(p, "z", x1 - 0.1, z0, z1, ye, yh, "sy_brun_rouge", pas=0.42)
    p.mur(xe + 0.02, xe + 0.04, z0 + 0.3, z1 - 0.3, ye - 0.3, yh, "sy_chaux", solide=False)
    yt = yh + 0.25
    nappe(p, [(x, z, y + 0.12, y) for x, z, y in ((x0, z0 + 1.6, yt + 0.9), (x1 - 1.8, z0 + 1.6, yt + 0.9), (x1 - 1.8, z1 - 1.6, yt + 0.9), (x0, z1 - 1.6, yt + 0.9))], "sy_chaux", "sy_ardoise")
    for q in (((x0, z0 - 0.5, 0), (x1 + 0.5, z0 - 0.5, 0), (x1 - 1.8, z0 + 1.6, 0.9), (x0, z0 + 1.6, 0.9)),
              ((x1 + 0.5, z0 - 0.5, 0), (x1 + 0.5, z1 + 0.5, 0), (x1 - 1.8, z1 - 1.6, 0.9), (x1 - 1.8, z0 + 1.6, 0.9)),
              ((x1 + 0.5, z1 + 0.5, 0), (x0, z1 + 0.5, 0), (x0, z1 - 1.6, 0.9), (x1 - 1.8, z1 - 1.6, 0.9))):
        nappe(p, [(x, z, yt + d + 0.12, yt + d) for x, z, d in q], "sy_chaux", "sy_ardoise")
    p.panneau([10.0, h1 - 0.02, z0], 270, 1.9, 0.72, ["STATION DU MONT-DORE", "PLAN DES PISTES"], fond="sy_plan", ht=0.10)
    p.texte([7.0, h1 + 0.30, z0 - 0.04], "ACCÈS TÉLÉPHÉRIQUE N° 1", -90.0, 0.14, SOMBRE, lumineux=False)
    # porte d'entrée : deux vantaux de bois sombre à carreaux, ouverts
    for x, s in ((porte[0], 1), (porte[1], -1)):
        p.boite([x, B, z0 + 0.11], [0.10, 2.25, 0.30], "sy_bois_brun")
        for y in (0.0, 0.75, 1.45, 2.05):
            p.boite([x + s * 0.06, B + y, z0 + 0.65], [0.05, 0.12, 0.74], "sy_noir")
        for dz in (0.30, 1.0):
            p.boite([x + s * 0.06, B, z0 + dz], [0.05, 2.17, 0.07], "sy_noir")
        p.boite([x + s * 0.06, B + 0.1, z0 + 0.65], [0.03, 0.66, 0.68], "sy_noir")
    p.boite([(porte[0] + porte[1]) / 2, B + 2.25, z0 + 0.11], [1.8, 0.12, 0.30], "sy_bois_brun")
    p.mur(6.9, 11.0, z0 - 2.2, z0, -5.0, B - 0.02, "sy_beton")                                          # terrasse
    p.append(dict(f="depart", c=r2([(porte[0] + porte[1]) / 2, B, z0 - 3.0]), vers=90.0, nom="Téléphérique du Val d'Enfer", ligne=S1))
    habiller_entree(p, (porte[0], porte[1]), z0, B, (6.9, 11.0), ["TÉLÉPHÉRIQUE", "DU VAL D'ENFER", "1325 m - 1780 m"], 6.55)
    # guichet : cloison dans l'angle du fond, tablette et vitre
    mur_troue(p, "x", 7.6, 7.75, 8.3, x1 - 0.22, B, B + 2.6, [(8.9, 10.3, B + 1.05, B + 1.95)], "sy_brun_rouge")
    p.mur(8.3, 8.45, 7.75, z1 - 0.22, B, B + 2.6, "sy_brun_rouge")
    verriere(p, "x", 7.68, 8.9, 10.3, B + 1.05, B + 1.95, "sy_noir", pas=0.7)
    p.boite([9.6, B + 1.0, 7.5], [1.6, 0.06, 0.35], "sy_bois_brun")
    p.texte([9.6, B + 2.1, 7.56], "BILLETS", -90.0, 0.16, BLANC, lumineux=False)
    for z in (2.2, 3.9):                                       # bancs de bois le long des vitres
        p.boite([x1 - 0.55, B + 0.40, z], [0.42, 0.06, 1.4], "sy_bois_brun", solide=True)
        for dz in (-0.55, 0.55):
            p.boite([x1 - 0.55, B, z + dz], [0.36, 0.40, 0.08], "sy_noir")
    # porte bleue à croix, rabattue contre le mur de la halle ; encadrement
    for z in (5.25, 6.75):
        p.boite([xe - 0.17, B, z], [0.42, 2.2, 0.10], "sy_bois_brun")
    p.boite([xe - 0.17, B + 2.14, 6.0], [0.42, 0.12, 1.6], "sy_bois_brun")
    p.mur(xe - 0.37, xe + 0.02, 5.25, 6.75, -5.0, B, "sy_sol")        # seuil (un vide de 35 cm restait entre les deux sols)
    porte_bleue(p, [xe - 0.42, B, 4.45], "z", 1.35, 2.1, "sy_bleu", "sy_porte")
    p.lampes([(8.4, 3.2), (7.2, 6.2)], h1 - 0.1)
    # ancienne poulie motrice en monument, au pied de la gare (photo) ; Ø 3 m ESTIMÉ
    xr, zr, yr, rr = 14.5, -1.0, 1.35, 1.5
    p.boite([xr, -4.0, zr], [1.0, 3.8, 3.4], "sy_beton", solide=True)
    for k in range(20):
        a0, a1 = math.radians(18 * k), math.radians(18 * (k + 1))
        p.barre([xr, yr + rr * math.cos(a0), zr + rr * math.sin(a0)], [xr, yr + rr * math.cos(a1), zr + rr * math.sin(a1)], 0.09, "sy_rouille")
    for k in range(8):
        a0 = math.radians(45 * k + 22.5)
        p.barre([xr, yr + 0.2 * math.cos(a0), zr + 0.2 * math.sin(a0)], [xr, yr + rr * math.cos(a0), zr + rr * math.sin(a0)], 0.05, "sy_rouille")
    p.barre([xr - 0.3, yr, zr], [xr + 0.3, yr, zr], 0.24, "sy_rouille")
    for dz in (-0.9, 0.9):
        p.barre([xr, -0.2, zr + dz], [xr, yr, zr], 0.07, "sy_rouille")
    p.append(dict(f="percement", c=r2([0, -2.9, (za + zf) / 2]), t=r2([2 * xe - 0.8, 9.0, zf - za])))
    p.append(dict(f="percement", c=r2([(x0 + x1) / 2, B + 0.01, (z0 + z1) / 2]), t=r2([x1 - x0 - 0.1, 3.4, z1 - z0 - 0.1])))
    p.append(dict(f="percement", c=r2([0, ys, (zf + zm) / 2]), t=r2([2 * xe - 0.5, 5.5, zm - zf - 0.3])))
    sol_aval(p, "s1", [(-xe - 0.4, xe + 0.4, za - 0.4, zm + 0.6, -5.2), (x0 - 0.4, x1 + 0.6, z0 - 0.4, z1 + 0.6, B - 0.4)],
             [(6.6, 11.2, z0 - 5.5, z0, B - 0.08)], [(0.4, 0.5), (0.5, 0.5)], [(6.9, 11.0, z0 - 2.3, z0)], -2.95)
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la terrasse au quai central", pts=[[8.4, B, z0 - 3.0], [8.4, B, 2.2], [7.0, B, 5.9], [5.0, B, 6.0], [0.0, B, 6.4],
                  [0.0, 0.0, 2.8], [0.0, 0.0, 0.0]]))
    p.append(dict(p[-1], nom="du quai central à la terrasse", pts=p[-1]["pts"][::-1]))
    return dict(cle="sancy_tph_s1_aval", nom="Ancien téléphérique du Sancy, gare aval", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


# Gare amont commune aux deux téléphériques (reportages : « la gare amont, commune avec le téléphérique du Sancy n° 2 »).
# Cotes relevées sur le LiDAR HD et la BD TOPO de l'IGN : quais à 1778,2 m ; halle du Sancy II de 14 m sur 12, toit de
# 1787 m sur la façade à 1790,5 m au milieu ; halle de l'ancien sous pignon (1792,3 m au faîte) ; restaurant bas à l'est
# et derrière ; local de renvoi séparé ; tomme d'ancrage. Le reste (intérieur) d'après les photos : ESTIMÉ.
X_ANCIEN = -5.3                 # mur mitoyen : abscisse constante dans le repère de l'ancien téléphérique
Z_NEZ, Z_HALLE = -2.5, 9.4       # façade sur le vide, mur du fond des quais
DEMI_FOSSE = 1.29
Z_QUAI = 3.0


def s1_vers_s2(x, z):
    """Point du repère de l'ancien téléphérique, dans celui du Sancy II."""
    g2, g1 = GARES["s2_amont"], GARES["s1_amont"]
    f2, f1 = g2["fond"], g1["fond"]
    e2, e1 = (f2[1], -f2[0]), (f1[1], -f1[0])
    wx = g1["nez"][0] + x * e1[0] + z * f1[0] - g2["nez"][0]
    wz = g1["nez"][1] + x * e1[1] + z * f1[1] - g2["nez"][1]
    return wx * e2[0] + wz * e2[1], wx * f2[0] + wz * f2[1]


def s2_vers_s1(x, z):
    ox, oz = s1_vers_s2(0.0, 0.0)
    ax, az = s1_vers_s2(1.0, 0.0)
    ax, az = ax - ox, az - oz
    return (x - ox) * ax + (z - oz) * az, -(x - ox) * az + (z - oz) * ax


def mitoyen(z):
    """Abscisse du mur mitoyen, dans le repère du Sancy II, à la profondeur z."""
    (xa, za), (xb, zb) = s1_vers_s2(X_ANCIEN, -4.0), s1_vers_s2(X_ANCIEN, 12.0)
    return xa + (xb - xa) * (z - za) / (zb - za)


def garde_plein(p, xb, z0, z1, m):
    """Garde-corps de quai à soubassement plein (photos), avec sa paroi pour le marcheur."""
    p.boite([xb, 0.05, (z0 + z1) / 2], [0.035, 0.55, z1 - z0], m)
    for y in (0.76, 0.93, 1.10):
        p.barre([xb, y, z0], [xb, y, z1], 0.026, m)
    for k in range(3):
        p.boite([xb, 0.0, z0 + (z1 - z0) * k / 2], [0.06, 1.13, 0.06], m)
    p.boite([xb, 0.0, (z0 + z1) / 2], [0.10, 1.35, z1 - z0], m, solide=True, vu=False)


def porte_cadre(p, z, l, h, m):
    """Encadrement d'une porte centrée sur l'axe, dans un mur à la profondeur z."""
    for sx in (-1, 1):
        p.boite([sx * (l / 2 + 0.05), 0.0, z], [0.12, h + 0.05, 0.10], m)
    p.boite([0.0, h, z], [l + 0.22, 0.12, 0.10], m)


def quais_amont(p, g, xg, xd, m):
    """Quais et fosses des deux cabines : fosses ouvertes sur le vide, fond en pente, garde-corps, tampons. xg, xd : bords
    de la halle."""
    v, bw = g["voie"] / 2, g.get("bw", DEMI_FOSSE)
    for x0, x1 in ((xg, -v - bw), (-v + bw, v - bw), (v + bw, xd)):
        p.mur(x0, x1, Z_NEZ + 0.3, Z_QUAI, -14.0, 0.0, "sy_quai")
    for sx in (-1, 1):
        nappe(p, [(sx * v + s2 * bw, z, y, -14.0) for s2, z, y in ((-1, Z_NEZ, -3.1), (1, Z_NEZ, -3.1), (1, Z_QUAI, -1.3), (-1, Z_QUAI, -1.3))], "sy_beton")
        p.boite([sx * v, -0.12, Z_QUAI - 0.02], [2 * bw - 0.1, 0.12, 0.05], "sy_jaune")
        for dx in (-0.55, 0.55):
            p.boite([sx * v + dx, -0.75, Z_QUAI - 0.10], [0.30, 0.42, 0.20], "sy_caoutchouc")
        for s2 in (-1, 1):
            x = sx * v + s2 * (bw + 0.15)
            garde_plein(p, x, Z_NEZ + 0.5, -0.85, m)
            garde_plein(p, x, 0.85, Z_QUAI + 0.12, m)
            p.boite([sx * v + s2 * (bw + 0.04), -0.10, (Z_NEZ + Z_QUAI) / 2 + 0.15], [0.06, 0.10, Z_QUAI - Z_NEZ - 0.4], "sy_galva")
        garde4(p, (sx * v - bw - 0.15, Z_QUAI + 0.12), (sx * v + bw + 0.15, Z_QUAI + 0.12), 0.0, m)


def facade_amont(p, g, xg, xd, haut, m, dehors, trumeau="sy_facade"):
    """Façade sur le vide : trois trumeaux pleins jusqu'au rocher, deux baies ouvertes jusqu'au toit, RIEN en travers.
    Enduit ocre dedans (m), béton ou pierre au dehors, tôles claires sous les baies, petites fenêtres (photos)."""
    v, db = g["voie"] / 2, 1.55
    for k, (x0, x1) in enumerate(((xg, -v - db), (-v + db, v - db), (v + db, xd))):
        p.mur(x0, x1, Z_NEZ, Z_NEZ + 0.12, -14.0, haut, trumeau if k == 1 else dehors)
        p.mur(x0, x1, Z_NEZ + 0.12, Z_NEZ + 0.3, -14.0, haut, m)
        if x1 - x0 > 1.0:
            xm, l = (x0 + x1) / 2, min(0.9, x1 - x0 - 0.5)
            p.fen([xm, 4.3, Z_NEZ], 270, 1, 1.0, round(l, 2), 1.5, cadre="sy_beton")
            p.fen([xm, 1.0, Z_NEZ + 0.3], 90, 1, 1.0, round(l, 2), 1.2, cadre="sy_beton")
            p.boite([xm, -1.9, Z_NEZ - 0.12], [x1 - x0 - 0.2, 2.3, 0.12], "sy_tole_claire")               # déflecteurs de tôle


def poteaux_quai(p, g, haut):
    """Portique galvanisé au bout du quai central (photos : poteaux d'acier contre les garde-corps). Place : ESTIMÉ."""
    x = g["voie"] / 2 - g.get("bw", DEMI_FOSSE) - 0.10
    for sx in (-1, 1):
        p.boite([sx * x, 0.0, Z_QUAI + 0.32], [0.14, haut, 0.14], "sy_galva", solide=True)
        p.boite([sx * x, 0.0, Z_QUAI + 0.32], [0.26, 0.02, 0.26], "sy_galva")
    p.boite([0.0, haut, Z_QUAI + 0.32], [2 * x + 0.5, 0.18, 0.14], "sy_galva")


def sol_sommet(p):
    """Le terrain du sommet, relevé au LiDAR HD (pas de 1 m) : le relief à 25 m du jeu y est lissé, 10 m trop bas, et
    les cabines arrivaient dans la roche. Ses bords rejoignent le relief affiché (« fondu »). Sous les halles, il
    passe sous les fosses et les dalles."""
    d = json.loads(SOL_SOMMET.read_text(encoding="utf-8"))
    nx, nz, x0, z0, pas = d["nx"], d["nz"], d["x0"], d["z0"], d["pas"]
    hs = []
    for j in range(nz):
        for i in range(nx):
            x, z = x0 + i * pas, z0 + j * pas
            h = d["h"][j * nx + i]
            ax, az = s2_vers_s1(x, z)
            if -7.4 < x < mitoyen(z) + 0.5 and Z_NEZ - 0.3 < z < 13.8:
                h = min(h, -4.2 if z < Z_QUAI + 1.0 else -0.9)
            elif X_ANCIEN - 0.6 < ax < 12.2 and Z_NEZ - 0.3 < az < 17.9:
                h = min(h, -4.2 if az < Z_QUAI + 1.0 else -0.9)
            elif -4.0 < x < 3.0 and 13.8 <= z < 21.0:          # sortie de plain-pied
                h = min(max(h, -0.35), -0.06)
            # rocher dérasé devant les baies, sous les deux voies : la cabine chargée, penchée, y passe à plus d'un demi-mètre
            for ex, ez in ((x, z), (ax, az)):
                if abs(ex) < 5.2 and Z_NEZ - 14.0 < ez <= Z_NEZ - 0.3:
                    h = min(h, -3.3 - 0.62 * (Z_NEZ - ez))
            hs.append(round(h + 80.0, 2))
    p.append(dict(f="relief", c=r2([x0 + (nx - 1) * pas / 2, -80.0, z0 + (nz - 1) * pas / 2]), pas=pas, n=[nx, nz], h=hs, m="sy_roche", m_plat="sy_neige",
                  fondu=d["fondu"], percer=r2([x0, x0 + (nx - 1) * pas, z0, z0 + (nz - 1) * pas]), solide=True))


def habiller_entree(p, porte, z0, y, bord, nom, xp):
    """Devant une porte : dalles à joints, neige tassée sur les bords, tapis-brosse, lanternes éclairées, panneau de
    renseignements, râtelier à skis. porte, bord : [x0, x1] de la porte et du parvis ; z0 : nu de la façade ; y : sol ; xp : milieu du panneau.
    Le mobilier est ESTIMÉ (aucune photo ne montre le sol devant les portes en hiver)."""
    (a, b), (c, d) = porte, bord
    zd = z0 - 2.2
    for k in range(1, int((d - c) / 1.1) + 1):
        p.boite([c + 1.1 * k, y - 0.02, (z0 + zd) / 2], [0.03, 0.026, 2.18], "sy_sombre")
    p.boite([(c + d) / 2, y - 0.02, z0 - 1.1], [d - c - 0.02, 0.026, 0.03], "sy_sombre")
    p.boite([(a + b) / 2, y, z0 - 0.55], [b - a - 0.2, 0.03, 0.8], "sy_caoutchouc")
    for x0, x1 in ((c, a - 0.25), (b + 0.25, d)):                # neige repoussée de part et d'autre du passage
        if x1 - x0 > 0.3:
            p.append(dict(f="prisme", c=[0, round(y - 0.05, 2), 0], h=0.3, m="sy_neige", dessus="sy_neige", solide=False, pts=[r2(q) for q in (
                (x0, zd, 0.10), (x1, zd, 0.06), (x1 - 0.08, zd + 0.9, 0.16), (x1 - 0.15, z0, 0.12), (x0, z0, 0.34), (x0 + 0.02, zd + 0.9, 0.30))]))
    for x in (a - 0.30, b + 0.30):                               # lanternes de part et d'autre de la porte
        p.boite([x, y + 1.98, z0 - 0.10], [0.05, 0.05, 0.20], "sy_noir")
        p.boite([x, y + 1.92, z0 - 0.21], [0.17, 0.26, 0.17], "sy_lampe")
        for dy in (-0.03, 0.26):
            p.boite([x, y + 1.92 + dy, z0 - 0.21], [0.22, 0.04, 0.22], "sy_noir")
    xr = d + 0.5                                                 # râtelier à skis, à côté du parvis
    for h in (0.35, 0.95):
        p.barre([xr, y + h, z0 - 0.45], [xr + 1.6, y + h, z0 - 0.45], 0.03, "sy_galva")
    for k in range(9):
        p.barre([xr + 0.2 * k, y + 0.95, z0 - 0.45], [xr + 0.2 * k, y + 0.95, z0 - 0.75], 0.015, "sy_galva")
    for x in (xr, xr + 1.6):
        p.barre([x, y - 0.6, z0 - 0.45], [x, y + 0.95, z0 - 0.45], 0.035, "sy_galva")
    for dx in (-0.55, 0.55):                                     # panneau sur pied : nom de l'appareil, altitudes
        p.barre([xp + dx, y - 0.6, zd + 0.1], [xp + dx, y + 1.95, zd + 0.1], 0.035, "sy_galva")
    p.panneau([xp, y + 1.05, zd + 0.04], 270, 1.3, 0.85, nom, ht=0.10)


def revers(p, h0, dessous, marges, eviter=(), devant=None):
    """Le terrain passe sous les bâtiments (`dessous`) et ne remonte qu'au nœud suivant de sa grille : une fosse d'un mètre
    de large courait le long des murs, et l'on y tombait (retour du 01/01/2027). On la remblaie : bande de neige pleine du
    mur jusqu'au terrain, à la hauteur relevée h0(x, z). marges : de combien chaque emprise dépasse des murs ;
    devant : hauteur à ne pas dépasser au pied de la façade des cabines."""
    L = 1.75
    murs = [(a0 + mx, a1 - mx, b0 + mz, b1 - mz) for (a0, a1, b0, b1, _), (mx, mz) in zip(dessous, marges)]
    for xa, xb, za, zb in murs:
        cotes = [((xa, za - L), (xa, zb + L), (-1, 0)), ((xb, za - L), (xb, zb + L), (1, 0)), ((xa, za), (xb, za), (0, -1)), ((xa, zb), (xb, zb), (0, 1))]
        for (x0, z0), (x1, z1), (nx, nz) in cotes:
            n = max(1, int(round(math.hypot(x1 - x0, z1 - z0) / 1.2)))
            for i in range(n):
                a, b = [(x0 + (x1 - x0) * t / n, z0 + (z1 - z0) * t / n) for t in (i, i + 1)]
                xm, zm = (a[0] + b[0]) / 2 + nx * 0.5, (a[1] + b[1]) / 2 + nz * 0.5
                if any(c0 - 0.05 < xm < c1 + 0.05 and d0 - 0.05 < zm < d1 + 0.05 for c0, c1, d0, d1 in [*murs, *eviter]):
                    continue
                q = [a, b, (b[0] + nx * L, b[1] + nz * L), (a[0] + nx * L, a[1] + nz * L)]
                hs = [h0(x, z) + (0.05 if k < 2 else -0.06) for k, (x, z) in enumerate(q)]
                if nz < 0 and devant is not None and zm > za - 1.0 and (xa, xb) == murs[0][:2]:      # (la neige ne barre pas l'entrée des fosses)
                    hs[:2] = [min(h, devant) for h in hs[:2]]
                p.append(dict(f="prisme", c=[0, -16.0, 0], m="sy_neige", solide=True, pts=[r2((x, z, h + 16.0)) for (x, z), h in zip(q, hs)]))


def sol_aval(p, cle, dessous, plats, marges, eviter=(), devant=None):
    """Terrain devant une gare du bas, relevé au LiDAR HD (pas de 1 m) : le relief du jeu y est 1,5 à 2,6 m trop bas, et
    l'on ne pouvait pas monter sur le parvis. `dessous` : [x0, x1, z0, z1, h] emprises où il passe sous h ; `plats` :
    [x0, x1, z0, z1, h] abords d'une porte, amenés à h et raccordés en pente douce."""
    d = json.loads((SOL_SOMMET.parent / "sancy_aval_sol.json").read_text(encoding="utf-8"))[cle]
    nx, nz, x0, z0, pas = d["nx"], d["nz"], d["x0"], d["z0"], d["pas"]
    hs, bruts = [], []
    for j in range(nz):
        for i in range(nx):
            x, z, h = x0 + i * pas, z0 + j * pas, d["h"][j * nx + i]
            for a0, a1, b0, b1, y in plats:
                e = math.hypot(max(a0 - x, 0.0, x - a1), max(b0 - z, 0.0, z - b1))
                h = max(min(h, y + 0.30 * e), y - 0.30 * e)
            bruts.append(h)
            for a0, a1, b0, b1, y in dessous:
                if a0 < x < a1 and b0 < z < b1:
                    h = min(h, y)
            hs.append(round(h + 80.0, 2))

    def h0(x, z):
        u, w = min(max((x - x0) / pas, 0.0), nx - 1.001), min(max((z - z0) / pas, 0.0), nz - 1.001)
        i, j = int(u), int(w)
        u, w = u - i, w - j
        a = [bruts[(j + t) * nx + i] * (1 - u) + bruts[(j + t) * nx + i + 1] * u for t in (0, 1)]
        return a[0] * (1 - w) + a[1] * w
    revers(p, h0, dessous, marges, eviter, devant)
    p.append(dict(f="relief", c=r2([x0 + (nx - 1) * pas / 2, -80.0, z0 + (nz - 1) * pas / 2]), pas=pas, n=[nx, nz], h=hs, m="sy_roche", m_plat="sy_neige",
                  fondu=d["fondu"], percer=r2([x0, x0 + (nx - 1) * pas, z0, z0 + (nz - 1) * pas]), solide=True))


def gare_s2_amont():
    g = GARES["s2_amont"]
    p = P()
    v = g["voie"] / 2
    xg, zb = -6.7, 13.4                                          # mur ouest ; arrière du bloc des locaux
    xd = mitoyen(Z_NEZ)

    def toit(z):                                               # dessous du toit : monte jusqu'à z = 5,6, redescend
        return 9.0 + 0.40 * (z + 3.2) if z < 5.6 else 12.52 - 0.36 * (z - 5.6)

    def cloison(z0, z1, y0, y1=None, solide=False):
        """Mur mitoyen de z0 à z1, de y0 à y1 (ou au toit)."""
        p.append(dict(f="prisme", c=[0, y0, 0], pts=[[round(mitoyen(z) + dx, 2), z, round((toit(z) if y1 is None else y1) - y0, 2)]
                      for dx, z in ((-0.25, z0), (0.0, z0), (0.0, z1), (-0.25, z1))], m="sy_ocre", solide=solide))
    quais_amont(p, g, xg + 0.3, xd - 0.05, "sy_bordeaux")
    q = [(xg + 0.3, Z_QUAI), (mitoyen(Z_QUAI) + 0.12, Z_QUAI), (mitoyen(zb) + 0.12, zb), (xg + 0.3, zb)]      # (sous l'autre quai : aucun jour)
    p.append(dict(f="prisme", c=[0, -1.5, 0], pts=[r2((x, z, 1.5)) for x, z in q], m="sy_quai", solide=True))
    facade_amont(p, g, xg, xd, toit(Z_NEZ) - 0.02, "sy_ocre", "sy_facade")
    poteaux_quai(p, g, 6.6)
    # mur ouest à rampant ; mitoyen : la retombée du toit et un poteau, on passe d'un quai à l'autre
    for z0, z1 in ((Z_NEZ, 5.6), (5.6, zb)):
        pan(p, xg, xg + 0.3, z0, z1, -14.0, toit(z0), toit(z1), "sy_ocre", solide=True)
        cloison(z0, z1, 8.2)
    p.fen([xg, 1.0, 5.6], 180, 3, 2.7, 1.9, 1.5, cadre="sy_beton")
    cloison(Z_NEZ, 0.2, -14.0, 8.2, True)
    cloison(Z_HALLE, zb, 0.0, 8.2, True)
    p.boite([mitoyen(4.6) - 0.12, 0.0, 4.6], [0.30, 8.2, 0.30], "sy_ocre", solide=True)
    # toit : tôle, plafond de bois orangé à poutres
    for z0, z1 in ((Z_NEZ - 0.8, 5.6), (5.6, zb + 0.5)):
        nappe(p, [(x, z, toit(z) + 0.30, toit(z)) for x, z in ((xg - 0.7, z0), (mitoyen(z0), z0), (mitoyen(z1), z1), (xg - 0.7, z1))], "sy_orange", "sy_tole")
    for z in (-1.0, 1.2, 3.4, 8.8):
        p.boite([0.0, toit(z) - 0.34, z], [12.6, 0.24, 0.14], "sy_bois_brun")
    p.boite([0.2, toit(Z_NEZ - 0.8) - 0.05, Z_NEZ - 0.84], [xd - xg + 1.2, 0.40, 0.08], "sy_tole")
    # fond des quais : porte de sortie au milieu ; en haut, le passage des câbles
    mur_troue(p, "x", Z_HALLE, Z_HALLE + 0.25, xg + 0.3, mitoyen(Z_HALLE), 0.0, 7.4, [(-1.0, 1.0, 0.0, 2.3)], "sy_ocre")
    for x0, x1 in ((xg + 0.3, -v - 0.45), (-v + 0.45, v - 0.45), (v + 0.45, mitoyen(Z_HALLE))):
        p.mur(x0, x1, Z_HALLE, Z_HALLE + 0.25, 7.4, toit(Z_HALLE + 0.25), "sy_ocre")
    porte_cadre(p, Z_HALLE - 0.04, 2.0, 2.3, "sy_bordeaux")
    p.texte([0.0, 2.55, Z_HALLE - 0.1], "SORTIE", -90.0, 0.2, BLANC)
    p.panneau([-3.6, 1.0, Z_HALLE], 270, 1.5, 1.1, ["PUY DE SANCY", "1 886 m"], ht=0.14)
    # selle des porteurs : les câbles montent dans leur pente, sans appui, jusqu'à elle, puis redescendent vers la tomme.
    # Poutre d'acier d'un mur à l'autre, passerelle galvanisée d'entretien entre les voies, échelle
    p.boite([-0.2, 8.05, 6.75], [xd - xg - 1.6, 0.42, 0.40], "sy_galva")
    (_, yc), = trace("s2_amont", "porteur")[0]
    a = [(6.75 - 2.2 * math.sin(math.radians(t)), yc + 2.2 * math.cos(math.radians(t))) for t in range(32, -23, -6)]
    (_, yt), *_ = trace("s2_amont", "tracteur")[0]
    for sx in (-1, 1):
        for dx in (-0.24, 0.24):                               # flasques de la selle, scellées sur la poutre
            p.boite([sx * v + dx, 8.40, 6.75], [0.03, max(a[4][1] - 8.45, 0.3), 1.5], "sy_rouge")
        for k in range(len(a) - 1):
            p.barre([sx * v, a[k][1] - 0.075, a[k][0]], [sx * v, a[k + 1][1] - 0.075, a[k + 1][0]], 0.075, "sy_rouge")
        for t in (26, 13, 0, -12):                            # galets des tracteurs, en arc sous la selle
            z, y = 6.75 - 1.89 * math.sin(math.radians(t)), yt + 1.89 * math.cos(math.radians(t))
            p.barre([sx * v - 0.22, y, z], [sx * v + 0.22, y, z], 0.11, "sy_noir")
            p.barre([sx * v - 0.27, y, z], [sx * v + 0.27, y, z], 0.03, "sy_galva")
        p.boite([sx * 1.45, 0.0, 6.75], [0.16, 8.05, 0.16], "sy_galva", solide=True)
        for y in (9.10, 9.60):
            p.barre([sx * 1.35, y, 4.9], [sx * 1.35, y, 8.7], 0.022, "sy_galva")
            p.barre([-1.35, y, 6.8 + sx * 1.9], [1.35, y, 6.8 + sx * 1.9], 0.022, "sy_galva")
        for z in (4.9, 6.8, 8.7):
            p.barre([sx * 1.35, 8.5, z], [sx * 1.35, 9.6, z], 0.022, "sy_galva")
        p.barre([1.9 + sx * 0.22, 0.0, 9.25], [1.9 + sx * 0.22, 8.5, 9.25], 0.022, "sy_galva")
    p.boite([0, 8.47, 6.8], [2.8, 0.06, 3.9], "sy_galva")
    for k in range(1, 28):
        p.barre([1.68, 0.3 * k, 9.25], [2.12, 0.3 * k, 9.25], 0.013, "sy_galva")
    # trumeau central : la benne de secours sous sa bâche noire, pendue à sa potence jaune (photos)
    # en hauteur contre le trumeau, au-dessus des têtes et de la fenêtre : on passe dessous
    zs = Z_NEZ + 0.12
    p.boite([0.0, 3.32, zs + 0.58], [1.30, 1.45, 0.95], "sy_noir", solide=True)
    p.boite([0.0, 3.20, zs + 0.58], [1.38, 0.12, 1.02], "sy_bleu")
    p.boite([0.0, 3.17, zs + 1.05], [1.38, 0.04, 0.06], "sy_jaune")
    for sx in (-1, 1):                                     # consoles sous la benne, scellées au mur
        p.barre([sx * 0.38, 3.18, zs + 0.95], [sx * 0.38, 2.35, zs + 0.06], 0.045, "sy_bleu")
        p.boite([sx * 0.38, 2.22, zs + 0.03], [0.16, 0.30, 0.06], "sy_noir")
    yh = toit(zs + 1.0) - 0.25                              # bras jaune qui descend du plafond
    p.barre([0.0, yh, zs + 1.9], [0.0, 5.25, zs + 0.75], 0.09, "sy_jaune")
    p.barre([0.0, 5.25, zs + 0.75], [0.0, 4.77, zs + 0.60], 0.07, "sy_jaune")
    lampes = [(-5.4, 1.0), (0.0, 1.8), (5.6, 1.0), (-5.0, 6.5), (4.6, 7.0)]
    p.lampes(lampes, 6.2)
    for x, z in lampes:
        p.barre([x, 6.2, z], [x, toit(z), z], 0.012, "sy_noir")
    # bloc des locaux derrière le fond : couloir de sortie au milieu, plafond bas ; les câbles passent au-dessus
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 1.0, sx * 1.15))
        p.mur(x0, x1, Z_HALLE + 0.25, 17.6, 0.0, 2.7, "sy_chaux")
    p.mur(-1.15, 1.15, Z_HALLE + 0.25, 17.6, 2.35, 2.5, "sy_chaux", solide=False)
    for z in (11.5, 15.5):
        p.boite([0.0, 2.28, z], [0.4, 0.06, 1.2], "sy_lampe")
    mur_troue(p, "x", zb - 0.25, zb, xg, mitoyen(zb), -2.0, 6.0, [(-1.0, 1.0, -2.0, 2.35)], "sy_ocre")
    for x0, x1 in ((xg, -v - 0.45), (-v + 0.45, v - 0.45), (v + 0.45, mitoyen(zb))):
        p.mur(x0, x1, zb - 0.25, zb, 6.0, toit(zb), "sy_ocre")
    # aile basse de la sortie, toit à 5 m (LiDAR)
    for x0, x1 in ((-4.3, -1.0), (1.0, 3.2)):
        p.mur(x0, x1, zb, 17.6, -3.0, 4.4, "sy_ocre")
    p.mur(-1.0, 1.0, 17.35, 17.6, 2.35, 4.4, "sy_ocre", solide=False)
    p.mur(-1.0, 1.0, zb, 17.6, -3.0, 0.0, "sy_sol")
    nappe(p, [(x, z, y + 0.25, y) for x, z, y in ((-4.8, zb, 4.75), (3.6, zb, 4.75), (3.6, 18.6, 4.35), (-4.8, 18.6, 4.35))], "sy_bois_brun", "sy_tole_claire")
    p.fen([-2.8, 1.0, 17.6], 90, 1, 1.0, 1.6, 1.2, cadre="sy_beton")
    porte_cadre(p, 17.62, 2.0, 2.3, "sy_bordeaux")
    p.texte([0.0, 2.75, 17.68], "TÉLÉPHÉRIQUES", 90.0, 0.26, SOMBRE, lumineux=False)
    p.mur(-1.6, 1.6, 17.6, 19.4, -3.0, 0.0, "sy_sol")
    # local de renvoi des tracteurs (« faute de place, renvoyés dans un petit local à l'extérieur ») : béton, portes et
    # volets bleus, deux poulies rouges, contrepoids dans sa fosse ; emprise et toit de la BD TOPO et du LiDAR
    x0, x1, z0, z1 = -6.1, 1.4, 22.7, 31.0

    def tl(z):
        return 4.45 - 0.30 * (z - z0)
    for a, b in ((x0, -1.35), (1.35, x1), (-0.35, 0.35)):
        p.mur(a, b, z0, z0 + 0.25, -3.0, tl(z0), "sy_beton")
    for a, b in ((-1.35, -0.35), (0.35, 1.35)):              # fentes des tracteurs
        p.mur(a, b, z0, z0 + 0.25, -3.0, 3.35, "sy_beton")
    p.mur(x0, x1, z1 - 0.25, z1, -3.0, tl(z1), "sy_beton")
    for a, b in ((x0, x0 + 0.25), (x1 - 0.25, x1)):
        pan(p, a, b, z0, z1, -3.0, tl(z0), tl(z1), "sy_beton", solide=True)
    nappe(p, [(x, z, tl(z) + 0.2, tl(z)) for x, z in ((x0 - 0.4, z0 - 0.4), (x1 + 0.4, z0 - 0.4), (x1 + 0.4, z1 + 0.4), (x0 - 0.4, z1 + 0.4))], "sy_beton", "sy_tole")
    p.boite([-3.4, 0.0, z0 - 0.04], [1.0, 2.1, 0.08], "sy_porte")
    for x in (x1 + 0.04, x0 - 0.04):
        p.boite([x, 1.0, 26.5], [0.08, 1.1, 1.8], "sy_porte")
    for sx in (-1, 1):
        p.append(dict(f="poulie", c=r2([sx * 0.7, 1.95, 25.0]), axe=[1, 0, 0], r=1.22, r_cable=1.22, rapport=-sx * 1.0, l=0.40, style="nervures",
                      m="sy_rouge", ligne=S2, cote=sx))
    p.append(dict(f="contrepoids", c=r2([0.0, -2.4, 26.3]), r=0.8, h=1.9, m="sy_beton", ligne=S2, brin="tracteur", cote=1, gain=1.0,
                  course=[-0.8, 0.8], haut=1.9))
    # tomme d'ancrage des porteurs, derrière le local : fût de béton où ils s'enroulent, chapeau et colliers
    xt, zt = 0.0, 37.0
    p.boite([xt, -3.0, zt], [8.0, 2.9, 8.0], "sy_beton", solide=True)
    p.cyl([xt, -0.1, zt], v - 0.03, 1.5, "sy_beton", solide=True)
    p.cyl([xt, 1.4, zt], v + 0.25, 0.14, "sy_beton", solide=True)
    for k in range(3):
        p.cyl([xt, 0.62 + 0.20 * k, zt], v + 0.02, 0.05, "sy_cable")
    for k in range(8):
        a = math.radians(45 * k + 20)
        p.boite([xt + (v + 0.05) * math.cos(a), 0.5, zt + (v + 0.05) * math.sin(a)], [0.14, 0.75, 0.16], "sy_noir", cap=round(-math.degrees(a), 1))
    sol_sommet(p)
    aller = [[0.0, 0.0, 0.4], [0.0, 0.0, 5.0], [0.0, 0.0, 12.0], [0.0, 0.0, 18.8], [2.4, -0.2, 21.0]]
    # (au départ du quai central, la benne de secours est devant : on part de derrière elle)
    aller[0][2] = 0.6
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du quai central au dehors, Sancy", pts=aller))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du dehors au quai central, Sancy", pts=aller[::-1]))
    a, m, b = s1_vers_s2(-3.0, 4.4), s1_vers_s2(0.0, 4.4), s1_vers_s2(0.0, 1.0)      # (derrière le portique du quai)
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du quai du Sancy II au quai de l'ancien", pts=[[0.0, 0.0, 5.2], [4.6, 0.0, 6.4], [round(a[0], 2), 0.0, round(a[1], 2)], [round(m[0], 2), 0.0, round(m[1], 2)],
                  [round(b[0], 2), 0.0, round(b[1], 2)]]))
    return dict(cle="sancy_tph_s2_amont", nom="Téléphérique du Sancy, gare amont", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


def gare_s1_amont():
    g = GARES["s1_amont"]
    p = P()
    v = g["voie"] / 2
    xg, xd, zf = X_ANCIEN, 5.3, 9.5
    he, hf = 11.4, 13.9                                        # égout, faîte

    def toit(x):
        return hf - (hf - he) * abs(x) / 5.3
    quais_amont(p, g, xg + 0.02, xd - 0.3, "sy_bleu")
    p.mur(xg + 0.02, xd - 0.3, Z_QUAI, zf + 0.3, -1.5, 0.0, "sy_quai")
    facade_amont(p, g, xg, xd, he, "sy_ocre", "sy_pierre")
    poteaux_quai(p, g, 6.6)
    p.mur(xd - 0.3, xd - 0.12, Z_NEZ + 0.3, zf, -14.0, he, "sy_ocre")
    p.mur(xd - 0.12, xd, Z_NEZ, zf, -14.0, he, "sy_pierre")
    # pignons : ocre sur le vide, tôle grise derrière (photos)
    for z, m in ((Z_NEZ, "sy_pierre"), (zf, "sy_tole_claire")):
        p.prisme(he - 0.02, [[xg, z, 0.03], [0.0, z, hf - he], [xd, z, 0.03], [xd, z + 0.28, 0.03], [0.0, z + 0.28, hf - he], [xg, z + 0.28, 0.03]], m)
    for sx in (-1, 1):
        xb = sx * (5.3 + (0.0 if sx < 0 else 0.6))
        nappe(p, [(x, z, toit(x) + 0.22, toit(x)) for x, z in ((0.0, Z_NEZ - 0.7), (xb, Z_NEZ - 0.7), (xb, zf + 0.6), (0.0, zf + 0.6))], "sy_orange", "sy_tole")
    p.mur(xg, xg + 0.2, Z_NEZ, zf, 11.0, he, "sy_ocre", solide=False)
    # fond : porte vers le couloir du restaurant ; en haut, sortie des porteurs sur leurs selles
    mur_troue(p, "x", zf, zf + 0.25, xg, xd, 0.0, 8.7, [(-1.0, 1.0, 0.0, 2.3)], "sy_ocre")
    mur_troue(p, "x", zf, zf + 0.25, xg, xd, 8.7, he, [(sx * v - 0.4, sx * v + 0.4, 9.0, 10.3) for sx in (-1, 1)], "sy_tole_claire")
    (_, ys), = trace("s1_amont", "porteur")[0]
    a = [(9.6 - 2.2 * math.sin(math.radians(t)), ys + 2.2 * math.cos(math.radians(t))) for t in range(24, -31, -6)]
    for sx in (-1, 1):
        p.boite([sx * v, 8.72, 9.6], [0.34, max(a[4][1] - 0.12 - 8.72, 0.2), 1.3], "sy_bleu")
        for k in range(len(a) - 1):
            p.barre([sx * v, a[k][1] - 0.075, a[k][0]], [sx * v, a[k + 1][1] - 0.075, a[k + 1][0]], 0.075, "sy_bleu")
    porte_cadre(p, zf - 0.04, 2.0, 2.3, "sy_bleu")
    p.texte([0.0, 2.55, zf - 0.1], "SORTIE  RESTAURANT", -90.0, 0.17, BLANC)
    # renvois jaunes des tracteurs dans leur charpente bleue (photos), contrepoids en cage au fond du quai
    (zr, yc), = trace("s1_amont", "tracteur")[0]
    for sx in (-1, 1):
        p.append(dict(f="poulie", c=r2([sx * v, yc, zr]), axe=[1, 0, 0], r=1.1, r_cable=1.1, rapport=-sx * 1.0, l=0.40, style="fenetres", m="sy_jaune",
                      ligne=S1, cote=sx))
        for dx in (-0.42, 0.42):
            p.boite([sx * v + dx, 0.0, zr], [0.14, yc + 0.1, 0.18], "sy_bleu", solide=True)
            p.boite([sx * v + dx, 0.0, zf - 0.5], [0.12, yc + 0.1, 0.12], "sy_bleu", solide=True)
            p.barre([sx * v + dx, yc, zr], [sx * v + dx, yc, zf], 0.07, "sy_bleu")
            p.barre([sx * v + dx, 0.2, zr], [sx * v + dx, yc - 1.4, zf - 0.5], 0.035, "sy_bleu")
        p.append(dict(f="contrepoids", c=r2([sx * v, 1.4, zr + 1.1]), r=0.36, h=1.5, m="sy_beton", ligne=S1, brin="tracteur", cote=sx, gain=1.0,
                      course=[-0.9, 0.9], haut=yc - 0.1))
    lampes = [(0.0, 1.0), (4.4, 1.0), (0.0, 6.5), (-3.6, 5.0)]
    p.lampes(lampes, 6.2)
    for x, z in lampes:
        p.barre([x, 6.2, z], [x, toit(x), z], 0.012, "sy_noir")
    # restaurant bas (toit à 5,5 m) : derrière la halle et à l'est, pierre sombre, larges fenêtres ; couloir dans l'axe
    x1, z1 = 11.6, 17.5
    p.mur(xg, -1.0, zf + 0.25, z1, -4.0, 5.0, "sy_pierre")
    p.mur(1.0, xd, zf + 0.25, z1, -4.0, 5.0, "sy_pierre")

    def rampant(x):                                            # (le toit descend vers l'est : photo de la façade)
        return 6.2 - 1.6 * (x - xd) / (x1 - xd)
    p.prisme(-8.0, [[xd, -0.6, 8.0 + rampant(xd)], [x1, -0.6, 8.0 + rampant(x1)], [x1, z1, 8.0 + rampant(x1)], [xd, z1, 8.0 + rampant(xd)]], "sy_pierre", solide=True)
    p.mur(-1.0, 1.0, zf + 0.25, z1, -4.0, 0.0, "sy_sol")
    p.mur(-1.0, 1.0, zf + 0.25, z1, 2.4, 5.0, "sy_chaux", solide=False)
    p.boite([0.0, 2.33, 13.6], [0.4, 0.06, 1.2], "sy_lampe")
    for sx in (-1, 1):
        p.boite([sx * 0.985, 0.0, (zf + 0.25 + z1) / 2], [0.03, 2.4, z1 - zf - 0.25], "sy_chaux")
    porte_cadre(p, z1 + 0.02, 2.0, 2.35, "sy_bordeaux")
    p.texte([0.0, 2.62, z1 + 0.06], "TÉLÉPHÉRIQUES", 90.0, 0.20, BLANC)
    p.mur(xg - 0.2, xd, zf + 0.25, z1 + 0.8, 5.0, 5.3, "sy_tole", solide=False)
    nappe(p, [(x, z, rampant(x) + 0.28, rampant(x)) for x, z in ((xd, -1.2), (x1 + 0.7, -1.2), (x1 + 0.7, z1 + 0.8), (xd, z1 + 0.8))], "sy_bois_brun", "sy_tole")
    p.fen([6.4, 0.9, z1], 90, 4, 2.4, 1.9, 1.5, cadre="sy_bois_brun")
    p.fen([x1, 0.9, 8.4], 0, 6, 2.8, 2.1, 1.5, cadre="sy_bois_brun")
    for y in (2.1, -0.9):                                      # deux rangées de fenêtres sur le vide (photo)
        p.fen([8.4, y, -0.6], 270, 2, 2.6, 2.2, 1.3, cadre="sy_bois_brun")
    p.texte([8.4, 3.4, z1 + 0.05], "RESTAURANT", 90.0, 0.34, BLANC)
    p.barre([10.6, 0.6, z1 + 0.3], [10.6, 6.6, z1 + 0.3], 0.18, "sy_galva")
    p.mur(-1.6, 1.6, z1, z1 + 1.6, -3.0, 0.0, "sy_sol")
    # terrasse à l'est (LiDAR : 1,4 m sous le quai) : dalle et garde-corps
    p.mur(x1, x1 + 7.5, 3.0, z1 + 1.0, -8.0, -1.35, "sy_sol")
    garde4(p, (x1 + 0.1, 3.1), (x1 + 7.4, 3.1), -1.35, "sy_bois_brun")
    garde4(p, (x1 + 7.4, 3.1), (x1 + 7.4, z1 + 0.9), -1.35, "sy_bois_brun")
    # tomme d'ancrage d'origine, colliers bleus, derrière le restaurant
    xt, zt = 0.0, 29.5
    p.cyl([xt, -4.0, zt], v - 0.03, 5.2, "sy_beton", solide=True)
    p.cyl([xt, 1.2, zt], v + 0.2, 0.12, "sy_beton", solide=True)
    for k in range(3):
        p.cyl([xt, 0.42 + 0.20 * k, zt], v + 0.02, 0.05, "sy_cable")
    for k in range(6):
        a = math.radians(60 * k + 10)
        p.boite([xt + (v + 0.05) * math.cos(a), 0.3, zt + (v + 0.05) * math.sin(a)], [0.14, 0.75, 0.18], "sy_bleu", cap=round(-math.degrees(a), 1))
    aller = [[0.0, 0.0, 0.4], [0.0, 0.0, 5.0], [0.0, 0.0, 12.0], [0.0, 0.0, z1 + 1.2], [-2.0, -0.2, z1 + 3.5]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du quai central au dehors, ancien", pts=aller))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="du dehors au quai central, ancien", pts=aller[::-1]))
    return dict(cle="sancy_tph_s1_amont", nom="Ancien téléphérique du Sancy, gare amont", x=g["nez"][0], z=g["nez"][1], y=g["y"],
                cap=cap_de(g["fond"]), pieces=p)


def pylone_s1():
    """Le piton du pylône de l'ancien téléphérique, relevé au LiDAR HD (pas de 1 m) : le relief à 25 m du jeu y est lissé,
    12 m trop bas — le pylône de 10 m y aurait été un pylône de 25 m."""
    d = json.loads((SOL_SOMMET.parent / "sancy_pylone_sol.json").read_text(encoding="utf-8"))
    n, pas = d["n"], d["pas"]
    c = (n - 1) * pas / 2
    p = P()
    p.append(dict(f="relief", c=[0.0, -80.0, 0.0], pas=pas, n=[n, n], h=[round(h + 80.0, 2) for h in d["h"]], m="sy_roche", m_plat="sy_neige", fondu=11.0,
                  percer=[-c, c, -c, c], solide=True))
    return dict(cle="sancy_tph_s1_pylone", nom="Piton du pylône de l'ancien téléphérique du Sancy", x=d["x"], z=d["z"], y=d["y"], cap=d["cap"], pieces=p)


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


def separer(pieces):
    """Plus deux faces de matières différentes dans le même plan (elles clignotent) : la plus petite des deux boîtes déborde de
    2 cm. Rend le nombre de faces déplacées."""
    tot = 0
    for _ in range(12):
        bs = [p for p in pieces if p["f"] == "boite" and p.get("vu", True) and not p.get("cap")]
        n = 0
        for i, a in enumerate(bs):
            for b in bs[i + 1:]:
                if a.get("m") == b.get("m"):
                    continue
                la, ha = [a["c"][0] - a["t"][0] / 2, a["c"][1], a["c"][2] - a["t"][2] / 2], [a["c"][0] + a["t"][0] / 2, a["c"][1] + a["t"][1], a["c"][2] + a["t"][2] / 2]
                lb, hb = [b["c"][0] - b["t"][0] / 2, b["c"][1], b["c"][2] - b["t"][2] / 2], [b["c"][0] + b["t"][0] / 2, b["c"][1] + b["t"][1], b["c"][2] + b["t"][2] / 2]
                for ax in range(3):
                    o = [k for k in range(3) if k != ax]
                    w = [min(ha[k], hb[k]) - max(la[k], lb[k]) for k in o]
                    if min(w) < 0.03 or w[0] * w[1] < 0.02:
                        continue
                    q = a if a["t"][0] * a["t"][1] * a["t"][2] < b["t"][0] * b["t"][1] * b["t"][2] else b
                    for s in (0, 1):
                        if abs((la, ha)[s][ax] - (lb, hb)[s][ax]) < 0.012:
                            q["t"][ax] = round(q["t"][ax] + 0.02, 3)
                            if ax == 1:
                                q["c"][1] = round(q["c"][1] - (0.02 if s == 0 else 0.0), 3)
                            else:
                                q["c"][ax] = round(q["c"][ax] + (0.01 if s else -0.01), 3)
                            n += 1
                            break
        tot += n
        if n == 0:
            break
    return tot


def ecrire(neufs, prefixe="sancy_tph_", matieres=None, pref_mat="sy_"):
    """Remplace dans le complément les seuls édifices `prefixe`* et matières `pref_mat`*, par édition du texte."""
    matieres = MATIERES if matieres is None else matieres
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
            if not str(e.get("cle", "")).startswith(prefixe):
                gardes.append(texte[i:j])
            i = j
        texte = texte[:et[0]] + "[\n  " + ",\n  ".join(gardes + lignes) + "\n ]" + texte[et[1]:]
    mt = _valeur(texte, "matieres")
    mats = ",\n  ".join('"%s": %s' % (k, json.dumps(v)) for k, v in matieres.items())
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
            if not k.startswith(pref_mat):
                gardes.append(texte[i:fin])
            i = fin
        texte = texte[:mt[0]] + "{\n  " + ",\n  ".join(gardes + [mats]) + "\n }" + texte[mt[1]:]
    json.loads(texte)
    COMPLEMENT.write_text(texte, encoding="utf-8")


REGLAGES = {S2: {}, S1: {}}


def regler():
    """Réglages des deux lignes (et du pylône de Charlannes) dans la table « cables », décalages des nez."""
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    c2, c1 = d["cables"][S2], d["cables"][S1]
    c2.update(porteurs_ancres=True, tension_h=520000, voie=6.0, arrivee_pente="les_deux", quai_bati="aval", quai_aval=1340.3,
              fond_porteur_aval=[[16.6]],
              fond_tracteur_aval=trace("s2_aval", "tracteur")[1])
    c1.update(voie=5.4, arrivee_pente="les_deux", quai_bati="aval", quai_aval=1340.7,
              fond_porteur_aval=trace("s1_aval", "porteur")[1], fond_tracteur_aval=trace("s1_aval", "tracteur")[1])
    c2.update(quai_bati="les_deux", quai_amont=1778.2, fond_porteur_amont=trace("s2_amont", "porteur")[1],
              # (du quai au local : les tracteurs se rapprochent de l'axe, 2,3 m, entre la selle et leurs poulies)
              fond_tracteur_amont=[q + [2.3] if len(q) > 1 and q[0] > 20.0 else q for q in trace("s2_amont", "tracteur")[1]])
    c1.update(quai_bati="les_deux", quai_amont=1778.2, fond_porteur_amont=trace("s1_amont", "porteur")[1],
              fond_tracteur_amont=trace("s1_amont", "tracteur")[1])
    c1.update(tension_h=520000, pylones="rivete_1936", sabot_pylone=5.6, alt_cables=[[0, 1730.0]], sols_pylones=[[1715.3, -0.40, -0.80]])
    for c in (c2, c1):
        c.pop("renvoi_tracteur_amont", None)
    # Charlannes : pylône encore debout au LiDAR (plancher 1149,8, flèche 1153 et plus, sol 1132) ; tracteur 0,55 m sous
    # le porteur, lui-même à 20 m du sol (fiche)
    d["cables"]["tph6_charlannes"].update(pylones="chevalet_1975", sabot_pylone=9.5, alt_cables=[[0, 1151.45]])
    g = d["gares_decalees"]
    g["reculs_amont"].pop(S2, None)
    g["reculs_amont"].pop(S1, None)
    g["avances_aval"].pop(S2, None)
    g["avances_aval"].pop(S1, None)
    for bout in ("aval", "amont"):
        x, z = GARES["s1_" + bout]["nez"]
        d["lignes_ajoutees"][S1][bout] = [round(45.535 - z / M_PAR_DEGRE, 7), round(2.81 + x / 77976.7026, 7)]
    # (écrit par édition du texte : le reste du complément garde sa mise en page)
    texte = COMPLEMENT.read_text(encoding="utf-8")
    # l'ancien : bouts de ligne aux nez de ses deux gares (LiDAR). « reculs_amont » ramène la gare vers l'aval : à 5,5 m il
    # arrêtait la cabine, ses câbles et ses portillons 11 m devant la halle, dans le vide
    for bout, nez in (("aval", GARES["s1_aval"]["nez"]), ("amont", GARES["s1_amont"]["nez"])):
        deb = texte.index('"%s": {' % S1, _valeur(texte, "lignes_ajoutees")[0])
        k = texte.index('"%s": [' % bout, deb)
        texte = texte[:k] + '"%s": [%.7f, %.7f' % (bout, 45.535 - nez[1] / M_PAR_DEGRE, 2.81 + nez[0] / 77976.7026) + texte[texte.index("]", k):]
    dec = json.JSONDecoder()
    for table, cles in (("cables", (S2, S1, "tph6_charlannes")), ("gares_decalees", ("avances_aval", "reculs_amont"))):
        for cle in cles:
            deb = _valeur(texte, table)[0]
            k = texte.index('"%s":' % cle, deb) + len(cle) + 3
            k += len(texte[k:]) - len(texte[k:].lstrip())
            _, fin = dec.raw_decode(texte, k)
            corps = ",\n".join("   %s: %s" % (json.dumps(c), json.dumps(v, ensure_ascii=False)) for c, v in d[table][cle].items())
            texte = texte[:k] + "{\n" + corps + "\n  }" + texte[fin:]
    if json.loads(texte) != d:
        raise SystemExit("complément mal réécrit")
    COMPLEMENT.write_text(texte, encoding="utf-8")


def main() -> None:
    regler()
    neufs = [gare_s2_aval(), gare_s1_aval(), gare_s2_amont(), gare_s1_amont(), pylone_s1()]
    for e in neufs:
        separer(e["pieces"])
    ecrire(neufs)
    for e in neufs:
        print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))


if __name__ == "__main__":
    main()
