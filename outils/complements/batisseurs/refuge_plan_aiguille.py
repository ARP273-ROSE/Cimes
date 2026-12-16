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
Retouche d'après des photographies aériennes (hors dépôt, rien n'en est copié) : façade côté vallée de gauche à droite,
aile blanche à volets rouges, partie centrale à rez-de-chaussée de pierre et étage de bois clair, corps principal blanc
à pignon vers la vallée ; toits d'ardoise ; terrasse sur mur de pierre à garde-corps de bois et mât de drapeau, tables
alignées à parasols orangés, appentis, deux cabanons de bois en contrebas, deux réservoirs bâchés au-dessus.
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


def corps(p, x0, x1, z0, z1, bas, egout, faite, m, debord=0.35, long_x=True):
    """Volume à toit à deux pans d'ardoise, faîtage selon x local (long_x) ou selon z (pignon vers la vallée)."""
    L, W = x1 - x0, z1 - z0
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    p.boite([cx, a(bas), cz], [L, a(egout) - a(bas), W], m)      # (y : base de la boîte)
    retrait = [0, W / 2 + debord] if long_x else [L / 2 + debord, 0]
    p.toit([cx, a(egout), cz], [L + 2 * debord, a(faite) - a(egout), W + 2 * debord], retrait, "ardoise")


def volets(p, x, y, z, vers, n, pas):
    p.fenetres([x, y, z], vers, n, pas, 0.9, 1.15, cadre="cadre_blanc", volets="volet_rouge", saillie=0.06)


