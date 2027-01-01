#!/usr/bin/env python3
"""Télécabine à trains de cabines ouvertes, trois virages et une gare intermédiaire (Télécentre, Montaz-Mautino, 1982).

FICHE. Un seul câble en boucle, 12 trains de 5 cabines de 4 places debout à pinces serrées, 5 m/s, 800 p/h ; les trains font
le tour des roues, sans lanceur ni débrayage. Motrice en bas, tension hydraulique en haut. Trois ouvrages de virage.
MESURÉ dans le nuage LiDAR HD de l'IGN (têtes de pylônes, axe, voie de 3,85 m, pas des cabines de 2,05 m, contour des
ouvrages) et sur l'orthophotographie (place des pylônes). Les deux droites voisines donnent le coude de chaque virage ; les
pylônes d'un virage partagent son angle à parts égales (ESTIMÉ).

Usage : python3 telecentre.py — remplace les seuls réglages de cette ligne dans le complément.
"""
import json
import math
from pathlib import Path

import gares_la_grave as V                      # (volumes, repère de la station)
import gares_monocables as M
import gares_sancy as G

COMPLEMENT = Path(__file__).resolve().parent.parent / "oisans.json"
CLE = "tcd4_telecentre"
AVAL, AMONT = (45.0908232, 6.0652374), (45.0967789, 6.068893)      # bouts de la voie dans la carte
VOIE, PAS = 3.85, 2.05
AVANCE, RECUL = 6.5, 7.0                                           # du bout de la carte au nez de chaque gare
K = 111320.0 * math.cos(math.radians(AVAL[0]))
_E, _N = (AMONT[1] - AVAL[1]) * K, (AMONT[0] - AVAL[0]) * 111320.0
LONG = math.hypot(_E, _N)
U = (_E / LONG, _N / LONG)
# têtes relevées : (abscisse depuis le bout aval, écart à droite, hauteur du câble au-dessus du sol DU JEU : altitude au laser
# moins le relief de la station, qui s'en écarte de 2 m au plus)
TETES = {"P2": (27.5, -1.0, 7.6), "P3": (51.0, -2.7, 9.2), "P4": (113.0, -6.3, 14.6), "P7": (140.5, -0.8, 13.3), "P8": (225.7, 32.4, 13.4),
         "P11": (258.8, 28.3, 11.3), "P12": (265.0, 22.8, 10.6), "P13": (326.8, -34.3, 12.9), "P16": (359.9, -44.4, 12.5),
         "P17": (467.2, -31.2, 18.8), "P18": (579.6, -17.2, 16.9), "P19": (672.9, -5.5, 13.2)}
# altitudes du câble aux mêmes appuis, au laser (elles priment sur les hauteurs)
ALT = {"P2": 1794.3, "P3": 1800.4, "P4": 1812.65, "A1": 1814.4, "A2": 1815.9, "P7": 1817.75, "P8": 1833.4, "B1": 1833.9, "B2": 1833.9, "B3": 1833.9,
       "P11": 1834.0, "P12": 1835.95, "P13": 1854.2, "C1": 1857.0, "C2": 1858.7, "P16": 1859.9, "P17": 1873.1, "P18": 1879.6, "P19": 1873.75}
H_VIRAGES = {"A": (14.4, 14.4), "B": (12.6, 12.3, 12.0), "C": (12.1, 13.4)}
NUMEROS = dict({k: int(k[1:]) for k in TETES}, A1=5, A2=6, B1=9, B2=9, B3=10, C1=14, C2=15)
QUAI_AVAL, QUAI_AMONT = 1785.9, 1861.6


def geo(d, x):
    e, n = d * U[0] + x * U[1], d * U[1] - x * U[0]
    return [round(AVAL[0] + n / 111320.0, 7), round(AVAL[1] + e / K, 7)]


def cap(a, b):
    return math.atan2(b[1] - a[1], b[0] - a[0])


def croiser(a, b, c, d):
    den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
    t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den
    return a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])


def virage(a, b, c, d, n, pas):
    """n appuis à `pas` m, du même angle chacun, entre la droite a-b et la droite c-d."""
    o, ca, cb = croiser(a, b, c, d), cap(a, b), cap(c, d)
    q = [(0.0, 0.0)]
    for k in range(1, n):
        v = ca + (cb - ca) * k / n
        q.append((q[-1][0] + pas * math.cos(v), q[-1][1] + pas * math.sin(v)))
    w = q[-1]
    det = math.cos(ca) * math.sin(cb) - math.cos(cb) * math.sin(ca)
    t = (w[0] * math.sin(cb) - math.cos(cb) * w[1]) / det
    return [(o[0] - t * math.cos(ca) + x, o[1] - t * math.sin(ca) + y) for x, y in q]


def appuis():
    """[(nom, d, x, h)] de l'aval vers l'amont, gares non comprises."""
    t = {k: v[:2] for k, v in TETES.items()}
    v = {"A": virage(t["P3"], t["P4"], t["P7"], t["P8"], 2, 7.2), "B": virage(t["P7"], t["P8"], t["P12"], t["P13"], 3, 7.2),
         "C": virage(t["P12"], t["P13"], t["P16"], t["P17"], 2, 8.0)}
    r = [(k, *q) for k, q in TETES.items()] + [(n + str(i + 1), d, x, H_VIRAGES[n][i]) for n, l in v.items() for i, (d, x) in enumerate(l)]
    return sorted(r, key=lambda q: q[1])


def reglages():
    ap = appuis()
    q = [(0.0, 0.0)] + [(d, x) for _, d, x, _ in ap] + [(LONG, 0.0)]
    larg = [[i, round(VOIE / math.cos((cap(q[i], q[i + 1]) + cap(q[i + 1], q[i + 2])) / 2), 2)] for i in range(len(ap))]
    ligne = {"voie": VOIE, "sens": "droite", "pylones_carte": [round(a[1], 1) for a in ap], "hauteurs_pylones": [a[3] for a in ap]}
    cable = {"pulse": {"groupe": 5, "trains": 12, "ecart": PAS, "arret": 5.2, "acc": 0.4, "monocable": True}, "longueur_gare": 11.0, "gare_batie": "les_deux", "quai_bati": "les_deux", "roues_gare": [VOIE, 0, VOIE, 0], "caisse": "ouverte", "quai_aval": QUAI_AVAL, "quai_amont": QUAI_AMONT,
             "axe_pylones": [geo(a[1], a[2]) for a in ap], "largeurs_voie": larg, "alt_cables": [[i, ALT[a[0]], True] for i, a in enumerate(ap)], "pylones_fixes": list(range(len(ap))), "arche_accueil": False,
             "pylones_batis": [i for i, a in enumerate(ap) if a[0][0] in "ABC"], "numeros_pylones": [NUMEROS[a[0]] for a in ap],
             "dessin_pylones": {"forme": "caisson", "matiere": "blanc_plaque", "matelas": True, "troncons": [{"de": 570, "a": 580, "biais": True}]}}
    return ligne, cable, ap

