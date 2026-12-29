"""Arbres des versants voisins (outils/arbres_voisins.py), sans réseau."""
import json
import os
import struct
import sys

import pytest

np = pytest.importorskip('numpy')
for _m in ('scipy', 'shapely', 'zstandard'):
    pytest.importorskip(_m)
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RACINE, 'outils'))
import arbres_voisins as A  # noqa: E402


def _foret(pas, n, ecart):
    """Cônes de 15 m tous les `ecart` m, sur une grille de n × n mailles."""
    i, j = np.meshgrid(np.arange(n) * pas, np.arange(n) * pas, indexing='ij')
    d = np.hypot((i + ecart / 2) % ecart - ecart / 2, (j + ecart / 2) % ecart - ecart / 2)
    return np.clip(15.0 - 4.0 * d, 0, None)


@pytest.mark.parametrize('pas,ecart', [(1.0, 8), (2.0, 8)])
def test_un_arbre_par_cime(pas, ecart):
    n = int(160 / pas)
    i, j, h = A.sommets(_foret(pas, n, ecart), pas, np.ones((n, n), bool))
    assert abs(len(i) - (160 / ecart) ** 2) < 45
    assert np.median(h) == 15.0


def test_ni_toit_ni_arbre_isole_hors_des_bois():
    m = np.zeros((200, 200))
    m[80:110, 80:110] = 9.0          # (toit plat)
    m[20:23, 20:23] = [[4, 7, 4], [7, 12, 7], [4, 7, 4]]
    i, j, _ = A.sommets(m, 1.0)
    assert not len(i)


def test_fichier_relu(tmp_path):
    a = np.array([[-990.0, -990.0, 12.0], [10.0, 20.0, 8.0], [900.0, 400.0, 30.0]])
    A.ecrire(str(tmp_path / 'a'), a, -1000.0, -1000.0)
    b = A.lire_arbres(str(tmp_path / 'a'))
    assert np.abs(b[np.argsort(b[:, 0])] - a).max() < 0.26


def test_obstacles(tmp_path):
    m = tmp_path / 'moteur'
    m.mkdir()
    (m / 'pistes.json').write_text(json.dumps([['A', 1, [0, 0, 0, 100]], ['B', 5, [50, 0, 50, 100]]]))
    suite = struct.pack('<ii', 1000, 0) + struct.pack('<hh', 0, 1000)
    toit = struct.pack('<ii', 2000, 0) + struct.pack('<hhhhhh', 100, 0, 0, 100, -100, 0)
    (m / 'decor.bin').write_bytes(struct.pack('<4sIIII', b'PNDC', 1, 1, 1, 0) + struct.pack('<BBHH', 4, 0, 60, 20) + toit
                                  + struct.pack('<HBB', 2, 20, 5) + suite)
    x = np.array([5.0, 9.0, 52.0, 56.0, 103.0, 106.0, 205.0, 214.0])
    assert A.Obstacles(str(tmp_path)).libres(x, np.array([50.0] * 6 + [5.0, 5.0])).tolist() == [False, True] * 4


def test_tuile_aostaine_a_une_colonne_de_plus(tmp_path, monkeypatch):
    """Certaines tuiles de l'ouest ont 1 002 colonnes : jetées, elles laissaient le val Vény sans relevé."""
    pytest.importorskip('pyproj')
    import io
    import zipfile
    import lieux_voisins as L
    vus = []

    def fausse(col):
        f = str(tmp_path / ('%d.zip' % col))
        b = io.BytesIO()
        np.savetxt(b, np.full((1001, col), 7), fmt='%d')
        with zipfile.ZipFile(f, 'w') as z:
            z.writestr('a.ASC', '\n'.join('t %d' % k for k in range(6)) + '\n' + b.getvalue().decode())
        return f
    lieu = L.LieuAoste.__new__(L.LieuAoste)
    lieu.grille = lambda *a: (np.zeros((2, 2)), np.zeros((2, 2)))
    lieu._tuiles = lambda *a: {k: (0, 0, fausse(k), 'a.ASC') for k in (1001, 1002, 900)}
    lieu._raster = lambda nom, x, z, n, f: f()
    monkeypatch.setattr(L, '_poser', lambda e, n, d, lire, pas: vus.extend(None if (q := lire(i)) is None else q.shape for _, i in d))
    lieu.couche('mns', 0, 0, 2)
    assert vus == [(1001, 1001), (1001, 1001), None]


def test_second_arbre_du_moteur_au_large(tmp_path):
    """Le moteur ajoute un second arbre jusqu'à 12 m du premier : lui non plus ne tombe pas sur la route."""
    alea = np.random.default_rng(1)
    a = np.column_stack([alea.uniform(10, 240, 3000), alea.uniform(10, 240, 3000), np.full(3000, 24.0)])
    a = a[np.abs(a[:, 0] - 125) > 5]

    def libres(x, z):
        return np.abs(x - 125) > 5
    f = str(tmp_path / 'a')

    def fautes(garde):
        A.ecrire(f, a, 0.0, 0.0, garde)
        b = A.lire_arbres(f)
        ux, uz = np.round(b[:, 0] / 250 * 65535), np.round(b[:, 1] / 250 * 65535)
        dx, _ = A.second(ux, uz, np.arange(len(b)), np.full(len(b), 42.0))
        return int((~libres(b[:, 0] + dx, b[:, 1]) & (b[:, 2] > 0)).sum()), int((b[:, 2] > 0).sum())
    assert fautes(None)[0] > 50
    assert fautes(libres) == (0, len(a))
