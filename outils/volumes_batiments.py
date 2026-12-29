"""Volumes et toits d'un bâtiment, lus sur un modèle de surface au demi-mètre (LiDAR HD de l'IGN).

Un bâtiment devient une petite liste de « corps » : un polygone et le plan de son toit. L'emprise est coupée par des
droites parallèles à ses murs (ou à 45 degrés : noues et arêtiers) tant que la coupe explique mieux les hauteurs
relevées ; les corps voisins qui tiennent sur un même plan sont ensuite réunis. Un toit à deux pans donne deux corps, une
résidence en gradins un corps par palier, une tour et son socle deux corps.
"""
import math

import numpy as np
import shapely
from shapely.geometry import LineString, Polygon
from shapely.ops import split, unary_union

PAS = 0.5                 # m : maille du modèle de surface
BRUIT = 0.10              # m : écart-type admis d'un toit (relevé et petites irrégularités)
GAIN_MINI = 3.0           # m² × m² : ce qu'une coupe doit expliquer pour être gardée
PART_MINI = 0.10          # … et part de l'écart restant du morceau coupé
AIRE_MINI = 6.0           # m²
LARGEUR_MINI = 1.6        # m
PENTE_PLATE = 0.035       # en dessous, un toit est plat
PENTE_MAXI = 2.2
PENTE_RAIDE = 1.0         # au-delà : vrai brisis s'il est large et bien plan, sinon bord de gradin étalé par la maille
BANDE = 1.5               # m : largeur moyenne sous laquelle un corps n'est qu'un bord


def directions(p):
    """Directions (radians, 0 à π) des coupes : murs principaux, leurs perpendiculaires, et les diagonales du premier."""
    c = np.asarray(p.exterior.coords)
    d = np.diff(c, axis=0)
    lg = np.hypot(d[:, 0], d[:, 1])
    ang = np.arctan2(d[:, 1], d[:, 0]) % (math.pi / 2)
    out = []
    reste = lg.copy()
    while len(out) < 3 and reste.sum() > 0.12 * lg.sum():
        k = int(np.argmax(reste))
        e = np.abs((ang - ang[k] + math.pi / 4) % (math.pi / 2) - math.pi / 4)
        pres = (e < math.radians(6)) & (reste > 0)
        if reste[pres].sum() < 0.12 * lg.sum():
            reste[k] = 0
            continue
        a = ang[k] + float(np.average(((ang[pres] - ang[k] + math.pi / 4) % (math.pi / 2)) - math.pi / 4, weights=reste[pres]))
        out.append(a % (math.pi / 2))
        reste[pres] = 0
    if not out:
        out = [float(ang[int(np.argmax(lg))])]
    t = []
    for a in out:
        t += [a, a + math.pi / 2]
    t += [out[0] + math.pi / 4, out[0] + 3 * math.pi / 4]
    return t


def _moments(x, z, h):
    u = np.ones_like(x)
    return np.stack([u, x, z, x * x, x * z, z * z, h, x * h, z * h, h * h], 0)


def _reste(m):
    """Somme des carrés des écarts au meilleur plan, pour des moments (10, k)."""
    n, sx, sz, sxx, sxz, szz, sh, sxh, szh, shh = m
    n = np.maximum(n, 1e-9)
    a, b, c = sxx - sx * sx / n + 1e-6, sxz - sx * sz / n, szz - sz * sz / n + 1e-6
    p, q, r = sxh - sx * sh / n, szh - sz * sh / n, shh - sh * sh / n
    det = np.maximum(a * c - b * b, 1e-9)
    return np.maximum(r - (c * p * p - 2 * b * p * q + a * q * q) / det, 0.0)


def _coupe(x, z, h, dirs):
    """Meilleure coupe (gain, direction, abscisse) d'un nuage par une droite."""
    tot = float(_reste(_moments(x, z, h).sum(1, keepdims=True))[0])
    best = (0.0, None, None)
    for a in dirs:
        s = -math.sin(a) * x + math.cos(a) * z
        k = np.floor((s - s.min()) / PAS).astype(int)
        nb = int(k.max()) + 1
        if nb * PAS < 2 * LARGEUR_MINI:
            continue
        m = _moments(x, z, h)
        cum = np.cumsum(np.stack([np.bincount(k, w, nb) for w in m], 0), 1)
        g = cum[:, :-1]
        d = cum[:, -1:] - g
        j0 = int(math.ceil(LARGEUR_MINI / PAS)) - 1
        ok = np.zeros(nb - 1, bool)
        ok[j0:nb - 1 - j0] = True
        ok &= (g[0] * PAS * PAS >= AIRE_MINI) & (d[0] * PAS * PAS >= AIRE_MINI)
        if not ok.any():
            continue
        gain = np.where(ok, tot - _reste(g) - _reste(d), -1.0)
        i = int(np.argmax(gain))
        if gain[i] > best[0]:
            best = (float(gain[i]), a, float(s.min() + (i + 1) * PAS))
    return best, tot


