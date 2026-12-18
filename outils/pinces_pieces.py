# Pinces de câble à pièces séparées (modélisation originale, aucune source achetée) : trois pinces débrayables à
# levier et galet de came (pince_a, pince_b, pince_c) et une pince fixe boulonnée (pince_fixe), pour le moteur
# (PinceCable, moteur/scripts/pince.gd). Formes d'après les principes publics (brevet US5568771 : levier dont un bout
# est le mors mobile et l'autre porte le galet, deux ressorts de compression entre une traverse du levier et des
# appuis articulés du corps, galets de roulement aux bouts d'une barre support, plaque de friction pour les pneus) ;
# cotes ESTIMÉES, calées sur le gabarit du moteur (articulation, galet de came, coupelles des ressorts, galets de
# roulement, patin) : la cinématique reste celle de PinceCable.
#
# Repère : celui de la pince dans le moteur (Godot : câble le long de z, corps vers +x, y en haut), en mètres.
# Pièces (un nœud glTF chacune, origine au pivot, extras : sorte, pivot, axe) :
#   corps            fixe (origine au câble), détail de près ; corps_loin : silhouette simple, toujours dessinée
#   levier           origine à l'articulation, tourne autour de z (mors mobile dessiné par le moteur)
#   galet_came       origine au centre du galet (dans le repère du levier), axe x
#   ressort          origine à la coupelle basse, axe +y, longueur L_RESSORT (le moteur l'étire le long de y)
#   galet_roulement  origine au centre, axe x (le moteur le fait tourner sur le rail de gare)
#   epaule           tête du bras de suspente (partie suspendue), repère de la pince
# Matières : noms de matières du moteur (alu_pince, peinture_anthracite, galva, acier, polyurethane, caoutchouc,
# ressort = couleur des ressorts du constructeur), remplacées au chargement.
#
#   python -I outils/pinces_pieces.py SORTIE_DIR complet|leger      (Blender en module : bpy 4.x)
#   → SORTIE_DIR/pince_a.glb, pince_b.glb, pince_c.glb, pince_fixe.glb
import sys
import math
import bpy
import bmesh
from mathutils import Vector

SORTIE, MODE = sys.argv[-2], sys.argv[-1]
LEGER = MODE == "leger"

# --- gabarit du moteur (PinceCable, VehiculeRemontee : NE PAS CHANGER sans le moteur) -----------------------------
ART = (0.10, 0.0)
ROUE = (0.2930, 0.3144)          # centre du galet de came, depuis l'articulation
R_ROUE = 0.07
DIR_BRAS = (0.6815, 0.7316)
L_COUPELLE = 0.40
L_RESSORT = 0.20
R_RESSORT = 0.055
Z_RESSORTS = 0.125
X_GALET, Y_GALET, R_GALET, Z_GALET = 0.22, 0.05, 0.065, 0.19
X_PATIN, Y_PATIN = 0.17, 0.26
PIVOT = (0.30, 0.03)
Q0 = (ART[0] + DIR_BRAS[0] * L_COUPELLE, ART[1] + DIR_BRAS[1] * L_COUPELLE)
_tg = (DIR_BRAS[1], -DIR_BRAS[0])
_u = (DIR_BRAS[0] * math.cos(0.61) - _tg[0] * math.sin(0.61), DIR_BRAS[1] * math.cos(0.61) - _tg[1] * math.sin(0.61))
_n = math.hypot(*_u)
_u = (_u[0] / _n, _u[1] / _n)
PD = (Q0[0] - _u[0] * L_RESSORT, Q0[1] - _u[1] * L_RESSORT)

S = 0.6 if LEGER else 1.0        # finesse des pièces tournées


def seg(n):
    return max(6, int(round(n * S)))


# galets (pièces rondes vues de près, qui tournent) : assez de côtés pour rester ronds, même allégés (au lieu de seg(12) :
# 7 côtés allégé, 12 complet ; retour d'utilisateur du 18/12/2026 : roulements « hexagonaux »)
N_GALET = 16 if LEGER else 32


