"""Bâtiments, routes et relevés laser hors de France, pour les outils de décor : Suisse (swisstopo, Office fédéral de la
statistique) et Vallée d'Aoste (Région autonome, OpenStreetMap). Mêmes méthodes que batiments_releves.Lieu.

Suisse : emprises et hauteurs de swissBUILDINGS3D 3.0, modèles de surface et de terrain au demi-mètre (swissSURFACE3D Raster,
swissALTI3D), photo aérienne SWISSIMAGE, routes de swissTLM3D (données ouvertes, « © swisstopo ») ; étages, usage et époque du
Registre fédéral des bâtiments (OFS), dont les adresses ne sont ni lues ni gardées.
Vallée d'Aoste : modèles de surface et de terrain de 2005 et 2008, à 2 m (0,5 m dans la vallée de la Doire), CC BY 4.0, mention
exigée : « Dati estratti dal Modello Digitale delle Superfici (DSM) della Regione Autonoma Valle d'Aosta » ; emprises
d'OpenStreetMap (ODbL).
Piémont : emprises, usages et hauteurs de la base régionale BDTRE 2024 (CC BY 4.0, un paquet par commune, voir PIEMONT) ; ni modèle
de surface ni photo : toits à deux pans ESTIMÉS. Routes d'OpenStreetMap. Demande numpy, scipy, shapely, pyproj, tifffile et fiona.
"""
import io
import json
import math
import os
import re
import struct
import sys
import time
import urllib.error
import urllib.request
import zipfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pack_hd_station as P  # noqa: E402

M_LAT = 111320.0
PAS = 0.5
STAC = 'https://data.geo.admin.ch/api/stac/v0.9/collections/%s/items?bbox=%.6f,%.6f,%.6f,%.6f&limit=100'
API = ('https://api3.geo.admin.ch/rest/services/api/MapServer/identify?geometryType=esriGeometryEnvelope&geometry=%d,%d,%d,%d&sr=2056'
       '&imageDisplay=0,0,0&mapExtent=0,0,0,0&tolerance=0&layers=all:%s&geometryFormat=geojson&returnGeometry=true&limit=200&offset=%d')
VDA = 'https://geoprodotti.regione.vda.it/download/'
# classes du registre suisse → usage au sens de batiments_releves.style_de
CLASSES = {1272: 'Eglise', 1251: 'Industriel', 1252: 'Industriel', 1230: 'Commercial', 1265: 'Sportif', 1271: 'Agricole'}
# swissTLM3D, genre de route → largeur de chaussée (m) et importance au sens de decor.bin. Chemins de 2 m : seulement revêtus
# (ruelles des villages sans voitures) ; sentiers d'un mètre écartés.
ROUTES = {0: (5.0, 3), 1: (5.0, 3), 2: (12.0, 1), 4: (4.0, 4), 5: (4.0, 4), 6: (4.0, 5), 8: (10.0, 2), 9: (6.0, 3), 10: (4.2, 4),
          11: (3.0, 5), 12: (4.0, 4), 15: (2.4, 6), 20: (8.0, 2), 21: (9.0, 1)}
REVETU, SANS_OUVRAGE = 100, 100

# numéro et abscisse (EPSG:23032) d'une tuile connue de chaque rangée du modèle de surface à 2 m, par ordonnée de rangée
RANGS = {5092199: [(1, 386080), (4, 394080)], 5090199: [(6, 382080)], 5088199: [(15, 380080)], 5086199: [(27, 346080), (40, 396080)],
         5084199: [(48, 344080), (51, 350080), (60, 380080)], 5082199: [(90, 374080)], 5080199: [(131, 382080)], 5078199: [(176, 388080)],
         5076199: [(219, 388080)], 5074199: [(250, 364080)], 5072199: [(293, 364080)], 5070199: [(347, 388080)], 5068199: [(390, 388080)]}
SOURCES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'target', 'sources')


def garder(f, u):
    """Fichier téléchargé une seule fois."""
    if not os.path.exists(f):
        os.makedirs(os.path.dirname(f), exist_ok=True)
        d = P.lire_brut(u)
        with open(f + '.tmp', 'wb') as s:
            s.write(d)
        os.replace(f + '.tmp', f)
        time.sleep(0.2)
    return f


def existe(u):
    try:
        with urllib.request.urlopen(urllib.request.Request(u, method='HEAD', headers={'User-Agent': 'cimes-releve/0.1'}), timeout=30) as r:
            r.read(1)
            return True
    except urllib.error.HTTPError as e:
        if e.code in (403, 404):
            return False
        raise


