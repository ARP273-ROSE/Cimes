#!/usr/bin/env python3
"""Pack haute définition d'une station (ordinateurs) : relief au mètre, arbres et photo aérienne de l'IGN
(LiDAR HD et BD ORTHO, Licence Ouverte Etalab 2.0) en France, de swisstopo (swissALTI3D, swissSURFACE3D Raster, SWISSIMAGE,
données ouvertes OGD) en Suisse. Repris de l'outil du simulateur de
Tignes – Val d'Isère, rendu indépendant du lieu : la grille est celle du relevé (outils/releve_station.py).

  pack_hd_station.py RELEVE telecharger DOSSIER [mnt|mnh|ortho …]
  pack_hd_station.py RELEVE lambert DOSSIER      MNT sur la grille d'origine du LiDAR, à lancer avant « relief »
  pack_hd_station.py RELEVE suisse DOSSIER       là où la France n'a rien : relief et photo aérienne de swisstopo
  pack_hd_station.py RELEVE aoste DOSSIER --vda=FICHIER   Vallée d'Aoste : relief à 2 m de la Région, converti
  pack_hd_station.py RELEVE ortho_secours DOSSIER  là où aucune source n'a de relief au mètre : photo satellite à 10 m
  pack_hd_station.py RELEVE relief DOSSIER       pyramide d'altitudes 1/2/4/8 m : DOSSIER/relief.pnhd
  pack_hd_station.py RELEVE relief_fin DOSSIER   sol à 5 m des données du paquet : RELEVE/moteur/relief_fin.bin
  pack_hd_station.py RELEVE mnh_suisse DOSSIER   en Suisse, hauteur de végétation de swissSURFACE3D, à lancer après « suisse »
  pack_hd_station.py RELEVE arbres DOSSIER       arbres de la hauteur de végétation : DOSSIER/arbres.pnhd
  pack_hd_station.py RELEVE decor DOSSIER        bâtiments en 3D, routes, barrages (BD TOPO) : RELEVE/moteur/decor.bin
  pack_hd_station.py RELEVE batiments DOSSIER    bâtiments BD TOPO, puis retire les arbres qui tombent dessus
  pack_hd_station.py RELEVE batiments_osm DOSSIER  de même avec les bâtiments OSM (Suisse, hors BD TOPO)
  pack_hd_station.py RELEVE lignes_ajoutees DOSSIER  retire les arbres repoussés dans le couloir des remontées disparues
  pack_hd_station.py RELEVE tout DOSSIER         toutes les étapes dans l'ordre

RELEVE est le dossier du relevé (station.json, relief.grille, relief.f32). Puis la photo aérienne :
  godot --headless --path moteur -s cuisson_ortho_hd.gd -- --ortho=DOSSIER/ortho --sortie=DOSSIER/ortho.pnhd --ni=NI --nj=NJ
et le bordereau signé : cimes pack signer DOSSIER DOSSIER/pack_hd.cimes --station PAQUET.cimes --cle CLE

Grille régulière dans le repère du jeu, pas de 1 m : les mailles à 25 m du relief divisées par 25. Tuiles de
2000 pixels, reprise possible : une tuile déjà écrite n'est pas redemandée. Là où le LiDAR HD manque, le MNT
reprend le RGE ALTI ; là où rien ne répond, le relief à 25 m du relevé.
"""
import json
import re
import struct
import math
import os
import sys
import time
import urllib.request

# (réglés par regler() d'après le relevé : origine du repère, grille du relief à 25 m)
LAT_O = LON_O = M_LON = 0.0
M_LAT = 111320.0
NX = NZ = NJ = NI = 0
X0 = X1 = Z0 = Z1 = PX = PZ = 0.0
RELEVE = ''
SOURCES = []                          # « ign », « swisstopo » : d'après le pays de la station, ou --sources=
ARBRES_ALT = (200.0, 2400.0)          # altitudes entre lesquelles un sommet de végétation est un arbre (Alpes)
K = 25
T = 2000


def regler(releve):
    global LAT_O, LON_O, M_LON, NX, NZ, NJ, NI, X0, X1, Z0, Z1, PX, PZ, RELEVE
    station = json.load(open(os.path.join(releve, 'station.json'), encoding='utf-8'))
    grille = json.load(open(os.path.join(releve, 'relief.grille'), encoding='utf-8'))
    if not SOURCES:
        SOURCES.extend({'FR': ['ign'], 'CH': ['swisstopo']}.get(station.get('pays'), []))
    if not SOURCES or not set(SOURCES) <= {'ign', 'swisstopo', 'vda'}:
        raise SystemExit("pack haute définition : sources connues « ign » (France), « swisstopo » (Suisse) et « vda » (Vallée d'Aoste), "
                         "à donner par --sources=ign,swisstopo pour un domaine à cheval sur la frontière")
    LAT_O, LON_O = float(station['origine']['lat']), float(station['origine']['lon'])
    M_LON = M_LAT * math.cos(math.radians(LAT_O))
    NX, NZ = int(grille.get('nx', grille.get('noeuds', 0))), int(grille.get('nz', grille.get('noeuds', 0)))
    pas = float(grille['pas'])
    if not (2 <= NX <= 1601 and 2 <= NZ <= 1601 and pas == 25.0):
        raise SystemExit('grille du relevé : 2 à 1601 nœuds au pas de 25 m attendus')
    X0, Z0 = float(grille['x0']), float(grille['z0'])
    X1, Z1 = X0 + (NX - 1) * pas, Z0 + (NZ - 1) * pas
    NJ, NI = (NX - 1) * K + 1, (NZ - 1) * K + 1
    PX, PZ = (X1 - X0) / (NX - 1) / K, (Z1 - Z0) / (NZ - 1) / K
    RELEVE = releve
WMS = 'https://data.geopf.fr/wms-r?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:4326'
COUCHES = {
    'mnt': ('IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.WGS84G', 'image/x-bil;bits=32', 'bin'),
    'mnh': ('IGNF_LIDAR-HD_MNH_ELEVATION.ELEVATIONGRIDCOVERAGE.WGS84G', 'image/x-bil;bits=32', 'bin'),
    'ortho': ('ORTHOIMAGERY.ORTHOPHOTOS', 'image/jpeg', 'jpg'),
}
SECOURS_MNT = 'ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES'


def url(couche, fmt, ti, tj, w, h):
    # nœuds au centre des pixels
    x0 = X0 + (tj - 0.5) * PX
    x1 = x0 + w * PX
    z0 = Z0 + (ti - 0.5) * PZ
    z1 = z0 + h * PZ
    bbox = '%.8f,%.8f,%.8f,%.8f' % (LAT_O - z1 / M_LAT, LON_O + x0 / M_LON, LAT_O - z0 / M_LAT, LON_O + x1 / M_LON)
    return '%s&LAYERS=%s&BBOX=%s&WIDTH=%d&HEIGHT=%d&FORMAT=%s' % (WMS, couche, bbox, w, h, fmt)


REPONSE_MAX = 512 << 20              # octets : au-delà, la réponse d'un service est refusée (dalle la plus grosse : ~100 Mo)


def _reponse(requete):
    """Corps d'une réponse, borné : un service qui rend sans fin ne remplit pas la mémoire."""
    adresse = requete if isinstance(requete, str) else requete.full_url
    if not str(adresse).startswith('https://'):
        raise RuntimeError('adresse refusée (https exigé) : %r' % str(adresse)[:120])
    with urllib.request.urlopen(requete, timeout=240) as r:
        d = r.read(REPONSE_MAX + 1)
    if len(d) > REPONSE_MAX:
        raise RuntimeError('réponse de plus de %d Mo refusée' % (REPONSE_MAX >> 20))
    return d


def lire(u, attendu=0):
    if not str(u).startswith('https://'):
        raise RuntimeError('adresse refusée (https exigé) : %r' % str(u)[:120])
    for essai in range(8):
        try:
            d = _reponse(u)
            if attendu and len(d) != attendu:
                raise ValueError('taille %d : %r' % (len(d), d[:120]))
            if not attendu and d[:2] != b'\xff\xd8':
                raise ValueError('pas une image : %r' % d[:120])
            return d
        except Exception as e:
            print('  reprise', essai, str(e)[:160], flush=True)
            time.sleep(5 + 15 * essai)
    raise RuntimeError(u)


def _taille_image(f):
    from PIL import Image
    try:
        with Image.open(f) as im:
            return im.size
    except OSError:
        return None


def telecharger(dossier, nom):
    import numpy as np
    couche, fmt, ext = COUCHES[nom]
    os.makedirs(os.path.join(dossier, nom), exist_ok=True)
    n = 0
    total = len(range(0, NI, T)) * len(range(0, NJ, T))
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            n += 1
            f = os.path.join(dossier, nom, '%05d_%05d.%s' % (ti, tj, ext))
            w, h = min(T, NJ - tj), min(T, NI - ti)
            # (tuile d'une grille d'avant, plus étroite au bord : grille du relevé élargie, 09/12/2026)
            if os.path.exists(f) and (os.path.getsize(f) == w * h * 4 if ext == 'bin' else _taille_image(f) == (w, h)):
                continue
            t0 = time.time()
            d = lire(url(couche, fmt, ti, tj, w, h), w * h * 4 if ext == 'bin' else 0)
            if nom == 'mnt':
                a = np.frombuffer(d, '<f4').reshape(h, w).copy()
                # hors LiDAR : le serveur remplit d'une valeur d'absence ou d'un aplat
                vide = (a < -1000) | (a > 9000)
                if vide.any() or (a[:, 1:] == a[:, :-1]).mean() > 0.5:
                    print('  secours RGE ALTI', ti, tj, flush=True)
                    r = np.frombuffer(lire(url(SECOURS_MNT, fmt, ti, tj, w, h), w * h * 4), '<f4').reshape(h, w)
                    masque = vide | ((a == np.roll(a, 1, 1)) & (a == np.roll(a, 1, 0)))
                    a[masque] = r[masque]
                d = a.tobytes()
            with open(f + '.tmp', 'wb') as s:
                s.write(d)
            os.replace(f + '.tmp', f)
            print('%s %d/%d %.0f s' % (nom, n, total, time.time() - t0), flush=True)
            time.sleep(0.2)


