"""Étape haute montagne : aucune station sans elle, tracés continus qui finissent quelque part."""
import importlib
import json
import math
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")      # (absent de la fabrication en ligne)

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
hm = importlib.import_module("haute_montagne")
releve = importlib.import_module("releve_station")


def test_aucune_station_sans_l_etape():
    """Chaque station du dépôt a cherché ses itinéraires ; zéro tracé seulement si « cherché, rien trouvé »."""
    bilans = json.loads((RACINE / "outils" / "haute_montagne_bilans.json").read_text(encoding="utf-8"))
    stations = {f.stem for f in (RACINE / "outils" / "complements").glob("*.json")} | {"tignes-val-disere"}
    assert stations <= set(bilans), "étape haute montagne pas faite : %s" % sorted(stations - set(bilans))
    for s, b in bilans.items():
        assert b["cherche"] is True and (b["traces"] > 0 or b["resultat"] == "cherché, rien trouvé"), s


def test_releve_sans_bilan_refuse(tmp_path):
    with pytest.raises(SystemExit):
        hm.controler(tmp_path)
    f = tmp_path / "haute_montagne.bilan"
    f.write_text(json.dumps({"bilan": {"cherche": True, "traces": 0, "resultat": "0 tracé"}}), encoding="utf-8")
    with pytest.raises(SystemExit):
        hm.controler(tmp_path)
    f.write_text(json.dumps({"bilan": {"cherche": True, "traces": 0, "resultat": "cherché, rien trouvé"}}), encoding="utf-8")
    assert hm.controler(tmp_path)["traces"] == 0


def _calcul(voies, pistes=(), ch=(), relations=(), falaise=False, **k):
    """Pente régulière vers le sud (0,3) de 4 km de côté ; voies : [id, étiquettes, [(x, z)…]]."""
    rep = releve.Repere(46.0, 7.0)
    n = 161
    h = np.repeat((3000.0 - 0.3 * 25.0 * np.arange(n))[:, None], n, 1).astype(np.float32)
    if falaise:
        h[80:, :70] -= 150.0               # paroi à l'ouest, passage à l'est
    geo = lambda l: [dict(zip(("lat", "lon"), rep.geo(*q))) for q in l]          # noqa: E731
    osm = {"elements": [{"type": "way", "id": i, "tags": t, "geometry": geo(l)} for i, t, l in voies] + list(relations)}
    t = hm.Terrain(h, -2000.0, -2000.0, 25.0)
    return hm.itineraires(osm, [[a, [rep.geo(*q) for q in l], c] for a, l, c in ch], t, rep, [list(p) for p in pistes], [], **k), t


RANDO = {"piste:type": "skitour"}


def test_troncons_recolles_et_bas_prolonge():
    """Deux tronçons du même nom à 100 m : un seul tracé, trou compté ESTIMÉ, bas mené jusqu'à la piste."""
    r, t = _calcul([[1, {**RANDO, "name": "Grand Col"}, [(0, -1500), (0, -800)]], [2, {**RANDO, "name": "Grand Col"}, [(0, 100), (0, -700)]]],
                   [["Bleue", 1, [-500.0, 300.0, 500.0, 300.0]]])
    assert len(r["traces"]) == 1 and r["traces"][0][:2] == ["Grand Col", 5]
    axe = r["traces"][0][2]
    assert abs(axe[1] + 1500) < 30 and abs(axe[-1] - 300) < 40, "du haut jusqu'à la piste"
    d = r["detail"][0]
    assert d["fin"] == "piste" and 250 <= d["estime_m"] <= 360


