"""Gare intermédiaire du Plan de l'Aiguille (téléphérique de l'Aiguille du Midi) : une seule gare pour l'arrivée du
premier tronçon et le départ du second, sur le palier commun du jeu (2 304 m).

Disposition d'après une vue éclatée et deux photographies (références hors dépôt, rien n'en est copié) :
- arrivée du tronçon 1 : bâtiment haut de béton gris clair, toit à un pan débordant à sous-face de bois rouge-brun ;
  grande baie ouverte sur les deux voies, passerelles d'entretien suspendues sur deux niveaux, arcs-guides en tube de
  part et d'autre de l'entrée, garde-corps turquoise au quai ; à gauche une échelle et un escalier extérieurs, à droite
  un mât d'antennes ;
- départ du tronçon 2 : bâtiment massif à bardage métallique gris beige à nervures, deux pignons triangulaires bruns
  (un par voie) et leur nacelle de visite, balcon filant à garde-corps turquoise, soubassement de béton clair ;
- entre les deux quais, au niveau bas : halle de correspondance, deux fosses de contrepoids ouvertes (on y voit
  descendre les contrepoids des porteurs du tronçon 1) ; au niveau haut, la salle des machines des DEUX tronçons, creuse,
  vitrée vers les quais, où l'on monte par un escalier à deux volées le long du mur est ; ses organes (poulies, arbres,
  contrepoids, qui tournent et se déplacent avec les câbles) sont posés par machinerie_plan_aiguille.py ; terrasse
  côté aval.
Mesuré : bouts des deux lignes et leurs axes (relevé de la carte, décalages du complément), niveau du palier (2 304 m).
ESTIMÉ : toutes les cotes des bâtiments (aucun plan), place des puits, de la machinerie, des passerelles, de la terrasse.
Le moteur ne pose que les quais (réglage « gare_batie » : « les_deux » pour les deux lignes) ; les deux halles restent
vides au gabarit des cabines et des câbles (câble à 7,9 m au-dessus du quai, chariot dessus), rien de plein entre les
quais, pour que la correspondance à pied reste libre.

Usage : python3 outils/complements/batisseurs/gare_plan_aiguille.py, puis gare_service_plan.py, interieur_gares_midi.py,
machinerie_plan_aiguille.py (dans cet ordre), puis outils/completer_station.py.
"""
import json
import math

from montenvers import COMPLEMENT, Pieces

T1 = "tph68_tph_plan_de_l_aiguille"      # arrive par le bout amont
T2 = "tph65_tph_aiguille_du_midi"        # part du bout aval
PALIER = 2304.0
# nez des gares dans le jeu (banc_altitude_gares, décalages compris) et sens « vers le fond de la gare »
NEZ1, FOND1 = (1524.4, 1469.1), (0.5267, 0.8501)
NEZ2, FOND2 = (1540.9, 1523.3), (-0.0662, -0.9978)
MAT = {"turquoise": {"c": [0.16, 0.56, 0.56], "rug": 0.5, "metal": 0.4}}
BETON_CLAIR, BARDAGE = "blanc_gris", "enduit_beige"
H_CABLE = 7.9                            # câble au-dessus du quai (téléphérique du jeu), chariot à 1,5 m au-dessus
# salle des machines (repère du départ du tronçon 2) : plancher (dessus de la dalle), plafond, façade vitrée, fond, murs
Y_SALLE, H_SALLE, Z_SALLE0, Z_SALLE1, X_SALLE = 12.5, 8.0, 16.2, 41.0, 14.5
# fosses des contrepoids des porteurs du tronçon 1, du côté du tronçon 2 : dans l'axe de chaque porteur du tronçon 1
# prolongé à travers la halle (PUITS, plus bas) ; 17 m de course ; les porteurs du tronçon 2 sont scellés, sans fosse ouverte
X_PORTEUR1, Z_PUITS, R_PUITS, PROF_PUITS = 4.0 - 0.2914, 24.0, 2.0, 24.0
# escalier de la salle des machines : deux volées de 25 marches (0,25 × 0,5 m) le long du mur est, palier au fond
ESC_Z0, ESC_Z1, ESC_XA, ESC_XB, ESC_L = 18.0, 30.5, 14.75, 13.55, 1.1
TREMIE = (ESC_XB - 0.65, ESC_XB + 0.65, ESC_Z0, 25.0)              # ouverture de la dalle au-dessus de la seconde volée


