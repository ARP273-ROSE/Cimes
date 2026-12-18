#!/usr/bin/env python3
"""Édifices de l'Aiguille du Midi, écrits dans outils/complements/vallee-de-chamonix.json (clés « matieres », « edifices »).

    python outils/complements/batisseurs/aiguille_du_midi.py

Cotes ESTIMÉES en comparant des rendus (cimes/banc_modele.gd) à des photos publiques prises de l'ouest et depuis les
terrasses : flèche du piton central (fût brun, collerette argentée, pointe), salle vitrée en porte-à-faux, local
technique ; piton nord (bâtiments bardés de brun en gradins, rocher autour de la gare d'arrivée) et passerelle en
treillis vers le piton central. Repère d'un édifice : x vers l'est, z vers le sud, y vers le haut depuis le sol affiché.
"""
import array
import json
import math
import sys
from pathlib import Path

COMPLEMENT = Path(__file__).resolve().parent.parent / "vallee-de-chamonix.json"
MATIERES = {
    # granit du Mont-Blanc : doré (protogine patinée) avec des coulées grises — photos de l'ouest, soleil bas et midi
    "roche": {"c": [0.70, 0.57, 0.40], "rug": 0.95}, "roche_claire": {"c": [0.55, 0.52, 0.48], "rug": 0.95},
    "roche_grise": {"c": [0.50, 0.48, 0.45], "rug": 0.95},
    "rouille": {"c": [0.36, 0.21, 0.17], "rug": 0.7, "metal": 0.3}, "brun": {"c": [0.33, 0.24, 0.18], "rug": 0.8},
    "brun_sombre": {"c": [0.22, 0.17, 0.14], "rug": 0.8}, "alu": {"c": [0.80, 0.82, 0.84], "rug": 0.35, "metal": 0.5},
    "galva": {"c": [0.62, 0.64, 0.66], "rug": 0.5, "metal": 0.5}, "acier_sombre": {"c": [0.24, 0.25, 0.27], "rug": 0.5, "metal": 0.5},
    "vitre": {"c": [0.10, 0.14, 0.18], "rug": 0.1, "metal": 0.5}, "verre": {"c": [0.55, 0.72, 0.82, 0.40], "rug": 0.05, "metal": 0.3},
    "beton": {"c": [0.66, 0.65, 0.62], "rug": 0.9}, "blanc_gris": {"c": [0.82, 0.83, 0.82], "rug": 0.6},
    "neige": {"c": [0.94, 0.95, 0.98], "rug": 0.9}, "bardage": {"c": [0.32, 0.21, 0.17], "rug": 0.6, "metal": 0.3}, "platelage": {"c": [0.46, 0.34, 0.25], "rug": 0.9},
    "garde": {"c": [0.35, 0.33, 0.33, 0.55], "rug": 0.5, "metal": 0.5}, "feu": {"c": [1.0, 0.15, 0.10], "rug": 0.5, "emission": 2.0},
}


class Pieces(list):
    def boite(self, c, t, m, **k):
        self.append(dict(f="boite", c=[round(x, 2) for x in c], t=[round(x, 2) for x in t], m=m, **k))

    def cyl(self, c, r, h, m, r2=None, **k):
        e = dict(f="cylindre", c=[round(x, 2) for x in c], r=r, h=h, m=m, **k)
        if r2 is not None:
            e["r2"] = r2
        self.append(e)

    def garde(self, c, r, h=1.1):
        self.append(dict(f="garde_corps", c=c, r=r, h=h, m="galva"))


