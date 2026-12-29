"""Bâtiments et routes de Suisse et de la Vallée d'Aoste (outils/lieux_voisins.py), sans réseau."""
import json
import os
import struct
import sys

import pytest

pytest.importorskip('numpy')
pytest.importorskip('shapely')
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RACINE, 'outils'))
import lieux_voisins as L  # noqa: E402


def test_feuille_au_25000():
    assert L.feuille(2624000, 1096500) == '1348-11'          # Zermatt
    assert L.feuille(2636000, 1162000) == '1228-42'          # Wengen


def _releve(tmp_path, monkeypatch, batiments, routes):
    m = tmp_path / 'moteur'
    m.mkdir(exist_ok=True)
    (tmp_path / 'station.json').write_text(json.dumps({'id': 'essai', 'pays': 'CH', 'origine': {'lat': 46.0, 'lon': 7.7}}))
    (tmp_path / 'relief.grille').write_text(json.dumps({'nx': 81, 'nz': 81, 'x0': -1000, 'z0': -1000, 'pas': 25}))
    (m / 'trains.json').write_text(json.dumps({'trains': [{'trace': [[-900, 0, 0], [900, 0, 0]], 'tunnels': [[0, 500]]}]}))
    (m / 'pistes.json').write_text(json.dumps([['A', 1, [600, 500, 600, 900]], ['B', 5, [100, 0, 100, 400]]]))
    monkeypatch.setattr(L.P, 'SOURCES', [])
    monkeypatch.setattr(L, 'batiments_suisses', lambda *a: batiments)
    monkeypatch.setattr(L, 'batiments_aoste', lambda *a: [])
    monkeypatch.setattr(L, 'routes_tlm', lambda *a: routes)
    monkeypatch.setattr(L, 'routes_osm', lambda *a: [])
    return m / 'decor.bin'


def carre(x, z, c=12.0):
    return [(x, z), (x + c, z), (x + c, z + c), (x, z + c), (x, z)]


def test_decor_voie_degagee_et_format(tmp_path, monkeypatch):
    f = _releve(tmp_path, monkeypatch, [(carre(100, 100), 0, 6.0, 3.0), (carre(300, -6), 0, 6.0, 3.0), (carre(-800, -6), 0, 6.0, 3.0),
                                         (carre(594, 700), 0, 6.0, 3.0)],
                [([(0, 50), (200, 50)], 2.4, 6)])
    L.decor(str(tmp_path), str(tmp_path), '')
    d = f.read_bytes()
    # écartés : sur la voie, sur l'axe de la piste ; gardés : au-dessus du tunnel, sur un itinéraire de randonnée
    assert struct.unpack_from('<4sIIII', d) == (b'PNDC', 1, 2, 1, 0)
    n, style, mur, toit = struct.unpack_from('<BBHH', d, 20)
    assert (n, style, mur, toit) == (4, 0, 60, 30)
    assert L.suite_lue(d, 26, 4) == [(100, 100), (112, 100), (112, 112), (100, 112)]


def test_decor_ajoute_sans_doubler(tmp_path, monkeypatch):
    f = _releve(tmp_path, monkeypatch, [(carre(100, 100), 0, 6.0, 3.0)], [([(0, 50), (200, 50)], 4.0, 4)])
    L.decor(str(tmp_path), str(tmp_path), '')
    un = f.read_bytes()
    with pytest.raises(SystemExit):          # relancé sur son propre résultat : refus, fichier intact
        L.decor(str(tmp_path), str(tmp_path), '')
    assert f.read_bytes() == un
    monkeypatch.setattr(L, 'batiments_suisses', lambda *a: [(carre(100, 100), 0, 6.0, 3.0), (carre(400, 400), 0, 6.0, 3.0)])
    monkeypatch.setattr(L, 'routes_tlm', lambda *a: [])
    L.decor(str(tmp_path), str(tmp_path), '')
    assert struct.unpack_from('<4sIIII', f.read_bytes()) == (b'PNDC', 1, 2, 1, 0)


def test_complements_du_pays():
    for s, pays in (('zermatt-cervinia', {'ch', 'it', 'pie'}), ('jungfrau', {'ch'}), ('portes-du-soleil', {'fr', 'ch'}),
                     ('vallee-de-chamonix', {'fr', 'ch', 'it'})):
        with open(os.path.join(RACINE, 'outils', 'complements', 'batiments', s + '.json'), encoding='utf-8') as f:
            c = json.load(f)
        assert {z[4] if len(z) > 4 else 'fr' for z in c['zones']} == pays
        noms = [n for d in [c['defauts'], *c.get('defauts_zones', {}).values()] for li in d.values() for n in li]
        assert set(noms) <= set(c['types'])


def test_piemont_sans_modele_de_surface(tmp_path, monkeypatch):
    """Hauteur de la base seule : toit à deux pans, faîtage dans l'axe long, hauteur donnée à mi-pente."""
    pytest.importorskip('scipy')
    import numpy as np
    import batiments_releves as B
    (tmp_path / 'relief.grille').write_text(json.dumps({'nx': 81, 'nz': 81, 'x0': -1000, 'z0': -1000, 'pas': 25}))
    np.full((81, 81), 1300.0, '<f4').tofile(tmp_path / 'relief.f32')
    lieu = L.LieuPiemont({'origine': {'lat': 45.97, 'lon': 7.97}}, str(tmp_path))
    lieu.releve = str(tmp_path)
    long = [(0, 0), (20, 0), (20, 10), (0, 10), (0, 0)]
    lieu._bat = [('PIEa', long, '', False, 7.0, True), ('PIEb', carre(60, 0, 4.0), '', True, 3.2, False)]
    b = B.relever(lieu, (0.0, 0.0, 100.0), {'batiments': {}})
    assert [q['cle'] for q in b] == ['PIEa', 'PIEb']
    assert len(b[0]['corps']) == 2
    y = [pl[0] + pl[1] * 10 + pl[2] * 5 for _, pl in b[0]['corps']]          # (au faîtage)
    assert all(abs(v - (1300 + 7.0 + 0.36 * 2.5)) < 0.05 for v in y)


def test_plaine_laissee_de_cote():
    class Lieu:
        def batiments3d(self, *a):
            return [{'nature': '', 'sol': s, 'egout': s + 6, 'faite': s + 9, 'anneaux': [carre(0, 0)]} for s in (400.0, 1050.0)]
    assert len(L.batiments_suisses(Lieu(), 0, 0, 1, 1)) == 2
    assert len(L.batiments_suisses(Lieu(), 0, 0, 1, 1, 600.0)) == 1
