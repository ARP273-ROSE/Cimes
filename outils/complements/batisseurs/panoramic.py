"""Appui suspendu des Flambeaux et déviation du Gros Rognon (télécabine Panoramic Mont-Blanc).

L'appui suspendu : deux châssis d'acier rouillé, un par voie, portés par trois câbles tendus entre le Grand et le Petit
Flambeau, au-dessus du glacier du Géant. Les deux rochers ne sont pas à la même hauteur : l'appui est penché, la voie est
(côté Petit Flambeau) passe plus bas que la voie ouest.

Cotes du plan « Disposition de l'appui suspendu des Flambeaux » (reportage 2451 de remontees-mecaniques.net) :
- ancrages : Grand Flambeau 3557 m, Petit Flambeau 3421 m ; portée 282,8 m, corde 313,6 m ; trois câbles Ø 36 à 1,3 m ;
- 3489 m est l'altitude de la CORDE au droit de l'appui, pas celle du câble ; glacier : 3419 et 3416 m sous les voies ;
- voie haute à 137,4 m du Grand Flambeau, voie basse à 136,2 m du Petit : 9,2 m entre elles le long des câbles, qui
  croisent la ligne à 48,27° (41°44' avec sa perpendiculaire) ;
- pente des câbles : 35° à l'ancrage haut, 32° puis 25° de part et d'autre de la voie haute, 25° puis 19° de la voie basse,
  18° à l'ancrage bas ; 6 t par voie.
Calculé d'après le plan : écart des voies 6,9 m d'équerre à la ligne (9,2 · sin 48,27°) et 6,12 m le long d'elle
(9,2 · cos 48,27°) ; câbles de suspension à 3467,7 m (voie ouest) et 3463,4 m (voie est), 4,3 m d'écart (9,2 · tan 25°).
Position : nœud OSM de l'appui. Rocher des deux ancrages : MNT du LiDAR HD de l'IGN (licence ouverte), un point tous les
1,5 m (donnees/flambeaux_mnt.f32) ; il porte bien 3557 et 3421 m aux points du plan.
Photos et vidéos (référence seulement) : châssis, colonne et sabots courbes à dix galets rouges, garde grise, échelle entre
les deux châssis. Aucun câble de retenue vers le glacier n'y paraît (les deux câbles verticaux des vidéos sont ceux de la
ligne, vus de la cabine).
ESTIMÉS : porteur 2,6 m sous les câbles de suspension, section des pièces, longueur (6 m) et courbure des sabots, forme des
ancrages ; câbles de suspension dessinés à 5 cm pour rester visibles.

Usage : python3 outils/complements/batisseurs/panoramic.py [RELEVE] (puis outils/completer_station.py) ; RELEVE (relief
à 25 m, pour raccorder le rocher du Gros Rognon) : target/releves/vallee-de-chamonix par défaut.
"""
import array
import json
import math
import sys
from pathlib import Path

from montenvers import COMPLEMENT, Pieces

LIGNE = "tph12_panoramic_mont_blanc"
AVAL = (45.8460038, 6.9316539)       # Pointe Helbronner
AMONT = (45.8787696, 6.8879441)      # Aiguille du Midi
D_APPUI = 447.47                     # m de la gare aval (pylône 0 de la ligne)
Y_CABLE = 3462.8                     # altitude de l'appui donnée au moteur (moyenne des deux voies, tracteur à 1,75 m dessus)
DENIVELE = 4.32                      # m, voie ouest au-dessus de la voie est (4,3 sur le sabot, qui arrondit l'angle)
L_VOIE, DD_VOIE, L_SABOT = 6.9, 6.12, 6.0
TENSION = 380000.0                   # N par voie, porteur et tracteur réunis (ESTIMÉ) : à la tension par défaut (340 kN), l'appui
#                                      à sa vraie hauteur mettait les cabines au ras du glacier 390 m après lui
Y_GRAND, Y_PETIT = 3557.0, 3421.0    # ancrages du Grand et du Petit Flambeau (plan)
VOIE = 8.0                           # écart des voies au Gros Rognon et aux gares
MATIERES = {"rouille": {"c": [0.45, 0.24, 0.15], "rug": 0.75, "metal": 0.3},
            "acier_sombre": {"c": [0.16, 0.16, 0.17], "rug": 0.5, "metal": 0.5},
            "beton": {"c": [0.62, 0.61, 0.58], "rug": 0.9},
            "acier_gris": {"c": [0.55, 0.56, 0.57], "rug": 0.55, "metal": 0.5}}


def projeter(lat, lon):
    m_lat = 111320.0
    m_lon = 111320.0 * math.cos(math.radians(45.915))
    return (lon - 6.865) * m_lon, -(lat - 45.915) * m_lat


MAT_APPUI = {"rouille_sombre": {"c": [0.20, 0.080, 0.055], "rug": 0.8, "metal": 0.25},
             "rouille_vive": {"c": [0.33, 0.125, 0.07], "rug": 0.8, "metal": 0.2}}
