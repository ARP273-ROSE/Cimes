#!/usr/bin/env python3
"""Aiguille du Midi, bâtiments du sommet redessinés sur les murs MESURÉS (LiDAR HD de l'IGN, coupes horizontales du nuage de
points : contours, niveaux des toits, profil de la flèche) : gare d'arrivée et bâtiments du piton nord, terrasse, salle
vitrée, local technique et flèche du piton central, cage de verre, galerie accrochée à la face ouest, toit du Panoramic.

    python outils/complements/batisseurs/batiments_aiguille_midi.py     (après rocher_aiguille_midi.py, AVANT
                                                                        acces_aiguille_midi.py ; peut être relancé)

Remplace les anciens volumes de « aiguille_du_midi » (bandes de 3 m) et de « aiguille_du_midi_details » (chevalet, coupole,
tube, terrasse) ; écrit l'édifice « aiguille_du_midi_bati », même repère (x est, z sud, y depuis 3 600 m).
Comparé à des photos aériennes (référence hors dépôt) : matières, rangées de fenêtres, tours pleines.
ESTIMÉ : baies et fenêtres (nombre, place), murs de la halle écartés de 1 à 2 m pour les quais du jeu, escalier de la terrasse
haute, intérieur, antennes.
"""
import json
import math

from aiguille_du_midi import COMPLEMENT

CLE = "aiguille_du_midi_bati"
d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
e = next(q for q in d["edifices"] if q["cle"] == "aiguille_du_midi")
g: list = []
DECK = 237.35                       # terrasse du piton central (mesurée)
HAUTE = 240.9                       # terrasse haute, sur la salle vitrée (mesurée)


def b(x0, x1, y0, y1, z0, z1, m, **k):
    g.append({"f": "boite", "c": [round((x0 + x1) / 2, 3), round(y0, 3), round((z0 + z1) / 2, 3)],
              "t": [round(x1 - x0, 3), round(y1 - y0, 3), round(z1 - z0, 3)], "m": m, **k})


def prisme(pts, y0, y1, m, dessus=None, **k):
    q = {"f": "prisme", "c": [0, round(y0, 3), 0], "h": round((y1 or 0) - y0, 3) if y1 else 1.0,
         "pts": [[round(p[0], 3), round(p[1], 3)] + ([round(p[2] - y0, 3)] if len(p) > 2 else []) for p in pts], "m": m, **k}
    if dessus:
        q["dessus"] = dessus
    g.append(q)


def cyl(x, y, z, r, h, m, r2=None, **k):
    g.append({"f": "cylindre", "c": [x, round(y, 3), z], "r": r, "h": round(h, 3), "m": m, **({"r2": r2} if r2 is not None else {}), **k})


def centre(pts):
    return sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)


def mur(a, c, y0, y1, ep, m, dehors=0.0, **k):
    """Panneau vertical le long de a→c, épaisseur ep, décalé de `dehors` vers la droite du parcours."""
    lg = math.dist(a, c)
    ux, uz = (c[0] - a[0]) / lg, (c[1] - a[1]) / lg
    x, z = (a[0] + c[0]) / 2 - uz * dehors, (a[1] + c[1]) / 2 + ux * dehors
    g.append({"f": "boite", "c": [round(x, 3), round(y0, 3), round(z, 3)], "t": [ep, round(y1 - y0, 3), round(lg, 3)], "m": m,
              "cap": round(-math.degrees(math.atan2(ux, uz)), 2), **k})


def fenetres(a, c, ys, n, l, h, dehors, m="vitre", marge=1.2):
    """n fenêtres par rangée, le long de a→c, du côté droit (dehors > 0) ou gauche (< 0) du mur."""
    lg = math.dist(a, c)
    ux, uz = (c[0] - a[0]) / lg, (c[1] - a[1]) / lg
    pas = (lg - 2 * marge) / n
    for y in ys:
        for i in range(n):
            s = marge + pas * (i + 0.5)
            p0 = (a[0] + ux * (s - l / 2), a[1] + uz * (s - l / 2))
            p1 = (a[0] + ux * (s + l / 2), a[1] + uz * (s + l / 2))
            mur(p0, p1, y, y + h, 0.08, m, dehors, solide=False)