def cap_de(fond) -> float:
    """Cap tel que +z de l'édifice suive `fond` (vers le fond de la gare) et +x aille en travers."""
    return round(math.degrees(math.atan2(-fond[0], fond[1])), 2)


def du_local(o, cap, q):
    a = math.radians(cap)
    return (o[0] + q[0] * math.cos(a) - q[1] * math.sin(a), o[1] + q[0] * math.sin(a) + q[1] * math.cos(a))


def vers_local(o, cap, p):
    a = math.radians(cap)
    dx, dz = p[0] - o[0], p[1] - o[1]
    return (dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a))


class P(Pieces):
    def barre(self, a, b, r=0.08, m="acier_sombre"):
        self.append(dict(f="barre", c=[round(v, 2) for v in a], b=[round(v, 2) for v in b], r=r, m=m))

    def dalle(self, x0, x1, z0, z1, y, ep, m, trous=()):
        """Dalle de x0..x1, z0..z1, base en y, percée des rectangles `trous` (x0, x1, z0, z1) : découpée en boîtes."""
        xs = sorted({x0, x1, *[v for t in trous for v in t[:2] if x0 < v < x1]})
        zs = sorted({z0, z1, *[v for t in trous for v in t[2:] if z0 < v < z1]})
        for xa, xb in zip(xs, xs[1:]):
            za = None
            for zc, zd in zip(zs, zs[1:]):
                plein = not any(t[0] <= (xa + xb) / 2 <= t[1] and t[2] <= (zc + zd) / 2 <= t[3] for t in trous)
                if plein and za is None:
                    za = zc
                if za is not None and (not plein or zd == zs[-1]):
                    zf = zd if plein else zc
                    self.boite([(xa + xb) / 2, y, (za + zf) / 2], [xb - xa, ep, zf - za], m)
                    za = None

    def garde_plein(self, a, b, y, m="turquoise"):
        """Garde-corps droit qui ARRÊTE (panneau plein de 1 m, lisse) : bord d'une trémie, d'un palier."""
        dx, dz = b[0] - a[0], b[1] - a[1]
        cap = -math.degrees(math.atan2(dx, dz))
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        self.boite([mx, y + 1.0, mz], [0.06, 0.06, math.hypot(dx, dz)], m, cap=cap, solide=False)
        self.boite([mx, y, mz], [0.05, 1.0, math.hypot(dx, dz)], "verre", cap=cap)

    def volee(self, x, z0, z1, y0, n, l, m="beton"):
        """Volée PLEINE (on y marche) le long de z, de z0 vers z1, n marches montant de y0 ; mains courantes."""
        pas, h = (z1 - z0) / n, 0.25
        for k in range(n):
            self.boite([x, y0 + k * h, z0 + (k + 0.5) * pas], [l, h, abs(pas) + 0.02], m)
        for s in (-1, 1):
            self.barre([x + s * l / 2, y0 + 1.05, z0], [x + s * l / 2, y0 + n * h + 1.05, z1], 0.03, "galva")

    def escalier(self, x, z0, z1, y0, y1, l=1.2, m="acier_sombre"):
        """Volée droite le long de z, de (z0, y0) à (z1, y1), marches de 0,3 m au plus, limons en barre."""
        n = max(2, int(math.ceil(abs(y1 - y0) / 0.3)))
        for k in range(n):
            u = (k + 0.5) / n
            self.boite([x, y0 + (y1 - y0) * (k + 1) / n - 0.06, z0 + (z1 - z0) * u], [l, 0.06, abs(z1 - z0) / n + 0.05], m,
                       solide=False)
        for s in (-1, 1):
            self.barre([x + s * l / 2, y0 + 1.0, z0], [x + s * l / 2, y1 + 1.0, z1], 0.03)


def t1_vers_t2(q):
    """Point (x, z) du repère de l'arrivée du tronçon 1 → repère du départ du tronçon 2."""
    return vers_local(NEZ2, cap_de(FOND2), du_local(NEZ1, cap_de(FOND1), q))