class Piece:
    def __init__(self, nom, pivot=(0, 0, 0)):
        self.nom, self.pivot = nom, Vector(pivot)
        self.v, self.f, self.m = [], [], []
        self.extras = {}

    def ajoute(self, verts, faces, mat):
        o = len(self.v)
        self.v += [Vector(p) - self.pivot for p in verts]
        self.f += [[o + i for i in fc] for fc in faces]
        self.m += [mat] * len(faces)


# --- primitives (repère moteur) -----------------------------------------------------------------------------------
def _repere(axe):
    a = Vector(axe).normalized()
    t = Vector((0, 1, 0)) if abs(a.y) < 0.9 else Vector((1, 0, 0))
    u = a.cross(t).normalized()
    return a, u, a.cross(u)


def tour(pc, profil, centre, axe, n, mat):
    """Pièce de révolution : profil [(r, h)] le long de l'axe (r = 0 aux bouts : fermé)."""
    a, u, w = _repere(axe)
    c = Vector(centre)
    V, F = [], []
    anneaux = []
    for r, h in profil:
        if r <= 1e-6:
            V.append(c + a * h)
            anneaux.append([len(V) - 1] * n)
        else:
            base = len(V)
            for k in range(n):
                t = 2 * math.pi * (k + 0.5) / n
                V.append(c + a * h + (u * math.cos(t) + w * math.sin(t)) * r)
            anneaux.append(list(range(base, base + n)))
    for i in range(len(anneaux) - 1):
        A, B = anneaux[i], anneaux[i + 1]
        for k in range(n):
            k2 = (k + 1) % n
            q = [A[k], A[k2], B[k2], B[k]]
            q2 = []
            for x in q:
                if x not in q2:
                    q2.append(x)
            if len(q2) >= 3:
                F.append(q2)
    pc.ajoute(V, F, mat)