def rambarde(pts, y, ferme=False, m="garde"):
    """Garde-corps solide : panneau de lisses, main courante."""
    for a, c in zip(pts, pts[1:] + (pts[:1] if ferme else [])):
        mur(a, c, y, y + 1.08, 0.06, m)
        mur(a, c, y + 1.06, y + 1.14, 0.10, "galva", solide=False)


def coupe(poly, axe, v, garde_inf):
    """Contour coupé par la droite (axe 0 : x = v, 1 : z = v)."""
    r = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        dp, dq = (v - p[axe], v - q[axe]) if garde_inf else (p[axe] - v, q[axe] - v)
        if dp >= 0:
            r.append(p)
        if dp * dq < 0:
            t = dp / (dp - dq)
            r.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return r


# --- 0. anciens volumes retirés -----------------------------------------------------------------------------------------
def ancien(q):
    if q.get("f") == "relief":
        return False
    x, y, z = q["c"]
    if q["f"] == "boite" and z < -8 and x < 5 and not q.get("cap"):
        return q["m"] in ("bardage", "platelage", "vitre", "garde") and not (y == 163 and q["t"][1] == 21)
    return 5 < x < 18 and 19 < z < 38 and y > 234.9 and q["f"] in ("boite", "cylindre")


n0 = len(e["pieces"])
e["pieces"] = [q for q in e["pieces"] if not ancien(q)]
for q in e["pieces"]:
    if q["f"] == "depart" and "terrasse" in q["nom"]:
        q["c"] = [16.5, DECK, 32.5]
    # toit du Panoramic : 3 785 m (relevé), et non 3 789
    if q["f"] == "boite" and abs(q["c"][1] - 182.5) < 0.01 and abs(q["t"][1] - 6.5) < 0.01:
        q["t"][1] = 2.6
    if q["f"] == "boite" and q["m"] == "alu" and abs(q["c"][1] - 189.0) < 0.01 and q["t"][0] > 15:
        q["c"][1], q["m"] = 185.1, "platelage"
    if q["f"] == "boite" and q["m"] == "vitre" and abs(q["c"][1] - 185.0) < 0.01 and abs(q["t"][1] - 1.4) < 0.01 and q["c"][0] > 40:
        q["c"][1] = 183.2
for q in d["edifices"]:
    if q["cle"] == "aiguille_du_midi_details":                      # remplacés plus bas
        q["pieces"] = []
d["edifices"] = [q for q in d["edifices"] if q["pieces"]]

# --- 1. piton nord ------------------------------------------------------------------------------------------------------
# (x < -36 à l'ouest ; couloir de sortie à garder libre : z -28,8 à -26,2, y jusqu'à 184)
RB, TO = "bardage", "platelage"
NO, NM, NS = (-30.3, -52.6), (-30.3, -44.0), (-32.4, -30.0)          # mur ouest de la halle
EN, EM, ES = (-1.6, -52.6), (-2.0, -42.0), (-2.5, -29.0)             # mur est
mur(NO, NM, 163, 191.0, 0.5, RB)
mur(NM, NS, 163, 193.4, 0.5, RB)
mur(EN, EM, 163, 191.0, 0.5, RB)
mur(EM, ES, 163, 193.4, 0.5, RB)
# pignons des pentes du toit nord
for p, q in ((NO, NM), (EN, EM)):
    prisme([(p[0] - 0.25, p[1], 191.2), (p[0] + 0.25, p[1], 191.2), (q[0] + 0.25, -46.0, 196.0), (q[0] + 0.25, q[1], 196.0),
            (q[0] - 0.25, q[1], 196.0), (q[0] - 0.25, -46.0, 196.0)], 190.9, None, RB, solide=False)
