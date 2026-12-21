"""Gare intermédiaire du Plan de l'Aiguille (téléphérique de l'Aiguille du Midi) : une seule gare pour l'arrivée du
premier tronçon et le départ du second, sur le palier commun du jeu (2 304 m).

Disposition d'après une vue éclatée et deux photographies (références hors dépôt, rien n'en est copié) :
- arrivée du tronçon 1 : bâtiment haut de béton gris clair, toit à un pan débordant à sous-face de bois rouge-brun ;
  grande baie ouverte sur les deux voies, passerelles d'entretien suspendues sur deux niveaux, arcs-guides en tube de
  part et d'autre de l'entrée, garde-corps turquoise au quai ; à gauche une échelle et un escalier extérieurs, à droite
  un mât d'antennes ;
- départ du tronçon 2 : bâtiment massif à bardage métallique gris beige à nervures, deux pignons triangulaires vitrés
  (un par voie), balcon filant à garde-corps turquoise, soubassement de béton clair ; devant, la poutre de sortie des
  câbles (le « V » orange) ;
- entre les deux quais, au niveau bas : halle de correspondance, escalier et passerelle, deux puits de contrepoids
  qui descendent sous la gare ; au niveau haut, la machinerie du tronçon 2 (poulies motrices, moteurs) ; terrasse
  côté aval.
Mesuré : bouts des deux lignes et leurs axes (relevé de la carte, décalages du complément), niveau du palier (2 304 m).
ESTIMÉ : toutes les cotes des bâtiments (aucun plan), place des puits, de la machinerie, des passerelles, de la terrasse.
Le moteur ne pose que les quais (réglage « gare_batie » : « les_deux » pour les deux lignes) ; les deux halles restent
vides au gabarit des cabines et des câbles (câble à 7,9 m au-dessus du quai, chariot dessus), rien de plein entre les
quais, pour que la correspondance à pied reste libre.

Usage : python3 outils/complements/batisseurs/gare_plan_aiguille.py (puis outils/completer_station.py).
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
BETON_CLAIR, BARDAGE, ORANGE = "blanc_gris", "enduit_beige", "toile_orange"
H_CABLE = 7.9                            # câble au-dessus du quai (téléphérique du jeu), chariot à 1,5 m au-dessus


def cap_de(fond) -> float:
    """Cap tel que +z de l'édifice suive `fond` (vers le fond de la gare) et +x aille en travers."""
    return round(math.degrees(math.atan2(-fond[0], fond[1])), 2)


def vers_local(o, cap, p):
    a = math.radians(cap)
    dx, dz = p[0] - o[0], p[1] - o[1]
    return (dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a))


