#!/usr/bin/env python3
"""Bâtiments relevés d'une station : volumes et toits lus au LiDAR, façades lues sur photo ou estimées.

    python outils/batiments_releves.py RELEVE CACHE [--complement=FICHIER] [--rapport=FICHIER.json]

Écrit RELEVE/moteur/batiments.bin (voir FORMAT), annexe du paquet de la station : elle remplace, dans ses zones, les
bâtiments de decor.bin, et sert aussi sans décor haute définition et dans la page web. CACHE garde les données
téléchargées (à relancer sans réseau). Demande numpy, pillow et shapely, comme les autres outils de fabrication.

Sources (licence ouverte Etalab 2.0, © IGN) : BD TOPO (emprises, étages, usage), LiDAR HD (modèles de surface et de
terrain au demi-mètre), BD ORTHO (teinte des toits). Façades : `outils/complements/batiments/<station>.json`, une fiche
par bâtiment (identifiant BD TOPO « cleabs ») :

    {"zones": [[lat, lon, rayon_m, "nom"]],        # cinquième valeur « ch » ou « it » hors de France (outils/lieux_voisins.py)
     "types": {"nom": FICHE},                       # façades types, réutilisables
     "defauts": {"chalet": ["nom", …], "immeuble": […], "equipement": […], "leger": […], "eglise": […]},
     "defauts_zones": {"nom de zone": {"chalet": […], …}},   # famille d'un village, si elle diffère
     "batiments": {"BATIMENT…": "nom" ou FICHE}}    # lus sur photo, ou corrigés à la main

FICHE : "murs", "bas", "haut" : "matière#rrggbb[/niveaux]" (bois, bois_vertical, tavaillon, pierre, crepi, metal) ;
"balcons" : "filants|separes|loggias|aucun[#rrggbb]" ; "cotes" : "NESO" (façades à balcons) ; "fenetres" :
"normales|baies|bandeaux|rares|aucune" ; "etages" ; "toit" : "#rrggbb" ; "supprimer": true ; "corps": [{"contour":
[[x, z]…], "h": m, "pente": [a, b]}] (volumes imposés, repère du jeu ; h au-dessus du sol, pour x = z = 0 si une pente est
donnée) ; "tours": true (cages d'escalier rondes dans la matière du
"bas", de haut en bas) ; "fleche": hauteur en mètres de la flèche d'un clocher, posée sur le corps ; "base": nom de type.
Tout ce qui n'est ni mesuré ni lu est marqué dans l'octet `estime` du bâtiment.
"""
import io
import json
import math
import os
import re
import struct
import sys
import time
import urllib.request

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import volumes_batiments as V  # noqa: E402

FORMAT = """batiments.bin, petit-boutiste. En-tête : 'PNBR', u32 version (1), u32 nb de zones, u32 nb de bâtiments.
Zone : i32 x, i32 z (dm, repère du jeu), u32 rayon (dm) : les bâtiments de decor.bin y sont remplacés par ceux d'ici.
Bâtiment (40 octets) : u8 nb de corps, u8 style (0 chalet, 1 immeuble, 2 équipement, 3 léger, 4 église), u8 estime (bits : 1 volumes,
2 étages, 4 façade), u8 hauteur d'étage (2 cm), u8 niveaux du bas, u8 niveaux du haut, u8 balcons (0 aucun, 1 filants, 2 séparés,
3 loggias), u8 côtés à balcons (bits N 1, E 2, S 4, O 8), u8 fenêtres (0 normales, 1 baies, 2 bandeaux, 3 rares, 4 aucune), u8 × 3
matières (murs, bas, haut : genre de facade.gdshader), 5 × RVB (murs, bas, haut, balcons, toit), u8 réservé, i16 niveau 0 (cm),
i32 x0, i32 z0 (dm), u16 flèche de clocher (dm). Les hauteurs se comptent depuis le sol moyen : moyenne du sol sous tous les sommets des corps.
Corps : u8 n, u8 tour (1 : cage ronde, toute dans la matière du bas), i16 h (cm, au point x0, z0), i16 a, i16 b (toit : h + (a·dx + b·dz) / 1000), n × (i16 dx, i16 dz) (dm),
n × u8 pied du mur de l'arête i → i+1 : 0 le sol, 255 mur caché, v la hauteur (v − 61) × 0,3 m (toit du voisin)."""