mur((NM[0], -44.2), (NM[0] - 0.3, -33.4), 193.4, 196.0, 0.5, RB, solide=False)
mur((EM[0], -42.2), (EM[0] - 0.35, -33.4), 193.4, 196.0, 0.5, RB, solide=False)
# toits : pente nord, plateau à 3 796 m, toit bas à 3 793 m
prisme([(-31.0, -53.4, 191.2), (-1.0, -53.4, 191.2), (-1.4, -46.0, 196.3), (-31.0, -46.0, 196.3)], 190.9, None, "tole_rouille", solide=False)
b(-31.0, -1.5, 196.0, 196.3, -46.0, -33.4, TO)
b(-31.0, -1.5, 193.4, 196.0, -33.7, -33.4, RB, solide=False)
prisme([(-31.0, -33.7), (-1.9, -33.7), (-2.3, -29.0), (-32.6, -29.0)], 193.1, 193.4, RB, TO)
rambarde([(-30.8, -33.5), (-30.8, -45.8), (-1.6, -45.8), (-1.8, -33.5)], 196.3)
# façade nord : volume entre les deux couloirs, linteau
prisme([(-20.3, -57.4), (-11.4, -57.4), (-11.2, -48.4), (-20.3, -48.4)], 163, 189.3, RB, "tole_rouille")
mur(NO, (-20.3, -52.6), 187.3, 191.0, 0.4, RB)
mur((-11.4, -52.6), EN, 187.3, 191.0, 0.4, RB)
mur((-20.3, -52.6), (-11.4, -52.6), 189.3, 191.0, 0.4, RB)
fenetres((-20.3, -57.4), (-11.4, -57.4), (178.2, 181.8, 185.4), 5, 0.7, 1.3, -0.03)
fenetres((-20.3, -57.4), (-20.3, -49.0), (181.8, 185.4), 3, 0.8, 1.3, 0.03, "eclairage")
fenetres((-11.4, -57.4), (-11.4, -49.0), (181.8, 185.4), 3, 0.8, 1.3, -0.03, "eclairage")
fenetres(NM, NS, (183.3, 186.9, 190.2), 6, 1.2, 1.3, 0.26)
fenetres(EM, ES, (183.3, 186.9), 6, 1.2, 1.3, -0.26)
# corps sud : derrière les quais, de part et d'autre et au-dessus du couloir de sortie
prisme([(-36.0, -26.0), (-38.2, -25.9), (-35.0, -19.0), (-30.0, -20.0), (-18.0, -23.3), (-9.0, -25.4), (-9.0, -26.0)], 163, 193.1, RB, TO)
prisme([(-32.4, -30.0), (-38.2, -26.0), (-36.0, -26.0), (-36.0, -29.0), (-32.4, -29.0)], 163, 193.1, RB, TO)
prisme([(-36.0, -29.0), (-9.0, -29.0), (-9.0, -26.0), (-36.0, -26.0)], 184.02, 193.1, RB, TO)
prisme([(-9.0, -29.0), (-3.9, -29.0), (-3.9, -25.9), (-9.0, -25.9)], 184.02, 188.4, RB, TO)
b(-9.0, -2.4, 188.4, 193.1, -29.1, -28.8, RB)
b(-4.1, -2.4, 163, 188.4, -29.1, -28.8, RB)
rambarde([(-31.6, -21.0), (-30.0, -20.2), (-18.0, -23.5), (-9.2, -25.6), (-9.2, -28.8)], 193.1)
rambarde([(-8.9, -26.1), (-4.1, -26.1), (-4.1, -28.6)], 188.4)
# tours pleines (ouest et sud), plus hautes que les toits
prisme([(-38.6, -26.0), (-36.4, -27.4), (-32.4, -20.0), (-34.9, -18.7)], 163, 196.6, RB, "tole_rouille")
prisme([(-28.2, -22.6), (-24.5, -23.2), (-24.5, -20.6), (-28.2, -19.6)], 163, 195.6, RB, "tole_rouille")
# terrasse basse du sud-ouest et gradin du sud
prisme([(-38.2, -25.4), (-49.0, -17.0), (-46.0, -10.6), (-34.2, -17.4), (-34.9, -18.9)], 163, 182.9, RB, TO)
rambarde([(-38.4, -25.2), (-48.8, -17.0), (-45.9, -10.8), (-34.3, -17.6)], 182.9)
prisme([(-34.9, -19.0), (-34.0, -16.9), (-10.0, -20.8), (-4.1, -21.2), (-4.1, -25.6), (-9.0, -25.4), (-18.0, -23.3), (-30.0, -20.0)], 163, 181.9, RB, TO)
rambarde([(-34.0, -17.1), (-10.0, -21.0), (-4.3, -21.4), (-4.3, -25.4)], 181.9)
fenetres((-34.0, -16.9), (-10.0, -20.8), (178.6,), 9, 1.5, 1.2, 0.03)
fenetres((-30.0, -20.0), (-18.0, -23.3), (182.9, 186.4, 189.9), 5, 1.4, 1.3, 0.03)
fenetres((-18.0, -23.3), (-9.0, -25.4), (182.9, 186.4, 189.9), 4, 1.4, 1.3, 0.03)
fenetres((-49.0, -17.0), (-46.0, -10.6), (178.6,), 3, 1.2, 1.2, -0.03)
fenetres((-46.0, -10.6), (-34.2, -17.4), (178.6,), 5, 1.4, 1.2, -0.03)
# toits : édicules, cheminées, antennes
b(-15.0, -10.0, 196.3, 198.2, -38.0, -35.0, RB)
b(-24.0, -21.5, 196.3, 197.6, -42.0, -39.5, "galva")
for x, z, y, hh in ((-34.5, -22.0, 196.6, 5.0), (-35.6, -24.0, 196.6, 3.2), (-26.0, -21.4, 195.6, 4.0), (-12.0, -36.5, 198.2, 4.5)):
    cyl(x, y, z, 0.05, hh, "galva", solide=False, cotes=6)
