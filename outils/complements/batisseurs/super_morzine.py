"""Gare aval de la télécabine de Super-Morzine (Portes du Soleil) et passerelle piétonne suspendue voisine.

Silhouettes d'après des photographies prises sur place (références hors dépôt : rien n'en est copié, aucune inscription
ni marque reproduite) :
- gare perchée sur un éperon au-dessus du centre de Morzine : le moteur garde sa gare (quais, carénage, poulie, chalet
  d'accueil) ; s'y ajoutent une grande halle à charpente de bois sombre et toit à deux pans au-dessus des quais, et la
  sortie de ligne en porte-à-faux : deux longs carénages noirs inclinés, en lames, portés par une charpente d'acier en
  treillis, plancher bas en béton bordé d'un filet ;
- juste en sortie, chevalet de ligne n° 2 en treillis gris, en A, très incliné vers la gare : large plateforme à
  garde-corps au sommet, trains de galets montée et descente, passerelles grillagées ;
- tour d'ascenseur à côté de la gare (fût de béton évasé, cabine-belvédère vitrée sous un toit de chalet) et abri au
  pied : ascenseur du jeu entre le parking et le niveau des quais ;
- passerelle piétonne suspendue blanche : un pylône en treillis (deux mâts reliés, croix de contreventement), deux
  câbles porteurs et leurs suspentes verticales, tablier en treillis blanc à garde-corps, câble de stabilisation en arc
  sous le tablier, relié par des suspentes.
Mesuré : bout aval de la ligne et son axe (relevé de la carte), chevalet n° 2 (pylône de la carte, OpenStreetMap, nœud
8327282820), extrémités de la passerelle (OpenStreetMap, voie 52212697, pont suspendu, 2 nœuds ; absente de la BD TOPO
du décor), sol sous la passerelle (relief du relevé, pas de 25 m).
ESTIMÉ : toutes les cotes (aucun plan) — halle, carénages et leur pente, chevalet, tour d'ascenseur et sa place (lue
sur les photos, aucune donnée de carte), place du pylône de la passerelle (pas dans la carte), hauteurs du tablier aux
deux bouts, flèche des câbles, sections.

Usage : python3 outils/complements/batisseurs/super_morzine.py (puis outils/completer_station.py).
"""
import json
import math
from pathlib import Path

import numpy as np

from montenvers import Pieces

COMPLEMENT = Path(__file__).resolve().parent.parent / "portes-du-soleil.json"
RELEVE = Path(__file__).resolve().parents[3] / "target" / "releves" / "portes-du-soleil"
M_PAR_DEGRE, LAT0, LON0 = 111_320.0, 46.22, 6.76      # repère du relevé (station.json : origine)

LIGNE = "tcd6_super_morzine"
AVAL, AMONT = (46.1835453, 6.7035371), (46.1911508, 6.7179166)
CHEVALET = (46.1836889, 6.7038109)                     # pylône de la carte juste en sortie (n° 2 sur place)
PASSERELLE = ((46.18368, 6.703539), (46.184609, 6.705353))
QUAI = 962.34                 # niveau du quai du jeu (altitude aval du relevé ; vérifié au banc)
H_CABLE = 3.80                # câble au-dessus du quai (vehicule_remontee.hauteur_cable_gare, cabines)
DEMI_VOIE = 3.0               # voie du relevé : 6 m (ESTIMÉE)
PENTE_SORTIE = 0.10           # ESTIMÉ : pente du câble en sortie de gare, vers le premier pylône du jeu (d = 197 m)

MAT = {
    "bois_sombre": {"c": [0.24, 0.17, 0.12], "rug": 0.85},
    "bois_clair": {"c": [0.55, 0.38, 0.24], "rug": 0.85},
    "lames_noires": {"c": [0.11, 0.11, 0.12], "rug": 0.6, "metal": 0.2},
    "acier_gris": {"c": [0.55, 0.56, 0.57], "rug": 0.55, "metal": 0.5},
    "acier_blanc": {"c": [0.90, 0.91, 0.91], "rug": 0.5, "metal": 0.2},
    "beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9},
    "filet": {"c": [0.30, 0.30, 0.30, 0.55], "rug": 0.8},
    "tole_toit": {"c": [0.30, 0.29, 0.29], "rug": 0.6, "metal": 0.3},
    "vitre": {"c": [0.10, 0.14, 0.18], "rug": 0.1, "metal": 0.5},
    "galets": {"c": [0.12, 0.12, 0.12], "rug": 0.7},
}