# --- ouvrages de virage -----------------------------------------------------------------------------------------------------

MATIERES = {"te_blanc": {"c": [0.80, 0.81, 0.80], "rug": 0.55, "metal": 0.15}, "te_galva": {"c": [0.55, 0.57, 0.58], "rug": 0.5, "metal": 0.5},
            "te_noir": {"c": [0.06, 0.06, 0.07], "rug": 0.8}, "te_grille": {"c": [0.31, 0.32, 0.33], "rug": 0.85, "metal": 0.2, "lames": 0.06},
            "te_orange": {"c": [0.86, 0.30, 0.06], "rug": 0.75}, "te_bois": {"c": [0.40, 0.19, 0.09], "rug": 0.85, "lames": 0.14, "couche": True},
            "te_bois_fonce": {"c": [0.17, 0.10, 0.06], "rug": 0.9, "lames": 0.18}, "te_beton": {"c": [0.55, 0.54, 0.51], "rug": 0.95, "crepi": 1.2},
            "te_sol": {"c": [0.87, 0.89, 0.93], "rug": 0.95}, "te_neige": {"c": [0.93, 0.95, 0.98], "rug": 0.9}, "te_vitre": {"c": [0.07, 0.09, 0.11, 0.6], "rug": 0.1, "metal": 0.3},
            "te_jaune": {"c": [0.85, 0.68, 0.08], "rug": 0.7}, "te_bardage": {"c": [0.45, 0.48, 0.45], "rug": 0.6, "metal": 0.25, "lames": 0.3},
            "te_planche": {"c": [0.42, 0.21, 0.10], "rug": 0.85}, "te_dalle": {"c": [0.42, 0.42, 0.41], "rug": 0.95, "crepi": 1.0},
            "te_plan": {"c": [0.62, 0.72, 0.80], "rug": 0.5}, "te_lampe": {"c": [1.0, 0.97, 0.88], "rug": 0.4, "emission": 1.6},
            "te_tole": {"c": [0.33, 0.34, 0.35], "rug": 0.6, "metal": 0.25, "lames": 0.35}}
ROUE = 1.60                                                         # rayon des roues de déviation (orthophoto : 1,6 à 1,75 m)
DEDANS, COLLIER, Y_COLLIER = 0.21, 0.312, -0.86                     # galets à plat ; suspente et collier de la cabine du jeu
PLANCHER = 3.77                                                     # du câble au plancher des cabines


def monde(d, x):
    la, lo = geo(d, x)
    return V.jeu((la, lo))


class Courbe:
    """Axe et brins de la ligne au voisinage d'un virage, comme le moteur les trace (LigneRemontee.decalage_montee)."""

    def __init__(self):
        self.ap = appuis()
        self.q = [(0.0, 0.0)] + [(a[1], a[2]) for a in self.ap] + [(LONG, 0.0)]
        self.l = [VOIE] + [v for _, v in reglages()[1]["largeurs_voie"]] + [VOIE]
        self.y = [ALT[self.ap[0][0]]] + [ALT[a[0]] for a in self.ap] + [ALT[self.ap[-1][0]]]

    def _lin(self, v, d):
        q = self.q
        i = max(0, min(len(q) - 2, next((k for k in range(len(q) - 1) if d <= q[k + 1][0]), len(q) - 2)))
        u = (d - q[i][0]) / (q[i + 1][0] - q[i][0])
        return v[i] + (v[i + 1] - v[i]) * u

    def axe(self, d):
        xs = [p[1] for p in self.q]
        for i in range(1, len(self.q) - 1):
            dk = self.q[i][0]
            b = min(3.5, (dk - self.q[i - 1][0]) / 2, (self.q[i + 1][0] - dk) / 2)
            if abs(d - dk) < b:
                x0, xm, x1 = (self._lin(xs, v) for v in (dk - b, dk, dk + b))
                t = d - dk + b
                return x0 + (xm - x0) / b * t + ((x1 - xm) - (xm - x0)) / b * t * t / (4 * b)
        return self._lin(xs, d)

    def brin(self, d, s, n=0.0, y=0.0):
        """Point (x, altitude, d) du brin s (+1 montée), écarté de n m vers le dehors de la boucle, d'équerre au câble."""
        f = lambda e: self.axe(e) + s * self._lin(self.l, e) / 2
        g = (f(d + 0.3) - f(d - 0.3)) / 0.6
        c = 1 / math.hypot(1, g)
        return f(d) + s * n * c, self._lin(self.y, d) + y, d - s * n * g * c

    def milieu(self, d, n=0.0, y=0.0):
        g = (self.axe(d + 0.3) - self.axe(d - 0.3)) / 0.6
        c = 1 / math.hypot(1, g)
        return self.axe(d) + n * c, self._lin(self.y, d) + y, d - n * g * c


class Ouvrage:
    """Pièces posées en repère de ligne (x à droite de la montée, altitude, abscisse), rendues dans celui de l'édifice."""

    def __init__(self, c, d0, d1, sol):
        self.c, self.p, self.d0, self.d1, self.sol = c, G.P(), d0, d1, sol
        self.dm = (d0 + d1) / 2
        self.xm, self.ym = c.axe(self.dm), round(c._lin(c.y, self.dm), 2)

    def l(self, q):
        return [round(q[0] - self.xm, 3), round(q[1] - self.ym, 3), round(self.dm - q[2], 3)]

    def poutre(self, a, b, t, m="te_blanc"):
        self.p.append(dict(f="barre", c=self.l(a), b=self.l(b), r=0.05, t=list(t), m=m))

    def rond(self, a, b, r, m="te_galva"):
        self.p.barre(self.l(a), self.l(b), r, m)

    def suite(self, f, d0, d1, t, m="te_blanc", pas=1.25):
        """Profilé cintré : f(d) → point, par tronçons."""
        n = max(1, round((d1 - d0) / pas))
        q = [f(d0 + (d1 - d0) * k / n) for k in range(n + 1)]
        for a, b in zip(q, q[1:]):
            (self.poutre(a, b, t, m) if isinstance(t, (list, tuple)) else self.rond(a, b, t, m))

    def edifice(self, cle, nom):
        x, z = monde(self.dm, self.xm)
        return dict(cle=cle, nom=nom, x=round(x, 2), z=round(z, 2), y=self.ym, cap=G.cap_de((-U[0], U[1])), pieces=self.p)