cyl(-33.6, 197.6, -20.6, 0.6, 0.12, "blanc_gris", solide=False, cotes=12)
# intérieur de la halle : lambris clair, luminaires, bancs, panneaux de lieu
def texte(x, y, z, vers, t, hh, m=(1.0, 1.0, 1.0)):
    g.append({"f": "texte", "c": [x, y, z], "t": t, "vers": vers, "h": hh, "couleur": list(m), "lumineux": True})


b(-21.9, -4.2, 181.0, 183.9, -29.18, -29.1, "clair", solide=False)
b(-32.0, -2.8, 184.05, 184.35, -29.35, -29.05, "volet_rouge", solide=False)
b(-21.0, -5.0, 185.2, 187.6, -29.2, -29.05, "panneau_bleu", solide=False)
texte(-13.0, 186.75, -29.24, -90.0, "AIGUILLE DU MIDI", 1.0)
texte(-13.0, 185.65, -29.24, -90.0, "3 777 m", 0.6)
b(-29.0, -22.2, 184.6, 185.3, -29.2, -29.05, "panneau_bleu", solide=False)
texte(-25.6, 184.95, -29.24, -90.0, "Sortie : passerelle, ascenseur", 0.32)
for k in range(5):
    b(-20.6 + 3.3 * k, -18.4 + 3.3 * k, 181.0, 181.45, -28.95, -28.5, "brun_sombre")
for x in (-28.0, -21.0, -15.8, -10.6, -3.6):
    b(x - 0.12, x + 0.12, 195.75, 195.95, -45.5, -34.5, "eclairage", solide=False)
    b(x - 0.12, x + 0.12, 192.9, 193.08, -33.0, -29.8, "eclairage", solide=False)
mur((-29.9, -47.5), (-31.9, -30.2), 183.9, 184.05, 0.12, "eclairage", solide=False)
mur((-2.1, -47.5), (-2.85, -30.2), 183.9, 184.05, 0.12, "eclairage", solide=False)
# charpente apparente : fermes en travers de la halle, au-dessus des câbles
for z in (-44.8, -40.6, -36.4):
    b(-30.8, -1.8, 195.1, 195.5, z - 0.15, z + 0.15, "acier_sombre", solide=False)