def _dans(poly, x, z):
    return shapely.contains_xy(poly, x, z)


def ajuster(x, z, h):
    """Plan robuste (h0, a, b) : h = h0 + a·x + b·z ; toit presque plat ramené au plat."""
    if len(x) < 6:
        return float(np.median(h)), 0.0, 0.0
    g = np.ones(len(x), bool)
    s = np.zeros(3)
    for _ in range(6):
        s = np.linalg.lstsq(np.stack([np.ones(g.sum()), x[g], z[g]], 1), h[g], rcond=None)[0]
        e = h - (s[0] + s[1] * x + s[2] * z)
        md = np.median(e[g])
        ec = max(1.4826 * np.median(np.abs(e[g] - md)), 0.06)
        n = np.abs(e - md) < 2.5 * ec
        if n.sum() < 6 or (n == g).all():
            break
        g = n
    p = math.hypot(s[1], s[2])
    if p < PENTE_PLATE or p > PENTE_MAXI:
        return float(np.median(h)), 0.0, 0.0
    return float(s[0]), float(s[1]), float(s[2])


def decouper(poly, x, z, h, corps_maxi=24):
    """Corps d'une emprise : liste de [polygone, (h0, a, b)]. `x, z, h` : relevé (points au pas de PAS, bords exclus)."""
    dirs = directions(poly)
    feuilles = []
    pile = [(poly, x, z, h)]
    while pile:
        p, px, pz, ph = pile.pop()
        if len(px) * PAS * PAS < 2 * AIRE_MINI or len(feuilles) + len(pile) > 60:
            feuilles.append([p, px, pz, ph])
            continue
        (gain, a, s), tot = _coupe(px, pz, ph, dirs)
        if a is None or gain * PAS * PAS < GAIN_MINI or gain < PART_MINI * tot or tot / len(px) < BRUIT * BRUIT:
            feuilles.append([p, px, pz, ph])
            continue
        n = (-math.sin(a), math.cos(a))
        c = (n[0] * s, n[1] * s)
        t = (math.cos(a), math.sin(a))
        # (droite bien plus longue que le domaine : à 9 km, les bâtiments éloignés de l'origine n'étaient jamais coupés)
        ligne = LineString([(c[0] - 1e6 * t[0], c[1] - 1e6 * t[1]), (c[0] + 1e6 * t[0], c[1] + 1e6 * t[1])])
        morceaux = [g for g in split(p, ligne).geoms if g.geom_type == 'Polygon' and g.area > 0.05]
        if len(morceaux) < 2:
            feuilles.append([p, px, pz, ph])
            continue
        for g in morceaux:
            i = _dans(g, px, pz)
            pile.append((g, px[i], pz[i], ph[i]))
    return _reunir(feuilles, corps_maxi)


def _reunir(f, corps_maxi):
    """Réunit les corps voisins qui tiennent sur un même plan, et les miettes avec leur meilleur voisin."""
    def reste(e):
        if len(e[1]) < 3:
            return 0.0
        return float(_reste(_moments(e[1], e[2], e[3]).sum(1, keepdims=True))[0])

    f = [e + [reste(e)] for e in f]
    memo = {}          # paire → (les deux corps, leur réunion) ; les corps y restent en vie, sinon Python redonne leur id() à d'autres
    while len(f) > 1:
        best = None
        for i in range(len(f)):
            for j in range(i + 1, len(f)):
                cle = (id(f[i]), id(f[j]))
                if cle not in memo:
                    memo[cle] = (f[i], f[j], None)
                    if f[i][0].distance(f[j][0]) < 1e-6:
                        u = unary_union([f[i][0].buffer(1e-4, join_style=2), f[j][0].buffer(1e-4, join_style=2)])
                        if u.geom_type == 'Polygon' and not u.interiors and f[i][0].buffer(0.02).intersection(f[j][0].buffer(0.02)).area > 0.04:
                            e = [u.buffer(-1e-4, join_style=2)] + [np.concatenate([f[i][k], f[j][k]]) for k in (1, 2, 3)]
                            if e[0].geom_type == 'Polygon':
                                memo[cle] = (f[i], f[j], e + [reste(e)])
                e = memo[cle][2]
                if e is None:
                    continue
                cout = (e[4] - f[i][4] - f[j][4]) * PAS * PAS
                petit = min(f[i][0].area, f[j][0].area) < AIRE_MINI or min(len(f[i][1]), len(f[j][1])) < 12
                if best is None or cout - (1e3 if petit else 0.0) < best[0]:
                    best = (cout - (1e3 if petit else 0.0), i, j, e)
        if best is None or (best[0] > GAIN_MINI and len(f) <= corps_maxi):
            break
        _, i, j, e = best
        f = [f[k] for k in range(len(f)) if k not in (i, j)] + [e]
    return _absorber([[e[0], ajuster(e[1], e[2], e[3]), e[1], e[2], e[3]] for e in f if len(e[1]) >= 4])