M_LAT = 111320.0
PAS = V.PAS
MATIERES = {'bois': 0, 'bois_vertical': 1, 'pierre': 2, 'crepi': 3, 'tavaillon': 8, 'metal': 9}
BALCONS = {'aucun': 0, 'filants': 1, 'separes': 2, 'loggias': 3}
FENETRES = {'normales': 0, 'baies': 1, 'bandeaux': 2, 'rares': 3, 'aucune': 4}
STYLES = ('chalet', 'immeuble', 'equipement', 'leger', 'eglise')
WMS = 'https://data.geopf.fr/wms-r?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:4326'
COUCHES = {'mns': ('IGNF_LIDAR-HD_MNS_ELEVATION.ELEVATIONGRIDCOVERAGE.WGS84G', 'image/x-bil;bits=32'),
           'mnt': ('IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.WGS84G', 'image/x-bil;bits=32'),
           'ortho': ('ORTHOIMAGERY.ORTHOPHOTOS', 'image/jpeg')}
REPONSE_MAX = 64 << 20
H_BATI = 1.8              # m au-dessus du sol : en dessous, dalle, terrasse ou bâtiment démoli
ETAGE = 2.8               # m, ESTIMÉ quand le nombre d'étages n'est pas donné


def lire(u):
    for essai in range(5):
        try:
            with urllib.request.urlopen(u, timeout=180) as r:
                d = r.read(REPONSE_MAX + 1)
            if len(d) > REPONSE_MAX:
                raise RuntimeError('réponse trop grosse')
            return d
        except OSError as e:
            print(' reprise', str(e)[:100], flush=True)
            time.sleep(6 + 10 * essai)
    raise RuntimeError(u)


class Lieu:
    """Repère du jeu d'une station, et les couches de l'IGN autour d'une zone."""

    def __init__(self, station, cache):
        self.lat, self.lon = float(station['origine']['lat']), float(station['origine']['lon'])
        self.m_lon = M_LAT * math.cos(math.radians(self.lat))
        self.cache = cache

    def jeu(self, lat, lon):
        return (lon - self.lon) * self.m_lon, (self.lat - lat) * M_LAT

    def _bbox(self, x0, z0, x1, z1):
        return '%.8f,%.8f,%.8f,%.8f' % (self.lat - z1 / M_LAT, self.lon + x0 / self.m_lon, self.lat - z0 / M_LAT, self.lon + x1 / self.m_lon)

    def couche(self, nom, x0, z0, n):
        """Dalle carrée de n mailles de PAS m, coin nord-ouest en x0, z0."""
        f = os.path.join(self.cache, '%s_%d_%d_%d.bin' % (nom, x0, z0, n))
        k = 3 if nom == 'ortho' else 1
        if not os.path.exists(f):
            c, fmt = COUCHES[nom]
            a = np.zeros((n, n, k), 'u1' if k == 3 else '<f4')
            t = 1000
            for i in range(0, n, t):
                for j in range(0, n, t):
                    h, w = min(t, n - i), min(t, n - j)
                    b = self._bbox(x0 + j * PAS, z0 + i * PAS, x0 + (j + w) * PAS, z0 + (i + h) * PAS)
                    d = lire('%s&LAYERS=%s&BBOX=%s&WIDTH=%d&HEIGHT=%d&FORMAT=%s' % (WMS, c, b, w, h, fmt))
                    if k == 3:
                        from PIL import Image
                        a[i:i + h, j:j + w] = np.asarray(Image.open(io.BytesIO(d)).convert('RGB'))
                    else:
                        a[i:i + h, j:j + w, 0] = np.frombuffer(d, '<f4').reshape(h, w)
            a.tofile(f + '.tmp')
            os.replace(f + '.tmp', f)
            print(nom, n, flush=True)
        if k == 3:
            return np.fromfile(f, 'u1').reshape(n, n, 3)
        a = np.fromfile(f, '<f4').reshape(n, n)
        a[(a < -100) | (a > 5000)] = np.nan
        return a

    def emprises(self, x0, z0, cote):
        f = os.path.join(self.cache, 'batiment_%d_%d_%d.json' % (x0, z0, cote))
        if not os.path.exists(f):
            out = []
            while True:
                g = json.loads(lire('https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:batiment'
                                    '&COUNT=5000&STARTINDEX=%d&SORTBY=cleabs&OUTPUTFORMAT=application/json&SRSNAME=urn:ogc:def:crs:EPSG::4326'
                                    '&BBOX=%s,urn:ogc:def:crs:EPSG::4326' % (len(out), self._bbox(x0, z0, x0 + cote, z0 + cote))))['features']
                out += g
                if len(g) < 5000 or len(out) >= 100000:
                    break
            json.dump(out, open(f, 'w'))
        r = []
        for e in json.load(open(f)):
            p, g = e['properties'], e['geometry']
            if p.get('etat_de_l_objet') not in (None, 'En service'):
                continue
            polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
            for k, po in enumerate(polys):
                # (le service rend lat, lon ou lon, lat : en France, la latitude est la plus grande des deux)
                a = [[self.jeu(max(q[0], q[1]), min(q[0], q[1])) for q in an] for an in po]
                r.append((p['cleabs'] + ('' if k == 0 else '.%d' % k), p, a))
        return r