# arcs-guides de part et d'autre des deux couloirs, dans la pente d'arrivée (ESTIMÉS), tubes continus
for vx in (-10.0, 10.0):
    for c in (-1, 1):
        prec = None
        for i in range(8):
            dn = 1.3 * i
            lat = vx + c * (2.6 + 0.02 * dn * dn)
            q = [round(-15.84 - 0.0662 * dn + 0.9978 * lat, 2), round(181.0 - 0.96 * dn + 1.2, 2), round(-43.84 - 0.9978 * dn - 0.0662 * lat, 2)]
            if prec:
                g.append({"f": "barre", "c": prec, "b": q, "r": 0.09, "m": "acier_blanc"})
            if i % 3 == 0:
                g.append({"f": "barre", "c": q, "b": [q[0] + c * 0.7, q[1] - 0.5, q[2]], "r": 0.06, "m": "galva"})
            prec = q
# mât des câbles contre la façade nord (photos : pylône d'acier au coin nord-ouest)
for x in (-33.6, -31.6):
    for z in (-56.0, -54.0):
        b(x - 0.1, x + 0.1, 163, 186.5, z - 0.1, z + 0.1, "acier_sombre", solide=False)
for i in range(8):
    y = 165 + 2.8 * i
    for a, c in (((-33.6, -56.0), (-31.6, -56.0)), ((-33.6, -54.0), (-33.6, -56.0))):
        g.append({"f": "barre", "c": [a[0], y, a[1]], "b": [c[0], y + 2.8, c[1]], "r": 0.05, "m": "acier_sombre"})
b(-34.0, -31.2, 186.5, 186.8, -56.4, -53.6, "volet_rouge", solide=False)

# --- 2. piton central ----------------------------------------------------------------------------------------------------
XA, ZA, DG = 12.9, 33.8, 1.62                                          # gaine de l'ascenseur
PONT = [(-1.5, 30.2), (5.6, 28.0), (6.6, 24.0), (15.5, 19.5), (17.5, 23.9), (21.0, 24.3), (25.0, 32.0), (2.2, 41.0), (0.9, 33.4), (-1.2, 33.2)]
for q in (coupe(PONT, 0, XA - DG, True), coupe(PONT, 0, XA + DG, False)):
    prisme(q, DECK - 0.45, DECK, "beton", "dalles")
bande = coupe(coupe(PONT, 0, XA - DG, False), 0, XA + DG, True)
prisme(coupe(bande, 1, ZA - DG, True), DECK - 0.45, DECK, "beton", "dalles")
prisme(coupe(bande, 1, ZA + DG, False), DECK - 0.45, DECK, "beton", "dalles")
rambarde([(17.6, 24.1), (20.9, 24.5), (24.8, 31.9), (2.3, 40.8), (1.1, 33.6)], DECK)
for i in range(9):                                                     # béquilles sous le bord sud
    x = 3.5 + 2.6 * i
    z = 41.0 - (x - 2.2) * 9.0 / 22.8 - 0.4
    g.append({"f": "barre", "c": [x, DECK - 0.4, round(z, 2)], "b": [round(x - 0.5, 2), DECK - 4.5, round(z - 2.6, 2)], "r": 0.11, "m": "acier_sombre"})
# salle vitrée (café, musée) sous la terrasse haute
SALLE = [(2.1, 28.7), (6.4, 27.3), (7.5, 23.2), (15.5, 19.8), (17.6, 24.3), (19.5, 24.6), (18.6, 27.9), (11.2, 30.0), (9.2, 31.4), (9.2, 36.4), (3.0, 36.4), (2.3, 33.0)]
prisme(SALLE, DECK, HAUTE, RB, "dalles")
prisme([(centre(SALLE)[0] + (x - centre(SALLE)[0]) * 1.03, centre(SALLE)[1] + (z - centre(SALLE)[1]) * 1.03) for x, z in SALLE], HAUTE - 0.35, HAUTE - 0.02, "alu", solide=False)
for a, c in ((0, 1), (1, 2), (2, 3), (3, 4), (5, 6), (6, 7), (8, 9), (9, 10), (10, 11)):
    p, q = SALLE[a], SALLE[c]
    lg = math.dist(p, q)
    fenetres(p, q, (DECK + 0.75,), max(int(lg / 1.45), 1), 1.3, 2.1, -0.03, marge=0.25)