def refuge() -> dict:
    """Façade côté vallée (face -z), de gauche à droite sur les photos (de +x vers -x) : aile blanche à deux niveaux
    et volets rouges, partie centrale à rez-de-chaussée de pierre et étage de bois clair à bandeau de fenêtres, corps
    principal blanc à pignon tourné vers la vallée, puis terrasse sur mur de pierre (garde-corps de bois, mât de
    drapeau) et alignement de tables à parasols orangés ; appentis au bout de l'aile, deux cabanons de bois en
    contrebas, deux réservoirs bâchés au-dessus (photos aériennes hors dépôt ; cotes ESTIMÉES)."""
    p = Pieces()
    bas = SOL - ENTERRE
    # corps principal : enduit blanc, deux niveaux et combles côté vallée, pignon vers la vallée (faîtage selon z)
    corps(p, -9.7, 1.5, -2.5, 6.1, bas, 2206.3, 2208.8, "chaux", long_x=False)
    volets(p, -4.1, a(2204.5), 6.1, 90, 3, 3.0)
    volets(p, -9.7, a(2201.9), 1.8, 180, 2, 3.4)
    volets(p, -9.7, a(2204.5), 1.8, 180, 2, 3.4)
    volets(p, 1.5, a(2204.5), 1.8, 0, 2, 3.4)
    # partie centrale en avant, côté vallée : rez-de-chaussée de pierre à petites fenêtres, étage de bois clair à
    # bandeau de quatre fenêtres, toit bas d'ardoise sous le grand toit
    p.boite([-2.5, a(bas), -4.1], [7.8, a(2203.4) - a(bas), 3.2], "moellons")
    p.boite([-2.5, a(2203.4), -4.1], [7.8, a(2206.0) - a(2203.4), 3.2], "enduit_beige")
    p.toit([-2.5, a(2206.0), -4.1], [8.3, 0.9, 3.7], [0, 0], "ardoise")
    p.fenetres([-2.5, a(2201.6), -5.7], 270, 4, 1.7, 0.6, 0.55, cadre="cadre_brun", saillie=0.05)
    p.fenetres([-2.5, a(2204.0), -5.7], 270, 4, 1.7, 1.1, 1.05, cadre="cadre_brun", saillie=0.05)
    for x in (-6.35, -3.8, -1.2, 1.35):                                   # montants de bois de l'étage
        p.boite([x, a(2203.4), -5.72], [0.12, 2.6, 0.06], "lames_brunes", solide=False)
    # pignon du corps principal côté vallée (à droite de la partie centrale) : volets rouges sur deux niveaux, porte
    volets(p, -8.15, a(2201.9), -2.5, 270, 1, 1.0)
    volets(p, -8.15, a(2204.5), -2.5, 270, 1, 1.0)
    volets(p, -8.15, a(2206.9), -2.5, 270, 1, 1.0)
    p.boite([-7.0, a(2201.0), -2.56], [1.2, 2.1, 0.06], "lames_brunes", solide=False)
    # aile : enduit blanc sur un socle de pierre, deux niveaux à volets rouges, porte rouge
    p.boite([6.65, a(bas), -0.3], [10.2, a(2201.3) - a(bas), 5.8], "moellons")
    corps(p, 1.55, 11.75, -3.2, 2.6, 2201.3, 2205.9, 2208.1, "chaux")
    for z, vers in ((-3.2, 270), (2.6, 90)):
        volets(p, 6.65, a(2204.0), z, vers, 3, 3.2)
    volets(p, 8.25, a(2201.7), -3.2, 270, 2, 3.2)
    p.boite([4.0, a(2201.3), -3.26], [1.0, 2.1, 0.06], "volet_rouge", solide=False)
    # appentis au bout de l'aile (photos : à gauche de la façade), toit d'un pan
    p.boite([12.7, a(2200.6), -0.3], [1.9, 2.4, 4.0], "planches_grises")
    p.boite([12.8, a(2203.0), -0.3], [2.4, 0.15, 4.6], "ardoise")
    # banc de bois le long de la façade de l'aile
    p.boite([6.65, a(2200.9) + 0.42, -4.0], [6.0, 0.06, 0.4], "lames_brunes", solide=False)
    # terrasse sur mur de pierre au pignon sud-ouest (l'appentis du relevé), garde-corps de bois, mât de drapeau
    p.boite([-11.55, a(bas), 2.15], [3.7, a(2202.4) - a(bas), 8.5], "moellons")
    p.boite([-11.55, a(2202.4), 2.15], [3.7, 0.12, 8.5], "lames_brunes")
    for (x0, z0), (x1, z1) in (((-13.4, -2.1), (-13.4, 6.4)), ((-13.4, -2.1), (-9.7, -2.1))):
        p.boite([(x0 + x1) / 2, a(2202.52) + 1.0, (z0 + z1) / 2], [max(abs(x1 - x0), 0.08), 0.08, max(abs(z1 - z0), 0.08)], "lames_brunes", solide=False)
        for k in range(5):
            t = k / 4
            p.boite([x0 + (x1 - x0) * t, a(2202.52), z0 + (z1 - z0) * t], [0.08, 1.05, 0.08], "lames_brunes", solide=False)
    p.cyl([-12.9, a(2202.52), -1.6], 0.04, 6.0, "cadre_blanc", solide=False)
    p.boite([-12.9, a(2202.52) + 4.9, -2.3], [0.03, 1.0, 1.4], "volet_rouge", solide=False)
    p.boite([-12.88, a(2202.52) + 5.3, -2.3], [0.03, 0.2, 1.4], "cadre_blanc", solide=False)
    p.boite([-12.88, a(2202.52) + 4.9, -2.3], [0.03, 1.0, 0.2], "cadre_blanc", solide=False)
    # terrasse dallée côté vallée, tables de bois, parasols orangés
    p.boite([-15.5, a(2200.2) - 1.5, -3.5], [7.0, 1.5, 6.5], "dalles")
    tables = [(-17.5, -5.2), (-14.0, -5.2), (-17.5, -2.0), (-14.0, -2.0), (-21.0, -3.6), (-24.5, -3.6), (-28.0, -3.6)]
    for i, (tx, tz) in enumerate(tables):
        y0 = a(2200.2)
        p.boite([tx, y0 + 0.71, tz], [1.9, 0.06, 0.75], "lames_brunes", solide=False)
        p.boite([tx, y0 + 0.42, tz - 0.62], [1.9, 0.05, 0.3], "lames_brunes", solide=False)
        p.boite([tx, y0 + 0.42, tz + 0.62], [1.9, 0.05, 0.3], "lames_brunes", solide=False)
        p.boite([tx, y0, tz], [0.08, 0.71, 0.7], "lames_brunes", solide=False)
        if i % 2 == 0:
            p.cyl([tx, y0, tz], 0.025, 2.4, "garde", solide=False)
            p.cyl([tx, y0 + 2.05, tz], 1.4, 0.4, "toile_orange", r2=0.05, solide=False)
    p.garde_droit((-19.0, -6.8), (-12.0, -6.8), a(2200.2), m="lames_brunes")
    # deux cabanons de bois en contrebas, côté aile ; deux réservoirs bâchés au-dessus
    for x, z in ((14.5, -11.0), (17.6, -11.4)):
        p.boite([x, a(2198.0), z], [2.6, 2.3, 2.4], "lames_brunes")
        p.toit([x, a(2200.3), z], [3.1, 0.8, 2.9], [0, 1.45], "ardoise")
    for x, z in ((18.0, 9.0), (18.5, 13.5)):
        p.boite([x, a(2205.0), z], [9.0, 0.8, 3.2], "turquoise")
    return dict(cle="refuge_plan_aiguille", nom="Refuge du Plan de l'Aiguille", x=O[0], z=O[1], y=SOL, cap=CAP,
                pieces=p, remplace=[emprise(O, CAP, 28.0, 14.0)])


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k in ("moellons", "cadre_brun", "cadre_blanc", "volet_rouge", "lames_brunes", "chaux", "ardoise"):
        d.setdefault("matieres", {}).setdefault(k, MATIERES[k])
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    manque = sorted({q["m"] for q in refuge()["pieces"]} - set(d["matieres"]))
    if manque:
        raise SystemExit("matières absentes : %s (48 au plus dans le complément)" % manque)
    neuf = refuge()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))


if __name__ == "__main__":
    main()