COUCHE_L93 = 'IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93'


def mnt_lambert(dossier):
    """MNT sur la grille d'origine du LiDAR (Lambert 93, mètres entiers), puis rééchantillonné sur celle du
    jeu. Une demande en degrés revient au plus proche voisin : quadrillage de 0,7 m sur les pentes."""
    import numpy as np
    from pyproj import Transformer
    from scipy import ndimage
    os.makedirs(os.path.join(dossier, 'mnt_l93'), exist_ok=True)
    os.makedirs(os.path.join(dossier, 'mnt'), exist_ok=True)
    vers = Transformer.from_crs(4326, 2154, always_xy=True)
    xs = np.array([X0, X1, X0, X1])
    zs = np.array([Z0, Z0, Z1, Z1])
    ex, ny = vers.transform(LON_O + xs / M_LON, LAT_O - zs / M_LAT)
    e0, e1 = int(ex.min()) - 10, int(ex.max()) + 10
    n0, n1 = int(ny.min()) - 10, int(ny.max()) + 10
    W, H = e1 - e0, n1 - n0
    # tuiles d'une autre emprise (grille du relevé élargie : elles seraient décalées) : retirées
    emprise = os.path.join(dossier, 'mnt_l93', '_emprise.json')
    # (tuiles sans emprise notée, d'avant ce contrôle : alignement inconnu, toutes retirées ; même coin nord-ouest,
    #  emprise seulement agrandie : les tuiles restent alignées, seules celles du bord, trop petites, sont redemandées)
    if not os.path.exists(emprise) and os.listdir(os.path.join(dossier, 'mnt_l93')):
        with open(emprise, 'w') as s_e:
            json.dump([0, 0, 0, 0], s_e)
    if os.path.exists(emprise) and json.load(open(emprise)) != [e0, n1, W, H]:
        avant = json.load(open(emprise))
        meme_coin = avant[:2] == [e0, n1] and avant[2] <= W and avant[3] <= H
        for t in os.listdir(os.path.join(dossier, 'mnt_l93')):
            m_t = re.fullmatch(r'(\d{5})_(\d{5})\.bin', t)
            if meme_coin and m_t:
                ty, tx = int(m_t.group(1)), int(m_t.group(2))
                if os.path.getsize(os.path.join(dossier, 'mnt_l93', t)) == min(T, W - tx) * min(T, H - ty) * 4:
                    continue
                for s_t in (t, t[:-4] + '.sec.npy'):
                    if os.path.exists(os.path.join(dossier, 'mnt_l93', s_t)):
                        os.remove(os.path.join(dossier, 'mnt_l93', s_t))
            elif not meme_coin:
                os.remove(os.path.join(dossier, 'mnt_l93', t))
    with open(emprise, 'w') as s_e:
        json.dump([e0, n1, W, H], s_e)
    m = np.memmap(os.path.join(dossier, '_l93.dat'), '<f4', 'w+', shape=(H, W))
    sec = np.memmap(os.path.join(dossier, '_l93_sec.dat'), 'u1', 'w+', shape=(H, W))
    os.makedirs(os.path.join(dossier, 'mnt_secours'), exist_ok=True)
    for ty in range(0, H, T):
        for tx in range(0, W, T):
            w, h = min(T, W - tx), min(T, H - ty)
            f = os.path.join(dossier, 'mnt_l93', '%05d_%05d.bin' % (ty, tx))
            if not os.path.exists(f):
                # lignes du haut vers le bas ; le pixel (0, 0) est centré sur (e0+tx+0,5 ; n1-ty-0,5)
                u = '%s&LAYERS=%%s&BBOX=%d,%d,%d,%d&WIDTH=%d&HEIGHT=%d&FORMAT=image/x-bil;bits=32' % (
                    WMS.replace('EPSG:4326', 'EPSG:2154'), e0 + tx, n1 - ty - h, e0 + tx + w, n1 - ty, w, h)
                a = np.frombuffer(lire(u % COUCHE_L93, w * h * 4), '<f4').reshape(h, w).copy()
                vide = ~np.isfinite(a) | (a < -500.0) | (a > 9000.0)
                if vide.any():
                    r = np.frombuffer(lire(u % SECOURS_MNT, w * h * 4), '<f4').reshape(h, w)
                    a[vide] = r[vide]
                    # (rien non plus au secours : hors de France. Marqué nan, que l'interpolation propage — une valeur
                    # d'absence mêlée à ses voisines donnerait une altitude fausse mais plausible)
                    a[~np.isfinite(a) | (a < -500.0) | (a > 9000.0)] = np.nan
                    # (nœuds venus du secours : un autre pays peut y avoir mieux, voir suisse())
                    np.save(f[:-4] + '.sec.npy', np.packbits(vide))
                with open(f + '.tmp', 'wb') as s:
                    s.write(a.tobytes())
                os.replace(f + '.tmp', f)
                print('l93', ty, tx, 'secours %.1f %%' % (vide.mean() * 100), flush=True)
                time.sleep(0.1)
            m[ty:ty + h, tx:tx + w] = np.fromfile(f, '<f4').reshape(h, w)
            if os.path.exists(f[:-4] + '.sec.npy'):
                sec[ty:ty + h, tx:tx + w] = np.unpackbits(np.load(f[:-4] + '.sec.npy'))[:h * w].reshape(h, w)
    print('mosaïque', m.shape, flush=True)
    # correspondance jeu → Lambert : régulière, calculée sur une grille lâche (écart < 1 mm) et interpolée
    pas = 200
    ic = np.arange(0, NI + pas, pas)
    jc = np.arange(0, NJ + pas, pas)
    jg, ig = np.meshgrid(jc, ic)
    ec, nc = vers.transform(LON_O + (X0 + jg * PX) / M_LON, LAT_O - (Z0 + ig * PZ) / M_LAT)
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            jj, ii = np.meshgrid(np.arange(tj, tj + w) / pas, np.arange(ti, ti + h) / pas)
            e = ndimage.map_coordinates(ec, [ii, jj], order=1)
            n = ndimage.map_coordinates(nc, [ii, jj], order=1)
            r = ndimage.map_coordinates(m, [n1 - n - 0.5, e - e0 - 0.5], order=1, mode='nearest').astype('<f4')
            f = os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj))
            with open(f + '.tmp', 'wb') as s:
                s.write(r.tobytes())
            os.replace(f + '.tmp', f)
            q = ndimage.map_coordinates(sec, [n1 - n - 0.5, e - e0 - 0.5], order=0, mode='nearest') > 0
            np.save(os.path.join(dossier, 'mnt_secours', '%05d_%05d.npy' % (ti, tj)), np.packbits(q))
    print('mnt rééchantillonné', flush=True)


def assembler(dossier, nom):
    """La couche entière (NI × NJ), sur disque et non en mémoire : un grand domaine fait plusieurs gigaoctets."""
    import numpy as np
    f = os.path.join(dossier, '_%s.dat' % nom)
    tuiles = [os.path.join(dossier, nom, '%05d_%05d.bin' % (ti, tj)) for ti in range(0, NI, T) for tj in range(0, NJ, T)]
    frais = os.path.exists(f) and os.path.getsize(f) == NI * NJ * 4 and os.path.getmtime(f) >= max(os.path.getmtime(t) for t in tuiles)
    a = np.memmap(f, '<f4', 'r+' if frais else 'w+', shape=(NI, NJ))
    if not frais:
        for ti in range(0, NI, T):
            for tj in range(0, NJ, T):
                h, w = min(T, NI - ti), min(T, NJ - tj)
                a[ti:ti + h, tj:tj + w] = np.fromfile(os.path.join(dossier, nom, '%05d_%05d.bin' % (ti, tj)), '<f4').reshape(h, w)
        a.flush()
    temoin = f + '.propre'
    if nom == 'mnt' and (not frais or not os.path.exists(temoin)):
        retirer_aberrations(a)
        open(temoin, 'w').close()
    return a


ECART_ABERRANT = 150.0                # m entre le relevé au mètre et le relief à 25 m : au-delà, ce n'est plus une falaise


def retirer_aberrations(a):
    """Puits et pics du relevé au mètre (retours parasites : jusqu'à 1 800 m sous le terrain sur quelques dizaines de
    mètres carrés) : là où il s'écarte de plus de ECART_ABERRANT du relief à 25 m, la tache entière — tout ce qui
    s'en écarte de plus de 40 m autour, élargi de 10 m — reprend le relief à 25 m. Par bandes, sur place."""
    import numpy as np
    from scipy import ndimage
    h = np.fromfile(os.path.join(RELEVE, 'relief.f32'), '<f4').reshape(NZ, NX)
    bande, halo, repris = 2000, 100, 0
    for i0 in range(0, NI, bande):
        j0, j1 = max(i0 - halo, 0), min(i0 + bande + halo, NI)
        t = np.asarray(a[j0:j1])
        ii = np.broadcast_to((np.arange(j0, j1) / K)[:, None], t.shape)
        jj = np.broadcast_to((np.arange(NJ) / K)[None, :], t.shape)
        ref = ndimage.map_coordinates(h, [ii, jj], order=1, mode='nearest')
        ecart = np.abs(np.where(np.isfinite(t), t, ref) - ref)
        if not (ecart > ECART_ABERRANT).any():
            continue
        taches, _ = ndimage.label(ecart > 40.0)
        fautives = np.unique(taches[ecart > ECART_ABERRANT])
        masque = ndimage.binary_dilation(np.isin(taches, fautives[fautives > 0]), iterations=10)
        coeur = slice(i0 - j0, min(i0 + bande, NI) - j0)
        m = masque[coeur]
        if m.any():
            bloc = t[coeur].copy()
            bloc[m] = ref[coeur][m]
            a[i0:i0 + bloc.shape[0]] = bloc
            repris += int(m.sum())
    a.flush()
    print('nœuds aberrants repris au relief à 25 m :', repris, flush=True)