def guides(o, d0, d1):
    """Deux rails où court le collier de chaque suspente, évasés en cornes aux deux bouts, et leurs consoles."""
    c = o.c
    for s in (-1, 1):
        for cote in (-1, 1):
            def f(d, s=s, cote=cote):
                e = max(0.0, d0 + 1.5 - d, d - d1 + 1.5) / 1.5
                return c.brin(d, s, COLLIER + cote * (0.20 + 0.42 * e * e), Y_COLLIER + 0.10 * e)
            o.suite(f, d0, d1, (0.05, 0.16), "te_galva", 0.75)
        n = max(2, round((d1 - d0 - 3.0) / 2.6))
        for k in range(n + 1):
            d = d0 + 1.5 + (d1 - d0 - 3.0) * k / n
            o.poutre(c.brin(d, s, 1.02, 1.35), c.brin(d, s, 1.02, Y_COLLIER - 0.05), (0.10, 0.14))
            o.poutre(c.brin(d, s, 1.06, Y_COLLIER), c.brin(d, s, COLLIER + 0.20, Y_COLLIER), (0.10, 0.08))
            o.poutre(c.brin(d, s, -0.75, 1.10), c.brin(d, s, -0.75, Y_COLLIER - 0.05), (0.10, 0.12))
            o.poutre(c.brin(d, s, -0.78, Y_COLLIER), c.brin(d, s, COLLIER - 0.20, Y_COLLIER), (0.10, 0.08))


def deviation(o, sens, roues, g0, g1):
    """Organes qui tournent le câble. sens : +1 virage à droite de la montée ; roues : abscisses des grandes roues, sur le brin
    dont le dedans du virage est entre les voies ; l'autre brin file sur des galets à plat, de g0 à g1."""
    c = o.c
    sr = -sens                                                      # brin des roues ; son dedans est vers l'autre brin
    for d in roues:
        r = c.brin(d, sr, -ROUE)
        t = c.brin(d + 0.2, sr), c.brin(d - 0.2, sr)
        contact, centre = o.l(c.brin(d, sr)), o.l(r)
        v = [a - b for a, b in zip(o.l(t[0]), o.l(t[1]))]
        w = [a - b for a, b in zip(contact, centre)]
        sgn = math.copysign(1.0, (w[2] * v[0] - w[0] * v[2]))
        o.p.append(dict(f="poulie", c=centre, axe=[0, 1, 0], r=ROUE, r_cable=ROUE, rapport=sgn, l=0.16, style="roue", m="te_blanc", ligne=CLE, cote=sr))
        for y0, y1 in ((0.10, 1.05), (-0.45, -0.10)):
            o.rond((r[0], r[1] + y0, r[2]), (r[0], r[1] + y1, r[2]), 0.13)
    n = max(3, round((g1 - g0) / 0.56))
    for k in range(n + 1):                                           # galets à plat, pendus à leur rail (la pince passe dessous)
        d = g0 + (g1 - g0) * k / n
        a = c.brin(d, -sr, DEDANS)
        o.rond((a[0], a[1] - 0.05, a[2]), (a[0], a[1] + 0.09, a[2]), 0.185, "te_noir")
        o.rond((a[0], a[1] + 0.09, a[2]), (a[0], a[1] + 0.30, a[2]), 0.045)
    o.suite(lambda d: c.brin(d, -sr, DEDANS, 0.33), g0 - 0.3, g1 + 0.3, (0.24, 0.10))
    for s, bouts in ((sr, (o.d0 + 1.3, o.d1 - 1.3)), (-sr, (o.d0 + 1.0, o.d1 - 1.0))):
        for d in bouts:                                              # trois galets porteurs à l'entrée et à la sortie
            for k in (-1, 0, 1):
                a, b = c.brin(d + 0.42 * k, s, -0.07, -0.225), c.brin(d + 0.42 * k, s, 0.05, -0.225)
                o.rond(a, b, 0.20, "te_noir")
                o.rond(a, c.brin(d + 0.42 * k, s, -0.30, -0.225), 0.03)
            o.poutre(c.brin(d - 0.75, s, -0.30, -0.225), c.brin(d + 0.75, s, -0.30, -0.225), (0.07, 0.20))
            o.poutre(c.brin(d, s, -0.33, -0.2), c.brin(d, s, -0.75, 0.95), (0.12, 0.12))


def charpente(o, cadres):
    """Deux longerons cintrés entre les voies, traverses au-dessus des câbles, passerelle d'entretien et ses garde-corps."""
    c, a, b = o.c, o.d0 + 0.3, o.d1 - 0.3
    for n in (-1.02, 1.02):
        o.suite(lambda d, n=n: c.milieu(d, n, 1.02), a, b, (0.22, 0.42))
    for d in cadres:
        o.poutre(c.brin(d, -1, 1.12, 1.42), c.brin(d, 1, 1.12, 1.42), (0.26, 0.30))
    o.suite(lambda d: c.milieu(d, 0.0, 1.62), a, b, (1.5, 0.05), "te_grille")
    for n in (-0.74, 0.74):
        for h in (0.55, 1.08):
            o.suite(lambda d, n=n, h=h: c.milieu(d, n, 1.64 + h), a, b, 0.022)
        k = max(2, round((b - a) / 1.6))
        for i in range(k + 1):
            d = a + (b - a) * i / k
            o.rond(c.milieu(d, n, 1.6), c.milieu(d, n, 2.72), 0.022)