def fiche(c, f, prof=0):
    if isinstance(f, str):
        f = c['types'][f]
    if 'base' in f and prof < 4:
        return {**fiche(c, f['base'], prof + 1), **{k: v for k, v in f.items() if k != 'base'}}
    return dict(f)


def _teinte(t):
    return tuple(int(t[k:k + 2], 16) for k in (0, 2, 4))


def _bande(t, defaut):
    """(matière, teinte, niveaux) de « matière#rrggbb/niveaux »."""
    if not t:
        return defaut
    m = re.fullmatch(r'(\w+)#([0-9a-f]{6})(?:/(\d+))?', t)
    if not m or m[1] not in MATIERES:
        raise SystemExit('façade illisible : %r' % t)
    return MATIERES[m[1]], _teinte(m[2]), int(m[3] or 0)


def style_de(p, aire, h):
    u = (p.get('usage_1') or '') + ' ' + (p.get('nature') or '')
    if 'Eglise' in u or 'Chapelle' in u:
        return 4
    if (p.get('construction_legere') and h < 6.0) or aire < 25.0:
        return 3
    if aire > 400.0 and ('Industriel' in u or (('Commercial' in u or 'Sportif' in u) and h < 9.0)):
        return 2
    return 0 if h < 10.5 and aire < 260.0 else 1


def deux_pans(poly, y, h, pente=0.36):
    """Toit à deux pans de part et d'autre du grand axe ; `h` à mi-pan au-dessus du sol `y` (bâtiment sans mesure : ESTIMÉ)."""
    from shapely.ops import split
    r = list(poly.minimum_rotated_rectangle.exterior.coords)
    a, b, c = r[0], r[1], r[2]
    if math.dist(a, b) < math.dist(b, c):
        a, b, c = b, c, r[3]
    lx, lz = (b[0] - a[0]) / math.dist(a, b), (b[1] - a[1]) / math.dist(a, b)
    m, d = poly.minimum_rotated_rectangle.centroid, math.dist(b, c) / 2
    axe = V.shapely.LineString([(m.x - lx * 500, m.y - lz * 500), (m.x + lx * 500, m.y + lz * 500)])
    out = []
    for q in split(poly, axe).geoms:
        if q.geom_type != 'Polygon' or q.area < 2.0:
            continue
        k = -pente if (q.centroid.x - m.x) * -lz + (q.centroid.y - m.y) * lx > 0 else pente
        px, pz = -lz * k, lx * k
        out.append([q, (y + h + pente * d / 2 - px * m.x - pz * m.y, px, pz)])
    return out


