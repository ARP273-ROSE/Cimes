#!/usr/bin/env python3
"""Hauteur réelle des câbles et des pylônes d'une remontée, lue sur la hauteur de végétation du lidar (IGN, 1 m).

  cables_lidar.py RELEVE DOSSIER CLÉ [CLÉ …] [--profil]

DOSSIER : dossier de travail de pack_hd_station.py (tuiles « mnh » et « mnt »). Le lidar compte les câbles, les véhicules
et les pylônes comme de la végétation. Le long de chaque voie (±1 m), cherchée à l'écart de l'axe de la carte qui en voit
le plus, et loin de tout arbre voisin : hauteur au-dessus du sol nu, altitude, tous les mètres où le câble a renvoyé.
Par pylône de la fiche : hauteur la plus forte à ±6 m en long (tête, coiffe et passerelle comprises : 1 à 3 m au-dessus
du câble) et hauteur médiane du câble à ±15 m. Rien si le lidar n'a rien vu, ou s'il date d'avant la remontée."""
import json
import math
import os
import sys

import numpy as np

import pack_hd_station as P


class Tuiles:
    def __init__(self, dossier, nom):
        self.d, self.nom, self.t = dossier, nom, {}

    def lire(self, x, z):
        j = np.rint((x - P.X0) / P.PX).astype(int)
        i = np.rint((z - P.Z0) / P.PZ).astype(int)
        o = np.full(x.shape, np.nan)
        for k in {(a // P.T * P.T, b // P.T * P.T) for a, b in zip(i.ravel(), j.ravel()) if 0 <= a < P.NI and 0 <= b < P.NJ}:
            if k not in self.t:
                f = os.path.join(self.d, self.nom, '%05d_%05d.bin' % k)
                h, w = min(P.T, P.NI - k[0]), min(P.T, P.NJ - k[1])
                self.t[k] = np.memmap(f, '<f4', 'r', shape=(h, w)) if os.path.exists(f) and os.path.getsize(f) == h * w * 4 else None
            if self.t[k] is not None:
                m = (i // P.T * P.T == k[0]) & (j // P.T * P.T == k[1]) & (i >= 0) & (j >= 0) & (i < P.NI) & (j < P.NJ)
                o[m] = self.t[k][i[m] - k[0], j[m] - k[1]]
        return o


def mesurer(releve, cle, mnh, mnt):
    lg = json.load(open(os.path.join(releve, cle + '.json'), encoding='utf-8'))
    ga, gb = ([(p[1] - P.LON_O) * P.M_LON, -(p[0] - P.LAT_O) * P.M_LAT] for p in (lg['aval'], lg['amont']))
    a, b = np.array(ga), np.array(gb)
    L = float(np.hypot(*(b - a)))
    u = (b - a) / L
    n = np.array([-u[1], u[0]])                       # (+x : à droite vers l'amont, repère de la ligne)
    d = np.arange(0.0, L + 0.5)
    lat = np.arange(-20.0, 21.0)
    X = a[0] + np.outer(d, np.full(lat.size, u[0])) + np.outer(np.ones(d.size), lat * n[0])
    Z = a[1] + np.outer(d, np.full(lat.size, u[1])) + np.outer(np.ones(d.size), lat * n[1])
    H, S = mnh.lire(X, Z), mnt.lire(X, Z)
    H = np.where((H < 0) | (H > 250), np.nan, H)
    v = float(lg.get('voie', 6.0)) / 2
    # un câble : plus de 3 m au-dessus de ses deux voisins à 3 m de part et d'autre
    H0 = np.nan_to_num(H)
    seul = np.zeros(H.shape, bool)
    seul[:, 3:-3] = (H0[:, 3:-3] > 4.0) & (H0[:, 3:-3] - np.maximum(H0[:, :-6], H0[:, 6:]) > 3.0)
    notes = {}
    for dx in np.arange(-6.0, 6.5, 1.0):
        k = [int(round(dx + s * v + 20)) for s in (-1, 1)]
        notes[dx] = int(seul[:, k[0]].sum() + seul[:, k[1]].sum())
    dx = max(notes, key=lambda q: (notes[q], -abs(q)))
    voies = []
    for s in (-1, 1):
        k = int(round(dx + s * v + 20))
        bande = np.where(seul[:, k - 1:k + 2], H0[:, k - 1:k + 2], 0.0)
        voies.append(bande.max(1))
    sol = S[:, 20]
    return {'lg': lg, 'L': L, 'd': d, 'dx': dx, 'vus': notes[dx], 'voies': voies, 'H': H0, 'sol': sol}


def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    if len(a) < 3:
        print(__doc__)
        return 2
    P.regler(a[0])
    mnh, mnt = Tuiles(a[1], 'mnh'), Tuiles(a[1], 'mnt')
    for cle in a[2:]:
        r = mesurer(a[0], cle, mnh, mnt)
        d = r['d']
        print('%s : %.0f m, %d points de câble, axe réel à %+.0f m de celui de la carte (à droite vers l\'amont)' % (cle, r['L'], r['vus'], r['dx']))
        c = int(round(r['dx'] + 20))
        for k, p in enumerate(r['lg'].get('pylones', [])):
            q = abs(d - p['d'])
            l = max(1, int(float(r['lg'].get('voie', 6.0)) / 2) + 2)
            tete = float(r['H'][q <= 6][:, max(0, c - l):c + l + 1].max()) if (q <= 6).any() else 0.0
            cab = [v[(q <= 15) & (v > 0)] for v in r['voies']]
            print('  P%-2d d=%6.0f tête %5.1f m   câble %s m   sol %.1f' % (k + 1, p['d'], tete,
                ' / '.join('%5.1f (%d)' % (np.median(x), x.size) if x.size else '   ?' for x in cab), r['sol'][np.argmin(q)]), end='')
            # (altitude du câble au droit du pylône : 85e centile des deux voies à ±8 m, ramenées au pylône par la pente
            # générale du terrain à ±40 m)
            w = q <= 40
            pente = np.polyfit(d[w], r['sol'][w], 1)[0] if np.isfinite(r['sol'][w]).all() and w.sum() > 10 else 0.0
            z = np.concatenate([(v + r['sol'] - pente * (d - p['d']))[(q <= 8) & (v > 0)] for v in r['voies']])
            print('   altitude du câble %s' % ('%.1f (%d)' % (np.percentile(z, 85), z.size) if z.size else '?'))
        if '--profil' in sys.argv:
            for m in range(0, int(r['L']), 10):
                q = (d >= m) & (d < m + 10)
                w = np.concatenate([(v + r['sol'])[q][v[q] > 0] for v in r['voies']])
                h = np.concatenate([v[q][v[q] > 0] for v in r['voies']])
                if w.size:
                    print('  d=%5d : câble à %.1f m du sol, altitude %.1f (%d)' % (m, np.median(h), np.median(w), w.size))
    return 0


if __name__ == '__main__':
    sys.exit(main())
