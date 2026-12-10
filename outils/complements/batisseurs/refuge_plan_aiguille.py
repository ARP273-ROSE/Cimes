"""Refuge du Plan de l'Aiguille (2 207 m, sur le replat sous la gare intermédiaire de l'Aiguille du Midi).

Publié : première cabane en 1869, agrandie et ravalée depuis (chamonix.net, 150 ans fêtés en 2019) ; propriété des
consorts de l'alpage de Blaitière (Wikipédia).
Mesuré : emprise OpenStreetMap (voies 97326381 et 97320270) et BD TOPO de l'IGN ; sol et sursol du relevé LiDAR HD
de l'IGN au mètre (pack haute définition de la station). Le bâtiment est encastré dans la pente : sol de 2 200,4 m
côté vallée à 2 204,8 m côté montagne ; faîtage du corps principal à 2 208,8 m (99e centile), de l'aile à 2 207,9 m.
Emprise découpée en quatre volumes alignés (cap -37°) : corps principal 11,2 × 8,6 m, avancée côté vallée
7,8 × 3,3 m, aile 10,2 × 5,7 m, appentis 3,7 × 8,5 m au pignon sud-ouest.
Aspect d'après les photographies publiques de Wikimedia Commons (catégorie « Refuge du Plan de l'Aiguille ») :
corps principal enduit gris clair à volets rouges, deux niveaux et combles, toit à deux pans de tôle grise ; aile au
soubassement de pierre et à l'étage en planches grisées, bandeau de fenêtres ; appentis en planches ; terrasse dallée
côté vallée avec tables de bois et parasols orangés.
ESTIMÉS : hauteur d'égout et des niveaux, nombre et pas des fenêtres, débords de toit, terrasse (place, taille,
mobilier), pignons couverts de tôle (le moteur ferme un pignon dans la matière du toit).

Usage : python3 outils/complements/batisseurs/refuge_plan_aiguille.py (puis outils/completer_station.py).
"""
import json

from montenvers import COMPLEMENT, MATIERES, Pieces, emprise

O = (1374.7, 1045.7)
CAP = -37.0
SOL = 2201.0                     # niveau 0 : rez-de-chaussée côté vallée
ENTERRE = 4.0                    # les volumes descendent sous le sol (pente)
MAT = {
    "enduit_gris": {"c": [0.80, 0.80, 0.77], "rug": 0.92},
    "planches_grises": {"c": [0.42, 0.37, 0.32], "rug": 0.9},
    "dalles": {"c": [0.55, 0.55, 0.53], "rug": 0.95},
    "toile_orange": {"c": [0.93, 0.42, 0.22], "rug": 0.85},
}


def a(alt):
    return alt - SOL


def corps(p, x0, x1, z0, z1, bas, egout, faite, m, debord=0.35):
    """Volume à toit à deux pans, faîtage selon x local."""
    L, W = x1 - x0, z1 - z0
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    p.boite([cx, a(bas), cz], [L, a(egout) - a(bas), W], m)      # (y : base de la boîte)
    p.toit([cx, a(egout), cz], [L + 2 * debord, a(faite) - a(egout), W + 2 * debord], [0, W / 2 + debord], "zinc")


def refuge() -> dict:
    p = Pieces()
    bas = SOL - ENTERRE
    # corps principal : enduit, volets rouges, deux niveaux (côté vallée) et combles
    corps(p, -9.7, 1.5, -2.5, 6.1, bas, 2206.3, 2208.8, "enduit_gris")
    for y in (a(2201.9), a(2204.5)):
        p.fenetres([-4.1, y, -2.5], 270, 4, 2.6, 0.9, 1.15, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    p.fenetres([-4.1, a(2204.5), 6.1], 90, 4, 2.6, 0.9, 1.15, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    p.fenetres([-4.1, a(2205.0) - 2.2, 6.1], 90, 2, 5.0, 0.9, 1.15, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    p.fenetres([-9.7, a(2204.5), 1.8], 180, 2, 3.4, 0.9, 1.15, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    p.fenetres([-9.7, a(2206.9), 1.8], 180, 1, 1.0, 0.6, 0.8, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    # porte rouge et avancée d'un niveau côté vallée, toit presque plat
    p.boite([-2.5, a(bas), -4.1], [7.8, a(2203.6) - a(bas), 3.2], "enduit_gris")
    p.boite([-2.5, a(2203.6), -4.1], [8.3, 0.24, 3.7], "zinc")
    p.fenetres([-2.5, a(2201.8), -5.7], 270, 3, 2.4, 0.9, 1.1, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)
    p.boite([1.0, a(2201.0), -5.72], [1.0, 2.1, 0.06], "volet_rouge", solide=False)
    # aile : soubassement de pierre, étage de planches grisées, bandeau de fenêtres
    p.boite([6.65, a(bas), -0.3], [10.2, a(2203.3) - a(bas), 5.8], "moellons")
    corps(p, 1.55, 11.75, -3.2, 2.6, 2203.3, 2205.9, 2207.9, "planches_grises")
    for z, vers in ((-3.2, 270), (2.6, 90)):
        p.fenetres([6.65, a(2203.9), z], vers, 6, 1.45, 0.9, 1.0, cadre="cadre_brun", saillie=0.05)
        p.fenetres([6.65, a(2201.6), z], vers, 4, 2.2, 0.55, 0.5, cadre="cadre_brun", saillie=0.05)
    # appentis de planches au pignon sud-ouest
    p.boite([-11.55, a(bas), 2.15], [3.7, a(2203.9) - a(bas), 8.5], "planches_grises")
    p.boite([-11.7, a(2203.9), 2.15], [4.3, 0.24, 9.0], "zinc")
    # terrasse dallée côté vallée, tables de bois, parasols orangés
    p.boite([-15.5, a(2200.2) - 1.5, -3.5], [7.0, 1.5, 6.5], "dalles")
    for i, (tx, tz) in enumerate(((-17.5, -5.2), (-14.0, -5.2), (-17.5, -2.0), (-14.0, -2.0))):
        y0 = a(2200.2)
        p.boite([tx, y0 + 0.71, tz], [1.9, 0.06, 0.75], "lames_brunes", solide=False)
        p.boite([tx, y0 + 0.42, tz - 0.62], [1.9, 0.05, 0.3], "lames_brunes", solide=False)
        p.boite([tx, y0 + 0.42, tz + 0.62], [1.9, 0.05, 0.3], "lames_brunes", solide=False)
        p.boite([tx, y0, tz], [0.08, 0.71, 0.7], "lames_brunes", solide=False)
        if i % 2 == 0:
            p.cyl([tx, y0, tz], 0.025, 2.4, "garde", solide=False)
            p.cyl([tx, y0 + 2.05, tz], 1.4, 0.4, "toile_orange", r2=0.05, solide=False)
    p.garde_droit((-19.0, -6.8), (-12.0, -6.8), a(2200.2), m="lames_brunes")
    return dict(cle="refuge_du_plan_de_l_aiguille", nom="Refuge du Plan de l'Aiguille", x=O[0], z=O[1], y=SOL, cap=CAP,
                pieces=p, remplace=[emprise(O, CAP, 28.0, 14.0)])


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k in ("moellons", "zinc", "cadre_brun", "cadre_blanc", "volet_rouge", "lames_brunes"):
        d.setdefault("matieres", {}).setdefault(k, MATIERES[k])
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    neuf = refuge()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))


if __name__ == "__main__":
    main()