def _puits():
    """Fosses : {côté du porteur du tronçon 1 (x de son édifice, ± 1) : ((x, z) repère T1, (x, z) repère T2)}, là où
    chaque porteur prolongé coupe z = Z_PUITS du repère du tronçon 2."""
    r = {}
    for sx in (-1, 1):
        a, b = t1_vers_t2((sx * X_PORTEUR1, 0.0)), t1_vers_t2((sx * X_PORTEUR1, 1.0))
        z1 = (Z_PUITS - a[1]) / (b[1] - a[1])
        r[sx] = ((sx * X_PORTEUR1, round(z1, 3)), tuple(round(v, 3) for v in t1_vers_t2((sx * X_PORTEUR1, z1))))
    return r


PUITS = _puits()


def arrivee_t1() -> dict:
    """Bâtiment d'arrivée du tronçon 1 : repère de sa gare (nez en 0, +z vers le fond, voies à ± 4 m)."""
    p = P()
    L, D, H = 13.0, 9.0, 15.5           # longueur jusqu'à la halle de correspondance, demi-largeur, égout du toit
    HAUT = H + 2.2                     # toit à un pan, haut vers la ligne
    # (le mur de droite est serré contre le quai : la ligne de service passe à 11,2 m de l'axe, nacelles jusqu'à 8,7 m)
    MUR = {-1: -D - 0.3, 1: 7.9}
    for s in (-1, 1):
        # murs latéraux de béton clair, montants de façade
        p.boite([MUR[s], -1.5, L / 2 - 0.5], [0.6, H + 1.5, L + 1.0], BETON_CLAIR)
        p.boite([MUR[s], H, L / 2 - 0.5], [0.6, 1.2, L + 1.0], BETON_CLAIR)
        p.boite([s * (D + 1.1) if s < 0 else 8.0, -1.5, -0.5], [1.6 if s < 0 else 0.9, HAUT + 1.0, 1.4], BETON_CLAIR)
        # garde-corps turquoise au bord du quai, de part et d'autre des voies
        p.garde_droit((s * 7.0, -0.8), (s * 7.0, 10.0), 0.0, "turquoise")
        # (guides d'entrée : panneaux cintrés posés par le moteur, réglage « guide_amont »)
    # passerelles d'entretien suspendues au-dessus de la baie, deux niveaux, garde-corps (au-dessus des chariots)
    # (photo : un poteau rond au milieu de la baie, une nacelle centrale et deux nacelles plus basses au-dessus des voies)
    p.barre([0, -1.5, -1.6], [0, HAUT - 0.5, -1.6], 0.16, "galva")
    for y in (9.0, 10.2):
        p.cyl([0.35, y, -1.9], 0.32, 0.12, "blanc_gris", solide=False)
    for x0, x1, y, z0, z1 in ((-2.6, 2.6, 10.9, -2.6, 3.6), (-6.4, -2.6, 10.3, -2.2, 2.2), (2.6, 6.4, 10.3, -2.2, 2.2), (-7.4, 7.0, 13.2, 3.6, 6.4)):
        p.boite([(x0 + x1) / 2, y, (z0 + z1) / 2], [x1 - x0, 0.10, z1 - z0], "galva", solide=False)
        for zz in (z0, z1):
            for h in (0.0, 0.55, 1.1):
                p.barre([x0, y + h, zz], [x1, y + h, zz], 0.035, "galva")
            n = max(2, round((x1 - x0) / 1.9))
            for k in range(n + 1):
                x = x0 + (x1 - x0) * k / n
                p.barre([x, y - 0.5, zz], [x, y + 1.1, zz], 0.04, "galva")
                if k < n:
                    p.barre([x, y - 0.5, zz], [x + (x1 - x0) / n, y, zz], 0.03, "galva")
            p.barre([x0, y - 0.5, zz], [x1, y - 0.5, zz], 0.05, "galva")
        for xx in (x0, x1):
            p.barre([xx, y + 1.1, z0], [xx, y + 1.1, z1], 0.035, "galva")
            for zz in (z0 + 0.3, z1 - 0.3):
                p.barre([xx, y, zz], [xx, HAUT - 0.9, zz], 0.05, "galva")
    # fermes sous le toit
    for z in (-1.6, 3.0, 8.0, 12.0):
        p.boite([-0.6, HAUT - 0.95 - 2.2 * (z + 3.0) / 16.0, z], [2 * D - 0.6, 0.35, 0.22], "acier_gris", solide=False)
    for s in (-1, 1):
        # poutres des sabots au-dessus de chaque voie
        p.barre([s * 4.0, H_CABLE + 2.2, -1.0], [s * 4.0, H_CABLE + 2.2, 11.0], 0.2)
    # toit à un pan débordant de 3 m vers la ligne, sous-face de bois rouge-brun, rive sombre
    for k in range(4):
        z0, z1 = -3.0 + k * (L + 3.0) / 4, -3.0 + (k + 1) * (L + 3.0) / 4
        y = HAUT - (HAUT - H) * (k + 0.5) / 4
        p.boite([0, y, (z0 + z1) / 2], [2 * D + 3.2, 0.35, z1 - z0 + 0.3], "tole_sombre")
        p.boite([0, y - 0.2, (z0 + z1) / 2], [2 * D + 3.0, 0.2, z1 - z0 + 0.3], "bois_rouge", solide=False)
    p.boite([0, HAUT - 0.5, -3.1], [2 * D + 3.4, 0.8, 0.25], "brun_sombre", solide=False)
    # à gauche (vu de la ligne, -x) : échelle à crinoline et escalier extérieur métalliques le long du mur
    xg = -(D + 1.6)
    for s in (-1, 1):
        p.barre([xg, 0.0, 1.5 + s * 0.25], [xg, HAUT, 1.5 + s * 0.25], 0.03, "galva")
    for k in range(0, int(HAUT / 0.3), 1):
        p.barre([xg, 0.3 * k, 1.25], [xg, 0.3 * k, 1.75], 0.02, "galva")
    p.escalier(xg - 0.6, 3.0, 8.0, 0.0, 4.5)
    p.escalier(xg - 0.6, 8.6, 3.6, 4.5, 9.0)
    p.boite([xg - 0.6, 4.4, 8.3], [1.2, 0.1, 0.8], "galva", solide=False)
    p.boite([xg - 0.6, 8.9, 3.3], [1.2, 0.1, 0.8], "galva", solide=False)
    # à droite : mât d'antennes en treillis sur le toit, paraboles (disques) et panneaux
    xm = 8.0
    for dz in (0.0, 0.6):
        p.barre([xm, H, 6.0 + dz], [xm, HAUT + 5.0, 6.0 + dz], 0.05, "galva")
    for y in (HAUT + 1.0, HAUT + 2.5):
        p.cyl([xm + 0.5, y, 6.3], 0.45, 0.15, "blanc_gris", solide=False)
    p.boite([xm + 0.2, HAUT + 3.2, 6.3], [0.3, 1.4, 0.5], "blanc_gris", solide=False)
    return p


