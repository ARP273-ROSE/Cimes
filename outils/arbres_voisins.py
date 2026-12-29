#!/usr/bin/env python3
"""Forêt des versants suisses et italiens, là où le pack haute définition d'une station n'a pas d'arbres : écrit
RELEVE/moteur/arbres_voisins.pnhd, annexe du paquet de station (même format que arbres.pnhd : pack_hd_station.FORMAT_ARBRES).
Le pack, déjà chez les joueurs, n'est pas touché.

  arbres_voisins.py RELEVE CACHE swissTLM3D.gdb [--pack=DOSSIER]     (--pack : arbres.pnhd du pack, jamais doublés)

Suisse : un arbre par sommet du modèle de surface swissSURFACE3D Raster (0,5 m, réduit à 1 m) moins swissALTI3D (2 m), dans les
bois et bosquets de swissTLM3D ou en couvert serré. Hauteurs MESURÉES. « © swisstopo », données ouvertes.
Vallée d'Aoste : sommets du modèle de surface de 2005-2008 moins le terrain, à 2 m, en couvert serré. Hauteurs MESURÉES à cette
date ; à 2 m, deux arbres voisins n'en font souvent qu'un. CC BY 4.0 (mention : lieux_voisins.CREDITS).
Piémont : bois de la base BDTRE ; ni place ni hauteur d'arbre n'y sont données : semis et hauteurs ESTIMÉS. CC BY 4.0.
Rien sur une piste, un itinéraire, une route, une voie ferrée ou un bâtiment du jeu ; les lignes de remontées sont dégagées par le
moteur, comme pour les arbres du pack. Demande numpy, scipy, shapely, pyproj, tifffile, fiona et zstandard."""
import glob
import json
import os
import struct
import sys
import time
import zipfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lieux_voisins as L  # noqa: E402
import pack_hd_station as P  # noqa: E402

BLOC, MARGE = 1000, 24          # m
ALT_MAXI = 2350.0          # m : au-delà, un « sommet » est un bloc ou un ressaut de falaise
BOIS_TLM = (6, 12, 13, 14)          # buissons, forêt, forêt claire, bosquet (swissTLM3D, TLM_BODENBEDECKUNG)
MARGES = {'piste': 7.0, 'itineraire': 3.0, 'route': 2.5, 'batiment': 2.5, 'voie': 4.0}          # m, du tronc


def sommets(mnh, pas, serre=None):
    """Lignes, colonnes et hauteurs des sommets d'arbres d'un modèle de hauteur (maille `pas`, nan admis)."""
    from scipy import ndimage
    m = np.where(np.isfinite(mnh) & (mnh > 0) & (mnh < 55), mnh, 0).astype('f4')
    s = ndimage.gaussian_filter(m, 1.2 if pas <= 1 else 0.5)
    n = 5 if pas <= 1 else 3
    pics = (s == ndimage.maximum_filter(s, size=n)) & (s > 2.5)
    pics &= (s - ndimage.uniform_filter(s, size=2 * n - 1)) > 0.35          # (un toit est plat)
    dense = ndimage.uniform_filter((m > 3).astype('f4'), size=int(41 / pas) | 1) > 0.30
    pics &= dense if serre is None else (dense | serre)
    i, j = np.nonzero(pics)
    return i, j, m[i, j]


