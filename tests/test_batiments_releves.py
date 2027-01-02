"""Bâtiments relevés : volumes tirés du relevé, format de batiments.bin, fiches de façade (outils/batiments_releves.py)."""
import json
import re
import struct
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")
RACINE = Path(__file__).resolve().parents[1]
FICHES = RACINE / "outils" / "complements" / "batiments"
sys.path.insert(0, str(RACINE / "outils"))


def test_fiches_de_facade_lisibles():
    bande = re.compile(r"(bois|bois_vertical|tavaillon|pierre|crepi|metal)#[0-9a-f]{6}(/\d+)?")
    balcon = re.compile(r"(aucun|filants|separes|loggias)(#[0-9a-f]{6})?")
    cles = {"base", "murs", "bas", "haut", "balcons", "cotes", "fenetres", "etages", "toit", "supprimer", "corps", "fleche", "tours", "couper"}
    for f in FICHES.glob("*.json"):
        c = json.loads(f.read_text(encoding="utf-8"))
        fiches = list(c["types"].values()) + [b for b in c["batiments"].values() if isinstance(b, dict)]
        for b in fiches:
            assert set(b) <= cles, b
            assert all(bande.fullmatch(b[k]) for k in ("murs", "bas", "haut") if k in b), b
            assert "balcons" not in b or balcon.fullmatch(b["balcons"]), b
            assert b.get("base", next(iter(c["types"]))) in c["types"]
        assert all(b in c["types"] for b in c["batiments"].values() if isinstance(b, str))
        assert all(t in c["types"] for d in c["defauts"].values() for t in d)
        assert set(c["defauts"]) == {"chalet", "immeuble", "equipement", "leger", "eglise"}
        assert all(re.fullmatch(r"BATIMENT\d+(\.\d+)?", k) for k in c["batiments"])


def _releve(largeur, longueur, hauteur):
    x, z = np.meshgrid(np.arange(0.25, longueur, 0.5), np.arange(0.25, largeur, 0.5))
    x, z = x.ravel(), z.ravel()
    return x, z, hauteur(x, z) + np.random.default_rng(1).normal(0, 0.04, x.size)


def test_toit_a_deux_pans_et_gradins():
    pytest.importorskip("shapely")
    import volumes_batiments as V
    p = V.Polygon([(0, 0), (16, 0), (16, 10), (0, 10)])
    x, z, h = _releve(10, 16, lambda x, z: 8.0 - 0.5 * np.abs(z - 5.0))
    corps = V.decouper(p, x, z, h)
    assert len(corps) == 2
    assert sorted(round(c[1][2], 1) for c in corps) == [-0.5, 0.5]
    assert abs(sum(c[0].area for c in corps) - 160.0) < 0.5
    x, z, h = _releve(10, 24, lambda x, z: 6.0 + 3.0 * np.floor(x / 8.0))
    corps = V.decouper(V.Polygon([(0, 0), (24, 0), (24, 10), (0, 10)]), x, z, h)
    assert sorted(round(c[1][0]) for c in corps) == [6, 9, 12]
    assert all(c[1][1:] == (0.0, 0.0) for c in corps)


def test_format_relu_et_murs_caches(tmp_path):
    pytest.importorskip("shapely")
    import batiments_releves as B
    import mesurer_batiments as M
    import volumes_batiments as V
    bas, haut = V.Polygon([(0, 0), (8, 0), (8, 10), (0, 10)]), V.Polygon([(8, 0), (16, 0), (16, 10), (8, 10)])
    b = {"cle": "BATIMENT1", "p": {"nombre_d_etages": 2}, "corps": [[bas, (106.0, 0.0, 0.0)], [haut, (112.0, 0.0, 0.0)]], "aire": 160.0,
         "c": (8.0, 5.0), "fiche": {"murs": "bois#7a4a30", "balcons": "filants#112233"}, "toit": (90, 90, 90),
         "sol_en": lambda x, z: 100.0, "mesure": True}
    B.pieds([b])
    pieds = {tuple(sorted({q[0] for q in (pts[i], pts[(i + 1) % len(pts)])})): pied[i] for pts, pl, pied in b["aretes"] for i in range(len(pts))
             if pts[i][0] == pts[(i + 1) % len(pts)][0]}
    assert pieds[(0,)] is None and pieds[(16,)] is None
    commun = [pied[i] for pts, pl, pied in b["aretes"] for i in range(len(pts)) if pts[i][0] == pts[(i + 1) % len(pts)][0] == 8.0]
    assert sorted(map(str, commun)) == ["106.0", "cache"]
    compl = {"types": {}, "defauts": {}, "batiments": {}}
    B.habiller([b], compl)
    f = tmp_path / "batiments.bin"
    n = B.ecrire([(0.0, 0.0, 100.0)], [b], str(f))
    assert n == f.stat().st_size and struct.unpack_from("<4sIII", f.read_bytes()) == (b"PNBR", 1, 1, 1)
    zones, bats = M.lire_releves(str(f))
    assert zones == [(0.0, 0.0, 100.0)] and [c[1] for c in bats[0][2]] == [6.0, 12.0]
    assert sorted({p for p in bats[0][2][1][0]}) == [(8.0, 0.0), (8.0, 10.0), (16.0, 0.0), (16.0, 10.0)]