# câble tracteur sur les deux sabots, relevé dans le moteur (cimes/banc_appui_penche.gd, --profil) : abscisse depuis
# l'appui le long de la ligne (m), x, altitude, z du jeu
PROFIL_OUEST = [
    (-4.0, 4878.250, 3464.456, 7343.347), (-3.5, 4877.933, 3464.518, 7342.959), (-3.0, 4877.615, 3464.581, 7342.572), (-2.5, 4877.298, 3464.634, 7342.185),
    (-2.0, 4876.980, 3464.665, 7341.797), (-1.5, 4876.663, 3464.676, 7341.410), (-1.0, 4876.345, 3464.665, 7341.022), (-0.5, 4876.028, 3464.634, 7340.635),
    (0.0, 4875.710, 3464.581, 7340.247), (0.5, 4875.392, 3464.508, 7339.860), (1.0, 4875.074, 3464.414, 7339.473), (1.5, 4874.756, 3464.298, 7339.086),
    (2.0, 4874.438, 3464.162, 7338.700), (2.5, 4874.119, 3464.005, 7338.313), (3.0, 4873.800, 3463.826, 7337.927), (3.5, 4873.480, 3463.638, 7337.542),
    (4.0, 4873.161, 3463.449, 7337.156),
]
PROFIL_EST = [
    (-4.0, 4879.420, 3460.184, 7333.911), (-3.5, 4879.101, 3460.241, 7333.526), (-3.0, 4878.781, 3460.298, 7333.141), (-2.5, 4878.461, 3460.344, 7332.755),
    (-2.0, 4878.142, 3460.372, 7332.370), (-1.5, 4877.822, 3460.379, 7331.984), (-1.0, 4877.501, 3460.366, 7331.599), (-0.5, 4877.181, 3460.333, 7331.214),
    (0.0, 4876.861, 3460.281, 7330.830), (0.5, 4876.540, 3460.208, 7330.445), (1.0, 4876.219, 3460.116, 7330.061), (1.5, 4875.898, 3460.004, 7329.677),
    (2.0, 4875.577, 3459.872, 7329.292), (2.5, 4875.256, 3459.720, 7328.908), (3.0, 4874.936, 3459.548, 7328.523), (3.5, 4874.615, 3459.366, 7328.139),
    (4.0, 4874.294, 3459.185, 7327.755),
]
# rochers des ancrages : (x0, z0, nombre de points en x, en z) au pas de 1,5 m dans le repère du jeu
MNT_FL = Path(__file__).resolve().parent.parent / "donnees" / "flambeaux_mnt.f32"
ZONES_FL, PAS_FL = [(4812.0, 7430.0, 68, 68), (4850.0, 7120.0, 52, 88)], 1.5
# ancrages : le point du rocher à l'altitude et à la distance du plan (3557,3 m à 136 m ; 3421,6 m à 135 m), à moins de
# 7 m du droit prolongement de l'axe de l'appui
ANCRES = [(4852.0, 7474.6), (4890.0, 7196.3)]