def piton_central() -> list:
    p = Pieces()
    zf = -4.9                                   # axe de la flèche (la salle vitrée déborde au nord)
    # salle vitrée du sommet, en porte-à-faux côté nord, dalle et acrotère clairs
    p.boite([0, -0.4, -2.5], [8.6, 0.4, 17.6], "beton")
    p.boite([0, 0, -5.5], [8.0, 5.0, 11.0], "vitre")
    for z in (-11.0, -8.25, -5.5, -2.75, 0.0):
        p.boite([0, 0, z], [8.1, 5.0, 0.16], "acier_sombre", solide=False)
    p.boite([0, 5.0, -2.5], [8.6, 0.45, 17.6], "alu")
    # cage de verre « pas dans le vide », suspendue à une potence brune au bord nord-ouest
    p.boite([-5.3, 2.6, -9.0], [2.4, 0.25, 2.2], "rouille", solide=False)
    p.boite([-5.4, 0.0, -9.0], [2.0, 0.08, 1.8], "verre", solide=False)
    for dx, dz, t in [(-1.0, 0, [0.05, 2.6, 1.8]), (0, -0.9, [2.0, 2.6, 0.05]), (0, 0.9, [2.0, 2.6, 0.05])]:
        p.boite([-5.4 + dx, 0.0, -9.0 + dz], t, "verre", solide=False)
    # flèche : jupe argentée, fût brun, collerette conique argentée, pointe brune
    p.cyl([0, 5.45, zf], 3.1, 2.2, "alu", r2=2.1)
    p.cyl([0, 7.65, zf], 2.1, 7.6, "rouille", r2=1.9)
    p.cyl([0, 15.25, zf], 2.0, 2.4, "alu", r2=0.75)
    p.cyl([0, 17.65, zf], 0.70, 8.0, "rouille", r2=0.60)
    p.cyl([0, 25.65, zf], 0.60, 1.6, "rouille", r2=0.05, solide=False)
    p.cyl([0, 27.2, zf], 0.16, 0.3, "feu", solide=False)
    # local technique au sud de la flèche, antennes, terrasse haute et son garde-corps
    p.boite([0, 5.45, 2.4], [4.2, 3.0, 4.0], "blanc_gris")
    p.boite([0, 8.45, 2.4], [4.6, 0.25, 4.4], "alu", solide=False)
    for dx, dz, h in [(-1.2, 1.4, 3.2), (0.9, 2.6, 4.0), (1.5, 1.2, 2.4)]:
        p.cyl([dx, 8.7, dz], 0.05, h, "galva", solide=False)
    p.boite([0.9, 11.2, 2.6], [1.1, 0.5, 0.1], "blanc_gris", solide=False)
    for sx in (-1, 1):
        p.boite([sx * 4.2, 5.45, 3.5], [0.06, 1.1, 5.6], "galva", solide=False)
    p.boite([0, 5.45, 6.2], [8.4, 1.1, 0.06], "galva", solide=False)
    return p


# --- relevé fin : modèle numérique de surface de l'IGN (RGE ALTI, licence ouverte), 300 × 300 points au pas de 1 m,
# centré sur 45,8789 N 6,8872 E, rangées du nord au sud (outils/complements/donnees/aiguille_du_midi_mns.f32)
MNS = Path(__file__).resolve().parent.parent / "donnees" / "aiguille_du_midi_mns.f32"
LAT0, LON0, ORIGINE = 45.8789, 6.8872, (45.915, 6.865)
M_LAT = 111320.0
NIVEAU_GARE = 3777.0                            # passerelle et pied des bâtiments (lu sur le relevé : bande à 3777)
NIVEAU_QUAI = 3781.0                            # plancher des quais, ESTIMÉ : la gare est donnée « à 3791 mètres » (reportage
#                                                 technique), pris pour le niveau des câbles ; le relevé met le toit de la halle
#                                                 d'arrivée vers 3792 m, une cabine suspendue n'y tient que dix mètres plus bas
NIVEAU_HALLE = 3794.0                           # toit de la halle au-dessus des deux couloirs
NIVEAU_TERRASSE = 3841.0                        # terrasse du piton central (lu sur le relevé)
BASE = 3600.0                                   # niveau 0 de la pièce « relief »
PAS = 2
BORD = 12                                       # m de raccord au relief du jeu, au bord du relevé
VOIE = 20.0                                     # écart des deux voies du 2e tronçon (reportage technique : « 20 m environ »)
# gare en porte-à-faux (réglage « arrivee_pente » du complément) : la cabine monte jusqu'au nez dans la pente du câble et
# s'y arrête, plancher au niveau du quai. Pente du câble au nez : 0,96 (9,59 m sur les 10 derniers mètres, câble à vide,
# banc d'audit des pylônes sur le paquet essai30) ; caisse de 5,6 × 3,0 m (moteur : Telepherique._demi_caisse) ;
# MARGE_CABINE sous le plancher (caisse et balancement) ESTIMÉE.
PENTE_ARRIVEE = 0.96
DEMI_CAISSE = 2.8
MARGE_CABINE = 2.0


