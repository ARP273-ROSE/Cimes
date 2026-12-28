"""Recensement et mesure des églises d'une station, pour outils/eglises.py (commande « recenser »).

Carte : OpenStreetMap (service Overpass) et BD TOPO, à moins de PORTEE m d'une remontée. Relevé : LiDAR HD de l'IGN en France,
swissSURFACE3D et swissALTI3D en Suisse (avec rasterio) ; ailleurs, emprise de la carte et hauteurs ESTIMÉES.
Une fiche déjà écrite n'est jamais modifiée : seules les églises nouvelles sont ajoutées.
"""
import glob
import json
import math
import os
import time
import urllib.parse
import urllib.request

import numpy as np
import shapely
from scipy import ndimage
from shapely.geometry import Polygon

import eglises as EG

PORTEE = 2600.0           # m : au-delà, le décor n'est pas dessiné
N, PAS = 180, 0.5         # dalle de 90 m au demi-mètre
AIRE_MINI = 14.0          # m² : en dessous, un oratoire
AGENT = {'User-Agent': 'cimes-tools/1.0'}
REPONSE_MAX = 200 << 20    # octets : un service qui rend sans fin ne remplit pas la mémoire
STAC = 'https://data.geo.admin.ch/api/stac/v0.9/collections/%s/items?bbox=%f,%f,%f,%f'


def _json(url, donnees=None, fichier=None):
    if fichier and os.path.exists(fichier):
        return json.load(open(fichier, encoding='utf-8'))
    for essai in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, donnees, AGENT), timeout=180) as r:
                brut = r.read(REPONSE_MAX + 1)
            if len(brut) > REPONSE_MAX:
                raise RuntimeError('réponse trop longue : ' + url[:100])
            d = json.loads(brut)
            break
        except (OSError, ValueError) as e:
            print(' reprise', str(e)[:100], flush=True)
            time.sleep(8 + 12 * essai)
    else:
        raise RuntimeError(url)
    if fichier:
        json.dump(d, open(fichier, 'w', encoding='utf-8'))
    return d


def lignes(releve):
    p = []
    for f in glob.glob(os.path.join(releve, '*.json')):
        d = json.load(open(f, encoding='utf-8'))
        if isinstance(d, dict) and d.get('famille') and 'aval' in d and 'amont' in d:
            a, b = d['aval'], d['amont']
            p += [(a[0] + (b[0] - a[0]) * k / 8, a[1] + (b[1] - a[1]) * k / 8) for k in range(9)]
    return p


def lieux_de_culte(points, jeu, cache, nom):
    """Emprises (repère du jeu) des lieux de culte de la carte, OpenStreetMap et BD TOPO réunis."""
    s, o = min(p[0] for p in points) - .025, min(p[1] for p in points) - .035
    n, e = max(p[0] for p in points) + .025, max(p[1] for p in points) + .035
    b = '%.5f,%.5f,%.5f,%.5f' % (s, o, n, e)
    q = ('[out:json][timeout:120];(nwr["amenity"="place_of_worship"](%s);nwr["building"~"^(church|chapel|cathedral|monastery)$"](%s);'
         'nwr["historic"~"^(church|chapel|monastery)$"](%s););out tags geom;' % (b, b, b))
    osm = _json('https://overpass-api.de/api/interpreter', urllib.parse.urlencode({'data': q}).encode(), os.path.join(cache, 'osm_%s.json' % nom))
    P = [jeu(*p) for p in points]
    out = []

    def ajouter(cle, nom_, anneau, tags):
        g = Polygon([jeu(*c) for c in anneau]).buffer(0) if len(anneau) >= 4 else None
        if g is None or g.is_empty:
            return
        if g.geom_type != 'Polygon':
            g = max(g.geoms, key=lambda k: k.area)
        c = g.centroid
        if g.area < 12 or min(math.hypot(c.x - x, c.y - z) for x, z in P) > PORTEE:
            return
        for d in out:
            if d['g'].distance(g) < 6.0:
                d['nom'] = d['nom'] or nom_
                d['tags'] = {**tags, **d['tags']}
                if g.area > d['g'].area:
                    d['g'] = g
                return
        out.append({'id': cle, 'nom': nom_, 'g': g, 'tags': tags})

    for el in osm['elements']:
        g = el.get('geometry') or next((m['geometry'] for m in el.get('members', []) if m.get('role') == 'outer' and 'geometry' in m), None)
        t = el.get('tags', {})
        if g:
            ajouter(el['type'][0] + str(el['id']), t.get('name', ''), [(c['lat'], c['lon']) for c in g if c], t)
    for nature in ('Eglise', 'Chapelle'):
        u = ('https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:batiment&COUNT=5000'
             '&OUTPUTFORMAT=application/json&SRSNAME=EPSG:4326&CQL_FILTER=' + urllib.parse.quote(
                 "nature='%s' AND BBOX(geometrie,%f,%f,%f,%f,'EPSG:4326')" % (nature, o, s, e, n)))
        for f in _json(u, None, os.path.join(cache, 'topo_%s_%s.json' % (nom, nature)))['features']:
            if f['properties'].get('etat_de_l_objet') in (None, 'En service'):
                g = f['geometry']
                for po in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
                    ajouter(f['properties']['cleabs'], '', [(c[1], c[0]) for c in po[0]], {})
    return [d for d in out if d['g'].area >= AIRE_MINI]


