"""Funiculaire à l'air libre : le tracé en plan de la carte passe du relevé aux réglages de la ligne (clé « cables »)."""
import json
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
import completer_station  # noqa: E402


def releve(tmp_path, axe) -> Path:
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    fiche = {"cle": "funi_essai", "altitude_aval": 800.0, "aval": [45.0, 6.0], "amont": [44.991, 6.01],
             "profil": [[0.0, 0.0], [600.0, 150.0], [1200.0, 330.0]]}
    if axe:
        fiche["axe"] = axe
    (r / "funi_essai.json").write_text(json.dumps(fiche), encoding="utf-8")
    return r


def test_trace_du_funiculaire_tire_de_la_carte(tmp_path):
    r = releve(tmp_path, [[45.0, 6.0], [44.996, 6.003], [44.991, 6.01]])
    # (livrees.json n'est écrit qu'avec une livrée, un cardan ou un siège : une livrée ici)
    regl = {"cabines": {"funi_essai": "#cc1a1f"},
            "cables": {"funi_essai": {"vehicule": "cabine_funi", "air_libre": True, "evitement": [500, 700]}}}
    completer_station.completer(r, regl)
    c = json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]["funi_essai"]
    # mètres vers l'est et vers le sud depuis la gare aval
    assert c["trace"][0] == [0.0, 0.0]
    assert c["trace"][1][0] == pytest.approx(0.003 * 111320.0 * 0.70711, abs=0.5)
    assert c["trace"][1][1] == pytest.approx(0.004 * 111320.0, abs=0.5)
    assert c["trace"][2][1] == pytest.approx(0.009 * 111320.0, abs=0.5)
    assert c["evitement"] == [500, 700]
    # le complément n'est pas modifié, et un tracé donné à la main est gardé tel quel
    assert "trace" not in regl["cables"]["funi_essai"]
    regl["cables"]["funi_essai"]["trace"] = [[0.0, 0.0], [10.0, 20.0]]
    completer_station.completer(r, regl)
    c = json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]["funi_essai"]
    assert c["trace"] == [[0.0, 0.0], [10.0, 20.0]]


def test_funiculaire_a_l_air_libre_sans_trace_refuse(tmp_path):
    r = releve(tmp_path, None)
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"cabines": {"funi_essai": "#cc1a1f"},
                                        "cables": {"funi_essai": {"vehicule": "cabine_funi", "air_libre": True}}})