def jambes(o, ds, y_cadre, ecart=2.5, portee=1.3):
    """Poteaux entre les voies jusqu'au cadre bas, puis jambes écartées jusqu'au sol, matelas orange au pied."""
    c = o.c
    for i, d in enumerate(ds):
        for s in (-1, 1):
            o.poutre(c.milieu(d, s * 0.82, 0.85), c.milieu(d, s * 0.82, y_cadre), (0.26, 0.26))
            h = o.sol(d)
            dz = portee * (1 if i else -1)
            haut, pied = c.milieu(d, s * 0.95, y_cadre), c.milieu(d + dz, s * ecart)
            pied = (pied[0], h - 0.6, pied[2])
            o.poutre(haut, pied, (0.30, 0.30))
            u = (h - pied[1]) / (haut[1] - pied[1]), (h + 1.9 - pied[1]) / (haut[1] - pied[1])
            p0, p1 = ([pied[k] + (haut[k] - pied[k]) * v for k in range(3)] for v in u)
            o.rond(p0, p1, 0.30, "te_orange")
            q = o.l(p0)
            o.p.boite([q[0], q[1] - 0.8, q[2]], [1.1, 0.95, 1.1], "te_beton")
            o.p.boite([q[0], q[1], q[2]], [0.5, 2.0, 0.5], "te_orange", solide=True, vu=False)
        o.poutre(c.milieu(d, -1.0, y_cadre), c.milieu(d, 1.0, y_cadre), (0.24, 0.28))


def cadre_bas(o, y, larg, d0, d1):
    """Passerelle de ronde sous les cabines (relevée au laser) : lisses cintrées, caillebotis, traverses."""
    c = o.c
    for s in (-1, 1):
        o.suite(lambda d, s=s: c.milieu(d, s * larg, y), d0, d1, (0.16, 0.26))
        o.suite(lambda d, s=s: c.milieu(d, s * (larg - 0.35), y + 0.15), d0, d1, (0.6, 0.04), "te_grille")
    for d in (d0, (d0 + d1) / 2, d1):
        o.poutre(c.milieu(d, -larg, y), c.milieu(d, larg, y), (0.18, 0.24))


def sol_lin(d0, h0, d1, h1):
    return lambda d: h0 + (h1 - h0) * (d - d0) / (d1 - d0)


def virage_a():
    o = Ouvrage(Courbe(), 116.4, 133.0, sol_lin(121.0, 1800.0, 128.1, 1801.8))
    deviation(o, 1, [124.6], 121.4, 127.9)
    charpente(o, [117.6, 121.0, 124.6, 128.2, 131.8])
    guides(o, 116.4, 133.0)
    cadre_bas(o, -5.3, 3.0, 120.4, 129.0)
    jambes(o, (121.2, 128.0), -5.3)
    return o.edifice("telecentre_virage_a", "Télécentre, virage du bas")


def virage_c():
    o = Ouvrage(Courbe(), 332.0, 353.0, sol_lin(337.1, 1844.9, 344.7, 1845.9))
    deviation(o, 1, [337.4, 344.4], 335.2, 346.8)
    charpente(o, [333.2, 337.4, 341.0, 344.4, 348.2, 351.8])
    guides(o, 332.0, 353.0)
    cadre_bas(o, -5.9, 3.0, 336.0, 348.5)
    jambes(o, (336.6, 347.2), -5.9)
    return o.edifice("telecentre_virage_c", "Télécentre, virage du haut")


def intermediaire():
    """Gare intermédiaire dans le virage B : quais d'acier en l'air de part et d'autre des cabines, quai du milieu, quatre
    escaliers, guérite de bois ; la piste passe dessous."""
    c = Courbe()
    o = Ouvrage(c, 232.0, 256.6, sol_lin(236.0, 1821.3, 253.0, 1822.7))
    deviation(o, -1, [239.6, 249.8], 236.0, 253.4)
    charpente(o, [233.2, 237.0, 241.2, 245.4, 249.6, 252.6, 255.6])
    guides(o, 232.0, 256.6)
    a, b, yq = 232.6, 256.2, -PLANCHER
    n = 9
    def dalle(f0, f1, m="te_grille", y=0.0):
        for k in range(n):
            d, e = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
            pts = [o.l(q) for q in (f0(d), f0(e), f1(e), f1(d))]
            V.plan(o.p, [(q[0], q[2]) for q in pts], yq - 0.16 + y, yq + y, m)
    for s in (-1, 1):
        dalle(lambda d, s=s: c.brin(d, s, 0.86), lambda d, s=s: c.brin(d, s, 2.75))
        for e in (0.95, 2.70):
            o.suite(lambda d, s=s, e=e: c.brin(d, s, e, yq - 0.36), a, b, (0.20, 0.36), "te_blanc", 2.6)
        for h in (0.35, 0.70):                                       # garde-corps à lisses de bois
            o.suite(lambda d, s=s, h=h: c.brin(d, s, 2.70, yq + h), a, b, (0.05, 0.20), "te_bois", 2.6)
        o.suite(lambda d, s=s: c.brin(d, s, 2.70, yq + 1.08), a, b, 0.035, "te_galva", 2.6)
        for k in range(n):                                           # (paroi du garde-corps pour le marcheur)
            p, q = (c.brin(a + (b - a) * (k + v) / n, s, 2.74) for v in (0, 1))
            p, q = o.l(p), o.l(q)
            o.p.boite([(p[0] + q[0]) / 2, yq, (p[2] + q[2]) / 2], [math.hypot(q[0] - p[0], q[2] - p[2]), 1.3, 0.08], "te_bois", solide=True, vu=False,
                      cap=round(math.degrees(math.atan2(q[2] - p[2], q[0] - p[0])), 2))
    dalle(lambda d: c.milieu(d, -1.02), lambda d: c.milieu(d, 1.02))
    for s in (-1, 1):
        dalle(lambda d, s=s: c.milieu(d, s * 1.02), lambda d, s=s: c.brin(d, s, 0.86), "te_tole", -0.28)   # fond de la voie des cabines
    for d in (233.6, 238.6, 244.6, 250.0, 255.2):
        o.poutre(c.brin(d, -1, 2.7, yq - 0.62), c.brin(d, 1, 2.7, yq - 0.62), (0.24, 0.34))
    jambes(o, (236.6, 242.6), yq - 0.7, 3.4, 1.6)
    jambes(o, (248.0, 253.4), yq - 0.7, 3.4, 1.6)
    # guérite de planches au bout aval du quai de droite
    g = o.l(c.brin(235.6, 1, 2.1, yq))
    cap0 = round(-math.degrees(cap(o.c.q[6], o.c.q[7])), 1)
    o.p.boite(g, [1.9, 2.3, 3.0], "te_bois", solide=True, cap=cap0)
    o.p.boite([g[0], g[1] + 1.05, g[2]], [1.96, 0.85, 2.2], "te_vitre", cap=cap0)
    o.p.boite([g[0], g[1] + 2.3, g[2]], [2.5, 0.14, 3.6], "te_bois_fonce", cap=cap0)
    o.p.boite([g[0], g[1] + 2.44, g[2]], [2.4, 0.16, 3.5], "te_neige", cap=cap0)
    # escaliers : deux vers l'amont (le sol est à 4 m), deux vers l'aval, en deux volées
    for s in (-1, 1):
        for bout, sens in ((b, 1), (a, -1)):
            q0, q1 = c.brin(bout, s, 1.8), c.brin(bout + sens * 0.5, s, 1.8)
            ux, uz = (q1[0] - q0[0]), -(q1[2] - q0[2])
            k = math.hypot(ux, uz)
            marches(o, o.l((q0[0], 0, q0[2])), (ux / k, uz / k), yq, o.sol(bout) + (1.9 if sens > 0 else -0.3) - o.ym)
    return o.edifice("telecentre_virage_b", "Télécentre, gare intermédiaire")


