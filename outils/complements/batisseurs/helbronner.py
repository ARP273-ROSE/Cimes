"""Gare sommitale de la Skyway Monte Bianco à la Pointe Helbronner (3462-3466 m, frontière franco-italienne).

Publié (sources dans vallee-de-chamonix.json, clé « sources ») : gare en forme de cristal (« shaped like a crystal »),
quatre niveaux sur une petite emprise, terrasses en porte-à-faux, façade inclinée, poutres d'acier laquées blanc autour
de grandes surfaces vitrées, toit courbe portant une terrasse circulaire de 14 m de diamètre (vue à 360°) ; architecte
Studio Progetti Cillara Rossi, ouverture le 30/05/2015.
Mesuré : emprise OpenStreetMap (voie 707019757) tournée dans l'axe des deux lignes (cap 57° : la Skyway arrive du
sud-est, le Panoramic part au nord-ouest) — corps principal de 29 × 28 m et trois avancées de 12,5 × 5 m côté sud-est.
Le relief du jeu est au pas de 25 m : il aplatit la pointe (sol du jeu 3423-3436 m sous l'emprise, au lieu de ~3450) ;
la gare est posée sur le sol AFFICHÉ, socle enterré, pour ne pas flotter.
ESTIMÉS (aucune cote publiée) : hauteur des niveaux (4,5 m), toit plat sous la terrasse (la courbe n'est pas rendue),
bandes vitrées et planchers blancs, hauteur des avancées.
La gare d'arrivée du Panoramic (voie OSM 288359503, accolée au nord-ouest) reste la gare générique du moteur.

Usage : python3 outils/complements/batisseurs/helbronner.py (puis outils/completer_station.py).
"""
import json

from montenvers import COMPLEMENT, MATIERES, Pieces, emprise

O = (5180.0, 7700.7)
CAP = 57.0
SOL = 3434.0
H_NIV, N_NIV = 4.5, 4
CORPS = ((-6.5, 2.0), (29.0, 28.0))          # (centre l, w), (longueur, largeur)
AVANCEES = [(-10.5, 5.0), (-0.3, 5.0), (9.7, 5.0)]   # (w du centre, largeur), de l = 8 à 20,5
L_AV0, L_AV1 = 8.0, 20.5
MATIERES_GARE = {
    "acier_blanc": {"c": [0.90, 0.91, 0.92], "rug": 0.45, "metal": 0.3},
    "verre_bleu": {"c": [0.30, 0.42, 0.50], "rug": 0.08, "metal": 0.6},
}


def gare() -> dict:
    p = Pieces()
    (cl, cw), (L, W) = CORPS
    h_tot = H_NIV * N_NIV
    # socle enterré (béton) : la gare est ancrée dans la roche
    p.boite([cl, -14.0, cw], [L, 14.0, W], "beton")
    for k in range(N_NIV):
        y = k * H_NIV
        # verre en retrait du plancher (façade inclinée : chaque niveau un peu plus large que celui du dessous)
        r = 1.2 - 0.4 * k
        p.boite([cl, y + 0.5, cw], [L - 2 * r, H_NIV - 0.5, W - 2 * r], "verre_bleu")
        p.boite([cl, y, cw], [L - 2 * r + 0.6, 0.5, W - 2 * r + 0.6], "acier_blanc")
        # montants blancs sur les deux grandes faces
        for s in (-1, 1):
            for i in range(7):
                p.boite([cl - L / 2 + r + 0.2 + i * (L - 2 * r - 0.4) / 6, y + 0.5, cw + s * (W / 2 - r)],
                        [0.3, H_NIV - 0.5, 0.3], "acier_blanc")
    # dalle du toit et terrasse circulaire de 14 m
    p.boite([cl, h_tot, cw], [L + 0.4, 0.7, W + 0.4], "acier_blanc")
    p.cyl([cl, h_tot + 0.7, cw], 7.0, 0.4, "platelage")
    p.append(dict(f="garde_corps", c=[cl, h_tot + 1.1, cw], r=7.0, h=1.1, m="galva"))
    # cage d'escalier et d'ascenseurs sous la terrasse (le puits descend au refuge Torino)
    p.boite([cl - 9.0, h_tot + 0.7, cw - 8.0], [4.0, 3.2, 4.0], "acier_blanc")
    # trois avancées vitrées vers le sud-est (deux niveaux), sur poutres blanches
    l_c, l_l = (L_AV0 + L_AV1) / 2, L_AV1 - L_AV0
    for w, larg in AVANCEES:
        p.boite([l_c, H_NIV, w], [l_l, 2 * H_NIV - 0.5, larg], "verre_bleu")
        p.boite([l_c, H_NIV - 0.5, w], [l_l + 0.4, 0.5, larg + 0.4], "acier_blanc")
        p.boite([l_c, 3 * H_NIV - 0.5, w], [l_l + 0.4, 0.5, larg + 0.4], "acier_blanc")
        p.boite([l_c, -14.0, w], [l_l, 14.0 + H_NIV - 0.5, larg], "beton")
    return dict(cle="gare_skyway_helbronner", nom="Gare Skyway de la Pointe Helbronner", x=O[0], z=O[1], y=SOL,
                cap=CAP, pieces=p, remplace=[emprise((O[0] + 0.545 * 0.5, O[1] + 0.839 * 0.5), CAP, 44.0, 30.0)])


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k in ("beton", "platelage", "galva"):
        if k not in d.get("matieres", {}):
            d.setdefault("matieres", {})[k] = MATIERES[k]
    for k, v in MATIERES_GARE.items():
        d.setdefault("matieres", {})[k] = v
    neuf = gare()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))


if __name__ == "__main__":
    main()