def appui_suspendu() -> dict:
    p = Pieces()
    haut, bas = (next(q for q in pr if q[0] == 0.0) for pr in (PROFIL_OUEST, PROFIL_EST))
    ox, oz, y0 = round((haut[1] + bas[1]) / 2, 2), round((haut[3] + bas[3]) / 2, 2), 3460.0
    l_ax = math.hypot(bas[1] - haut[1], bas[3] - haut[3])
    v = ((bas[1] - haut[1]) / l_ax, (bas[3] - haut[3]) / l_ax)               # le long des câbles, vers le Petit Flambeau
    n_ = math.hypot(PROFIL_OUEST[-1][1] - PROFIL_OUEST[0][1], PROFIL_OUEST[-1][3] - PROFIL_OUEST[0][3])
    u = ((PROFIL_OUEST[-1][1] - PROFIL_OUEST[0][1]) / n_, (PROFIL_OUEST[-1][3] - PROFIL_OUEST[0][3]) / n_)   # la ligne
    w = (-u[1], u[0])                                                        # d'équerre à la ligne, vers l'est
    cap_u = math.degrees(math.atan2(u[1], u[0]))

    def arr(q):
        return [round(q[0] - ox, 3), round(q[1] - y0, 3), round(q[2] - oz, 3)]

    def barre(a, b, r, m, cotes=None):
        p.append(dict(f="barre", c=arr(a), b=arr(b), r=r, m=m, **({"cotes": cotes} if cotes else {})))

    def poutre(a, b, larg, h, m):
        """Poutre à section rectangulaire de a à b (milieu du dessus), de pente quelconque."""
        lg = math.hypot(b[0] - a[0], b[2] - a[2])
        tx, tz = -(b[2] - a[2]) / lg * larg / 2, (b[0] - a[0]) / lg * larg / 2
        bas_ = min(a[1], b[1]) - h
        pts = [[round(q[0] + s * tx - ox, 3), round(q[2] + s * tz - oz, 3), round(q[1] - bas_, 3), round(q[1] - h - bas_, 3)]
               for q, s in ((a, 1), (b, 1), (b, -1), (a, -1))]
        p.append(dict(f="prisme", c=[0.0, round(bas_ - y0, 3), 0.0], pts=pts, m=m, solide=False))

    def caisson(q, t, m, cap=cap_u):
        """Boîte t (long, haut, large) dont q est le milieu du dessous."""
        p.append(dict(f="boite", c=arr(q), t=[round(k, 3) for k in t], m=m, cap=round(cap, 2), solide=False))

    # câbles de suspension : hauteurs (calculées d'après le plan) aux bouts des châssis, comptées le long de l'axe depuis
    # chaque voie ; écart des trois câbles compté le long de la ligne (1,3 m d'équerre à eux)
    chassis = [(haut, -1.17, 3468.33, 2.40, 3466.40, 1.0), (bas, -2.88, 3464.56, 1.14, 3462.94, -1.0)]
    e_c = 1.3 / abs(u[0] * v[1] - u[1] * v[0])

    def pt(o, s, e, y):
        return (o[1] + v[0] * s + u[0] * e, y, o[3] + v[1] * s + u[1] * e)
    for e in (-e_c, 0.0, e_c):
        a, b = pt(haut, -1.17, e, 3468.33), pt(bas, 1.14, e, 3462.94)
        for dep, an, y1, fl in ((a, ANCRES[0], Y_GRAND, 1.3), (b, ANCRES[1], Y_PETIT, 0.6)):
            fin = (an[0] + u[0] * e, y1, an[1] + u[1] * e)
            prec = dep
            for k in range(1, 13):
                f = k / 12.0
                q = tuple(dep[i] + (fin[i] - dep[i]) * f - (4 * fl * f * (1 - f) if i == 1 else 0.0) for i in range(3))
                barre(prec, q, 0.025, "acier_sombre", 8)
                prec = q
        barre(pt(haut, 2.40, e, 3466.40), pt(bas, -2.88, e, 3464.56), 0.025, "acier_sombre", 8)

    for o, sa, ya, sb, yb, dedans in chassis:
        # châssis : deux traverses parallèles à la ligne, trois longerons sous les câbles, croix, mordaches
        pente = (yb - ya) / (sb - sa)

        def yl(s):
            return ya + pente * (s - sa)
        for s in (sa, sb):
            poutre(pt(o, s, -e_c - 0.18, yl(s) - 0.04), pt(o, s, e_c + 0.18, yl(s) - 0.04), 0.30, 0.34, "rouille_sombre")
        for e in (-e_c, 0.0, e_c):
            poutre(pt(o, sa, e, yl(sa) - 0.05), pt(o, sb, e, yl(sb) - 0.05), 0.24, 0.28, "rouille_sombre")
            for s in (sa, sb):
                caisson(pt(o, s, e, yl(s) - 0.06), (0.16, 0.16, 0.34), "acier_sombre", math.degrees(math.atan2(v[1], v[0])) + 90.0)
        for c in (-1.0, 1.0):
            barre(pt(o, sa, c * e_c, yl(sa) - 0.25), pt(o, sb, 0.0, yl(sb) - 0.25), 0.06, "rouille_sombre")
        # colonne pendue du côté intérieur du sabot, sous un caisson horizontal ; pied à 0,6 m sous le tracteur
        cx = (o[1] + w[0] * dedans * 0.80, o[3] + w[1] * dedans * 0.80)
        s_col = ((cx[0] - o[1]) * w[0] + (cx[1] - o[3]) * w[1]) / (v[0] * w[0] + v[1] * w[1])
        e_col = (cx[0] - o[1] - v[0] * s_col) * u[0] + (cx[1] - o[3] - v[1] * s_col) * u[1]
        y_pied, y_tete = o[2] - 0.60, yl(s_col) - 0.30
        poutre(pt(o, s_col, -e_c, y_tete), pt(o, s_col, e_c, y_tete), 0.50, 0.42, "rouille_vive")
        caisson((cx[0], y_pied, cx[1]), (0.90, y_tete - 0.40 - y_pied, 0.52), "rouille_vive")
        for f in (0.30, 0.62):                                               # ceintures de la colonne
            caisson((cx[0], y_pied + (y_tete - y_pied) * f, cx[1]), (0.98, 0.10, 0.60), "rouille_sombre")
        caisson((cx[0], y_pied - 0.03, cx[1]), (1.02, 0.06, 0.62), "rouille_sombre")
        # contrefiches : de la traverse intérieure au pied de la colonne, reliées par deux entretoises et une croix
        s_i = sb if dedans > 0 else sa
        pied = [pt(o, s_col + dedans * 0.28, e_col + c * 0.40, y_pied + 0.25) for c in (-1.0, 1.0)]
        tete = [pt(o, s_i, c * (e_c - 0.10), yl(s_i) - 0.30) for c in (-1.0, 1.0)]

        def mi(k, f):
            return tuple(tete[k][i] + (pied[k][i] - tete[k][i]) * f for i in range(3))
        for k in (0, 1):
            poutre(tete[k], pied[k], 0.16, 0.20, "rouille_sombre")
        for f in (0.36, 0.72):
            barre(mi(0, f), mi(1, f), 0.06, "rouille_sombre")
        barre(mi(0, 0.02), mi(1, 0.36), 0.045, "rouille_sombre")
        barre(mi(1, 0.02), mi(0, 0.36), 0.045, "rouille_sombre")
        # échelle de service blanche, contre la colonne
        for c in (-0.16, 0.16):
            q = (cx[0] + u[0] * (0.62) + w[0] * c, cx[1] + u[1] * (0.62) + w[1] * c)
            barre((q[0], y_pied + 0.3, q[1]), (q[0], y_tete - 0.5, q[1]), 0.025, "acier_gris")
        for k in range(int((y_tete - y_pied - 0.9) / 0.3) + 1):
            a, b = ((cx[0] + u[0] * 0.62 + w[0] * c, y_pied + 0.4 + 0.3 * k, cx[1] + u[1] * 0.62 + w[1] * c) for c in (-0.16, 0.16))
            barre(a, b, 0.018, "acier_gris")

        # sabot : la courbe du câble ; flanc du côté intérieur, rail sous le porteur, dix galets sous le tracteur, garde
        prof = [q for q in (PROFIL_OUEST if o is haut else PROFIL_EST) if abs(q[0]) <= L_SABOT / 2]

        def lame(x0, x1, dy0, dy1, m, de=0):
            for a, b in zip(prof[de:len(prof) - de], prof[de + 1:len(prof) - de]):
                bas_ = min(a[2], b[2]) + dy0
                pts = [[round(q[1] - w[0] * dedans * x - ox, 3), round(q[3] - w[1] * dedans * x - oz, 3),
                        round(q[2] + dy1 - bas_, 3), round(q[2] + dy0 - bas_, 3)]
                       for q, x in ((a, x0), (b, x0), (b, x1), (a, x1))]
                p.append(dict(f="prisme", c=[0.0, round(bas_ - y0, 3), 0.0], pts=pts, m=m, solide=False))
        # (x compté vers l'extérieur ; le bras des cabines passe dehors, de 0,07 m au droit du câble à 0,57 m plus bas)
        lame(-0.26, -0.18, -0.46, 0.44, "rouille_sombre")
        lame(-0.18, 0.05, 0.36, 0.44, "rouille_sombre")
        lame(-0.05, 0.05, 0.44, DY_PORTEUR - 0.028, "acier_sombre")
        lame(-0.18, 0.13, -0.46, -0.42, "acier_gris")
        lame(0.10, 0.13, -0.42, -0.34, "acier_gris")

        def sur(d):
            for a, b in zip(prof, prof[1:]):
                if d <= b[0]:
                    f = (d - a[0]) / (b[0] - a[0])
                    q = [a[i] + (b[i] - a[i]) * f for i in range(4)]
                    return q, (b[2] - a[2]) / math.hypot(b[1] - a[1], b[3] - a[3])
            raise ValueError(d)
        for k in range(10):
            q, pq = sur((k - 4.5) * 0.58)
            c_ = math.hypot(1.0, pq)
            h = 0.025 + 0.15 + 0.002
            g = (q[1] + u[0] * pq / c_ * h, q[2] - h / c_, q[3] + u[1] * pq / c_ * h)

            def de_cote(x):
                return (g[0] - w[0] * dedans * x, g[1], g[2] - w[1] * dedans * x)
            barre(de_cote(-0.08), de_cote(0.05), 0.15, "galets_rouges", 20)
            barre(de_cote(-0.19), de_cote(-0.08), 0.035, "acier_sombre")
        # cornes de la garde, aux deux bouts, vers le bas
        for i, s in ((0, -1.0), (-1, 1.0)):
            q = prof[i]
            b0 = (q[1] - w[0] * dedans * 0.115, q[2] - 0.40, q[3] - w[1] * dedans * 0.115)
            barre(b0, (b0[0] + u[0] * s * 0.45, b0[1] - 0.28 - s * 0.10, b0[2] + u[1] * s * 0.45), 0.03, "acier_gris", 8)
        # attaches du sabot : trois consoles sur la colonne, deux bras vers les bouts
        for e in (-0.32, 0.0, 0.32):
            q, _ = sur(e)
            m_ = [(q[1] + w[0] * dedans * x, q[2] - 0.02, q[3] + w[1] * dedans * x) for x in (0.22, 0.60)]
            poutre(m_[0], m_[1], 0.14, 0.30, "rouille_vive")
        for e in (-2.2, 2.2):
            q, _ = sur(e)
            a = (q[1] + w[0] * dedans * 0.24, q[2] + 0.10, q[3] + w[1] * dedans * 0.24)
            f = math.copysign(0.42, e)
            barre(a, (cx[0] + u[0] * f, o[2] + 0.95, cx[1] + u[1] * f), 0.06, "rouille_sombre")

    # échelle entre les deux châssis, 0,9 m sous les câbles
    a, b = pt(haut, 2.40, 0.0, 3465.50), pt(bas, -2.88, 0.0, 3463.66)
    for c in (-0.17, 0.17):
        barre((a[0] + u[0] * c, a[1], a[2] + u[1] * c), (b[0] + u[0] * c, b[1], b[2] + u[1] * c), 0.03, "acier_sombre")
    for k in range(1, 12):
        q = [a[i] + (b[i] - a[i]) * k / 12.0 for i in range(3)]
        barre((q[0] - u[0] * 0.17, q[1], q[2] - u[1] * 0.17), (q[0] + u[0] * 0.17, q[1], q[2] + u[1] * 0.17), 0.018, "acier_sombre")

    # rochers des ancrages et massifs d'ancrage (acier rouillé sur une semelle de béton, ESTIMÉS)
    brut = array.array("f")
    brut.frombytes(MNT_FL.read_bytes())
    rang = 0
    for (x0, z0, nx, nz), an, y in zip(ZONES_FL, ANCRES, (Y_GRAND, Y_PETIT)):
        g = brut[rang:rang + nx * nz]
        rang += nx * nz
        base = math.floor(min(g)) - 5.0
        p.append(dict(f="relief", c=[round(x0 + (nx - 1) * PAS_FL / 2 - ox, 2), round(base - y0, 2),
                                          round(z0 + (nz - 1) * PAS_FL / 2 - oz, 2)], pas=PAS_FL,
                      n=[nx, nz], h=[round(k - base, 1) for k in g], m="roche", m_plat="neige", m_variante="roche_grise",
                      fondu=14.0, percer=[round(k, 2) for k in (x0 - ox, x0 + (nx - 1) * PAS_FL - ox, z0 - oz, z0 + (nz - 1) * PAS_FL - oz)],
                      solide=True))
        cap_v = math.degrees(math.atan2(v[1], v[0]))
        for e in (-e_c, 0.0, e_c):
            q = (an[0] + u[0] * e, y, an[1] + u[1] * e)
            i, j = int((q[0] - x0) / PAS_FL), int((q[2] - z0) / PAS_FL)
            sol = min(g[j * nx + i], g[j * nx + i + 1], g[(j + 1) * nx + i], g[(j + 1) * nx + i + 1])
            pied_ = min(sol - 0.8, y - 1.2)
            caisson((q[0], pied_, q[2]), (1.6, y - 0.55 - pied_, 1.0), "beton", cap_v)
            caisson((q[0], y - 0.55, q[2]), (0.9, 0.85, 0.5), "rouille_sombre", cap_v)
    return dict(cle="appui_suspendu_flambeaux", nom="Pylône suspendu des Flambeaux", x=ox, z=oz, y=y0, cap=0.0, pieces=p)