def jeu(ll):
    lat, lon = ll
    return (lon - LON0) * M_PAR_DEGRE * math.cos(math.radians(LAT0)), -(lat - LAT0) * M_PAR_DEGRE


_SOL = None


def sol(x, z):
    """Sol du relevé (pas de 25 m, bilinéaire) en (x, z) du jeu."""
    global _SOL
    if _SOL is None:
        g = json.loads((RELEVE / "relief.grille").read_text())
        _SOL = g, np.fromfile(RELEVE / "relief.f32", dtype=np.float32).reshape(g["nz"], g["nx"])
    g, h = _SOL
    fx, fz = (x - g["x0"]) / g["pas"], (z - g["z0"]) / g["pas"]
    i, k = int(fx), int(fz)
    u, v = fx - i, fz - k
    return float(h[k, i] * (1 - u) * (1 - v) + h[k, i + 1] * u * (1 - v) + h[k + 1, i] * (1 - u) * v + h[k + 1, i + 1] * u * v)


def cap_vers(o, b) -> float:
    """Cap d'un édifice d'origine o tel que -z local aille vers b (x local en travers, vers la droite)."""
    n = math.dist(o, b)
    ux, uz = (b[0] - o[0]) / n, (b[1] - o[1]) / n
    return round(math.degrees(math.atan2(ux, -uz)), 2)


def vers_monde(o, cap, x, z):
    a = math.radians(cap)
    return o[0] + x * math.cos(a) - z * math.sin(a), o[1] + x * math.sin(a) + z * math.cos(a)


class P(Pieces):
    def barre(self, a, b, r=0.08, m="acier_gris"):
        self.append(dict(f="barre", c=[round(v, 2) for v in a], b=[round(v, 2) for v in b], r=r, m=m))

    def croix(self, a, b, r=0.05, m="acier_gris"):
        """Croix entre deux segments verticaux a = (bas, haut) et b = (bas, haut)."""
        self.barre(a[0], b[1], r, m)
        self.barre(a[1], b[0], r, m)