class P(Pieces):
    def barre(self, a, b, r=0.08, m="acier_sombre"):
        self.append(dict(f="barre", c=[round(v, 2) for v in a], b=[round(v, 2) for v in b], r=r, m=m))

    def escalier(self, x, z0, z1, y0, y1, l=1.2, m="acier_sombre"):
        """Volée droite le long de z, de (z0, y0) à (z1, y1), marches de 0,3 m au plus, limons en barre."""
        n = max(2, int(math.ceil(abs(y1 - y0) / 0.3)))
        for k in range(n):
            u = (k + 0.5) / n
            self.boite([x, y0 + (y1 - y0) * (k + 1) / n - 0.06, z0 + (z1 - z0) * u], [l, 0.06, abs(z1 - z0) / n + 0.05], m,
                       solide=False)
        for s in (-1, 1):
            self.barre([x + s * l / 2, y0 + 1.0, z0], [x + s * l / 2, y1 + 1.0, z1], 0.03)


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
        # arcs-guides : tube courbe (trois segments) qui reçoit la cabine de chaque côté de l'entrée
        pts = [(s * 7.6, 0.6, 0.0), (s * 7.4, 3.6, -2.4), (s * 6.9, 6.0, -4.2), (s * 6.4, 7.2, -5.4)]
        for a, b in zip(pts, pts[1:]):
            p.barre(a, b, 0.11, "galva")
        p.barre([s * 7.6, 0.0, 0.0], [s * 7.6, 0.6, 0.0], 0.11, "galva")
    # passerelles d'entretien suspendues au-dessus de la baie, deux niveaux, garde-corps (au-dessus des chariots)
    for y, z0, z1 in ((10.6, 0.5, 4.5), (13.2, 2.5, 7.5)):
        p.boite([-0.6, y, (z0 + z1) / 2], [16.2, 0.12, z1 - z0], "galva", solide=False)
        for zz in (z0, z1):
            p.barre([-(D - 0.3), y + 1.1, zz], [7.5, y + 1.1, zz], 0.035, "galva")
        for x in (-(D - 0.3), -3.0, 3.0, 7.5):
            p.barre([x, y, (z0 + z1) / 2], [x, HAUT - 0.4, (z0 + z1) / 2], 0.05, "galva")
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
        p.toit([xv, H, 7.0], [9.0, 4.2, 17.0], [4.5, 0.0], BARDAGE)
        p.toit([xv, H, -1.1], [8.4, 3.9, 0.15], [4.2, 0.0], "vitre", solide=False)
        p.boite([xv, H - 0.3, 7.0], [9.0, 0.3, 17.0], BETON_CLAIR, solide=False)
        # « V » orange : poutre de sortie des câbles, en tête de façade au-dessus de chaque voie (vue éclatée : V posé
        # sur le haut du bâtiment, côté tronçon 2), deux bras ouverts vers le haut et une lisse entre leurs pointes
        for dx in (-1, 1):
            p.barre([xv, H + 0.2, -1.6], [xv + dx * 3.4, H + 5.4, -2.6], 0.3, ORANGE)
        p.barre([xv - 3.4, H + 5.4, -2.6], [xv + 3.4, H + 5.4, -2.6], 0.22, ORANGE)
        p.boite([xv, H - 0.6, -1.6], [1.4, 0.8, 1.2], ORANGE, solide=False)
    # corps central entre les deux voies (|x| < 6 m : les cabines passent à ± 10 m, ± 3 m), sur poteaux : le milieu du
    # quai reste libre dessous (on y marche, hauteur 3,2 m) ; dalle de béton clair, étage bardé et vitré
    for x in (-5.4, 5.4):
        for z in (0.0, 14.0):
            p.boite([x, 0.0, z], [0.5, 3.2, 0.5], BETON_CLAIR)
    p.boite([0, 3.2, 7.0], [11.6, 0.4, 16.0], BETON_CLAIR)
    p.boite([0, 3.6, 7.0], [11.6, H - 3.6, 16.0], BARDAGE)
    p.fenetres([0, 4.6, -1.0], -90.0, 3, 3.4, 2.6, 2.2, "vitre", cadre="acier_sombre", saillie=0.1)
    # balcon filant devant le corps central, garde-corps turquoise
    p.boite([0, 3.2, -2.3], [11.6, 0.4, 2.6], BETON_CLAIR)
    p.garde_droit((-5.8, -3.5), (5.8, -3.5), 3.6, "turquoise")
    for s in (-1, 1):
        p.garde_droit((s * 5.8, -3.5), (s * 5.8, -1.0), 3.6, "turquoise")
        # quais : garde-corps turquoise le long du bord extérieur
        p.garde_droit((s * 14.0, -0.5), (s * 14.0, 15.0), 0.0, "turquoise")
    # plafond de la halle basse, au-dessus des câbles et des chariots
    p.boite([0, H, (16.0 + F) / 2], [2 * D + 1.2, 0.5, F - 16.0], BETON_CLAIR)
    # halle de correspondance : sol au niveau des quais, mur du fond ouvert vers l'arrivée du tronçon 1
    p.boite([0, -0.6, (16.0 + F) / 2], [2 * D, 0.6, F - 16.0], "beton")
    # (baie des nacelles de la ligne de service dans ce mur, x de -11,4 à -2,8 m : elles la passent de biais, plancher
    # presque au ras du sol ; linteau à 6 m)
    p.boite([-14.2, -1.5, F + 0.3], [5.6, 4.5, 0.6], BETON_CLAIR)
    p.boite([-14.2, 3.0, F + 0.3], [5.6, 3.0, 0.6], BARDAGE)
    p.boite([-9.7, 6.0, F + 0.3], [14.6, H - 6.0, 0.6], BARDAGE)
    p.boite([-2.6, -1.5, F + 0.3], [0.4, 7.5, 0.6], BETON_CLAIR)
    # deux puits de contrepoids sous la halle : margelle, grille, garde-corps ; contrepoids visible au fond
    for s in (-1, 1):
        c = [s * 9.0, 0.0, 20.5]        # (hors du couloir de la ligne de service)
        p.cyl([c[0], -24.0, c[2]], 3.4, 24.0, "beton", solide=False)
        p.cyl([c[0], -6.0, c[2]], 2.5, 3.0, "acier_sombre", solide=False)
        p.cyl([c[0], -0.02, c[2]], 3.0, 0.04, "galva", solide=False)
        p.append(dict(f="garde_corps", c=c, r=3.2, h=1.1, m="turquoise"))
    # escalier et passerelle le long du mur est de la halle, vers la salle de la machinerie
    p.escalier(D - 1.0, 18.0, 26.0, 0.0, 4.2)
    p.boite([D - 1.0, 4.1, 32.0], [1.6, 0.15, 12.0], "galva", solide=False)
    p.garde_droit((D - 1.8, 26.0), (D - 1.8, 38.0), 4.2, "turquoise")
    # niveau haut : salle de la machinerie du tronçon 2 au-dessus de la halle de correspondance, façade vitrée vers les
    # quais ; poulies motrices (roues rouges couchées), réducteurs et moteurs, poulie de renvoi verte
    zm0, zm1, hm = 17.0, 36.0, 8.0
    p.boite([0, H + 0.5, (zm0 + zm1) / 2 + 0.5], [2 * D - 2.0, hm, zm1 - zm0 - 1.0], BARDAGE)
    p.boite([0, H + 0.5 + hm, (zm0 + zm1) / 2], [2 * D - 1.0, 0.4, zm1 - zm0 + 1.0], "tole_sombre")
    p.boite([0, H + 0.5, zm0 - 0.6], [2 * D - 2.0, 0.4, 1.2], BETON_CLAIR)
    p.boite([0, H + 1.2, zm0 - 0.05], [2 * D - 3.0, hm - 1.5, 0.1], "vitre", solide=False)
    for s in (-1, 1):
        p.cyl([s * 6.0, H + 1.6, zm0 + 3.2], 2.6, 0.5, "volet_rouge", solide=False)
        p.cyl([s * 6.0, H + 0.5, zm0 + 3.2], 0.35, 1.8, "acier_sombre", solide=False)
        p.boite([s * 6.0, H + 0.5, zm0 + 7.0], [2.0, 1.6, 2.8], "acier_sombre", solide=False)
        p.boite([s * 6.0, H + 0.5, zm0 + 9.5], [1.4, 1.2, 1.6], "turquoise", solide=False)
    p.cyl([0, H + 2.6, zm0 + 3.0], 1.8, 0.4, "treillis_vert", solide=False)
    # terrasse côté aval (vers la vallée, -x) : dalle, garde-corps turquoise
    p.boite([-(D + 6.0), -1.2, 30.0], [12.0, 1.2, 20.0], BETON_CLAIR)
    p.garde_droit((-(D + 12.0), 20.0), (-(D + 12.0), 40.0), 0.0, "turquoise")
    p.garde_droit((-(D + 12.0), 20.0), (-(D + 9.2), 20.0), 0.0, "turquoise")
    p.garde_droit((-(D + 12.0), 40.0), (-(D + 0.6), 40.0), 0.0, "turquoise")
    return p


SOURCE = (" Gare intermédiaire du Plan de l'Aiguille : deux bâtiments sur le palier commun (arrivée du tronçon 1 en béton"
          " clair à toit à un pan et sous-face de bois, passerelles d'entretien, arcs-guides, échelle, escalier et mât"
          " d'antennes ; départ du tronçon 2 en bardage nervuré gris beige à deux pignons vitrés, balcon filant, « V »"
          " orange de sortie des câbles), halle de correspondance entre les quais, deux puits de contrepoids, machinerie"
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