def marches(o, p, u, y0, y1, larg=1.3, pas=0.29, h=0.175):
    """Escalier d'acier de (p, y0) vers u jusqu'à y1, un palier au milieu s'il est long ; limons et lisses."""
    n = max(2, math.ceil((y0 - y1) / h))
    palier = n // 2 if n > 16 else None
    cp, s, y = round(math.degrees(math.atan2(u[1], u[0])), 2), 0.0, y0
    debut = (0.0, y0)
    for k in range(n):
        y -= h
        l = pas
        if k == palier:
            l = 1.3
        o.p.boite([p[0] + u[0] * (s + l / 2), y - 0.06, p[2] + u[1] * (s + l / 2)], [l + 0.02, 0.06, larg], "te_grille", solide=True, cap=cp)
        s += l
        if k == palier or k == n - 1:
            for c in (-1, 1):
                v = (-u[1] * c * (larg / 2 + 0.04), u[0] * c * (larg / 2 + 0.04))
                a, b = ([p[0] + u[0] * q[0] + v[0], q[1], p[2] + u[1] * q[0] + v[1]] for q in (debut, (s, y)))
                o.p.append(dict(f="barre", c=G.r2([a[0], a[1] - 0.15, a[2]]), b=G.r2([b[0], b[1] - 0.15, b[2]]), r=0.05, t=[0.06, 0.26], m="te_blanc"))
                for e in (0.55, 1.05):
                    o.p.barre([a[0], a[1] + e, a[2]], [b[0], b[1] + e, b[2]], 0.028, "te_galva")
            debut = (s, y)

# --- gares ------------------------------------------------------------------------------------------------------------------

H_CABLE = 3.80                                                      # câble au-dessus du quai (suspente de la cabine ouverte)


def potence(p, h, z, larg=3.0):
    """Potence de décâblage en V du pylône de la gare (photos)."""
    y = h + 2.7
    p.barre([-larg, y, z], [larg, y, z], 0.075, "te_blanc")
    for s in (-1, 1):
        p.barre([s * 0.9, h + 0.3, z], [s * (larg - 0.3), y, z], 0.06, "te_blanc")
        p.barre([s * 0.9, h + 0.3, z], [s * 0.2, y, z], 0.05, "te_blanc")
        p.barre([s * (larg - 0.1), y, z], [s * (larg - 0.1), y - 0.8, z], 0.05, "te_blanc")


def rails(p, h, voie, z0, z1):
    """Deux rails où court le collier des suspentes : ils limitent le balancement (photos)."""
    for s in (-1, 1):
        for c in (-1, 1):
            x = s * (voie / 2 + COLLIER) + c * 0.20
            p.barre([x, h + Y_COLLIER, z0 + 1.2], [x, h + Y_COLLIER, z1], 0.05, "te_galva")
            p.barre([x, h + Y_COLLIER, z0 + 1.2], [x + c * 0.42, h + Y_COLLIER + 0.1, z0 - 0.2], 0.05, "te_galva")
        for z in (z0 + 1.6, (z0 + z1) / 2, z1 - 0.3):
            x = s * (voie / 2 + COLLIER)
            p.barre([x - s * 0.20, h + Y_COLLIER, z], [s * 1.0, h + Y_COLLIER, z], 0.05, "te_blanc")
            p.barre([s * 1.0, h + Y_COLLIER, z], [s * 1.0, h + 0.1, z], 0.07, "te_blanc")
            p.barre([x + s * 0.20, h + Y_COLLIER, z], [x + s * 0.72, h + Y_COLLIER, z], 0.05, "te_blanc")
            p.barre([x + s * 0.72, h + Y_COLLIER, z], [x + s * 0.72, h + 1.05, z], 0.06, "te_blanc")
            p.barre([x + s * 0.72, h + 1.05, z], [s * 1.0, h + 0.35, z], 0.06, "te_blanc")


def peindre(p, table):
    for q in p:
        for k in ("m", "dessus"):
            if q.get(k) in table:
                q[k] = table[q[k]]


PEINTURE = {"mv_acier": "te_blanc", "mv_acier_sombre": "te_noir", "mv_beton": "te_beton", "mv_bois": "te_bois", "mv_blanc": "te_blanc",
            "mv_jaune": "te_jaune", "mv_grille": "te_grille", "mv_neige": "te_sol"}


def toit_halle(x, z):
    """Dessous du toit, au laser : pan de la Maison de l'Alpe, relevé en auvent au-dessus de la sortie des cabines."""
    return max(4.58 - 0.38 * x + 0.089 * z, (5.65 - 0.13 * x + 0.07 * z) if z < 11.0 else -9.0)


