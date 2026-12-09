#!/usr/bin/env python3
"""Gare SNCF de Chamonix Mont-Blanc (ligne Saint-Gervais – Vallorcine, 1 038 m), écrite dans
outils/complements/vallee-de-chamonix.json (clés « matieres », « edifices », « trains » ; le reste est gardé).

    python outils/complements/batisseurs/chamonix_mont_blanc.py

Bâtiment voyageurs de 110 m : deux ailes basses à toit d'ardoise et lucarnes, pavillon central plus haut et en retrait
côté ville (marquise devant, lucarne-pignon à horloge) ; côté voies, quai 1 sous une marquise sur colonnes ; deux voies ;
quai central sous une halle à lanterneau vitré ; troisième voie ; passerelle métallique en treillis au-dessus des voies,
à l'est du bâtiment. Le train de la ligne s'y arrête sans bâtiment générique (« gares_modelisees »).

Sources :
- emprises et orientation : BD TOPO de l'IGN (licence ouverte) — bâtiment 110,8 × 12,5 m, pavillon central en retrait de
  4 m côté ville ; marquise des voies 102 × 6 m ; halle du quai central 103 × 8 m ; marquise de la place 30 × 4 m ; voies
  et quais : OpenStreetMap ;
- hauteurs : relevé LiDAR HD de l'IGN au mètre (pack haute définition de la station) — faîtage des ailes 9,4 m, du
  pavillon 11,7 m, marquises 4,4 m, faîte de la halle 5,5 m, passerelle (tablier et treillis) 4,6 à 5 m sur 3 m de large,
  de 11 m côté ville à 44 m au-delà des voies. Le LiDAR est décalé d'environ 1,2 m vers les voies par rapport aux
  emprises : les emprises font foi ;
- aspect (enduit clair, ardoise, lucarnes à pignon de bois brun-rouge, horloge, marquise à lambrequin, colonnes grises,
  halle à lanterneau, passerelle en treillis vert) : images publiques d'un reportage vidéo sur la ligne (« Le Mont Blanc
  Express », chaîne Aiguillages) ; aucune image n'est reprise.
ESTIMÉ : nombre et pas des fenêtres, portes et lucarnes, hauteur d'égout, débords, pas des colonnes, lambrequins, hauteur
du tablier de la passerelle et ses escaliers, horloge. Pas d'inscription ni de logo.
"""
import json
import math
from pathlib import Path

from montenvers import COMPLEMENT, Pieces

MATIERES = {
    "enduit_creme": {"c": [0.86, 0.83, 0.75], "rug": 0.9}, "bois_rouge": {"c": [0.45, 0.17, 0.12], "rug": 0.7},
    "acier_gris": {"c": [0.46, 0.49, 0.53], "rug": 0.5, "metal": 0.5}, "treillis_vert": {"c": [0.33, 0.40, 0.33], "rug": 0.6, "metal": 0.3},
    "ballast": {"c": [0.42, 0.40, 0.37], "rug": 1.0},
}

# repère : centre de l'emprise du bâtiment voyageurs, x local le long des voies (vers Vallorcine), z local vers les voies
C = (686.0, -868.9)
CAP = -45.5
SOL = 1038.0                       # place et quais (LiDAR 1 037,9 à 1 038,4) ; rail 1 037,5
AILES = [(-57.6, -20.8), (9.0, 53.0)]   # x local de chaque aile
W0, W1 = -6.0, 6.3                 # façade place, façade voies (ailes)
P0 = -1.9                          # façade place du pavillon central (en retrait)
EG_AILE, FA_AILE = 5.4, 9.4
EG_PAV, FA_PAV = 8.4, 11.7
VOIES = [13.3, 17.7, 28.3]         # z local des voies (17,7 : celle du train de la ligne)
QUAI1 = (6.3, 12.0)
QUAI2 = (19.1, 26.9)
X_QUAIS = (-51.0, 51.0)
PASSERELLE = dict(x=71.0, z0=-11.0, z1=44.0, larg=2.6, tablier=3.9, treillis=1.3)


