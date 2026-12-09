"""Compléments écrits à la main : gare relevée à son altitude vraie (clé « lignes »)."""
import json
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
import completer_station  # noqa: E402


def releve(tmp_path) -> Path:
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    (r / "tph_essai.json").write_text(json.dumps({"cle": "tph_essai", "altitude_aval": 1000.0,
                                                  "profil": [[0.0, 0.0], [100.0, 50.0], [200.0, 120.0], [300.0, 200.0]]}), encoding="utf-8")
    return r


def test_gare_amont_relevee_en_rampe_et_rejouable(tmp_path):
    r = releve(tmp_path)
    regl = {"lignes": {"tph_essai": {"altitude_amont": 1230.0, "sur": 100.0}}}
    assert completer_station.completer(r, regl)["lignes"] == 1
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))["profil"]
    assert une == [[0.0, 0.0], [100.0, 50.0], [200.0, 120.0], [300.0, 230.0]]
    completer_station.completer(r, regl)
    assert json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))["profil"] == une


def test_ligne_inconnue_refusee(tmp_path):
    with pytest.raises(SystemExit):
        completer_station.completer(releve(tmp_path), {"lignes": {"tph_absent": {"altitude_amont": 1.0}}})
