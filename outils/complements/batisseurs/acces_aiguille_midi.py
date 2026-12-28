#!/usr/bin/env python3
"""Aiguille du Midi, cheminements à pied : ascenseur du piton central (cabine vitrée, gaine verticale) et sortie des
skieurs vers la Vallée Blanche (tunnel de glace, portillon, arête est équipée de cordes et de piquets).

    python outils/complements/batisseurs/acces_aiguille_midi.py      (après rocher_aiguille_midi.py ; peut être relancé)

Écrit l'édifice « aiguille_du_midi_acces » (repère de « aiguille_du_midi ») et ouvre les pièces traversées de celui-ci.
Publié : ascenseur dans le piton central jusqu'à la terrasse à 3 842 m, tunnel de glace puis arête est des skieurs.
ESTIMÉ : section et tracé des galeries, place de la gaine, kiosque d'arrivée, longueur équipée de cordes, espacement des
piquets. Le tracé de l'arête vient du nuage de points et d'OpenStreetMap (rocher_aiguille_midi.py, champ « arete »).
"""
import json
import math

from aiguille_du_midi import COMPLEMENT, monde

CLE = "aiguille_du_midi_acces"
XA, ZA = 12.9, 33.8                 # axe de la gaine
Y_BAS, Y_HAUT = 176.58, 237.35      # marche de la galerie à x = 12,9 ; terrasse du piton central (relevée)
d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
e = next(q for q in d["edifices"] if q["cle"] == "aiguille_du_midi")
P = e["pieces"]
arete = json.loads((COMPLEMENT.parent / "donnees" / "aiguille_du_midi_rocher.json").read_text(encoding="utf-8"))["arete"]
# (le moteur fond le bord du rocher dans le terrain affiché : on s'arrête avant, sur le replat)
ro_ = next(q for q in P if q["f"] == "rocher")["percer"]
arete = arete[:next((i for i, a in enumerate(arete) if a[0] > 60 and (
    min(ro_[1] - a[0], a[2] - ro_[2]) < 32 or 60 - math.hypot(max(60 - ro_[1] + a[0], 0), max(60 - a[2] + ro_[2], 0)) < 32)), len(arete))]
g: list = []


def b(x0, x1, y0, y1, z0, z1, m, ou=g, **k):
    ou.append({"f": "boite", "c": [round((x0 + x1) / 2, 3), round(y0, 3), round((z0 + z1) / 2, 3)],
               "t": [round(x1 - x0, 3), round(y1 - y0, 3), round(z1 - z0, 3)], "m": m, **k})


def bornes(q):
    (cx, cy, cz), (tx, ty, tz) = q["c"], q["t"]
    return cx - tx / 2, cx + tx / 2, cy, cy + ty, cz - tz / 2, cz + tz / 2


def percer(q, x0, x1, z0, z1):
    """La boîte q (sans cap) trouée d'un rectangle : jusqu'à quatre boîtes."""
    a0, a1, y0, y1, c0, c1 = bornes(q)
    if x0 <= a0 and x1 >= a1 and z0 <= c0 and z1 >= c1 or x0 >= a1 or x1 <= a0 or z0 >= c1 or z1 <= c0:
        return [q]
    r = []
    k = {i: v for i, v in q.items() if i not in ("f", "c", "t", "m")}
    for u in ((a0, x0, c0, c1), (x1, a1, c0, c1), (max(a0, x0), min(a1, x1), c0, z0), (max(a0, x0), min(a1, x1), z1, c1)):
        if u[1] - u[0] > 0.02 and u[3] - u[2] > 0.02:
            b(u[0], u[1], y0, y1, u[2], u[3], q["m"], r, **k)
    return r