def _bord(e):
    """Vrai si ce corps n'est que le bord étalé d'un gradin : bande étroite, ou pan raide petit ou mal ajusté."""
    p, (h0, a, b), x, z, h = e
    large = 2.0 * p.area / max(p.length, 0.1)
    if large < BANDE:
        return True
    if math.hypot(a, b) < PENTE_RAIDE:
        return False
    c = np.asarray(p.exterior.coords)
    return p.area < 14.0 or large < 2.6 or float(np.ptp(a * c[:, 0] + b * c[:, 1])) > 9.0 or float(np.median(np.abs(h - h0 - a * x - b * z))) > 0.25


def _absorber(f):
    """Rattache chaque bord au voisin dont le plan passe le plus près de ses points ; ce voisin garde son plan."""
    while len(f) > 1:
        fait = False
        for i in sorted((k for k in range(len(f)) if _bord(f[k])), key=lambda k: f[k][0].area):
            p, _, x, z, h = f[i]
            choix = []
            for j, e in enumerate(f):
                if j == i or p.distance(e[0]) > 1e-3 or p.buffer(0.02).intersection(e[0].buffer(0.02)).area < 0.04:
                    continue
                u = unary_union([p.buffer(1e-3, join_style=2), e[0].buffer(1e-3, join_style=2)]).buffer(-1e-3, join_style=2)
                if u.geom_type == 'Polygon' and not u.interiors:
                    h0, a, b = e[1]
                    choix.append((float(np.median(np.abs(h - h0 - a * x - b * z))) + (5.0 if _bord(e) else 0.0), j, u))
            if choix:
                _, j, u = min(choix, key=lambda c: c[:2])
                f[j] = [u, f[j][1]] + [np.concatenate([f[j][k], f[i][k]]) for k in (2, 3, 4)]
                del f[i]
                fait = True
                break
        if not fait:
            break
    # (un pan raide que rien ne peut reprendre : palier à sa hauteur médiane, jamais une lame dressée)
    return [[e[0], (float(np.median(e[4])), 0.0, 0.0) if _bord(e) and math.hypot(*e[1][1:]) > PENTE_RAIDE else e[1]] for e in f]


def recaler(poly, mnh, x0, z0, portee=3):
    """Décalage (dx, dz, note) de l'emprise qui colle le mieux au bâti relevé (hauteur au-dessus du sol), au pas de PAS."""
    a, b, c, d = poly.bounds
    m = portee + 3
    j0, i0 = int((a - x0) / PAS) - m, int((b - z0) / PAS) - m
    j1, i1 = int((c - x0) / PAS) + m, int((d - z0) / PAS) + m
    if j0 < 0 or i0 < 0 or j1 >= mnh.shape[1] or i1 >= mnh.shape[0]:
        return 0.0, 0.0, 0.0, 0.0
    v = mnh[i0:i1, j0:j1] > 1.8
    xx, zz = np.meshgrid(x0 + (np.arange(j0, j1) + 0.5) * PAS, z0 + (np.arange(i0, i1) + 0.5) * PAS)
    e = _dans(poly, xx, zz)
    # seul le voisinage de l'emprise compte (les autres bâtiments ne tirent pas dessus)
    best = None
    zero = 0.0
    for di in range(-portee, portee + 1):
        for dj in range(-portee, portee + 1):
            s = np.roll(np.roll(e, di, 0), dj, 1)
            iou = (s & v).sum() / max((s | (v & _dilater(e, portee))).sum(), 1)
            if di == 0 and dj == 0:
                zero = float(iou)
            k = (float(iou) - 0.002 * math.hypot(di, dj), dj * PAS, di * PAS)
            if best is None or k > best:
                best = k
    return best[1], best[2], float(best[0]), zero


def _dilater(e, r):
    o = e.copy()
    for _ in range(r):
        o[1:] |= o[:-1]
        o[:-1] |= o[1:]
        o[:, 1:] |= o[:, :-1]
        o[:, :-1] |= o[:, 1:]
    return o


def polygone(anneaux):
    """Polygone valide d'une emprise [contour, trous…], ou None."""
    p = Polygon(anneaux[0], [r for r in anneaux[1:] if len(r) >= 4])
    if not p.is_valid:
        p = p.buffer(0)
    if p.geom_type == 'MultiPolygon':
        p = max(p.geoms, key=lambda g: g.area)
    return p if p.geom_type == 'Polygon' and p.area > 0 else None