# --- Gros Rognon : déviation du Panoramic sur l'arête rocheuse (coude de 8,9° de la ligne dans le jeu) ---------------
# Sources :
# - ligne : nœud OSM du pylône de déviation (complément `axe_pylones`), P2 du relevé à 3 289,68 m de la gare aval ;
# - bâtiment technique : BD TOPO de l'IGN (licence ouverte), BATIMENT0000000067599271 : emprise, sol à 3 528 m, hauteur
#   10 m, altitudes du toit aux sommets de l'emprise (3 533,8 à 3 538 m) ; un autre bâtiment de la BD TOPO, 25 m au
#   sud-ouest de la ligne, reste celui du décor ;
# - rocher : MNT du LiDAR HD de l'IGN (licence ouverte) au mètre, 120 × 120 points autour du nœud
#   (donnees/gros_rognon_mnt.f32, tiré du pack haute définition de la station : `extraire_mnt`). L'arête culmine à
#   3 537 m sous la ligne, 12 à 16 m avant le nœud, côté Helbronner ; le relief du jeu à 25 m l'arrondit vers 3 528 m ;
# - vidéos de la ligne (prises de l'utilisateur, hors dépôt) : petit bâtiment de béton gris à toit plat et garde-corps
#   sur l'arête, charpente d'acier ouverte à côté où passent câbles et cabines.
# - utilisateur : les deux voies entrent dans le bâtiment, écartées, et y tournent (cabines sous le niveau du rocher).
# ESTIMÉS : charpente de déviation (poteaux, sabots des porteurs, galets des tracteurs), niveaux et fenêtres du
# bâtiment, salle des voies au sud de l'emprise relevée (la BD TOPO n'a que la partie nord), hauteur du câble au coude
# (Y_GR_CABLE : la plus haute qui garde les cabines 0,6 m sous le dessous du toit, 3 537,4 m ; aucune cote publiée),
# tranchée des voies dans le rocher (l'arête du MNT, 3 537 m 12 à 16 m avant le nœud, est au niveau du toit : les
# cabines y passent 2,4 m au-dessus du fond creusé ; le relief de la station est caché dessous, pièce `relief` à
# `percer`). Mesures au banc_gabarit_cabines (PROGRESSION, point 4).
GROS_ROGNON = (45.868727, 6.904406)
FLAMBEAUX = (45.849104, 6.927962)    # nœud OSM de l'appui suspendu (premier point de `axe_pylones`)
D_GR = 3289.68                       # P2 du relevé (m de la gare aval)
Y_GR_CABLE = 3536.0                  # tête du P2 abaissée : cabines dans le bâtiment, sous son toit (ESTIMÉ)
# salle des voies (ESTIMÉE : les deux voies entrent dans le bâtiment et y tournent, d'après l'utilisateur ; la BD TOPO
# n'en donne que la partie nord, de x -13,6 à -5) : de x SALLE_X0 à SALLE_X1, z SALLE_Z0 à SALLE_Z1, toit au plus haut
# du toit relevé (3 537,8 m), dessous du toit à SALLE_TOIT - 0,4 ; pignons percés d'un portail par voie
SALLE_X0, SALLE_X1, SALLE_Z0, SALLE_Z1, SALLE_TOIT = -13.6, 4.5, -7.3, 6.2, 3537.8
GARDE_TRANCHEE = 2.4                 # m sous la caisse la plus basse, au fond de la tranchée (garde d'avant : 2,35 m)
PERCE = (-32.0, 16.0, -18.0, 22.0)   # relief de la station caché sous le rocher fin (x0, x1, z0, z1 ; hors raccord)
Y_GR_SOL = 3528.0                    # sol du bâtiment (BD TOPO)
# tracteur près du coude, relevé dans le moteur (cimes/banc_appui_penche.gd, --rang=1 --profil=2.0) : abscisse le long de
# la corde depuis P2 (m), altitude (m), voie montée ; la descente est à moins de 0,3 m près (0,5 m à -44)
PROFIL_GR = [(-44, 3517.34), (-36, 3520.69), (-28, 3524.06), (-20, 3527.45), (-14, 3530.00), (-10, 3531.71), (-6, 3533.42),
             (-4, 3534.28), (-2, 3535.14), (0, 3535.73), (2, 3535.83), (4, 3535.67), (8, 3535.34), (14, 3534.86), (20, 3534.39)]