rambarde([(x * 0.985 + 0.15, z * 0.985 + 0.4) for x, z in SALLE[:5]], HAUTE)
rambarde([(18.45, 27.8), (11.2, 29.8), (9.0, 31.3), (9.0, 36.2)], HAUTE)
# local technique et antennes
b(2.7, 7.8, HAUTE, 243.7, 32.6, 36.5, "beton")
b(2.5, 8.0, 243.7, 243.95, 32.4, 36.7, "alu", solide=False)
b(7.8, 7.86, HAUTE + 0.05, HAUTE + 2.1, 33.6, 34.6, "volet_rouge", solide=False)
for x, z, hh in ((3.2, 33.2, 3.6), (4.6, 35.8, 2.6), (6.9, 33.3, 4.4), (7.3, 35.9, 2.2)):
    cyl(x, 243.95, z, 0.05, hh, "galva", solide=False, cotes=6)
b(6.6, 7.2, 246.6, 247.6, 33.2, 33.35, "blanc_gris", solide=False)
cyl(4.0, 243.95, 34.4, 0.7, 0.9, "blanc_gris", r2=0.55, solide=False, cotes=14)
# socle et flèche : profil relevé (rayon, altitude)
prisme([(9.5, 25.0), (14.6, 23.3), (16.3, 28.3), (11.1, 30.0)], HAUTE, 242.4, "blanc_gris", "alu")
XF, ZF = 12.65, 26.8
for y0, y1, r0, r1, m in ((242.4, 245.1, 3.0, 2.15, "alu"), (245.1, 252.9, 2.15, 2.15, "rouille"), (252.9, 253.2, 2.4, 2.4, "alu"),
                          (253.2, 256.1, 2.35, 0.66, "alu"), (256.1, 264.4, 0.64, 0.64, "rouille"), (264.4, 264.8, 0.9, 0.9, "alu"),
                          (264.8, 268.0, 0.62, 0.08, "rouille")):
    cyl(XF, y0, ZF, r0, y1 - y0, m, r2=r1, cotes=24, solide=r0 > 1)
cyl(XF, 268.0, ZF, 0.12, 0.3, "feu", solide=False, cotes=8)
for i in range(3):
    b(XF - 0.04, XF + 0.04, 245.4, 252.8, ZF + 2.13, ZF + 2.2, "acier_sombre", solide=False) if i == 0 else None
# cage de verre au-dessus du vide (relevée au bord ouest)
b(-1.4, 1.9, DECK, DECK + 0.05, 29.9, 33.1, "verre", solide=False)
for x0, x1, z0, z1 in ((-1.45, -1.39, 30.0, 33.2), (-1.4, 1.2, 33.14, 33.2)):
    b(x0, x1, DECK, DECK + 2.5, z0, z1, "verre")
mur((-1.4, 30.1), (1.9, 29.1), DECK, DECK + 2.5, 0.06, "verre")
b(-1.5, 2.2, DECK + 2.5, DECK + 2.62, 29.8, 33.3, "acier_sombre", solide=False)
for x, z in ((-1.42, 30.05), (-1.42, 33.15), (1.2, 33.15)):
    b(x - 0.06, x + 0.06, DECK - 0.45, DECK + 2.5, z - 0.06, z + 0.06, "acier_sombre", solide=False)
# escalier de la terrasse basse à la terrasse haute, contre la salle vitrée
N, GI = 18, 0.28
for i in range(N):
    z1 = 32.6 - GI * i
    b(19.75, 21.05, DECK - 0.2, DECK + (HAUTE - DECK) * (i + 1) / N, z1 - GI, z1, "galva")
zt = 32.6 - GI * N
b(18.5, 21.05, HAUTE - 0.25, HAUTE, 25.4, zt, "galva")
for x in (19.7, 21.1):
    g.append({"f": "barre", "c": [x, DECK + 1.1, 32.6], "b": [x, HAUTE + 1.0, round(zt, 2)], "r": 0.035, "m": "galva"})
rambarde([(21.05, zt), (21.05, 25.4), (19.4, 25.4)], HAUTE)
b(19.68, 19.74, HAUTE, HAUTE + 1.1, zt - 0.1, 27.9, "garde")