def depart_t2() -> list:
    """Bâtiment de départ du tronçon 2, halle de correspondance, machinerie, puits, terrasse : repère de sa gare (nez en
    0, +z vers le fond, voies à ± 10 m)."""
    p = P()
    D, H, F = 15.5, 12.0, 41.0         # demi-largeur, plafond de la halle basse, fond de la halle de correspondance
    for s in (-1, 1):
        # murs latéraux : soubassement de béton clair, bardage nervuré au-dessus
        # (à l'ouest, baie de z = 15 à 35 m : la ligne de service la traverse de biais, gare_service_plan.py)
        for z0, z1 in (((-1.0, F),) if s > 0 else ((-1.0, 15.0), (35.0, F))):
            p.boite([s * (D + 0.3), -1.5, (z0 + z1) / 2], [0.6, 4.5, z1 - z0], BETON_CLAIR)
            p.boite([s * (D + 0.3), 3.0, (z0 + z1) / 2], [0.6, H - 3.0, z1 - z0], BARDAGE)
        if s < 0:
            p.boite([s * (D + 0.3), 7.3, 25.0], [0.6, H - 7.3, 20.0], BARDAGE)
        p.fenetres([s * (D + 0.62), 3.0, (F - 1.0) / 2], 0.0 if s > 0 else 180.0, 60, 0.68, 0.06, H - 3.0, "galva",
                   saillie=0.05)
        # pignon triangulaire vitré au-dessus de chaque voie, toit à deux pans dans l'axe de la voie
        xv = s * 10.0
        p.toit([xv + s * 0.2, H, 7.0], [11.4, 4.6, 17.0], [5.7, 0.0], BARDAGE)
        p.toit([xv + s * 0.2, H, -1.60], [11.9, 4.8, 0.30], [5.95, 0.0], "brun_sombre", solide=False)
        p.toit([xv + s * 0.2, H + 0.1, -1.80], [10.2, 4.1, 0.12], [5.1, 0.0], BARDAGE, solide=False)
        p.boite([xv + s * 0.2, H - 0.3, 7.0], [11.4, 0.3, 17.0], BETON_CLAIR, solide=False)
        # nacelle de visite dans la baie, sous le pignon, au-dessus du chariot (photo)
        p.boite([xv, 10.6, 0.2], [6.4, 0.10, 2.0], "galva", solide=False)
        for zz in (-0.8, 1.2):
            for h in (0.55, 1.1):
                p.barre([xv - 3.2, 10.6 + h, zz], [xv + 3.2, 10.6 + h, zz], 0.035, "galva")
            for k in range(5):
                p.barre([xv - 3.2 + 1.6 * k, 10.6, zz], [xv - 3.2 + 1.6 * k, 11.7, zz], 0.035, "galva")
    # corps central entre les deux voies (|x| < 6 m : les cabines passent à ± 10 m, ± 3 m), sur poteaux : le milieu du
    # quai reste libre dessous (on y marche, hauteur 3,2 m) ; dalle de béton clair, étage bardé et vitré
    for x in (-5.4, 5.4):
        for z in (0.0, 14.0):
            p.boite([x, 0.0, z], [0.5, 3.2, 0.5], BETON_CLAIR)
    p.boite([0, 3.2, 7.0], [11.6, 0.4, 16.0], BETON_CLAIR)
    p.boite([0, 3.6, 7.0], [11.6, H - 3.6, 16.0], BARDAGE)
    p.fenetres([0, 4.6, -1.0], -90.0, 3, 3.4, 2.6, 2.2, "vitre", cadre="acier_sombre", saillie=0.1)
    p.boite([0, H, 7.2], [10.4, 0.35, 16.6], "neige", solide=False)          # toit plat enneigé entre les pignons (photo)
    p.boite([0, H - 0.5, -1.2], [10.0, 0.95, 0.35], "brun_sombre", solide=False)
    # balcon filant devant le corps central, garde-corps turquoise
    p.boite([0, 3.2, -2.3], [11.6, 0.4, 2.6], BETON_CLAIR)
    p.garde_droit((-5.8, -3.5), (5.8, -3.5), 3.6, "turquoise")
    for s in (-1, 1):
        p.garde_droit((s * 5.8, -3.5), (s * 5.8, -1.0), 3.6, "turquoise")
        # quais : garde-corps turquoise le long du bord extérieur
        p.garde_droit((s * 14.0, -0.5), (s * 14.0, 15.0), 0.0, "turquoise")
    # plafond de la halle basse, au-dessus des câbles et des chariots
    # (dalle percée de la trémie de l'escalier : c'est aussi le plancher de la salle des machines)
    p.dalle(-(D + 0.6), D + 0.6, 16.0, F, H, 0.5, BETON_CLAIR, [TREMIE])
    # halle de correspondance : sol au niveau des quais, mur du fond ouvert vers l'arrivée du tronçon 1
    puits = [(PUITS[s][1][0] - R_PUITS, PUITS[s][1][0] + R_PUITS, Z_PUITS - R_PUITS, Z_PUITS + R_PUITS) for s in (1, -1)]
    p.dalle(-D, D, 16.0, F, -0.6, 0.6, "beton", puits)
    # (baie des nacelles de la ligne de service dans ce mur, x de -11,4 à -2,8 m : elles la passent de biais, plancher
    # presque au ras du sol ; linteau à 6 m)
    p.boite([-14.2, -1.5, F + 0.3], [5.6, 4.5, 0.6], BETON_CLAIR)
    p.boite([-14.2, 3.0, F + 0.3], [5.6, 3.0, 0.6], BARDAGE)
    p.boite([-9.7, 6.0, F + 0.3], [14.6, H - 6.0, 0.6], BARDAGE)
    p.boite([-2.6, -1.5, F + 0.3], [0.4, 7.5, 0.6], BETON_CLAIR)
    # deux puits de contrepoids sous la halle, OUVERTS : cuvelage de seize voussoirs (faces vues du dedans), fond,
    # parapet carré de 1 m ; le relief de la station n'y est pas dessiné (percement) ; les contrepoids et
    # leurs câbles sont des pièces de machinerie_plan_aiguille.py
    for s in (1, -1):
        c = [PUITS[s][1][0], 0.0, Z_PUITS]
        for k in range(16):
            a = 2 * math.pi * (k + 0.5) / 16
            p.append(dict(f="boite", c=[round(c[0] + (R_PUITS + 0.2) * math.cos(a), 2), -PROF_PUITS, round(c[2] + (R_PUITS + 0.2) * math.sin(a), 2)],
                          t=[0.4, PROF_PUITS - 0.6, round(2 * (R_PUITS + 0.4) * math.tan(math.pi / 16) + 0.02, 2)], m="beton",
                          cap=round(math.degrees(a), 2), solide=False))
        p.boite([c[0], -PROF_PUITS - 0.4, c[2]], [2 * R_PUITS + 1.0, 0.4, 2 * R_PUITS + 1.0], "beton", solide=False)
        for dx, dz, lx, lz in ((0, -1, 2 * R_PUITS + 0.6, 0.3), (0, 1, 2 * R_PUITS + 0.6, 0.3), (-1, 0, 0.3, 2 * R_PUITS), (1, 0, 0.3, 2 * R_PUITS)):
            p.boite([c[0] + dx * (R_PUITS + 0.15), -0.6, c[2] + dz * (R_PUITS + 0.15)], [lx, 1.6, lz], BETON_CLAIR)
    # (un seul volume pour les deux puits : le relief de la station compte ses volumes percés)
    xp = sorted(PUITS[s][1][0] for s in (-1, 1))
    p.append(dict(f="percement", c=[round((xp[0] + xp[1]) / 2, 2), -PROF_PUITS - 0.5, Z_PUITS],
                  t=[round(xp[1] - xp[0] + 2 * R_PUITS + 1.2, 2), PROF_PUITS + 1.0, 2 * R_PUITS + 1.2]))
    # escalier de la salle des machines, plein (on y marche) : première volée contre le mur est, palier, seconde volée
    # en retour qui débouche dans la salle par la trémie de la dalle ; garde-corps autour de la trémie
    p.volee(ESC_XA, ESC_Z0, ESC_Z1, 0.0, 25, ESC_L)
    p.boite([(ESC_XA + ESC_XB) / 2, 6.0, ESC_Z1 + 0.8], [ESC_XA - ESC_XB + ESC_L, 0.25, 1.6], "beton")
    p.volee(ESC_XB, ESC_Z1, ESC_Z0, 6.25, 25, ESC_L)
    p.garde_plein((ESC_XB - 0.6, ESC_Z1 + 1.55), (ESC_XA + 0.5, ESC_Z1 + 1.55), 6.25)
    p.garde_plein((ESC_XB - 0.6, ESC_Z1), (ESC_XB - 0.6, ESC_Z1 + 1.55), 6.25)
    p.garde_plein((TREMIE[0] - 0.05, TREMIE[2] + 1.0), (TREMIE[0] - 0.05, TREMIE[3] + 0.05), Y_SALLE)
    p.garde_plein((TREMIE[0] - 0.05, TREMIE[3] + 0.05), (TREMIE[1] + 0.05, TREMIE[3] + 0.05), Y_SALLE)
    p.garde_plein((TREMIE[1] + 0.05, TREMIE[2] + 1.0), (TREMIE[1] + 0.05, TREMIE[3] + 0.05), Y_SALLE)
    # niveau haut : salle des machines des deux tronçons au-dessus de la halle de correspondance — creuse : murs bardés,
    # toit, allège et grande façade vitrée vers les quais ; au fond, une baie laisse entrer les tracteurs du tronçon 1
    zm0, zm1, hm, xs = Z_SALLE0, Z_SALLE1, H_SALLE, X_SALLE
    for s in (-1, 1):
        p.boite([s * xs, Y_SALLE, (zm0 + zm1) / 2], [0.3, hm, zm1 - zm0], BARDAGE)
    for x0, x1 in ((-xs, -0.5), (3.0, xs)):
        p.boite([(x0 + x1) / 2, Y_SALLE, zm1], [x1 - x0, hm, 0.3], BARDAGE)
    # (la baie du fond : un bow-window vitré sur console, où monte le second tracteur du tronçon 1, hors de la halle)
    p.boite([1.25, H, zm1 + 1.1], [3.8, 0.5, 2.2], BETON_CLAIR)
    p.boite([1.25, Y_SALLE, zm1 + 2.1], [3.8, 4.2, 0.08], "verre")
    for x in (-0.6, 3.1):
        p.boite([x, Y_SALLE, zm1 + 1.1], [0.08, 4.2, 2.2], "verre")
    p.boite([1.25, Y_SALLE + 4.2, zm1 + 1.1], [3.9, 0.2, 2.4], "tole_sombre")
    p.boite([1.25, Y_SALLE + 4.2, zm1], [3.5, hm - 4.2, 0.3], BARDAGE)
    p.boite([0, Y_SALLE + hm, (zm0 + zm1) / 2], [2 * xs + 1.0, 0.4, zm1 - zm0 + 1.0], "tole_sombre")
    p.boite([0, Y_SALLE, zm0 - 0.1], [2 * xs, 1.1, 0.2], BETON_CLAIR)
    p.boite([0, Y_SALLE + 1.1, zm0 - 0.05], [2 * xs, hm - 1.1, 0.08], "verre")
    for x in (-xs, -7.25, 0.0, 7.25, xs):
        p.boite([x, Y_SALLE + 1.1, zm0 - 0.1], [0.18, hm - 1.1, 0.18], "acier_sombre", solide=False)
    for x in (-9.0, -3.0, 3.0, 9.0):
        for z in (20.0, 27.0, 34.0):
            p.boite([x, Y_SALLE + hm - 0.12, z], [0.3, 0.1, 3.6], "eclairage", solide=False)
    # terrasse côté aval (vers la vallée, -x) : dalle, garde-corps turquoise
    p.boite([-(D + 6.0), -1.2, 30.0], [12.0, 1.2, 20.0], BETON_CLAIR)
    p.garde_droit((-(D + 12.0), 20.0), (-(D + 12.0), 40.0), 0.0, "turquoise")
    p.garde_droit((-(D + 12.0), 20.0), (-(D + 9.2), 20.0), 0.0, "turquoise")
    p.garde_droit((-(D + 12.0), 40.0), (-(D + 0.6), 40.0), 0.0, "turquoise")
    return p