def relever(lieu, zone, compl):
    """Bâtiments d'une zone, corps en altitude, et mesures de position."""
    x, z, r = zone
    cote = 2 * int(math.ceil((r + 40.0) / 50.0)) * 50
    x0, z0 = math.floor(x - cote / 2), math.floor(z - cote / 2)
    n = int(cote / PAS)
    mns, mnt, ortho = (lieu.couche(c, x0, z0, n) for c in ('mns', 'mnt', 'ortho'))
    mnh = mns - mnt
    estime = getattr(lieu, 'sans_surface', False)          # (hauteur de la carte seule, toit à deux pans)
    gros = getattr(lieu, 'maille', PAS) > 1.0          # (modèle de surface à 2 m : bords étalés, peu de corps par toit)
    gx, gz = np.meshgrid(x0 + (np.arange(n) + 0.5) * PAS, z0 + (np.arange(n) + 0.5) * PAS)

    def sol(px, pz):
        return float(mnt[min(max(int((pz - z0) / PAS), 0), n - 1), min(max(int((px - x0) / PAS), 0), n - 1)])

    out = []
    for cle, p, anneaux in lieu.emprises(x0, z0, cote):
        poly = V.polygone(anneaux)
        if poly is None or poly.area < 12.0 or poly.centroid.distance(V.shapely.Point(x, z)) > r:
            continue
        f = compl.get('batiments', {}).get(cle)
        f = fiche(compl, f) if f is not None else None
        if f and f.get('supprimer'):
            continue
        a, b, c, d = poly.bounds
        if a < x0 or b < z0 or c > x0 + cote or d > z0 + cote:
            continue
        dx, dz, note, note0 = (0.0, 0.0, 0.0, 0.0) if estime else V.recaler(poly, mnh, x0, z0)
        poly = poly.simplify(0.3)
        for trou in (f or {}).get('couper', []):       # (halle de remontée sous le même toit : un édifice la dessine ; contour [x, z] du jeu)
            reste = poly.difference(V.Polygon(trou))
            poly = max(getattr(reste, 'geoms', [reste]), key=lambda g: g.area)
        s = (slice(int((b - z0) / PAS), int((d - z0) / PAS) + 1), slice(int((a - x0) / PAS), int((c - x0) / PAS) + 1))
        px, pz, ph, pm = (t[s].ravel().astype(float) for t in (gx, gz, mns, mnh))
        dedans = V._dans(poly, px, pz) & np.isfinite(ph) & np.isfinite(pm)
        m = V._dans(poly.buffer(-1.3 if gros else -0.6), px, pz) & dedans
        if m.sum() < 16:
            m = dedans
        corps = []
        if f and f.get('corps'):
            y = float(np.median(ph[dedans] - pm[dedans])) if dedans.any() else sol(*poly.centroid.coords[0])
            corps = [[V.Polygon(k['contour']), (y + k['h'], *k.get('pente', (0.0, 0.0)))] for k in f['corps']]
        elif m.sum() >= 6:
            maxi = int(min(10, 2 + poly.area / 110.0) if gros else min(60, max(10, 8 + poly.area / 30.0)))
            for q, pl in V.decouper(poly, px[m], pz[m], ph[m], maxi):
                i = V._dans(q, px, pz) & m
                if i.any() and np.median(pm[i]) >= H_BATI:
                    corps.append([q, borner(q, pl, px[i], pz[i], ph[i])])
        mesure = bool(corps)
        if not corps and gros and (estime or np.isfinite(ph).any()):          # (plus récent que le vol : étages de la carte, sinon deux)
            e = p.get('nombre_d_etages') or (1 if p.get('construction_legere') or poly.area < 40.0 else 2)
            corps = deux_pans(poly, sol(*poly.centroid.coords[0]), p['hauteur'] if estime else ETAGE * e + 0.3)
        if not corps:
            continue
        im = ortho[s].reshape(-1, 3)[m & (pm > H_BATI)]
        toit = (110, 112, 116)
        if len(im) >= 8:
            # (ombres écartées ; photo prise en plein soleil, ramenée à une teinte de matière : facteur ESTIMÉ)
            lum = im.sum(1)
            toit = tuple(int(v * 0.72) for v in np.median(im[lum >= np.percentile(lum, 45)], 0))
        out.append({'cle': cle, 'p': p, 'corps': corps, 'aire': poly.area, 'c': (poly.centroid.x, poly.centroid.y), 'fiche': f,
                    'toit': toit, 'sol_en': sol, 'dx': dx, 'dz': dz, 'note': note, 'note0': note0, 'mesure': mesure and not (f and f.get('corps'))})
    ecreter(out)
    pieds(out)
    return out


def borner(q, pl, x, z, h):
    """Pan ajusté à un corps, sans coin à plus de 2 m des hauteurs lues dessus : un seul pan raide posé sur un toit à quatre
    pans montait un presbytère à dix niveaux. Sinon : pan réajusté aux points du corps, pente réduite jusqu'à tenir."""
    bas, haut = np.percentile(h, 3) - 1.0, np.percentile(h, 97) + 1.0
    coins = np.array(q.exterior.coords)

    def tient(p):
        y = p[0] + p[1] * coins[:, 0] + p[2] * coins[:, 1]
        return y.max() <= haut + 1.0 and y.min() >= bas - 1.0
    if tient(pl):
        return pl
    cx, cz = float(x.mean()), float(z.mean())
    if len(h) >= 6:
        m = np.linalg.lstsq(np.column_stack([np.ones(len(h)), x - cx, z - cz]), h, rcond=None)[0]
    else:
        m = (float(np.median(h)), 0.0, 0.0)
    m0 = float(np.clip(m[0], bas, haut))
    e = m[1] * (coins[:, 0] - cx) + m[2] * (coins[:, 1] - cz)
    k = min(1.0, (haut - m0) / max(e.max(), 1e-6), (m0 - bas) / max(-e.min(), 1e-6))
    a, b = float(m[1] * k), float(m[2] * k)
    if math.hypot(a, b) > V.PENTE_MAXI:          # (bord de gradin étroit : palier, jamais une lame dressée)
        return float(np.median(h)), 0.0, 0.0
    return (m0 - a * cx - b * cz, a, b)