def gare() -> dict:
    O, U = jeu(AVAL), jeu(AMONT)
    cap = cap_vers(O, U)
    p = P()

    def y_sol(x, z):
        return sol(*vers_monde(O, cap, x, z)) - QUAI

    def y_cable(d):
        return H_CABLE + PENTE_SORTIE * max(d, 0.0)

    # --- halle à charpente de bois sombre au-dessus des quais (ESTIMÉ : 24 × 36 m, égout 10,5 m, faîte 15 m) --------
    # (posée sur des poteaux hors du gabarit : quais, carénage et chalet d'accueil du moteur — côté x > 0, de 8,9 à
    # 16,4 m de l'axe, faîte à 9,1 m — restent dessous ; poteaux sans collision)
    Z0, Z1, XH, DX = -2.0, 34.0, 6.5, 12.0
    EG, FA = 10.5, 15.0
    for x in (XH - DX, XH + DX):
        for z in (Z0 + 1.0, 9.0, 17.0, 25.0, Z1 - 1.0):
            p.barre([x, y_sol(x, z) - 1.0, z], [x, EG, z], 0.22, "bois_sombre")
            # aisseliers vers la sablière
            p.barre([x, EG - 2.0, z], [x + (XH - x) * 0.18, EG, z], 0.10, "bois_sombre")
        p.boite([x, EG - 0.5, (Z0 + Z1) / 2], [0.4, 0.5, Z1 - Z0], "bois_sombre", solide=False)
    for z in (Z0 + 1.0, 9.0, 17.0, 25.0, Z1 - 1.0):
        # fermes : entrait, poinçon, arbalétriers
        p.barre([XH - DX, EG, z], [XH + DX, EG, z], 0.16, "bois_sombre")
        p.barre([XH, EG, z], [XH, FA, z], 0.12, "bois_sombre")
        for s in (-1, 1):
            p.barre([XH + s * DX, EG, z], [XH, FA, z], 0.14, "bois_sombre")
    lt = Z1 - Z0 + 3.0
    p.boite([XH, EG - 0.15, (Z0 + Z1) / 2 - 0.5], [2 * DX + 3.0, 0.15, lt], "bois_sombre", solide=False)
    p.toit([XH, EG, (Z0 + Z1) / 2 - 0.5], [2 * DX + 3.0, FA - EG, lt], [DX + 1.5, 0.0], "tole_toit", solide=False)
    # pignon du fond fermé en bardage sombre (quatre assises sous la pente), pignon côté ligne ouvert
    for k in range(4):
        h = (FA - EG) / 4
        p.boite([XH, EG + k * h, Z1 + 0.6], [(2 * DX + 1.0) * (1 - (k + 0.5) / 4), h, 0.2], "bois_sombre", solide=False)
    p.boite([XH, EG - 3.0, Z1 + 0.6], [2 * DX + 1.0, 3.0, 0.2], "bois_sombre", solide=False)
    # bandeau de bois clair sous l'égout, côtés longs
    for s in (-1, 1):
        p.boite([XH + s * (DX + 0.25), EG - 1.4, (Z0 + Z1) / 2], [0.12, 0.9, Z1 - Z0], "bois_clair", solide=False)

    # --- sortie en porte-à-faux : deux carénages noirs inclinés au-dessus des câbles ---------------------------------
    D0, D1 = -1.0, 20.0           # du nez (0) vers la ligne, ESTIMÉ
    for s in (-1, 1):
        x = s * DEMI_VOIE
        for k in range(6):
            # lames des joues (bardage), de part et d'autre du câble
            for c in (-1, 1):
                yk = 0.9 + 0.32 * k
                p.barre([x + c * 1.15, y_cable(D0) + yk, -D0], [x + c * 1.15, y_cable(D1) + yk, -D1], 0.11, "lames_noires")
        for c in (-0.9, -0.3, 0.3, 0.9):
            p.barre([x + c, y_cable(D0) + 2.75, -D0], [x + c, y_cable(D1) + 2.75, -D1], 0.17, "lames_noires")
        # charpente en treillis sous les carénages (ESTIMÉ : palées tous les 7 m jusqu'au sol)
        for d in (6.0, 13.0, 19.0):
            for c in (-1.3, 1.3):
                p.barre([x + c, y_sol(x + c, -d) - 1.0, -d - 1.5], [x + c, y_cable(d) + 0.8, -d], 0.12)
            p.barre([x - 1.3, y_cable(d) + 0.8, -d], [x + 1.3, y_cable(d) + 0.8, -d], 0.09)
        for c in (-1.3, 1.3):
            p.barre([x + c, y_cable(D0) + 0.8, -D0], [x + c, y_cable(D1) + 0.8, -D1], 0.10)
            for d0, d1 in ((0.0, 6.0), (6.0, 13.0), (13.0, 19.0)):
                p.barre([x + c, y_cable(d0) + 0.8, -d0], [x + c, y_cable(d1) - 3.0, -d1], 0.06)
    # plancher bas en béton, filet de sécurité incliné vers le dehors (sous le gabarit des cabines)
    p.boite([0, -2.6, -6.0], [2 * DEMI_VOIE + 5.0, 0.5, 12.0], "beton")
    for s in (-1, 1):
        p.boite([s * (DEMI_VOIE + 3.3), -2.3, -6.0], [1.6, 0.04, 12.0], "filet", solide=False)
    p.boite([0, -2.3, -12.8], [2 * DEMI_VOIE + 5.0, 0.04, 1.6], "filet", solide=False)
    for s in (-1, 1):
        p.boite([s * (DEMI_VOIE + 2.3), -2.6 - 3.0, -1.0], [0.8, 3.0, 0.8], "beton")

    # --- chevalet n° 2 : treillis gris en A, incliné vers la gare -------------------------------------------------
    a = math.radians(cap)
    d2 = (jeu(CHEVALET)[0] - O[0]) * math.sin(a) - (jeu(CHEVALET)[1] - O[1]) * math.cos(a)
    yt = y_cable(d2) - 0.45                  # dessous des galets
    pieds = []
    for s in (-1, 1):
        for dz in (-1.2, 1.2):
            xb, zb = s * 5.0, -(d2 + 6.0) + dz          # pieds écartés, 6 m plus loin que le sommet (ESTIMÉ)
            xt, zt = s * 1.6, -d2 + dz * 0.5
            yb = y_sol(xb, zb) - 1.0
            pieds.append(((xb, yb, zb), (xt, yt - 0.6, zt)))
            p.barre([xb, yb, zb], [xt, yt - 0.6, zt], 0.20)
            p.boite([xb, yb - 0.5, zb], [1.2, 1.2, 1.2], "beton")
    # treillis : montants et diagonales entre les jambes, à cinq niveaux
    for j in range(1, 6):
        t0, t1 = (j - 1) / 5.0, j / 5.0

        def pt(pd, t):
            (xb, yb, zb), (xt, ytt, zt) = pd
            return [xb + (xt - xb) * t, yb + (ytt - yb) * t, zb + (zt - zb) * t]
        for i0, i1 in ((0, 1), (2, 3), (0, 2), (1, 3)):
            p.barre(pt(pieds[i0], t1), pt(pieds[i1], t1), 0.07)
            p.barre(pt(pieds[i0], t0), pt(pieds[i1], t1), 0.05)
    # tête : poutre transversale, plateforme grillagée à garde-corps, trains de galets montée et descente
    p.boite([0, yt - 0.9, -d2], [2 * DEMI_VOIE + 3.6, 0.5, 2.2], "acier_gris", solide=False)
    p.boite([0, yt - 0.4, -d2 + 1.8], [2 * DEMI_VOIE + 4.0, 0.06, 1.4], "filet", solide=False)
    for xg in (-(DEMI_VOIE + 2.0), DEMI_VOIE + 2.0):
        p.barre([xg, yt + 0.6, -d2 + 2.5], [xg, yt + 0.6, -d2 - 2.5], 0.04)
        p.barre([xg, yt - 0.4, -d2 + 2.5], [xg, yt + 0.6, -d2 + 2.5], 0.04)
        p.barre([xg, yt - 0.4, -d2 - 2.5], [xg, yt + 0.6, -d2 - 2.5], 0.04)
    p.barre([-(DEMI_VOIE + 2.0), yt + 0.6, -d2 + 2.5], [DEMI_VOIE + 2.0, yt + 0.6, -d2 + 2.5], 0.04)
    for s in (-1, 1):
        x = s * DEMI_VOIE
        # balancier (ESTIMÉ : 8 galets, 4,2 m) posé sous le câble, et ses flasques
        p.boite([x, yt - 0.25, -d2], [0.22, 0.25, 4.2], "acier_gris", solide=False)
        for k in range(8):
            zg = -d2 - 1.85 + k * 0.53
            p.append(dict(f="barre", c=[round(x - 0.12, 2), round(yt + 0.12, 2), round(zg, 2)],
                          b=[round(x + 0.12, 2), round(yt + 0.12, 2), round(zg, 2)], r=0.2, m="galets"))
        # passerelle grillagée le long du balancier, côté extérieur
        p.boite([x + s * 1.1, yt - 0.45, -d2], [0.8, 0.05, 5.0], "filet", solide=False)

    # --- tour d'ascenseur et abri au pied (ESTIMÉ : place lue sur les photos, à droite de la gare vue de l'aval, au-delà
    # du chalet d'accueil du moteur) ----------------------------------------------------------------------------------
    tx, tz = 22.0, 6.0
    yb = y_sol(tx, tz)
    fut = -yb - 1.0                           # du pied au plancher du belvédère, un peu sous le quai
    p.cyl([tx, yb - 1.0, tz], 1.5, fut + 1.0, "beton", r2=2.4)
    p.boite([tx, -0.35, tz], [5.4, 0.35, 5.4], "beton")
    p.boite([tx, 0.0, tz], [3.6, 2.7, 3.6], "vitre", solide=False)
    p.append(dict(f="garde_corps", c=[tx, 0.0, tz], r=2.6, h=1.1, m="acier_gris"))
    p.boite([tx, 2.7, tz], [4.4, 0.25, 4.4], "bois_sombre", solide=False)
    p.toit([tx, 2.95, tz], [5.6, 2.2, 5.6], [2.8, 0.0], "tole_toit", solide=False)
    for s in (-1, 1):
        p.boite([tx, 2.95, tz + s * 2.65], [4.6, 1.6, 0.15], "bois_clair", solide=False)
    # passerelle du belvédère vers l'arrière du chalet d'accueil (ESTIMÉ)
    p.boite([(tx - 2.7 + 16.6) / 2, -0.35, tz], [tx - 2.7 - 16.6, 0.35, 1.8], "beton")
    # abri au pied, porte côté parking
    p.boite([tx + 3.5, yb - 0.5, tz], [3.4, 3.0, 4.0], "bois_clair", solide=False)
    p.toit([tx + 3.5, yb + 2.5, tz], [4.4, 1.4, 5.0], [2.2, 0.0], "tole_toit", solide=False)
    p.append(dict(f="ascenseur", c=[tx + 2.2, round(yb, 2), tz], b=[tx - 3.6, 0.0, tz], r=1.2, m="acier_gris", vers=0.0))

    return dict(cle="gare_super_morzine", nom="Gare aval de la télécabine de Super-Morzine", x=round(O[0], 2),
                z=round(O[1], 2), y=QUAI, cap=cap, pieces=p)