def coque(pc, pts, mat):
    """Enveloppe convexe d'un nuage de points."""
    bm = bmesh.new()
    vus = set()
    for p in pts:
        cle = tuple(round(c, 6) for c in p)
        if cle not in vus:
            vus.add(cle)
            bm.verts.new(Vector(p))
    r = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    jetes = list({id(g): g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)}.values())
    bmesh.ops.delete(bm, geom=jetes, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.01, verts=bm.verts[:], edges=bm.edges[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.index_update()
    pc.ajoute([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], mat)
    bm.free()


def coins(x0, x1, y0, y1, z0, z1, r, k=2):
    """Points d'une boîte aux arêtes arrondies (k=2 : chanfrein, k=3 : congé à 45°)."""
    P = []
    angs = [i * (math.pi / 2) / (k - 1) for i in range(k)]
    for sx, xc in ((-1, x0 + r), (1, x1 - r)):
        for sy, yc in ((-1, y0 + r), (1, y1 - r)):
            for sz, zc in ((-1, z0 + r), (1, z1 - r)):
                for a in angs:
                    for b in angs:
                        P.append((xc + sx * r * math.cos(a) * math.cos(b), yc + sy * r * math.sin(b),
                                  zc + sz * r * math.sin(a) * math.cos(b)))
    return P


def boite(pc, x0, x1, y0, y1, z0, z1, mat, r=0.004, k=2):
    coque(pc, coins(x0, x1, y0, y1, z0, z1, r, k), mat)


def disque_z(cx, cy, R, z0, z1, n, ch=0.003):
    """Points d'un disque d'axe z (chanfreiné) : bossages, oreilles."""
    P = []
    anneaux = ((z0, R), (z1, R)) if LEGER else ((z0, R - ch), (z0 + ch, R), (z1 - ch, R), (z1, R - ch))
    for k in range(n):
        t = 2 * math.pi * k / n
        for z, rr in anneaux:
            P.append((cx + rr * math.cos(t), cy + rr * math.sin(t), z))
    return P


def hexa(pc, centre, axe, s, h, mat):
    """Écrou ou tête de vis à six pans (s : sur plats), chanfreiné."""
    R = s / math.sqrt(3)
    tour(pc, [(0, 0), (R * 0.85, 0), (R, h * 0.3), (R, h), (0, h)], centre, axe, 6, mat)


def ressort_helice(pc, r, rf, y0, y1, spires, n_tour, cotes, mat):
    """Ressort de compression : spires réelles le long de +y, extrémités rapprochées et meulées (spires mortes)."""
    pts = []
    tot = spires + 1.5
    N = int(tot * n_tour)
    # pas : spires mortes (pas = diamètre du fil) aux deux bouts, actives au milieu
    actif = (y1 - y0 - 2 * rf - 2 * 0.75 * 2 * rf) / spires
    y = y0 + rf
    for i in range(N + 1):
        s = i / n_tour
        t = 2 * math.pi * s
        pts.append(Vector((r * math.cos(t), y, r * math.sin(t))))
        p = 2 * rf if (s < 0.75 or s > tot - 0.75) else actif
        y += p / n_tour
    V, F = [], []
    for i, c in enumerate(pts):
        tg = (pts[min(i + 1, N)] - pts[max(i - 1, 0)]).normalized()
        nrm = Vector((c.x, 0, c.z)).normalized()
        b = tg.cross(nrm).normalized()
        nrm = b.cross(tg).normalized()
        for k in range(cotes):
            a = 2 * math.pi * k / cotes
            V.append(c + (nrm * math.cos(a) + b * math.sin(a)) * rf)
    for i in range(N):
        for k in range(cotes):
            k2 = (k + 1) % cotes
            F.append([i * cotes + k, i * cotes + k2, (i + 1) * cotes + k2, (i + 1) * cotes + k])
    F.append(list(range(cotes))[::-1])
    F.append([N * cotes + k for k in range(cotes)])
    pc.ajoute(V, F, mat)


X = (1, 0, 0)
Z = (0, 0, 1)
Y = (0, 1, 0)


# --- pièces communes -------------------------------------------------------------------------------------------------
def galet_roulement(st):
    pc = Piece("galet_roulement")
    n = N_GALET
    e = 0.042
    # bandage en polyuréthane bombé, jante, voile et moyeu (axe x)
    tour(pc, [(0.046, -e / 2), (R_GALET - 0.003, -e / 2), (R_GALET, -e / 2 + 0.008), (R_GALET, e / 2 - 0.008),
              (R_GALET - 0.003, e / 2), (0.046, e / 2)], (0, 0, 0), X, n, "polyurethane")
    # jante et moyeu, flasque à six trous (dessinés en relief : la rotation se voit)
    tour(pc, [(0.0, -e / 2 - 0.012), (0.022, -e / 2 - 0.012), (0.026, -e / 2 - 0.002), (0.046, -e / 2 - 0.002),
              (0.046, e / 2 + 0.003), (0.024, e / 2 + 0.006), (0.0, e / 2 + 0.006)], (0, 0, 0), X, n, st["moyeu"])
    if not LEGER:
        for k in range(3):
            t = 2 * math.pi * k / 3
            boite(pc, e / 2 + 0.003, e / 2 + 0.007, 0.030 * math.cos(t) - 0.004, 0.030 * math.cos(t) + 0.004,
                  0.030 * math.sin(t) - 0.004, 0.030 * math.sin(t) + 0.004, "acier", 0.0)
    pc.extras = {"sorte": "roue", "axe": [1, 0, 0], "rayon": R_GALET}
    return pc


def galet_came():
    pc = Piece("galet_came", (ROUE[0], ROUE[1], 0))
    c = (ROUE[0], ROUE[1], 0)
    n = N_GALET
    e = 0.075
    tour(pc, [(0.040, -e / 2), (R_ROUE - 0.006, -e / 2), (R_ROUE, -e / 2 + 0.010), (R_ROUE, e / 2 - 0.010),
              (R_ROUE - 0.006, e / 2), (0.040, e / 2)], c, X, n, "polyurethane")
    tour(pc, [(0.0, -e / 2 - 0.006), (0.032, -e / 2 - 0.006), (0.040, -e / 2), (0.040, e / 2), (0.032, e / 2 + 0.006),
              (0.0, e / 2 + 0.006)], c, X, n, "acier")
    hexa(pc, (c[0] + e / 2 + 0.006, c[1], 0), X, 0.024, 0.012, "galva")
    pc.extras = {"sorte": "roue", "axe": [1, 0, 0], "rayon": R_ROUE}
    return pc


def ressort(st):
    pc = Piece("ressort")
    n = seg(10)
    # coupelles : collerette et centreur (le fil s'y appuie), basse et haute
    for h0, sg in ((0.0, 1), (L_RESSORT, -1)):
        tour(pc, [(0.0, h0), (R_RESSORT + 0.011, h0), (R_RESSORT + 0.011, h0 + sg * 0.009), (R_RESSORT - 0.010, h0 + sg * 0.013),
                  (R_RESSORT - 0.016, h0 + sg * 0.024), (0.0, h0 + sg * 0.024)][::sg], (0, 0, 0), Y, n, "acier")
    ressort_helice(pc, R_RESSORT - 0.002, st["fil"], 0.012, L_RESSORT - 0.012, st["spires"], 7 if LEGER else 9,
                   4 if LEGER else 5, "ressort")
    pc.extras = {"sorte": "ressort", "axe": [0, 1, 0], "longueur": L_RESSORT}
    return pc


def levier(st):
    pc = Piece("levier", (ART[0], ART[1], 0))
    m = st["corps"]
    a = (ART[0], ART[1])
    rc = (ART[0] + ROUE[0], ART[1] + ROUE[1])
    q = Q0
    ez = st["ep_bras"]
    # bossage de l'articulation et voile du mors mobile (le mors lui-même : dessin du moteur, au rayon du câble)
    coque(pc, disque_z(a[0], a[1], 0.032, -0.10, 0.10, seg(10)) +
          coins(0.036, 0.075, -0.004, 0.034, -0.10, 0.10, 0.006), m)
    # bras : du bossage au bout qui porte le galet, section effilée
    bout = (rc[0] - 0.068, rc[1])
    coque(pc, disque_z(a[0], a[1], 0.030, -ez, ez, seg(9)) + disque_z(bout[0], bout[1], 0.024, -ez * 0.8, ez * 0.8, seg(9)), m)
    # traverse des ressorts, derrière le galet, et les deux appuis au-dessus des coupelles hautes
    xt = rc[0] - 0.085
    boite(pc, xt - 0.026, xt + 0.018, q[1] - 0.018, q[1] + 0.030, -Z_RESSORTS - 0.040, Z_RESSORTS + 0.040, m, 0.006, 2)
    for sz in (-1, 1):
        z0, z1 = sorted((sz * (Z_RESSORTS - 0.050), sz * (Z_RESSORTS + 0.058)))
        boite(pc, q[0] - 0.060, q[0] + 0.060, q[1] + 0.002, q[1] + 0.026, z0, z1, m, 0.006, 2)
    # axe du galet (le long de x) et chape du bout de bras
    tour(pc, [(0.0, 0.0), (0.014, 0.0), (0.014, 0.115), (0.0, 0.115)], (bout[0], rc[1], 0), X, seg(10), "acier")
    coque(pc, coins(bout[0] - 0.02, bout[0] + 0.012, rc[1] - 0.026, rc[1] + 0.026, -0.03, 0.03, 0.008, 2), m)
    pc.extras = {"sorte": "rot", "axe": [0, 0, 1], "amplitude": -0.15}
    return pc


def corps(st):
    pc = Piece("corps")
    m = st["corps"]
    k = st["k"]
    n = seg(9)
    # pont au-dessus du câble (au-dessus du mors mobile soulevé), joue sur le mors fixe
    boite(pc, -0.050, 0.120, 0.060, 0.080, -0.115, 0.115, m, 0.007, k)
    k = 2
    boite(pc, -0.052, -0.026, 0.024, 0.072, -0.110, 0.110, m, 0.006, k)
    # deux joues : articulation du levier, articulation de la suspente, le levier passe entre elles
    for sz in (-1, 1):
        z0, z1 = sorted((sz * 0.040, sz * 0.100))
        coque(pc, disque_z(ART[0], ART[1], 0.042, z0, z1, n) + disque_z(PIVOT[0], PIVOT[1], 0.048, z0, z1, n) +
              coins(0.070, 0.205, 0.030, 0.082, z0, z1, 0.008, k), m)
        # barre support des galets de roulement (bout : bossage de l'axe)
        z0, z1 = sorted((sz * 0.085, sz * (Z_GALET + 0.012)))
        boite(pc, 0.128, 0.188, 0.026, 0.074, z0, z1, m, 0.007, k)
        tour(pc, [(0.0, 0.0), (0.016, 0.0), (0.016, X_GALET + 0.030 - 0.150), (0.0, X_GALET + 0.030 - 0.150)],
             (0.150, Y_GALET, sz * Z_GALET), X, seg(10), "acier")
        hexa(pc, (X_GALET + 0.030, Y_GALET, sz * Z_GALET), X, 0.026, 0.013, "galva")
        # appui bas du ressort : console de la joue à l'axe de la coupelle basse
        zs = sz * Z_RESSORTS
        coque(pc, disque_z(PD[0], PD[1] - 0.016, 0.022, zs - 0.034, zs + 0.034, n) +
              coins(0.180, 0.230, 0.030, 0.072, min(zs - 0.034, sz * 0.085), max(zs + 0.034, sz * 0.085), 0.006, k), m)
        tour(pc, [(0.0, -0.046), (0.011, -0.046), (0.011, 0.046), (0.0, 0.046)], (PD[0], PD[1] - 0.016, zs), Z, seg(8), "acier")
        # voile sous le patin (le levier passe dans la fente entre les deux voiles), évasé vers les bouts du patin
        yh = Y_PATIN - 0.040
        coque(pc, [(x, y, sz * z) for x in (0.152, 0.188) for (y, z) in
                   ((0.060, 0.052), (0.060, 0.170), (yh, 0.052), (yh, 0.300))], m)
    # axes de l'articulation du levier et de la suspente, écrous
    tour(pc, [(0.0, -0.110), (0.018, -0.110), (0.018, 0.110), (0.0, 0.110)], (ART[0], ART[1], 0), Z, seg(10), "acier")
    tour(pc, [(0.0, -0.110), (0.026, -0.110), (0.026, 0.110), (0.0, 0.110)], (PIVOT[0], PIVOT[1], 0), Z, seg(12), "acier")
    for sz in (-1, 1):
        hexa(pc, (ART[0], ART[1], sz * 0.090), (0, 0, sz), 0.032, 0.016, "galva")
        hexa(pc, (PIVOT[0], PIVOT[1], sz * 0.090), (0, 0, sz), 0.044, 0.020, "galva")
    # chapeau des deux voiles, au-dessus du levier (fente ouverte dessous)
    boite(pc, 0.150, 0.190, 0.185, Y_PATIN - 0.040, -0.06, 0.06, m, 0.005, 2)
    # patin : semelle d'acier sur le corps, plaque de friction (les pneus du lanceur roulent dessus), bouts relevés
    Lp = 0.36
    boite(pc, X_PATIN - 0.052, X_PATIN + 0.052, Y_PATIN - 0.050, Y_PATIN - 0.022, -Lp + 0.03, Lp - 0.03, m, 0.006, 2)
    coque(pc, [(x, y, z) for x in (X_PATIN - 0.046, X_PATIN + 0.046) for (y, z) in
               ((Y_PATIN - 0.024, -Lp + 0.07), (Y_PATIN, -Lp + 0.10), (Y_PATIN, Lp - 0.10), (Y_PATIN - 0.024, Lp - 0.07),
                (Y_PATIN - 0.030, -Lp), (Y_PATIN - 0.030, Lp), (Y_PATIN - 0.024, -Lp), (Y_PATIN - 0.024, Lp))], st["patin"])
    pc.extras = {"sorte": "fixe"}
    return pc


def epaule(st):
    """Tête du bras de suspente (partie suspendue : elle balance avec le véhicule) : œil sur l'axe de la suspente,
    entre les joues du corps, col et épaule forgés jusqu'à la tige galvanisée (dessin du moteur au-delà de x = 0,54)."""
    pc = Piece("epaule")
    m = "peinture_anthracite"
    n = seg(10)
    y = PIVOT[1]
    coque(pc, disque_z(PIVOT[0], y, 0.044, -0.038, 0.038, n) + coins(0.36, 0.40, y - 0.06, y + 0.03, -0.045, 0.045, 0.008, 2), m)
    coque(pc, coins(0.38, 0.545, y - 0.128, y + 0.040, -0.065, 0.065, 0.014, 2), m)
    # collier de la tige
    tour(pc, [(0.0, 0.0), (0.050, 0.0), (0.056, 0.006), (0.056, 0.026), (0.0, 0.026)], (0.540, y, 0), X, n, "galva")
    pc.extras = {"sorte": "suspente", "pivot_suspente": [PIVOT[0], PIVOT[1], 0]}
    return pc


def corps_loin(st):
    pc = Piece("corps_loin")
    m = st["corps"]
    # (caché de près dans le pont et la semelle du patin : seuls restent visibles de loin)
    boite(pc, -0.048, 0.118, 0.062, 0.078, -0.11, 0.11, m, 0.0, 2)
    boite(pc, X_PATIN - 0.048, X_PATIN + 0.048, Y_PATIN - 0.048, Y_PATIN - 0.024, -0.32, 0.32, m, 0.0, 2)
    pc.extras = {"sorte": "fixe", "loin": 1}
    return pc


def fixe():
    """Pince fixe : deux demi-coquilles (mors : dessin du moteur) serrées par quatre boulons au-dessus du câble,
    rondelles élastiques empilées sous les écrous, oreille et axe de la suspente."""
    pc = Piece("corps")
    m = "galva"
    lz = 0.30
    n = seg(9)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.044, sx * 0.072))
        boite(pc, x0, x1, 0.0, 0.100, -lz / 2, lz / 2, m, 0.006, 3)
        # bossages sous les têtes et les écrous
        for z in (-0.115, -0.04, 0.04, 0.115):
            tour(pc, [(0.0, 0.0), (0.019, 0.0), (0.019, 0.006), (0.0, 0.006)], (sx * 0.072, 0.07, z), (sx, 0, 0), n, m)
    boite(pc, -0.050, 0.050, 0.090, 0.112, -lz / 2 + 0.01, lz / 2 - 0.01, m, 0.006, 3)
    # oreille de la suspente
    coque(pc, disque_z(0.17, 0.02, 0.040, -0.055, 0.055, n) + coins(0.060, 0.110, -0.005, 0.10, -0.065, 0.065, 0.006, 3), m)
    tour(pc, [(0.0, -0.080), (0.022, -0.080), (0.022, 0.080), (0.0, 0.080)], (0.17, 0.02, 0), Z, seg(10), "acier")
    for sz in (-1, 1):
        hexa(pc, (0.17, 0.02, sz * 0.066), (0, 0, sz), 0.036, 0.016, "galva")
    for z in (-0.115, -0.04, 0.04, 0.115):
        tour(pc, [(0.0, -0.090), (0.010, -0.090), (0.010, 0.112), (0.0, 0.112)], (0, 0.07, z), X, seg(8), "acier")
        hexa(pc, (-0.078, 0.07, z), (-1, 0, 0), 0.030, 0.014, "galva")
        # paquet de rondelles élastiques (Belleville, montées en opposition), puis l'écrou
        x = 0.078
        for i in range(2):
            h = 0.004
            tour(pc, [(0.011, 0), (0.022, h * (0.25 if i % 2 == 0 else 1.0)), (0.022, h * (0.25 if i % 2 == 0 else 1.0) + 0.0015),
                      (0.011, h + 0.0015 if i % 2 == 0 else 0.0015), (0.011, 0)], (x, 0.07, z), X, n, "acier")
            x += h + 0.001
        hexa(pc, (x, 0.07, z), X, 0.030, 0.016, "galva")
    pc.extras = {"sorte": "fixe"}
    return pc


