"""Montagnes de l'écran de chargement : de vrais reliefs (hauteur sur une grille), facettés, éclairés par la lune."""
import ctypes
import math

import numpy as np

LUNE = (985.0, 118.0)


def bruit(x, z, graine):
    """Bruit de gradient 2D, environ −1..1."""
    xi, zi = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64)
    fx, fz = x - xi, z - zi

    def g(i, j, dx, dz):
        h = (i * 374761393 + j * 668265263 + graine * 144665) & 0xffffffff
        h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
        a = (h ^ (h >> 16)) / 4294967296.0 * math.tau
        return np.cos(a) * dx + np.sin(a) * dz
    u, w = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fz * fz * fz * (fz * (fz * 6 - 15) + 10)
    a = g(xi, zi, fx, fz) * (1 - u) + g(xi + 1, zi, fx - 1, fz) * u
    b = g(xi, zi + 1, fx, fz - 1) * (1 - u) + g(xi + 1, zi + 1, fx - 1, fz - 1) * u
    return 1.5 * (a * (1 - w) + b * w)


def crete(x, z, graine, octaves=4):
    """Bruit « en arêtes » (0..1) : crêtes vives, couloirs entre elles."""
    s, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + amp * (1.0 - np.abs(bruit(x * 2.03 ** o, z * 2.03 ** o, graine + 17 * o))) ** 2
        tot += amp
        amp *= 0.5
    return s / tot


