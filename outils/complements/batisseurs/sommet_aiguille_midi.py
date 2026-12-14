#!/usr/bin/env python3
"""Retouche rejouable du complément de la vallée de Chamonix, édifice aiguille_du_midi : galerie du bout sud de la
passerelle à la gare du Panoramic Mont-Blanc, et gare refaite autour du demi-tour des cabines du jeu.
usage : retouche_midi.py FICHIER_COMPLEMENT   (sans effet si déjà appliquée)"""
import json
import math
import sys

p_fichier = sys.argv[1]
d = json.loads(open(p_fichier, encoding="utf-8").read())
e = next(x for x in d["edifices"] if x["cle"] == "aiguille_du_midi")
P = e["pieces"]
rel = next(q for q in P if q.get("f") == "relief")
if "galeries" in rel:
    print("déjà appliquée")
    sys.exit(0)

# --- repère de la gare du Panoramic : bout amont de la ligne (relevé), u vers Helbronner, v en travers
O = (45.915, 6.865)


def monde(lat, lon):
    return ((lon - O[1]) * 111320.0 * math.cos(math.radians(O[0])), -(lat - O[0]) * 111320.0)


am, av = monde(45.8787696, 6.8879441), monde(45.8460038, 6.9316539)
n = math.dist(am, av)
u = ((av[0] - am[0]) / n, (av[1] - am[1]) / n)
v = (u[1], -u[0])
p = (am[0] - e["x"], am[1] - e["z"])
CAP = -math.degrees(math.atan2(u[0], u[1]))            # (boîte : z local le long de u, x local le long de v)
QUAI = float(d["cables"]["tph12_panoramic_mont_blanc"]["quai_amont"]) - e["y"]
T0, T1 = -31.2, 1.0            # fond de la halle (3 m derrière le demi-tour des cabines : poulie à 24 m du bout, rayon 4 m) et façade
T_ROC = -12.0                  # derrière : halle basse adossée au rocher ; devant : la caisse claire visible de l'ouest
DEMI = 7.7                     # demi-largeur (voies à ± 4 m, quais de 3 m de part et d'autre)
PLAFOND, TOIT = 182.5, 189.0
SOCLE = 162.5


def pt(t, lat):
    return (p[0] + u[0] * t + v[0] * lat, p[1] + u[1] * t + v[1] * lat)


def boite(t0, t1, l0, l1, y0, y1, m, **k):
    c = pt((t0 + t1) / 2, (l0 + l1) / 2)
    q = {"f": "boite", "c": [round(c[0], 2), round(y0, 2), round(c[1], 2)], "t": [round(l1 - l0, 2), round(y1 - y0, 2), round(t1 - t0, 2)],
         "m": m, "cap": round(CAP, 3)}
    q.update(k)
    return q


def droite(x0, x1, y0, y1, z0, z1, m, **k):
    q = {"f": "boite", "c": [round((x0 + x1) / 2, 2), round(y0, 2), round((z0 + z1) / 2, 2)],
         "t": [round(x1 - x0, 2), round(y1 - y0, 2), round(z1 - z0, 2)], "m": m}
    q.update(k)
    return q


# 1. l'ancienne caisse de la gare (murs à ± 4,3 m : sur les voies du jeu, à ± 4 m ; mur du fond à 10,8 m du bout de la
#    ligne : les cabines font demi-tour 24 à 28 m derrière ce bout) est retirée
avant = len(P)
P[:] = [q for q in P if not (q.get("f") == "boite" and q.get("cap") is not None and abs(q["cap"] - CAP) < 0.01
                             and q.get("m") in ("blanc_gris", "vitre", "alu", "beton"))]
print("ancienne gare du Panoramic :", avant - len(P), "pièces retirées")

g = []
# 2. gare : dalle au niveau du quai du jeu, murs, plafond de la halle adossée, caisse claire devant, mur du fond percé
#    de la porte de la galerie (côté sud-ouest, derrière le demi-tour)
PORTE = (-6.8, -2.7)
g.append(boite(T0, T1, -DEMI, DEMI, SOCLE, QUAI, "beton"))
for s in (-1, 1):
    g.append(boite(T0 - 0.4, T1, s * DEMI - 0.2, s * DEMI + 0.2, SOCLE, PLAFOND, "blanc_gris"))
    g.append(boite(T_ROC, T1, s * DEMI - 0.2, s * DEMI + 0.2, PLAFOND, TOIT, "blanc_gris"))
    g.append(boite(T_ROC + 1.5, T1 - 1.5, s * (DEMI + 0.23), s * (DEMI + 0.23) + 0.06, TOIT - 4.0, TOIT - 2.6, "vitre", solide=False))