def gare_aval():
    """Halle sous le toit prolongé de la Maison de l'Alpe : pilier de béton, motrice en haut d'un arbre vertical (moteur enterré)."""
    p, h = G.P(), H_CABLE
    x0, x1, z0, z1 = -4.7, 5.0, 0.3, 22.5
    M.charpente(p, h, VOIE, 11.0, 4.0, -4.3, larg=1.3, prof=2.4)
    potence(p, h, -0.6)
    rails(p, h, VOIE, -0.6, 9.6)
    p.cyl([0.0, 0.0, 11.0], 0.55, 0.22, "te_beton")                   # arbre de la motrice, du local enterré à la roue
    p.cyl([0.0, 0.22, 11.0], 0.34, h - 1.0, "te_galva", solide=True)
    p.cyl([0.0, 2.3, 11.0], 0.46, 0.28, "te_galva")
    # dalle, sa rive au-dessus de la route, le filet de la fosse
    V.plan(p, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -0.35, 0.0, "te_beton")
    p.mur(x0, x1, z0 + 1.2, z0 + 1.5, -4.6, -0.35, "te_beton")
    p.mur(x0, x1, z1 - 0.3, z1, -6.0, -0.35, "te_beton")
    p.mur(x1 - 0.3, x1, z0 + 1.2, z1, -5.5, -0.35, "te_beton")
    for s in (-1, 1):
        V.lisse(p, (s * 3.0, z0 + 0.1), (x1 if s > 0 else x0, z0 + 0.1), 0.0, "te_galva")
    V.lisse(p, (-0.95, z0 + 0.1), (0.95, z0 + 0.1), 0.0, "te_galva")
    p.boite([0, -0.9, z0 - 0.9], [7.6, 0.06, 2.2], "te_grille")       # filet sous la sortie des cabines
    # toit : tôle dessous, neige dessus
    for a, b, e in ((0.0, 11.0, lambda x, z: 5.65 - 0.13 * x + 0.07 * z), (11.0, z1, lambda x, z: 4.58 - 0.38 * x + 0.089 * z)):
        n = 24
        for k in range(n):                                           # bacs d'acier dans le sens de la pente, la neige dessus
            za, zb = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
            zm = (za + zb) / 2
            for dy, t, m in ((0.04, 0.08, "te_tole"), (0.20, 0.24, "te_neige")):
                p.append(dict(f="barre", c=G.r2([x0 - 0.1, e(x0 - 0.1, zm) + dy, zm]), b=G.r2([x1 + 0.3, e(x1 + 0.3, zm) + dy, zm]), r=0.05, t=[round(zb - za + 0.01, 3), t], m=m))
        for z in (a + 0.3, (a + b) / 2, b - 0.3):                    # fermes de tube sous la tôle
            A, B = [x0, e(x0, z) - 0.15, z], [x1, e(x1, z) - 0.15, z]
            p.barre(A, B, 0.07, "te_galva")
            C, D = [x0, A[1] - 0.55, z], [x1, B[1] - 0.45, z]
            if z < 9.0 or z > 15.0:
                p.barre(C, D, 0.05, "te_galva")
                for k in range(8):
                    u, v = k / 8, (k + 1) / 8
                    q = [[A[i] + (B[i] - A[i]) * u for i in range(3)], [C[i] + (D[i] - C[i]) * v for i in range(3)]]
                    p.barre(*(q if k % 2 else ([C[i] + (D[i] - C[i]) * u for i in range(3)], [A[i] + (B[i] - A[i]) * v for i in range(3)])), 0.03, "te_galva")
    # bandeau de rive de l'auvent, côté sortie, et joue entre les deux pans
    yb = [5.65 - 0.13 * x for x in (x0 - 0.1, x1 + 0.3)]
    p.append(dict(f="barre", c=G.r2([x0 - 0.1, yb[0] + 0.02, 0.0]), b=G.r2([x1 + 0.3, yb[1] + 0.02, 0.0]), r=0.05, t=[0.12, 0.62], m="te_bois_fonce"))
    for k in range(6):
        xa, xb = -2.0 + 1.2 * k, -2.0 + 1.2 * (k + 1)
        lo, hi = 4.58 - 0.38 * xb + 0.98, 5.65 - 0.13 * xb + 0.77 + 0.1
        if hi > lo:
            p.mur(xa, xb, 10.95, 11.05, lo, hi, "te_tole", solide=False)
    # côté de la route : bardage de tôle sur un muret de planches, ouvert au droit de l'escalier
    for a, b in ((0.3, 2.2), (2.2, 5.0), (5.0, 7.0), (9.0, 11.0), (11.0, 15.0), (15.0, 19.0), (19.0, z1)):
        zm = (a + b) / 2
        y = (5.65 - 0.13 * x1 + 0.07 * a) if b <= 11.0 else 4.58 - 0.38 * x1 + 0.089 * a
        p.mur(x1 - 0.12, x1, a, b, 2.1 if b <= 11.0 else 1.1, y, "te_bardage")
        p.mur(x1 - 0.14, x1, a, b, 0.0, 1.1, "te_bois")
    p.mur(x1 - 0.12, x1, 7.0, 9.0, 2.35, 5.65 - 0.13 * x1 + 0.49, "te_bardage")
    for z in (0.3, 7.0, 9.0, 15.0, z1 - 0.1):
        p.boite([x1 - 0.06, 0.0, z], [0.2, toit_halle(x1, z) - 0.05, 0.2], "te_galva")
    # fond de la halle et mur de la Maison de l'Alpe : clins rouge-brun, vitrines, banc, plans des pistes
    for k in range(6):
        xa, xb = x0 + (x1 - x0) * k / 6, x0 + (x1 - x0) * (k + 1) / 6
        p.mur(xa, xb, z1 - 0.15, z1, 0.0, 4.58 - 0.38 * xb + 0.089 * z1, "te_bois")
    for a, b in ((z0, 5.0), (5.0, 11.0), (11.0, 17.0), (17.0, z1)):
        p.mur(x0, x0 + 0.15, a, b, 0.0, toit_halle(x0, a) - 0.02, "te_bois")
    p.boite([x0 + 0.17, 0.0, 16.0], [0.06, 2.15, 1.7], "te_vitre")
    for z in (15.1, 16.0, 16.9):
        p.boite([x0 + 0.18, 0.0, z], [0.08, 2.2, 0.08], "te_noir")
    for z, l in ((13.0, 1.6), (10.6, 1.2), (8.6, 1.2)):
        p.boite([x0 + 0.18, 1.0, z], [0.05, 1.2, l], "te_plan")
        p.boite([x0 + 0.17, 0.94, z], [0.05, 1.32, l + 0.12], "te_noir")
    p.boite([x0 + 0.45, 0.42, 20.0], [0.42, 0.06, 2.6], "te_bois", solide=True)
    for z in (19.0, 21.0):
        p.boite([x0 + 0.45, 0.0, z], [0.36, 0.42, 0.06], "te_noir")
    # poste de conduite vitré, pupitre ; file d'attente
    for a, b, c, d in ((2.6, 4.7, 16.0, 16.1), (2.6, 2.7, 16.0, 18.6), (2.6, 4.7, 18.5, 18.6)):
        p.mur(a, b, c, d, 0.0, 1.0, "te_bois")
        p.mur(a, b, c, d, 1.0, 2.1, "te_vitre")
        p.mur(a, b, c, d, 2.1, 2.3, "te_bois", solide=False)
    p.boite([3.65, 2.3, 17.3], [2.2, 0.08, 2.7], "te_bois_fonce")
    p.boite([3.4, 0.0, 16.5], [1.3, 0.95, 0.5], "te_galva")
    p.lampes([(-3.0, 4.0), (-3.0, 9.0), (3.2, 4.0), (0.0, 15.5), (-2.5, 19.0)], 3.9)
    for q in p:
        if q.get("m") == "sy_lampe":
            q["m"] = "te_lampe"
    p.panneau([0.0, 1.9, 2.72], 270, 1.0, 0.5, ["TÉLÉCENTRE", "GARE AVAL"], ht=0.11, fond="te_jaune", cadre="te_noir")
    # escalier d'acier vers la route
    V.plan(p, [(x1, 6.9), (x1 + 1.7, 6.9), (x1 + 1.7, 9.1), (x1, 9.1)], -0.2, 0.0, "te_grille")
    V.lisse(p, (x1 + 1.65, 6.95), (x1 + 1.65, 9.05), 0.0, "te_galva")
    V.lisse(p, (x1 + 0.05, 6.95), (x1 + 1.65, 6.95), 0.0, "te_galva")
    o = Ouvrage.__new__(Ouvrage)
    o.p = p
    marches(o, [x1 + 0.85, 0, 9.1], (0.0, 1.0), 0.0, -4.55, 1.4)
    p.boite([x1 + 0.2, -4.4, 7.2], [0.2, 4.2, 0.2], "te_galva")
    p.boite([x1 + 1.5, -4.4, 7.2], [0.2, 4.2, 0.2], "te_galva")

    def regle(x, z, b):
        if x0 - 1.0 <= x <= x1 + 0.5 and -1.0 < z < z1 + 1.0:
            return min(b, -4.4)
        if x1 <= x <= x1 + 4.0 and 2.0 < z < 23.0:
            return -4.55
        return b
    M.sol(p, "telecentre_aval", QUAI_AVAL, regle)
    va = [[6.0, -4.5, 21.0], [x1 + 0.85, -4.5, 19.6], [x1 + 0.85, 0.0, 8.6], [4.2, 0.0, 8.0], [3.3, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la route à l'embarquement, Télécentre", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la route à l'autre quai, Télécentre", pts=va[:4] + [[4.0, 0.0, 14.6], [-3.3, 0.0, 14.6], [-3.3, 0.0, 7.0]]))
    peindre(p, PEINTURE)
    x, z = monde(AVANCE, 0.0)
    return dict(cle="telecentre_gare_aval", nom="Télécentre, gare aval", x=round(x, 2), z=round(z, 2), y=QUAI_AVAL, cap=G.cap_de((-U[0], U[1])), pieces=p)


def gare_amont():
    """Quai de planches au-dessus de la neige, pilier de béton, roue tendue par un vérin, rampe en deux volées (photos, laser)."""
    p, h = G.P(), H_CABLE
    M.charpente(p, h, VOIE, 11.0, 4.0, -2.9, larg=1.1, prof=3.6)
    potence(p, h, -1.0)
    rails(p, h, VOIE, -1.0, 9.6)
    p.barre([0, h + 0.38, 6.6], [0, h + 0.38, 9.6], 0.13, "te_galva")                      # vérin de tension
    p.boite([0, h + 0.62, 4.4], [0.9, 0.8, 1.2], "te_blanc")
    x0, x1, z0, z1 = -5.3, 4.22, -1.6, 17.4
    V.plan(p, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -0.25, 0.0, "te_dalle")
    for x in (x0 + 0.4, -1.6, 1.4, x1 - 0.4):
        for z in (-1.0, 4.0, 9.5, 16.6):
            p.boite([x, -3.2, z], [0.3, 2.95, 0.3], "te_galva")
    for z in (-1.0, 4.0, 9.5, 16.6):
        p.mur(x0, x1, z - 0.1, z + 0.1, -0.55, -0.25, "te_galva", solide=False)
    # palissades de planches brunes
    def planches(a, b, ya=0.0, yb=0.0):
        lon = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, round(lon / 0.17))
        cp = round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 2)
        for k in range(n):
            u = (k + 0.5) / n
            p.boite([a[0] + (b[0] - a[0]) * u, ya + (yb - ya) * u + 0.06, a[1] + (b[1] - a[1]) * u], [0.13, 1.02, 0.03], "te_planche", cap=cp)
        for e in (0.25, 0.85):
            p.append(dict(f="barre", c=G.r2([a[0], ya + e, a[1]]), b=G.r2([b[0], yb + e, b[1]]), r=0.04, t=[0.06, 0.09], m="te_planche"))
        m = max(1, round(abs(yb - ya) / 0.4))
        for k in range(m):
            u = (k + 0.5) / m
            p.boite([a[0] + (b[0] - a[0]) * u, ya + (yb - ya) * u, a[1] + (b[1] - a[1]) * u], [lon / m, 1.25, 0.08], "te_planche", solide=True, vu=False, cap=cp)
    planches((x0, 2.0), (x0, z1))
    planches((x1, 2.0), (x1, z1))
    for s, xe in ((-1, x0), (1, x1)):
        planches((s * 3.1, z0 + 0.1), (xe, z0 + 0.1))
        planches((xe, z0 + 0.1), (xe, 2.0))
    V.lisse(p, (-1.0, z0 + 0.1), (1.0, z0 + 0.1), 0.0, "te_galva")
    planches((-3.4, z1), (x1, z1))
    # rampe : du quai vers la droite, demi-tour, puis retour vers l'entrée
    ya, yb = -1.25, -2.45
    p.append(dict(f="prisme", c=[0, -3.2, 0], h=3.2, pts=[G.r2(q) for q in ((x0, z1, 3.2), (-3.4, z1, 3.2), (-3.4, z1 + 1.9, 3.2), (x0, z1 + 1.9, 3.2))], m="te_bois_fonce", dessus="te_dalle", solide=True))
    p.append(dict(f="prisme", c=[0, -3.2, 0], h=3.2, pts=[G.r2(q) for q in ((-3.4, z1 + 0.05, 3.2), (4.4, z1 + 0.05, 3.2 + ya), (4.4, z1 + 1.9, 3.2 + ya), (-3.4, z1 + 1.9, 3.2))], m="te_bois_fonce", dessus="te_dalle", solide=True))
    p.append(dict(f="prisme", c=[0, -3.2, 0], h=3.2, pts=[G.r2(q) for q in ((4.4, z1 + 0.05, 3.2 + ya), (6.3, z1 + 0.05, 3.2 + ya), (6.3, z1 + 3.8, 3.2 + ya), (4.4, z1 + 3.8, 3.2 + ya))], m="te_bois_fonce", dessus="te_dalle", solide=True))
    p.append(dict(f="prisme", c=[0, -3.2, 0], h=3.2, pts=[G.r2(q) for q in ((-3.4, z1 + 1.95, 3.2 + yb), (4.4, z1 + 1.95, 3.2 + ya), (4.4, z1 + 3.8, 3.2 + ya), (-3.4, z1 + 3.8, 3.2 + yb))], m="te_bois_fonce", dessus="te_dalle", solide=True))
    planches((x0, z1), (x0, z1 + 1.9))
    planches((x0, z1 + 1.9), (-3.4, z1 + 1.9))
    planches((-3.4, z1 + 1.9), (4.4, z1 + 1.9), 0.0, ya)
    planches((6.3, z1), (6.3, z1 + 3.8), ya, ya)
    planches((4.4, z1), (6.3, z1), ya, ya)
    planches((6.3, z1 + 3.8), (4.4, z1 + 3.8), ya, ya)
    planches((4.4, z1 + 3.8), (-3.4, z1 + 3.8), ya, yb)
    # guérite de planches sous son toit à deux pans, vitres sur trois faces
    gx, gz, l = 2.7, 14.9, 2.3
    for a, b, c, d in ((gx - l / 2, gx + l / 2, gz - l / 2, gz - l / 2 + 0.1), (gx - l / 2, gx - l / 2 + 0.1, gz - l / 2, gz + l / 2),
                       (gx + l / 2 - 0.1, gx + l / 2, gz - l / 2, gz + l / 2), (gx - l / 2, gx + l / 2, gz + l / 2 - 0.1, gz + l / 2)):
        p.mur(a, b, c, d, 0.0, 1.05, "te_planche")
        p.mur(a, b, c, d, 1.05, 1.95, "te_vitre")
        p.mur(a, b, c, d, 1.95, 2.25, "te_planche", solide=False)
    for a in (-1, 1):
        for b in (-1, 1):
            p.boite([gx + a * (l / 2 - 0.08), 0.0, gz + b * (l / 2 - 0.08)], [0.22, 2.25, 0.22], "te_planche")
    c = l / 2 + 0.35
    p.append(dict(f="prisme", c=[0, 2.25, 0], h=0.12, pts=[G.r2(q) for q in ((gx - c, gz - c, 0.12), (gx, gz - c, 0.65), (gx, gz + c, 0.65), (gx - c, gz + c, 0.12))], m="te_planche", dessus="te_neige", solide=False))
    p.append(dict(f="prisme", c=[0, 2.25, 0], h=0.12, pts=[G.r2(q) for q in ((gx, gz - c, 0.65), (gx + c, gz - c, 0.12), (gx + c, gz + c, 0.12), (gx, gz + c, 0.65))], m="te_planche", dessus="te_neige", solide=False))
    p.panneau([-3.9, -0.6, z1 + 3.9], 90, 1.5, 0.45, ["TÉLÉCENTRE"], ht=0.17, encre=[0.1, 0.25, 0.5], cadre="te_noir", fond="te_blanc")
    p.barre([5.8, -3.0, 6.3], [5.8, 7.0, 6.3], 0.09, "te_galva")                              # mât d'éclairage (laser)
    p.boite([5.8, 7.0, 6.3], [1.2, 0.3, 0.3], "te_noir")

    def regle(x, z, b):
        if x0 - 0.6 <= x <= x1 + 0.6 and z0 - 1.0 <= z <= z1:
            return min(b, -2.2)
        if -3.0 < x < 7.0 and z1 < z < z1 + 4.0:
            return min(b, -2.75)
        if x < -3.0 and z > z1 + 1.9:
            return -2.47
        return b
    M.sol(p, "telecentre_amont", QUAI_AMONT, regle)
    va = [[-6.5, -2.45, z1 + 2.9], [-3.4, yb, z1 + 2.9], [5.3, ya, z1 + 2.9], [5.3, ya, z1 + 0.95], [-4.3, 0.0, z1 + 0.95], [-4.3, 0.0, 12.0], [-3.3, 0.0, 6.0]]
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'embarquement du haut, Télécentre", pts=va))
    p.append(dict(f="chemin", c=[0, 0, 0], nom="de la neige à l'autre quai du haut, Télécentre", pts=va[:5] + [[-4.3, 0.0, 15.0], [0.6, 0.0, 15.0], [3.2, 0.0, 12.6], [3.3, 0.0, 6.0]]))
    peindre(p, PEINTURE)
    x, z = monde(LONG - RECUL, 0.0)
    return dict(cle="telecentre_gare_amont", nom="Télécentre, gare amont", x=round(x, 2), z=round(z, 2), y=QUAI_AMONT, cap=G.cap_de((U[0], -U[1])), pieces=p)


def main() -> None:
    G.COMPLEMENT = COMPLEMENT
    t = COMPLEMENT.read_text(encoding="utf-8")
    ligne, cable, ap = reglages()
    t = M.poser(M.poser(t, "lignes", CLE, ligne), "cables", CLE, cable)
    if "gares_decalees" not in json.loads(t):
        t = t.replace("{", '{\n "gares_decalees": {"avances_aval": {}, "reculs_amont": {}},', 1)
    for sorte, m in (("avances_aval", AVANCE), ("reculs_amont", RECUL)):
        t = M.poser(t, "gares_decalees/" + sorte, CLE, m)
    json.loads(t)
    COMPLEMENT.write_text(t, encoding="utf-8")
    neufs = [gare_aval(), virage_a(), intermediaire(), virage_c(), gare_amont()]
    for e in neufs:
        G.separer(e["pieces"])
    G.ecrire(neufs, "telecentre_", MATIERES, "te_")
    for e in neufs:
        print("%-22s %3d pièces" % (e["cle"], len(e["pieces"])))
    print("%d appuis : %s" % (len(ap), " ".join("%s %.0f" % a[:2] for a in ap)))


if __name__ == "__main__":
    main()