def _suisse(x0, z0, origine, fichier):
    """Dalles suisses (surface, terrain) rééchantillonnées sur la grille du jeu ; None hors de Suisse ou sans rasterio."""
    if os.path.exists(fichier):
        r = np.load(fichier)
        return r['mns'], r['mnt']
    try:
        import rasterio
        from rasterio.warp import transform
        from rasterio.windows import from_bounds
    except ImportError:
        return None
    lat0, lon0 = origine
    ml = EG.M_LAT * math.cos(math.radians(lat0))
    X, Z = np.meshgrid(x0 + (np.arange(N) + .5) * PAS, z0 + (np.arange(N) + .5) * PAS)
    E, H = (np.array(v) for v in transform('EPSG:4326', 'EPSG:2056', (lon0 + X / ml).ravel(), (lat0 - Z / EG.M_LAT).ravel()))
    r = {}
    for nom, col in (('mns', 'ch.swisstopo.swisssurface3d-raster'), ('mnt', 'ch.swisstopo.swissalti3d')):
        out = np.full(N * N, np.nan, 'f4')
        b = (lon0 + x0 / ml, lat0 - (z0 + 90) / EG.M_LAT, lon0 + (x0 + 90) / ml, lat0 - z0 / EG.M_LAT)
        for h in sorted(a['href'] for i in _json(STAC % ((col,) + b))['features'] for a in i['assets'].values() if a['href'].endswith('.tif') and '_0.5' in a['href']):
            with rasterio.open('/vsicurl/' + h) as d:
                w = from_bounds(max(E.min() - 1, d.bounds.left), max(H.min() - 1, d.bounds.bottom), min(E.max() + 1, d.bounds.right),
                                min(H.max() + 1, d.bounds.top), d.transform).round_offsets().round_lengths()
                if w.width < 2 or w.height < 2:
                    continue
                a, t = d.read(1, window=w), d.window_transform(w)
                j, i = np.floor((E - t.c) / t.a).astype(int), np.floor((H - t.f) / t.e).astype(int)
                ok = (i >= 0) & (j >= 0) & (i < a.shape[0]) & (j < a.shape[1])
                out[ok] = a[i[ok], j[ok]]
        out[(out < -100) | (out > 5000)] = np.nan
        if np.isfinite(out).mean() < .5:
            return None
        r[nom] = out.reshape(N, N)
    np.savez_compressed(fichier, **r)
    return r['mns'], r['mnt']


def dalles(g, origine, cache, cle):
    """Coin de la dalle, surface et terrain (m) autour d'une emprise, ou None."""
    import batiments_releves as BR
    a, b, c, d = g.bounds
    x0, z0 = round((a + c) / 2 - 45), round((b + d) / 2 - 45)
    ch = _suisse(x0, z0, origine, os.path.join(cache, 'ch_%s.npz' % cle))
    if ch is not None:
        return x0, z0, *ch
    lieu = BR.Lieu({'origine': {'lat': origine[0], 'lon': origine[1]}}, cache)
    try:
        s = lieu.couche('mns', x0, z0, N)
        return (x0, z0, s, lieu.couche('mnt', x0, z0, N)) if np.isfinite(s).mean() > .5 else None
    except (RuntimeError, OSError, ValueError):
        return None