def ecreter(bats):
    """Arbre au-dessus d'une cabane, grue, pylône : le LiDAR en fait une tour. Un petit corps bien plus haut que la hauteur de la
    BD TOPO (sans hauteur : plus de 9 m sur moins de 60 m²) et qu'aucun corps voisin ne confirme est ramené à cette hauteur."""
    tous = []
    for b in bats:
        hb = b['p'].get('hauteur') or 0.0
        lim = max(1.8 * hb, hb + 7.0) if hb else (9.0 if b['aire'] < 60.0 else math.inf)
        # (chalet d'un étage sous les sapins : la hauteur de la carte est celle des arbres aussi, le nombre d'étages tranche)
        et = int(b['p'].get('nombre_d_etages') or 0)
        if et and hb and b['aire'] < 300.0:
            lim = min(lim, max(4.0 * et + 9.0, hb + 6.0))
        eglise = style_de(b['p'], b['aire'], 9.0) == 4
        for k in b['corps']:
            (q, pl), c = k, k[0].centroid
            h = pl[0] + pl[1] * c.x + pl[2] * c.y - b['sol_en'](c.x, c.y)
            tous.append([b, k, h, h > lim and q.area < 150.0 and not eglise and b['mesure']])
    surs = [t for t in tous if not t[3]]
    arbre = V.shapely.STRtree([t[1][0] for t in surs])
    for b, k, h, douteux in tous:
        if not douteux or any(surs[i][2] > 0.7 * h for i in arbre.query(k[0].buffer(12.0), predicate='intersects')):
            continue
        reste = [t[2] for t in surs if t[0] is b]
        bon = float(np.median(reste)) if reste else (b['p'].get('hauteur') or 2.5) + 0.5
        et = int(b['p'].get('nombre_d_etages') or 0)
        if not reste and et and b['aire'] < 300.0 and bon > 4.0 * et + 9.0:
            bon = 3.0 * et + 4.0
        c = k[0].centroid
        k[1] = (b['sol_en'](c.x, c.y) + bon, 0.0, 0.0)
        b['ecrete'] = max(b.get('ecrete', 0.0), h - bon)


def _aligne(a, b, c, tol):
    """Vrai si b est sur le segment a-c, à `tol` mètres près."""
    lg = math.dist(a, c)
    if lg < 0.05:
        return False
    ux, uz = (c[0] - a[0]) / lg, (c[1] - a[1]) / lg
    u = (b[0] - a[0]) * ux + (b[1] - a[1]) * uz
    return 0.0 < u < lg and abs((b[0] - a[0]) * uz - (b[1] - a[1]) * ux) < tol


def droit(c):
    """Contour sans ses sommets inutiles : un mur droit est une seule arête, sinon ses fenêtres se calent par tranches."""
    i = 0
    while len(c) > 3 and i < len(c):
        a, b, d = c[i - 1], c[i], c[(i + 1) % len(c)]
        # (sommet sur le mur, doublon, ou pointe sans épaisseur : arrondie au décimètre elle croiserait le contour)
        aire2 = abs((b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0]))
        if _aligne(a, b, d, 0.04) or math.dist(a, b) < 0.15 or aire2 < 0.12 * max(math.dist(a, b), math.dist(b, d)):
            del c[i]
            i = max(i - 1, 0)
        else:
            i += 1
    return c


def recoudre(pts, pied):
    """Réunit les tranches d'un mur droit de même pied (le sol, un mur caché, ou des toits voisins à moins de 60 cm)."""
    pts, pied = list(pts), list(pied)
    i = 0
    while len(pts) > 3 and i < len(pts):
        a, b = pied[i - 1], pied[i]
        nombre = isinstance(a, float) and isinstance(b, float)
        if (a == b or (nombre and abs(a - b) < 0.6)) and _aligne(pts[i - 1], pts[i], pts[(i + 1) % len(pts)], 0.05):
            pied[i - 1] = min(a, b) if nombre else a
            del pts[i], pied[i]
            i = max(i - 1, 0)
        else:
            i += 1
    return pts, pied