def panneau(x, y, z, vers, lignes, fond="panneau_bleu", coul=(1.0, 1.0, 1.0), h=0.16):
    """Panneau mural : fond de couleur, lignes de texte lues depuis la direction « vers » (degrés, 0 = est, 90 = sud)."""
    a = math.radians(vers)
    dx, dz = math.cos(a), math.sin(a)
    larg = max(len(t) for t in lignes) * h * 0.56 + 0.25
    haut = len(lignes) * h * 1.5 + 0.12
    g.append({"f": "boite", "c": [round(x, 3), round(y - haut, 3), round(z, 3)], "t": [round(larg, 2), round(haut, 2), 0.05],
              "m": fond, "cap": round(vers - 90.0, 2), "solide": False})
    for i, t in enumerate(lignes):
        g.append({"f": "texte", "c": [round(x + dx * 0.04, 3), round(y - 0.06 - h * 1.5 * (i + 0.5), 3), round(z + dz * 0.04, 3)],
                  "t": t, "vers": vers, "h": h, "couleur": list(coul), "lumineux": True})


# --- 1. ascenseur ----------------------------------------------------------------------------------------------------
P[:] = [q for q in P if q.get("f") != "ascenseur"]
g.append({"f": "ascenseur", "c": [XA, Y_BAS, ZA], "b": [XA, Y_HAUT, ZA], "r": 1.5, "vers": -90.0, "m": "galva", "cabine": True,
          "noms": ["Passerelle et gares 3 777 m", "Terrasse du sommet 3 842 m"]})
neuf = []
for q in P:
    if q.get("f") == "boite" and not q.get("cap"):
        x0, x1, y0, y1, z0, z1 = bornes(q)
        if q["m"] == "roche_grise" and abs(z0 + 3.8) < 0.02 and x0 < XA < x1 and x1 - x0 > 10:      # paroi sud de la galerie
            neuf += percer(q, XA - 1.05, XA + 1.05, z0 - 1, z1 + 1)
            continue
        if q["m"] in ("alu", "beton") and x0 < XA < x1 and z0 < ZA < z1 and 235.0 < y0 < 241.0:     # dalles du sommet
            neuf += percer(q, XA - 1.62, XA + 1.62, ZA - 1.62, ZA + 1.62)
            continue
        if 240.9 < y0 < 250.0 and abs(q["c"][2] - 33.8) < 0.1 and abs(q["c"][0] - 12.5) < 0.1:      # ancien local technique
            continue
        if q["m"] == "galva" and abs(y0 - 241.0) < 0.05:                                             # garde-corps de la terrasse
            continue
    neuf.append(q)
P[:] = neuf
# couloir plein sud, de la galerie à la gaine : sol, plafonniers, plinthes
b(XA - 1.2, XA + 1.2, Y_BAS - 0.4, Y_BAS - 0.004, -3.8, ZA - 1.85, "beton")
for s in (-1, 1):                                                    # habillage clair du couloir
    b(XA + s * 1.02 - 0.03, XA + s * 1.02 + 0.03, Y_BAS, Y_BAS + 2.60, -3.45, ZA - 1.85, "clair", solide=False)
b(XA - 1.02, XA + 1.02, Y_BAS + 2.60, Y_BAS + 2.66, -3.45, ZA - 1.85, "clair", solide=False)
for k in range(12):
    b(XA - 0.5, XA + 0.5, Y_BAS + 2.565, Y_BAS + 2.60, -2.0 + 2.9 * k, -1.6 + 2.9 * k, "eclairage", solide=False)
for s in (-1, 1):
    b(XA + s * 0.95 - 0.03, XA + s * 0.95 + 0.03, Y_BAS + 0.95, Y_BAS + 1.03, -3.2, ZA - 2.0, "galva", solide=False)
# haut de la gaine : du rocher à la terrasse, puis édicule bardé
for x0, x1, z0, z1 in ((-1.74, -1.62, -1.74, 1.74), (1.62, 1.74, -1.74, 1.74), (-1.62, 1.62, 1.62, 1.74)):
    b(XA + x0, XA + x1, 221.0, Y_HAUT - 0.002, ZA + z0, ZA + z1, "beton")
    b(XA + x0, XA + x1, Y_HAUT, Y_HAUT + 3.15, ZA + z0, ZA + z1, "bardage")
b(XA - 1.62, XA + 1.62, 221.0, Y_HAUT - 0.002, ZA - 1.74, ZA - 1.62, "beton")
b(XA - 1.95, XA + 1.95, Y_HAUT + 3.15, Y_HAUT + 3.35, ZA - 2.3, ZA + 1.95, "alu")
panneau(XA + 1.76, Y_HAUT + 2.4, ZA + 0.2, 0.0, ["Terrasse haute 3 842 m", "< par l'escalier"], h=0.13)