def lire_ortho(dossier, ti, tj):
    import numpy as np
    from PIL import Image
    return np.asarray(Image.open(os.path.join(dossier, 'ortho', '%05d_%05d.jpg' % (ti, tj))).convert('RGB'))


def combler(dossier, a):
    """Hors de toute source : le relief à 25 m du relevé, raccordé en douceur sur 30 m. Par bandes, dans un second
    fichier (DOSSIER/_mnt_comble.dat) : la moitié d'un domaine à cheval sur une frontière peut être à combler, et
    la couche entière ne tient pas plusieurs fois en mémoire."""
    import numpy as np
    from scipy import ndimage
    h = np.fromfile(os.path.join(RELEVE, 'relief.f32'), '<f4').reshape(NZ, NX)
    b = np.memmap(os.path.join(dossier, '_mnt_comble.dat'), '<f4', 'w+', shape=(NI, NJ))
    bande, halo, combles = 2000, 100, 0
    for i0 in range(0, NI, bande):
        j0, j1 = max(i0 - halo, 0), min(i0 + bande + halo, NI)
        t = np.array(a[j0:j1])
        coeur = slice(i0 - j0, min(i0 + bande, NI) - j0)
        v = ~np.isfinite(t) | (t < -500.0) | (t > 9000.0)
        if v.any():
            v = ndimage.binary_dilation(v, iterations=3)
            ii = np.broadcast_to((np.arange(j0, j1) / K)[:, None], t.shape)
            jj = np.broadcast_to((np.arange(NJ) / K)[None, :], t.shape)
            t[v] = ndimage.map_coordinates(h, [ii[v], jj[v]], order=1, mode='nearest')
            if not v.all():
                fond = ndimage.gaussian_filter(t, 8.0)
                d = np.maximum(ndimage.distance_transform_edt(~v), ndimage.distance_transform_edt(v))
                k = (np.minimum(d, 30.0) / 30.0).astype('f4')
                t = fond + (t - fond) * k
            combles += int(v[coeur].sum())
        b[i0:i0 + bande] = t[coeur]
    b.flush()
    print('comblés', combles, flush=True)
    return b


def carreler_altitudes(dossier, sortie):
    """Pyramide d'altitudes, voir FORMAT_RELIEF."""
    import numpy as np
    import struct
    import zstandard
    from scipy import ndimage
    a = assembler(dossier, 'mnt')
    a = combler(dossier, a)
    print('altitudes', float(a.min()), float(a.max()), flush=True)
    cctx = zstandard.ZstdCompressor(level=12, threads=-1)
    corps = []
    index = []
    off = 0
    for niv, pas in enumerate((1, 2, 4, 8)):
        g = a if pas == 1 else ndimage.uniform_filter(a, size=pas + 1, mode='nearest')[::pas, ::pas]
        ni, nj = g.shape
        for ti in range(0, ni - 1, T):
            for tj in range(0, nj - 1, T):
                t = g[ti:ti + T + 1, tj:tj + T + 1]
                base = float(t.min())
                pasq = max(0.02, (float(t.max()) - base) / 65000.0)
                q = np.round((t - base) / pasq).astype('<i4')
                # écart au voisin de gauche, le premier de chaque ligne à celui du dessus
                d = q.copy()
                d[:, 1:] = q[:, 1:] - q[:, :-1]
                d[1:, 0] = q[1:, 0] - q[:-1, 0]
                z = cctx.compress((d & 0xFFFF).astype('<u2').tobytes())
                index.append(struct.pack('<BBHIIHHffQI', niv, 0, 0, ti, tj, t.shape[1], t.shape[0], base, pasq, off, len(z)))
                corps.append(z)
                off += len(z)
        print('niveau', niv, 'pas', pas, 'tuiles', len(index), 'Mo', off >> 20, flush=True)
    tete = struct.pack('<4sIddffIIII', b'PNRH', 1, X0, Z0, PX, PZ, NJ, NI, T, len(index))
    with open(sortie, 'wb') as s:
        s.write(tete)
        s.write(b''.join(index))
        for z in corps:
            s.write(z)
    print('écrit', sortie, os.path.getsize(sortie) >> 20, 'Mo')


FORMAT_RELIEF = """relief.pnhd, petit-boutiste. En-tête : 'PNRH', u32 version, f64 x0, f64 z0, f32 px, f32 pz, u32 nj, u32 ni,
u32 t (2000), u32 n. Puis n entrées de 36 octets (après 48 octets d en-tête) : u8 niveau (pas = 2^niveau × px), u8+u16 réservés, u32 ti, u32 tj (indices au
pas du niveau), u16 largeur, u16 hauteur, f32 base, f32 pas de quantification, u64 position dans le corps, u32 taille. Corps juste
après l'index. Une tuile décompressée (zstd) : largeur × hauteur u16 ; ligne 0 colonne 0 = q, sinon écart modulo 65536 au voisin de
gauche (colonne 0 : au voisin du dessus). Altitude = base + q × pas. Les tuiles partagent leur bord (2001 nœuds)."""