def aretes(X, Z, lignes):
    """Relief fait d'arêtes : [(x, hauteur, z)…], pente des flancs ; on garde partout la plus haute."""
    H = np.full(X.shape, -1e9)
    for pts, pente in lignes:
        for (x0, h0, z0), (x1, h1, z1) in zip(pts, pts[1:]):
            dx, dz = x1 - x0, z1 - z0
            t = np.clip(((X - x0) * dx + (Z - z0) * dz) / max(dx * dx + dz * dz, 1e-9), 0, 1)
            d = np.hypot(X - x0 - t * dx, Z - z0 - t * dz)
            H = np.maximum(H, h0 + (h1 - h0) * t - pente * d ** 0.94 * 1.25)
    return H


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def m3(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def h3(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def grille(x0, x1, dx, z0, z1, dz, graine):
    r = np.random.default_rng(graine)
    xs, zs = np.arange(x0, x1 + dx, dx), np.arange(z0, z1 + dz, dz)
    X, Z = np.meshgrid(xs, zs)
    X, Z = X + 0.0, Z + 0.0
    X[:, 1:-1] += r.uniform(-0.33, 0.33, X[:, 1:-1].shape) * dx
    X[1::2] += dx * 0.5
    Z[1:-1] += r.uniform(-0.33, 0.33, Z[1:-1].shape) * dz
    return X, Z


def facettes(couche, X, Z, H, y0, incl, teinte, seuil=0.10, face=420.0, bosse=1.0, zoom=2.0, ras=None, doux=0.6, sigma=1.3, bas=1e9):
    """Pose un relief en facettes. teinte(x, y, h, pente, eclat, creux, alea) → (n, 3)."""
    nz, nx = X.shape
    Y = y0 - H + incl * Z
    k = np.arange(nz * nx).reshape(nz, nx)
    a, b, c, d = k[:-1, :-1], k[:-1, 1:], k[1:, :-1], k[1:, 1:]
    h = H.ravel()
    # diagonale la plus plate : les arêtes du relief tombent sur les bords des facettes
    diag = np.abs(h[a] - h[d]) < np.abs(h[b] - h[c])
    t1 = np.where(diag[..., None], np.stack([a, b, d], -1), np.stack([a, b, c], -1))
    t2 = np.where(diag[..., None], np.stack([a, d, c], -1), np.stack([b, d, c], -1))
    T = np.stack([t1, t2], 2).reshape(-1, 3)                   # rangées de l'arrière vers l'avant
    P3 = np.stack([X.ravel(), h * bosse, Z.ravel()], 1)
    n = np.cross(P3[T[:, 2]] - P3[T[:, 0]], P3[T[:, 1]] - P3[T[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    n *= np.sign(n[:, 1:2] + 1e-12)
    # (éclairage : la facette, tempérée par la forme d'ensemble — sinon le versant devient un semis de confettis)
    from scipy.ndimage import gaussian_filter
    G = gaussian_filter(H, sigma) * bosse
    gx = np.gradient(G, axis=1) / np.maximum(np.gradient(X, axis=1), 1e-3)
    gz = np.gradient(G, axis=0) / np.maximum(np.gradient(Z, axis=0), 1e-3)
    ns = np.stack([-gx.ravel(), np.ones(nx * nz), -gz.ravel()], 1)[T].mean(1)
    ns /= np.linalg.norm(ns, axis=1, keepdims=True)
    n = n * (1 - doux) + ns * doux
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    S = np.stack([X.ravel(), Y.ravel()], 1)
    A = 0.5 * ((S[T[:, 1], 0] - S[T[:, 0], 0]) * (S[T[:, 2], 1] - S[T[:, 0], 1]) - (S[T[:, 1], 1] - S[T[:, 0], 1]) * (S[T[:, 2], 0] - S[T[:, 0], 0]))
    ctr = S[T].mean(1)
    L = np.stack([LUNE[0] - ctr[:, 0], ctr[:, 1] - LUNE[1] + 60.0, np.full(len(T), face)], 1)
    L /= np.linalg.norm(L, axis=1, keepdims=True)
    eclat = np.clip((n * L).sum(1), 0, 1)
    creux = ((H - gaussian_filter(H, 2.5)) / 14.0).ravel()[T].mean(1)
    al = np.random.default_rng(5).uniform(-1, 1, len(T))
    col = np.clip(teinte(ctr[:, 0], ctr[:, 1], h[T].mean(1), n, eclat, creux, al), 0, 1)
    devant = (A > 1e-4) & (S[T, 1].min(1) < bas)       # (sous `bas`, le premier plan recouvre tout)
    # facettes cachées : retirées (tampon d'identifiants à `zoom` points par unité)
    ox, oy = S[:, 0].min(), S[:, 1].min()
    W, Hh = int((S[:, 0].max() - ox) * zoom) + 2, int((S[:, 1].max() - oy) * zoom) + 2
    v = np.zeros((len(S), 6), np.float32)
    v[:, :2] = (S - (ox, oy)) * zoom
    ids = np.full((Hh, W), -1, np.int32)
    Tv = np.where(devant)[0]
    ix = T[Tv].astype(np.int32).copy()
    ras.ras(None, W, Hh, v.ctypes.data_as(ctypes.c_void_p), ix.ctypes.data_as(ctypes.c_void_p), len(ix), ids.ctypes.data_as(ctypes.c_void_p), 0)
    vus = np.zeros(len(Tv), bool)
    u = np.unique(ids)
    vus[u[u >= 0]] = True
    garde = Tv[vus]
    # franges : silhouettes et bords très contrastés
    lum = col @ (0.3, 0.6, 0.1)
    cote = {}
    for t in Tv:
        q = T[t]
        for e in range(3):
            cote.setdefault((min(q[e], q[(e + 1) % 3]), max(q[e], q[(e + 1) % 3])), []).append(t)
    V, I, m = [], [], 0
    for t in garde:
        q = T[t]
        p, cc = S[q], col[t]
        V += [(p[e, 0], p[e, 1], 0, 0, *cc, 1) for e in range(3)]
        base = m
        I.append((m, m + 1, m + 2))
        m += 3
        for e in range(3):
            i, j = q[e], q[(e + 1) % 3]
            vois = [o for o in cote[(min(i, j), max(i, j))] if o != t]
            if vois and (vois[0] > t or abs(lum[vois[0]] - lum[t]) < seuil):
                continue
            tx, ty = S[j] - S[i]
            l = math.hypot(tx, ty) or 1.0
            ux, uy = ty / l, -tx / l
            V += [(S[i, 0], S[i, 1], ux, uy, *cc, 0), (S[j, 0], S[j, 1], ux, uy, *cc, 0)]
            I += [(base + e, m, m + 1), (base + e, m + 1, base + (e + 1) % 3)]
            m += 2
    couche.brut(np.array(V), np.array(I))
    return S, Y