def axe_des_murs(g):
    c = np.array(g.exterior.coords)
    v = np.diff(c, axis=0)
    lg, an = np.hypot(*v.T), np.arctan2(v[:, 1], v[:, 0])
    A = np.linspace(0, np.pi / 2, 181)[:-1]
    a = float(A[int(np.argmin([(lg * np.abs(np.sin(2 * (an - k)))).sum() for k in A]))])
    u, w = c @ [math.cos(a), math.sin(a)], c @ [-math.sin(a), math.cos(a)]
    return a if np.ptp(u) >= np.ptp(w) else a + np.pi / 2


def etendue(g, a):
    c = np.array(g.exterior.coords)
    u, w = c @ [math.cos(a), math.sin(a)], c @ [-math.sin(a), math.cos(a)]
    return float(u.min()), float(u.max()), float(w.min()), float(w.max())


def mesurer(g, dalle):
    """Nef (axe, longueur, largeur, égout, faîtage), effilement des deux bouts, clocher (place, côté, profil par rayon)."""
    a = axe_des_murs(g)
    r = {'axe': a, 'rect': etendue(g, a), 'lidar': False}
    if dalle is None:
        return r
    x0, z0, mns, mnt = dalle
    X, Z = np.meshgrid(x0 + (np.arange(N) + .5) * PAS, z0 + (np.arange(N) + .5) * PAS)
    dedans = shapely.contains_xy(g.buffer(.8), X, Z)
    autour = shapely.contains_xy(g.buffer(4), X, Z) & ~shapely.contains_xy(g.buffer(1), X, Z)
    sol = float(np.nanmedian(mnt[autour]))
    H = np.where(np.isfinite(mns), mns, sol) - sol
    B = dedans & (H - np.nan_to_num(mnt - sol) > 2)
    if B.sum() <= 25:
        return r
    r.update(lidar=True, sol=sol)
    i, j = np.unravel_index(np.argmax(np.where(B, H, -1)), H.shape)
    hm, D = float(H[i, j]), np.hypot(X - X[i, j], Z - Z[i, j])
    loin = B & (D > 4.5)
    hr = float(np.percentile(H[loin], 97)) if loin.sum() > 20 else float(np.percentile(H[B], 90))
    r.update(faite=hr, sommet=hm)
    M = B.copy()
    if hm - hr > 1.5:
        lab, _ = ndimage.label(B & (H > hr + min(1.2, .4 * (hm - hr))))
        T = lab == lab[i, j]
        cx, cz = float(X[T].mean()), float(Z[T].mean())
        Dc = np.hypot(X - cx, Z - cz)
        r['clocher'] = {'c': (cx, cz), 'cote': math.sqrt(T.sum() * PAS * PAS),
                        'profil': [float(np.percentile(H[(Dc >= k * .5) & (Dc < k * .5 + .5)], 70)) for k in range(11)]}
        if T.sum() > 8:
            M &= ~ndimage.binary_dilation(T, iterations=2)
    # sens du faîtage : la pente du toit va en travers de la nef
    gy, gx = np.gradient(ndimage.gaussian_filter(np.where(M, H, np.nanmedian(H[B])), .8), PAS)
    Mi = ndimage.binary_erosion(M, iterations=2)
    if Mi.sum() > 12:
        pu = np.median(np.abs(gx[Mi] * math.cos(a) + gy[Mi] * math.sin(a)))
        pw = np.median(np.abs(-gx[Mi] * math.sin(a) + gy[Mi] * math.cos(a)))
        r['travers'] = float(pw / max(pu, .02))
        if r['travers'] < .6:
            a += np.pi / 2
            r.update(axe=a, rect=etendue(g, a))
    if M.sum() < 30:
        return r
    u, w, h = (X * math.cos(a) + Z * math.sin(a))[M], (-X * math.sin(a) + Z * math.cos(a))[M], H[M]
    ut = (np.nan, np.nan)
    cote_tour = 0
    if 'clocher' in r:
        c = r['clocher']
        cu, cw = c['c'][0] * math.cos(a) + c['c'][1] * math.sin(a), -c['c'][0] * math.sin(a) + c['c'][1] * math.cos(a)
        ut = (cu - c['cote'] / 2 - 1.2, cu + c['cote'] / 2 + 1.2)
        cote_tour = float(np.sign(cw - np.median(w)))
    b = np.floor(u).astype(int)
    t = []
    for k in range(b.min(), b.max() + 1):
        q = b == k
        if q.sum() >= 4:
            t.append([k, np.percentile(w[q], 2) - .2, np.percentile(w[q], 98) + .2, np.percentile(h[q], 95)])
    t = np.array(t)
    if len(t) < 4:
        return r
    # (tranches mangées par le clocher : bord de ce côté inconnu, repris à la nef)
    pris = (t[:, 0] + 1 > ut[0]) & (t[:, 0] < ut[1])
    la = t[:, 2] - t[:, 1]
    sain = ~pris if (~pris).sum() >= 4 else np.ones(len(t), bool)
    m = float(np.median(la[sain]))
    coeur = sain & (np.abs(la - m) < max(1.2, .15 * m))
    if not coeur.any():
        coeur = sain
    g0, g1 = float(np.median(t[coeur, 1])), float(np.median(t[coeur, 2]))
    if cote_tour < 0:
        t[pris, 1] = np.minimum(t[pris, 1], g0) if t[pris, 1].size and np.median(t[pris, 1]) < g0 else g0
    elif cote_tour > 0:
        t[pris, 2] = g1
    def groupes(masque):
        o, k = [], 0
        while k < len(t):
            if masque[k]:
                j = k
                while j + 1 < len(t) and masque[j + 1]:
                    j += 1
                o.append((k, j))
                k = j
            k += 1
        return o
    tol = max(1.0, .08 * (g1 - g0))
    etroit = (t[:, 2] - t[:, 1]) < (g1 - g0) - 2 * tol
    deb, fin = 0, len(t) - 1
    while deb < fin and etroit[deb]:
        deb += 1
    while fin > deb and etroit[fin]:
        fin -= 1
    bouts = []
    for i0, i1 in ((0, deb - 1), (fin + 1, len(t) - 1)):
        if i1 < i0:
            bouts.append(None)
            continue
        q = t[i0:i1 + 1]
        lq = q[:, 2] - q[:, 1]
        fuite = abs(float(lq[0] - lq[-1])) > .45 * float(lq.max())
        bouts.append({'long': float(i1 - i0 + 1), 'larg': float(np.percentile(lq, 80)), 'wc': float(np.median((q[:, 1] + q[:, 2]) / 2)),
                      'faite': float(np.median(q[:, 3])), 'fuyant': bool(fuite or i1 - i0 < 2)})
    ailes = []
    for sg, bord, col in ((-1, g0, 1), (1, g1, 2)):
        dehors = (bord - t[:, 1] if sg < 0 else t[:, 2] - bord) > tol
        if sg == cote_tour:
            dehors &= ~pris
        for i0, i1 in groupes(dehors):
            if i1 - i0 < 2 or i1 < deb or i0 > fin:
                continue
            e = float(np.median(t[i0:i1 + 1, col]))
            z_ = (u > t[i0, 0]) & (u < t[i1, 0] + 1) & ((w < bord) if sg < 0 else (w > bord))
            if z_.sum() < 8:
                continue
            ailes.append({'u': (float(t[i0, 0]), float(t[i1, 0] + 1)), 'w': (e, float(bord)) if sg < 0 else (float(bord), e),
                          'egout': float(np.percentile(h[z_], 15)), 'faite': float(np.percentile(h[z_], 92))})
    wn = np.abs(w - (g0 + g1) / 2)
    dn = (g1 - g0) / 2
    corps = (u >= t[deb, 0]) & (u <= t[fin, 0] + 1)
    bord = corps & (wn > dn - 1.2) & (wn <= dn - .3)
    r.update(u=(float(t[deb, 0]), float(t[fin, 0] + 1)), larg=g1 - g0, wc=(g0 + g1) / 2, bouts=bouts, ailes=ailes,
             egout=float(np.median(h[bord])) if bord.any() else None, crete=float(np.median(t[deb:fin + 1, 3])))
    return r


