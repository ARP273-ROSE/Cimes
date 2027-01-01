#!/usr/bin/env python3
"""Plan de l'Aiguille : machinerie des DEUX tronçons du téléphérique de l'Aiguille du Midi, dans la salle des machines de
gare_plan_aiguille.py. Organes FONCTIONNELS : pièces « poulie » et « contrepoids » du moteur (machinerie_gare.gd), liées
aux lignes par leur clé — chaque roue tourne à ω = v / r, v vitesse du câble tracteur de sa ligne, sens déduit ici du
trajet du câble ; l'arbre du moteur en service tourne RAPPORT fois plus vite ; les contrepoids des porteurs du tronçon 1
montent de la longueur de câble que la cabine appelle dans sa portée (calculée par la ligne).

    python outils/complements/batisseurs/machinerie_plan_aiguille.py   (après gare_plan_aiguille.py, gare_service_plan.py
                                                                        et interieur_gares_midi.py ; peut être relancé)

Faits (description technique de l'installation et vue éclatée de la gare, références hors dépôt, rien n'en est copié) :
- tronçon 1 (poulie VERTE) : une seule poulie motrice couchée, plus étroite que la voie — le tracteur y est ramené par
  des galets à axe vertical, 8 d'un côté, 4 de l'autre ; réducteur épicycloïdal renversé sous la poulie, moteur de 569 kW
  en dessous, attaqué par un cardan ; quatre freins sur la piste de la poulie ; couronne dentée et moteur hydraulique
  de secours ; retour fixe à la gare aval (pas de contrepoids de tracteur) ;
- tronçon 2 (trois poulies ROUGES) : deux poulies motrices, chacune son motoréducteur ; une seule en service, l'autre
  débrayée de son réducteur et menée par le câble ; une contre-poulie folle sur un chariot FIXE (boulonné : ce n'est
  pas une tension), à couronne dentée pour le secours ; motrice à l'aval, retour fixe au sommet ;
- un moteur thermique de secours et sa pompe hydraulique (jaune), communs aux deux tronçons ;
- le treuil de chaque tronçon est reculé du côté de l'autre ;
- porteurs du tronçon 1 (51 mm) à contrepoids : 83,4 t chacun, jusqu'à 17 m de course, dans des fosses du côté du
  tronçon 2, repris par un câble de tension dévié sur un massif de béton courbe, avec deux câbles de sécurité ;
  porteurs du tronçon 2 scellés (aucun contrepoids mobile), déviés de côté pour laisser passer le tracteur.
ESTIMÉ : toutes les cotes et la place de chaque organe (rayons des poulies 2,0 et 1,6 m, 1,0 m pour les déviations,
galets, massifs), le rapport des réducteurs (20, soit ~1 200 tr/min au moteur à pleine vitesse), le côté des 8 galets,
la forme de la déviation des porteurs du tronçon 2. Contrepoids : cylindre de béton de 83,4 t (2,4 t/m³) → rayon 1,5 m,
hauteur 4,9 m. Mesuré : axes et voies des deux lignes du jeu, hauteur de leurs câbles en gare, vitesses des lignes
(10 et 12,5 m/s, inchangées).
"""
import json
import math

from aiguille_du_midi import COMPLEMENT
from gare_plan_aiguille import T1, T2, Y_SALLE, PUITS, PROF_PUITS, H_CABLE, X_PORTEUR1