FAMILLES = {
    # a : corps de fonderie d'aluminium aux formes rondes, ressorts à spires serrées (ESTIMÉ)
    "pince_a": {"corps": "alu_pince", "k": 3, "ep_bras": 0.034, "fil": 0.0095, "spires": 5,
                "patin": "galva", "moyeu": "acier"},
    # b : corps d'aluminium à arêtes chanfreinées, levier plus épais (ESTIMÉ)
    "pince_b": {"corps": "alu_pince", "k": 2, "ep_bras": 0.038, "fil": 0.0095, "spires": 5,
                "patin": "galva", "moyeu": "alu_pince"},
    # c : acier peint, plaque de friction rapportée, moyeux galvanisés (ESTIMÉ)
    "pince_c": {"corps": "peinture_anthracite", "k": 2, "ep_bras": 0.036, "fil": 0.0098, "spires": 5,
                "patin": "acier", "moyeu": "galva"},
}

PBR = {  # aperçu dans Blender seulement : le moteur remplace chaque matière par la sienne
    "alu_pince": ((0.72, 0.73, 0.74), 0.8, 0.38), "peinture_anthracite": ((0.20, 0.21, 0.23), 0.3, 0.55),
    "galva": ((0.70, 0.72, 0.74), 0.85, 0.45), "acier": ((0.48, 0.50, 0.52), 0.9, 0.35),
    "polyurethane": ((0.93, 0.91, 0.84), 0.0, 0.55), "caoutchouc": ((0.05, 0.05, 0.05), 0.0, 0.85),
    "ressort": ((0.12, 0.30, 0.72), 0.3, 0.5),
}