def pieds(bats):
    """Arêtes : coupées aux coins des voisins, puis pied visible de chaque mur (None : le sol ; altitude du toit voisin ; 'cache')."""
    tous = [(bi, ci, q, pl) for bi, b in enumerate(bats) for ci, (q, pl) in enumerate(b['corps'])]
    arbre = V.shapely.STRtree([t[2] for t in tous])

    def haut(pl, x, z):
        return pl[0] + pl[1] * x + pl[2] * z

    for bi, b in enumerate(bats):
        b['aretes'] = []
        for ci, (q, pl) in enumerate(b['corps']):
            q = V.Polygon(q.exterior, [t for t in q.interiors if V.Polygon(t).area > 0.5])
            if q.buffer(-0.05).is_empty:          # (lame sans épaisseur laissée par une coupe)
                continue
            q = V.shapely.geometry.polygon.orient(V.shapely.remove_repeated_points(q, 0.05), 1.0)
            c = droit(list(q.exterior.coords)[:-1])
            if not V.Polygon([(round(x, 1), round(z, 1)) for x, z in c]).is_valid:
                # (redent plus fin que l'arrondi : gommé, sinon le contour se croise et le toit ne se dessine pas)
                g = q.buffer(-0.3, join_style=2).buffer(0.3, join_style=2)
                if g.geom_type == 'Polygon' and g.area > 0.8 * q.area:
                    c = droit(list(V.shapely.geometry.polygon.orient(g, 1.0).exterior.coords)[:-1])
            if len(c) < 3:
                continue
            vois = [tous[k] for k in arbre.query(q.buffer(0.5)) if (tous[k][0], tous[k][1]) != (bi, ci)]
            coins = [p for v in vois for p in v[2].exterior.coords]
            pts = []
            for i, p0 in enumerate(c):
                p1 = c[(i + 1) % len(c)]
                lg = math.dist(p0, p1)
                pts.append(p0)
                if lg < 1.3:
                    continue
                ux, uz = (p1[0] - p0[0]) / lg, (p1[1] - p0[1]) / lg
                der = 0.0
                for u in sorted((p[0] - p0[0]) * ux + (p[1] - p0[1]) * uz for p in coins
                                if abs((p[0] - p0[0]) * uz - (p[1] - p0[1]) * ux) < 0.25):
                    if u > der + 0.6 and u < lg - 0.6:
                        pts.append((p0[0] + ux * u, p0[1] + uz * u))
                        der = u
            if len(pts) > 255:
                pts = c[:255]
            pied = []
            for i, p0 in enumerate(pts):
                p1 = pts[(i + 1) % len(pts)]
                lg = math.dist(p0, p1) or 1e-6
                nx, nz = (p1[1] - p0[1]) / lg, -(p1[0] - p0[0]) / lg
                bas, tout = math.inf, True
                for u in (0.2, 0.5, 0.8):
                    x, z = p0[0] + (p1[0] - p0[0]) * u + nx * 0.35, p0[1] + (p1[1] - p0[1]) * u + nz * 0.35
                    y = [haut(v[3], x, z) for v in vois if v[2].covers(V.shapely.Point(x, z))]
                    if not y:
                        bas, tout = None, False
                        break
                    bas = min(bas, max(y))
                    tout = tout and max(y) >= haut(pl, x, z) - 0.25
                pied.append('cache' if tout else bas)
            pts, pied = recoudre(pts, pied)
            b['aretes'].append([pts, pl, pied])


def hacher(t):
    h = 2166136261
    for c in t.encode():
        h = ((h ^ c) * 16777619) & 0xffffffff
    return h >> 7


