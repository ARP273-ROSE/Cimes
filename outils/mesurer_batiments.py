#!/usr/bin/env python3
"""Écart entre les bâtiments du jeu et le relevé LiDAR, avant (decor.bin) et après (batiments.bin).

    python outils/mesurer_batiments.py RELEVE CACHE [--detail]

Pour chaque bâtiment d'une zone de batiments.bin : écart vertical médian et au neuvième décile entre le toit du jeu
(sans la neige) et le modèle de surface au demi-mètre, sur les mailles de l'emprise. Le toit de decor.bin est refait ici
comme DecorPC le dessine (toit plat, ou deux pans selon la plus grande dimension). CACHE : celui de batiments_releves.py.
"""
import json
import math
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import batiments_releves as B  # noqa: E402
import volumes_batiments as V  # noqa: E402

LIEUX_IMMEUBLES = True          # (zone de caractère 3 dans DecorPC : tout sauf les chalets a un toit plat)


def lire_decor(f):
    b = open(f, 'rb').read()
    assert b[:4] == b'PNDC'
    o, out = 20, []
    for _ in range(struct.unpack_from('<I', b, 8)[0]):
        n, st, hm, ht, x, z = struct.unpack_from('<BBHHii', b, o)
        o += 14
        p = [(x / 10, z / 10)]
        for _ in range(n - 1):
            dx, dz = struct.unpack_from('<hh', b, o)
            o += 4
            x, z = x + dx, z + dz
            p.append((x / 10, z / 10))
        out.append((p, st, hm / 10, ht / 10))
    return out


def lire_releves(f):
    b = open(f, 'rb').read()
    assert b[:4] == b'PNBR'
    nz, nb = struct.unpack_from('<II', b, 8)
    o, zones, bats = 16, [], []
    for _ in range(nz):
        zones.append(tuple(v / 10 for v in struct.unpack_from('<iiI', b, o)))
        o += 12
    for _ in range(nb):
        nc = b[o]
        niv, x0, z0 = struct.unpack_from('<hii', b, o + 28)
        o += 40
        corps = []
        for _ in range(nc):
            n, _, h, a, c = struct.unpack_from('<BBhhh', b, o)
            o += 8
            d = struct.unpack_from('<%dh' % (2 * n), b, o)
            o += 5 * n
            corps.append(([((x0 + d[2 * k]) / 10, (z0 + d[2 * k + 1]) / 10) for k in range(n)], h / 100, a / 1000, c / 1000))
        bats.append((x0 / 10, z0 / 10, corps))
    return zones, bats


def toit_decor(p, st, hm, ht, sol):
    """Hauteur du toit (altitude) en tout point, comme DecorPC._batiment."""
    c = np.array(p)
    e = np.roll(c, -1, 0) - c
    k = int(np.argmax(np.hypot(e[:, 0], e[:, 1])))
    ax = e[k] / max(np.hypot(*e[k]), 1e-6)
    nr = np.array([-ax[1], ax[0]])
    if np.ptp(c @ nr) > np.ptp(c @ ax):
        ax, nr = nr, -ax
    lon, lar = np.ptp(c @ ax) / 2, np.ptp(c @ nr) / 2
    ym, yM = min(sol), max(sol)
    y1 = max(ym + hm, yM + (2.4 if st == 0 else 2.8))
    if st in (0, 4) and V.Polygon(p).area > 0.72 * 4 * lon * lar and lar < 11.0:
        ht = min(max(ht, 0.45 * lar), 0.62 * lar)
        m = (np.max(c @ nr) + np.min(c @ nr)) / 2
        return lambda x, z: y1 + ht * (1 - np.abs(x * nr[0] + z * nr[1] - m) / lar)
    return lambda x, z: np.full(np.shape(x), y1 + 0.26)