class Obstacles:
    """Ce qui écarte un tronc, dans le repère du jeu."""

    def __init__(self, releve):
        import shapely
        from shapely.geometry import LineString, Polygon
        g = []
        for p in json.load(open(os.path.join(releve, 'moteur', 'pistes.json'), encoding='utf-8')):
            if len(p[2]) >= 4:
                g.append(LineString(list(zip(p[2][::2], p[2][1::2]))).buffer(MARGES['itineraire' if p[1] == 5 else 'piste']))
        d = open(os.path.join(releve, 'moteur', 'decor.bin'), 'rb').read()
        _, _, nb, nr, _ = struct.unpack_from('<4sIIII', d)
        o = 20
        for _ in range(nb):
            g.append(Polygon(L.suite_lue(d, o + 6, d[o])).buffer(MARGES['batiment']))
            o += 14 + 4 * (d[o] - 1)
        for _ in range(nr):
            n, large = struct.unpack_from('<HB', d, o)
            g.append(LineString(L.suite_lue(d, o + 4, n)).buffer(large / 10 + MARGES['route']))
            o += 12 + 4 * (n - 1)
        v = L.voies_ferrees(releve, MARGES['voie'])
        g += list(getattr(v, 'geoms', [v])) if v is not None else []
        self.arbre, self.shapely = shapely.STRtree(g), shapely

    def libres(self, x, z):
        r = np.ones(len(x), bool)
        if len(x):
            r[np.unique(self.arbre.query(self.shapely.points(x, z), predicate='intersects')[0])] = False
        return r


def lire_arbres(f):
    """[(x, z, h)] d'un fichier d'arbres, en un tableau n × 3."""
    import zstandard
    b = open(f, 'rb').read()
    _, _, x0, z0, c, n = struct.unpack_from('<4sIddfI', b)
    dt, out = np.dtype([('x', '<u2'), ('z', '<u2'), ('h', 'u1'), ('r', 'u1'), ('e', 'u1')]), [np.zeros((0, 3))]
    for k in range(n):
        cx, cz, nb, of, t = struct.unpack_from('<HHIQI', b, 32 + 20 * k)
        a = np.frombuffer(zstandard.ZstdDecompressor().decompress(b[32 + 20 * n + of:32 + 20 * n + of + t], max_output_size=nb * 7), dt)
        out.append(np.column_stack([x0 + (cx + a['x'] / 65535) * c, z0 + (cz + a['z'] / 65535) * c, a['h'] * 0.25]))
    return np.concatenate(out)


def second(ux, uz, q, r):
    """Écart (x, z) du second arbre que le moteur ajoute près de chaque arbre de 8 m et plus (relief_hd.cpp, ReliefHD::foret :
    même tirage, tiré de la position enregistrée et du rang dans la case)."""
    g = (ux.astype('u4') * np.uint32(2654435761)) ^ (uz.astype('u4') * np.uint32(40503)) ^ q.astype('u4')
    g = (g ^ (g >> np.uint32(13))) * np.uint32(2654435761) + np.uint32(7)
    ang = (g % np.uint32(628)) * 0.01
    d = np.maximum(r * 0.125, 0.6) * (1.6 + ((g >> np.uint32(10)) % np.uint32(100)) * 0.012)
    return np.cos(ang) * d, np.sin(ang) * d


