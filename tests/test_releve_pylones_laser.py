"""outils/releve_pylones_laser.py : nuages fabriqués, jugement, écriture dans un complément (aucun accès au réseau)"""
import json
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "outils"))
import releve_pylones_laser as rl  # noqa: E402

L, PYLONES = 728.0, [40.0, 150.0, 290.0, 460.0, 640.0]


def nuage(tetes=PYLONES, voie=4.6, decale=1.0, sieges=True, arbre=None):
    """sol en pente, câble en chaînette entre les têtes à 10 m, sièges de 2 m, têtes en travers classées « sursol » (64)"""
    g = np.random.default_rng(3)
    sol = lambda s: 1800.0 + 0.2 * s
    s = g.uniform(-20, L + 20, 40000)
    p = [np.c_[s, g.uniform(-12, 12, s.size), sol(s) + g.normal(0, .05, s.size), np.full(s.size, 2.0)]]
    X = [0.0, *tetes, L]
    cable = lambda x: next(sol(x) + 10 - (x - a) * (b - x) / 2 * 8e-4 for a, b in zip(X, X[1:]) if a <= x <= b)
    if sieges:
        for x in np.arange(12.0, L - 12, 14.0):
            for c in (-1, 1):
                n = 25
                p.append(np.c_[x + g.normal(0, .2, n), c * voie / 2 + g.uniform(-1, 1, n), cable(x) - 2.7 + g.uniform(0, .8, n), np.full(n, 64.0)])
                p.append(np.c_[x + g.normal(0, .05, 8), c * voie / 2 + g.normal(0, .05, 8), cable(x) - np.linspace(0, 2.6, 8), np.full(8, 64.0)])
    for d in tetes:
        k = 5.0 if d == arbre else 64.0
        b = voie / 2 + rl.DEBORD
        p.append(np.c_[d + g.normal(0, .25, 120), g.uniform(-b, b, 120), sol(d) + 10 + g.normal(0, .15, 120), np.full(120, k)])
        for c in (-1, 1):
            p.append(np.c_[d + g.uniform(-2, 2, 40), c * voie / 2 + g.normal(0, .1, 40), sol(d) + 10 + g.normal(0, .1, 40), np.full(40, k)])
    p = np.vstack(p)
    p[:, 1] += decale
    return p


def ligne(n=5, **k):
    return dict({"cle": "tsf4_essai", "nom": "Essai", "famille": "telesiege_fixe", "places": 4, "annee": 2000, "espacement": 14.0, "diametre_cable": 40.0,
                 "profil": [[0.0, 0.0], [L, 145.0]], "estime": [], "pylones": [{"d": d, "montee": [[8, "S"]], "descente": [[6, "S"]]} for d in PYLONES[:n]]}, **k)


@pytest.mark.parametrize("sieges", [True, False])
def test_pylones_hauteurs_et_voie(sieges):
    r = rl.lire_nuage(nuage(sieges=sieges), L)
    assert len(r["pylones"]) == 5 and all(abs(x["d"] - d) < 1 and abs(x["h"] - 10) < 0.5 for x, d in zip(r["pylones"], PYLONES))
    assert abs(r["voie"] - 4.6) < 0.25 and all(abs(a - 1.0) < 0.3 for a in r["axe"])


def test_tete_classee_en_arbre():
    r = rl.lire_nuage(nuage(arbre=290.0), L)
    x = next(x for x in r["pylones"] if abs(x["d"] - 290) < 1)
    assert abs(x["h"] - 10) < 0.6 and x["confiance"] <= 0.7


def test_jugement():
    r = rl.lire_nuage(nuage(), L)
    assert rl.juger(r, ligne(), ["2022-08"], None)[0] >= 0.9
    assert rl.juger(r, ligne(annee=2023), ["2022-08"], None)[0] == 0.0           # appareil plus récent que le vol
    assert rl.juger(r, ligne(), ["2022-08"], 9)[0] < rl.juger(r, ligne(), ["2022-08"], 5)[0]
    trou = {**r, "pylones": [x for x in r["pylones"] if abs(x["d"] - 290) > 1]}
    assert rl.juger(trou, ligne(), ["2022-08"], None)[0] < rl.juger(r, ligne(), ["2022-08"], None)[0]


def test_arbitrage():
    x = lambda d, h=9.0, c=1.0: {"d": d, "h": h, "confiance": c, "note": 50}
    trop = [x(12.0, 4.5), x(60.0), x(200.0), x(300.0, 5.0, 0.7), x(400.0)]
    assert [q["d"] for q in rl.arbitrer(trop, 3, 500.0, [60.0, 200.0, 400.0])] == [60.0, 200.0, 400.0]
    q = rl.arbitrer([x(60.0), x(400.0)], 3, 500.0, [60.0, 200.0, 400.0])
    assert [(y["d"], y["h"]) for y in q] == [(60.0, 9.0), (200.0, None), (400.0, 9.0)]