SOURCE = (" Gare intermédiaire du Plan de l'Aiguille : deux bâtiments sur le palier commun (arrivée du tronçon 1 en béton"
          " clair à toit à un pan et sous-face de bois, passerelles d'entretien, arcs-guides, échelle, escalier et mât"
          " d'antennes ; départ du tronçon 2 en bardage nervuré gris beige à deux pignons, balcon filant)"
          ", halle de correspondance entre les quais, deux puits de contrepoids, machinerie"
          " du tronçon 2 à l'étage, terrasse côté aval ; d'après une vue éclatée et deux photographies (références hors"
          " dépôt) ; toutes les cotes ESTIMÉES ; quais du moteur inchangés.")


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    neufs = []
    for cle, nom, nez, fond, pieces in (
            ("gare_plan_aiguille_t1", "Plan de l'Aiguille — arrivée du premier tronçon", NEZ1, FOND1, arrivee_t1()),
            ("gare_plan_aiguille_t2", "Plan de l'Aiguille — départ du second tronçon", NEZ2, FOND2, depart_t2())):
        neufs.append(dict(cle=cle, nom=nom, x=nez[0], z=nez[1], y=PALIER, cap=cap_de(fond), pieces=list(pieces)))
    cles = {e["cle"] for e in neufs}
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") not in cles] + neufs
    for ligne in (T1, T2):
        d.setdefault("cables", {}).setdefault(ligne, {})["gare_batie"] = "les_deux"
    if SOURCE not in d.get("sources", ""):
        d["sources"] = d.get("sources", "") + SOURCE
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
    for e in neufs:
        print("%-24s %3d pièces, cap %.2f°" % (e["cle"], len(e["pieces"]), e["cap"]))


if __name__ == "__main__":
    main()