def arbres(dossier, sortie):
    """Arbres détectés sur la hauteur de végétation et l'orthophoto, voir FORMAT_ARBRES."""
    import numpy as np
    import struct
    import zstandard
    from PIL import Image
    from scipy import ndimage
    M = 8
    mnh = assembler(dossier, 'mnh')
    mnt = assembler(dossier, 'mnt')
    cases = {}
    total = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            i0, j0 = max(0, ti - M), max(0, tj - M)
            i1, j1 = min(NI, ti + h + M), min(NJ, tj + w + M)
            m = mnh[i0:i1, j0:j1]
            m = np.where((m < 0) | (m > 60), 0, m)
            s = ndimage.gaussian_filter(m, 1.2)
            pics = (s == ndimage.maximum_filter(s, size=5)) & (s > 2.5)
            # sommet pointu (un toit est plat), emprise de plus de 8 m² (un pylône, un câble sont plus fins)
            pics &= (s - ndimage.uniform_filter(s, size=9)) > 0.35
            pics &= ndimage.uniform_filter((m > 2).astype('f4'), size=5) >= 0.32
            # conifère vu d'avion : sombre et pas bleuté (ombre sur roche), sous la limite des arbres ;
            # en forêt dense, à l'ombre, la couleur ne dit plus rien : c'est la densité qui décide
            o = np.asarray(Image.open(os.path.join(dossier, 'ortho', '%05d_%05d.jpg' % (ti, tj))).convert('RGB')).astype('f4')
            r, g, b = [ndimage.uniform_filter(o[..., k], size=5) for k in range(3)]
            ok = ((r + g + b) / 3 < 125) & (g >= b * 1.02)
            dense = ndimage.uniform_filter((m > 3).astype('f4'), size=41)[ti - i0:ti - i0 + h, tj - j0:tj - j0 + w] > 0.35
            alt = mnt[ti:ti + h, tj:tj + w]
            pics = pics[ti - i0:ti - i0 + h, tj - j0:tj - j0 + w] & (alt < ARBRES_ALT[1]) & (alt > ARBRES_ALT[0]) & (ok | dense)
            ii, jj = np.nonzero(pics)
            hh = np.clip(m[ti - i0:ti - i0 + h, tj - j0:tj - j0 + w][ii, jj], 2.5, 60.0)
            total += ii.size
            x = X0 + (jj + tj) * PX
            z = Z0 + (ii + ti) * PZ
            cx = ((x - X0) // 250).astype('i4')
            cz = ((z - Z0) // 250).astype('i4')
            for u in np.unique(cz * 1000 + cx):
                q = (cz * 1000 + cx) == u
                cases.setdefault(int(u), []).append((x[q], z[q], hh[q]))
            print(ti, tj, ii.size, total, flush=True)
    cctx = zstandard.ZstdCompressor(level=12)
    index = []
    corps = []
    off = 0
    for u in sorted(cases):
        cz, cx = u // 1000, u % 1000
        x = np.concatenate([e[0] for e in cases[u]])
        z = np.concatenate([e[1] for e in cases[u]])
        hh = np.concatenate([e[2] for e in cases[u]])
        rec = np.zeros(x.size, dtype=[('x', '<u2'), ('z', '<u2'), ('h', 'u1'), ('r', 'u1'), ('e', 'u1')])
        rec['x'] = np.clip((x - X0 - cx * 250.0) / 250.0 * 65535.0, 0, 65535)
        rec['z'] = np.clip((z - Z0 - cz * 250.0) / 250.0 * 65535.0, 0, 65535)
        rec['h'] = np.clip(hh * 4.0, 0, 255)
        rec['r'] = np.clip((0.6 + 0.15 * hh) * 10.0, 0, 255)
        d = cctx.compress(rec.tobytes())
        index.append(struct.pack('<HHIQI', cx, cz, x.size, off, len(d)))
        corps.append(d)
        off += len(d)
    with open(sortie, 'wb') as s:
        s.write(struct.pack('<4sIddfI', b'PNAB', 1, X0, Z0, 250.0, len(index)))
        s.write(b''.join(index))
        for d in corps:
            s.write(d)
    print('arbres', total, 'cases', len(index), 'Mo', os.path.getsize(sortie) >> 20)


def batiments(dossier):
    """Emprises des bâtiments (BD TOPO), en coordonnées du jeu : DOSSIER/batiments.json."""
    import json
    sortie = []
    bbox = '%.6f,%.6f,%.6f,%.6f' % (LAT_O - Z1 / M_LAT, LON_O + X0 / M_LON, LAT_O - Z0 / M_LAT, LON_O + X1 / M_LON)
    debut = 0
    while True:
        u = ('https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:batiment'
             '&COUNT=5000&STARTINDEX=%d&SORTBY=cleabs&OUTPUTFORMAT=application/json&SRSNAME=urn:ogc:def:crs:EPSG::4326'
             '&BBOX=%s,urn:ogc:def:crs:EPSG::4326' % (debut, bbox))
        for essai in range(6):
            try:
                g = json.loads(_reponse(u))
                break
            except Exception as e:
                print(' reprise', str(e)[:120], flush=True)
                time.sleep(10 + 20 * essai)
        else:
            raise RuntimeError(u)
        for f in g['features']:
            c = f['geometry']['coordinates']
            for poly in (c if f['geometry']['type'] == 'MultiPolygon' else [c]):
                # (le service rend lat, lon ou lon, lat selon la version : on reconnaît la latitude à sa valeur)
                r = [(p[0], p[1]) if p[0] < 20.0 else (p[1], p[0]) for p in poly[0]]
                sortie.append([[round((lo - LON_O) * M_LON, 1), round((LAT_O - la) * M_LAT, 1)] for lo, la in r])
        print('bâtiments', len(sortie), flush=True)
        if len(g['features']) < 5000:
            break
        debut += 5000
    with open(os.path.join(dossier, 'batiments.json'), 'w') as s:
        json.dump(sortie, s)


def batiments_osm(dossier):
    """Emprises des bâtiments d'OpenStreetMap (ODbL), là où la BD TOPO ne va pas (Suisse) : DOSSIER/batiments_osm.json,
    même format que batiments.json. Réponse brute gardée dans DOSSIER/osm/batiments.json (reprise sans re-télécharger)."""
    import json
    import urllib.parse
    os.makedirs(os.path.join(dossier, 'osm'), exist_ok=True)
    brut = os.path.join(dossier, 'osm', 'batiments.json')
    if not os.path.exists(brut):
        sud, ouest, nord, est = emprise_geo()
        q = '[out:json][timeout:600];way["building"](%.6f,%.6f,%.6f,%.6f);out geom;' % (sud, ouest, nord, est)
        d = lire_brut('https://overpass-api.de/api/interpreter?' + urllib.parse.urlencode({'data': q}))
        with open(brut + '.tmp', 'wb') as s:
            s.write(d)
        os.replace(brut + '.tmp', brut)
    sortie = []
    for e in json.load(open(brut, encoding='utf-8')).get('elements', []):
        g = e.get('geometry')
        if e.get('type') != 'way' or not isinstance(g, list) or len(g) < 3:
            continue
        sortie.append([[round((float(p['lon']) - LON_O) * M_LON, 1), round((LAT_O - float(p['lat'])) * M_LAT, 1)] for p in g])
    print('bâtiments OSM', len(sortie), flush=True)
    with open(os.path.join(dossier, 'batiments_osm.json'), 'w') as s:
        json.dump(sortie, s)


def nettoyer_arbres(dossier, marge=6.0):
    """Retire de arbres.pnhd ce qui tombe sur un bâtiment (un toit vu comme un sommet) : BD TOPO, et OSM s'il est là."""
    import json
    import numpy as np
    from PIL import Image, ImageDraw
    from scipy import ndimage
    pas = 2.0
    im = Image.new('1', (int((X1 - X0) / pas) + 1, int((Z1 - Z0) / pas) + 1))
    d = ImageDraw.Draw(im)
    for nom in ('batiments.json', 'batiments_osm.json'):          # (BD TOPO en France, OSM en Suisse)
        if os.path.exists(os.path.join(dossier, nom)):
            for r in json.load(open(os.path.join(dossier, nom))):
                d.polygon([((x - X0) / pas, (z - Z0) / pas) for x, z in r], fill=1)
    bati = ndimage.binary_dilation(np.asarray(im), iterations=int(marge / pas))
    print('bâti %.2f %%' % (bati.mean() * 100), flush=True)
    filtrer_arbres(os.path.join(dossier, 'arbres.pnhd'),
                   lambda x, z, h, r: ~bati[((z - Z0) / pas).astype('i4'), ((x - X0) / pas).astype('i4')])


def degager_lignes(dossier):
    """Retire de arbres.pnhd les arbres que toucheraient les véhicules des remontées disparues (`lignes_ajoutees` du
    complément) : la forêt relevée aujourd'hui a repoussé dans leur couloir. Câble approché par une parabole entre
    pylônes (flèche de 4 % de la portée, ESTIMÉE) ; les arbres qui restent plus bas que les véhicules sont gardés."""
    import json
    import numpy as np
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from releve_station import Repere
    st = json.load(open(os.path.join(RELEVE, 'station.json')))
    comp = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'complements', st['id'] + '.json')
    ajoutees = json.load(open(comp)).get('lignes_ajoutees', {}) if os.path.exists(comp) else {}
    fg = os.path.join(RELEVE, 'geometrie_complement.json')
    hauteurs = json.load(open(fg)) if os.path.exists(fg) else {}
    rep = Repere(st['origine']['lat'], st['origine']['lon'])
    lignes = []
    for cle in ajoutees:
        j = json.load(open(os.path.join(RELEVE, cle + '.json')))
        a, b = rep.local(*j['aval']), rep.local(*j['amont'])
        lon = float(np.hypot(b[0] - a[0], b[1] - a[1]))
        prof = np.array(j['profil'], float)
        hs = {q['k']: q['h'] for q in hauteurs.get(cle, []) if 'h' in q}
        ds = [0.0] + [q['d'] for q in j['pylones']] + [lon]
        ys = [5.0] + [hs.get(k, 10.0) for k in range(len(j['pylones']))] + [5.0]
        ys = np.array(ys) + np.interp(ds, prof[:, 0], prof[:, 1])
        s = np.arange(0.0, lon, 1.0)
        y = np.interp(s, ds, ys)
        for d0, d1 in zip(ds, ds[1:]):
            t = (s - d0) / (d1 - d0)
            y -= np.where((t > 0) & (t < 1), 4 * 0.04 * (d1 - d0) * t * (1 - t), 0.0)
        libre = y - np.interp(s, prof[:, 0], prof[:, 1]) - (3.5 if j['famille'].startswith('telesiege') else 5.5)
        lignes.append((a, ((b[0] - a[0]) / lon, (b[1] - a[1]) / lon), lon, float(j['voie']) / 2 + 2.5, s, libre))

    def garder(x, z, h, r):
        ok = np.ones(x.shape, bool)
        for a, u, lon, demi, s, libre in lignes:
            d = (x - a[0]) * u[0] + (z - a[1]) * u[1]
            e = np.abs((z - a[1]) * u[0] - (x - a[0]) * u[1])
            ok &= ~((d > -40.0) & (d < lon + 40.0) & (e < demi + r) & (h > np.interp(d, s, libre)))
        return ok
    if lignes:
        filtrer_arbres(os.path.join(dossier, 'arbres.pnhd'), garder)


def filtrer_arbres(f, garder):
    """Réécrit arbres.pnhd avec les seuls arbres pour lesquels garder(x, z, hauteur, rayon de couronne) est vrai."""
    import numpy as np
    import struct
    import zstandard
    brut = open(f, 'rb').read()
    tete = struct.unpack('<4sIddfI', brut[:32])
    xo, zo, c, n = tete[2], tete[3], tete[4], tete[5]
    o = 32 + 20 * n
    dd = zstandard.ZstdDecompressor()
    cc = zstandard.ZstdCompressor(level=12)
    dt = [('x', '<u2'), ('z', '<u2'), ('h', 'u1'), ('r', 'u1'), ('e', 'u1')]
    idx, corps, off, av, ap = [], [], 0, 0, 0
    for k in range(n):
        cx, cz, nb, of, sz = struct.unpack('<HHIQI', brut[32 + 20 * k:52 + 20 * k])
        a = np.frombuffer(dd.decompress(brut[o + of:o + of + sz]), dt)
        av += a.size
        x = xo + (cx + a['x'] / 65535.0) * c
        z = zo + (cz + a['z'] / 65535.0) * c
        a = a[garder(x, z, a['h'] * 0.25, a['r'] * 0.1)]
        ap += a.size
        if a.size == 0:
            continue
        s = cc.compress(a.tobytes())
        idx.append(struct.pack('<HHIQI', cx, cz, a.size, off, len(s)))
        corps.append(s)
        off += len(s)
    with open(f + '.tmp', 'wb') as s:
        s.write(struct.pack('<4sIddfI', b'PNAB', 1, xo, zo, c, len(idx)))
        s.write(b''.join(idx))
        for e in corps:
            s.write(e)
    os.replace(f + '.tmp', f)
    print('arbres', av, '->', ap)


FORMAT_ARBRES = """arbres.pnhd, petit-boutiste. En-tête 32 octets : 'PNAB', u32 version, f64 x0, f64 z0, f32 côté de case (250 m), u32 n.
Puis n entrées de 20 octets : u16 cx, u16 cz, u32 nombre d'arbres, u64 position dans le corps, u32 taille. Corps juste après l'index.
Une case décompressée (zstd) : enregistrements de 7 octets u16 x, u16 z (relatifs à la case, 65535 = 250 m), u8 h (× 0,25 m),
u8 r rayon de couronne (× 0,1 m, déduit de h), u8 espèce (0 : conifère, seule valeur pour l'instant)."""



def relief_fin(dossier, sortie):
    """Sol à 5 m tiré du relevé au mètre, pour les données du paquet (relief_fin.bin) : écart au relief à 25 m
    du relevé, découpé en triangles comme le fait le moteur, en demi-flottants au pas de 5 cm, compressés.
    Nœud à 5 m = moyenne des 5 × 5 nœuds au mètre autour de lui. Fondu vers zéro au bord du domaine."""
    import zlib
    import numpy as np
    from scipy import ndimage
    kf = 5
    r = K // kf
    a = assembler(dossier, 'mnt')
    # par bandes de lignes (avec 2 lignes de recouvrement) : la couche entière ne tient pas en mémoire
    n, m = (NZ - 1) * kf + 1, (NX - 1) * kf + 1
    moy = np.zeros((n, m), 'f4')
    ok = np.zeros((n, m), bool)
    bande = 500 * r
    for i0 in range(0, NI, bande):
        j0, j1 = max(i0 - 2, 0), min(i0 + bande + 2, NI)
        t = np.asarray(a[j0:j1])
        bon = np.isfinite(t) & (t > -500.0) & (t < 9000.0)
        fm = ndimage.uniform_filter(np.where(bon, t, 0.0).astype('f4'), size=r, mode='nearest')
        fo = ndimage.uniform_filter(bon.astype('f4'), size=r, mode='nearest')
        lignes = slice(i0 - j0, min(i0 + bande, NI) - j0, r)
        k0 = i0 // r
        k1 = k0 + fm[lignes, ::r].shape[0]
        moy[k0:k1] = fm[lignes, ::r]
        ok[k0:k1] = fo[lignes, ::r] > 0.999
    h0 = np.fromfile(os.path.join(RELEVE, 'relief.f32'), '<f4').reshape(NZ, NX)
    fz, fx = np.arange(n) / kf, np.arange(m) / kf
    i = np.minimum(fz.astype(int), NZ - 2)
    j = np.minimum(fx.astype(int), NX - 2)
    v = (fz - i)[:, None].astype('f4')
    u = (fx - j)[None, :].astype('f4')
    c00, c01, c10, c11 = h0[np.ix_(i, j)], h0[np.ix_(i, j + 1)], h0[np.ix_(i + 1, j)], h0[np.ix_(i + 1, j + 1)]
    tri = np.where(u + v <= 1.0, c00 + (c01 - c00) * u + (c10 - c00) * v, c11 + (c10 - c11) * (1 - u) + (c01 - c11) * (1 - v))
    libre = ok.copy()
    libre[0, :] = libre[-1, :] = False
    libre[:, 0] = libre[:, -1] = False
    t = np.clip(ndimage.distance_transform_edt(libre, sampling=(PZ * r, PX * r)) / 100.0, 0, 1)
    e = np.where(ok, moy - tri, 0.0) * t * t * (3 - 2 * t)
    q = (np.round(e * 20) / 20).astype('<f2')
    z_ = zlib.compress(q.tobytes(), 9)
    os.makedirs(os.path.dirname(sortie), exist_ok=True)
    with open(sortie + '.tmp', 'wb') as f:
        f.write(z_)
    os.replace(sortie + '.tmp', sortie)
    print('relief à 5 m : %d × %d nœuds, %.2f Mo ; écart au relief à 25 m : moyen %.2f m, extrêmes %.1f / %.1f m'
          % (n, m, len(z_) / 1e6, float(e.mean()), float(e.min()), float(e.max())))


# --- décor en 3D : bâtiments, routes et barrages (BD TOPO), hauteurs lues sur le relevé LiDAR -----------------------
FORMAT_DECOR = """decor.bin, petit-boutiste : 'PNDC', u32 version (1), u32 nb de bâtiments, u32 nb de routes, u32 nb de barrages.
Bâtiment : u8 n points, u8 style (0 chalet / maison, 1 immeuble, 2 hôtel ou commerce, 3 bâtiment léger, 4 église ou chapelle), u16 égout
au-dessus du sol (dm), u16 hauteur du toit (dm, de l'égout au faîtage), i32 x0, i32 z0 (dm), puis (n−1) × i16 dx, dz.
Route : u16 n points, u8 largeur (dm/2), u8 importance (1 à 6), i32 x0, z0 (dm), (n−1) × i16 dx, dz (dm).
Barrage : u8 n points, i32 x0, z0, (n−1) × i16 dx, dz (dm)."""


def jeu(lo, la):
    return (lo - LON_O) * M_LON, (LAT_O - la) * M_LAT


def wfs(couche, cache):
    f = os.path.join(cache, 'bdtopo_%s.json' % couche)
    if os.path.exists(f):
        return json.load(open(f))
    bbox = '%.6f,%.6f,%.6f,%.6f' % (LAT_O - Z1 / M_LAT, LON_O + X0 / M_LON, LAT_O - Z0 / M_LAT, LON_O + X1 / M_LON)
    out, debut = [], 0
    while True:
        u = ('https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:%s'
             '&COUNT=5000&STARTINDEX=%d&SORTBY=cleabs&OUTPUTFORMAT=application/json&SRSNAME=urn:ogc:def:crs:EPSG::4326'
             '&BBOX=%s,urn:ogc:def:crs:EPSG::4326' % (couche, debut, bbox))
        for essai in range(6):
            try:
                g = json.loads(_reponse(u))
                break
            except Exception as e:
                print(' reprise', str(e)[:100], flush=True)
                time.sleep(10 + 20 * essai)
        else:
            raise RuntimeError(u)
        out += g['features']
        print(couche, len(out), flush=True)
        if len(g['features']) < 5000 or len(out) >= 400000:
            break
        debut += 5000
    json.dump(out, open(f, 'w'))
    return out


def lonlat(p):
    # (le service rend lat, lon ou lon, lat selon la version : on reconnaît la latitude à sa valeur)
    return (p[0], p[1]) if p[0] < 20.0 else (p[1], p[0])


def douglas(pts, tol):
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    dmax, imax = 0.0, 0
    ab = (b[0] - a[0], b[1] - a[1])
    lab = math.hypot(*ab) or 1e-9
    for i in range(1, len(pts) - 1):
        p = pts[i]
        d = abs(ab[0] * (a[1] - p[1]) - ab[1] * (a[0] - p[0])) / lab
        if d > dmax:
            dmax, imax = d, i
    if dmax <= tol:
        return [a, b]
    return douglas(pts[:imax + 1], tol)[:-1] + douglas(pts[imax:], tol)


def anneau(r, tol):
    """Contour fermé simplifié (sans le point de fermeture) : coupé au point le plus loin du premier."""
    if r[0] == r[-1]:
        r = r[:-1]
    if len(r) < 4:
        return r
    k = max(range(len(r)), key=lambda i: math.hypot(r[i][0] - r[0][0], r[i][1] - r[0][1]))
    a = douglas(r[:k + 1], tol)
    b = douglas(r[k:] + [r[0]], tol)
    return a[:-1] + b[:-1]


def aire(r):
    return 0.5 * abs(sum(r[i][0] * r[i + 1][1] - r[i + 1][0] * r[i][1] for i in range(len(r) - 1)))


def suite(pts):
    """i32 x0, z0 puis deltas i16 (décimètres) ; découpe si un delta dépasse ±3,2 km (jamais ici)."""
    b = bytearray()
    q = [(int(round(x * 10)), int(round(z * 10))) for x, z in pts]
    b += struct.pack("<ii", *q[0])
    for k in range(1, len(q)):
        b += struct.pack("<hh", max(-32768, min(32767, q[k][0] - q[k - 1][0])), max(-32768, min(32767, q[k][1] - q[k - 1][1])))
    return b



def mesurer_toit(r, mnh):
    """(égout, faîtage) en m au-dessus du sol, lus sur la hauteur du relevé LiDAR dans l'emprise ; None hors relevé."""
    import numpy as np
    from PIL import Image, ImageDraw
    j0 = int(math.floor((min(p[0] for p in r) - X0) / PX))
    j1 = int(math.ceil((max(p[0] for p in r) - X0) / PX)) + 1
    i0 = int(math.floor((min(p[1] for p in r) - Z0) / PZ))
    i1 = int(math.ceil((max(p[1] for p in r) - Z0) / PZ)) + 1
    if j0 < 0 or i0 < 0 or j1 > NJ or i1 > NI or (j1 - j0) * (i1 - i0) > 4_000_000:
        return None
    im = Image.new('1', (j1 - j0, i1 - i0))
    ImageDraw.Draw(im).polygon([((x - X0) / PX - j0, (z - Z0) / PZ - i0) for x, z in r], fill=1)
    v = mnh[i0:i1, j0:j1][np.asarray(im)]
    v = v[np.isfinite(v) & (v > -5.0) & (v < 120.0)]
    if v.size < 5:
        return None
    return float(np.percentile(v, 15)), float(np.percentile(v, 93))


def decor(dossier, sortie):
    """Bâtiments, routes et barrages de la BD TOPO dans le format du moteur, voir FORMAT_DECOR."""
    import struct
    mnh = assembler(dossier, 'mnh') if os.path.isdir(os.path.join(dossier, 'mnh')) else None

    def dedans(pts):
        return all(X0 < x < X1 and Z0 < z < Z1 for x, z in pts)

    # bâtiments dessinés à part (annexe edifices.json du relevé, rectangles « remplace » [x0, z0, x1, z1]) : pas en double
    remplaces = []
    fe = os.path.join(os.path.dirname(sortie), 'edifices.json')
    if os.path.isfile(fe):
        for e in json.load(open(fe, encoding='utf-8')).get('edifices', []):
            for r in e.get('remplace', []) if isinstance(e, dict) else []:
                if isinstance(r, list) and len(r) == 4 and all(isinstance(v, (int, float)) for v in r):
                    remplaces.append(r)

    def remplace(pts):
        mx, mz = sum(x for x, _ in pts) / len(pts), sum(z for _, z in pts) / len(pts)
        return any(r[0] <= mx <= r[2] and r[1] <= mz <= r[3] for r in remplaces)

    bat = bytearray()
    nb = n_mes = n_rep = n_rem = 0
    for f in wfs('batiment', dossier):
        p = f['properties']
        if p.get('etat_de_l_objet') not in (None, 'En service'):
            continue
        h = p.get('hauteur') or 0.0
        g = f['geometry']
        for poly in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
            r = [jeu(*lonlat(q)) for q in poly[0]]
            if aire(r) < 12.0 or not dedans(r):
                continue
            if remplaces and remplace(r):
                n_rem += 1
                continue
            r = anneau(r, 0.4)
            if len(r) < 3 or len(r) > 250:
                continue
            t0, t1 = p.get('altitude_minimale_toit'), p.get('altitude_maximale_toit')
            toit = max(0.0, min(25.0, (t1 - t0) if (t0 and t1) else 0.0))
            u = (p.get('usage_1') or '') + ' ' + (p.get('nature') or '')
            style = 4 if (p.get('nature') or '') in ('Eglise', 'Chapelle') else 3 if p.get('construction_legere') else (2 if ('Commercial' in u or 'Industriel' in u or 'Sportif' in u) else
                                                            (1 if (h > 13.0 or aire(r + [r[0]]) > 600.0) else 0))
            me = mesurer_toit(r, mnh) if mnh is not None else None
            hb = h
            if me:
                if me[1] < 2.0:          # (rien de bâti au-dessus du sol : démoli ou erreur)
                    continue
                hb, toit = max(me[0], 0.0), max(me[1] - max(me[0], 0.0), 0.0)
                n_mes += 1
            elif hb <= 1.5:
                continue
            else:
                n_rep += 1
            hb = max(hb, 2.2)
            bat += struct.pack('<BBHH', len(r), style, int(min(hb, 80.0) * 10), int(min(toit, 25.0) * 10)) + suite(r)
            nb += 1
    rou = bytearray()
    nr = 0
    for f in wfs('troncon_de_route', dossier):
        p = f['properties']
        if str(p.get('position_par_rapport_au_sol', '0')) != '0':
            continue
        if (p.get('nature') or '') not in ('Route à 1 chaussée', 'Route à 2 chaussées', 'Bretelle', 'Rond-point', 'Type autoroutier',
                                           'Route empierrée'):
            continue
        imp = int(p.get('importance') or 5) if str(p.get('importance') or '5').isdigit() else 5
        larg = p.get('largeur_de_chaussee') or (6.0 if imp <= 3 else 4.5)
        g = f['geometry']
        for li in (g['coordinates'] if g['type'] == 'MultiLineString' else [g['coordinates']]):
            pts = douglas([jeu(*lonlat(q)) for q in li], 0.6)
            if len(pts) < 2 or len(pts) > 60000 or not dedans(pts):
                continue
            rou += struct.pack('<HBB', len(pts), int(min(larg, 25.0) * 5), max(1, min(6, imp))) + suite(pts)
            nr += 1
    bar = bytearray()
    nba = 0
    for f in wfs('construction_surfacique', dossier):
        if (f['properties'].get('nature') or '') != 'Barrage':
            continue
        g = f['geometry']
        for poly in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
            r = anneau([jeu(*lonlat(q)) for q in poly[0]], 0.3)
            if 3 <= len(r) <= 250 and dedans(r):
                bar += struct.pack('<B', len(r)) + suite(r)
                nba += 1
    os.makedirs(os.path.dirname(sortie), exist_ok=True)
    with open(sortie + '.tmp', 'wb') as s:
        s.write(struct.pack('<4sIIII', b'PNDC', 1, nb, nr, nba))
        s.write(bat)
        s.write(rou)
        s.write(bar)
    os.replace(sortie + '.tmp', sortie)
    print('décor : %d bâtiments (%d mesurés au LiDAR, %d à la hauteur de la BD TOPO, %d remplacés par des édifices), %d routes, '
          '%d barrages, %d Ko' % (nb, n_mes, n_rep, n_rem, nr, nba, os.path.getsize(sortie) >> 10))


# --- Suisse : relief swissALTI3D et photo aérienne SWISSIMAGE de swisstopo (données ouvertes, source à citer) --------
STAC_CH = 'https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swissalti3d/items'
WMS_CH = ('https://wms.geo.admin.ch/?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=ch.swisstopo.swissimage&STYLES='
          '&CRS=EPSG:4326&FORMAT=image/png&TRANSPARENT=true')
PAS_CH = 2.0                          # m : dalles à 2 m (celles à 0,5 m pèsent seize fois plus)


def emprise_geo():
    return LAT_O - Z1 / M_LAT, LON_O + X0 / M_LON, LAT_O - Z0 / M_LAT, LON_O + X1 / M_LON      # sud, ouest, nord, est


def dalles_ch(stac, gsd):
    """Dalles d'un kilomètre de swisstopo qui touchent le domaine : {« EEEE-NNNN » : (identifiant, adresse du GeoTIFF)},
    la plus récente de chaque dalle."""
    sud, ouest, nord, est = emprise_geo()
    dalles, u = {}, '%s?bbox=%.5f,%.5f,%.5f,%.5f&limit=100' % (stac, ouest, sud, est, nord)
    while u and len(dalles) < 20000:
        g = json.loads(lire_brut(u))
        for f in g.get('features', []):
            cle = str(f.get('id', '')).split('_')[-1]
            if not re.fullmatch(r'\d{4}-\d{4}', cle):
                continue
            for nom, a in f.get('assets', {}).items():
                if nom.endswith('.tif') and a.get('eo:gsd') == gsd and str(a.get('href', '')).startswith('https://data.geo.admin.ch/'):
                    if cle not in dalles or str(f['id']) > dalles[cle][0]:          # (la plus récente)
                        dalles[cle] = (str(f['id']), a['href'])
        u = next((l.get('href') for l in g.get('links', []) if l.get('rel') == 'next'), None)
        if u and not str(u).startswith('https://data.geo.admin.ch/'):       # (la page suivante reste chez le même service)
            u = None
    return dalles


def suisse(dossier):
    """Là où le relevé français n'a rien : le relief suisse à 2 m, rééchantillonné sur la grille du jeu. Écrit dans
    les tuiles de DOSSIER/mnt (créées si la France n'est pas une source) et garde, tuile par tuile, le masque des
    nœuds venus de Suisse (DOSSIER/ch_masque) pour la photo aérienne."""
    import numpy as np
    import tifffile
    from pyproj import Transformer
    from scipy import ndimage
    for d in ('ch_mnt', 'ch_masque', 'mnt'):
        os.makedirs(os.path.join(dossier, d), exist_ok=True)
    dalles = dalles_ch(STAC_CH, PAS_CH)
    print('dalles suisses', len(dalles), flush=True)
    if not dalles:
        return
    es = [int(c.split('-')[0]) for c in dalles]
    ns = [int(c.split('-')[1]) for c in dalles]
    e0, n1 = min(es) * 1000.0, (max(ns) + 1) * 1000.0
    W, H = int((max(es) + 1 - min(es)) * 1000 / PAS_CH), int((max(ns) + 1 - min(ns)) * 1000 / PAS_CH)
    m = np.memmap(os.path.join(dossier, '_ch.dat'), '<f4', 'w+', shape=(H, W))
    m[:] = np.nan
    cote = int(1000 / PAS_CH)
    for k, (cle, (_, href)) in enumerate(sorted(dalles.items())):
        f = os.path.join(dossier, 'ch_mnt', cle + '.tif')
        if not os.path.exists(f):
            d = lire_brut(href)
            with open(f + '.tmp', 'wb') as sortie:
                sortie.write(d)
            os.replace(f + '.tmp', f)
            time.sleep(0.05)
        a = tifffile.TiffFile(f).pages[0].asarray().astype('f4')
        if a.shape != (cote, cote):
            continue
        a[(a < -500.0) | (a > 9000.0)] = np.nan
        c, r = int((int(cle.split('-')[0]) * 1000.0 - e0) / PAS_CH), int((n1 - (int(cle.split('-')[1]) + 1) * 1000.0) / PAS_CH)
        m[r:r + cote, c:c + cote] = a
        if k % 50 == 0:
            print('dalle', k, '/', len(dalles), flush=True)
    vers = Transformer.from_crs(4326, 2056, always_xy=True)
    pas = 200
    jg, ig = np.meshgrid(np.arange(0, NJ + pas, pas), np.arange(0, NI + pas, pas))
    ec, nc = vers.transform(LON_O + (X0 + jg * PX) / M_LON, LAT_O - (Z0 + ig * PZ) / M_LAT)
    pris = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            f = os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj))
            a = np.fromfile(f, '<f4').reshape(h, w).copy() if os.path.exists(f) else np.full((h, w), np.nan, 'f4')
            vide = ~np.isfinite(a) | (a < -500.0) | (a > 9000.0)
            rien = vide.copy()
            fs = os.path.join(dossier, 'mnt_secours', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fs):        # (le secours français, moins fin, déborde de la frontière : la Suisse d'abord)
                vide |= np.unpackbits(np.load(fs))[:h * w].reshape(h, w).astype(bool)
            if vide.any():
                jj, ii = np.meshgrid(np.arange(tj, tj + w) / pas, np.arange(ti, ti + h) / pas)
                e = ndimage.map_coordinates(ec, [ii, jj], order=1)
                n = ndimage.map_coordinates(nc, [ii, jj], order=1)
                # (nan : hors de Suisse ; l'interpolation le propage, le nœud reste vide)
                r = ndimage.map_coordinates(m, [(n1 - n) / PAS_CH - 0.5, (e - e0) / PAS_CH - 0.5], order=1, mode='constant', cval=np.nan)
                masque = vide & np.isfinite(r)
                a[masque] = r[masque]
                a[rien & ~masque] = np.nan
                pris += int(masque.sum())
                np.save(os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj)), np.packbits(masque))
            if vide.any() or not os.path.exists(f):
                with open(f + '.tmp', 'wb') as sortie:
                    sortie.write(a.astype('<f4').tobytes())
                os.replace(f + '.tmp', f)
    print('nœuds pris au relief suisse : %d (%.1f %%)' % (pris, 100.0 * pris / (NI * NJ)), flush=True)