g.append(boite(T0 - 0.4, T0, -DEMI, PORTE[0], SOCLE, PLAFOND, "blanc_gris"))
g.append(boite(T0 - 0.4, T0, PORTE[1], DEMI, SOCLE, PLAFOND, "blanc_gris"))
g.append(boite(T0 - 0.4, T0, PORTE[0], PORTE[1], QUAI + 2.6, PLAFOND, "blanc_gris"))
g.append(boite(T0 - 0.4, T0, PORTE[0], PORTE[1], SOCLE, QUAI, "beton"))
g.append(boite(T0 - 0.4, T_ROC, -DEMI - 0.2, DEMI + 0.2, PLAFOND, PLAFOND + 0.4, "blanc_gris"))
g.append(boite(T_ROC - 0.4, T_ROC, -DEMI, DEMI, PLAFOND, TOIT, "blanc_gris"))
g.append(boite(T1 - 0.4, T1, -DEMI, DEMI, PLAFOND, TOIT, "blanc_gris"))
g.append(boite(T_ROC - 0.4, T1 + 0.2, -DEMI - 0.4, DEMI + 0.4, TOIT, TOIT + 0.5, "alu"))

# 3. galerie dans le piton central, plein est depuis le bout sud de la passerelle (tablier à 177,0) jusqu'à la porte du
#    fond de la gare : douze marches de 0,21 m, une tous les 1,96 m ; parois et voûte de rocher gris
X0, X1 = 8.0, 33.5
ZN, ZS = -6.2, -3.8
N = 13
giron = (X1 - X0) / N
chute = (177.0 - QUAI) / (N - 1)
for k in range(N):
    y = 177.0 - chute * k
    # (la première marche part sous le bout du tablier, 2 cm plus bas que lui)
    g.append(droite(7.2 if k == 0 else X0 + giron * k, X0 + giron * (k + 1), y - 0.5, y - (0.02 if k == 0 else 0.0), ZN, ZS, "beton"))
for k0 in range(0, N, 4):
    k1 = min(k0 + 4, N)
    y = 177.0 - chute * k0 + 2.6
    g.append(droite(X0 + giron * k0, X0 + giron * k1, y, y + 0.3, ZN - 0.3, ZS + 0.3, "roche_grise"))
# (le mur du fond de la gare coupe la galerie en biais : la paroi nord file plus loin que la paroi sud)
g.append(droite(9.6, 34.3, 173.5, 180.2, ZN - 0.3, ZN, "roche_grise"))
g.append(droite(6.9, 31.4, 173.5, 180.2, ZS, ZS + 0.3, "roche_grise"))
g.append(droite(6.9, 7.2, 173.5, 180.2, -5.6, ZS + 0.3, "roche_grise"))
# bouche de la galerie : le tablier de la passerelle entre dans le rocher sur ses quatre derniers mètres (le rocher
# relevé monte à 179-184 m au-dessus de lui : on butait sur la paroi 3,7 m avant le bout du tablier et le palier bas de
# l'ascenseur) ; parois et voûte de rocher le long du tablier, garde-corps pleins sur le reste de la passerelle (on
# tombait du tablier par ses côtés : lisses sans collision)
tab = next(q for q in P if q.get("f") == "boite" and q.get("m") == "acier_sombre" and q.get("cap") is not None and q["t"][0] == 2.6)
ct, lt, capt = tab["c"], tab["t"][2], tab["cap"]
ax = (-math.sin(math.radians(capt)), math.cos(math.radians(capt)))       # (vers le sud, le long du tablier)
tr = (ax[1], -ax[0])
DANS = 4.5