def habiller(bats, compl):
    """Façades : fiche lue, sinon celle du bâtiment lu le plus proche de même allure, sinon un type par défaut (estimés)."""
    for b in bats:
        sols = [b['sol_en'](x, z) for pts, _, _ in b['aretes'] for x, z in pts]
        b['sol'] = float(np.nanmean(sols))
        b['bas'] = float(np.nanpercentile(sols, 12))
        polys = [V.Polygon(pts) for pts, _, _ in b['aretes']]
        ar = np.array([q.area for q in polys])
        hs = np.array([a[1][0] + a[1][1] * q.centroid.x + a[1][2] * q.centroid.y for a, q in zip(b['aretes'], polys)])
        o = np.argsort(hs)
        b['haut'] = float(hs[o][min(np.searchsorted(np.cumsum(ar[o]), 0.6 * ar.sum()), len(o) - 1)])
        b['h'] = b['haut'] - b['bas']
        b['style'] = style_de(b['p'], b['aire'], b['h'])
        b['lu'] = bool(b['fiche'] and b['fiche'].get('murs'))
    lus = [(b, dict(b['fiche'])) for b in bats if b['lu']]
    for b in bats:
        f = b['fiche'] or {}
        if not b['lu']:
            v = [q for q in lus if q[0]['style'] == b['style'] and 0.45 < q[0]['h'] / max(b['h'], 1.0) < 2.2 and math.dist(q[0]['c'], b['c']) < 70.0]
            if v:
                g = {k: w for k, w in min(v, key=lambda q: math.dist(q[0]['c'], b['c']))[1].items()
                     if k in ('murs', 'bas', 'haut', 'balcons', 'cotes', 'fenetres')}
            else:
                d = {**compl['defauts'], **compl.get('defauts_zones', {}).get(b.get('zone'), {})}[STYLES[b['style']]]
                g = fiche(compl, d[hacher(b['cle']) % len(d)])
            f = {**g, **f}
        b['fiche'] = f


def ronde(pts, h):
    """Cage d'escalier ronde : petit corps haut, presque un cercle."""
    n = len(pts)
    aire = abs(sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))) / 2
    tour = sum(math.dist(pts[i], pts[(i + 1) % n]) for i in range(n))
    return n >= 7 and h > 8 and 8 < aire < 60 and 4 * math.pi * aire > 0.86 * tour * tour


def ecrire(zones, bats, sortie):
    o = bytearray(struct.pack('<4sIII', b'PNBR', 1, len(zones), len(bats)))
    for x, z, r in zones:
        o += struct.pack('<iiI', round(x * 10), round(z * 10), round(r * 10))
    for b in bats:
        f = b['fiche']
        etages = f.get('etages') or b['p'].get('nombre_d_etages')
        h = max(b['h'], 2.4)
        connu = bool(etages) and 2.3 <= h / etages <= 3.6
        if not connu:
            etages = max(1, round((h - 0.2) / ETAGE))
        pas = min(max((h - 0.2) / etages, 2.3), 3.8)
        murs = _bande(f.get('murs'), (0, (110, 74, 50), 0))
        bas = _bande(f.get('bas'), (murs[0], murs[1], 0))
        haut = _bande(f.get('haut'), (murs[0], murs[1], 0))
        bal, _, tb = (f.get('balcons') or 'aucun').partition('#')
        cotes = sum({'N': 1, 'E': 2, 'S': 4, 'O': 8}[k] for k in f.get('cotes', 'ESO'))
        est = (0 if b['mesure'] else 1) | (0 if connu else 2) | (0 if b['lu'] else 4)
        toit = _teinte(f['toit'][1:]) if f.get('toit') else b['toit']
        x0, z0 = round(b['c'][0] * 10), round(b['c'][1] * 10)
        corps = b['aretes'][:255]
        o += struct.pack('<12B', len(corps), b['style'], est, round(pas * 50), min(bas[2], 40), min(haut[2], 40), BALCONS[bal], cotes,
                         FENETRES[f.get('fenetres', 'normales')], murs[0], bas[0], haut[0])
        o += bytes(murs[1] + bas[1] + haut[1] + (_teinte(tb) if tb else murs[1]) + toit)
        o += struct.pack('<BhiiH', 0, round((b['bas'] - b['sol']) * 100), x0, z0, round(min(max(float(f.get('fleche', 0)), 0), 40) * 10))
        for pts, pl, pied in corps:
            hc = pl[0] + pl[1] * x0 / 10 + pl[2] * z0 / 10 - b['sol']
            # (le moteur refuse le fichier entier pour un seul corps hors limites : le dire ici, pas en jeu)
            if len(pts) < 3 or max(abs(pl[1]), abs(pl[2])) > 3.0:
                raise SystemExit('corps hors limites du moteur : %s, pente %.2f %.2f' % (b['cle'], pl[1], pl[2]))
            o += struct.pack('<BBhhh', len(pts), int(bool(f.get('tours')) and ronde(pts, hc)), max(-32000, min(32000, round(hc * 100))), round(pl[1] * 1000), round(pl[2] * 1000))
            for x, z in pts:
                o += struct.pack('<hh', round(x * 10) - x0, round(z * 10) - z0)
            o += bytes(255 if k == 'cache' else 0 if k is None else max(1, min(254, 61 + round((k - b['sol']) / 0.3))) for k in pied)
    os.makedirs(os.path.dirname(sortie), exist_ok=True)
    with open(sortie + '.tmp', 'wb') as s:
        s.write(o)
    os.replace(sortie + '.tmp', sortie)
    return len(o)