STAC_MNS_CH = 'https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swisssurface3d-raster/items'


def mnh_suisse(dossier):
    """Hauteur de végétation en Suisse, faite comme le MNH de l'IGN : modèle de surface swissSURFACE3D Raster (0,5 m,
    swisstopo, données ouvertes OGD) moins le relief du jeu, sur les seuls nœuds venus de Suisse (DOSSIER/ch_masque,
    voir suisse()) : un nœud n'a qu'une source, pas d'arbre en double à la frontière. Écrit dans les tuiles de
    DOSSIER/mnh (créées s'il n'y en a pas) ; « arbres » les détecte ensuite comme en France. À lancer après « suisse »."""
    import numpy as np
    import tifffile
    from pyproj import Transformer
    from scipy import ndimage
    for d in ('ch_mns', 'mnh'):
        os.makedirs(os.path.join(dossier, d), exist_ok=True)
    dalles = dalles_ch(STAC_MNS_CH, 0.5)
    print('dalles de surface suisses', len(dalles), flush=True)
    if not dalles:
        return
    pas = 1.0                         # (0,5 m réduit à 1 m par le maximum de 2 × 2 : le sommet d'un arbre reste)
    es = [int(c.split('-')[0]) for c in dalles]
    ns = [int(c.split('-')[1]) for c in dalles]
    e0, n1 = min(es) * 1000.0, (max(ns) + 1) * 1000.0
    W, H = int((max(es) + 1 - min(es)) * 1000 / pas), int((max(ns) + 1 - min(ns)) * 1000 / pas)
    m = np.memmap(os.path.join(dossier, '_ch_mns.dat'), '<f4', 'w+', shape=(H, W))
    m[:] = np.nan
    cote = int(1000 / pas)
    for k, (cle, (_, href)) in enumerate(sorted(dalles.items())):
        f = os.path.join(dossier, 'ch_mns', cle + '.tif')
        if not os.path.exists(f):
            d = lire_brut(href)
            with open(f + '.tmp', 'wb') as sortie:
                sortie.write(d)
            os.replace(f + '.tmp', f)
            time.sleep(0.05)
        a = tifffile.TiffFile(f).pages[0].asarray().astype('f4')
        if a.shape != (2 * cote, 2 * cote):
            continue
        a[(a < -500.0) | (a > 9000.0)] = np.nan
        a = a.reshape(cote, 2, cote, 2).max(axis=(1, 3))
        c, r = int((int(cle.split('-')[0]) * 1000.0 - e0) / pas), int((n1 - (int(cle.split('-')[1]) + 1) * 1000.0) / pas)
        m[r:r + cote, c:c + cote] = a
        if k % 50 == 0:
            print('dalle', k, '/', len(dalles), flush=True)
    vers = Transformer.from_crs(4326, 2056, always_xy=True)
    pg = 200
    jg, ig = np.meshgrid(np.arange(0, NJ + pg, pg), np.arange(0, NI + pg, pg))
    ec, nc = vers.transform(LON_O + (X0 + jg * PX) / M_LON, LAT_O - (Z0 + ig * PZ) / M_LAT)
    pris = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            fm = os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj))
            if not os.path.exists(fm):
                continue
            masque = np.unpackbits(np.load(fm))[:h * w].reshape(h, w).astype(bool)
            if not masque.any():
                continue
            sol = np.fromfile(os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj)), '<f4').reshape(h, w)
            f = os.path.join(dossier, 'mnh', '%05d_%05d.bin' % (ti, tj))
            a = np.fromfile(f, '<f4').reshape(h, w).copy() if os.path.exists(f) else np.full((h, w), -9999.0, 'f4')
            jj, ii = np.meshgrid(np.arange(tj, tj + w) / pg, np.arange(ti, ti + h) / pg)
            e = ndimage.map_coordinates(ec, [ii, jj], order=1)
            n = ndimage.map_coordinates(nc, [ii, jj], order=1)
            r = ndimage.map_coordinates(m, [(n1 - n) / pas - 0.5, (e - e0) / pas - 0.5], order=1, mode='constant', cval=np.nan)
            v = r - sol
            v = np.where(np.isfinite(v), v, -9999.0)
            a[masque] = v[masque]
            pris += int((masque & (v > 2.0)).sum())
            with open(f + '.tmp', 'wb') as sortie:
                sortie.write(a.astype('<f4').tobytes())
            os.replace(f + '.tmp', f)
    print('nœuds suisses de plus de 2 m de végétation ou de bâti : %d' % pris, flush=True)