def ecrire(sortie, a, x0, z0, libres=None):
    """`libres(x, z)` : le second arbre ajouté par le moteur doit l'être aussi. Sinon le premier bouge de quelques millimètres,
    ce qui rebat le tirage ; en dernier recours il est ôté (hauteur nulle : le moteur le saute)."""
    import zstandard
    cc, index, corps, off = zstandard.ZstdCompressor(level=19), [], [], 0
    cx, cz = ((a[:, 0] - x0) // 250).astype('i8'), ((a[:, 1] - z0) // 250).astype('i8')
    cle = cz * 100000 + cx
    ordre = np.lexsort((a[:, 0], cle))
    a, cle = a[ordre], cle[ordre]
    for u, i, n in zip(*np.unique(cle, return_index=True, return_counts=True)):
        q, x, z = a[i:i + n], u % 100000, u // 100000
        r = np.zeros(n, dtype=[('x', '<u2'), ('z', '<u2'), ('h', 'u1'), ('r', 'u1'), ('e', 'u1')])
        r['x'] = np.clip((q[:, 0] - x0 - x * 250.0) / 250.0 * 65535.0, 0, 65535)
        r['z'] = np.clip((q[:, 1] - z0 - z * 250.0) / 250.0 * 65535.0, 0, 65535)
        r['h'] = np.clip(q[:, 2] * 4.0, 0, 255)
        r['r'] = np.clip((0.6 + 0.15 * q[:, 2]) * 10.0, 0, 255)
        reste, rang = np.nonzero(r['h'] >= 32)[0] if libres else np.zeros(0, int), np.arange(n)
        depart = r['x'].astype(int)
        for essai in range(1, 81):
            if not len(reste):
                break
            p = r[reste]
            dx, dz = second(p['x'], p['z'], rang[reste], p['r'].astype(float))
            reste = reste[~libres(x0 + (x + p['x'] / 65535) * 250.0 + dx, z0 + (z + p['z'] / 65535) * 250.0 + dz)]
            r['x'][reste] = np.where(depart[reste] < 32768, depart[reste] + essai, depart[reste] - essai)
        r['h'][reste] = 0
        d = cc.compress(r.tobytes())
        index.append(struct.pack('<HHIQI', int(x), int(z), int(n), off, len(d)))
        corps.append(d)
        off += len(d)
    with open(sortie + '.tmp', 'wb') as s:
        s.write(struct.pack('<4sIddfI', b'PNAB', 1, x0, z0, 250.0, len(index)) + b''.join(index) + b''.join(corps))
    os.replace(sortie + '.tmp', sortie)


class Suisse(L.LieuSuisse):
    pas = 1.0

    def __init__(self, station, cache, tlm, bornes):
        super().__init__(station, cache)
        import fiona
        import shapely
        from pyproj import Transformer
        from shapely.geometry import shape
        self.pas = 1.0
        v = Transformer.from_crs(4326, 2056, always_xy=True)
        o, s, e, n = self.bornes(*bornes)
        a, b = v.transform([o, e, o, e], [s, s, n, n])
        with fiona.open(tlm, layer='TLM_BODENBEDECKUNG') as c:
            self.bois = [shapely.force_2d(shape(q['geometry'])) for q in c.filter(bbox=(min(a), min(b), max(a), max(b)))
                         if q['properties']['OBJEKTART'] in BOIS_TLM and q['geometry'] is not None]
        self.arbre, self.manque = shapely.STRtree(self.bois), 0

    def dalle(self, coll, e, n, maille):
        """Dalle d'un kilomètre, l'année la plus récente ; None si elle n'existe pas (hors de Suisse)."""
        import tifffile
        nom, cle = coll.replace('ch.swisstopo.', ''), '%d-%d' % (e, n)
        f = os.path.join(self.cache, 'arbres_' + nom, '%s_%g.tif' % (cle, maille))
        if not os.path.exists(f):
            if os.path.exists(f + '.absent'):
                return None
            for an in range(time.gmtime().tm_year, 2016, -1):
                q = '%s_%d_%s' % (nom, an, cle)
                u = 'https://data.geo.admin.ch/%s/%s/%s_%g_2056_5728.tif' % (coll, q, q, maille)
                if L.existe(u):
                    L.garder(f, u)
                    break
            else:
                os.makedirs(os.path.dirname(f), exist_ok=True)
                open(f + '.absent', 'w').close()
                return None
        a = tifffile.imread(f).astype('f4')
        a[(a < -100) | (a > 5000)] = np.nan
        return a

    def bloc(self, x0, z0, n):
        """(hauteur au-dessus du sol, sol, masque de bois), à 1 m ; None sans bois suisse dans le bloc."""
        import shapely
        from shapely.geometry import box
        e, no = self.grille(2056, x0, z0, n)
        cadre = box(e.min(), no.min(), e.max(), no.max())
        bois = [self.bois[i] for i in self.arbre.query(cadre, predicate='intersects')]
        if not bois:
            return None
        dalles = [((i * 1e3, j * 1e3, 1e3, 1e3), (i, j)) for i in range(int(e.min() // 1000), int(e.max() // 1000) + 1)
                  for j in range(int(no.min() // 1000), int(no.max() // 1000) + 1)]

        def surface(c):
            a = self.dalle('ch.swisstopo.swisssurface3d-raster', *c, 0.5)
            return None if a is None or a.shape != (2000, 2000) else a.reshape(1000, 2, 1000, 2).max(axis=(1, 3))
        sol = L._poser(e, no, dalles, lambda c: self.dalle('ch.swisstopo.swissalti3d', *c, 2.0), 2.0)
        haut = L._poser(e, no, dalles, surface, 1.0)
        k = slice(None, None, 4)
        m = shapely.contains_xy(shapely.union_all([shapely.make_valid(q.intersection(cadre)) for q in map(shapely.make_valid, bois)]), e[k, k], no[k, k])
        return haut - sol, sol, np.kron(m, np.ones((4, 4), bool))[:n, :n]


def semis_piemont(lieu, x0, z0, x1, z1, sol):
    """Arbres ESTIMÉS dans les bois de la base BDTRE : semis à 11 m bousculé (densité des bois mesurés à côté, en Vallée d'Aoste) ; 9 à 20 m de haut, moins à l'approche de 2 100 m."""
    import fiona
    import shapely
    from pyproj import Transformer
    from shapely.geometry import shape
    v, alea, out = Transformer.from_crs(32632, 4326, always_xy=True), np.random.default_rng(7), [np.zeros((0, 3))]
    for zp in sorted(glob.glob(os.path.join(lieu.dossier, '*.zip'))):
        with zipfile.ZipFile(zp) as z:
            noms = [q for q in z.namelist() if q.endswith('.shp') and ('/bosco_' in q or '/ps_inc_' in q)]
        for nom in noms:
            with fiona.open('/vsizip/%s/%s' % (zp, nom)) as c:
                for q in c:
                    p = q['properties']
                    t = p.get('BOSCO_TY') or p.get('PS_INC_TY') or ''
                    if q['geometry'] is None or not (t.startswith('boschi') or t in ('Non conosciuto', 'pascolo arborato')):
                        continue
                    g = shapely.transform(shapely.force_2d(shape(q['geometry'])),
                                          lambda a: np.column_stack(lieu.jeu(*v.transform(a[:, 0], a[:, 1])[::-1])))
                    g = shapely.make_valid(g)
                    a, b, c2, d = g.bounds
                    e = 11.0 if t != 'pascolo arborato' else 30.0
                    gx, gz = np.meshgrid(np.arange(max(a, x0), min(c2, x1), e), np.arange(max(b, z0), min(d, z1), e))
                    if not gx.size:
                        continue
                    x = gx.ravel() + alea.uniform(-0.45 * e, 0.45 * e, gx.size)
                    z = gz.ravel() + alea.uniform(-0.45 * e, 0.45 * e, gx.size)
                    k = shapely.contains_xy(g, x, z) & (alea.random(gx.size) < 0.85)
                    x, z = x[k], z[k]
                    y = sol(x, z)
                    h = alea.uniform(9, 20, len(x)) * np.clip((2250 - y) / 550, 0.25, 1.0)
                    k = y < 2200
                    out.append(np.column_stack([x, z, h])[k])
    return np.concatenate(out)


def main(args):
    from scipy import ndimage
    from scipy.spatial import cKDTree
    opts = dict(a[2:].split('=', 1) for a in args if a.startswith('--') and '=' in a)
    releve, cache, tlm = [a for a in args if not a.startswith('--')]
    station = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    P.regler(releve)
    x0, z0, x1, z1 = P.X0, P.Z0, P.X1, P.Z1
    ch, it, pie = Suisse(station, cache, tlm, (x0, z0, x1, z1)), L.LieuAoste(station, cache), L.LieuPiemont(station, cache)
    it.pas, pie.releve, alea = 2.0, releve, np.random.default_rng(3)
    li = {'ch': [np.zeros((0, 3))], 'it': [np.zeros((0, 3))]}
    for bz in np.arange(z0, z1, BLOC):
        for bx in np.arange(x0, x1, BLOC):
            a, b, n = bx - MARGE, bz - MARGE, BLOC + 2 * MARGE
            r = ch.bloc(a, b, n)
            suisse = None
            if r is not None and np.isfinite(r[0]).any():
                suisse = np.isfinite(r[0])
                i, j, h = sommets(r[0], 1.0, r[2])
                k = (r[1][i, j] < ALT_MAXI) & (i >= MARGE) & (i < MARGE + BLOC) & (j >= MARGE) & (j < MARGE + BLOC)
                li['ch'].append(np.column_stack([a + j[k] + 0.5, b + i[k] + 0.5, h[k]]))
            sol = it.couche('mnt', a, b, n // 2)
            if np.isfinite(sol).any() and np.nanmin(sol) < ALT_MAXI:
                mnh = it.couche('mns', a, b, n // 2) - sol
                gz, gx = np.gradient(sol, 2.0)
                mnh[np.hypot(gx, gz) > 1.5] = np.nan          # (falaise : l'écart des deux modèles n'y est pas un arbre)
                if suisse is not None:
                    mnh[suisse[1::2, 1::2]] = np.nan
                i, j, h = sommets(mnh, 2.0)
                m2 = MARGE // 2
                k = (sol[i, j] < ALT_MAXI) & (i >= m2) & (i < m2 + BLOC // 2) & (j >= m2) & (j < m2 + BLOC // 2)
                u = alea.uniform(-0.9, 0.9, (2, int(k.sum())))          # (maille de 2 m : rangées cassées)
                li['it'].append(np.column_stack([a + 2 * j[k] + 1 + u[0], b + 2 * i[k] + 1 + u[1], h[k]]))
        print('%.0f / %.0f :' % (bz - z0, z1 - z0), {k: sum(map(len, v)) for k, v in li.items()}, flush=True)
    g = json.load(open(os.path.join(releve, 'relief.grille')))
    alt = np.fromfile(os.path.join(releve, 'relief.f32'), '<f4').reshape(int(g['nz']), int(g['nx']))
    li['pie'] = [semis_piemont(pie, x0, z0, x1, z1, lambda x, z: ndimage.map_coordinates(
        alt, [(z - g['z0']) / g['pas'], (x - g['x0']) / g['pas']], order=1, mode='nearest'))]
    pack = lire_arbres(os.path.join(opts['pack'], 'arbres.pnhd')) if 'pack' in opts and os.path.exists(os.path.join(opts['pack'], 'arbres.pnhd')) else None
    obst, garde, deja = Obstacles(releve), {}, cKDTree(pack[:, :2]) if pack is not None else None
    for k, v in li.items():
        a = np.concatenate(v)
        a = a[(a[:, 0] > x0) & (a[:, 0] < x1) & (a[:, 1] > z0) & (a[:, 1] < z1)]
        ok = obst.libres(a[:, 0], a[:, 1])
        if deja is not None and len(a):
            ok &= deja.query(a[:, :2], distance_upper_bound=10.0)[0] > 10.0
        if k == 'pie' and garde['it'].size and len(a):          # (limite des deux régions)
            ok &= cKDTree(garde['it'][:, :2]).query(a[:, :2], distance_upper_bound=10.0)[0] > 10.0
        garde[k] = a[ok]
        print('%s : %d arbres, %d écartés ; hauteur médiane %.1f m' % (k, ok.sum(), len(a) - ok.sum(), np.median(a[ok, 2]) if ok.any() else 0))
    f = os.path.join(releve, 'moteur', 'arbres_voisins.pnhd')
    ecrire(f, np.concatenate(list(garde.values())), x0, z0, obst.libres)
    L.crediter(releve, [k for k in garde if len(garde[k])])
    print('%d arbres, %d Ko' % (sum(map(len, garde.values())), os.path.getsize(f) >> 10))


if __name__ == '__main__':
    main(sys.argv[1:])