# --- 3. galerie accrochée à la face ouest (relevée : 16 m de long, 3 773,5 à 3 779,3 m), sur le rocher ------------------------
A0, A1 = (6.75, 3.4), (3.55, 19.6)
lg = math.dist(A0, A1)
ax, az = (A1[0] - A0[0]) / lg, (A1[1] - A0[1]) / lg
W = 4.2
C0, C1 = (A0[0] + az * W, A0[1] - ax * W), (A1[0] + az * W, A1[1] - ax * W)
prisme([A0, A1, C1, C0], 173.6, 179.3, RB, "tole_rouille", solide=False)
fenetres(A0, A1, (175.6,), 9, 1.45, 1.5, 0.04, marge=0.5)
mur(A0, A1, 173.2, 173.6, 0.3, "acier_sombre", solide=False)
for i in range(5):
    x, z = A0[0] + ax * (1 + 3.6 * i), A0[1] + az * (1 + 3.6 * i)
    g.append({"f": "barre", "c": [round(x, 2), 173.4, round(z, 2)], "b": [round(x + 2.6, 2), 169.8, round(z + 0.4, 2)], "r": 0.12, "m": "acier_sombre"})

# --- 4. halle arrière du Panoramic : elle dépasse de la pente de neige (sol relevé 12 à 20 m sous le toit) — murs descendus
#        dans le rocher (l'angle nord pendait dans le vide), soubassement de pierre, bardage au-dessus du quai, neige dessus
from sommet_midi_repere import CAP, QUAI, T0, pt  # noqa: E402

for q in e["pieces"]:
    if q["f"] == "boite" and abs(q["c"][1] - 162.5) < 0.01 and q["c"][0] > 28:
        q["t"][1] = round(q["t"][1] + 14.0, 2)
        q["c"][1] = 148.5


def mh(t0, t1, l0, l1, y0, y1, m, **k):
    c = pt((t0 + t1) / 2, (l0 + l1) / 2)
    g.append({"f": "boite", "c": [round(c[0], 2), round(y0, 2), round(c[1], 2)],
              "t": [round(l1 - l0, 2), round(y1 - y0, 2), round(t1 - t0, 2)], "m": m, "cap": CAP, **k})


for t0, t1, l0, l1 in ((T0 - 0.75, -14.5, 7.9, 8.2), (T0 - 0.75, T0 - 0.4, -2.0, 8.2)):
    mh(t0, t1, l0, l1, 148.5, QUAI, "moellons")
    mh(t0, t1, l0, l1, QUAI, 182.95, "bardage")
    mh(t0 - 0.06, t1 + 0.06, l0 - 0.06, l1 + 0.06, QUAI - 0.15, QUAI + 0.15, "acier_sombre", solide=False)
for k in range(5):
    mh(T0 + 1.6 + 3.0 * k, T0 + 3.2 + 3.0 * k, 8.2, 8.26, QUAI + 3.4, QUAI + 4.7, "vitre", solide=False)
mh(T0 - 0.6, -12.0, -7.0, 8.0, 182.9, 183.25, "neige", solide=False)

d["matieres"].update({"bardage": {"c": [0.36, 0.215, 0.165], "rug": 0.7, "metal": 0.15, "lames": 0.55},
                      "tole_rouille": {"c": [0.40, 0.20, 0.15], "rug": 0.65, "metal": 0.2, "lames": 0.8}})
d["edifices"] = [q for q in d["edifices"] if q["cle"] != CLE]
i = next(i for i, q in enumerate(d["edifices"]) if q["cle"] == "aiguille_du_midi")
d["edifices"].insert(i + 1, {"cle": CLE, "nom": "Aiguille du Midi — bâtiments du sommet", "x": e["x"], "z": e["z"], "y": e["y"], "cap": 0.0, "pieces": g})
SRC = (" Aiguille du Midi, bâtiments du sommet : contours, toits et flèche relevés sur le LiDAR HD de l'IGN (licence ouverte Etalab),"
       " baies et aménagements ESTIMÉS.")
if SRC not in d["sources"]:
    d["sources"] += SRC
COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print(len(g), "pièces ; anciennes retirées :", n0 - len(e["pieces"]))