def emprises(x0, x1, z0, z1, pas=10.0, marge=1.0):
    """Rectangles du jeu [x0, z0, x1, z1] couvrant le rectangle local, par tronçons de `pas` mètres (un seul rectangle
    englobant d'un long corps tourné de 45° couvrirait aussi les voisins)."""
    a = math.radians(CAP)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    out = []
    n = max(1, math.ceil((x1 - x0) / pas))
    for k in range(n):
        xa, xb = x0 + k * (x1 - x0) / n, x0 + (k + 1) * (x1 - x0) / n
        xs, zs = [], []
        for x in (xa, xb):
            for z in (z0, z1):
                xs.append(C[0] + u[0] * x + v[0] * z)
                zs.append(C[1] + u[1] * x + v[1] * z)
        out.append([round(min(xs) - marge, 1), round(min(zs) - marge, 1), round(max(xs) + marge, 1), round(max(zs) + marge, 1)])
    return out


def lucarne(p, x, z_face, cote, base):
    """Lucarne à pignon dans le pan du toit (cote −1 : côté place, +1 : côté voies)."""
    zc = z_face - cote * 0.9
    p.boite([x, base, zc], [1.5, 1.9, 1.4], "enduit_creme", solide=False)
    p.fenetres([x, base + 0.25, zc + cote * 0.71], 90 if cote > 0 else 270, 1, 1.0, 0.8, 1.2, cadre="bois_rouge")
    p.toit([x, base + 1.9, zc], [1.9, 1.0, 1.8], [0.0, 0.9], "ardoise")