VDA = ''                              # --vda=FICHIER : relief d'Aoste converti (u16 en décimètres + FICHIER.json)


def aoste(dossier):
    """Vallée d'Aoste : le relief LiDAR à 2 m de la Région (DTM 2005/2008, CC BY 4.0, un seul fichier pour toute la
    vallée, en UTM 32 ED50), là où ni la France ni la Suisse n'ont de relevé au mètre. Masque des nœuds pris :
    DOSSIER/it_masque."""
    import numpy as np
    from pyproj import Transformer
    from scipy import ndimage
    if not VDA or not os.path.exists(VDA + '.json'):
        raise SystemExit("relief d'Aoste : donner --vda=FICHIER (grille convertie, avec FICHIER.json)")
    t = json.load(open(VDA + '.json'))
    nc, nr, pas_it = int(t['ncols']), int(t['nrows']), float(t['cellsize'])
    e0, n1 = float(t['xllcorner']), float(t['yllcorner']) + nr * pas_it
    m = np.memmap(VDA, '<u2', 'r', shape=(nr, nc))
    for d in ('it_masque', 'mnt'):
        os.makedirs(os.path.join(dossier, d), exist_ok=True)
    vers = Transformer.from_crs(4326, 23032, always_xy=True)
    pas = 200
    jg, ig = np.meshgrid(np.arange(0, NJ + pas, pas), np.arange(0, NI + pas, pas))
    ec, ncd = vers.transform(LON_O + (X0 + jg * PX) / M_LON, LAT_O - (Z0 + ig * PZ) / M_LAT)

    def italien(ii, jj):
        """Altitude italienne aux nœuds (ii, jj) de la grille du jeu, nan hors couverture."""
        e = ndimage.map_coordinates(ec, [ii / pas, jj / pas], order=1)
        n = ndimage.map_coordinates(ncd, [ii / pas, jj / pas], order=1)
        r = (n1 - n) / pas_it - 0.5
        c = (e - e0) / pas_it - 0.5
        r0, r1 = int(max(r.min() - 2, 0)), int(min(r.max() + 3, nr))
        c0, c1 = int(max(c.min() - 2, 0)), int(min(c.max() + 3, nc))
        if r1 - r0 < 2 or c1 - c0 < 2:
            return np.full(ii.shape, np.nan, 'f4')
        bloc = np.asarray(m[r0:r1, c0:c1]).astype('f4') / 10.0
        bloc[bloc <= 0.0] = np.nan
        return ndimage.map_coordinates(bloc, [r - r0, c - c0], order=1, mode='constant', cval=np.nan)

    # Raccord : là où un autre relevé au mètre recouvre l'italien (les dalles voisines débordent de la frontière),
    # leur écart — plusieurs mètres sur les glaciers, relevés à quinze ans d'intervalle — est porté dans le
    # versant italien et s'éteint sur 400 m. Calculé sur les nœuds à 25 m.
    autre = np.full((NZ, NX), np.nan, 'f4')
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            f = os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj))
            if not os.path.exists(f):
                continue
            a = np.fromfile(f, '<f4').reshape(h, w)
            fs = os.path.join(dossier, 'mnt_secours', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fs):
                sec = np.unpackbits(np.load(fs))[:h * w].reshape(h, w).astype(bool)
                fc = os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj))
                if os.path.exists(fc):
                    sec &= ~np.unpackbits(np.load(fc))[:h * w].reshape(h, w).astype(bool)
                a = np.where(sec, np.nan, a)
            fi = os.path.join(dossier, 'it_masque', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fi):        # (déjà passé ici : ces nœuds ne sont pas un « autre » relevé)
                a = np.where(np.unpackbits(np.load(fi))[:h * w].reshape(h, w).astype(bool), np.nan, a)
            r0, c0 = (-ti) % K, (-tj) % K
            b = a[r0::K, c0::K]
            autre[(ti + r0) // K:(ti + r0) // K + b.shape[0], (tj + c0) // K:(tj + c0) // K + b.shape[1]] = b
    gj, gi = np.meshgrid(np.arange(NX) * float(K), np.arange(NZ) * float(K))
    ecart = np.where((autre > -500.0) & (autre < 9000.0), autre, np.nan) - italien(gi, gj)
    commun = np.isfinite(ecart) & (np.abs(ecart) < 60.0)
    raccord = np.zeros((NZ, NX), 'f4')
    if commun.any():
        ecart = ndimage.median_filter(np.where(commun, ecart, 0.0), size=3)
        distance, (qi, qj) = ndimage.distance_transform_edt(~commun, return_indices=True)
        raccord = (ecart[qi, qj] * np.exp(-distance * K * PX / 400.0)).astype('f4')
        print("raccord avec les relevés voisins : %d nœuds communs, écart médian %.1f m" % (
            int(commun.sum()), float(np.median(ecart[commun]))), flush=True)
    pris = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            f = os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj))
            a = np.fromfile(f, '<f4').reshape(h, w).copy() if os.path.exists(f) else np.full((h, w), np.nan, 'f4')
            vide = ~np.isfinite(a) | (a < -500.0) | (a > 9000.0)
            fi = os.path.join(dossier, 'it_masque', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fi):        # (reprise : les nœuds italiens sont refaits)
                vide |= np.unpackbits(np.load(fi))[:h * w].reshape(h, w).astype(bool)
            fs = os.path.join(dossier, 'mnt_secours', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fs):        # (le secours français déborde de la frontière : le relevé italien d'abord)
                sec = np.unpackbits(np.load(fs))[:h * w].reshape(h, w).astype(bool)
                fc = os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj))
                if os.path.exists(fc):
                    sec &= ~np.unpackbits(np.load(fc))[:h * w].reshape(h, w).astype(bool)
                vide |= sec
            if not vide.any():
                continue
            jj, ii = np.meshgrid(np.arange(tj, tj + w, dtype='f8'), np.arange(ti, ti + h, dtype='f8'))
            v = italien(ii, jj) + ndimage.map_coordinates(raccord, [ii / K, jj / K], order=1, mode='nearest')
            masque = vide & np.isfinite(v)
            if not masque.any():
                continue
            a[masque] = v[masque]
            # (couture : sur 60 m, le relevé voisin glisse vers l'italien là où les deux existent — pas de marche)
            pres = ndimage.distance_transform_edt(~masque)
            fondu = ~masque & np.isfinite(v) & np.isfinite(a) & (pres < 60.0)
            k = (pres[fondu] / 60.0).astype('f4')
            a[fondu] = v[fondu] + (a[fondu] - v[fondu]) * k * k * (3.0 - 2.0 * k)
            pris += int(masque.sum())
            np.save(os.path.join(dossier, 'it_masque', '%05d_%05d.npy' % (ti, tj)), np.packbits(masque))
            with open(f + '.tmp', 'wb') as sortie:
                sortie.write(a.astype('<f4').tobytes())
            os.replace(f + '.tmp', f)
    print("nœuds pris au relief d'Aoste : %d (%.1f %%)" % (pris, 100.0 * pris / (NI * NJ)), flush=True)