DX_CHARIOT = 0.2914                 # le porteur est en dedans de l'axe de la voie (chariot du jeu)
Y_TRACTEUR = 0.32                   # tracteur sous le porteur
Z_RENVOI, R_RENVOI = 15.4, 1.20     # poulie de renvoi du tracteur derrière le quai (du nez), son rayon ; câble de 2 cm
ECART = 0.45                        # les porteurs s'écartent d'autant vers l'axe pour laisser monter le tracteur
S0, S1, S2, S3 = 10.8, 14.0, 17.0, 20.2   # début et fin de l'écart, début et fin du retour (reculs)
H_CABLE_JEU = 7.86                  # porteur au-dessus du quai (banc_fonds_cables)
Y_ROUES1 = Y_SALLE + 1.9            # plan de la poulie couchée du tronçon 1
Y_ROUES2 = Y_SALLE + 3.6            # plan des trois poulies du tronçon 2, au-dessus des brins du tronçon 1 qui passent dessous
R_DEV = 1.0                         # poulies de déviation (verticales) en tête des colonnes montantes
RAPPORT = 20.0                      # réducteur : tours du moteur par tour de poulie motrice
MAT = {"rouge_poulie_m": {"c": [0.78, 0.10, 0.09], "rug": 0.45, "metal": 0.3},
       "vert_poulie_m": {"c": [0.12, 0.55, 0.24], "rug": 0.45, "metal": 0.3},
       "orange_reducteur": {"c": [0.90, 0.45, 0.12], "rug": 0.5, "metal": 0.3},
       "bleu_moteur": {"c": [0.16, 0.42, 0.78], "rug": 0.5, "metal": 0.3},
       "rose_frein": {"c": [0.86, 0.36, 0.62], "rug": 0.5, "metal": 0.2},
       "jaune_secours": {"c": [0.93, 0.76, 0.12], "rug": 0.55, "metal": 0.2},
       "cable_machine": {"c": [0.17, 0.17, 0.18], "rug": 0.5, "metal": 0.6}}


