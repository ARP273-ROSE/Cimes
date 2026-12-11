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


def test_gares_decalees_et_palier(tmp_path):
    r = releve(tmp_path)
    regl = {"gares_decalees": {"reculs_amont": {"tph_essai": 14}},
            "paliers": [[[["tph_essai", False, 10.0, False]], 1200.0, 5.0, 12.0]]}
    bilan = completer_station.completer(r, regl)
    assert bilan["gares_decalees"] == 1 and bilan["paliers"] == 1
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["reculs_amont"] == {"tph_essai": 14.0} and g["paliers"][0][1] == 1200.0
    for mauvais in ({"gares_decalees": {"reculs_amont": {"tph_absent": 5}}},
                    {"gares_decalees": {"reculs_amont": {"tph_essai": 500}}},
                    {"gares_decalees": {"vers_le_ciel": {"tph_essai": 5}}},
                    {"paliers": [[[["tph_essai", "oui", 10.0, False]], 1200.0, 5.0, 12.0]]}):
        with pytest.raises(SystemExit):
            completer_station.completer(r, mauvais)
    completer_station.completer(r, {})
    assert not (r / "moteur" / "gares.json").exists()


def test_genre_publie_remplace_celui_de_la_carte(tmp_path):
    r = releve(tmp_path)
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    une.update({"famille": "telepherique", "places": 35, "voie": 6.0,
                "estime": ["voie", "tricâble débrayable (3S), relevé comme un téléphérique"]})
    (r / "tph_essai.json").write_text(json.dumps(une), encoding="utf-8")
    completer_station.completer(r, {"lignes": {"tph_essai": {"famille": "trois_s", "voie": 10.0, "vitesse": 7.0}}})
    lu = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    assert (lu["famille"], lu["voie"], lu["vitesse"], lu["type"]) == ("trois_s", 10.0, 7.0, "téléporté tricâble (3S) 35 places")
    assert lu["estime"] == []
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"lignes": {"tph_essai": {"famille": "fusee"}}})
