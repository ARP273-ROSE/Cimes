"""Pinceau vectoriel de l'écran de chargement : des formes → des triangles à couleurs par sommet.

Chaque bord porte une frange d'un pixel (transparente au-dehors) : le sommet garde sa position et une direction
(ux, uy) ; le nuanceur du jeu déplace le sommet de cette direction × la taille d'un pixel. Le trait reste donc net à
toutes les densités d'écran, sans image ni suréchantillonnage.
"""
import math

import numpy as np


def rgb(h, a=1.0):
    """'#rrggbb' → (r, v, b, a)."""
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (a,)


def mix(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def alpha(c, a):
    return (c[0], c[1], c[2], a)


def lisse(points, n=8, ferme=True):
    """Courbe lisse (Catmull-Rom centripète) par des points ; un point [x, y, 1] reste un angle vif."""
    P = [np.array(p[:2], float) for p in points]
    vif = [len(p) > 2 and bool(p[2]) for p in points]
    N, out = len(P), []
    for i in range(N if ferme else N - 1):
        p1, p2 = P[i], P[(i + 1) % N]
        p0 = P[i - 1] if (ferme or i > 0) and not vif[i] else 2 * p1 - p2
        p3 = P[(i + 2) % N] if (ferme or i + 2 < N) and not vif[(i + 1) % N] else 2 * p2 - p1
        d1, d2, d3 = (max(np.linalg.norm(b - a), 1e-6) ** 0.5 for a, b in ((p0, p1), (p1, p2), (p2, p3)))
        m1 = (p2 - p1) - d2 * ((p2 - p0) / (d1 + d2) - (p1 - p0) / d1) if d1 > 1e-3 else p2 - p1
        m2 = (p2 - p1) + d2 * ((p3 - p2) / d3 - (p3 - p1) / (d2 + d3)) if d3 > 1e-3 else p2 - p1
        for k in range(n):
            t = k / n
            a, b = 2 * (p1 - p2) + m1 + m2, -3 * (p1 - p2) - 2 * m1 - m2
            out.append(tuple(((a * t + b) * t + m1) * t + p1))
    if not ferme:
        out.append(tuple(P[-1]))
    return out


def _aire(p):
    return 0.5 * sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p)))