def coupe_clocher(h, i, j, faitage):
    """(côté, fût, pointe) d'un clocher d'après l'aire de ses coupes horizontales, au demi-mètre ; None si la tour n'est pas nette.

    h : hauteurs au-dessus du sol, pas 0,5 m ; (i, j) : case du clocher. Le fût s'arrête là où la coupe perd un quart de son aire."""
    import numpy as np
    q = h[max(i - 9, 0):i + 10, max(j - 9, 0):j + 10]
    if not q.size or not np.isfinite(q).any():
        return None
    a, b = np.unravel_index(np.nanargmax(q), q.shape)
    i, j = max(i - 9, 0) + a, max(j - 9, 0) + b
    q = h[max(i - 9, 0):i + 10, max(j - 9, 0):j + 10]
    haut = float(np.nanmax(q))
    ys = np.arange(faitage + 1.5, haut, 0.5)
    if len(ys) < 4:
        return None
    cotes = np.array([(np.sum(q > y) * 0.25) ** 0.5 for y in ys])
    bas = cotes[:max(2, len(cotes) // 3)]
    cote = float(np.median(bas))
    if not 1.8 <= cote <= 9.0 or bas.max() > 1.5 * bas.min():
        return None
    fut = float(ys[np.nonzero(cotes >= 0.87 * cote)[0].max()]) + 0.25
    return round(cote, 1), round(fut, 1), round(haut, 1)


def fiche_mesuree(cle, nom, m, origine, tags=None):
    """Première fiche d'une église : ce que le relevé donne, et des formes neutres (jamais un bulbe inventé)."""
    est = []
    a = m['axe'] % (2 * math.pi)
    u0, u1, w0, w1 = m['rect']
    wc, l = m.get('wc', (w0 + w1) / 2), m.get('larg', w1 - w0)
    ailes = [dict(k) for k in m.get('ailes', [])]
    b0, b1 = m.get('bouts', (None, None))
    if 'u' in m:
        u0, u1 = m['u']
    # chevet : le bout qui se resserre ; à défaut, celui de l'est
    p0, p1 = (b['long'] * (1.6 if b['fuyant'] else 1.0) if b else 0.0 for b in (b0, b1))
    if abs(p0 - p1) >= 1.0:
        retourne = p0 > p1
    else:
        retourne = math.cos(a) < 0
        est.append('cap')
    if retourne:
        a = (a + math.pi) % (2 * math.pi)
        u0, u1, wc, b0, b1 = -u1, -u0, -wc, b1, b0
        for k in ailes:
            k['u'], k['w'] = (-k['u'][1], -k['u'][0]), (-k['w'][1], -k['w'][0])
    L = max(u1 - u0, 2.5)
    uc = (u0 + u1) / 2
    ca, sa = math.cos(a), math.sin(a)
    x, z = uc * ca - wc * sa, uc * sa + wc * ca
    if m['lidar'] and m.get('egout') and m.get('crete'):
        he = max(m['egout'], 1.9)
        hf = max(m['crete'], he + .12 * l)
    else:
        he = min(max(.45 * l, 2.6), 8.0)
        hf = he + .38 * l
        est.append('hauteurs')
    lat, lon = origine
    f = {'id': cle, 'nom': nom, 'place': [round(lat - z / EG.M_LAT, 7), round(lon + x / (EG.M_LAT * math.cos(math.radians(lat))), 7)],
         'cap': round((math.degrees(a) + 90) % 360, 1), 'nef': [round(L, 1), round(l - .4, 1), round(he, 1), round(hf, 1)]}
    if b1 and b1['fuyant']:
        f['chevet'] = ['pans', round(min(max(b1['larg'] / 2, 1.2), l / 2 - .2), 1)]
        if b1['long'] > b1['larg'] * .75:
            f['volumes'] = [[round(L / 2 - .1, 1), round(L / 2 + b1['long'] - b1['larg'] / 2, 1), round(b1['wc'] * (-1 if retourne else 1) - wc - b1['larg'] / 2, 1),
                             round(b1['wc'] * (-1 if retourne else 1) - wc + b1['larg'] / 2, 1), round(min(he, b1['faite'] * .8), 1), round(min(b1['faite'], hf), 1), 'croupe']]
            f['chevet'] = ['plat']
    elif b1:
        f['chevet'] = ['carre', round(b1['long'], 1), round(b1['larg'] - .4, 1), round(min(he, b1['faite'] * .78), 1), round(min(b1['faite'], hf), 1)]
    else:
        f['chevet'] = ['plat']
    for k in ailes:
        ku0, ku1, kw0, kw1 = k['u'][0] - uc, k['u'][1] - uc, k['w'][0] - wc, k['w'][1] - wc
        haut = min(k['faite'], hf)
        grand = haut > he + .3 and ku1 - ku0 < l
        # (transept : son faîtage va jusqu'à celui de la nef ; plus bas : appentis contre le mur)
        if grand:
            kw0, kw1 = (kw0, 0.0) if kw0 < 0 else (0.0, kw1)
        f.setdefault('volumes', []).append([round(ku0, 1), round(ku1, 1), round(kw0, 1), round(kw1, 1), round(min(max(k['egout'], 1.9), haut - .3), 1),
                                            round(haut, 1), 'travers' if grand else 'appentis_d' if kw0 < 0 else 'appentis_g'])
    c = m.get('clocher')
    if c:
        du, dw = c['c'][0] - x, c['c'][1] - z
        p = c['profil']
        petit = c['cote'] < 1.9 or m['sommet'] - m['faite'] < 3.0
        # haut du fût : là où le profil, du bord vers le centre, se met à monter en pente de coiffe
        cote = max(min(c['cote'], 8.5), .9)
        k = min(int(cote), 10)
        fut = max(p[max(k - 1, 0)], m['faite'] + .5)
        if m['sommet'] - fut < 1.0:
            fut = m['sommet'] - max(1.0, .12 * cote)
        f['clocher'] = {'pos': [round(du * ca + dw * sa, 1), round(-du * sa + dw * ca, 1)], 'cote': round(cote, 1), 'fut': round(fut, 1),
                        'haut': round(m['sommet'], 1), 'forme': 'campanile' if petit else 'pavillon'}
    if tags and (tags.get('start_date') or tags.get('wikidata')):
        f['annee'] = tags.get('start_date', '')
    f['source'] = ['https://www.openstreetmap.org/%s/%s' % ({'w': 'way', 'r': 'relation', 'n': 'node'}[cle[0]], cle[1:]) if cle[0] in 'wrn' else 'IGN BD TOPO ' + cle]
    if tags and tags.get('wikidata'):
        f['source'].append('https://www.wikidata.org/wiki/' + tags['wikidata'])
    f['mesure'] = 'lidar' if m['lidar'] else 'emprise'
    f['vu'] = False
    f['estime'] = est + ['style']
    return f


def recenser(releve, cache):
    station, origine = EG.origine_de(releve)
    os.makedirs(cache, exist_ok=True)
    points = lignes(releve)
    d = EG.lire_fiches(station)
    connus = {f['id'] for f in d['eglises']}
    jeu = lambda lat, lon: EG.en_jeu({'place': (lat, lon)}, origine)
    nouvelles = [e for e in lieux_de_culte(points, jeu, cache, station) if e['id'] not in connus]
    for e in nouvelles:
        d['eglises'].append(fiche_mesuree(e['id'], e['nom'], mesurer(e['g'], dalles(e['g'], origine, cache, e['id'])), origine, e['tags']))
    ecrire_fiches(station, d)
    print('%s : %d fiches, dont %d nouvelles à habiller (style, façade, clocher)' % (station, len(d['eglises']), len(nouvelles)))


def ecrire_fiches(station, d):
    """Une fiche par ligne : le fichier se corrige à la main."""
    os.makedirs(EG.DOSSIER, exist_ok=True)
    tete = {k: v for k, v in d.items() if k != 'eglises'}
    with open(os.path.join(EG.DOSSIER, station + '.json'), 'w', encoding='utf-8') as s:
        s.write('{\n' + ''.join('"%s": %s,\n' % (k, json.dumps(v, ensure_ascii=False)) for k, v in tete.items()) + '"eglises": [\n')
        s.write(',\n'.join(json.dumps(f, ensure_ascii=False) for f in d['eglises']))
        s.write('\n]\n}\n')