def a_garder(candidats, vus, rects):
    """Ni un bâtiment déjà pris par une autre zone, ni un édifice dessiné à part (rectangles « remplace »). Les églises sont
    toujours gardées : le jeu ne les passe que là où son module d'églises en dessine vraiment une (eglises.couvre)."""
    return [q for q in candidats if q['cle'] not in vus
            and not any(r[0] <= q['c'][0] <= r[2] and r[1] <= q['c'][1] <= r[3] for r in rects)]


def main(args):
    opts = dict(a[2:].split('=', 1) for a in args if a.startswith('--') and '=' in a)
    releve, cache = [a for a in args if not a.startswith('--')]
    station = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    compl = opts.get('complement') or os.path.join(os.path.dirname(os.path.abspath(__file__)), 'complements', 'batiments', station['id'] + '.json')
    compl = json.load(open(compl, encoding='utf-8'))
    os.makedirs(cache, exist_ok=True)
    lieu = Lieu(station, cache)
    lieux, voies = {'fr': lieu}, None
    for p in {z[4] for z in compl['zones'] if len(z) > 4} - {'fr'}:
        import lieux_voisins
        lieux_voisins.LieuSuisse.direct = '--direct' in args          # (sans l'index de swisstopo, en panne)
        lieux[p] = lieux_voisins.LIEUX[p](station, cache)
        lieux[p].releve = releve
        from shapely.geometry import Polygon
        voies = lieux_voisins.a_degager(releve)
    zones = [(*lieu.jeu(z[0], z[1]), float(z[2])) for z in compl['zones']]
    # bâtiments dessinés à part (edifices.json, rectangles « remplace ») : pas en double, comme dans decor.bin
    fe = os.path.join(releve, 'moteur', 'edifices.json')
    rects = [r for e in json.load(open(fe, encoding='utf-8')).get('edifices', []) for r in e.get('remplace', [])] if os.path.isfile(fe) else []
    bats, vus = [], set()
    for z, d in zip(zones, compl['zones']):
        b = a_garder(relever(lieux[d[4] if len(d) > 4 else 'fr'], z, compl), vus, rects)
        if voies is not None and len(d) > 4 and d[4] != 'fr':          # (quai couvert sur la voie, où la gare du jeu est déjà, ou axe de piste)
            b = [q for q in b if not any(voies.intersects(Polygon(a[0]).buffer(0)) for a in q['aretes'])]
        for q in b:
            q['zone'] = d[3]
        bats += b
        vus |= {q['cle'] for q in b}
    habiller(bats, compl)
    taille = ecrire(zones, bats, os.path.join(releve, 'moteur', 'batiments.bin'))
    print('%d bâtiments, %d corps, %d sommets, façade lue sur %d, étages donnés sur %d ; %d Ko' % (
        len(bats), sum(len(b['aretes']) for b in bats), sum(len(a[0]) for b in bats for a in b['aretes']), sum(b['lu'] for b in bats),
        sum(bool(b['p'].get('nombre_d_etages')) for b in bats), taille >> 10))
    e = [b for b in bats if b.get('ecrete')]
    print('tours écartées (arbre, grue ou pylône lu au LiDAR) :', len(e), ', '.join('%s −%.0f m' % (b['cle'], b['ecrete']) for b in e[:6]))
    inconnus = set(compl.get('batiments', {})) - vus
    if inconnus:
        print('fiches sans bâtiment posé (démoli, sous 1,8 m, supprimé ou hors zone) :', ', '.join(sorted(inconnus)))
    if 'rapport' in opts:
        json.dump([{**{k: b[k] for k in ('cle', 'dx', 'dz', 'note', 'note0', 'style', 'h', 'bas', 'sol', 'aire', 'c', 'lu', 'toit')},
                    'corps': [[a[0], a[1]] for a in b['aretes']]} for b in bats], open(opts['rapport'], 'w'))


if __name__ == '__main__':
    main(sys.argv[1:])