def matiere(nom):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    c, me, ro = PBR.get(nom, ((0.5, 0.5, 0.5), 0.0, 0.5))
    m.diffuse_color = (*c, 1)
    m.metallic, m.roughness = me, ro
    return m


def vers_blender(p):
    return Vector((p[0], -p[2], p[1]))


def objet(pc, parent=None):
    me = bpy.data.meshes.new(pc.nom)
    noms = sorted(set(pc.m))
    me.from_pydata([vers_blender(v) for v in pc.v], [], pc.f)
    for nm in noms:
        me.materials.append(matiere(nm))
    for i, poly in enumerate(me.polygons):
        poly.material_index = noms.index(pc.m[i])
    me.validate()
    me.shade_smooth()
    # fil des ressorts : lisse ; ailleurs, arêtes vives au-delà de 38° (chanfreins, six pans)
    me.set_sharp_from_angle(angle=math.radians(85 if pc.nom == "ressort" else 38))
    o = bpy.data.objects.new(pc.nom, me)
    o.location = vers_blender(pc.pivot)
    if parent is not None:
        o.parent = parent
        o.location = vers_blender(pc.pivot)
    for k, v in pc.extras.items():
        o[k] = v
    o["pivot"] = [round(c, 5) for c in pc.pivot]
    bpy.context.scene.collection.objects.link(o)
    return o