# enveloppe d'une cabine au passage (même sonde, 400 s de marche pulsée, balancement compris), autour du tracteur :
# de 4,45 m dessous à 1,05 m dessus, 1,65 m de part et d'autre de la voie
CAB_BAS, CAB_HAUT, CAB_DEMI = 4.45, 1.05, 1.65
DY_PORTEUR = 0.55                    # porteur au-dessus du tracteur (moteur : LigneRemontee.DY_PORTEUR_PULSE)
BATI_GR = [(6.90450609, 45.86868361, 3537.7), (6.90453736, 45.86870597, 3536.3), (6.90451339, 45.86873204, 3536.3),
           (6.90460559, 45.86879467, 3533.8), (6.90466594, 45.86875381, 3534.2), (6.90463596, 45.86873141, 3534.6),
           (6.90464575, 45.86872386, 3534.7), (6.90455857, 45.86865925, 3538.0)]
MNT_GR = Path(__file__).resolve().parent.parent / "donnees" / "gros_rognon_mnt.f32"
MNT_X0, MNT_Z0, MNT_N = 2991.5, 5091.0, 120     # coin nord-ouest dans le repère du jeu, pas de 1 m
MAT_ROCHE = {"roche": {"c": [0.70, 0.57, 0.40], "rug": 0.95}, "roche_grise": {"c": [0.50, 0.48, 0.45], "rug": 0.95},
             "neige": {"c": [0.94, 0.95, 0.98], "rug": 0.9}, "galets_rouges": {"c": [0.55, 0.12, 0.09], "rug": 0.6}}