def croix(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


class M(list):
    """Pièces de machinerie d'un édifice ; `ligne`, `cote` : brin de référence (x de la LIGNE) ; `entre` : +1 si ce brin
    ENTRE dans la gare quand il va vers l'amont (gare amont de sa ligne), −1 s'il en sort (gare aval)."""

    def __init__(self, ligne, cote):
        super().__init__()
        self.ligne, self.cote = ligne, cote

    def a(self, **k):
        for n in ("c", "b"):
            if n in k:
                k[n] = [round(v, 3) for v in k[n]]
        if "haut" in k:
            k["haut"] = round(k["haut"], 3)
        self.append({**k, "machinerie": True})

    def boite(self, c, t, m, cap=0.0, solide=False):
        self.a(f="boite", c=[round(v, 3) for v in c], t=[round(v, 3) for v in t], m=m, cap=cap, solide=solide)

    def barre(self, a, b, r, m):
        self.a(f="barre", c=[round(v, 3) for v in a], b=[round(v, 3) for v in b], r=r, m=m)

    def cyl(self, c, r, h, m):
        self.a(f="cylindre", c=[round(v, 3) for v in c], r=r, h=h, m=m, solide=False)

    def poulie(self, c, axe, r, contact, sens, m, style="roue", l=None, r_cable=None, rapport=1.0):
        """Roue de centre c et d'axe `axe` ; le câble la touche en `contact` et y file selon `sens` quand le brin de
        référence va vers l'amont : signe de ω = ((contact − c) × sens) · axe."""
        s = sum(u * v for u, v in zip(croix([p - q for p, q in zip(contact, c)], sens), axe))
        e = dict(f="poulie", c=[round(v, 3) for v in c], axe=list(axe), r=r, m=m, style=style, ligne=self.ligne,
                 cote=self.cote, rapport=round(math.copysign(rapport, s), 3))
        if l is not None:
            e["l"] = l
        if r_cable is not None:
            e["r_cable"] = r_cable
        self.a(**e)
        return math.copysign(1.0, s)


def ecart(z: float, retour: bool) -> float:
    """Écart du porteur vers l'axe au recul z : deux courbes douces (12° au plus), chacune couchée sur son sabot."""
    if z <= S0 or retour and z >= S3:
        return 0.0
    if z < S1:
        return ECART * 0.5 * (1 - math.cos(math.pi * (z - S0) / (S1 - S0)))
    if z > S2 and retour:
        return ECART * 0.5 * (1 + math.cos(math.pi * (z - S2) / (S3 - S2)))
    return ECART


def fonds(yr: float, retour: bool, z_fin: float) -> tuple:
    """Réglages « fond_porteur_* » et « fond_tracteur_* » : le moteur y mène ses câbles, toujours posés sur un organe."""
    por = [[S0]] + [[round(S0 + (S1 - S0) * k / 8, 3), H_CABLE_JEU, round(ecart(S0 + (S1 - S0) * k / 8, retour), 3)] for k in range(1, 9)]
    por.append([S2, H_CABLE_JEU, ECART])
    if retour:
        por += [[round(S2 + (S3 - S2) * k / 8, 3), H_CABLE_JEU, round(ecart(S2 + (S3 - S2) * k / 8, retour), 3)] for k in range(1, 9)]
    por.append([round(z_fin, 3), H_CABLE_JEU, 0.0 if retour else ECART])
    r, yt = R_RENVOI + 0.02, H_CABLE_JEU - Y_TRACTEUR
    tra = [[Z_RENVOI]]
    for k in range(1, 11):
        t = math.radians(9.0 * k)
        tra.append([round(Z_RENVOI + r * math.sin(t), 3), round(yt + r * (1 - math.cos(t)), 3)])
    for k in range(0, 9):
        t = math.radians(90.0 * k / 8)
        tra.append([round(Z0 - R_DEV * math.cos(t), 3), round(yr - R_DEV + R_DEV * math.sin(t), 3)])
    return por, tra


def sabots(m: M, a: float, retour: bool, plafonds) -> None:
    """Sabots courbes sous les porteurs déviés, pendus au plafond par des équerres, du côté libre du tracteur."""
    for sx in (-1.0, 1.0):
        for z0, z1 in ((S0, S1), (S2, S3)) if retour else ((S0, S1),):
            pts = [[sx * (a - ecart(z0 + (z1 - z0) * k / 8, retour)), H_CABLE_JEU - 0.10, z0 + (z1 - z0) * k / 8] for k in range(9)]
            for p, q in zip(pts, pts[1:]):
                m.barre(p, q, 0.07, "acier_sombre")
            for k in (1, 4, 7):
                x, y, z = pts[k]
                xh = x - sx * 0.34
                m.barre([x, y, z], [xh, y, z], 0.05, "acier_sombre")
                m.boite([xh, y - 0.06, z], [0.12, plafonds(z) - y, 0.12], "acier_sombre")


def montee(m: M, a: float, yr: float, entre: float, x_ref: float) -> dict:
    """Brins du tracteur à x = ± a (repère de la gare, +z vers le fond) : renvoi derrière le quai, colonne montante,
    poulie de déviation dont le dessus est en yr. Rend {côté : sens en z du brin quand le brin de référence (côté x_ref,
    sens `entre`) va vers l'amont} ; le câble repart de (± a, yr, Z0) vers le fond."""
    yt = H_CABLE_JEU - Y_TRACTEUR
    zr = Z_RENVOI + R_RENVOI + 0.02                 # colonne montante
    sens = {}
    for sx in (-1.0, 1.0):
        x = sx * a
        s = entre if sx == x_ref else -entre
        sens[sx] = s
        m.poulie([x, yt + R_RENVOI + 0.02, Z_RENVOI], [1, 0, 0], R_RENVOI, [x, yt, Z_RENVOI], [0, 0, s], "acier_gris", l=0.16, style="trous")
        for d in (-0.17, 0.17):
            m.boite([x + d, yt + R_RENVOI - 0.1, Z_RENVOI], [0.10, Y_SALLE - 0.4 - yt - R_RENVOI, 0.18], "acier_sombre")
        m.barre([x - 0.2, yt + R_RENVOI + 0.02, Z_RENVOI], [x + 0.2, yt + R_RENVOI + 0.02, Z_RENVOI], 0.07, "acier_sombre")
        cd = [x, yr - R_DEV, zr + R_DEV]
        m.poulie(cd, [1, 0, 0], R_DEV, [x, yr, zr + R_DEV], [0, 0, s], "acier_gris", l=0.2)
        for d in (-0.22, 0.22):
            m.barre([x + d, Y_SALLE, cd[2] - 0.7], [x + d, cd[1], cd[2]], 0.06, "acier_sombre")
            m.barre([x + d, Y_SALLE, cd[2] + 0.7], [x + d, cd[1], cd[2]], 0.06, "acier_sombre")
        m.barre([x - 0.3, cd[1], cd[2]], [x + 0.3, cd[1], cd[2]], 0.07, "acier_sombre")
    return sens


Z0 = Z_RENVOI + R_RENVOI + 0.02 + R_DEV             # départ des brins horizontaux, à l'aplomb des poulies de déviation


def treuil(m: M, cp: list, R: float, yr: float, sg: float, service: bool) -> None:
    """Motoréducteur d'une poulie motrice du tronçon 2 : réducteur à renvoi d'angle sous la poulie, arbre rapide vers
    l'avant (le fond est pris par les colonnes du tronçon 1), frein, moteur. `service` : il entraîne (arbres liés à la ligne) ; sinon débrayé du réducteur — la poulie est
    menée par le câble, le reste est à l'arrêt."""
    hb = yr - Y_SALLE - 0.85
    m.boite([cp[0], Y_SALLE, cp[2]], [1.5, hb, 1.5], "orange_reducteur", solide=True)
    ya, z0 = Y_SALLE + 0.62, cp[2] - 0.75

    def arbre(c, axe, r, lg, k, style="arbre"):
        if service:
            m.a(f="poulie", c=c, axe=axe, r=r, l=round(lg, 3), style=style, m="acier_gris", ligne=m.ligne, cote=m.cote,
                r_cable=R, rapport=sg * k)
        elif axe[1]:
            m.cyl([c[0], c[1] - lg / 2, c[2]], r, lg, "acier_gris")
        else:
            m.barre([c[0], c[1], c[2] - lg / 2], [c[0], c[1], c[2] + lg / 2], r, "acier_gris")
    arbre([cp[0], Y_SALLE + hb + 0.3, cp[2]], [0, 1, 0], 0.2, 0.6, 1.0)
    arbre([cp[0], ya, z0 - 0.45], [0, 0, 1], 0.09, 0.9, RAPPORT)
    arbre([cp[0], ya, z0 - 1.0], [0, 0, 1], 0.42, 0.05, RAPPORT, "disque")
    for d in (-0.36, 0.36):
        m.boite([cp[0] + d, Y_SALLE, z0 - 1.0], [0.3, ya - Y_SALLE + 0.25, 0.3], "rose_frein")
    arbre([cp[0], ya, z0 - 1.35], [0, 0, 1], 0.09, 0.5, RAPPORT)
    m.boite([cp[0], Y_SALLE, z0 - 2.6], [1.2, 1.15, 2.0], "bleu_moteur", solide=True)
    m.boite([cp[0], Y_SALLE + 1.15, z0 - 2.6], [0.7, 0.3, 0.9], "acier_sombre")


def troncon2() -> M:
    """Départ du tronçon 2 (gare AVAL de sa ligne) : x de l'édifice = x de la ligne ; le brin de référence (x < 0) SORT
    de la gare quand il va vers l'amont. Trajet du câble : brin gauche, poulie motrice 1 (par le fond), contre-poulie
    (par l'avant, en sens inverse), poulie motrice 2 (par le fond), brin droit."""
    m = M(T2, -1)
    a, R, zc, dc, yr = 10.0 - DX_CHARIOT, 2.0, 34.0, 4.5, Y_ROUES2
    sens = montee(m, a, yr, -1.0, -1.0)
    g = sens[-1.0]                                   # sens en z du brin gauche
    cc = [0.0, yr, zc - dc]
    # tangente intérieure poulie motrice → contre-poulie (symétrique de l'autre côté)
    L = math.hypot(a - R, dc)
    t = math.atan2(-dc, a - R) + math.acos(2 * R / L)        # normale commune u, du centre de la motrice gauche
    u = (math.cos(t), math.sin(t))
    for sx in (-1.0, 1.0):
        x = sx * a
        cp = [sx * (a - R), yr, zc]
        m.barre([x, yr, Z0], [x, yr, zc], 0.02, "cable_machine")
        sg = m.poulie(cp, [0, 1, 0], R, [x, yr, zc], [0, 0, sens[sx]], "rouge_poulie_m", l=0.26)
        treuil(m, cp, R, yr, sg, sx < 0)
        m.barre([cp[0] - sx * R * u[0], yr, zc + R * u[1]], [sx * R * u[0], yr, cc[2] - R * u[1]], 0.02, "cable_machine")
    # contre-poulie folle sur son chariot fixe : portique, glissières, vérin de reprise (bloqué), couronne et moteur
    # hydraulique de secours à l'arrêt
    m.poulie(cc, [0, 1, 0], R, [0.0, yr, cc[2] - R], [g, 0, 0], "rouge_poulie_m", l=0.26)
    for dx in (-1.4, 1.4):
        for dz in (-1.4, 1.4):
            m.barre([dx, Y_SALLE, cc[2] + dz], [dx, yr - 0.6, cc[2] + dz], 0.09, "acier_sombre")
        m.boite([dx, yr - 0.75, cc[2]], [0.25, 0.25, 4.6], "acier_sombre")
    m.boite([0.0, yr - 0.62, cc[2]], [3.0, 0.2, 2.2], "acier_gris")
    m.cyl([0.0, yr - 0.45, cc[2]], 0.3, 0.4, "acier_gris")
    m.barre([0.0, yr - 0.5, cc[2] - 1.1], [0.0, yr - 0.5, cc[2] - 2.2], 0.08, "acier_gris")
    m.boite([0.0, yr - 0.75, cc[2] - 2.3], [3.05, 0.5, 0.25], "acier_sombre")
    m.boite([R + 0.45, yr - 0.5, cc[2]], [0.5, 0.5, 0.5], "acier_gris")
    m.cyl([R + 0.2, yr - 0.2, cc[2]], 0.14, 0.14, "acier_sombre")
    # moteur thermique de secours et pompe hydraulique, communs aux deux tronçons
    m.boite([10.8, Y_SALLE, 27.5], [1.1, 1.3, 2.4], "jaune_secours", solide=True)
    m.boite([10.8, Y_SALLE, 25.6], [0.8, 0.8, 0.9], "jaune_secours", solide=True)
    m.barre([10.8, Y_SALLE + 0.5, 25.2], [R + 0.7, yr - 0.3, cc[2]], 0.04, "acier_sombre")
    # porteurs scellés : chaque porteur s'écarte du tracteur derrière le quai, passe sur un sabot et entre dans son
    # massif (fosse scellée, dalle pleine)
    sabots(m, a, False, lambda z: 11.6)
    R_S, Z_S = 1.2, 19.3
    for sx in (-1.0, 1.0):
        x = sx * (a - ECART)
        arc = [(H_CABLE_JEU - R_S + R_S * math.cos(k * math.pi / 12), Z_S - R_S + R_S * math.sin(k * math.pi / 12)) for k in range(7)]
        for (y0, z0), (y1, z1) in zip(arc, arc[1:]):
            m.barre([x, y0, z0], [x, y1, z1], 0.025, "cable_machine")
            m.barre([x, y0 - 0.13, z0 - 0.05], [x, y1 - 0.13, z1 - 0.05], 0.1, "rose_frein")
        m.barre([x, H_CABLE_JEU - R_S, Z_S], [x, 0.3, Z_S], 0.025, "cable_machine")
        m.boite([x, 0.0, Z_S - 0.8], [0.7, H_CABLE_JEU - R_S - 0.1, 0.9], "beton", solide=True)
        m.boite([x, 0.0, Z_S], [2.0, 0.35, 2.0], "beton", solide=True)
    return m


def tangente(P, d_de, C, R, sx):
    """Angle α dont il faut dévier (vers le centre) un brin pour qu'il arrive tangent au cercle (C, R), par dichotomie ;
    d_de(α) rend (point de sortie de l'arc de galets, direction)."""
    lo, hi = 0.0, 1.2
    for _ in range(60):
        al = (lo + hi) / 2
        p, d = d_de(al)
        n = (-d[1], d[0])
        if ((C[0] - p[0]) * n[0] + (C[1] - p[1]) * n[1]) * sx > R:
            lo = al
        else:
            hi = al
    return (lo + hi) / 2


def troncon1() -> M:
    """Arrivée du tronçon 1 (gare AMONT de sa ligne) : x de l'édifice = −x de la ligne ; le brin de référence (x de
    l'édifice < 0, x de la ligne > 0) ENTRE dans la gare quand il va vers l'amont."""
    m = M(T1, 1)
    a, R, zc, yr = 4.0 - DX_CHARIOT, 1.6, 36.0, Y_ROUES1
    xc = 0.8                                         # poulie désaxée : 8 galets d'un côté, 4 de l'autre
    sens = montee(m, a, yr, 1.0, -1.0)
    RHO, ZG, RG = 3.0, 28.5, 0.14
    sg = 0.0
    for sx, n in ((-1.0, 8), (1.0, 4)):
        x, s = sx * a, sens[sx]
        o = (x - sx * RHO, ZG)

        def d_de(al, o=o, sx=sx):
            return ((o[0] + sx * RHO * math.cos(al), o[1] + RHO * math.sin(al)), (-sx * math.sin(al), math.cos(al)))
        al = tangente(None, d_de, (xc, zc), R, sx)
        m.barre([x, yr, Z0], [x, yr, ZG], 0.02, "cable_machine")
        prec = None
        for k in range(n):
            f = al * (k + 0.5) / n
            p, d = d_de(f)
            cg = [o[0] + sx * (RHO - RG - 0.02) * math.cos(f), yr, o[1] + (RHO - RG - 0.02) * math.sin(f)]
            m.poulie(cg, [0, 1, 0], RG, [p[0], yr, p[1]], [d[0] * s, 0, d[1] * s], "acier_gris", style="disque", l=0.12)
            m.barre([cg[0], Y_SALLE, cg[2]], [cg[0], yr - 0.08, cg[2]], 0.04, "acier_sombre")
            if prec:
                m.barre([prec[0], yr - 0.2, prec[2]], [cg[0], yr - 0.2, cg[2]], 0.05, "acier_sombre")
            prec = cg
        pas = [d_de(al * k / 6)[0] for k in range(7)]
        for p0, p1 in zip(pas, pas[1:]):
            m.barre([p0[0], yr, p0[1]], [p1[0], yr, p1[1]], 0.02, "cable_machine")
        p, d = d_de(al)
        lg = (xc - p[0]) * d[0] + (zc - p[1]) * d[1]
        tg = [p[0] + lg * d[0], yr, p[1] + lg * d[1]]
        m.barre([p[0], yr, p[1]], tg, 0.02, "cable_machine")
        if sx < 0:
            sg = m.poulie([xc, yr, zc], [0, 1, 0], R, tg, [d[0] * s, 0, d[1] * s], "vert_poulie_m", l=0.26)
    # réducteur épicycloïdal renversé sous la poulie, cardan à travers le plancher, moteur pendu dessous (dans la halle)
    m.cyl([xc, Y_SALLE, zc], 0.75, yr - Y_SALLE - 0.45, "orange_reducteur")
    m.a(f="poulie", c=[xc, yr - 0.3, zc], axe=[0, 1, 0], r=0.22, l=0.3, style="arbre", m="acier_gris", ligne=m.ligne,
        cote=m.cote, r_cable=R, rapport=sg)
    m.a(f="poulie", c=[xc, Y_SALLE - 0.9, zc], axe=[0, 1, 0], r=0.09, l=0.8, style="arbre", m="acier_gris", ligne=m.ligne,
        cote=m.cote, r_cable=R, rapport=sg * RAPPORT)
    m.cyl([xc, Y_SALLE - 3.5, zc], 0.55, 2.2, "bleu_moteur")
    m.boite([xc, Y_SALLE - 3.7, zc], [1.5, 0.2, 1.5], "acier_sombre")
    for dx in (-0.68, 0.68):
        for dz in (-0.68, 0.68):
            m.barre([xc + dx, Y_SALLE - 3.6, zc + dz], [xc + dx, Y_SALLE - 0.5, zc + dz], 0.05, "acier_sombre")
    # quatre freins sur la piste de la poulie (côté libre du câble), couronne et moteur hydraulique de secours à l'arrêt
    for ang in (-145.0, -112.0, -68.0, -35.0):
        t = math.radians(ang)
        m.boite([xc + (R + 0.12) * math.cos(t), Y_SALLE, zc + (R + 0.12) * math.sin(t)], [0.4, yr - Y_SALLE + 0.3, 0.4],
                "rose_frein", cap=round(-ang, 1))
    m.boite([xc, Y_SALLE, zc - R - 0.5], [0.5, yr - Y_SALLE - 0.25, 0.5], "acier_gris")
    m.cyl([xc, yr - 0.25, zc - R - 0.2], 0.14, 0.14, "acier_sombre")
    m.barre([xc, Y_SALLE + 0.3, zc - R - 0.75], [xc - 2.5, Y_SALLE + 0.05, zc - R - 3.0], 0.04, "jaune_secours")
    # porteurs à contrepoids : câble de tension (et ses deux câbles de sécurité) depuis le culot du porteur, massif
    # courbe au bord de la fosse, contrepoids qui MONTE quand la cabine creuse le porteur (gain 1 : pas de mouflage)
    R_S = 1.6
    sabots(m, a, True, lambda z: 14.0 if z < 13.0 else 12.1)
    for sx in (-1, 1):
        x, zp = PUITS[sx][0]
        ya = H_CABLE_JEU - R_S
        m.boite([x, H_CABLE_JEU - 0.16, 21.0], [0.24, 0.24, 0.9], "acier_sombre")
        arc = [(ya + R_S * math.cos(k * math.pi / 12), zp - R_S + R_S * math.sin(k * math.pi / 12)) for k in range(7)]
        for dx, r in ((0.0, 0.03), (-0.14, 0.018), (0.14, 0.018)):
            m.barre([x + dx, H_CABLE_JEU, 21.0], [x + dx, H_CABLE_JEU, zp - R_S], r, "cable_machine")
            for (y0, z0), (y1, z1) in zip(arc, arc[1:]):
                m.barre([x + dx, y0, z0], [x + dx, y1, z1], r, "cable_machine")
            if dx:
                m.barre([x + dx, ya, zp], [x + dx, -PROF_PUITS + 1.5, zp], r, "cable_machine")
        for (y0, z0), (y1, z1) in zip(arc, arc[1:]):
            m.barre([x, y0 - 0.33, z0 - 0.12], [x, y1 - 0.33, z1 - 0.12], 0.3, "beton")
        m.boite([x, 0.0, zp - R_S - 1.5], [1.2, ya + 0.9, 1.7], "beton", solide=True)
        m.boite([x, ya - 0.5, zp - R_S - 0.4], [1.2, 0.9, 1.0], "beton")
        m.a(f="contrepoids", c=[x, -PROF_PUITS + 1.5, zp], r=1.5, h=4.9, m="beton", ligne=T1, brin="porteur",
            cote=-float(sx), gain=1.0, course=[0.0, 17.0], haut=ya)
    return m


def main() -> None:
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    d.setdefault("matieres", {}).update(MAT)
    ed = {e["cle"]: e for e in d["edifices"]}
    for cle, m in (("gare_plan_aiguille_t2", troncon2()), ("gare_plan_aiguille_t1", troncon1())):
        ed[cle]["pieces"] = [q for q in ed[cle]["pieces"] if not q.get("machinerie")] + list(m)
        print("%-24s %3d pièces dont %d de machinerie (%d poulies ou arbres, %d contrepoids)" % (
            cle, len(ed[cle]["pieces"]), len(m), sum(q["f"] == "poulie" for q in m), sum(q["f"] == "contrepoids" for q in m)))
    # le tracteur monte derrière le quai jusqu'au centre de sa poulie de déviation (réglages de ligne, porte.gd)
    d["cables"][T2]["renvoi_tracteur_aval"] = round(Y_ROUES2 - R_DEV, 2)
    d["cables"][T1]["renvoi_tracteur_amont"] = round(Y_ROUES1 - R_DEV, 2)
    # physique : motrice du tronçon 2 à l'aval (ici), retour fixe au sommet ; porteurs du tronçon 1 de 51 mm
    d["cables"][T2]["motrice_amont"] = False
    d["cables"][T1]["diametre_porteur"] = 51.0
    # tracé des câbles derrière les quais ; sans lui le moteur leur donnait le renvoi d'une autre gare
    d["cables"][T1]["fond_porteur_amont"], d["cables"][T1]["fond_tracteur_amont"] = fonds(Y_ROUES1, True, 20.8)
    d["cables"][T2]["fond_porteur_aval"], d["cables"][T2]["fond_tracteur_aval"] = fonds(Y_ROUES2, False, 18.1)
    # guides d'entrée : panneaux de tôle cintrés à l'arrivée du tronçon 1 (photo), tubes au départ du tronçon 2 (ESTIMÉ)
    d["cables"][T1].update(guide_amont="tole", guide_amont_cotes=[0.3, 3.4, 1.0, 2.5, 3.0], guide_matiere="galva")
    d["cables"][T2].update(guide_aval="tubes", guide_aval_cotes=[0.0, 3.4, 0.9, 1.9, 2.4])
    # ordre des édifices : celui d'avant (la ligne de service après les deux gares)
    cles = [e["cle"] for e in d["edifices"]]
    if cles.index("gare_plan_service") < cles.index("gare_plan_aiguille_t1"):
        d["edifices"] = [e for e in d["edifices"] if e["cle"] != "gare_plan_service"] + [ed["gare_plan_service"]]
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