# --- 2. tunnel de glace : dans la halle du Panoramic, le long du mur nord-est, derrière une cloison ----------
(ax, az), (vx_, vz_) = monde(45.8787696, 6.8879441), monde(45.8460038, 6.9316539)
n = math.dist((ax, az), (vx_, vz_))
u = ((vx_ - ax) / n, (vz_ - az) / n)
v = (u[1], -u[0])
p0 = (ax - e["x"], az - e["z"])
CAP = round(-math.degrees(math.atan2(u[0], u[1])), 3)
QUAI = float(d["cables"]["tph12_panoramic_mont_blanc"]["quai_amont"]) - e["y"]
T0, T1, T_ROC, DEMI = -31.2, 1.0, -12.0, 7.7          # (mêmes cotes que sommet_aiguille_midi.py)
TP = (-14.2, -12.7)                                   # porte du tunnel dans le mur nord-est, face au début de l'arête


def pt(t, lat):
    return p0[0] + u[0] * t + v[0] * lat, p0[1] + u[1] * t + v[1] * lat


def h(t0, t1, l0, l1, y0, y1, m, ou=g, **k):
    c = pt((t0 + t1) / 2, (l0 + l1) / 2)
    ou.append({"f": "boite", "c": [round(c[0], 2), round(y0, 2), round(c[1], 2)],
               "t": [round(l1 - l0, 2), round(y1 - y0, 2), round(t1 - t0, 2)], "m": m, "cap": CAP, **k})


# mur nord-est de la halle, percé
mur = []
for q in list(P):
    if q.get("f") != "boite" or q.get("cap") is None or abs(q["cap"] - CAP) > 0.02 or q["t"][0] > 0.5 or q["m"] == "vitre":
        continue
    dx, dz = q["c"][0] - p0[0], q["c"][2] - p0[1]
    t, lat = dx * u[0] + dz * u[1], dx * v[0] + dz * v[1]
    t0, t1, y0, y1 = t - q["t"][2] / 2, t + q["t"][2] / 2, q["c"][1], q["c"][1] + q["t"][1]
    if abs(lat - DEMI) > 0.1 or t1 < TP[0] + 0.02 or t0 > TP[1] - 0.02 or y1 < QUAI + 0.1 or y0 > QUAI + 2.2:
        continue
    mur.append(q)
    P.remove(q)
    a0, a1 = max(t0, TP[0]), min(t1, TP[1])
    if a0 - t0 > 0.02:
        h(t0, a0, DEMI - 0.2, DEMI + 0.2, y0, y1, q["m"], P)
    if t1 - a1 > 0.02:
        h(a1, t1, DEMI - 0.2, DEMI + 0.2, y0, y1, q["m"], P)
    if y0 < QUAI - 0.05:
        h(a0, a1, DEMI - 0.2, DEMI + 0.2, y0, QUAI, q["m"], P)
    if y1 > QUAI + 2.35:
        h(a0, a1, DEMI - 0.2, DEMI + 0.2, QUAI + 2.3, y1, q["m"], P)
YT = QUAI + 2.55
# Le fond de la halle reste libre : les cabines du Panoramic y tournent et les passagers descendent vers l'extérieur de la boucle
# (une cloison à 1,6 m du mur les bloquait dans la cabine : banc_station). Le tunnel ne commence qu'après, à TG.
TG = T0 + 7.0
h(TG, TP[1] + 0.3, 5.80, 5.92, QUAI, YT, "glace")                      # cloison le long du mur nord-est
h(TP[1] + 0.18, TP[1] + 0.3, 5.92, 7.5, QUAI, YT, "glace")
h(TG, TP[0], 7.44, 7.5, QUAI, YT, "glace", solide=False)               # placage de glace sur le mur
h(TG, TP[1] + 0.3, 5.80, 7.5, YT, YT + 0.12, "glace")
h(TG, TP[1] + 0.18, 5.92, 7.5, QUAI + 0.002, QUAI + 0.04, "neige", solide=False)
for k in range(3):
    h(TG + 1 + 3 * k, TG + 2.2 + 3 * k, 6.6, 6.8, YT - 0.05, YT, "eclairage", solide=False)