def extraire_mnt(pack: Path, releve: Path) -> None:
    """Réécrit MNT_GR depuis le MNT au mètre du pack haute définition (_mnt.dat, grille du relevé divisée par 25)."""
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    nx = (int(g["nx"]) - 1) * 25 + 1
    i0, j0 = int(MNT_X0 - g["x0"]), int(MNT_Z0 - g["z0"])
    out = array.array("f")
    with open(pack / "_mnt.dat", "rb") as f:
        for j in range(MNT_N):
            f.seek(((j0 + j) * nx + i0) * 4)
            out.frombytes(f.read(MNT_N * 4))
    MNT_GR.write_bytes(out.tobytes())


def _repere_gr():
    """Repère du coude, celui du moteur : origine au P2 posé par le moteur (abscisse du relevé, décalage latéral calculé
    comme porte.gd), x le long de la corde vers l'Aiguille, z = +X de la ligne (côté de la voie montée)."""
    a, b = projeter(*AVAL), projeter(*AMONT)
    long_ = math.dist(a, b)
    u = ((b[0] - a[0]) / long_, (b[1] - a[1]) / long_)
    lat = (-u[1], u[0])
    la, lo = AVAL
    m_lon = 111320.0 * math.cos(math.radians(la))
    ub = ((AMONT[1] - lo) * m_lon, -(AMONT[0] - la) * 111320.0)
    nb = math.hypot(*ub)
    lat_m = (-ub[1] / nb, ub[0] / nb)

    def x_axe(p):
        w = ((p[1] - lo) * m_lon, -(p[0] - la) * 111320.0)
        return w[0] * lat_m[0] + w[1] * lat_m[1]
    x1, x2 = x_axe(FLAMBEAUX), x_axe(GROS_ROGNON)
    o = (a[0] + u[0] * D_GR + lat[0] * x2, a[1] + u[1] * D_GR + lat[1] * x2)
    pente_av, pente_am = (x2 - x1) / (D_GR - D_APPUI), -x2 / (long_ - D_GR)
    return o, u, lat, pente_av, pente_am


