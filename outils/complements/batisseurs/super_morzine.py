"""Gare aval de la télécabine de Super-Morzine (Portes du Soleil) et passerelle piétonne suspendue voisine.

Silhouettes d'après des photographies prises sur place (références hors dépôt : rien n'en est copié, aucune inscription
ni marque reproduite) :
- gare perchée sur un éperon au-dessus du centre de Morzine : le moteur garde sa gare (quais, carénage, poulie, chalet
  d'accueil) ; s'y ajoutent une grande halle à charpente de bois sombre et toit à deux pans au-dessus des quais, et la
  sortie de ligne en porte-à-faux : deux longs carénages noirs inclinés, en lames, portés par une charpente d'acier en
  treillis, plancher bas en béton bordé d'un filet ;
- premier appui juste en sortie : grande poutre en treillis inclinée, entre les deux brins, sur béquilles en V ; deux
  têtes de pylône posées dessus (galets, passerelles, portique de levage), la seconde porte le numéro 2 ;
- tour d'ascenseur au pied du talus : pavillon de bois au niveau du parking, fût de béton évasé à jambes de force,
  belvédère vitré sous un toit de chalet, tourelle, passerelle couverte vers la gare ; ascenseur à cabine du jeu ;
- passerelle piétonne suspendue blanche : deux portiques en treillis de part et d'autre de la gorge (deux mâts, croix
  de Saint-André dessus et dessous, traverse de bois laissée sans inscription), deux câbles porteurs paraboliques et
  leurs suspentes fines, tablier entre deux poutres triangulées qui servent de garde-corps, sous lui deux câbles de courbure inverse, câbles
  de retenue ancrés ;
- au pied : la rivière, le parking, la halle des sports et le chalet derrière le portique (volumes simples).
Mesuré : bout aval de la ligne et son axe (relevé de la carte), chevalet n° 2 (pylône de la carte, OpenStreetMap, nœud
8327282820), extrémités de la passerelle (OpenStreetMap, voie 52212697, pont suspendu, 2 nœuds ; absente de la BD TOPO
du décor), sol sous la passerelle (relief du relevé, pas de 25 m).
Place du portique aval de la passerelle : bâtiment de la BD TOPO à son pied (46,5 m de la gare, 10 m à gauche de l'axe).
ESTIMÉ : toutes les cotes (aucun plan) — halle, carénages, poutre et béquilles, altitude du câble au chevalet, tour
d'ascenseur et sa place (lue sur les photos, aucune donnée de carte), portique amont de la passerelle (symétrique de
l'autre), hauteurs des portiques et du tablier, flèche des câbles, ancrages, sections, rive et parking.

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
QUAI = 962.04                 # quai du jeu : altitude aval du relevé (962,34 m) moins 0,3 m, sol rasé d'une gare accrochée (banc_vues)
H_CABLE = 3.80                # câble au-dessus du quai (vehicule_remontee.hauteur_cable_gare, cabines)
DEMI_VOIE = 3.0               # voie du relevé : 6 m (ESTIMÉE)
D_TETES = (20.5, 27.0)        # les deux têtes posées sur la poutre (la 2e : pylône de la carte, rang 0 de la ligne)
H_TETE = 19.91                # ESTIMÉ : hauteur du câble donnée au moteur à la 2e tête, au-dessus du profil de la ligne
Y_TETE = 7.37                 # tangentes du câble à la 2e tête, au-dessus du quai (relevé au banc : banc_vues --cable)
D_NEZ = 1.62                  # le câble quitte l'horizontale de la gare
PENTE_SORTIE = (Y_TETE - H_CABLE) / (D_TETES[1] - D_NEZ)
PENTE_APRES = 0.022           # vers le pylône suivant, à 197 m (relevé au banc, moyenne des deux brins)

MAT = {
    "bois_sombre": {"c": [0.24, 0.17, 0.12], "rug": 0.85},
    "lames_sombres": {"c": [0.14, 0.14, 0.15], "rug": 0.55, "metal": 0.25},
    "acier_sombre": {"c": [0.34, 0.35, 0.36], "rug": 0.55, "metal": 0.5},
    "plaque_jaune": {"c": [0.90, 0.72, 0.10], "rug": 0.6},
    "eau_vive": {"c": [0.20, 0.27, 0.28], "rug": 0.15, "metal": 0.1},
    "enrochement": {"c": [0.42, 0.40, 0.37], "rug": 0.95},
    "enrobe": {"c": [0.27, 0.27, 0.28], "rug": 0.95},
    "peinture_sol": {"c": [0.85, 0.85, 0.83], "rug": 0.9},
    "bois_clair": {"c": [0.55, 0.38, 0.24], "rug": 0.85},
    "lames_noires": {"c": [0.11, 0.11, 0.12], "rug": 0.6, "metal": 0.2},
    "acier_gris": {"c": [0.55, 0.56, 0.57], "rug": 0.55, "metal": 0.5},
    "acier_blanc": {"c": [0.90, 0.91, 0.91], "rug": 0.5, "metal": 0.2},
    "crepi_blanc": {"c": [0.86, 0.85, 0.81], "rug": 0.9},
    "verre_garde": {"c": [0.70, 0.84, 0.90, 0.35], "rug": 0.08, "metal": 0.2},
    "platelage": {"c": [0.33, 0.27, 0.21], "rug": 0.9},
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

    # pignon côté ligne : bardage de bois au-dessus du passage des câbles
    for k in range(4):
        h = (FA - EG) / 4
        p.boite([XH, EG + k * h, Z0 - 0.4], [(2 * DX + 1.0) * (1 - (k + 0.5) / 4), h, 0.15], "bois_sombre", solide=False)
    p.boite([XH, 7.4, Z0 - 0.4], [2 * DX + 1.0, EG - 7.4, 0.15], "bois_sombre", solide=False)

    # --- encorbellement : dalle de béton sur voiles au-dessus du talus, filet sous la sortie (ESTIMÉ) ---------------
    p.boite([0, -2.6, -5.5], [2 * DEMI_VOIE + 5.0, 0.5, 11.0], "beton")
    for x in (-5.2, -1.8, 1.8, 5.2):
        for d0, d1 in ((-1.0, 2.0), (2.0, 5.0), (5.0, 8.0)):
            bas = max(y_sol(x, -(d0 + d1) / 2) - 1.5, -9.5 + 0.8 * d1)      # (voile en biais, en trois pas)
            if bas < -2.7:
                p.boite([x, bas, -(d0 + d1) / 2], [0.4, -2.6 - bas, d1 - d0], "beton")
    XF, DF0, DF1 = 6.4, 10.9, 14.2

    def filet(x, t):
        return [x, -2.2 + 0.9 * t * t, -(DF0 + (DF1 - DF0) * t)]
    for k in range(17):
        x = -XF + 2 * XF * k / 16
        p.barre(filet(x, 0.0), filet(x, 0.5), 0.012, "filet")
        p.barre(filet(x, 0.5), filet(x, 1.0), 0.012, "filet")
    for k in range(7):
        p.barre(filet(-XF, k / 6), filet(XF, k / 6), 0.012 if k < 6 else 0.03, "filet")
    for x in (-XF, -XF / 3, XF / 3, XF):
        p.barre([x, -2.5, -DF0], [x, -1.2, -DF1], 0.04, "acier_gris")

    return dict(cle="gare_super_morzine", nom="Gare aval de la télécabine de Super-Morzine", x=round(O[0], 2),
                z=round(O[1], 2), y=QUAI, cap=cap, pieces=p)


def y_cable(d):
    """Câble au-dessus du quai : droit de la gare à la 2e tête, arrondi sur son train de galets."""
    h, x = 2.2, d - D_TETES[1]
    if x <= -h:
        e = min(max(d, 0.0), 2 * D_NEZ)
        return H_CABLE + PENTE_SORTIE * (e * e / (4 * D_NEZ) + max(d - 2 * D_NEZ, 0.0))
    if x >= h:
        return Y_TETE + PENTE_APRES * x
    return Y_TETE + (PENTE_SORTIE + PENTE_APRES) / 2 * x - (PENTE_SORTIE - PENTE_APRES) / (4 * h) * (x * x + h * h)


def sortie() -> dict:
    """Capots inclinés des deux brins, poutre en treillis sur béquilles, les deux têtes de pylône."""
    O, U = jeu(AVAL), jeu(AMONT)
    cap = cap_vers(O, U)
    p = P()

    def y_sol(x, z):
        return sol(*vers_monde(O, cap, x, z)) - QUAI

    # --- capots : bardage nervuré gris foncé, un par brin, le long du câble (tranches de 0,5 m, une sur deux en
    # saillie : les nervures) ; ouverts dessous, le câble et la pince passent dedans, la cabine dessous ---------------
    D0, D1, PAS = -1.0, 17.0, 0.5
    for s in (-1, 1):
        x = s * DEMI_VOIE
        for k in range(int((D1 - D0) / PAS)):
            d = D0 + (k + 0.5) * PAS
            yc = y_cable(d)
            m = "lames_sombres" if k % 2 else "lames_noires"
            e = 0.03 if k % 2 else 0.0
            for c in (-1, 1):
                p.boite([x + c * 1.35, yc - 0.55, -d], [0.10 + e, 1.75, PAS + 0.01], m, solide=False)
            L = 1.40 + e / 2
            z0, z1 = -PAS / 2 - 0.005, PAS / 2 + 0.005
            p.append(dict(f="prisme", c=[round(x, 2), round(yc + 1.15, 2), round(-d, 2)], m=m, solide=False,
                          pts=[[-L, z0, 0.1], [-0.75, z0, 0.75 + e], [0.75, z0, 0.75 + e], [L, z0, 0.1],
                               [L, z1, 0.1], [0.75, z1, 0.75 + e], [-0.75, z1, 0.75 + e], [-L, z1, 0.1]]))

    # --- poutre en treillis inclinée, entre les deux brins ------------------------------------------------------------
    XB, DB0, DB1, NP = 1.15, 3.0, 28.4, 9

    def haut(d):
        return H_CABLE + PENTE_SORTIE * (d - D_NEZ) - 1.35

    def bas(d):
        return haut(d) - 2.1
    ds = [DB0 + (DB1 - DB0) * k / NP for k in range(NP + 1)]
    A = "acier_sombre"
    for c in (-XB, XB):
        p.barre([c, haut(DB0), -DB0], [c, haut(DB1), -DB1], 0.17, A)
        p.barre([c, bas(DB0), -DB0], [c, bas(DB1 - 1.6), -(DB1 - 1.6)], 0.17, A)
        p.barre([c, bas(DB1 - 1.6), -(DB1 - 1.6)], [c, haut(DB1), -DB1], 0.15, A)
        for k in range(NP):
            d0, d1 = ds[k], min(ds[k + 1], DB1 - 1.6)
            dm = (d0 + d1) / 2
            p.barre([c, bas(d0), -d0], [c, haut(dm), -dm], 0.09, A)
            p.barre([c, haut(dm), -dm], [c, bas(d1), -d1], 0.09, A)
    for k, d in enumerate(ds):
        p.barre([-XB, haut(d), -d], [XB, haut(d), -d], 0.08, A)
        if k < NP:
            p.barre([-XB, bas(d), -d], [XB, bas(d), -d], 0.08, A)
            q = min(ds[k + 1], DB1 - 1.6)
            p.barre([(-1) ** k * XB, bas(d), -d], [-(-1) ** k * XB, bas(q), -q], 0.06, A)
            p.boite([0, haut((d + q) / 2) - 0.75, -(d + q) / 2], [0.7, 0.04, q - d], "filet", solide=False)
    # appui sur la dalle de la gare
    for c in (-XB, XB):
        p.barre([c, -2.2, -DB0], [c, bas(DB0), -DB0], 0.17, A)
        p.barre([c, -2.2, -(DB0 + 5.0)], [c, bas(DB0 + 2.8), -(DB0 + 2.8)], 0.12, A)
    # capots portés par la poutre (traverses au-dessus du passage des cabines)
    for d in (5.0, 9.0, 13.0, 16.6):
        p.barre([-DEMI_VOIE + 1.3, y_cable(d) - 0.35, -d], [DEMI_VOIE - 1.3, y_cable(d) - 0.35, -d], 0.12, A)
        for c in (-XB, XB):
            p.barre([c, haut(d), -d], [c, y_cable(d) - 0.35, -d], 0.08, A)

    # --- béquilles en V : quatre jambes de chaque côté du nœud, écartées, sur massifs ---------------------------------
    jambes = []
    for c in (-1, 1):
        for dh, db, xb in ((22.4, 17.6, 3.1), (22.8, 27.0, 3.6), (26.6, 29.4, 2.4)):
            t, b = [c * XB, bas(dh), -dh], [c * xb, y_sol(c * xb, -db) - 0.8, -db]
            p.barre(t, b, 0.24, A)
            p.boite([b[0], b[1] - 1.5, b[2]], [1.0, 1.3, 1.0], "beton")
            jambes.append((t, b))

    def pt(j, t):
        return [u + (v - u) * t for u, v in zip(*jambes[j])]
    for t in (0.35, 0.7):
        for j in range(3):
            p.barre(pt(j, t), pt(j + 3, t), 0.08, A)
        for j in (0, 3):
            p.barre(pt(j, t), pt(j + 1, t), 0.08, A)
    for j in range(3):
        p.croix((pt(j, 0.7), pt(j, 0.35)), (pt(j + 3, 0.7), pt(j + 3, 0.35)), 0.06, A)

    # --- les deux têtes : tourelle, traverse, galets, passerelles, portique de levage -------------------------------
    for n, d in enumerate(D_TETES):
        yc = y_cable(d)
        p.cyl([0, haut(d) + 0.1, -d], 0.42, 0.45, A, solide=False)
        p.boite([0, yc - 0.85, -d], [2 * DEMI_VOIE - 0.5, 0.42, 0.5], A, solide=False)
        for s in (-1, 1):
            x = s * DEMI_VOIE
            for k in range(8):
                dg = d - 1.855 + k * 0.53
                yg = y_cable(dg) - 0.225
                p.barre([x - 0.07, yg, -dg], [x + 0.07, yg, -dg], 0.2, "galets")
                if k % 2 == 0:
                    y2 = y_cable(dg + 0.53) - 0.225
                    p.barre([x - s * 0.16, yg, -dg], [x - s * 0.16, y2, -(dg + 0.53)], 0.06, A)
            p.barre([x - s * 0.24, y_cable(d - 1.6) - 0.42, -(d - 1.6)], [x - s * 0.24, y_cable(d) - 0.5, -d], 0.08, A)
            p.barre([x - s * 0.24, y_cable(d) - 0.5, -d], [x - s * 0.24, y_cable(d + 1.6) - 0.42, -(d + 1.6)], 0.08, A)
            # passerelle grillagée à l'intérieur du train de galets, en marches le long de la pente
            for k in range(5):
                dg = d - 1.8 + k * 0.9
                p.boite([s * (DEMI_VOIE - 0.75), y_cable(dg) - 0.72, -dg], [0.6, 0.05, 0.7], "filet", solide=False)
            # arceaux du garde-corps
            for a0, a1 in ((0.5, 1.2), (1.4, 2.1)):
                for z in (-0.35, 0.35):
                    p.barre([s * a0, yc - 0.43, -d + z], [s * a0, yc + 0.6, -d + z], 0.025)
                    p.barre([s * a1, yc - 0.43, -d + z], [s * a1, yc + 0.6, -d + z], 0.025)
                    p.barre([s * a0, yc + 0.6, -d + z], [s * a1, yc + 0.6, -d + z], 0.025)
            # montant du portique, penché vers le dehors (il passe à l'intérieur de la pince)
            p.barre([s * 2.25, yc - 0.45, -d], [s * 2.95, yc + 2.1, -d], 0.11, A)
        p.barre([-3.35, yc + 2.1, -d], [3.35, yc + 2.1, -d], 0.12, A)
        if n == 1:
            p.boite([1.7, yc + 1.05, -d - 0.45], [0.62, 0.72, 0.04], "plaque_jaune", solide=False)
            p.append(dict(f="texte", c=[1.7, round(yc + 1.41, 2), round(-d - 0.49, 2)], t="2", vers=-90, h=0.45,
                          couleur=[0.05, 0.05, 0.05]))
            p.append(dict(f="texte", c=[1.7, round(yc + 1.41, 2), round(-d - 0.41, 2)], t="2", vers=90, h=0.45,
                          couleur=[0.05, 0.05, 0.05]))
    return dict(cle="sortie_super_morzine", nom="Sortie de ligne de la télécabine de Super-Morzine", x=round(O[0], 2),
                z=round(O[1], 2), y=QUAI, cap=cap, pieces=p)


# Tour d'ascenseur : bâtiment de la BD TOPO de 18,6 m au pied du talus (17 à 28 m à droite de l'axe, 27 à 38 m en aval)
TOUR = (23.0, 32.0)           # x, d dans le repère de la gare
SOL_TOUR = -22.1              # sol affiché devant la porte du bas (relevé au banc : banc_vues --sols)


def tour() -> dict:
    """Ascenseur piéton : pavillon de bois au niveau du parking, fût de béton évasé, belvédère vitré au niveau du quai,
    tête de bois, tourelle, passerelle couverte vers la gare. La cabine est celle du jeu (ascenseur_cabine.gd)."""
    O, U = jeu(AVAL), jeu(AMONT)
    cap = cap_vers(O, U)
    p = P()
    X, Z = TOUR[0], -TOUR[1]
    yb = SOL_TOUR
    # fût creux : trois murs, façade ouverte aux deux portes (côté vallée)
    for x in (-1.7, 1.7):
        p.boite([X + x, yb - 1.5, Z], [0.22, 4.6 - yb, 3.6], "beton")
    p.boite([X, yb - 1.5, Z + 1.7], [3.6, 4.6 - yb, 0.22], "beton")
    p.boite([X, yb + 2.85, Z - 1.72], [3.6, -yb - 3.2, 0.2], "beton")
    p.boite([X, yb - 1.5, Z], [3.4, 1.45, 3.4], "beton")
    p.append(dict(f="ascenseur", c=[X, yb, Z], b=[X, 0.0, Z], r=1.5, vers=-90.0, m="acier_gris", cabine=True,
                  noms=["Centre de Morzine", "Télécabine et passerelle"]))
    # évasement : anneaux de béton de plus en plus larges, jambes de force de bois
    for k in range(6):
        y0, e = -7.2 + 1.15 * k, 0.12 + 0.05 * (k + 1) ** 2
        for x in (-1, 1):
            p.boite([X + x * (1.8 + e / 2), y0, Z], [e, 1.16, 3.6 + 2 * e], "beton", solide=False)
        for z in (-1, 1):
            p.boite([X, y0, Z + z * (1.8 + e / 2)], [3.6, 1.16, e], "beton", solide=False)
    for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        for u, v in ((1.0, 0.45), (0.45, 1.0)):
            p.barre([X + a * 1.85 * u, yb + 6.0, Z + b * 1.85 * v], [X + a * 3.7 * u, -0.35, Z + b * 3.7 * v], 0.13, "bois_sombre")
    # belvédère : plancher autour du fût, garde-corps vitré, ouvert vers la passerelle
    G = 4.1
    for x in (-1, 1):
        p.boite([X + x * (G + 1.55) / 2, -0.3, Z], [G - 1.55, 0.3, 2 * G], "beton")
    p.boite([X, -0.3, Z - (G + 1.55) / 2], [3.1, 0.3, G - 1.55], "beton")
    p.boite([X, -0.3, Z + (G + 1.6) / 2], [3.1, 0.3, G - 1.6], "beton")
    XP = X - 2.6                                       # axe de la passerelle vers la gare
    vit = [([X, Z - G], [2 * G, 0.06]), ([X - G, Z], [0.06, 2 * G]), ([X + G, Z], [0.06, 2 * G]),
           ([(XP + 0.95 + X + G) / 2, Z + G], [X + G - XP - 0.95, 0.06])]
    for (x, z), (tx, tz) in vit:
        p.boite([x, 0.0, z], [tx, 1.1, tz], "verre_garde")
        p.boite([x, 1.1, z], [max(tx, 0.1), 0.06, max(tz, 0.1)], "acier_gris", solide=False)
    # tête de bois à deux pans, débordante
    for a in (-1, 1):
        for b in (-1, 1):
            p.barre([X + a * 3.8, 0.0, Z + b * 3.8], [X + a * 3.8, 3.3, Z + b * 3.8], 0.12, "bois_sombre")
            p.barre([X + a * 1.8, 1.8, Z + b * 3.8], [X + a * 3.8, 3.2, Z + b * 3.8], 0.08, "bois_sombre")
    for z in (-3.8, 3.8):
        p.boite([X, 3.1, Z + z], [8.2, 0.28, 0.22], "bois_sombre", solide=False)
        for k in range(3):
            p.boite([X, 3.38 + 0.75 * k, Z + z], [7.4 * (1 - (k + 0.5) / 3), 0.75, 0.12], "bois_clair", solide=False)
    p.toit([X, 3.35, Z], [10.0, 2.7, 9.8], [5.0, 0.0], "tole_toit", solide=False)
    # tourelle plus haute, derrière, côté talus
    XT, ZT = X + 2.3, Z + 7.2
    yt0 = sol(*vers_monde(O, cap, XT, ZT)) - QUAI - 1.5
    p.boite([XT, yt0, ZT], [4.0, -0.3 - yt0, 4.0], "beton")
    p.boite([XT, -0.3, ZT], [4.4, 5.9, 4.4], "crepi_blanc")
    p.boite([XT, 3.4, ZT - 2.24], [1.5, 1.5, 0.08], "vitre", solide=False)
    p.boite([XT - 2.24, 3.4, ZT], [0.08, 1.5, 1.5], "vitre", solide=False)
    for z in (-2.3, 2.3):
        for k in range(3):
            p.boite([XT, 5.6 + 0.6 * k, ZT + z], [4.8 * (1 - (k + 0.5) / 3), 0.6, 0.14], "bois_sombre", solide=False)
    p.toit([XT, 5.6, ZT], [6.4, 2.0, 6.6], [3.2, 0.0], "tole_toit", solide=False)
    # passerelle couverte, du belvédère à la gare (ESTIMÉ)
    def galerie(x0, z0, x1, z1, bords):
        cx, cz, tx, tz = (x0 + x1) / 2, (z0 + z1) / 2, abs(x1 - x0), abs(z1 - z0)
        p.boite([cx, -0.3, cz], [tx, 0.3, tz], "beton")
        for (gx, gz, lx, lz) in bords:
            p.boite([gx, 0.0, gz], [lx, 1.1, lz], "bois_clair")
    for g in GALERIE:
        galerie(*g)
    for z in (-24.0, -17.0, -10.0, -3.0):
        for x in (XP - 0.95, XP + 0.95):
            b = sol(*vers_monde(O, cap, x, z)) - QUAI - 1.0
            p.barre([x, min(b, -0.4), z], [x, 2.6, z], 0.1, "bois_sombre")
    p.toit([XP, 2.6, (Z + G - 1.5) / 2 - 0.5], [3.2, 0.9, 1.5 - Z - G + 1.0], [1.6, 0.0], "tole_toit", solide=False)
    # pavillon d'entrée, au niveau du parking
    ZE = Z - 4.7
    for x in (-4.0, 4.0):
        p.boite([X + x, yb - 1.0, ZE + 0.8], [0.25, 3.9, 4.2], "crepi_blanc")
        p.barre([X + x, yb, ZE - 2.4], [X + x, yb + 2.9, ZE - 2.4], 0.16, "bois_sombre")
        p.barre([X + x, yb + 1.7, ZE - 2.4], [X + x * 0.68, yb + 2.9, ZE - 2.4], 0.1, "bois_sombre")
    for x in (-2.9, 2.9):
        p.boite([X + x, yb - 1.0, ZE + 2.8], [2.2, 3.9, 0.25], "crepi_blanc")
    p.boite([X, yb - 1.0, ZE], [8.2, 1.0, 6.0], "enrobe")
    p.boite([X, yb + 2.9, ZE - 2.4], [8.6, 0.3, 0.24], "bois_sombre", solide=False)
    for k in range(3):
        p.boite([X, yb + 3.2 + 0.65 * k, ZE - 2.4], [7.6 * (1 - (k + 0.5) / 3), 0.65, 0.12], "bois_clair", solide=False)
    p.toit([X, yb + 3.1, ZE], [10.4, 2.3, 6.8], [5.2, 0.0], "tole_toit", solide=False)
    p.append(dict(f="texte", c=[X, round(yb + 3.5, 2), round(ZE - 2.5, 2)], t="ASCENSEUR", vers=-90, h=0.42,
                  couleur=[0.93, 0.9, 0.82]))
    # rampe d'accès de bois, du quai à la passerelle piétonne, par-dessus le talus (ESTIMÉ)
    def rampe(q, y0):
        """Prisme de sommets [x, d, dessus], posé sur y0."""
        p.append(dict(f="prisme", c=[0, y0, 0], m="platelage", pts=[[x, -d, round(y - y0, 3)] for x, d, y in q]))
    B = [(-6.9, 2.4, -0.06), (-6.9, 8.5, 1.95), (-6.9, 11.5, 1.95), (-10.9, 16.0, 0.49)]
    C = [(-5.1, 2.4, -0.06), (-5.1, 8.5, 1.95), (-5.1, 11.5, 1.95), (-10.8, 18.4, 0.49)]
    for k, y0 in enumerate((-0.8, 0.3, 0.1)):
        rampe([B[k], C[k], C[k + 1], B[k + 1]], y0)
        for u in (B, C):
            (x0, d0, y0r), (x1, d1, y1r) = u[k], u[k + 1]
            for h in (0.55, 1.05):
                p.barre([x0, y0r + h, -d0], [x1, y1r + h, -d1], 0.04, "bois_sombre")
            for t in (0.0, 0.5, 0.97):
                x, y, z = x0 + (x1 - x0) * t, y0r + (y1r - y0r) * t, -(d0 + (d1 - d0) * t)
                p.barre([x, y - 0.2, z], [x, y + 1.05, z], 0.05, "bois_sombre")
    p.append(dict(f="chemin", c=[0, 0, 0], nom="Parking, ascenseur, gare", pts=[
        [X, yb, Z - 9.0], [X, yb, Z - 3.2], [X, yb, Z], [X, 0.0, Z - 3.0], [XP, 0.0, Z - 3.0], [XP, 0.0, 0.5], [7.5, 0.0, 0.5]]))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="Gare, passerelle", pts=[
[-4.6, 0.0, 0.5], [-6.0, 0.0, -2.0], [-6.0, 1.95, -8.8], [-6.0, 1.95, -11.0], [-10.4, 0.55, -16.8], [-11.6, 0.9, -19.0],
        [-11.4, 1.5, -40.0], [-10.4, 2.9, -100.0],
        [-9.2, 4.4, -176.0]]))
    return dict(cle="tour_super_morzine", nom="Ascenseur de Super-Morzine", x=round(O[0], 2), z=round(O[1], 2), y=QUAI,
                cap=cap, pieces=p)


# dalles de la passerelle couverte : [x0, z0, x1, z1, [garde-corps (x, z, lx, lz)…]]
GALERIE = [[19.45, -27.9, 21.35, 1.5, [(19.5, -14.2, 0.08, 27.4), (21.3, -13.2, 0.08, 29.4)]],
           [7.0, -0.5, 19.45, 1.5, [(13.8, -0.46, 11.4, 0.08), (17.7, 1.46, 7.3, 0.08)]]]


def abords() -> dict:
    """Rivière et parking au pied de la gare (ESTIMÉ : bandes posées sur le relief, entre les routes de la BD TOPO)."""
    O, U = jeu(AVAL), jeu(AMONT)
    cap = cap_vers(O, U)
    p = P()

    def y_sol(x, d):
        return sol(*vers_monde(O, cap, x, -d)) - QUAI

    def dalle(x0, x1, d0, d1, ep, m):
        """Bande posée sur le relief : un coin par hauteur de sol."""
        q = [(x0, d1), (x1, d1), (x1, d0), (x0, d0)]
        hs = [y_sol(*c) + ep for c in q]
        y0, xm, dm = min(hs) - 0.6, (x0 + x1) / 2, (d0 + d1) / 2
        p.append(dict(f="prisme", c=[round(xm, 2), round(y0, 2), round(-dm, 2)], m=m, solide=False,
                      pts=[[round(c[0] - xm, 2), round(dm - c[1], 2), round(h - y0, 2)] for c, h in zip(q, hs)]))
    for k in range(12):
        x0, x1 = -66 + 11 * k, -55 + 11 * k
        dalle(x0, x1, 64.5, 72.5, 0.45, "eau_vive")
        dalle(x0, x1, 72.5, 74.0, 1.1, "enrochement")        # quai en pierres du côté du parking
        dalle(x0, x1, 63.5, 64.5, 0.75, "enrochement")
    for k in range(6):
        dalle(6 + 9 * k, 15 + 9 * k, 86.5, 95.5, 0.4, "enrobe")
    for k in range(17):
        x = 8 + 3 * k
        y = y_sol(x, 88.5)
        p.boite([x, y + 0.41, -89.0], [0.12, 0.02, 4.6], "peinture_sol", solide=False)
        if k % 3 != 1 and k < 16:                             # voitures : deux volumes chacune
            teinte = ("acier_blanc", "acier_sombre", "vitre", "acier_gris")[k % 4]
            p.boite([x + 1.5, y + 0.6, -89.0], [1.75, 0.65, 4.2], teinte, solide=False)
            p.boite([x + 1.5, y + 1.25, -89.2], [1.5, 0.5, 2.2], "vitre", solide=False)
    # halle des sports : emprise et hauteurs de la BD TOPO (égout 10,2 m, toit 8 m), que le décor écarte sous la ligne ;
    # soubassement et bandeaux blancs, panneaux de bois, grand toit sombre d'une seule pente (ESTIMÉ)
    X0, X1, F0, F1 = 7.0, 65.0, 111.0, 157.0
    xm, dm = (X0 + X1) / 2, (F0 + F1) / 2
    ys = y_sol(xm, F0) - 0.3
    p.boite([xm, ys - 3.0, -dm], [X1 - X0, 13.2, F1 - F0], "crepi_blanc")
    for y0, h in ((1.2, 2.6), (5.6, 3.6)):
        for k in range(14):
            x = X0 + 2.6 + 4.06 * k
            p.boite([x, ys + y0, -F0 + 0.12], [3.3, h, 0.2], "bois_clair" if (k + (y0 > 2)) % 3 else "vitre", solide=False)
        for k in range(11):
            p.boite([X0 - 0.12, ys + y0, -F0 - 2.4 - 4.1 * k], [0.2, h, 3.3], "bois_clair" if k % 3 else "vitre", solide=False)
    p.boite([xm, ys + 4.4, -F0 + 0.5], [X1 - X0 + 1.0, 0.7, 1.0], "crepi_blanc", solide=False)
    p.append(dict(f="prisme", c=[xm, round(ys + 9.9, 2), -dm], m="tole_toit",
                  pts=[[-31.0, -25.5, 7.8], [31.0, -25.5, 7.8], [31.0, 26.5, 0.5], [-31.0, 26.5, 0.5]]))
    # chalet blanc et bois derrière le portique : emprise et hauteurs de la BD TOPO (égout 5,9 m, toit 5,6 m)
    cx, cd = -29.0, 14.0
    yc = min(y_sol(-21, 23), y_sol(-37, 23))
    yh = y_sol(-29, 5) + 0.2
    p.boite([cx, yc - 1.0, -cd], [17.0, yh + 3.4 - yc + 1.0, 18.5], "crepi_blanc")
    p.boite([cx, yh + 3.4, -cd], [17.3, 2.9, 18.8], "bois_sombre")
    for z, v in ((-cd - 9.25, -90), (-cd + 9.25, 90)):
        p.fenetres([cx, yh + 0.9, z], v, 5, 3.1, 1.1, 1.3)
        p.fenetres([cx, yh + 4.2, z + (-0.15 if v < 0 else 0.15)], v, 4, 3.6, 1.1, 1.2)
    p.fenetres([cx + 8.5, yh + 0.9, -cd], 0, 4, 4.0, 1.1, 1.3)
    for k in range(3):
        for z in (-9.4, 9.4):
            p.boite([cx, yh + 6.3 + 1.3 * k, -cd + z], [17.3 * (1 - (k + 0.5) / 3), 1.3, 0.12], "bois_sombre", solide=False)
    p.toit([cx, yh + 6.2, -cd], [20.0, 4.6, 21.5], [10.0, 0.0], "tole_toit", solide=False)
    return dict(cle="abords_super_morzine", nom="Rivière et parking de Super-Morzine", x=round(O[0], 2),
                z=round(O[1], 2), y=QUAI, cap=cap, pieces=p)


def passerelle() -> list:
    A, B = jeu(PASSERELLE[0]), jeu(PASSERELLE[1])
    cap = cap_vers(A, B)
    L = math.dist(A, B)
    ya, yb = QUAI + 0.3, QUAI + 4.5          # tablier aux deux bouts, ESTIMÉ (éperon / rive d'en face)
    p = P()

    def yt(d):                                # dessus du tablier, relatif à l'origine (bout A)
        return (yb - ya) * d / L

    def y_sol(d):
        return sol(*vers_monde(A, cap, 0.0, -d)) - ya

    W, HG, BL = 1.1, 1.15, "acier_blanc"     # demi-largeur, hauteur du garde-corps (ESTIMÉ)
    # tablier marchable : panneaux en pente continue, culées
    n = 21
    pas = L / n
    for k in range(n):
        d0, d1 = k * pas, (k + 1) * pas + 0.03
        y0 = yt(d0) - 0.14
        p.append(dict(f="prisme", c=[0, round(y0, 3), round(-d0, 2)], m="platelage",
                      pts=[[-W, 0, 0.14], [W, 0, 0.14], [W, round(d0 - d1, 3), round(yt(d1) - y0, 3)],
                           [-W, round(d0 - d1, 3), round(yt(d1) - y0, 3)]]))
        for dt in (d0, d0 + pas / 2):                     # traverses débordantes sous le platelage de bois
            p.barre([-W - 0.45, yt(dt) - 0.3, -dt], [W + 0.45, yt(dt) - 0.3, -dt], 0.06, BL)
        p.barre([(-1) ** k * W, yt(d0) - 0.3, -d0], [-(-1) ** k * W, yt(d1) - 0.3, -d1], 0.03, BL)
    for d, sgn in ((0.0, 1), (L, -1)):
        p.boite([0, yt(d) - 3.0, -(d - sgn * 1.5)], [3.4, 3.0, 3.0], "beton")
    # deux poutres triangulées (membrures, diagonales en V) : elles servent de garde-corps ; lisse à mi-hauteur
    nv = 56
    pv = L / nv
    DG = 2 * pv                              # (le talus couvre le premier bout : on y monte de plain-pied)
    for x, k0 in ((-W, 2), (W, 3)):          # (à droite, ouvert où arrive la rampe d'accès)
        for h, r in ((HG, 0.055), (0.55, 0.02), (-0.3, 0.07)):
            dg = DG if h < 0 else k0 * pv
            p.barre([x, yt(dg) + h, -dg], [x, yt(L) + h, -L], r, BL)
        for k in range(k0, nv):
            d0, dm, d1 = k * pv, (k + 0.5) * pv, (k + 1) * pv
            p.barre([x, yt(d0) - 0.3, -d0], [x, yt(dm) + HG, -dm], 0.035, BL)
            p.barre([x, yt(dm) + HG, -dm], [x, yt(d1) - 0.3, -d1], 0.035, BL)
    # câbles porteurs : du massif au portique, parabole d'un portique à l'autre, puis l'autre massif ; suspentes
    D1P, D2P, XM, XC, HP = 37.3, L - 37.3, 2.75, 2.75, 14.0      # ESTIMÉ sauf D1P
    BAS = 1.9                                                   # porteur au-dessus du tablier au milieu

    def y_porteur(d):
        if d < D1P:
            return yt(0) + 0.9 + (yt(D1P) + HP - yt(0) - 0.9) * d / D1P
        if d > D2P:
            return yt(L) + 0.9 + (yt(D2P) + HP - yt(L) - 0.9) * (L - d) / (L - D2P)
        u = 2 * (d - D1P) / (D2P - D1P) - 1
        return yt(d) + BAS + (HP - BAS) * u * u
    q = P()                                                     # portiques, câbles : second édifice (600 pièces au plus)
    ds = [D1P * k / 9 for k in range(9)] + [D1P + (D2P - D1P) * k / 24 for k in range(24)] \
        + [D2P + (L - D2P) * k / 9 for k in range(10)]
    for s in (-1, 1):
        for d0, d1 in zip(ds, ds[1:]):
            q.barre([s * XC, y_porteur(d0), -d0], [s * XC, y_porteur(d1), -d1], 0.045, BL)
            if y_porteur(d0) > yt(d0) + HG + 0.3 and min(abs(d0 - D1P), abs(d0 - D2P)) > 1.0:
                q.barre([s * XC, y_porteur(d0), -d0], [s * W, yt(d0) - 0.3, -d0], 0.014, BL)
        for d, sg in ((0.0, 1), (L, -1)):                       # massifs d'ancrage des porteurs
            y = yt(d) + 0.9
            q.barre([s * XC, y, -d], [s * XC, y - 1.9, -d + sg * 5.0], 0.045, BL)
            q.boite([s * XC, y - 3.6, -d + sg * 5.4], [1.2, 1.9, 1.6], "beton")
    # câbles de stabilisation sous le tablier, de courbure inverse (bombés vers le haut : au plus près du tablier au
    # milieu, ancrés plus bas dans les deux versants), suspentes espacées
    def y_inverse(d):
        u = 2 * d / L - 1
        return yt(d) - 1.6 - 22.0 * u * u

    def sol_d(d):
        return sol(*vers_monde(A, cap, 0.0, -d)) - ya
    d_a = next(d for d in range(12, int(L / 2)) if y_inverse(d) > sol_d(d) + 0.2)
    d_b = next(d for d in range(int(L) - 8, int(L / 2), -1) if y_inverse(d) > sol_d(d) + 0.2)
    for s in (-1, 1):
        x = s * 1.45
        for k in range(20):
            d0, d1 = d_a + (d_b - d_a) * k / 20, d_a + (d_b - d_a) * (k + 1) / 20
            q.barre([x, y_inverse(d0), -d0], [x, y_inverse(d1), -d1], 0.035, BL)
            if k % 2 == 1:
                q.barre([x, y_inverse(d0), -d0], [s * W, yt(d0) - 0.3, -d0], 0.012, BL)
        for d in (d_a, d_b):
            q.boite([x, y_inverse(d) - 1.9, -d], [0.8, 1.2, 0.8], "beton")
    # portiques
    for D in (D1P, D2P):
        sommet = yt(D) + HP + 0.35
        base = {s: sol(*vers_monde(A, cap, s * XM, -D)) - ya for s in (-1, 1)}
        for s in (-1, 1):
            b = base[s] - 1.0
            q.boite([s * XM, b - 1.0, -D], [1.9, 1.7, 1.9], "beton")
            c = [(s * XM + dx, -D + dz) for dx, dz in ((-.42, -.42), (.42, -.42), (.42, .42), (-.42, .42))]
            for x, z in c:
                q.barre([x, b, z], [x, sommet, z], 0.07, BL)
            nn = max(int((sommet - b) / 1.75), 6)
            for k in range(nn):
                y0, y1 = b + (sommet - b) * k / nn, b + (sommet - b) * (k + 1) / nn
                for f in range(4):                              # une diagonale par face, en zigzag
                    a0, a1 = c[(f + k) % 4], c[(f + k + 1) % 4]
                    if f % 2 == k % 2 or f < 2:
                        q.barre([a0[0], y0, a0[1]], [a1[0], y1, a1[1]], 0.03, BL)
            q.boite([s * XM, sommet, -D], [1.15, 0.12, 1.15], BL, solide=False)
        # traverse du haut, croix au-dessus du passage ; dessous, deux croix entre traverses
        y4, bb = yt(D) + 4.0, max(base.values()) + 0.8
        ym = (bb + yt(D) - 0.8) / 2
        XI = XM - 0.42
        for z in (-0.4, 0.4):
            for y in (sommet - 0.15, sommet - 1.0, y4, yt(D) - 0.8, ym):
                q.barre([-XI, y, -D + z], [XI, y, -D + z], 0.07, BL)
        for k in range(6):
            x0, x1 = -XI + 2 * XI * k / 6, -XI + 2 * XI * (k + 1) / 6
            y0, y1 = (sommet - 1.0, sommet - 0.15) if k % 2 else (sommet - 0.15, sommet - 1.0)
            q.barre([x0, y0, -D - 0.4], [x1, y1, -D - 0.4], 0.035, BL)
        q.croix(([-XI, y4, -D], [-XI, sommet - 1.0, -D]), ([XI, y4, -D], [XI, sommet - 1.0, -D]), 0.08, BL)
        q.croix(([-XI, ym, -D], [-XI, yt(D) - 0.8, -D]), ([XI, ym, -D], [XI, yt(D) - 0.8, -D]), 0.06, BL)
        if ym - bb > 2.0:
            q.croix(([-XI, bb, -D], [-XI, ym, -D]), ([XI, bb, -D], [XI, ym, -D]), 0.06, BL)
        # traverse de bois (l'inscription du lieu n'est pas reproduite)
        q.boite([0, y4 - 0.35, -D], [2 * XI, 0.7, 0.14], "bois_clair", solide=False)
        # câbles de retenue, du portique au sol des deux côtés, vers la rive ; sous les cabines de la ligne voisine
        for s in (-1, 1):
            dr = D - 24.0 if D == D1P else D + 24.0
            xr = s * 20.0
            q.barre([s * XM, yt(D) + 5.0, -D], [xr, sol(*vers_monde(A, cap, xr, -dr)) - ya - 0.5, -dr], 0.04, BL)
            q.boite([xr, sol(*vers_monde(A, cap, xr, -dr)) - ya - 1.9, -dr], [0.9, 1.2, 0.9], "beton")
    com = dict(x=round(A[0], 2), z=round(A[1], 2), y=round(ya, 2), cap=cap)
    return [dict(cle="passerelle_super_morzine", nom="Passerelle piétonne suspendue de Super-Morzine", **com, pieces=p),
            dict(cle="portiques_super_morzine", nom="Portiques de la passerelle de Super-Morzine", **com, pieces=q)]


SOURCE = (" Gare aval de Super-Morzine (Morzine) et passerelle suspendue voisine : silhouettes d'après des photographies"
          " prises sur place (références hors dépôt) — halle à charpente de bois sombre, dalle en encorbellement, capots"
          " nervurés de la sortie, poutre en treillis sur béquilles portant deux têtes de pylône, tour d'ascenseur ;"
          " passerelle : extrémités d'OpenStreetMap (voie 52212697), deux portiques en treillis, porteurs paraboliques,"
          " tablier triangulé ; rivière, parking, halle des sports et chalet voisin en volumes simples ; aucune inscription de lieu ni marque reproduite ;"
          " toutes les cotes ESTIMÉES.")


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in MAT.items():
        d.setdefault("matieres", {}).setdefault(k, v)
    neufs = [gare(), sortie()] + passerelle() + [tour(), abords()]
    cles = {e["cle"] for e in neufs}
    d["edifices"] = [e for e in d.get("edifices", []) if e.get("cle") not in cles] + neufs
    # gare amont (photos du 15/12/2026) : poulie motrice sur le chariot de tension, arbre vertical à cardans — la fiche
    # ne dit rien des gares motrice et tension, la règle de completer_station.py ne le trouverait pas
    d.setdefault("cables", {}).setdefault(LIGNE, {})["entrainement"] = "cardan_amont"
    # deuxième tête de la sortie = premier pylône de la carte (à 27 m, écarté du relevé par sa distance à la gare), dessiné
    # par l'édifice ; altitude du câble ESTIMÉE, les hauteurs des suivants restent calculées par le moteur
    f = RELEVE / (LIGNE + ".json")
    lg = json.loads(f.read_text(encoding="utf-8"))
    ds = [D_TETES[1]] + [q["d"] for q in lg["pylones"] if q["d"] > D_TETES[1] + 10.0]
    d.setdefault("lignes", {})[LIGNE] = {"pylones_carte": ds, "hauteurs_pylones": [H_TETE] + [None] * (len(ds) - 1)}
    d["cables"][LIGNE]["pylones_batis"] = [0]
    if [LIGNE, "aval"] not in d.setdefault("gares_accrochees", []):
        d["gares_accrochees"].append([LIGNE, "aval"])           # (encorbellement : pas de remblai sous la gare)
    i0 = d.get("sources", "").find(" Gare aval de Super-Morzine (Morzine)")
    if i0 >= 0 and SOURCE not in d["sources"]:                   # (texte précédent remplacé)
        fin = d["sources"].find("ESTIMÉES.", i0) + len("ESTIMÉES.")
        d["sources"] = d["sources"][:i0] + d["sources"][fin:]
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