# seuil et portillon
h(TP[0] - 0.4, TP[1] + 0.4, 7.9, 9.7, QUAI - 2.5, QUAI + 0.045, "platelage")
for t in (TP[0] - 0.05, TP[1] + 0.05):
    h(t - 0.05, t + 0.05, 9.2, 9.3, QUAI, QUAI + 2.4, "volet_rouge")
h(TP[0] - 0.05, TP[1] + 0.05, 9.2, 9.3, QUAI + 2.3, QUAI + 2.42, "volet_rouge", solide=False)
h(TP[0] - 0.05, TP[0] + 0.0, 9.3, 10.4, QUAI + 0.2, QUAI + 1.2, "volet_rouge", solide=False)          # vantail ouvert
cp = pt((TP[0] + TP[1]) / 2, 9.2)
dv = math.degrees(math.atan2(-v[1], -v[0]))                          # (lu en sortant)
panneau(cp[0], QUAI + 3.15, cp[1], round(dv, 1), ["VALLÉE BLANCHE", "Haute montagne : ni balisé, ni damé, ni sécurisé"], "volet_rouge", h=0.12)

# --- 3. arête est : piquets et cordes de part et d'autre du pied, sur la partie étroite (jusqu'à x = 128) ----------------
L = [0.0]
for a, c in zip(arete, arete[1:]):
    L.append(L[-1] + math.hypot(c[0] - a[0], c[2] - a[2]))
fin = next(i for i, a in enumerate(arete) if a[0] > 128 or i == len(arete) - 1)
prec = None
for i in range(4, fin, 4):
    a, c = arete[i - 1], arete[i + 1]
    lg = math.hypot(c[0] - a[0], c[2] - a[2])
    nx, nz = -(c[2] - a[2]) / lg, (c[0] - a[0]) / lg
    ici = []
    for s in (-1, 1):
        q = [arete[i][0] + s * nx * 0.95, arete[i][1] - 0.3, arete[i][2] + s * nz * 0.95]
        g.append({"f": "cylindre", "c": [round(w, 2) for w in q], "r": 0.035, "h": 1.4, "cotes": 6, "m": "volet_rouge", "solide": False})
        ici.append([round(q[0], 2), round(q[1] + 1.25, 2), round(q[2], 2)])
    if prec:
        for w0, w1 in zip(prec, ici):
            g.append({"f": "barre", "c": w0, "b": w1, "r": 0.016, "m": "corde"})
    prec = ici
f = arete[-1]
panneau(f[0], f[1] + 2.4, f[2] - 2.0, 135.0, ["On chausse ici", "Vallée Blanche"], h=0.2)
g.append({"f": "cylindre", "c": [f[0], round(f[1] - 1.0, 2), round(f[2] - 2.0, 2)], "r": 0.05, "h": 3.3, "cotes": 8, "m": "galva", "solide": False})

# --- 4. fléchage dans les galeries -----------------------------------------------------------------------------------
panneau(11.0, 179.35, -6.14, 90.0, ["< Ascenseur, terrasse 3 842 m", "Panoramic Mont-Blanc >", "Vallée Blanche, tunnel de glace >"], h=0.11)
panneau(XA, Y_BAS + 2.75, -3.45, -90.0, ["Ascenseur, terrasse 3 842 m"], h=0.09)
panneau(-7.0, 179.6, -28.5, 90.0, ["Sortie : passerelle, ascenseur, Vallée Blanche >"], h=0.12)
c = pt(T0 + 0.35, 0.3)
panneau(c[0], QUAI + 2.2, c[1], round(math.degrees(math.atan2(u[1], u[0])), 1), ["Panoramic Mont-Blanc"], h=0.2)
c = pt(TG - 0.06, 6.65)
panneau(c[0], QUAI + 3.05, c[1], round(math.degrees(math.atan2(-u[1], -u[0])), 1), ["Tunnel de glace", "Vallée Blanche >"], h=0.13)
c = pt(TP[0] - 1.2, 10.4)
g.append({"f": "depart", "c": [round(arete[1][0], 2), round(arete[1][1] + 0.05, 2), round(arete[1][2], 2)], "vers": -10.0,
          "nom": "Vallée Blanche — sortie du tunnel de glace"})

