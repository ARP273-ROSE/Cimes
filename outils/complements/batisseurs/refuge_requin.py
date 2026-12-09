"""Refuge du Requin (2516 m, rive gauche du glacier du Tacul, au pied de la Dent du Requin).

Publié : construction en pierre de 1926, agrandie depuis (Wikipédia, refuges.info), propriété de la commune.
Mesuré : emprise OpenStreetMap (voie 97315471), sol et sursol du relevé laser IGN au mètre : sol de 2503 à 2516 m sous
l'emprise (promontoire en pente), médiane 2509,7 m ; toit à 2526,2 m au plus haut, 11,5 m au-dessus du sol en médiane.
Emprise découpée en trois corps alignés (cap 34,6°) : corps ouest 7,3 × 9,1 m, corps est 8,5 × 6,2 m, appentis sud-est.
ESTIMÉS : hauteur d'égout (2521,5 m), répartition des fenêtres, matières (pierre, toit de tôle grise).

Usage : python3 outils/complements/batisseurs/refuge_requin.py (puis outils/completer_station.py).
"""
import json

from montenvers import COMPLEMENT, MATIERES, Pieces, emprise

O = (5012.7, 3377.2)
CAP = 34.6
SOL = 2509.7
EGOUT, FAITE = 2521.5, 2526.2
CORPS = [  # (centre x, z locaux), (longueur, largeur)
    ((-4.25, 0.45), (7.3, 9.1)),
    ((3.65, 0.6), (8.5, 6.2)),
]
APPENTIS = ((5.85, -3.8), (4.1, 2.6), 2518.0)


def refuge() -> dict:
    p = Pieces()
    eg, fa = EGOUT - SOL, FAITE - SOL
    for (cx, cz), (L, W) in CORPS:
        p.boite([cx, -7.0, cz], [L, eg + 7.0, W], "moellons")
        p.toit([cx, eg, cz], [L + 0.6, fa - eg, W + 0.6], [W / 2 + 0.3, W / 2 + 0.3], "zinc")
        for y in (1.2, 4.2, 7.2):
            p.fenetres([cx, y, cz + W / 2], 90, max(1, int(L // 2.6)), 2.4, 0.8, 1.1, cadre="cadre_brun", saillie=0.05)
            p.fenetres([cx, y, cz - W / 2], 270, max(1, int(L // 2.6)), 2.4, 0.8, 1.1, cadre="cadre_brun", saillie=0.05)
    (cx, cz), (L, W), haut = APPENTIS
    p.boite([cx, -7.0, cz], [L, haut - SOL + 7.0, W], "moellons")
    p.boite([cx, haut - SOL, cz], [L + 0.4, 0.3, W + 0.4], "zinc")
    return dict(cle="refuge_du_requin", nom="Refuge du Requin", x=O[0], z=O[1], y=SOL, cap=CAP, pieces=p,
                remplace=[emprise(O, CAP, 15.8, 10.1)])


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k in ("moellons", "zinc", "cadre_brun"):
        d.setdefault("matieres", {}).setdefault(k, MATIERES[k])
    neuf = refuge()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))


if __name__ == "__main__":
    main()