def test_fiches_des_stations_coherentes():
    """Chaque renvoi (famille, type) existe, et une famille par village porte le nom d'une zone."""
    import glob
    import json
    import os
    import re
    fichiers = glob.glob(os.path.join(os.path.dirname(__file__), "..", "outils", "complements", "batiments", "*.json"))
    assert fichiers
    teinte = re.compile(r"(bois|bois_vertical|tavaillon|pierre|crepi|metal)#[0-9a-f]{6}(/\d+)?$")
    for f in fichiers:
        c = json.load(open(f, encoding="utf-8"))
        zones = {z[3] for z in c["zones"]}
        assert len(zones) == len(c["zones"]), f
        assert set(c.get("defauts_zones", {})) <= zones, f
        noms = [n for d in [c["defauts"], *c.get("defauts_zones", {}).values()] for liste in d.values() for n in liste]
        fiches = list(c["types"].values()) + list(c["batiments"].values())
        noms += [b if isinstance(b, str) else b["base"] for b in fiches if isinstance(b, str) or "base" in b]
        assert set(noms) <= set(c["types"]), f
        for b in fiches:
            for k in ("murs", "bas", "haut"):
                if isinstance(b, dict) and b.get(k):
                    assert teinte.match(b[k]), (f, b[k])


def test_eglises_gardees_et_edifices_ecartes(tmp_path):
    """Une église d'une zone est toujours écrite : sans le module d'églises, elle doit rester affichée."""
    pytest.importorskip("shapely")
    import batiments_releves as B
    import mesurer_batiments as M
    import volumes_batiments as V
    b = []
    for i, nature in enumerate(("Eglise", "Indifférenciée", "Indifférenciée")):
        x = 40.0 * i
        b.append({"cle": "BATIMENT%d" % i, "p": {"nature": nature}, "corps": [[V.Polygon([(x, 0), (x + 10, 0), (x + 10, 20), (x, 20)]), (110.0, 0.0, 0.0)]],
                  "aire": 200.0, "c": (x + 5.0, 10.0), "toit": (90, 90, 90), "sol_en": lambda x, z: 100.0, "mesure": True, "zone": "Village", "fiche": None})
    b = B.a_garder(b, set(), [[79.0, 0.0, 91.0, 20.0]])          # (le troisième : dessiné à part)
    assert [q["cle"] for q in b] == ["BATIMENT0", "BATIMENT1"] and B.a_garder(b, {"BATIMENT0"}, []) == b[1:]
    B.pieds(b)
    B.habiller(b, {"types": {"mur": {"murs": "crepi#ddd5c0"}}, "defauts": {"eglise": ["mur"], "chalet": ["mur"]}, "batiments": {}})
    f = tmp_path / "batiments.bin"
    B.ecrire([(0.0, 0.0, 200.0)], b, str(f))
    assert len(M.lire_releves(str(f))[1]) == 2 and [q["style"] for q in b] == [4, 0]


def test_tour_non_confirmee_ecretee():
    """Un arbre au-dessus d'une cabane n'en fait pas une tour ; une cage d'ascenseur contre un immeuble aussi haut reste."""
    pytest.importorskip("shapely")
    import batiments_releves as B
    import volumes_batiments as V

    def bat(x, cote, h, carte):
        q = V.Polygon([(x, 0), (x + cote, 0), (x + cote, cote), (x, cote)])
        return {"p": {"hauteur": carte}, "corps": [[q, (100.0 + h, 0.0, 0.0)]], "aire": q.area, "sol_en": lambda x, z: 100.0, "mesure": True}
    cabane, chalet, cage, immeuble = bat(0, 4, 27, None), bat(100, 10, 30, 6.0), bat(200, 4, 27, 5.0), bat(204, 20, 28, 26.0)
    B.ecreter([cabane, chalet, cage, immeuble])
    assert [round(b["corps"][0][1][0] - 100.0, 1) for b in (cabane, chalet, cage, immeuble)] == [3.0, 6.5, 27.0, 28.0]