def test_tri_des_descentes_et_corrections():
    """Freeride sans numéro : haute montagne ; à numéro, damé, abandonné ou écarté : non ; forcé : gardé même court."""
    fr = {"piste:type": "downhill", "piste:difficulty": "freeride"}
    ligne = lambda x, l=600: [(x, -1000), (x, -1000 + l)]          # noqa: E731
    voies = [[1, {**fr, "name": "Couloir"}, ligne(-1200)], [2, {**fr, "ref": "7"}, ligne(-800)],
             [3, {**fr, "piste:grooming": "classic"}, ligne(-400)], [4, {**fr, "abandoned": "yes"}, ligne(0)],
             [5, {**fr, "name": "Écartée"}, ligne(400)], [6, {**fr, "name": "Courte"}, ligne(800, 120)], [7, fr, ligne(1200)]]
    r, _ = _calcul(voies, forces=frozenset({6}), exclus=frozenset({"Écartée"}))
    assert sorted(q[0] for q in r["traces"]) == ["", "Couloir", "Courte"]


def test_paroi_contournee_et_sortie_d_emprise():
    r, t = _calcul([[1, {**RANDO, "name": "Paroi"}, [(-400, -800), (-400, 800)]]], falaise=True)
    for q in r["traces"]:
        l = hm.points(list(zip(q[2][::2], q[2][1::2])), 10.0)
        assert not t.parois(l), "paroi restée sur le tracé"
    # sort au sud, sans rien d'où repartir dedans : écarté et signalé
    r, _ = _calcul([[1, {**RANDO, "name": "Dehors"}, [(0, 0), (0, 5000)]]])
    assert not r["traces"] and r["manques"][0][0] == "Dehors" and r["bilan"]["resultat"] == "cherché, rien trouvé"


def test_itineraire_suisse_double_non_repris():
    """Même parcours dans les deux sources : une fois ; une variante sans nom : sa seule partie neuve, rattachée."""
    r, t = _calcul([[1, {**RANDO, "name": "Classique"}, [(0, -1500), (0, 1500)]]],
                   ch=[["", [(10, -1500), (10, 1500)], "swisstopo rang 1"], ["", [(0, 0), (900, 900)], "swisstopo rang 2"]])
    assert [d["source"][:12] for d in r["detail"]] == ["OpenStreetMa", "swisstopo ra"]
    x, z = r["traces"][1][2][:2]
    assert math.hypot(x, z) < 120


def test_contour_de_domaine_et_descentes_en_v():
    """Un contour (domaine hors-piste dessiné en surface) n'est pas un tracé ; deux descentes du même nom qui se rejoignent
    par le bas en font deux, jamais une descente suivie d'une montée."""
    fr = {"piste:type": "downhill", "piste:difficulty": "freeride"}
    tour = [(-1500, -1500), (-900, -1500), (-900, 0), (-1500, 0), (-1500, -1500)]
    r, t = _calcul([[1, {**fr, "name": "Domaine", "landuse": "winter_sports"}, tour], [2, {**fr, "name": "Combe"}, [(0, -1500), (300, 500)]],
                    [3, {**fr, "name": "Combe"}, [(900, -1400), (320, 520)]]])
    assert [q[0] for q in r["traces"]] == ["Combe", "Combe"]
    for q in r["traces"]:
        h = [t.alt(v) for v in hm.points(list(zip(q[2][::2], q[2][1::2])))]
        assert all(b < a + 1.0 for a, b in zip(h, h[1:]))


def test_itineraires_principaux():
    d = [{"nom": "S%d" % i, "haut": 3000 + i, "bas": 2000, "source": "swisstopo %d" % i} for i in range(40)]
    d.append({"nom": "Classique", "haut": 2500, "bas": 2000, "source": "OpenStreetMap, relation 1"})
    p = hm.principaux(d)
    assert len(p) == hm.PRINCIPAUX and p[0] == "Classique" and p[1] == "S39"
    assert hm.principaux(d[:5]) == []


def test_recalage_local():
    l, m = hm.recaler([(0.0, 0.0), (0.0, 1000.0)], [((0.0, 500.0), (30.0, 500.0)), ((900.0, 500.0), (0.0, 0.0))])
    x = lambda z: min(l, key=lambda q: abs(q[1] - z))[0]          # noqa: E731
    assert m == 240.0 and x(500) == 30.0 and x(530) == 30.0 and x(300) == 0.0 and x(1000) == 0.0