def batiment(p):
    W = W1 - W0
    zc = (W0 + W1) / 2
    for k, (x0, x1) in enumerate(AILES):
        L, xm = x1 - x0, (x0 + x1) / 2
        p.boite([xm, -0.6, zc], [L, EG_AILE + 0.6, W], "enduit_creme")
        p.boite([xm, -0.6, zc], [L + 0.06, 1.2, W + 0.06], "granit_gris", solide=False)       # (soubassement)
        deb = 0.6
        # (le toit n'a qu'un retrait pour ses deux bouts : croupes aux deux bouts, celle du côté pavillon y est cachée)
        cx = xm - deb / 2 if k == 0 else xm + deb / 2
        p.toit([cx, EG_AILE, zc], [L + deb, FA_AILE - EG_AILE, W + 2 * deb], [W / 2 + deb, W / 2 + deb], "ardoise")
        # rez-de-chaussée haut : portes et fenêtres cintrées de bois sur les deux façades
        n = int(L // 4.4)
        for vers, zf in ((270, W0), (90, W1)):
            p.fenetres([xm, 0.4, zf], vers, n, (L - 2.0) / n, 1.6, 3.2, m="vitre", cadre="bois_rouge")
        p.boite([xm, EG_AILE - 0.45, zc], [L + 0.3, 0.45, W + 0.3], "cadre_blanc", solide=False)        # (corniche)
        for cote, zf in ((-1, W0), (1, W1)):
            m = int((L - 4.0) // 4.6)
            for i in range(m):
                lucarne(p, x0 + 2.0 + (i + 0.5) * (L - 4.0) / m, zf, cote, EG_AILE + 0.3)
    # pavillon central, en retrait côté place, plus haut
    x0, x1 = AILES[0][1], AILES[1][0]
    L, xm = x1 - x0, (x0 + x1) / 2
    Wp, zp = W1 - P0, (P0 + W1) / 2
    p.boite([xm, -0.6, zp], [L, EG_PAV + 0.6, Wp], "enduit_creme")
    p.boite([xm, -0.6, zp], [L + 0.06, 1.2, Wp + 0.06], "granit_gris", solide=False)
    p.toit([xm, EG_PAV, zp], [L + 1.2, FA_PAV - EG_PAV, Wp + 1.2], [0.0, Wp / 2 + 0.6], "ardoise")
    p.boite([xm, EG_PAV - 0.45, zp], [L + 0.3, 0.45, Wp + 0.3], "cadre_blanc", solide=False)
    p.boite([xm, 3.9, P0 - 0.04], [L - 0.4, 0.3, 0.12], "cadre_blanc", solide=False)              # (bandeau d'étage)
    for vers, zf in ((270, P0), (90, W1)):
        p.fenetres([xm, 0.4, zf], vers, 7, (L - 2.0) / 7, 1.8, 3.2, m="vitre", cadre="bois_rouge")
        p.fenetres([xm, 5.0, zf], vers, 7, (L - 2.0) / 7, 1.2, 2.0, m="vitre", cadre="bois_rouge")
    for cote, zf in ((-1, P0), (1, W1)):
        for i in range(4):
            xi = x0 + 3.0 + (i + 0.5) * (L - 6.0) / 4
            if abs(xi - xm) > 3.0:
                lucarne(p, xi, zf, cote, EG_PAV + 0.3)
    # grande lucarne-pignon à horloge, au milieu de la façade place
    p.boite([xm, EG_PAV - 0.4, P0 + 0.8], [4.2, 3.4, 1.8], "enduit_creme", solide=False)
    p.toit([xm, EG_PAV + 3.0, P0 + 0.8], [5.0, 1.8, 2.4], [0.0, 1.2], "ardoise")
    p.boite([xm, EG_PAV + 2.6, P0 + 0.8], [4.6, 0.3, 2.0], "bois_rouge", solide=False)
    p.boite([xm, EG_PAV + 0.45, P0 - 0.08], [1.5, 1.5, 0.12], "cadre_blanc", solide=False)              # (cadran)
    # marquise de la place devant le pavillon : toit vitré sur consoles, lambrequin brun-rouge
    zq0, zq1 = W0 - 0.4, P0
    p.boite([xm, 4.2, (zq0 + zq1) / 2], [L - 0.6, 0.2, zq1 - zq0], "verre", solide=False)
    p.boite([xm, 3.75, zq0], [L - 0.6, 0.5, 0.1], "bois_rouge", solide=False)
    for i in range(5):
        p.boite([x0 + 1.0 + i * (L - 2.0) / 4, 0.0, zq0 + 0.3], [0.22, 4.2, 0.22], "acier_gris")


def quais_et_halles(p):
    xa, xb = X_QUAIS
    L, xm = xb - xa, (xa + xb) / 2
    # quais (dessus 0,5 m au-dessus du rail)
    for z0, z1 in (QUAI1, QUAI2):
        p.boite([xm, -0.5, (z0 + z1) / 2], [L, 0.5, z1 - z0], "beton")
        p.boite([xm, -0.02, z1 - 0.25 if z1 < 15 else z0 + 0.25], [L, 0.04, 0.5], "cadre_blanc", solide=False)  # (bande d'éveil)
    p.boite([xm, -0.02, QUAI2[1] - 0.25], [L, 0.04, 0.5], "cadre_blanc", solide=False)
    # voies 1 et 3 (la 2 est celle du train de la ligne) : ballast et rails à 1 m
    for zv in (VOIES[0], VOIES[2]):
        p.boite([0.0, -0.75, zv], [140.0, 0.25, 2.6], "ballast", solide=False)
        for s in (-0.5, 0.5):
            p.boite([0.0, -0.5, zv + s], [140.0, 0.14, 0.07], "acier_sombre", solide=False)
    # marquise du quai 1 : toit à un pan sur colonnes près du mur et au milieu du quai, lambrequin ajouré
    z0, z1 = W1, 13.3
    p.boite([xm, 4.25, (z0 + z1) / 2], [L + 2.0, 0.22, z1 - z0], "tole_sombre", solide=False)
    p.boite([xm, 3.8, z1], [L + 2.0, 0.5, 0.06], "acier_gris", solide=False)
    for i in range(13):
        x = xa + i * L / 12
        p.boite([x, 0.0, 9.6], [0.26, 4.25, 0.26], "acier_gris")
        p.boite([x, 3.6, (9.6 + z1) / 2], [0.12, 0.25, z1 - 9.6], "acier_gris", solide=False)              # (console)
    # halle du quai central : deux pans, lanterneau vitré au faîte, colonnes au milieu du quai
    z0, z1 = 19.0, 27.0
    zm = (z0 + z1) / 2
    p.toit([xm, 4.3, zm], [L + 2.0, 1.1, z1 - z0], [0.0, (z1 - z0) / 2], "tole_sombre")
    p.boite([xm, 5.2, zm], [L, 0.45, 1.6], "verre", solide=False)
    for zl in (z0, z1):
        p.boite([xm, 3.95, zl], [L + 2.0, 0.4, 0.06], "acier_gris", solide=False)
    for i in range(13):
        x = xa + i * L / 12
        p.boite([x, 0.0, zm], [0.28, 4.4, 0.28], "acier_gris")
    for i in range(6):                                                                              # (bancs)
        p.boite([xa + (i + 0.5) * L / 6, 0.0, zm + 0.6], [3.0, 0.45, 0.5], "bois_rouge", solide=False)


def passerelle(p):
    P = PASSERELLE
    x, l, t, h = P["x"], P["larg"], P["tablier"], P["treillis"]
    z_esc = P["z0"] + 2.0 * t + 1.0           # haut de l'escalier côté place (relevé : départ à z −11)
    zb = P["z1"]
    L = zb - z_esc
    zm = (z_esc + zb) / 2
    p.boite([x, t - 0.25, zm], [l, 0.25, L], "treillis_vert")
    for s in (-1, 1):
        p.boite([x + s * l / 2, t, zm], [0.12, 0.14, L], "treillis_vert", solide=False)
        p.boite([x + s * l / 2, t + h, zm], [0.14, 0.14, L], "treillis_vert", solide=False)
        n = int(L // 2.2)
        for i in range(n):                     # diagonales du treillis, alternées
            zi = z_esc + (i + 0.5) * L / n
            p.boite([x + s * l / 2, t + 0.07, zi], [0.08, h, 0.08], "treillis_vert", solide=False)
    for zp in (z_esc + 1.0, 4.0, 22.8, 34.0, zb - 1.0):          # piles hors des voies (la 2 s'y courbe vers z 16,7)
        p.boite([x, -0.6, zp], [0.5, t - 0.25 + 0.6, 0.5], "treillis_vert")
    # escaliers : côté place (le long de z, montant vers les voies) et au bout (redescendant)
    marches = int(t / 0.18)
    for i in range(marches):
        y = (i + 1) * t / marches
        p.boite([x, y - 0.18, z_esc - (marches - i) * 0.28 + 0.14], [l - 0.3, 0.18, 0.28], "beton")
        p.boite([x, y - 0.18, zb + (marches - i) * 0.28 - 0.14], [l - 0.3, 0.18, 0.28], "beton")
    return z_esc - marches * 0.28, zb + marches * 0.28


def gare() -> dict:
    p = Pieces()
    batiment(p)
    quais_et_halles(p)
    za, zb = passerelle(p)
    remplace = emprises(AILES[0][0], AILES[1][1], W0, W1) + emprises(X_QUAIS[0] - 1, X_QUAIS[1] + 1, W1, 27.0) \
        + emprises(PASSERELLE["x"] - 2, PASSERELLE["x"] + 2, za, zb)
    return dict(cle="gare_chamonix_mont_blanc", nom="Gare de Chamonix Mont-Blanc", x=C[0], z=C[1], y=SOL, cap=CAP,
                pieces=p, remplace=remplace)


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    d.setdefault("matieres", {}).update(MATIERES)
    neuf = gare()
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") != neuf["cle"]] + [neuf]
    t = d.setdefault("trains", {}).setdefault("train_mont_blanc_express_vallorcine_saint_gerv", {})
    t["gares_modelisees"] = sorted(set(t.get("gares_modelisees", [])) | {"Chamonix Mont Blanc"})
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print("%-28s %3d pièces, %d emprises" % (neuf["cle"], len(neuf["pieces"]), len(neuf["remplace"])))


if __name__ == "__main__":
    main()