def tri(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def vider():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def exporter(nom):
    chemin = "%s/%s.glb" % (SORTIE, nom)
    bpy.ops.export_scene.gltf(filepath=chemin, export_format="GLB", use_selection=False, export_apply=True,
                              export_texcoords=False, export_normals=True, export_cameras=False, export_lights=False,
                              export_extras=True, export_animations=False, export_skins=False, export_morph=False,
                              export_image_format="NONE")


for nom, st in FAMILLES.items():
    vider()
    objs = [objet(corps(st)), objet(corps_loin(st)), objet(galet_roulement(st)), objet(ressort(st)), objet(epaule(st))]
    lv = objet(levier(st))
    gc = objet(galet_came())
    gc.parent = lv
    gc.location = Vector((ROUE[0], -0.0, ROUE[1]))      # repère du levier (Godot (x, y, 0) → Blender (x, 0, y))
    objs += [lv, gc]
    t = {o.name: tri(o) for o in objs}
    # par véhicule : corps + corps_loin + épaule + levier + galet de came + 2 ressorts + 2 galets
    tot = t["corps"] + t["corps_loin"] + t["epaule"] + t["levier"] + t["galet_came"] + 2 * t["ressort"] + 2 * t["galet_roulement"]
    print("PINCE", nom, MODE, "triangles par véhicule", tot, t)
    exporter(nom)

vider()
o = objet(fixe())
print("PINCE pince_fixe", MODE, "triangles", tri(o))
exporter("pince_fixe")