def gros_rognon(releve: Path) -> dict:
    o, u, lat, pente_av, pente_am = _repere_gr()
    cap = math.degrees(math.atan2(u[1], u[0]))

    def monde(x, z):
        return o[0] + u[0] * x + lat[0] * z, o[1] + u[1] * x + lat[1] * z

    def local(w):
        dx, dz = w[0] - o[0], w[1] - o[1]
        return dx * u[0] + dz * u[1], dx * lat[0] + dz * lat[1]

    def zv(s, x):                    # axe de la voie (s = +1 montée, -1 descente)
        return s * VOIE * 0.5 + (pente_av if x < 0.0 else pente_am) * x

    def yc(x):                       # tracteur, altitude
        for (xa, ya), (xb, yb) in zip(PROFIL_GR, PROFIL_GR[1:]):
            if x <= xb:
                return ya + (yb - ya) * min(max((x - xa) / (xb - xa), 0.0), 1.0)
        return PROFIL_GR[-1][1]

    brut = array.array("f")
    brut.frombytes(MNT_GR.read_bytes())

    def mnt(x, z):
        wx, wz = monde(x, z)
        fx, fz = wx - MNT_X0, wz - MNT_Z0
        i, j = min(max(int(fx), 0), MNT_N - 2), min(max(int(fz), 0), MNT_N - 2)
        a_, b_ = fx - i, fz - j
        return ((brut[j * MNT_N + i] * (1 - a_) + brut[j * MNT_N + i + 1] * a_) * (1 - b_)
                + (brut[(j + 1) * MNT_N + i] * (1 - a_) + brut[(j + 1) * MNT_N + i + 1] * a_) * b_)
    g = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    r25 = array.array("f")
    r25.frombytes((releve / "relief.f32").read_bytes())

    def sol25(x, z):                 # relief du jeu à 25 m, celui qu'on voit sans pack haute définition
        wx, wz = monde(x, z)
        fx, fz = (wx - g["x0"]) / g["pas"], (wz - g["z0"]) / g["pas"]
        i, j = int(fx), int(fz)
        a_, b_ = fx - i, fz - j
        n = int(g["nx"])
        return ((r25[j * n + i] * (1 - a_) + r25[j * n + i + 1] * a_) * (1 - b_)
                + (r25[(j + 1) * n + i] * (1 - a_) + r25[(j + 1) * n + i + 1] * a_) * b_)

    p = Pieces()

    def y(alt):
        return alt - Y_GR_SOL

    def barre(c, b_, r, m):
        p.append(dict(f="barre", c=[round(v, 2) for v in c], b=[round(v, 2) for v in b_], r=r, m=m))

    # 1. rocher émergé : MNT au mètre, un point sur 2 m, raccordé au relief du jeu sur les 8 m du bord ; sous le passage
    #    des cabines (voie ± enveloppe + 2 m), jamais plus haut que 0,6 m sous la caisse la plus basse
    # (bâtiment : emprise de la BD TOPO dans ce repère, de x -13,6 à -5,0, z 2,3 à 16,7 ; toit en gradins d'après les
    #  altitudes de ses sommets ; le rocher fin passe sous ses toits, sinon il les perce — vu au banc_modele)
    CORPS = ((-13.5, -8.8, 2.4, 6.2, 3537.8), (-13.2, -5.2, 6.2, 9.6, 3536.3), (-12.6, -5.1, 9.6, 16.5, 3534.4))
    pas, bord = 2.0, 8.0
    xs = [-40.0 + pas * i for i in range(33)]
    zs = [-26.0 + pas * j for j in range(29)]
    hs, rabotes = [], 0
    for z in zs:
        for x in xs:
            h = mnt(x, z)
            d = min(x - xs[0], xs[-1] - x, z - zs[0], zs[-1] - z)
            if d < bord:
                t = d / bord
                h = sol25(x, z) + (h - sol25(x, z)) * t * t * (3 - 2 * t)
            for x0, x1, z0, z1, toit in CORPS:
                if x0 - pas < x < x1 + pas and z0 - pas < z < z1 + pas:
                    h = min(h, toit - 0.6)
            if SALLE_X0 - pas < x < SALLE_X1 + pas and SALLE_Z0 - pas < z < SALLE_Z1 + pas:
                h = min(h, Y_GR_SOL)
            for s in (-1, 1):
                if abs(z - zv(s, x)) < CAB_DEMI + 2.0 and h > yc(x) - CAB_BAS - GARDE_TRANCHEE:
                    h = yc(x) - CAB_BAS - GARDE_TRANCHEE
                    rabotes += 1
            hs.append(h)
    base = math.floor(min(hs)) - 1.0
    # (relief de la station caché dessous hors du raccord : la tranchée des voies passe sous lui, jusqu'à 7 m)
    p.append(dict(f="relief", c=[round((xs[0] + xs[-1]) / 2, 2), y(base), round((zs[0] + zs[-1]) / 2, 2)], pas=pas,
                  n=[len(xs), len(zs)], h=[round(h - base, 1) for h in hs], m="roche", m_plat="neige", m_variante="roche_grise",
                  percer=list(PERCE)))
    # 2. bâtiment technique, pris dans le rocher jusqu'à 2 m sous son sol
    emp = [local(projeter(la_, lo_)) for lo_, la_, _ in BATI_GR]
    assert all(-14.0 < q[0] < -4.5 and 2.0 < q[1] < 17.0 for q in emp), emp
    bas = y(Y_GR_SOL - 2.0)
    for x0, x1, z0, z1, toit in CORPS[1:]:
        p.boite([(x0 + x1) / 2, bas, (z0 + z1) / 2], [x1 - x0, y(toit) - bas, z1 - z0], "beton")
        p.boite([(x0 + x1) / 2, y(toit), (z0 + z1) / 2], [x1 - x0 + 0.3, 0.25, z1 - z0 + 0.3], "beton", solide=False)
    # (le MNT, qui passe sur le bâtiment, ne le laisse dépasser que de 2 à 4 m : un rang de fenêtres côté Aiguille et
    #  côté nord-est, une porte côté Aiguille)
    p.fenetres([-5.1, y(3532.5), 12.4], 0, 3, 2.3, 1.1, 1.0)
    p.fenetres([-8.85, y(3532.5), 16.5], 90, 3, 2.3, 1.1, 1.0)
    p.boite([-5.16, y(3533.8), 7.6], [0.08, 2.1, 1.0], "acier_sombre", solide=False)
    p.garde_droit((-12.6, 16.6), (-5.1, 16.6), y(3534.65))
    p.garde_droit((-5.0, 9.6), (-5.0, 16.6), y(3534.65))
    # salle des voies : toit, longs pans, pignons percés d'un portail par voie (cabine ± 0,5 m, balancement compris)
    ep = 0.3
    fond = min(yc(SALLE_X0) - CAB_BAS - 1.5, Y_GR_SOL - 2.0)
    sx, sz = (SALLE_X0 + SALLE_X1) / 2, (SALLE_Z0 + SALLE_Z1) / 2
    p.boite([sx, y(SALLE_TOIT - 0.4), sz], [SALLE_X1 - SALLE_X0 + 2 * ep, 0.4, SALLE_Z1 - SALLE_Z0 + 2 * ep], "beton")
    p.boite([sx, y(SALLE_TOIT), sz], [SALLE_X1 - SALLE_X0 + 2 * ep + 0.3, 0.25, SALLE_Z1 - SALLE_Z0 + 2 * ep + 0.3], "beton",
            solide=False)
    for zm in (SALLE_Z0 - ep / 2, SALLE_Z1 + ep / 2):
        p.boite([sx, y(fond), zm], [SALLE_X1 - SALLE_X0 + 2 * ep, SALLE_TOIT - 0.4 - fond, ep], "beton")
    for xm in (SALLE_X0 - ep / 2, SALLE_X1 + ep / 2):
        # (cabine longue de 2,5 m sur une voie en pente : bas et haut pris 1,5 m de part et d'autre du pignon)
        portes = sorted((zv(s_, xm) - CAB_DEMI - 0.5, zv(s_, xm) + CAB_DEMI + 0.5,
                         min(yc(xm - 1.5), yc(xm + 1.5)) - CAB_BAS - GARDE_TRANCHEE,
                         max(yc(xm - 1.5), yc(xm + 1.5)) + CAB_HAUT + 0.5) for s_ in (-1, 1))
        za = SALLE_Z0 - ep
        haut = SALLE_TOIT - 0.4
        for z0, z1, y0, y1 in portes + [(SALLE_Z1 + ep, SALLE_Z1 + ep, haut, haut)]:
            if z0 > za:
                p.boite([xm, y(fond), (za + z0) / 2], [ep, haut - fond, z0 - za], "beton")
            if z1 > z0:
                if y0 > fond:
                    p.boite([xm, y(fond), (z0 + z1) / 2], [ep, y0 - fond, z1 - z0], "beton")
                if y1 < haut:
                    p.boite([xm, y(y1), (z0 + z1) / 2], [ep, haut - y1, z1 - z0], "beton")
            za = z1
    # 3. charpente de déviation au coude (P2) : deux portiques en travers des deux voies, poteaux hors du gabarit des
    #    cabines (±2,1 m de chaque voie), traverses au-dessus des chariots ; console côté intérieur de chaque voie (le bras
    #    en C des cabines est à l'extérieur) portant le sabot du porteur et la batterie de galets rouges du tracteur, le
    #    long de la voie coudée. Le moteur ne dessine plus son pylône générique (pylones_batis).
    portiques = (-5.0, 3.5)
    for xp in portiques:
        zs_p = [zv(s, xp) + e for s in (-1, 1) for e in (-2.1, 2.1)]
        for zp in zs_p:                   # (poteaux du sol de la salle au dessous du toit, qui fait traverse)
            barre([xp, y(Y_GR_SOL - 1.0), zp], [xp, y(SALLE_TOIT - 0.4), zp], 0.2, "acier_gris")
        for s in (-1, 1):
            zi = zv(s, xp) - s * 2.1
            for dy, r in ((DY_PORTEUR - 0.13, 0.07), (-0.45, 0.07)):
                barre([xp, y(yc(xp) + dy), zi], [xp, y(yc(xp) + dy), zv(s, xp) - s * 0.15], r, "acier_sombre")
            # (croix de Saint-André dans le plan des poteaux, sous le gabarit des cabines)
            for e in (-2.1, 2.1):
                ze = zv(s, xp) + e
                barre([xp, y(Y_GR_SOL), ze], [xp, y(yc(xp) - CAB_BAS - 0.8), zv(s, xp) - e], 0.1, "acier_gris")
    for s in (-1, 1):
        # sabot du porteur (dessous, du côté intérieur) et poutre des galets, en deux tronçons de part et d'autre du coude
        for dy, dz, r, m in ((DY_PORTEUR - 0.13, -0.02, 0.08, "acier_sombre"), (-0.45, -0.25, 0.08, "acier_sombre")):
            pts = [portiques[0], 0.0, portiques[1]]
            for xa, xb in zip(pts, pts[1:]):
                barre([xa, y(yc(xa) + dy), zv(s, xa) + s * dz], [xb, y(yc(xb) + dy), zv(s, xb) + s * dz], r, m)
        # galets rouges sous le tracteur, un tous les 0,9 m, axe en travers (vidéos : galets rouges des machineries)
        xg = portiques[0] + 0.5
        while xg < portiques[1] - 0.4:
            zg = zv(s, xg) - s * 0.10
            yg = y(yc(xg) - 0.19)
            barre([xg, yg, zg - 0.07], [xg, yg, zg + 0.07], 0.12, "galets_rouges")
            barre([xg, y(yc(xg) - 0.45), zv(s, xg) - s * 0.25], [xg, yg, zg], 0.03, "acier_sombre")
            xg += 0.9
    # bâti générique du décor (BD TOPO) retiré dans l'emprise du bâtiment
    wx = [projeter(la_, lo_)[0] for lo_, la_, _ in BATI_GR]
    wz = [projeter(la_, lo_)[1] for lo_, la_, _ in BATI_GR]
    print("Gros Rognon : rocher %d × %d points (%d rabotés sous les cabines), base %.0f m ; repère (%.2f, %.2f), cap %.2f°"
          % (len(xs), len(zs), rabotes, base, o[0], o[1], cap))
    return dict(cle="gare_gros_rognon", nom="Gros Rognon (déviation du Panoramic)", x=round(o[0], 2), z=round(o[1], 2),
                y=Y_GR_SOL, cap=round(cap, 3), pieces=p,
                remplace=[[round(min(wx) - 1.5, 1), round(min(wz) - 1.5, 1), round(max(wx) + 1.5, 1), round(max(wz) + 1.5, 1)]])