def le_long(s0, s1, e0, e1, y0, y1, m, **k):
    """Boîte le long du tablier : de s0 à s1 depuis son bout sud (négatif : vers le nord), de e0 à e1 en travers."""
    sm, em = (s0 + s1) / 2, (e0 + e1) / 2
    c = (ct[0] + ax[0] * (lt / 2 + sm) + tr[0] * em, ct[2] + ax[1] * (lt / 2 + sm) + tr[1] * em)
    q = {"f": "boite", "c": [round(c[0], 2), round(y0, 2), round(c[1], 2)], "t": [round(e1 - e0, 2), round(y1 - y0, 2), round(s1 - s0, 2)],
         "m": m, "cap": capt}
    q.update(k)
    return q


for sg in (-1, 1):
    g.append(le_long(-DANS, 0.0, sg * 1.45 - 0.15, sg * 1.45 + 0.15, 173.5, 180.2, "roche_grise"))
    g.append(le_long(-lt + 1.2, -DANS, sg * 1.27 - 0.03, sg * 1.27 + 0.03, 177.0, 178.1, "garde"))
g.append(le_long(-DANS, 0.3, -1.75, 1.75, 180.0, 180.3, "roche_grise"))
i = next(k for k, q in enumerate(P) if q.get("f") == "depart")
P[i:i] = g

# 4. rocher : ni dessiné ni solide dans la bouche de la galerie, la galerie et la halle (pièce « relief », clé
#    « galeries ») ; relief de la station (maille de 25 m, 10 à 25 m sous le rocher fin le long de la galerie, donc dans
#    la galerie et la halle) caché et sans collision sur leur emprise (clé « percer »)
c0 = pt((T0 + T_ROC) / 2, 0.0)
REC = 0.4                        # (les deux boîtes se recouvrent : arrondies, elles laissaient une lame de rocher entre elles)
T1G = T1 + 3.0                  # (rocher retiré jusqu'à 3 m devant la façade : une cabine qui se balance en sortant l'effleurait)
c1 = pt((T_ROC - REC + T1G) / 2, 0.0)
cb = (ct[0] + ax[0] * (lt / 2 - 2.9), ct[2] + ax[1] * (lt / 2 - 2.9))       # (bouche : 6,4 m le long du tablier, jusqu'à 0,3 m après son bout)
bouche = [round(cb[0] - 1.45, 2), round(cb[0] + 1.45, 2), 176.9, 180.0, round(cb[1] - 3.2, 2), round(cb[1] + 3.2, 2), round(capt, 3)]
rel["galeries"] = [
    bouche,
    [7.2, 35.0, 174.3, 180.0, ZN, ZS],
    [round(c0[0] - DEMI, 2), round(c0[0] + DEMI, 2), round(QUAI - 1.0, 2), PLAFOND, round(c0[1] - (T_ROC - T0) / 2, 2), round(c0[1] + (T_ROC - T0) / 2, 2), round(CAP, 3)],
    [round(c1[0] - DEMI, 2), round(c1[0] + DEMI, 2), round(QUAI - 1.0, 2), TOIT, round(c1[1] - (T1G - T_ROC + REC) / 2, 2), round(c1[1] + (T1G - T_ROC + REC) / 2, 2), round(CAP, 3)],
]
rel["percer"] = [8.6, 68.0, -9.5, 24.0]
d["sources"] += (" Aiguille du Midi, piton central : galerie du bout sud de la passerelle à la gare de départ du Panoramic"
                 " Mont-Blanc. Publié (guide de visite en ligne, description du parcours, sans plan coté) : passé la passerelle,"
                 " un réseau de galeries, d'ascenseurs et de terrasses dans le piton central mène à la gare du Panoramic."
                 " ESTIMÉS (aucun plan trouvé) : le tracé (galerie droite plein est, 25,5 m, douze marches de 0,21 m), sa"
                 " section (2,4 × 2,6 m), la gare (halle de 15,4 × 32 m autour du demi-tour des cabines du jeu, dont la poulie"
                 " est à 24 m derrière le bout de la ligne ; fond adossé au rocher, caisse claire devant), la porte au fond de"
                 " la halle. Rocher percé sur la galerie et la halle (clés « galeries » et « percer » de la pièce relief). Bout sud de"
                 " la passerelle : le tablier entre dans le rocher sur 4 m (bouche de la galerie), garde-corps pleins le long"
                 " de la passerelle (ESTIMÉS).")
open(p_fichier, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False))
print(len(P), "pièces ; gare : bout de ligne", [round(x, 2) for x in p], "quai", round(QUAI, 2), "cap", round(CAP, 2))