def feuille(e, n):
    """Seizième de feuille de la carte suisse au 1:25 000 (17,5 × 12 km) qui contient un point (MN95) : « 1348-11 »."""
    c, r = int((e - 2480000) // 17500), int((1302000 - n) // 12000)
    fx, fy = (e - 2480000) / 17500 - c, (1302000 - n) / 12000 - r
    a, b = int(fx * 4), int(fy * 4)
    return '%d-%d%d' % (1000 + 20 * r + c, 1 + a // 2 + 2 * (b // 2), 1 + a % 2 + 2 * (b % 2))


class _Voisin:
    def __init__(self, station, cache):
        self.lat, self.lon = float(station['origine']['lat']), float(station['origine']['lon'])
        self.m_lon = M_LAT * math.cos(math.radians(self.lat))
        self.cache, self.pas = cache, PAS          # (pas de la grille des couches, m)

    def jeu(self, lat, lon):
        return (lon - self.lon) * self.m_lon, (self.lat - lat) * M_LAT

    def geo(self, x, z):
        return self.lat - z / M_LAT, self.lon + x / self.m_lon

    def bornes(self, x0, z0, x1, z1):
        """ouest, sud, est, nord (degrés)."""
        n, o = self.geo(x0, z0)
        s, e = self.geo(x1, z1)
        return o, s, e, n

    def grille(self, epsg, x0, z0, n):
        """Coordonnées du plan `epsg` au centre des mailles de PAS m (interpolées : le repère est lisse à cette échelle)."""
        from pyproj import Transformer
        from scipy import ndimage
        k = 100
        g = np.arange(0, n + k, k) * 1.0
        jg, ig = np.meshgrid(g, g)
        la, lo = self.geo(x0 + (jg + 0.5) * self.pas, z0 + (ig + 0.5) * self.pas)
        e, no = Transformer.from_crs(4326, epsg, always_xy=True).transform(lo, la)
        i, j = np.meshgrid(np.arange(n) / k, np.arange(n) / k, indexing='ij')
        return tuple(ndimage.map_coordinates(v, [i, j], order=1) for v in (e, no))

    def _raster(self, nom, x0, z0, n, faire, dtype='<f4', canaux=1):
        f = os.path.join(self.cache, '%s%s_%d_%d_%d.bin' % (nom, '' if self.pas == PAS else '_%gm' % self.pas, x0, z0, n))
        if not os.path.exists(f):
            a = faire()
            a.astype(dtype).tofile(f + '.tmp')
            os.replace(f + '.tmp', f)
        a = np.fromfile(f, dtype)
        return a.reshape(n, n, canaux) if canaux > 1 else a.reshape(n, n)


def _poser(e, no, dalles, lire_dalle, maille):
    """Rééchantillonne des dalles (coin sud-ouest, taille en m) sur la grille (e, no) ; nan ailleurs."""
    from scipy import ndimage
    r = np.full(e.shape, np.nan, 'f4')
    for (o, s, lx, ly), cle in dalles:
        m = (e >= o) & (e < o + lx) & (no >= s) & (no < s + ly) & ~np.isfinite(r)
        if not m.any():
            continue
        a = lire_dalle(cle)
        if a is None:
            continue
        lig, col = (s + ly - no[m]) / maille - 0.5, (e[m] - o) / maille - 0.5
        r[m] = ndimage.map_coordinates(a, [lig, col], order=1, mode='nearest')
    return r


class LieuSuisse(_Voisin):
    pays = 'ch'
    direct = False          # vrai : sans l'index STAC (en panne le 29/12/2026), par les adresses des dalles

    def _adresses(self, collection, x0, z0, x1, z1):
        """Dalles d'un kilomètre ou feuilles (seizièmes de la carte au 1:25 000), l'année la plus récente qui existe."""
        from pyproj import Transformer
        v = Transformer.from_crs(4326, 2056, always_xy=True)
        o, s, e, n = self.bornes(x0, z0, x1, z1)
        p = [v.transform(a, b) for a in (o, e) for b in (s, n)]
        e0, e1, n0, n1 = min(q[0] for q in p), max(q[0] for q in p), min(q[1] for q in p), max(q[1] for q in p)
        nom = collection.replace('ch.swisstopo.', '')
        if 'buildings' in nom:
            cles = {feuille(min(a, e1), min(b, n1)) for a in np.arange(e0, e1 + 4374, 4375) for b in np.arange(n0, n1 + 2999, 3000)}
            fin = '_2056_5728.gdb.zip'
        else:
            cles = {'%d-%d' % (a, b) for a in range(int(e0 // 1000), int(e1 // 1000) + 1) for b in range(int(n0 // 1000), int(n1 // 1000) + 1)}
            fin = '_0.5_2056_5728.tif'
        out = {}
        for c in sorted(cles):
            for an in range(time.gmtime().tm_year, 2016, -1):
                q = '%s_%d_%s' % (nom, an, c)
                u = 'https://data.geo.admin.ch/%s/%s/%s%s' % (collection, q, q, fin)
                if existe(u):
                    out[c] = u
                    break
        return out

    def dalles(self, collection, x0, z0, x1, z1, fin, motif=r'\d{4}-\d{4}$', gsd=None):
        """{clé de dalle : adresse}, la plus récente de chaque dalle."""
        f = os.path.join(self.cache, 'stac_%s_%d_%d_%d.json' % (collection.split('.')[-1], x0, z0, x1 - x0))
        if not os.path.exists(f) and self.direct:
            d = self._adresses(collection, x0, z0, x1, z1)
            with open(f, 'w') as s:
                json.dump(d, s)
        if not os.path.exists(f):
            u, out = STAC % ((collection,) + self.bornes(x0, z0, x1, z1)), {}
            while u and str(u).startswith('https://data.geo.admin.ch/'):
                g = json.loads(P.lire_brut(u))
                for e in g.get('features', []):
                    m = re.search(motif, str(e['id']))
                    for nom, a in e.get('assets', {}).items():
                        if m and nom.endswith(fin) and (gsd is None or a.get('eo:gsd') == gsd) and str(a['href']).startswith('https://data.geo.admin.ch/'):
                            if m[0] not in out or str(e['id']) > out[m[0]][0]:
                                out[m[0]] = (str(e['id']), a['href'])
                u = next((q.get('href') for q in g.get('links', []) if q.get('rel') == 'next'), None)
            with open(f, 'w') as s:
                json.dump({k: v[1] for k, v in out.items()}, s)
        return json.load(open(f))

    def couche(self, nom, x0, z0, n):
        import tifffile
        x1, z1 = x0 + n * PAS, z0 + n * PAS
        if nom == 'ortho':
            def photo():
                from PIL import Image
                a, t = np.zeros((n, n, 3), 'u1'), 1500
                for i in range(0, n, t):
                    for j in range(0, n, t):
                        h, w = min(t, n - i), min(t, n - j)
                        o, s, e, no = self.bornes(x0 + j * PAS, z0 + i * PAS, x0 + (j + w) * PAS, z0 + (i + h) * PAS)
                        d = P.lire_brut('%s&BBOX=%.8f,%.8f,%.8f,%.8f&WIDTH=%d&HEIGHT=%d' % (P.WMS_CH, s, o, no, e, w, h))
                        a[i:i + h, j:j + w] = np.asarray(Image.open(io.BytesIO(d)).convert('RGB'))
                return a
            return self._raster('ch_ortho', x0, z0, n, photo, 'u1', 3)
        coll = {'mns': 'ch.swisstopo.swisssurface3d-raster', 'mnt': 'ch.swisstopo.swissalti3d'}[nom]

        def faire():
            e, no = self.grille(2056, x0, z0, n)
            d = self.dalles(coll, x0, z0, x1, z1, '.tif', gsd=0.5)

            def lire_dalle(cle):
                a = tifffile.imread(garder(os.path.join(self.cache, 'ch_' + nom, cle + '.tif'), d[cle])).astype('f4')
                a[(a < -100) | (a > 5000)] = np.nan
                return a
            return _poser(e, no, [((int(c[:4]) * 1e3, int(c[5:]) * 1e3, 1e3, 1e3), c) for c in d], lire_dalle, 0.5)
        return self._raster('ch_' + nom, x0, z0, n, faire)

    def registre(self, x0, z0, cote):
        """Registre fédéral : [[x, z, identifiant, étages, classe, année ou époque]], sans aucune adresse."""
        from pyproj import Transformer
        f = os.path.join(self.cache, 'registre_%d_%d_%d.json' % (x0, z0, cote))
        if not os.path.exists(f):
            v, r = Transformer.from_crs(4326, 2056, always_xy=True), Transformer.from_crs(2056, 4326, always_xy=True)
            o, s, e, n = self.bornes(x0, z0, x0 + cote, z0 + cote)
            (e0, n0), (e1, n1) = v.transform(o, s), v.transform(e, n)
            out, t = {}, 250
            for a in range(int(e0), int(e1) + 1, t):
                for b in range(int(n0), int(n1) + 1, t):
                    k = 0
                    while True:
                        g = json.loads(P.lire_brut(API % (a, b, a + t, b + t, 'ch.bfs.gebaeude_wohnungs_register', k)))['results']
                        for q in g:
                            p = q['properties']
                            if p.get('gstat') in (1004, None):          # (bâtiment existant)
                                la, lo = r.transform(*q['geometry']['coordinates'][:2])[::-1]
                                out[str(p['egid'])] = [*(round(c, 1) for c in self.jeu(la, lo)), str(p['egid']), p.get('gastw'), p.get('gklas'),
                                                       p.get('gbauj') or p.get('gbaup')]
                        k += len(g)
                        if len(g) < 200:
                            break
                    time.sleep(0.35)
            with open(f, 'w') as s:
                json.dump(list(out.values()), s)
        return json.load(open(f))

    def batiments3d(self, x0, z0, x1, z1):
        """swissBUILDINGS3D 3.0 : {identifiant, contour (repère du jeu), sol, égout, faîtage, nature, registre}."""
        import fiona
        from pyproj import Transformer
        r = Transformer.from_crs(2056, 4326, always_xy=True)
        out = []
        for cle, u in sorted(self.dalles('ch.swisstopo.swissbuildings3d_3_0', x0, z0, x1, z1, '.gdb.zip', r'\d{4}-\d{2}$').items()):
            f = garder(os.path.join(self.cache, 'ch_3d', cle + '.gdb.zip'), u)
            fj = f[:-8] + '.json'
            if not os.path.exists(fj):
                sol, li, la_dedans = {}, [], fiona.listlayers(f)          # (une feuille de frontière peut n'avoir aucune de ces couches)
                if 'Building_solid' in la_dedans:
                    with fiona.open(f, layer='Building_solid') as c:
                        for e in c:
                            sol[e['properties']['UUID']] = (e['properties'].get('DACH_MIN'), e['properties'].get('DACH_MAX'))
                if 'Floor' in la_dedans:
                    with fiona.open(f, layer='Floor') as c:
                        for e in c:
                            if e['geometry'] is None:
                                continue
                            p, polys = e['properties'], e['geometry']['coordinates']
                            polys = polys if e['geometry']['type'] == 'MultiPolygon' else [polys]
                            an = [[[round(q[0], 2), round(q[1], 2)] for q in a] for po in polys for a in po]
                            zs = [q[2] for po in polys for a in po for q in a]
                            li.append([p['UUID'], p.get('EGID'), p.get('OBJEKTART'), min(zs), *sol.get(p['UUID'], (None, None)), an])
                with open(fj, 'w') as s:
                    json.dump(li, s)
            for uid, egid, nature, bas, egout, faite, an in json.load(open(fj)):
                an2 = []
                for a in an:
                    lo, la = r.transform([q[0] for q in a], [q[1] for q in a])
                    an2.append([self.jeu(b, c) for b, c in zip(la, lo)])
                if any(x0 < x < x1 and z0 < z < z1 for x, z in an2[0]):
                    out.append({'uid': uid.strip('{}')[:13], 'egid': egid, 'nature': nature or '', 'sol': bas, 'egout': egout, 'faite': faite, 'anneaux': an2})
        return out

    def emprises(self, x0, z0, cote):
        from shapely.geometry import Point
        from shapely.ops import unary_union
        from shapely import STRtree
        import volumes_batiments as V
        reg = self.registre(x0, z0, cote)
        par = {q[2]: q for q in reg}
        r = []
        for b in self.batiments3d(x0, z0, x0 + cote, z0 + cote):
            if re.search('unsichtbar|Lagertank|Mauer|Kamin|im Bau', b['nature'], re.I):
                continue
            # (le plancher est donné en triangles ou en plusieurs morceaux : réunis)
            po = [q for q in (V.polygone([a]) for a in b['anneaux'] if len(a) >= 4) if q is not None]
            if not po:
                continue
            u = unary_union([q.buffer(0.02, join_style=2) for q in po]).buffer(-0.02, join_style=2)
            r.append((b, [q for q in (u.geoms if u.geom_type == 'MultiPolygon' else [u]) if q.area > 0]))
        tous = [(b, q) for b, l in r for q in l]
        arbre = STRtree([q for _, q in tous])
        dans = {}
        for q in reg:
            for i in arbre.query(Point(q[0], q[1]), predicate='intersects'):
                dans.setdefault(int(i), q)
        out = []
        for i, (b, q) in enumerate(tous):
            g = par.get(str(b['egid'])) or dans.get(i)
            h = max((b['egout'] or 0) - (b['sol'] or 0), 0.0) if b['egout'] else 0.0
            usage = CLASSES.get(g[4] if g else None, '')
            if re.search('Sakral|Kapelle|Kirche', b['nature']):
                usage = 'Eglise'
            out.append(('CH' + b['uid'] + ('' if i == 0 or tous[i - 1][0] is not b else '.%d' % i),
                        {'usage_1': usage, 'nature': '', 'hauteur': h, 'nombre_d_etages': g[3] if g else None, 'classe': g[4] if g else None,
                         'epoque': g[5] if g else None, 'construction_legere': bool(re.search('Offen|Flugdach|Treibhaus', b['nature']))},
                        [list(q.exterior.coords)] + [list(a.coords) for a in q.interiors]))
        return out


class LieuAoste(_Voisin):
    pays = 'it'
    maille = 2.0          # m : celle du modèle de surface

    def _tuiles(self, serie, e, no):
        """Tuiles de 2 km du modèle de surface qui couvrent la grille : numéros comptés d'ouest en est depuis un repère de leur
        rangée, vérifiés dans l'en-tête de la tuile (les rangées du nord ont des trous)."""
        faits = {}

        def tete(n):
            if n not in faits:
                f = os.path.join(self.cache, 'vda', '%s_%06d.zip' % (serie, n))
                try:
                    garder(f, '%s%s/%s_%06d.zip' % (VDA, serie, serie, n))
                    with zipfile.ZipFile(f) as z:
                        nom = next(q for q in z.namelist() if q.upper().endswith('.ASC'))
                        with z.open(nom) as s:
                            t = dict(s.readline().decode().replace(',', '.').split() for _ in range(6))
                    t = {k.lower(): float(v) for k, v in t.items()}
                    faits[n] = (round(t['xllcorner']), round(t['yllcorner']), f, nom)
                except (RuntimeError, StopIteration, zipfile.BadZipFile):
                    faits[n] = None
            return faits[n]
        out = {}
        for y in range(int((no.min() - 199) // 2000) * 2000 + 199, int(no.max()) + 1, 2000):
            for x in range(int((e.min() - 80) // 2000) * 2000 + 80, int(e.max()) + 1, 2000):
                rep = RANGS.get(y) or [(436 + 43 * ((5066199 - y) // 2000), 394080)] if y >= 5060199 else []
                n = min((abs(x - q), k + (x - q) // 2000) for k, q in rep)[1] if rep else 0
                for _ in range(3):
                    t = tete(n) if n > 0 else None
                    if t is None or t[1] != y:
                        break
                    if abs(t[0] - x) <= 4:          # (à l'ouest, les tuiles commencent 2 m plus tôt)
                        out[n] = t
                        break
                    n += round((x - t[0]) / 2000)
        return out

    def couche(self, nom, x0, z0, n):
        if nom == 'ortho':          # (pas de photo libre lue ici : teinte de toit par défaut)
            return np.full((n, n, 3), 150, 'u1')

        def mnt():
            t = json.load(open(self.vda + '.json'))
            nc, nr, k = int(t['ncols']), int(t['nrows']), float(t['cellsize'])
            m = np.memmap(self.vda, '<u2', 'r', shape=(nr, nc))
            e, no = self.grille(23032, x0, z0, n)
            haut = float(t['yllcorner']) + nr * k
            c0, c1 = int((e.min() - t['xllcorner']) / k) - 3, int((e.max() - t['xllcorner']) / k) + 4
            l0, l1 = int((haut - no.max()) / k) - 3, int((haut - no.min()) / k) + 4
            a = np.asarray(m[l0:l1, c0:c1]).astype('f4') / 10
            a[a <= 0] = np.nan
            return _poser(e, no, [((t['xllcorner'] + c0 * k, haut - l1 * k, (c1 - c0) * k, (l1 - l0) * k), 0)], lambda _: a, k)

        def mns():
            e, no = self.grille(23032, x0, z0, n)
            tu = self._tuiles('DSM0508_002', e, no)

            def lire_dalle(i):
                _, _, f, q = tu[i]
                with zipfile.ZipFile(f) as z:
                    d = z.read(q).replace(b',', b'.').split(b'\n', 6)[6]
                a = np.array(d.split(), 'f4')
                if a.size not in (1001 * 1001, 1001 * 1002):          # (une colonne de plus sur certaines tuiles de l'ouest)
                    return None
                a = a.reshape(1001, -1)[:, :1001]
                a[a < -100] = np.nan
                return a
            return _poser(e, no, [((t[0], t[1], 2002.0, 2002.0), i) for i, t in tu.items()], lire_dalle, 2.0)
        return self._raster('it_' + nom, x0, z0, n, {'mnt': mnt, 'mns': mns}[nom])

    vda = os.path.join(SOURCES, 'vda', 'vda_dtm2.u16')
    osm = os.path.join(SOURCES, 'osm', 'aoste_nord.json')          # (extraire_osm)

    def carte(self, cle):
        if not hasattr(self, '_carte'):
            self._carte = json.load(open(self.osm, encoding='utf-8'))
        return [e for e in self._carte if cle in e['tags']]

    def emprises(self, x0, z0, cote):
        x1, z1 = x0 + cote, z0 + cote
        out = []
        for e in self.carte('building'):
            t = e['tags']
            if t['building'] in ('ruins', 'construction', 'collapsed', 'no'):
                continue
            an = [[self.jeu(la, lo) for la, lo in e['geometry']]]
            if len(an[0]) < 4 or not any(x0 < x < x1 and z0 < z < z1 for x, z in an[0]):
                continue
            et = re.match(r'\d+', t.get('building:levels', ''))
            k = t.get('building', '')
            usage = ('Eglise' if k in ('church', 'chapel', 'cathedral') or t.get('amenity') == 'place_of_worship' else
                     'Industriel' if k in ('industrial', 'warehouse', 'hangar') else 'Commercial' if k in ('retail', 'supermarket') else
                     'Agricole' if k in ('farm', 'barn', 'farm_auxiliary', 'stable') else '')
            out.append(('OSM%d' % e['id'],
                        {'usage_1': usage, 'nature': '', 'hauteur': 0.0, 'nombre_d_etages': int(et[0]) if et else None, 'classe': k,
                         'epoque': None, 'construction_legere': k in ('roof', 'shed', 'carport', 'garage', 'garages', 'hut', 'greenhouse', 'cabin')}, an))
        return out


class LieuPiemont(_Voisin):
    """Communes piémontaises du domaine : target/sources/piemont/<code ISTAT>.zip."""
    pays = 'pie'
    maille = 2.0
    sans_surface = True
    releve = None          # (dossier du relevé : le sol est celui du jeu)
    dossier = os.path.join(SOURCES, 'piemont')

    def couche(self, nom, x0, z0, n):
        if nom == 'ortho':
            return np.full((n, n, 3), 150, 'u1')
        if nom == 'mns':
            return np.full((n, n), np.nan, 'f4')
        from scipy import ndimage
        g = json.load(open(os.path.join(self.releve, 'relief.grille')))
        nx, nz, k = int(g['nx']), int(g['nz']), float(g['pas'])
        a = np.fromfile(os.path.join(self.releve, 'relief.f32'), '<f4').reshape(nz, nx)
        i, j = np.meshgrid((z0 + (np.arange(n) + 0.5) * self.pas - g['z0']) / k, (x0 + (np.arange(n) + 0.5) * self.pas - g['x0']) / k, indexing='ij')
        return ndimage.map_coordinates(a, [i, j], order=1, mode='nearest')

    def batiments(self):
        """[(identifiant, contour, usage, léger, hauteur ou None)], ruines et stations de remontées écartées (le jeu a les siennes)."""
        if hasattr(self, '_bat'):
            return self._bat
        import glob
        import fiona
        import shapely
        from pyproj import Transformer
        from shapely.geometry import shape
        v = Transformer.from_crs(32632, 4326, always_xy=True)
        self._bat = []
        for zp in sorted(glob.glob(os.path.join(self.dossier, '*.zip'))):
            with zipfile.ZipFile(zp) as z:
                couche = {c: '/vsizip/%s/%s' % (zp, next(q for q in z.namelist() if re.search(r'/%s_\d+\.shp$' % c, q))) for c in ('edifc', 'un_vol')}
            with fiona.open(couche['un_vol']) as c:
                vol = [(shape(q['geometry']), q['properties']['UN_VOL_AV']) for q in c if q['geometry'] and q['properties']['UN_VOL_AV']]
            arbre = shapely.STRtree([q[0] for q in vol])
            with fiona.open(couche['edifc']) as c:
                for q in c:
                    p = q['properties']
                    if q['geometry'] is None or p['EDIFC_STAT'] != 'costruito' or re.match('stazione (seggio|funi|ski|cabino)', p['EDIFC_USO'] or ''):
                        continue
                    g = shape(q['geometry']).buffer(0)
                    h = [(vol[i][0].buffer(0).intersection(g).area, vol[i][1]) for i in arbre.query(g)]
                    h = max((b for b in h if b[0] > 0.3 * g.area), default=(0, None))[1]
                    u, ty = p['EDIFC_USO'] or '', p['EDIFC_TY'] or ''
                    usage = ('Eglise' if ty in ('chiesa', 'campanile') or 'culto' in u else 'Industriel' if ty == 'capannone' or 'industrial' in u else
                             'Agricole' if 'agricol' in u or ty == 'edificio rurale' else 'Commercial' if u == 'commerciale' else '')
                    for k, w in enumerate(g.geoms if g.geom_type == 'MultiPolygon' else [g]):
                        if w.area < 12.0:
                            continue
                        lo, la = v.transform(*zip(*[a[:2] for a in w.exterior.coords]))
                        # (3 m est le plancher de saisie de la base, pas une mesure ; sinon deux niveaux, trois pour un hôtel : ESTIMÉ)
                        if h is None or h <= 3.0:
                            h1 = 3.2 if w.area < 40.0 else 8.7 if 'ricettive' in u and w.area > 150.0 else 5.9
                        else:
                            h1 = float(h)
                        self._bat.append(('PIE%s%s' % (p['UUID'][:13], '.%d' % k if k else ''), [self.jeu(b, a) for a, b in zip(lo, la)],
                                          usage, w.area < 25.0, h1, h is not None and h > 3.0))
        return self._bat

    def emprises(self, x0, z0, cote):
        return [(cle, {'usage_1': usage, 'nature': '', 'hauteur': h, 'nombre_d_etages': None, 'classe': '', 'epoque': None,
                       'construction_legere': leger}, [r])
                for cle, r, usage, leger, h, _ in self.batiments() if any(x0 < x < x0 + cote and z0 < z < z0 + cote for x, z in r)]


def batiments_piemont(lieu, x0, z0, x1, z1):
    """[(contour, usage, murs, toit)] ; hauteur de la base à mi-pente du toit."""
    li = [q for q in lieu.batiments() if any(x0 < x < x1 and z0 < z < z1 for x, z in q[1])]
    print('Piémont : %d bâtiments, dont %d à hauteur estimée' % (len(li), sum(not q[5] for q in li)))
    return [(r, 4 if u == 'Eglise' else 3 if leger else 2 if u in ('Industriel', 'Commercial') else 0, h - 0.8, 1.6) for _, r, u, leger, h, _ in li]


ROUTES_OSM = {'motorway': (9.0, 1), 'trunk': (8.0, 1), 'primary': (7.0, 2), 'secondary': (6.0, 3), 'tertiary': (5.5, 4), 'unclassified': (4.0, 5),
              'residential': (4.5, 5), 'living_street': (4.0, 5), 'service': (3.2, 6), 'pedestrian': (3.5, 6)}


def routes_osm(lieu, x0, z0, x1, z1):
    """Routes d'OpenStreetMap au sol ; largeur donnée, sinon ESTIMÉE d'après le genre de route."""
    out = []
    for e in lieu.carte('highway'):
        t = e['tags']
        g = ROUTES_OSM.get(t['highway'])
        if g is None or t.get('tunnel', 'no') != 'no' or t.get('bridge', 'no') != 'no' or t.get('service') in ('parking_aisle', 'driveway'):
            continue
        m = re.match(r'\d+(\.\d+)?', t.get('width', ''))
        out.append(([lieu.jeu(*q) for q in e['geometry']], float(m[0]) if m and 2 <= float(m[0]) <= 15 else g[0], g[1]))
    return out


def batiments_suisses(lieu, x0, z0, x1, z1, plancher=0.0):
    """[(contour, usage, murs, toit)] ; murs : égout moins plancher, moins 0,6 m (écart médian au laser sur 1869 bâtiments de
    Wengen et de Zermatt : 0,5 à 0,8 m)."""
    out = []
    for b in lieu.batiments3d(x0, z0, x1, z1):
        n = b['nature']
        if b['egout'] is None or b['faite'] is None or b['sol'] < plancher or re.search('unsichtbar|Mauer|Kamin|im Bau', n, re.I):
            continue
        style = 4 if re.search('Sakral|Kapelle|Kirche', n) else 3 if re.search('Offen|Flugdach|Treibhaus', n) else 0
        for a in contours(b['anneaux']):
            out.append((a, style, b['egout'] - b['sol'] - 0.6, b['faite'] - b['egout']))
    return out


def contours(anneaux):
    """Contours extérieurs d'un plancher donné en morceaux."""
    from shapely.ops import unary_union
    import volumes_batiments as V
    po = [q for q in (V.polygone([a]) for a in anneaux if len(a) >= 4) if q is not None]
    if not po:
        return []
    u = unary_union([q.buffer(0.02, join_style=2) for q in po]).buffer(-0.02, join_style=2)
    return [list(q.exterior.coords) for q in (u.geoms if u.geom_type == 'MultiPolygon' else [u]) if q.area > 0]


def batiments_aoste(lieu, x0, z0, x1, z1):
    """[(contour, usage, murs, toit)] ; hauteurs des modèles régionaux ; bâtiment plus récent que le vol : étages d'OSM, sinon
    deux niveaux (ESTIMÉ)."""
    import shapely
    from shapely.geometry import Polygon
    cases, out, n_est = {}, [], 0
    for cle, p, an in lieu.emprises(x0, z0, max(x1 - x0, z1 - z0)):
        q = Polygon(an[0]).buffer(0)
        if q.is_empty or q.area < 12:
            continue
        if not (x0 < q.centroid.x < x1 and z0 < q.centroid.y < z1):
            continue
        c = (math.floor(q.centroid.x / 1000), math.floor(q.centroid.y / 1000))
        cases.setdefault(c, []).append((q, p, an[0]))
    lieu.pas, m = 2.0, 60
    try:
        for (i, j), li in sorted(cases.items()):
            a, b, n = i * 1000 - m, j * 1000 - m, (1000 + 2 * m) // 2
            sol = lieu.couche('mnt', a, b, n)
            if not np.isfinite(sol).any():          # (hors de la vallée : l'autre pays s'en charge)
                continue
            h = lieu.couche('mns', a, b, n) - sol
            for q, p, r in li:
                bx = q.bounds
                k0, k1 = max(int((bx[0] - a) / 2), 0), min(int((bx[2] - a) / 2) + 1, n)
                l0, l1 = max(int((bx[1] - b) / 2), 0), min(int((bx[3] - b) / 2) + 1, n)
                X, Z = np.meshgrid(a + (np.arange(k0, k1) + 0.5) * 2, b + (np.arange(l0, l1) + 0.5) * 2)
                v = h[l0:l1, k0:k1][shapely.contains_xy(q, X, Z)]
                v = v[np.isfinite(v)]
                if not np.isfinite(sol[(l0 + l1) // 2 % n, (k0 + k1) // 2 % n]):
                    continue
                if len(v) >= 2 and np.percentile(v, 90) >= 1.8:
                    bas, haut = np.percentile(v, 30), np.percentile(v, 92)
                    mur, toit = (bas, haut - bas) if haut - bas < 6 else (haut - 4, 4.0)
                else:
                    n_est += 1
                    e = p['nombre_d_etages'] or (1 if p['construction_legere'] or q.area < 40 else 2)
                    mur, toit = 2.8 * e, 1.5
                style = 4 if p['usage_1'] == 'Eglise' else 3 if p['construction_legere'] else 2 if p['usage_1'] in ('Industriel', 'Commercial') else 0
                out.append((r, style, float(mur), float(toit)))
    finally:
        lieu.pas = PAS
    print('Vallée d\'Aoste : %d bâtiments, dont %d à hauteur estimée' % (len(out), n_est))
    return out


def suite_lue(d, o, n):
    """Inverse de pack_hd_station.suite : n points (m) à l'octet o."""
    x, z = struct.unpack_from('<ii', d, o)
    out = [(x / 10, z / 10)]
    for k in range(n - 1):
        a, b = struct.unpack_from('<hh', d, o + 8 + 4 * k)
        x, z = x + a, z + b
        out.append((x / 10, z / 10))
    return out


def voies_ferrees(releve, marge=2.3):
    """Gabarit au sol des voies ferrées du jeu, hors tunnels (None sans train)."""
    from shapely.geometry import LineString
    from shapely.ops import substring, unary_union
    f = os.path.join(releve, 'moteur', 'trains.json')
    out = []
    for t in json.load(open(f, encoding='utf-8')).get('trains', []) if os.path.isfile(f) else []:
        li, d = LineString([(p[0], p[1]) for p in t['trace']]), 0.0
        for a, b in sorted(t.get('tunnels') or []) + [[li.length, li.length]]:
            if a - d > 1.0:
                out.append(substring(li, d, a).buffer(marge))
            d = max(d, b)
    return unary_union(out) if out else None


CREDITS = {'ch': [('© swisstopo — swissBUILDINGS3D, swissTLM3D, swissSURFACE3D, SWISSIMAGE', 'Données ouvertes de swisstopo, source à citer'),
                  ('Office fédéral de la statistique — Registre des bâtiments', 'Données ouvertes, source à citer')],
           'it': [("Dati estratti dal Modello Digitale delle Superfici (DSM) della Regione Autonoma Valle d'Aosta (dati modificati)",
                   'CC BY 4.0, https://creativecommons.org/licenses/by/4.0/deed.it')],
           'pie': [('Regione Piemonte — BDTRE 2024 (dati modificati)', 'CC BY 4.0, https://creativecommons.org/licenses/by/4.0/deed.it')]}
# paquets de la base piémontaise, par code ISTAT de commune (Macugnaga 103039, Alagna 002002, Alto Sermenza 002170)
PIEMONT = ('https://www.datigeo-piem-download.it/static/regp01/BDTRE2024_VECTOR/BDTRE_DATABASE_GEOTOPOGRAFICO_2024-LIMI_COMUNI_10_GAIMSDWL-'
           '%s-EPSG32632-SHP.zip')


def crediter(releve, pays):
    """Inscrit les sources des pays voisins dans station.json (la mention voyage avec les données)."""
    f = os.path.join(releve, 'station.json')
    s = json.load(open(f, encoding='utf-8'))
    c = s.setdefault('credits', [])
    c += [{'source': a, 'licence': b} for p in pays for a, b in CREDITS[p] if a not in {q.get('source') for q in c}]
    with open(f + '.tmp', 'w', encoding='utf-8') as o:
        json.dump(s, o, ensure_ascii=False, indent=1)
    os.replace(f + '.tmp', f)


def a_degager(releve):
    """Là où rien ne se pose : voies ferrées à l'air libre et axe des pistes (les itinéraires de randonnée, niveau 5, passent
    près des vrais refuges et n'écartent rien)."""
    from shapely.geometry import LineString
    from shapely.ops import unary_union
    out = [voies_ferrees(releve)]
    f = os.path.join(releve, 'moteur', 'pistes.json')
    for p in json.load(open(f, encoding='utf-8')) if os.path.isfile(f) else []:
        if p[1] != 5 and len(p[2]) >= 4:
            out.append(LineString(list(zip(p[2][::2], p[2][1::2]))).buffer(1.0))
    out = [q for q in out if q is not None]
    return unary_union(out) if out else None


def decor(releve, cache, tlm, plancher=0.0):
    """Complète moteur/decor.bin (le crée s'il manque) avec les bâtiments et les routes des pays voisins du domaine. Les
    contours et routes déjà là restent tels quels ; un bâtiment déjà présent, posé sur une voie ferrée ou une piste, ou remplacé par un
    édifice dessiné à part n'est pas ajouté. Sous `plancher` (m), les villes de plaine suisses, loin des pistes, sont laissées de côté."""
    from shapely import STRtree, prepare
    from shapely.geometry import Point, Polygon
    station = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    P.regler(releve)
    x0, z0, x1, z1 = P.X0, P.Z0, P.X1, P.Z1
    m = os.path.join(releve, 'moteur')
    f = os.path.join(m, 'decor.bin')
    nb, nr, nba, bat, rou, bar, deja = 0, 0, 0, b'', b'', b'', []
    if os.path.isfile(f):
        d = open(f, 'rb').read()
        _, _, nb, nr, nba = struct.unpack_from('<4sIIII', d)
        o = 20
        for _ in range(nb):
            n = d[o]
            deja.append(suite_lue(d, o + 6, n))
            o += 6 + 8 + 4 * (n - 1)
        a = o
        for _ in range(nr):
            n = struct.unpack_from('<H', d, o)[0]
            o += 4 + 8 + 4 * (n - 1)
        bat, rou, bar = d[20:a], d[a:o], d[o:]
    remplaces, fe = [], os.path.join(m, 'edifices.json')
    if os.path.isfile(fe):
        remplaces = [r for e in json.load(open(fe, encoding='utf-8')).get('edifices', []) for r in e.get('remplace') or []]
    voies = a_degager(releve)
    arbre = STRtree([Polygon(q) for q in deja]) if deja else None
    if voies is not None:
        prepare(voies)
    ch, it = LieuSuisse(station, cache), LieuAoste(station, cache)
    suisses, aoste = batiments_suisses(ch, x0, z0, x1, z1, plancher), batiments_aoste(it, x0, z0, x1, z1)
    pie = LieuPiemont(station, cache)
    piemont = batiments_piemont(pie, x0, z0, x1, z1)
    neufs = suisses + aoste + piemont
    n_voie = n_deja = ajoutes = 0
    ob = bytearray()
    for r, style, mur, toit in neufs:
        if not all(x0 < x < x1 and z0 < z < z1 for x, z in r) or P.aire(list(r)) < 12.0:
            continue
        c = Polygon(r).buffer(0)
        if c.is_empty:
            continue
        g = c.representative_point()
        if any(q[0] <= g.x <= q[2] and q[1] <= g.y <= q[3] for q in remplaces):
            continue
        if voies is not None and voies.intersects(c):
            n_voie += 1
            continue
        if arbre is not None and len(arbre.query(Point(g.x, g.y), predicate='within')):
            n_deja += 1
            continue
        a = P.anneau([tuple(q) for q in r], 0.4)
        if not 3 <= len(a) <= 250:
            continue
        if style == 0 and (mur > 13.0 or c.area > 600.0):
            style = 1
        ob += struct.pack('<BBHH', len(a), style, int(min(max(mur, 2.2), 80.0) * 10), int(min(max(toit, 0.0), 25.0) * 10)) + P.suite(a)
        ajoutes += 1
    if nr and n_deja > ajoutes:
        raise SystemExit('décor déjà complété : repartir du decor.bin du relevé, sinon les routes seraient doublées')
    routes = routes_tlm(ch, tlm, x0, z0, x1, z1, plancher) + [r for r in routes_osm(it, x0, z0, x1, z1)]
    orr, n_routes = bytearray(), 0
    for pts, larg, imp in routes:
        pts = P.douglas(pts, 0.6)
        if len(pts) < 2 or len(pts) > 60000 or not all(x0 < x < x1 and z0 < z < z1 for x, z in pts):
            continue
        orr += struct.pack('<HBB', len(pts), int(larg * 5), imp) + P.suite(pts)
        n_routes += 1
    with open(f + '.tmp', 'wb') as s:
        s.write(struct.pack('<4sIIII', b'PNDC', 1, nb + ajoutes, nr + n_routes, nba) + bat + bytes(ob) + rou + bytes(orr) + bar)
    os.replace(f + '.tmp', f)
    crediter(releve, [p for p, li in (('ch', suisses), ('it', aoste), ('pie', piemont)) if li])
    print('décor : %d bâtiments et %d routes déjà là ; %d bâtiments (%d sur une voie ferrée ou une piste et %d déjà là, écartés) et %d routes ajoutés, %d Ko'
          % (nb, nr, ajoutes, n_voie, n_deja, n_routes, os.path.getsize(f) >> 10))


def extraire_osm(pbf, sud, ouest, nord, est, sortie):
    """Bâtiments et routes d'un extrait régional d'OpenStreetMap (un seul téléchargement chez Geofabrik), sans nom ni adresse.
    Demande osmium. En ligne de commande : lieux_voisins.py FICHIER.osm.pbf sud,ouest,nord,est SORTIE.json"""
    import osmium
    garde = {'building', 'building:levels', 'highway', 'width', 'surface', 'tunnel', 'bridge', 'amenity', 'service'}
    out = []

    class Lecteur(osmium.SimpleHandler):
        def way(self, w):
            if 'building' not in w.tags and 'highway' not in w.tags:
                return
            try:
                g = [(round(q.lat, 7), round(q.lon, 7)) for q in w.nodes]
            except osmium.InvalidLocationError:
                return
            if any(sud <= a <= nord and ouest <= b <= est for a, b in g):
                out.append({'id': w.id, 'tags': {k.k: k.v for k in w.tags if k.k in garde}, 'geometry': g})
    Lecteur().apply_file(pbf, locations=True)
    with open(sortie, 'w') as s:
        json.dump(out, s)
    return len(out)


LIEUX = {'ch': LieuSuisse, 'it': LieuAoste, 'pie': LieuPiemont}


def routes_tlm(lieu, fichier, x0, z0, x1, z1, plancher=0.0):
    """Routes de swissTLM3D au sol, hors tunnels et ponts : [(points, largeur, importance)]."""
    import fiona
    from pyproj import Transformer
    v, r = Transformer.from_crs(4326, 2056, always_xy=True), Transformer.from_crs(2056, 4326, always_xy=True)
    o, s, e, n = lieu.bornes(x0, z0, x1, z1)
    a, b = v.transform([o, e, o, e], [s, s, n, n])
    out = []
    with fiona.open(fichier, layer='TLM_STRASSE') as c:
        for q in c.filter(bbox=(min(a), min(b), max(a), max(b))):
            p = q['properties']
            genre = p.get('OBJEKTART')
            t = ROUTES.get(genre)
            if t is None or p.get('KUNSTBAUTE') != SANS_OUVRAGE and genre != 12 or genre == 15 and p.get('BELAGSART') != REVETU or q['geometry'] is None:
                continue
            g = q['geometry']['coordinates']
            for li in (g if q['geometry']['type'] == 'MultiLineString' else [g]):
                if plancher and max(w[2] for w in li) < plancher:
                    continue
                lo, la = r.transform([w[0] for w in li], [w[1] for w in li])
                out.append(([lieu.jeu(y, x) for x, y in zip(lo, la)], *t))
    return out


if __name__ == '__main__':
    # lieux_voisins.py osm FICHIER.osm.pbf sud,ouest,nord,est SORTIE.json
    # lieux_voisins.py decor RELEVE CACHE swissTLM3D.gdb [altitude sous laquelle rien n'est posé] [--direct]
    if '--direct' in sys.argv:
        sys.argv.remove('--direct')
        LieuSuisse.direct = True
    if sys.argv[1] == 'osm':
        print(extraire_osm(sys.argv[2], *map(float, sys.argv[3].split(',')), sys.argv[4]), 'objets')
    elif sys.argv[1] == 'decor':
        decor(*sys.argv[2:5], *map(float, sys.argv[5:6]))
