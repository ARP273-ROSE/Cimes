"""outils/pylones_image.py : repère de la ligne, lecture d'un nuage fabriqué, hauteur par l'ombre (aucun accès au réseau)"""
import datetime
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "outils"))
import pylones_image as pi  # noqa: E402


def ligne(axe=None):
    return {"cle": "essai", "famille": "telesiege_debrayable", "voie": 5.0, "aval": [45.500, 6.600], "amont": [45.505, 6.606],
            "profil": [[0.0, 1800.0], [728.0, 1950.0]], "pylones": [], "axe": axe or [[45.500, 6.600], [45.505, 6.606]]}


def test_axe_aller_retour():
    pytest.importorskip("pyproj")
    axe = pi.Axe(ligne([[45.500, 6.600], [45.503, 6.602], [45.505, 6.606]]), 2154)
    s, t = np.array([0.0, 100.0, 400.0, 728.0]), np.array([0.0, 4.0, -6.0, 0.0])
    x, y = axe.points(s, t)
    m, s2, t2 = axe.a_plat(x, y, 9.0)
    assert m.all() and np.allclose(s2, s, atol=0.01) and np.allclose(t2, t, atol=0.01)
    assert abs(axe.ecart(400.0)) > 20                      # la ligne à virage s'écarte de sa corde
    assert all((bas <= haut).all() for _, bas, haut in axe.dalles(9.0))


def nuage(tetes, longueur=728.0, arbres=()):
    """sol en pente, câble à 10 m sur deux brins, têtes de pylônes (bras de 5 m, fût), arbres"""
    g = np.random.default_rng(3)
    z = lambda s: 1800.0 + 0.2 * s
    s = g.uniform(-20, longueur + 20, 30000)
    p = [np.c_[s, g.uniform(-9, 9, s.size), z(s) + g.normal(0, .05, s.size), np.full(s.size, 2.0)]]
    s = g.uniform(0, longueur, 1500)
    p.append(np.c_[s, g.choice([-2.5, 2.5], s.size) + g.normal(0, .06, s.size), z(s) + 10 + g.normal(0, .1, s.size), np.ones(s.size)])
    for d in tetes:
        p.append(np.c_[d + g.normal(0, .3, 90), g.uniform(-2.8, 2.8, 90), z(d) + 10.4 + g.normal(0, .2, 90), np.ones(90)])
        k = g.uniform(0, 10, 25)
        p.append(np.c_[d + g.normal(0, .15, 25), g.normal(0, .2, 25), z(d) + k, np.ones(25)])
    for d in arbres:
        k = g.uniform(1, 14, 400)
        p.append(np.c_[d + g.normal(0, 2, 400), g.normal(5, 1.5, 400), z(d) + k, np.full(400, 5.0)])
    return np.vstack(p)


def test_tetes_retrouvees():
    vrais = [40.0, 150.0, 290.0, 460.0, 640.0]
    r = pi.detecter(nuage(vrais, arbres=(95.0, 350.0)), 728.0, 5.0)
    assert len(r["pylones"]) == len(vrais) and all(abs(q["d"] - d) < 1.5 for q, d in zip(r["pylones"], vrais))
    assert all(abs(q["h"] - 10.0) < 0.7 for q in r["pylones"] if q["h"] is not None)
    assert sum(q["h"] is not None for q in r["pylones"]) >= 4


def test_axe_impose():
    p = nuage([200.0, 500.0])
    p[:, 1] += 6.0                                         # gares mal placées sur la carte : l'axe est à 6 m
    r = pi.detecter(p, 728.0, 5.0, (6.0, 6.0))
    assert [round(q["d"], -1) for q in r["pylones"]] == [200.0, 500.0]


def test_soleil_et_ombre():
    haut, az = pi.soleil(48.85, 2.35, datetime.datetime(2022, 6, 21, 11, 52))
    assert abs(haut - 64.6) < 0.3 and abs(az - 180) < 2    # midi solaire au solstice : 90 - latitude + 23,44
    assert abs(pi.hauteur_ombre(10.0, 45.0) - 10.0) < 1e-6
    assert pi.hauteur_ombre(10.0, 45.0, -2.0) == pytest.approx(8.0)


def test_aucune_source_interdite():
    adresses = [q[0] for q in pi.PHOTOS.values()] + [pi.WFS, pi.STAC]
    assert not any(mot in a for a in adresses for mot in ("google", "bing", "virtualearth", "apple", "strava"))