def main() -> None:
    releve = Path(sys.argv[1]) if len(sys.argv) > 1 else COMPLEMENT.parents[2] / "target" / "releves" / "vallee-de-chamonix"
    d = json.loads(COMPLEMENT.read_text(encoding="utf-8"))
    for k, v in list(MATIERES.items()) + list(MAT_APPUI.items()) + list(MAT_ROCHE.items()):
        d.setdefault("matieres", {}).setdefault(k, v)
    for neuf in (appui_suspendu(), gros_rognon(releve)):
        eds = d.setdefault("edifices", [])        # (à la même place : l'ordre de construction ne change pas)
        i = next((k for k, e in enumerate(eds) if e.get("cle") == neuf["cle"]), len(eds))
        eds[i:i + 1] = [neuf]
        print("%-28s %3d pièces" % (neuf["cle"], len(neuf["pieces"])))
    c = d.setdefault("cables", {}).setdefault(LIGNE, {})
    c["pylones_batis"] = [0, 1]               # appui suspendu, charpente du Gros Rognon
    c["alt_cables"] = [[0, Y_CABLE], [1, Y_GR_CABLE]]     # appui : calculé d'après le plan ; Gros Rognon, ESTIMÉ
    c["denivele_voies"] = [[0, DENIVELE]]     # appui penché : la voie ouest au-dessus de la voie est
    c["largeurs_voie"] = [[0, L_VOIE]]
    c["decalages_voies"] = [[0, DD_VOIE]]
    c["sabots_batis"] = [[0, L_SABOT]]
    c["tension_cable"] = TENSION
    lg = d.setdefault("lignes", {}).setdefault(LIGNE, {})
    lg["hauteurs_pylones"] = "estimer"
    COMPLEMENT.write_text(json.dumps(d, ensure_ascii=False, indent=None, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