def test_vraie_sortie_a_la_place_du_raccord():
    """« haute_montagne_fins » : le bas du tracé suit la sortie donnée, sans raccord automatique ni mètre estimé."""
    r, _ = _calcul([[1, {**RANDO, "name": "Mer"}, [(0, -1500), (0, -200)]]], [["Bleue", 1, [-500.0, 300.0, 500.0, 300.0]]],
                   fins={"Mer": [(5.0, -300.0), (400.0, -200.0), (400.0, 300.0)]})
    axe = r["traces"][0][2]
    assert abs(axe[-2] - 400) < 5 and abs(axe[-1] - 300) < 5 and r["detail"][0]["estime_m"] == 0


def _classiques():
    return json.loads(hm.CLASSIQUES.read_text(encoding="utf-8"))


def test_classiques_cherchees_pour_chaque_station():
    """Chaque station a sa liste de classiques absentes des bases ouvertes (vide si la carte officielle les a toutes)."""
    bilans = json.loads((RACINE / "outils" / "haute_montagne_bilans.json").read_text(encoding="utf-8"))
    c = _classiques()
    assert set(bilans) <= set(c), "classiques pas cherchées : %s" % sorted(set(bilans) - set(c))
    for s, l in c.items():
        assert bilans[s].get("classiques_estimees", 0) >= sum("trace" in q for q in l) > -1, s


def test_classiques_estimees_et_sourcees():
    """Chaque tracé dit d'où vient chaque lieu, sa confiance par tronçon, et passe bien par ses lieux ; sinon, pourquoi."""
    for s, l in _classiques().items():
        for c in l:
            if "trace" not in c:
                assert c["impossible"], c["nom"]
                continue
            assert c["depart"].startswith(("remontée", "montée à p")), c["nom"]
            assert {p[3].split(",")[0] for p in c["passages"]} <= {"IGN", "OSM", "relief"}, c["nom"]
            assert len(c["troncons"]) == len(c["passages"]) - 1
            assert c["essai"].startswith(("pas encore skiée", "skiée")), c["nom"]
            assert all(t["confiance"] in ("bonne", "moyenne", "faible") for t in c["troncons"])
            assert all(t["confiance"] == "faible" for t in c["troncons"] if t["pente_max"] >= 45), c["nom"]
            rep = releve.Repere(*c["trace"][0])
            ligne = hm.points([rep.local(*q) for q in c["trace"]], 10.0)
            for p in c["passages"]:
                assert min(math.dist(rep.local(p[1], p[2]), q) for q in ligne) < 130, (c["nom"], p[0])


def test_classique_posee_comme_estimee():
    """Posée avec « (tracé estimé) » dans son nom et comptée entièrement estimée ; sans tracé, elle est listée manquante."""
    rep = releve.Repere(46.0, 7.0)
    c = [{"nom": "Combe", "depart": "remontée", "passages": [["Haut", 0, 0, "IGN"], ["Bas", 0, 0, "OSM"]],
          "trace": [list(rep.geo(0.0, -1500.0)), list(rep.geo(0.0, 500.0))]}, {"nom": "Perdue", "impossible": "sans source"}]
    r, _ = _calcul([], classiques=c)
    assert [t[0] for t in r["traces"]] == ["Combe" + hm.ESTIME] and r["detail"][0]["estime_m"] == r["detail"][0]["m"] == 2000
    assert ["Perdue", "description publiée", "sans source"] in r["manques"] and r["bilan"]["classiques_estimees"] == 1


def test_classique_part_hors_de_la_gare():
    """Départ d'une remontée : le tracé commence 40 m après le bout du câble (au ski, on restait pris dans la gare)."""
    rep = releve.Repere(46.0, 7.0)
    c = [{"nom": "Combe", "depart": "remontée", "passages": [["arrivée Bosse", 0, 0, "OSM"], ["Bas", 0, 0, "OSM"]],
          "trace": [list(rep.geo(0.0, -1500.0)), list(rep.geo(0.0, -1475.0)), list(rep.geo(0.0, 500.0))]}]
    r, _ = _calcul([], classiques=c)
    assert abs(r["traces"][0][2][1] + 1460.0) < 0.5