def lire_brut(u):
    # (https seulement : urllib ouvrirait aussi file:// ou ftp:// si un service rendait une telle adresse)
    if not str(u).startswith('https://'):
        raise RuntimeError('adresse refusée (https exigé) : %r' % str(u)[:120])
    for essai in range(6):
        try:
            return _reponse(urllib.request.Request(u, headers={'User-Agent': 'cimes-releve/0.1'}))
        except Exception as e:
            print('  reprise', essai, str(e)[:120], flush=True)
            time.sleep(5 + 15 * essai)
    raise RuntimeError(u)


def ortho_suisse(dossier):
    """Photo aérienne suisse sur les nœuds pris au relief suisse ; le reste de la tuile garde la photo française."""
    import io
    import numpy as np
    from PIL import Image
    os.makedirs(os.path.join(dossier, 'ortho'), exist_ok=True)
    faites = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            fm = os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj))
            f = os.path.join(dossier, 'ortho', '%05d_%05d.jpg' % (ti, tj))
            temoin = f + '.ch'
            if not os.path.exists(fm) or os.path.exists(temoin):
                continue
            masque = np.unpackbits(np.load(fm))[:h * w].reshape(h, w).astype(bool)
            if not masque.any():
                continue
            x0, z0 = X0 + (tj - 0.5) * PX, Z0 + (ti - 0.5) * PZ
            u = '%s&BBOX=%.8f,%.8f,%.8f,%.8f&WIDTH=%d&HEIGHT=%d' % (
                WMS_CH, LAT_O - (z0 + h * PZ) / M_LAT, LON_O + x0 / M_LON, LAT_O - z0 / M_LAT, LON_O + (x0 + w * PX) / M_LON, w, h)
            ch = np.asarray(Image.open(io.BytesIO(lire_brut(u))).convert('RGBA'))
            if ch.shape[:2] != (h, w):
                continue
            # (le relief suisse déborde de la frontière, pas la photo : fond transparent là où elle manque)
            masque &= ch[..., 3] > 0
            ch = ch[..., :3]
            np.save(os.path.join(dossier, 'ortho', '%05d_%05d.ch.npy' % (ti, tj)), np.packbits(masque))
            base = np.asarray(Image.open(f).convert('RGB')).copy() if os.path.exists(f) else np.full((h, w, 3), 235, 'u1')
            base[masque] = ch[masque]
            Image.fromarray(base).save(f, 'JPEG', quality=90)
            open(temoin, 'w').close()
            faites += 1
            time.sleep(0.2)
    print('tuiles de photo aérienne complétées en Suisse :', faites, flush=True)