def monde(lat: float, lon: float) -> tuple[float, float]:
    return ((lon - ORIGINE[1]) * M_LAT * math.cos(math.radians(ORIGINE[0])), -(lat - ORIGINE[0]) * M_LAT)


def lire_mns() -> list:
    brut = array.array("f")
    brut.frombytes(MNS.read_bytes())
    return [list(brut[k * 300:(k + 1) * 300]) for k in range(300)]


def grossier(releve: Path):
    """Relief de la station (maille large), interpolé : ce que le jeu affiche sous l'aiguille."""
    g = json.loads((releve / "relief.grille").read_text())
    r = array.array("f")
    r.frombytes((releve / "relief.f32").read_bytes())
    nx = g["nx"]

    def h(x: float, z: float) -> float:
        fx, fz = (x - g["x0"]) / g["pas"], (z - g["z0"]) / g["pas"]
        i, j = int(fx), int(fz)
        u, v = fx - i, fz - j
        return ((r[j * nx + i] * (1 - u) + r[j * nx + i + 1] * u) * (1 - v)
                + (r[(j + 1) * nx + i] * (1 - u) + r[(j + 1) * nx + i + 1] * u) * v)
    return h


def aiguille(releve: Path, gare: tuple[float, float], axe: tuple[float, float], pano=None) -> tuple[list, list]:
    """(pièces du rocher et des bâtiments du piton nord, pièces du piton central), repère : centre du relevé, y = BASE.
    `gare` : bout amont de la ligne ; `axe` : direction horizontale de la montée (unitaire) ; `pano` : (bout de la ligne
    du Panoramic, direction de son départ, niveau de son quai) ou None."""
    a = lire_mns()
    cx, cz = monde(LAT0, LON0)
    sol = grossier(releve)
    pos = lambda r, c: (c - 149.5, r - 149.5)                    # repère de l'édifice (m), depuis rangée/colonne
    # 1. bâtiments du piton nord : ce qui dépasse 3787,5 sur la plateforme ; le rocher s'arrête au niveau des quais
    bati = [[88 <= r <= 136 and 106 <= c <= 160 and a[r][c] >= 3787.5 for c in range(300)] for r in range(300)]
    # 2. passerelle : bande à 3777 entre les deux pitons ; dessous, le vide (minimum du voisinage)
    pont = [[124 <= r <= 146 and 142 <= c <= 164 and abs(a[r][c] - NIVEAU_GARE) < 0.8 and not bati[r][c] for c in range(300)]
            for r in range(300)]
    h = [row[:] for row in a]
    for r in range(300):
        for c in range(300):
            if bati[r][c]:
                h[r][c] = NIVEAU_GARE
            elif pont[r][c]:
                h[r][c] = min(a[rr][cc] for rr in range(r - 7, r + 8) for cc in range(c - 7, c + 8) if not pont[rr][cc]) 
            elif 160 <= r <= 192 and 144 <= c <= 176 and a[r][c] > NIVEAU_TERRASSE:
                h[r][c] = NIVEAU_TERRASSE                                   # (flèche et locaux : dessinés à part)
    # (au pied des façades, le relevé descend en pente sur 3 ou 4 m : ce n'est pas du rocher, c'est le mur vu en
    #  biais — ramené au rocher de 5 à 7 m plus loin, sinon il mange le bas des façades ; vu dans le jeu le 09/12/2026)
    pres = [[False] * 300 for _ in range(300)]
    for r in range(80, 145):
        for c in range(98, 168):
            if not bati[r][c] and any(bati[rr][cc] for rr in range(r - 4, r + 5) for cc in range(c - 4, c + 5)):
                pres[r][c] = True
    for r in range(80, 145):
        for c in range(98, 168):
            if pres[r][c]:
                loin = [h[rr][cc] for rr in range(r - 7, r + 8) for cc in range(c - 7, c + 8)
                        if not bati[rr][cc] and not pres[rr][cc]]
                if loin:
                    h[r][c] = min(h[r][c], max(min(loin), sorted(loin)[len(loin) // 4]))
    # (le relevé est en marches de quelques mètres sur les pentes de neige : adouci là où la moyenne en est proche)
    brut = [row[:] for row in h]
    for r in range(4, 296):
        for c in range(4, 296):
            if bati[r][c] or pres[r][c]:
                continue
            m = sum(brut[rr][cc] for rr in range(r - 3, r + 4) for cc in range(c - 3, c + 4)) / 49.0
            if abs(m - brut[r][c]) < 1.6:
                h[r][c] = m
    # 3. deux couloirs d'arrivée, un par voie, et la halle entre eux : rien au-dessus du câble ni dans la gare
    libre = [[False] * 300 for _ in range(300)]
    for r in range(60, 150):
        for c in range(100, 170):
            x, z = cx + c - 149.5 - gare[0], cz + r - 149.5 - gare[1]
            le_long = x * axe[0] + z * axe[1]                               # < 0 : avant l'arrivée
            lat = abs(x * axe[1] - z * axe[0])
            travers = abs(lat - VOIE / 2)                                   # (écart à l'axe de la voie la plus proche)
            # (et, dans la gare, toute la halle entre les deux voies : le quai central du moteur y passe)
            if (travers < 4.5 or (lat < VOIE / 2 and le_long > -6.0)) and -120.0 < le_long < 16.0:
                libre[r][c] = True
                # sous la caisse la plus basse qui couvre ce point (son centre DEMI_CAISSE plus bas dans la pente) ; derrière
                # les cabines à quai, le sol de la gare
                if le_long < DEMI_CAISSE + 0.7:
                    plafond = NIVEAU_QUAI + PENTE_ARRIVEE * min(le_long - DEMI_CAISSE, 0.0) - MARGE_CABINE
                else:
                    plafond = NIVEAU_QUAI - 0.4
                # (dans l'emprise bâtie, le fond du couloir est le quai ; ailleurs, le rocher s'efface sous le câble)
                h[r][c] = plafond if bati[r][c] else min(h[r][c], plafond)
    # 3 bis. gare du Panoramic : le relevé de surface y porte le toit de la vraie gare (3 783 à 3 784 m) ; laissé en
    #    rocher, il remplissait la caisse de la gare au-dessus du quai du moteur et les cabines partaient dans la roche.
    #    Sol de la gare au niveau du quai, puis vide sous le départ des cabines (pente de 1 pour 1 et 1 m de marge sous
    #    le quai, ESTIMÉES), sur la voie et 3 m de part et d'autre.
    if pano is not None:
        (ppx, ppz), (pux, puz), y_pano, demi_pano = pano
        for r in range(60, 240):
            for c in range(60, 240):
                x, z = cx + c - 149.5 - ppx, cz + r - 149.5 - ppz
                t = x * pux + z * puz                                      # > 0 : vers le départ des cabines
                lat = abs(x * puz - z * pux)
                if -12.0 < t <= 0.5 and lat < 5.0:
                    h[r][c] = min(h[r][c], y_pano - 0.5)
                elif 0.5 < t < 70.0 and lat < demi_pano:
                    h[r][c] = min(h[r][c], y_pano - 1.0 - (t - 0.5))
    # 4. raccord au relief du jeu sur les BORD derniers mètres du relevé : sans lui, le rocher fin finit en falaise
    #    au-dessus du relief du jeu (grande facette claire vue de l'est, essai du 09/12/2026)
    r0, r1, c0, c1 = 56, 244, 64, 236
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            d = min(r - r0, r1 - r, c - c0, c1 - c)
            if d < BORD and not bati[r][c]:
                g = sol(cx + c - 149.5, cz + r - 149.5)
                t = d / BORD
                h[r][c] = g + (h[r][c] - g) * t * t * (3 - 2 * t)
    pieces = Pieces()
    # rocher : un point sur PAS, troué là où le relief de la station le dépasse de plus de 4 m
    hs = []
    for r in range(r0, r1 + 1, PAS):
        for c in range(c0, c1 + 1, PAS):
            v = h[r][c]
            # (pas de trou sous le relief de la station : le jeu le dessine à maille de 25 m, plus bas que ses sommets ;
            #  un trou laissait des voiles de rocher suspendus — vu dans le jeu le 09/12/2026)
            hs.append(round(v - BASE, 1) if v > BASE else -1)
    nx, nz = (c1 - c0) // PAS + 1, (r1 - r0) // PAS + 1
    ox, oz = pos((r0 + r1) / 2, (c0 + c1) / 2)
    pieces.append(dict(f="relief", c=[ox, 0, oz], pas=PAS, n=[nx, nz], h=hs, m="roche", m_plat="neige", m_variante="roche_grise"))
    # bâtiments : par bandes de 3 m, un bloc par tronçon continu, à la hauteur médiane relevée
    for r in range(88, 137, 3):
        # toit de la halle : au-dessus des couloirs, dans l'emprise bâtie
        k = 106
        while k <= 160:
            if not any(bati[rr][k] and libre[rr][k] for rr in range(r, r + 3)):
                k += 1
                continue
            k1 = k
            while k1 <= 160 and any(bati[rr][k1] and libre[rr][k1] for rr in range(r, r + 3)):
                k1 += 1
            x, z = pos(r + 1, (k + k1 - 1) / 2)
            pieces.boite([x, NIVEAU_HALLE - BASE, z], [k1 - k, 0.3, 3.0], "bardage", solide=False)
            k = k1
        c = 106
        while c <= 160:
            if not any(bati[rr][c] and not libre[rr][c] for rr in range(r, r + 3)):
                c += 1
                continue
            d = c
            while d <= 160 and any(bati[rr][d] and not libre[rr][d] for rr in range(r, r + 3)):
                d += 1
            # (volumes nets, comme sur les vues aériennes : trois niveaux de toit seulement, un tronçon par niveau)
            def niveau(cc: int) -> float:
                hauts = sorted(a[rr][k] for rr in range(r, r + 3) for k in range(cc, min(cc + 3, d)) if bati[rr][k])
                v = hauts[len(hauts) // 2] - NIVEAU_GARE if hauts else 0.0
                return NIVEAU_GARE + (6.5 if v < 9.0 else (11.5 if v < 13.5 else (18.5 if 103 <= r < 118 else 16.0)))
            bornes = [c]
            for k in range(c + 3, d, 3):
                if niveau(k) != niveau(bornes[-1]):
                    bornes.append(k)
            bornes.append(d)
            for e, f in zip(bornes, bornes[1:]):
                toit = niveau(e)
                x, z = pos(r + 1, (e + f - 1) / 2)
                pieces.boite([x, NIVEAU_GARE - BASE - 14.0, z], [f - e, toit - NIVEAU_GARE + 14.0, 3.0], "bardage")   # (façades qui descendent dans la paroi)
                pieces.boite([x, toit - BASE, z], [f - e, 0.12, 3.0], "platelage", solide=False)
                # bords libres : garde-corps de terrasse, et bandeau vitré sous la terrasse si le mur est haut
                for cote, dx, dz, t in ((bati[r + 1][e - 1], -(f - e) / 2, 0.0, [0.06, 1.1, 3.0]), (bati[r + 1][f], (f - e) / 2, 0.0, [0.06, 1.1, 3.0]),
                                        (bati[r - 2][(e + f) // 2], 0.0, -1.5, [f - e, 1.1, 0.06]), (bati[r + 4][(e + f) // 2], 0.0, 1.5, [f - e, 1.1, 0.06])):
                    if cote or libre[r + 1][min(max(int((e + f) / 2 + dx * 1.3), 0), 299)]:
                        continue
                    pieces.boite([x + dx, toit - BASE + 0.12, z + dz], t, "garde", solide=False)
                    # rangées de fenêtres, un bandeau par étage (trois étages sous les grands toits)
                    for etage in range(3 if toit - NIVEAU_GARE >= 15.0 else (1 if toit - NIVEAU_GARE >= 9.0 else 0)):
                        v = [0.08 if t[0] < 1 else t[0] - 0.9, 1.1, 0.08 if t[2] < 1 else t[2] - 0.9]
                        pieces.boite([x + dx * 1.01, toit - BASE - 3.4 - 3.6 * etage, z + dz * 1.02], v, "vitre", solide=False)
            c = d
    # passerelle en treillis, d'un bout à l'autre de la bande relevée
    pts = [pos(r, c) for r in range(300) for c in range(300) if pont[r][c]]
    bouts = []
    if pts:
        mx, mz = sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)
        sxx = sum((q[0] - mx) ** 2 for q in pts)
        szz = sum((q[1] - mz) ** 2 for q in pts)
        sxz = sum((q[0] - mx) * (q[1] - mz) for q in pts)
        ang = 0.5 * math.atan2(2 * sxz, sxx - szz)
        ux, uz = math.cos(ang), math.sin(ang)
        along = [(q[0] - mx) * ux + (q[1] - mz) * uz for q in pts]
        d0, d1 = min(along) - 1.0, max(along) + 1.0
        portee = d1 - d0
        mx, mz = mx + ux * (d0 + d1) / 2, mz + uz * (d0 + d1) / 2
        cap = -math.degrees(math.atan2(ux, uz))                          # (une boîte tourne de -cap autour de la verticale)
        y = NIVEAU_GARE - BASE
        pieces.boite([mx, y - 0.35, mz], [2.6, 0.35, portee], "acier_sombre", cap=cap)
        px, pz = uz, -ux
        for s in (-1, 1):
            bx, bz = mx + px * s * 1.3, mz + pz * s * 1.3
            for dy, e in ((-0.35, 0.16), (2.2, 0.16), (1.05, 0.05)):
                pieces.boite([bx, y + dy, bz], [e, e, portee], "galva", cap=cap, solide=False)
            n = max(int(portee // 2.5), 2)
            for k in range(n + 1):
                d = -portee / 2 + portee * k / n
                pieces.boite([bx + ux * d, y - 0.35, bz + uz * d], [0.09, 2.7, 0.09], "galva", solide=False)
        bouts = [(mx + ux * s * (portee / 2 - 1.0), mz + uz * s * (portee / 2 - 1.0), -s * ux, -s * uz) for s in (-1, 1)]
        print("passerelle : %.1f m, cap %.0f°" % (portee, cap))
    # piton central : la flèche au point le plus haut du relevé
    rm, cm = max(((r, c) for r in range(160, 192) for c in range(144, 176)), key=lambda q: a[q[0]][q[1]])
    print("flèche : %.1f m au point (%d, %d) ; bâtiments nord : %d m²" % (a[rm][cm], rm, cm, sum(map(sum, bati))))
    fx, fz = pos(rm, cm)
    if bouts:
        # ascenseur du piton central : du bout sud de la passerelle (palier bas, sur le tablier) à la terrasse haute, à
        # côté de la flèche (palier haut sur le toit de la salle vitrée, hors de la jupe et du local technique) ; puits
        # dans le rocher, non dessiné ; sortie du palier bas vers la passerelle. Paliers ESTIMÉS.
        bx, bz, vx, vz = min(bouts, key=lambda q: math.hypot(q[0] - fx, q[1] - fz))
        pieces.append(dict(f="ascenseur", c=[round(bx, 2), NIVEAU_GARE - BASE, round(bz, 2)],
                           b=[round(fx + 3.2, 2), NIVEAU_TERRASSE - BASE, round(fz + 4.2, 2)], r=1.5,
                           vers=round(math.degrees(math.atan2(vz, vx)), 1), m="rouille"))
    return pieces, (fx, fz)


def main() -> None:
    releve = Path(sys.argv[1]) if len(sys.argv) > 1 else COMPLEMENT.parents[2] / "target" / "releves" / "vallee-de-chamonix"
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    gare = monde(45.8792938, 6.8869955)         # bouts de la ligne (relevé)
    aval = monde(45.9014593, 6.8848818)
    n = math.hypot(gare[0] - aval[0], gare[1] - aval[1])
    # Panoramic Mont-Blanc : bout de la ligne au piton central et départ vers Helbronner (relevé) ; quai au niveau que le
    # moteur lui donne (altitude du bout du profil relevé)
    ax, az = monde(45.8460038, 6.9316539)
    px, pz = monde(45.8787696, 6.8879441)
    n2 = math.hypot(ax - px, az - pz)
    ux, uz = (ax - px) / n2, (az - pz) / n2
    lp = json.loads((releve / "tph12_panoramic_mont_blanc.json").read_text(encoding="utf-8"))
    prof = lp["profil"] if isinstance(lp["profil"], list) else json.loads(lp["profil"])
    y_pano = float(lp["altitude_aval"]) + float(prof[-1][1])
    pieces, fleche = aiguille(releve, gare, ((gare[0] - aval[0]) / n, (gare[1] - aval[1]) / n),
                              ((px, pz), (ux, uz), y_pano, float(lp["voie"]) / 2 + 3.0))
    cx, cz = monde(LAT0, LON0)
    # le piton central dessiné à la main, la base de sa flèche (y = 5,45, z = -4,9) sur la terrasse relevée
    for q in piton_central():
        q = dict(q)
        q["c"] = [round(q["c"][0] + fleche[0], 2), round(q["c"][1] + NIVEAU_TERRASSE - BASE - 5.45, 2), round(q["c"][2] + fleche[1] + 4.9, 2)]
        pieces.append(q)
    # gare d'arrivée du Panoramic Mont-Blanc, au bout amont de sa ligne (relevé), sur l'arête est du piton central :
    # caisse blanche ouverte vers la ligne et sur le vide (photos de l'ouest : boîte claire à droite du piton) ; cotes
    # ESTIMÉES, toit d'après le relevé de surface (3 789 m), quai au niveau de celui du moteur (y_pano)
    cap = -math.degrees(math.atan2(ux, uz))
    gx, gz = px - ux * 5.0 - cx, pz - uz * 5.0 - cz
    y0, y1 = y_pano - BASE - 4.0, 3789.0 - BASE
    vx, vz = uz, -ux                                                    # (en travers de la ligne)
    for s in (-1, 1):
        pieces.boite([gx + vx * s * 4.3, y0, gz + vz * s * 4.3], [0.4, y1 - y0, 12.0], "blanc_gris", cap=cap)
        pieces.boite([gx + vx * s * 4.52 + ux * 1.0, y1 - 4.0, gz + vz * s * 4.52 + uz * 1.0], [0.06, 1.4, 8.0], "vitre", cap=cap, solide=False)
    pieces.boite([gx - ux * 5.8, y0, gz - uz * 5.8], [9.0, y1 - y0, 0.4], "blanc_gris", cap=cap)
    pieces.boite([gx, y1, gz], [9.4, 0.5, 12.4], "alu", cap=cap)
    pieces.boite([gx, y0 + 3.7, gz], [8.2, 0.3, 11.6], "beton", cap=cap)          # (quai d'embarquement, dessus au niveau y_pano)
    d.setdefault("matieres", {}).update(MATIERES)
    # (les édifices des autres bâtisseurs sont gardés)
    d["edifices"] = [{"cle": "aiguille_du_midi", "nom": "Aiguille du Midi — pitons nord et central", "x": round(cx, 1),
                      "z": round(cz, 1), "y": BASE, "cap": 0.0, "pieces": pieces}] \
        + [e for e in d.get("edifices", []) if e.get("cle") != "aiguille_du_midi"]
    d.setdefault("lignes", {}).setdefault("tph65_tph_aiguille_du_midi", {}).update({"altitude_amont": NIVEAU_QUAI, "sur": 120.0})
    # (le moteur pose la gare sur le relief AFFICHÉ au bout de la ligne : 40 m sous la gare avec le relief à 25 m ; le
    #  quai est imposé à son altitude, gare en porte-à-faux)
    # (gare aval du Plan de l'Aiguille aussi en porte-à-faux : sans sabot ni portique — gare bâtie —, le porteur filait à
    #  plat au-dessus du quai puis cassait au nez, « arrondi fantôme » en sortie, et la dalle pleine passait sous les
    #  cabines à quai, « posées par terre » ; retour d'essai de la 0.2.20)
    d.setdefault("cables", {}).setdefault("tph65_tph_aiguille_du_midi", {}).update({"quai_amont": NIVEAU_QUAI, "arrivee_pente": "les_deux"})
    # (Panoramic : le relief à 25 m met son quai à 3 761,7 m, 12,7 m sous celui du profil relevé où la gare est bâtie)
    d["cables"].setdefault("tph12_panoramic_mont_blanc", {})["quai_amont"] = round(y_pano, 2)
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")
    print(len(pieces), "pièces")


if __name__ == "__main__":
    main()