def _oreilles(p):
    """Triangulation d'un contour simple (orienté positivement)."""
    idx, tri = list(range(len(p))), []

    def croix(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    garde = 0
    while len(idx) > 3 and garde < 20000:
        fait = False
        for k in range(len(idx)):
            i, j, m = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            a, b, c = p[i], p[j], p[m]
            s = croix(a, b, c)
            if s <= 1e-9:
                if s > -1e-9:
                    idx.pop(k)
                    fait = True
                    break
                continue
            if any(croix(a, b, p[q]) > 0 and croix(b, c, p[q]) > 0 and croix(c, a, p[q]) > 0 for q in idx if q not in (i, j, m)):
                continue
            tri.append((i, j, m))
            idx.pop(k)
            fait = True
            break
        garde += 1
        if not fait:
            idx.pop(0)          # (contour qui se croise : on lâche un point plutôt que de boucler)
    if len(idx) == 3:
        tri.append(tuple(idx))
    return tri


class Couche:
    """Suite de triangles dans l'ordre du peintre. Sommet : x, y, ux, uy, r, v, b, a."""

    def __init__(self):
        self.v, self.i, self.n = [], [], 0
        self.m = [np.eye(3)]

    # --- repères
    def pousser(self, x=0.0, y=0.0, ex=1.0, ey=None, tour=0.0):
        ey = ex if ey is None else ey
        c, s = math.cos(tour), math.sin(tour)
        self.m.append(self.m[-1] @ np.array([[c * ex, -s * ey, x], [s * ex, c * ey, y], [0, 0, 1.0]]))

    def tirer(self):
        self.m.pop()

    def _pts(self, p):
        a = np.array([q[:2] for q in p], float)
        return a @ self.m[-1][:2, :2].T + self.m[-1][:2, 2]

    def brut(self, sommets, indices):
        """sommets (n, 8), indices (t, 3) déjà dans le repère du dessin."""
        self.v.append(np.asarray(sommets, np.float32))
        self.i.append(np.asarray(indices, np.int64) + self.n)
        self.n += len(sommets)

    # --- formes
    def poly(self, points, couleur, frange=True):
        """couleur : (r, v, b, a), liste par point, ou fonction (x, y) → couleur (repère local)."""
        p = [q[:2] for q in points]
        if callable(couleur):
            col = [couleur(*q) for q in p]
        elif isinstance(couleur, list):
            col = list(couleur)
        else:
            col = [couleur] * len(p)
        P = self._pts(p)
        garde = [k for k in range(len(P)) if np.linalg.norm(P[k] - P[k - 1]) > 1e-4]
        P, col = P[garde], [col[k] for k in garde]
        if len(P) < 3:
            return
        if _aire(P) < 0:
            P, col = P[::-1], col[::-1]
        tri = _oreilles([tuple(q) for q in P])
        N = len(P)
        C = np.array(col, float)
        if not frange:
            self.brut(np.hstack([P, np.zeros((N, 2)), C]), tri)
            return
        t = np.roll(P, -1, 0) - P
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        nrm = np.stack([t[:, 1], -t[:, 0]], 1)                 # normale sortante (y vers le bas, aire > 0)
        m = nrm + np.roll(nrm, 1, 0)
        m /= np.maximum((m * nrm).sum(1, keepdims=True), 0.45)     # onglet, borné aux pointes
        C0 = C.copy()
        C0[:, 3] = 0
        V = np.vstack([np.hstack([P, -0.5 * m, C]), np.hstack([P, 0.5 * m, C0])])
        q = np.arange(N)
        s = np.roll(q, -1)
        self.brut(V, np.vstack([np.array(tri).reshape(-1, 3), np.stack([q, s, s + N], 1), np.stack([q, s + N, q + N], 1)]))

    def ligne(self, points, largeur, couleur, fin=None):
        """Trait ; `fin` : largeur au bout (trait effilé). Couleur unique ou par point."""
        p = [q[:2] for q in points]
        a = np.array(p, float)
        t = np.gradient(a, axis=0) if len(a) > 2 else np.repeat([a[1] - a[0]], 2, 0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        n = np.stack([-t[:, 1], t[:, 0]], 1)
        w = np.linspace(largeur, largeur if fin is None else fin, len(a))[:, None] * 0.5
        col = couleur if isinstance(couleur, list) else [couleur] * len(a)
        # bande de quadrilatères : cœur et deux franges
        G, D = self._pts(a + n * w), self._pts(a - n * w)
        e = G - D
        e /= np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9)
        C = np.array(col, float)
        C0 = C.copy()
        C0[:, 3] = 0
        V = np.vstack([np.hstack([G, 0.5 * e, C0]), np.hstack([G, -0.5 * e, C]), np.hstack([D, 0.5 * e, C]), np.hstack([D, -0.5 * e, C0])])
        N = len(a)
        k = np.arange(N - 1)
        T = []
        for b in range(3):
            T += [np.stack([k + b * N, k + 1 + b * N, k + 1 + (b + 1) * N], 1), np.stack([k + b * N, k + 1 + (b + 1) * N, k + (b + 1) * N], 1)]
        self.brut(V, np.vstack(T))

    def ellipse(self, x, y, rx, ry, couleur, n=None, tour=0.0):
        n = n or int(min(max(10, 3.2 * math.sqrt(max(rx, ry)) + 8), 72))
        c, s = math.cos(tour), math.sin(tour)
        self.poly([(x + rx * math.cos(k * math.tau / n) * c - ry * math.sin(k * math.tau / n) * s,
                    y + rx * math.cos(k * math.tau / n) * s + ry * math.sin(k * math.tau / n) * c) for k in range(n)], couleur)

    def disque(self, x, y, r, couleur, n=None):
        self.ellipse(x, y, r, r, couleur, n)

    def halo(self, x, y, r, couleur, ry=None, anneaux=9, n=28, dur=2.6):
        """Lueur douce : intensité en cloche, nulle au bord."""
        ry = ry or r
        P, C = [(x, y)], [couleur]
        for k in range(1, anneaux + 1):
            f = k / anneaux
            a = couleur[3] * (math.exp(-dur * dur * f * f) - math.exp(-dur * dur)) / (1 - math.exp(-dur * dur))
            for j in range(n):
                P.append((x + r * f * math.cos(j * math.tau / n), y + ry * f * math.sin(j * math.tau / n)))
                C.append(alpha(couleur, max(a, 0.0)))
        T = [(0, 1 + j, 1 + (j + 1) % n) for j in range(n)]
        for k in range(anneaux - 1):
            a, b = 1 + k * n, 1 + (k + 1) * n
            for j in range(n):
                T += [(a + j, b + j, b + (j + 1) % n), (a + j, b + (j + 1) % n, a + (j + 1) % n)]
        self.brut(np.hstack([self._pts(P), np.zeros((len(P), 2)), np.array(C)]), T)

    def nappe(self, xs, ys, couleur):
        """Grille lisse : couleur(x, y) à chaque nœud (ciels, brumes)."""
        X, Y = np.meshgrid(xs, ys)
        P = np.stack([X.ravel(), Y.ravel()], 1)
        C = np.array([couleur(x, y) for x, y in P])
        nx, k = len(xs), []
        for j in range(len(ys) - 1):
            a = np.arange(nx - 1) + j * nx
            k += [np.stack([a, a + 1, a + nx + 1], 1), np.stack([a, a + nx + 1, a + nx], 1)]
        self.brut(np.hstack([self._pts(P), np.zeros((len(P), 2)), C]), np.vstack(k))

    def tout(self):
        if not self.v:
            return np.zeros((0, 8), np.float32), np.zeros((0, 3), np.int64)
        return np.vstack(self.v), np.vstack(self.i)