def test_proposition():
    r = rl.lire_nuage(nuage(), L)
    lg, ca, detail = rl.proposer(r, ligne(), ["2022-08"], "essai", 1.0)
    assert len(lg["pylones_carte"]) == len(lg["hauteurs_pylones"]) == 5 and abs(lg["voie"] - 4.6) < 0.25 and "balanciers" not in lg
    assert ca["pylones_bas"] is True and "ESTIMÉ" in detail["masse_vehicule"]["source"]
    assert all("incertitude_m" in q and 0 < q["confiance"] <= 1 for q in detail["pylones"])
    fiche = ligne()
    fiche["pylones"][1]["montee"] = [[12, "C"]]
    assert rl.proposer(r, fiche, ["2022-08"], "essai", 1.0)[0]["balanciers"][1][0] == [[12, "C"]]


def test_poser_garde_le_reste():
    s = '{\n "lignes": {\n  "a": {"voie": 6.0, "sens": "droite"},\n  "b": {"x": 1}\n },\n "sources": "s {\\"piège\\": 1}"\n}\n'
    n = rl.poser(rl.poser(rl.poser(s, "lignes", "a", {"voie": 4.5}), "lignes", "c", {"voie": 3}), "cables", "a", {"pylones_bas": True})
    d = json.loads(n)
    assert d["lignes"] == {"a": {"voie": 4.5, "sens": "droite"}, "b": {"x": 1}, "c": {"voie": 3}} and d["cables"]["a"] == {"pylones_bas": True}
    assert '"b": {"x": 1}' in n and d["sources"] == json.loads(s)["sources"]
    assert rl.poser(n, "lignes", "c", {"voie": 3}) == n


def test_groupe_et_garde():
    l = ligne()
    sol = (np.array([0.0, L]), np.array([0.0, 145.0]))
    pyl = [{"d": 100.0, "h": 10.0}, {"d": 108.0, "h": 11.0}, {"d": 300.0, "h": 9.0}]
    l["profil"] = [[0.0, 0.0], [100.0, 100 * 145 / L], [108.0, 108 * 145 / L - 3.0], [L, 145.0]]     # relief du jeu : 3 m trop bas au second
    rl.accorder_groupes(pyl, l, sol)
    assert [q["h"] for q in pyl] == [8.5, 12.5, 9.0] and pyl[1]["h_laser"] == 11.0 and "h_laser" not in pyl[2]
    doux = [{"d": 100.0, "h": 10.0}, {"d": 108.0, "h": 10.2}]
    rl.accorder_groupes(doux, ligne(), sol)
    assert doux[1] == {"d": 108.0, "h": 10.2}              # l'angle tient : la mesure reste
    prop = {"lignes": {"a": {"pylones_carte": [50.0, 200.0, 300.0], "hauteurs_pylones": [9.0, 8.0, 10.0]}},
            "detail": {"a": {"pylones": [{"h": 9.0}, {"h": 8.0, "relief": -6.0}, {"h": 10.0, "relief": 1.0}]}}}
    n = prop["detail"]["a"]["pylones"]
    c = rl.ceder(prop, "  ! STRICT a : il manque 1.00 m de garde chargée et balancée à d=250\n")
    assert c == {"a": [[200.0, 8.0, 10.2]]} and n[1]["h_laser"] == 8.0 and n[1]["h"] == 10.2
    assert rl.ceder(prop, "  ! STRICT a : il manque 9.00 m de garde chargée et balancée à d=250\n") == {}
    assert rl.ceder(prop, "GORGE ECHEC a BatterieAmont montée : 16 galets") == {"a": [[300.0, 10.0, None]]}
    prop["lignes"]["a"]["hauteurs_pylones"][-1] = 10.0
    assert rl.ceder(prop, "LIGNE a (x)\n  P1  d= 9 h= 5.0 4S/4S dev +2.0°/+2.0° (0.50°/galet)\n"
                    "  P3  d= 300 h= 10.0 24S/24S dev +67.4°/+67.3° (2.81°/galet) !") == {"a": [[300.0, 10.0, None]]}


def test_bas_ne_change_que_ce_qui_manque(tmp_path):
    import types
    (tmp_path / "tsf4_a.json").write_text(json.dumps({"cle": "tsf4_a", "famille": "telesiege_fixe", "places": 4, "estime": ["voie"]}))
    c, n = tmp_path / "c.json", tmp_path / "n.json"
    c.write_text('{"sources": "x", "cables": {"tsf4_a": {"masse_vehicule": 200}}}')
    rl.bas(types.SimpleNamespace(releve=tmp_path, complement=c, sortie=n, lignes="tsf4_a"))
    d = json.loads(n.read_text())
    assert d["cables"]["tsf4_a"] == {"masse_vehicule": 200, "pylones_bas": True} and d["lignes"]["tsf4_a"] == {"voie": 4.6}
    assert "ESTIMÉ" in d["sources"]


def test_ceder_galets_de_fiche():
    b = [[[4, "S"]], [[4, "S"]]]
    prop = {"lignes": {"a": {"pylones_carte": [50.0], "hauteurs_pylones": [8.0], "balanciers": [b]}}, "detail": {"a": {"pylones": [{"h": 8.0}]}}}
    rl.ceder(prop, "LIGNE a (x)\n  P1  d=    50 h= 16.5 4S/4S dev +2.0°/+2.0° (0.50°/galet)")
    assert prop["lignes"]["a"]["balanciers"] == [[[[8, "S"]], [[6, "S"]]]]
