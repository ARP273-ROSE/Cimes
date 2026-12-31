"""Places des dameuses garées : lecture des tables de pistes, chemin vers la piste, groupes de gares."""
import struct
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

np = pytest.importorskip("numpy")
pytest.importorskip("scipy")
pytest.importorskip("PIL")
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "outils"))
import placer_dameuses as P  # noqa: E402


def lieu(lignes, pistes=(), batis=(), pente=0.0, descentes=()):
    """Un lieu inventé : lignes {clé: (famille, aval, amont)} en m, sol plan incliné vers x."""
    l = object.__new__(P.Lieu)
    l.s = SimpleNamespace(lignes={k: {"famille": f, "nom": k, "aval": a, "amont": b, "voie": 4.0, "pylones": [(60.0, 8.0, 0)]} for k, (f, a, b) in lignes.items()},
                          sources={}, local=lambda x, z: (x, z))
    l.sol = lambda x, z: np.asarray(x) * pente
    l.pistes = [("p", 1, np.array(t, float)) for t in pistes]
    l.descentes = [np.array(t, float) for t in descentes]
    l.batis, l.routes, l.points, l.arbres, l.fin = list(batis), [], [], np.zeros((0, 2)), True
    l.traces = {k: [v["aval"], v["amont"]] for k, v in l.s.lignes.items()}
    return l


def test_variante_godot():
    chaine = struct.pack("<II", 4, 2) + b"ab\0\0"
    points = struct.pack("<II", 35, 2) + struct.pack("<4f", 1, 2, 3, 4)
    b = struct.pack("<II", 28, 3) + chaine + struct.pack("<Ii", 2, -7) + points
    assert P.variante(b) == (["ab", -7, [1, 2, 3, 4]], len(b))


def test_groupes_par_voisinage():
    l = lieu({"a": ("teleski", (0, 0), (0, -500)), "b": ("tsd", (120, 0), (120, -500)), "c": ("tsf", (240, 0), (240, -500)),
              "loin": ("tsf", (900, 0), (900, -500)), "tapis": ("tapis", (2000, 0), (2000, -80))})
    assert [sorted(g) for g in l.groupes()[0]] == [["a", "b", "c"], ["loin"]]


def test_descente_rejouee_evitee():
    """Une descente de skieur qui passe là où la dameuse se serait garée la fait garer ailleurs."""
    piste = [(-60.0, 200.0), (-60.0, -400.0)]
    ligne = {"a": ("tsf", (0.0, 0.0), (0.0, -500.0))}
    l = lieu(ligne, [piste])
    g, p = l.groupes()
    avant = l.placer(g[0], p)[0][0]
    trace = [(avant["x"], 200.0), (avant["x"], -400.0)]
    l = lieu(ligne, [piste], descentes=[trace])
    g, p = l.groupes()
    apres = l.placer(g[0], p)[0][0]
    assert abs(apres["x"] - avant["x"]) >= P.DEMI_PISTE + P.R - 1.0


def test_place_libre_et_nez_vers_la_piste():
    piste = [(-60.0, 200.0), (-60.0, -400.0)]
    maison = [(-40.0, -20.0), (-10.0, -20.0), (-10.0, 20.0), (-40.0, 20.0)]
    l = lieu({"a": ("tsf", (0.0, 0.0), (0.0, -500.0))}, [piste], [maison])
    g, p = l.groupes()
    places, raison = l.placer(g[0], p)
    assert len(places) == 1 and raison == ""
    q = places[0]
    assert q["sortie"] and abs(q["x"] + 60.0) >= P.DEMI_PISTE + P.R - 1.0
    dx, dz = max(-40.0 - q["x"], q["x"] + 10.0, 0.0), max(abs(q["z"]) - 20.0, 0.0)
    assert np.hypot(dx, dz) >= P.R - 1.0
    assert abs(q["x"]) >= 5.0                                      # hors de la ligne
    assert -np.sin(q["cap"]) * (-60.0 - q["x"]) > 0                 # nez vers la piste
    # places de rechange : assez loin les unes des autres pour qu'une dameuse déplacée ne touche pas la voisine
    rech = [(q["x"], q["z"])] + [tuple(e[:2]) for e in l.rechange]
    assert len(l.rechange) >= 4
    assert min(np.hypot(a[0] - b[0], a[1] - b[1]) for i, a in enumerate(rech) for b in rech[:i]) >= P.ECART_RECHANGE - 0.2
    assert all(abs(x + 60.0) >= P.DEMI_PISTE + P.R - 1.0 for x, _ in rech)


def test_pentu_ou_sans_piste_on_le_dit():
    ligne = {"a": ("tsf", (0.0, 0.0), (0.0, -500.0))}
    l = lieu(ligne, [[(-60.0, 200.0), (-60.0, -400.0)]], pente=0.4)
    g, p = l.groupes()
    assert l.placer(g[0], p) == ([], "trop pentu partout")
    l = lieu({"ville": ("telecabine", (0.0, 0.0), (0.0, -500.0))}, [])
    g, p = l.groupes()
    assert l.placer(g[0], p)[0] == []