def main(args):
    detail = '--detail' in args
    releve, cache = [a for a in args if not a.startswith('--')]
    station = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    lieu = B.Lieu(station, cache)
    zones, bats = lire_releves(os.path.join(releve, 'moteur', 'batiments.bin'))
    decor = lire_decor(os.path.join(releve, 'moteur', 'decor.bin'))
    lignes = []
    for x, z, r in zones:
        cote = 2 * int(math.ceil((r + 40.0) / 50.0)) * 50
        x0, z0, n = math.floor(x - cote / 2), math.floor(z - cote / 2), int(cote / B.PAS)
        mns, mnt = lieu.couche('mns', x0, z0, n), lieu.couche('mnt', x0, z0, n)

        def a(t, px, pz):
            return t[np.clip(((np.asarray(pz) - z0) / B.PAS).astype(int), 0, n - 1), np.clip(((np.asarray(px) - x0) / B.PAS).astype(int), 0, n - 1)]

        vieux = [(V.Polygon(p).buffer(0), p, st, hm, ht) for p, st, hm, ht in decor if math.dist(p[0], (x, z)) < r + 100]
        arbre = V.shapely.STRtree([v[0] for v in vieux])
        for bx, bz, corps in bats:
            if math.dist((bx, bz), (x, z)) > r:
                continue
            tout = V.unary_union([V.Polygon(c[0]).buffer(0.02) for c in corps])
            b = tout.bounds
            gx, gz = np.meshgrid(np.arange(b[0], b[2], 0.5), np.arange(b[1], b[3], 0.5))
            gx, gz = gx.ravel(), gz.ravel()
            i = V._dans(tout.buffer(-0.5), gx, gz)
            gx, gz = gx[i], gz[i]
            if len(gx) < 8:
                continue
            vrai = a(mns, gx, gz)
            sol = np.concatenate([a(mnt, *np.array(c[0]).T) for c in corps]).mean()
            neuf = np.full(len(gx), np.nan)
            for p, h, pa, pb in corps:
                j = V._dans(V.Polygon(p), gx, gz)
                neuf[j] = sol + h + pa * (gx[j] - bx) + pb * (gz[j] - bz)
            anc = np.full(len(gx), np.nan)
            for k in arbre.query(tout):
                q, p, st, hm, ht = vieux[k]
                j = V._dans(q, gx, gz)
                if j.any():
                    anc[j] = np.fmax(anc[j], toit_decor(p, st, hm, ht, a(mnt, *np.array(p).T))(gx[j], gz[j]))
            en, ea = np.abs(neuf - vrai), np.abs(anc - vrai)
            manque = float(np.isnan(anc).mean())
            f = lambda e: (float(np.nanmedian(e)), float(np.nanpercentile(e, 90))) if np.isfinite(e).any() else (math.nan, math.nan)
            # (plus haut point : ce qui se voit de loin)
            lignes.append((bx, bz, tout.area, *f(ea), *f(en), manque, float(np.nanpercentile(anc, 98) - np.percentile(vrai, 98)) if manque < 1 else math.nan,
                           float(np.nanpercentile(neuf, 98) - np.percentile(vrai, 98))))
    t = np.array(lignes)
    ok = np.isfinite(t[:, 3])
    print('%d bâtiments mesurés (%d absents de l’ancien décor)' % (len(t), (~ok).sum()))
    for nom, k in (('avant', 3), ('après', 5)):
        m, d = t[ok, k], t[ok, k + 1]
        print('%s : écart de toit médian %.2f m ; neuvième décile du bâtiment : médiane %.2f m ; bâtiments à plus de 1 m : %d %%, à plus de 3 m : %d %% ; pire médiane %.1f m'
              % (nom, np.median(m), np.median(d), 100 * (m > 1).mean(), 100 * (m > 3).mean(), m.max()))
    for nom, k in (('avant', 8), ('après', 9)):
        e = np.abs(t[ok, k])
        print('%s : hauteur du point haut : écart médian %.2f m, à plus de 2 m : %d %%, pire %.1f m' % (nom, np.median(e), 100 * (e > 2).mean(), e.max()))
    if detail:
        for k in (3, 5):
            for l in t[ok][np.argsort(-t[ok, k])][:12]:
                print('  x %.0f z %.0f  %.0f m²  avant %.1f / %.1f  après %.1f / %.1f' % tuple(l[:7]))


if __name__ == '__main__':
    main(sys.argv[1:])