# --- 5. chemins parcourus par banc_chemin_pied.gd ---------------------------------------------------------------------
QA = [[-24.0, 181.0, -27.6], [-4.5, 177.0, -27.5], [-1.5, 177.0, -25.6], [0.2, 177.0, -22.6], [8.0, 177.0, -7.2], [9.3, 177.0, -5.0]]
r1 = lambda q, y: [round(q[0], 2), y, round(q[1], 2)]
g.append({"f": "chemin", "c": [0, 0, 0], "nom": "ascenseur", "pts": QA + [[XA, Y_BAS, -5.0], [XA, Y_BAS, 28.0], [XA, Y_BAS, ZA],
          [XA, Y_HAUT, 31.0], [16.0, Y_HAUT, 31.4], [20.4, Y_HAUT, 33.2], [20.4, 240.9, 26.6], [18.0, 240.9, 26.3], [20.4, 240.9, 26.6],
          [20.4, Y_HAUT, 33.2], [16.0, Y_HAUT, 31.4], [XA, Y_HAUT, 31.0], [XA, Y_HAUT, ZA],
          [XA, Y_BAS, 28.0], [XA, Y_BAS, -5.0]]})
g.append({"f": "chemin", "c": [0, 0, 0], "nom": "sortie", "pts": QA + [[30.5, 174.67, -5.0], r1(pt(-31.9, -4.6), QUAI), r1(pt(-30.4, -4.6), QUAI),
          r1(pt(-30.4, 6.7), QUAI), r1(pt(-13.4, 6.7), QUAI), r1(pt(-13.4, 9.0), QUAI)] + arete[2:-1:3] + [arete[-1]]})

g.append({"f": "chemin", "c": [0, 0, 0], "nom": "mur Panoramic, sud-ouest", "pts": [r1(pt(-20.0, -6.2), QUAI), r1(pt(-20.0, -10.5), QUAI)]})
sky = next(q for q in d["edifices"] if q["cle"] == "gare_skyway_helbronner")          # autre bout de la ligne : même contrôle
sky["pieces"] = [q for q in sky["pieces"] if q["f"] != "chemin"]
for nom, pts in (("quai Helbronner, nord", [[-18.5, -3.2], [-9.0, -3.2]]), ("quai Helbronner, sud", [[-18.5, 11.2], [-9.0, 11.2]]),
                 ("mur Helbronner, sud", [[-9.0, 11.2], [-9.0, 17.0]])):
    sky["pieces"].append({"f": "chemin", "c": [0, 0, 0], "nom": nom, "pts": [[x, -1.07, z] for x, z in pts]})

d["matieres"].update({"glace": {"c": [0.60, 0.79, 0.90], "rug": 0.2}, "eclairage": {"c": [1.0, 0.95, 0.86], "rug": 0.5, "emission": 1.8},
                      "clair": {"c": [0.80, 0.81, 0.80], "rug": 0.7, "emission": 0.22},
                      "corde": {"c": [0.85, 0.80, 0.62], "rug": 0.9}, "panneau_bleu": {"c": [0.05, 0.16, 0.34], "rug": 0.6}})
d["edifices"] = [q for q in d["edifices"] if q["cle"] != CLE]
i = next(i for i, q in enumerate(d["edifices"]) if q["cle"] == "aiguille_du_midi")
d["edifices"].insert(i + 1, {"cle": CLE, "nom": "Aiguille du Midi — ascenseur et sortie de la Vallée Blanche", "x": e["x"], "z": e["z"],
                             "y": e["y"], "cap": 0.0, "pieces": g})
SRC = (" Aiguille du Midi, accès à pied : ascenseur du piton central et tunnel de glace vers l'arête est, connus par les descriptions"
       " publiques ; place de la gaine, sections, cordes et piquets ESTIMÉS ; arête : nuage de points et tracé OpenStreetMap.")
if SRC not in d["sources"]:
    d["sources"] += SRC
COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print("%d pièces ; quai %.2f ; arête %.0f m dont %.0f m de cordes ; murs percés %d" % (len(g), QUAI, L[-1], L[fin], len(mur)))
