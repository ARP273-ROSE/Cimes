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

Usage : python3 outils/complements/batisseurs/panoramic.py (puis outils/completer_station.py).
"""
import json
import math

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


# Gros Rognon : pylône de déviation de la carte (nœud OSM), câble à 3551 m dans le jeu (hauteur ESTIMÉE), rocher à
# ~3533 m. Vidéos de la ligne (prises de l'utilisateur, hors dépôt, 11/12/2026) : petit bâtiment de béton gris de deux
# niveaux, toit plat à garde-corps, perché sur l'arête ; à côté, une charpente d'acier ouverte où passent les câbles et
# les cabines ; filets de protection sous la ligne. ESTIMÉS : toutes les cotes.
GROS_ROGNON = (45.868727, 6.904406)
Y_GR_SOL = 3533.0
Y_GR_CABLE = 3551.2


def gros_rognon() -> dict:
    a, g, b = projeter(*AVAL), projeter(*GROS_ROGNON), projeter(*AMONT)
    u1 = ((g[0] - a[0]) / math.dist(a, g), (g[1] - a[1]) / math.dist(a, g))
    u2 = ((b[0] - g[0]) / math.dist(g, b), (b[1] - g[1]) / math.dist(g, b))
    ux, uz = u1[0] + u2[0], u1[1] + u2[1]
    cap = math.degrees(math.atan2(uz, ux))          # x local le long de la bissectrice (vers l'Aiguille), z en travers
    p = Pieces()
    hc = Y_GR_CABLE - Y_GR_SOL                      # câble au-dessus du niveau 0
    h_bas = hc - 6.6                                # sous les cabines (caisse ~4,5 m sous le câble, marge)
    # socle de béton pris dans le rocher, puis le bâtiment entre les deux voies (les cabines passent de part et d'autre)
    # (boîte : c = milieu de sa BASE)
    p.boite([0.0, -6.0, 0.0], [13.0, 6.0, 4.2], "beton")
    p.boite([0.0, 0.0, 0.0], [11.0, h_bas, 4.2], "beton")
    for vers, z in ((90, 2.12), (270, -2.12)):
        p.fenetres([0.0, h_bas - 2.4, z], vers, 3, 3.0, 1.4, 1.1)
    p.boite([0.0, h_bas, 0.0], [11.4, 0.3, 4.6], "beton")
    p.garde_droit((-5.6, -2.2), (5.6, -2.2), h_bas + 0.3)
    p.garde_droit((-5.6, 2.2), (5.6, 2.2), h_bas + 0.3)
    # charpente des voies : un portique à chaque bout de chaque voie, poteaux en dehors de la cabine (voie à ±4 m,
    # cabine et bras en C à ±1,1 m de l'axe de la voie), poutres au-dessus du câble ; passerelle et garde-corps dehors
    for sv in (-1.0, 1.0):
        zi, ze = sv * 2.3, sv * 5.9
        for x in (-5.0, 5.0):
            for z in (zi, ze):
                p.boite([x, 0.0, z], [0.3, hc + 2.0, 0.3], "acier_gris", solide=False)
            p.boite([x, hc + 1.6, sv * 4.1], [0.35, 0.4, 4.0], "acier_gris", solide=False)
        for z in (zi, ze):
            p.boite([0.0, hc + 1.65, z], [10.3, 0.35, 0.3], "acier_gris", solide=False)
        p.boite([0.0, hc - 5.0, sv * 6.4], [10.0, 0.12, 1.0], "acier_gris", solide=False)
        p.garde_droit((-5.0, sv * 6.9), (5.0, sv * 6.9), hc - 5.0, m="acier_gris")
        # filets sous la voie, de l'arête vers le vide
        p.boite([0.0, 1.0, sv * 4.1], [10.0, 0.05, 3.2], "acier_sombre", solide=False)
    return dict(cle="gare_gros_rognon", nom="Gros Rognon (déviation du Panoramic)", x=round(g[0], 2), z=round(g[1], 2),
                y=Y_GR_SOL, cap=round(cap, 2), pieces=p)


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in MATIERES.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    for neuf in (appui_suspendu(), gros_rognon()):
        d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
        print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))
    c = d.setdefault("cables", {}).setdefault(LIGNE, {})
    c["pylones_batis"] = [0]
    c["alt_cables"] = [[0, Y_APPUI]]          # câble à l'appui : 3489 m (plan) ; au Gros Rognon, hauteur estimée
    lg = d.setdefault("lignes", {}).setdefault(LIGNE, {})
    lg["hauteurs_pylones"] = "estimer"
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