def passerelle() -> dict:
    A, B = jeu(PASSERELLE[0]), jeu(PASSERELLE[1])
    cap = cap_vers(A, B)
    L = math.dist(A, B)
    ya, yb = QUAI + 0.3, QUAI + 4.5          # tablier aux deux bouts, ESTIMÉ (éperon / rive d'en face)
    p = P()

    def yt(d):                                # dessus du tablier, relatif à l'origine (bout A)
        return (yb - ya) * d / L

    def y_sol(d):
        return sol(*vers_monde(A, cap, 0.0, -d)) - ya

    PAN, W, HG = 8.0, 1.1, 1.25              # pas des panneaux, demi-largeur, garde-corps (ESTIMÉ)
    n = int(L // PAN)
    pas = L / n
    # tablier marchable : dalles de 1 panneau (petites marches de quelques centimètres) et culées
    for k in range(n):
        d0 = k * pas
        p.boite([0, yt(d0 + pas / 2) - 0.12, -(d0 + pas / 2)], [2 * W, 0.12, pas + 0.05], "acier_blanc")
    for d, sgn in ((0.0, 1), (L, -1)):
        p.boite([0, yt(d) - 3.0, -(d - sgn * 1.5)], [3.4, 3.0, 3.0], "beton")
    # poutres en treillis des deux rives : membrures haute et basse, diagonales, montants
    for s in (-1, 1):
        x = s * W
        p.barre([x, yt(0) + HG, 0], [x, yt(L) + HG, -L], 0.05, "acier_blanc")
        p.barre([x, yt(0) - 0.5, 0], [x, yt(L) - 0.5, -L], 0.08, "acier_blanc")
        for k in range(n):
            d0, d1 = k * pas, (k + 1) * pas
            p.barre([x, yt(d0) - 0.5, -d0], [x, yt(d1) + HG, -d1], 0.035, "acier_blanc")
            p.barre([x, yt(d1) - 0.5, -d1], [x, yt(d1) + HG, -d1], 0.035, "acier_blanc")
    # pylône : deux mâts en treillis reliés, croix de contreventement (ESTIMÉ : à 40 m du bout A, 10 m sur le tablier)
    DP, XM = 40.0, 2.4
    top = yt(DP) + 10.0
    base = y_sol(DP) - 1.0
    for s in (-1, 1):
        for dx in (-0.45, 0.45):
            for dz in (-0.45, 0.45):
                p.barre([s * XM + dx, base, -DP + dz], [s * XM + dx * 0.6, top, -DP + dz * 0.6], 0.06, "acier_blanc")
        p.boite([s * XM, base - 0.6, -DP], [1.6, 0.6, 1.6], "beton")
        # croix dans le plan de chaque mât
        hs = (top - base) / 6
        for k in range(6):
            y0, y1 = base + k * hs, base + (k + 1) * hs
            p.croix(([s * XM, y0, -DP - 0.45], [s * XM, y1, -DP - 0.45]), ([s * XM, y0, -DP + 0.45], [s * XM, y1, -DP + 0.45]),
                    0.03, "acier_blanc")
    # entretoises et croix entre les mâts, sous le tablier et au sommet
    for y in (base + (yt(DP) - 1.0 - base) * 0.5, yt(DP) - 1.0, top - 0.3):
        p.barre([-XM, y, -DP], [XM, y, -DP], 0.07, "acier_blanc")
    yc = yt(DP) - 1.0
    p.croix(([-XM, base + 1.0, -DP], [-XM, yc, -DP]), ([XM, base + 1.0, -DP], [XM, yc, -DP]), 0.05, "acier_blanc")
    p.croix(([-XM, yt(DP) + 3.0, -DP], [-XM, top - 0.3, -DP]), ([XM, yt(DP) + 3.0, -DP], [XM, top - 0.3, -DP]), 0.05,
            "acier_blanc")
    # câbles porteurs : du bout A au sommet du pylône, puis en chaînette jusqu'au bout B ; suspentes verticales
    XC = W + 0.15

    def y_porteur(d):
        if d <= DP:
            return yt(0) + HG + (top - yt(0) - HG) * d / DP
        t = (d - DP) / (L - DP)
        return yt(L) + HG + (top - yt(L) - HG) * (1 - t) ** 2
    for s in (-1, 1):
        x = s * XC
        prec = 0.0
        for k in range(1, n + 1):
            d = k * pas
            if prec < DP < d:
                p.barre([x, y_porteur(prec), -prec], [x, top, -DP], 0.04, "acier_blanc")
                prec = DP
            p.barre([x, y_porteur(prec), -prec], [x, y_porteur(d), -d], 0.04, "acier_blanc")
            if y_porteur(d) > yt(d) + HG + 0.3 and k < n:
                p.barre([x, y_porteur(d), -d], [s * W, yt(d) + HG, -d], 0.015, "acier_blanc")
            prec = d
    # câble de stabilisation en arc sous le tablier (ESTIMÉ : flèche 7 m), suspentes tous les deux panneaux
    for s in (-1, 1):
        x = s * (W + 0.4)

        def y_arc(d):
            return yt(d) - 0.5 - 7.0 * math.sin(math.pi * d / L)
        for k in range(0, n, 2):
            d0, d1 = k * pas, min((k + 2) * pas, L)
            p.barre([x, y_arc(d0), -d0], [x, y_arc(d1), -d1], 0.03, "acier_blanc")
            if k > 0:
                p.barre([x, y_arc(d0), -d0], [s * W, yt(d0) - 0.5, -d0], 0.012, "acier_blanc")
    return dict(cle="passerelle_super_morzine", nom="Passerelle piétonne suspendue de Super-Morzine",
                x=round(A[0], 2), z=round(A[1], 2), y=round(ya, 2), cap=cap, pieces=p)


SOURCE = (" Gare aval de Super-Morzine (Morzine) et passerelle suspendue voisine : silhouettes d'après des photographies"
          " prises sur place (références hors dépôt) — halle à charpente de bois sombre, carénages noirs de la sortie en"
          " porte-à-faux, chevalet n° 2 en treillis, tour d'ascenseur ; passerelle : extrémités d'OpenStreetMap (voie"
          " 52212697), pylône en treillis, porteurs, arc de stabilisation ; aucune inscription reproduite ; toutes les"
          " cotes ESTIMÉES.")


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    neufs = [gare(), passerelle()]
    cles = {e["cle"] for e in neufs}
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") not in cles] + neufs
    # gare amont (photos du 15/12/2026) : poulie motrice sur le chariot de tension, arbre vertical à cardans — la fiche
    # ne dit rien des gares motrice et tension, la règle de completer_station.py ne le trouverait pas
    d.setdefault("cables", {}).setdefault(LIGNE, {})["entrainement"] = "cardan_amont"
    if SOURCE not in d.get("sources", ""):
        d["sources"] = d.get("sources", "") + SOURCE
    # (mise en forme du fichier gardée — un niveau d'indentation —, mais une pièce et une matière par ligne)
    compacts = {}

    def marque(v):
        compacts["@%d@" % len(compacts)] = json.dumps(v, ensure_ascii=False)
        return "@%d@" % (len(compacts) - 1)
    d2 = dict(d, matieres={k: marque(v) for k, v in d["matieres"].items()},
              edifices=[dict(e, pieces=[marque(q) for q in e["pieces"]]) for e in d["edifices"]])
    texte = json.dumps(d2, ensure_ascii=False, indent=1)
    for k, v in compacts.items():
        texte = texte.replace('"%s"' % k, v)
    COMPLEMENT.write_text(texte + "\n", encoding="utf-8")
    for e in neufs:
        print("%-28s %3d pièces, cap %.2f°" % (e["cle"], len(e["pieces"]), e["cap"]))


if __name__ == "__main__":
    main()