WMS_S2 = ('https://tiles.maps.eox.at/wms?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:4326'
          '&LAYERS=s2cloudless&FORMAT=image/jpeg')


def ortho_secours(dossier):
    """Là où aucune source au mètre n'a de relief (nœuds vides de DOSSIER/mnt) : la mosaïque Sentinel-2 sans nuages
    de 2016 (10 m, EOX, CC BY 4.0), agrandie. Grossier, mais le versant d'en face n'est plus un aplat."""
    import io
    import numpy as np
    from PIL import Image
    os.makedirs(os.path.join(dossier, 'ortho'), exist_ok=True)
    faites = 0
    for ti in range(0, NI, T):
        for tj in range(0, NJ, T):
            h, w = min(T, NI - ti), min(T, NJ - tj)
            fm = os.path.join(dossier, 'mnt', '%05d_%05d.bin' % (ti, tj))
            f = os.path.join(dossier, 'ortho', '%05d_%05d.jpg' % (ti, tj))
            temoin = f + '.s2'
            if os.path.exists(temoin):
                continue
            vide = ~np.isfinite(np.fromfile(fm, '<f4').reshape(h, w)) if os.path.exists(fm) else np.ones((h, w), bool)
            fc, fp = os.path.join(dossier, 'ch_masque', '%05d_%05d.npy' % (ti, tj)), f[:-4] + '.ch.npy'
            fi = os.path.join(dossier, 'it_masque', '%05d_%05d.npy' % (ti, tj))
            if os.path.exists(fi):        # (relief italien, sans photo aérienne libre)
                vide |= np.unpackbits(np.load(fi))[:h * w].reshape(h, w).astype(bool)
            if os.path.exists(fc):        # (nœuds suisses restés sans photo)
                suisses = np.unpackbits(np.load(fc))[:h * w].reshape(h, w).astype(bool)
                peints = np.unpackbits(np.load(fp))[:h * w].reshape(h, w).astype(bool) if os.path.exists(fp) else np.zeros((h, w), bool)
                vide |= suisses & ~peints
            if not vide.any():
                continue
            x0, z0 = X0 + (tj - 0.5) * PX, Z0 + (ti - 0.5) * PZ
            u = '%s&BBOX=%.8f,%.8f,%.8f,%.8f&WIDTH=%d&HEIGHT=%d' % (
                WMS_S2, LAT_O - (z0 + h * PZ) / M_LAT, LON_O + x0 / M_LON, LAT_O - z0 / M_LAT, LON_O + (x0 + w * PX) / M_LON,
                max(w // 8, 2), max(h // 8, 2))
            s2 = np.asarray(Image.open(io.BytesIO(lire_brut(u))).convert('RGB').resize((w, h), Image.BICUBIC))
            base = np.asarray(Image.open(f).convert('RGB')).copy() if os.path.exists(f) else np.zeros((h, w, 3), 'u1')
            base[vide] = s2[vide]
            Image.fromarray(base).save(f, 'JPEG', quality=90)
            open(temoin, 'w').close()
            faites += 1
            time.sleep(0.3)
    print('tuiles de photo aérienne complétées par satellite :', faites, flush=True)


if __name__ == '__main__':
    for arg in [x for x in sys.argv if x.startswith('--vda=')]:
        VDA = arg.split('=', 1)[1]
        sys.argv.remove(arg)
    for arg in [x for x in sys.argv if x.startswith('--sources=')]:
        SOURCES.extend(v for v in arg.split('=', 1)[1].split(',') if v)
        sys.argv.remove(arg)
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(2)
    regler(sys.argv[1])
    quoi, dossier = sys.argv[2], sys.argv[3]
    os.makedirs(dossier, exist_ok=True)
    fr, ch = 'ign' in SOURCES, 'swisstopo' in SOURCES
    if quoi == 'telecharger' or (quoi == 'tout' and fr):
        for c in (sys.argv[4:] if quoi == 'telecharger' else []) or list(COUCHES):
            telecharger(dossier, c)
    if quoi == 'lambert' or (quoi == 'tout' and fr):
        mnt_lambert(dossier)
    if quoi == 'suisse' or (quoi == 'tout' and ch):
        suisse(dossier)
        ortho_suisse(dossier)
    if quoi == 'mnh_suisse' or (quoi == 'tout' and ch):
        mnh_suisse(dossier)
    if quoi == 'aoste' or (quoi == 'tout' and 'vda' in SOURCES):
        aoste(dossier)
    if quoi == 'ortho_secours' or (quoi == 'tout' and (ch or 'vda' in SOURCES)):
        ortho_secours(dossier)
    if quoi in ('relief', 'tout'):
        carreler_altitudes(dossier, os.path.join(dossier, 'relief.pnhd'))
    if quoi in ('relief_fin', 'tout'):
        relief_fin(dossier, os.path.join(RELEVE, 'moteur', 'relief_fin.bin'))
    if quoi == 'arbres' or (quoi == 'tout' and (fr or ch)):
        arbres(dossier, os.path.join(dossier, 'arbres.pnhd'))
    if quoi == 'decor' or (quoi == 'tout' and fr):
        decor(dossier, os.path.join(RELEVE, 'moteur', 'decor.bin'))
    if quoi == 'batiments' or (quoi == 'tout' and fr):
        batiments(dossier)
    if quoi == 'batiments_osm' or (quoi == 'tout' and ch):
        batiments_osm(dossier)
    if quoi in ('batiments', 'batiments_osm') or (quoi == 'tout' and (fr or ch)):
        nettoyer_arbres(dossier)
    if quoi in ('lignes_ajoutees', 'batiments', 'batiments_osm') or (quoi == 'tout' and (fr or ch)):
        degager_lignes(dossier)
    print(json.dumps({'ni': NI, 'nj': NJ}))