def test_pan_sans_coin_hors_des_hauteurs_lues():
    """Toit à quatre pans pris pour un seul pan raide : les coins restent dans les hauteurs lues, un vrai pan ne bouge pas."""
    pytest.importorskip("numpy")
    pytest.importorskip("shapely")
    import batiments_releves as B
    q = B.V.Polygon([(0, 0), (20, 0), (20, 14), (0, 14)])
    x, z = (v.ravel() for v in np.meshgrid(np.arange(0.5, 20), np.arange(0.5, 14)))
    croupe = 112.0 + np.minimum(np.minimum(x, 20 - x), np.minimum(z, 14 - z)) * 0.9
    a = B.borner(q, (100.0, 1.0, 0.1), x, z, croupe)
    y = [a[0] + a[1] * cx + a[2] * cz for cx, cz in q.exterior.coords]
    assert max(y) < croupe.max() + 1.1 and min(y) > croupe.min() - 1.1
    pan = (110.0, 0.3, -0.2)
    assert B.borner(q, pan, x, z, pan[0] + pan[1] * x + pan[2] * z) == pan
    # bande d'un mètre au bord d'un gradin de 5 m : un palier (une pente de 430 % faisait refuser tout le fichier des 3 Vallées)
    bande = B.V.Polygon([(0, 0), (12, 0), (12, 1), (0, 1)])
    x, z = (v.ravel() for v in np.meshgrid(np.arange(0.25, 12, 0.5), np.array([0.05, 0.35, 0.65, 0.95])))
    p = B.borner(bande, (100.0, 0.0, 9.0), x, z, 100.0 + 5.0 * z)
    assert np.hypot(p[1], p[2]) <= B.V.PENTE_MAXI and 100 <= p[0] <= 105


def test_corps_hors_limites_dit_a_l_ecriture(tmp_path):
    pytest.importorskip("numpy")
    pytest.importorskip("shapely")
    import batiments_releves as B
    pts = [(0, 0), (9, 0), (9, 9), (0, 9)]
    b = {'cle': 'X', 'fiche': {}, 'p': {}, 'h': 6.0, 'mesure': True, 'lu': False, 'toit': (1, 2, 3), 'c': (0.0, 0.0), 'style': 0, 'bas': 0.0,
         'sol': 0.0, 'aretes': [(pts, (6.0, 0.0, 4.3), [None] * 4)]}
    with pytest.raises(SystemExit):
        B.ecrire([(0, 0, 50)], [b], str(tmp_path / 'batiments.bin'))


def test_cage_ronde_seulement():
    import math
    pytest.importorskip("numpy")
    pytest.importorskip("shapely")
    import batiments_releves as B
    rond = [(2.5 * math.cos(k * math.pi / 5), 2.5 * math.sin(k * math.pi / 5)) for k in range(10)]
    assert B.ronde(rond, 27.0)
    assert not B.ronde(rond, 5.0)
    assert not B.ronde([(0, 0), (5, 0), (5, 4), (0, 4)], 27.0)
    assert not B.ronde([(10 * x, 10 * z) for x, z in rond], 27.0)


def test_toit_coupe_loin_de_l_origine():
    """À plus de 9 km de l'origine de la station (Zermatt, Courchevel, Vaujany), un toit à deux pans restait une seule plaque."""
    pytest.importorskip("shapely")
    import volumes_batiments as V
    for x0, z0 in ((0.0, 0.0), (3700.0, -9400.0), (-11800.0, 2100.0)):
        p = V.Polygon([(x0, z0), (x0 + 12, z0), (x0 + 12, z0 + 10), (x0, z0 + 10)])
        x, z = (a.ravel() for a in np.meshgrid(x0 + np.arange(0.75, 11.5, 0.5), z0 + np.arange(0.75, 9.5, 0.5)))
        h = 1600.0 + 8.0 - 0.4 * np.abs(z - z0 - 5.0)
        corps = V.decouper(p, x, z, h, 10)
        assert len(corps) == 2, (x0, z0, len(corps))
        assert sorted(round(c[1][2], 2) for c in corps) == [-0.4, 0.4]


def test_deux_pans_sans_mesure():
    pytest.importorskip("shapely")
    import batiments_releves as B
    p = B.V.Polygon([(9000, 0), (9012, 0), (9012, 8), (9000, 8)])
    corps = B.deux_pans(p, 2000.0, 5.9)
    assert len(corps) == 2 and abs(sum(q.area for q, _ in corps) - 96) < 1e-6
    haut = [pl[0] + pl[1] * 9006 + pl[2] * 4 for _, pl in corps]
    rive = [max(pl[0] + pl[1] * x + pl[2] * z for x, z in ((9000, 0), (9000, 8)) if q.distance(B.V.shapely.Point(x, z)) < 0.1) for q, pl in corps]
    assert abs(haut[0] - haut[1]) < 1e-6 and all(r < haut[0] for r in rive)          # faîte commun, plus haut que les rives
