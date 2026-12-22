"""Télésiège qui passe une crête : deux lignes relevées, une seule posée, tracé gardé, rejouable."""
import json
import sys
from pathlib import Path

import pytest

pytest.importorskip("numpy")      # (absent de la fabrication en ligne)

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))
import cretes_remontees as C  # noqa: E402

R = {"autre": "tsf_b", "gare_alpha": "aval", "bord_sommet": 15.0, "sens_droite": False, "vitesse": 2.3, "debit": 1350, "source": "fiche"}


def _ligne(cle, aval, amont, longueur, haut, alt, pylones):
    return {"cle": cle, "nom": "Essai", "famille": "telesiege_fixe", "places": 3, "aval": aval, "amont": amont, "altitude_aval": alt,
            "profil": [[0.0, 0.0], [longueur, haut]], "pylones": [{"d": d, "montee": [[8, "S"]], "descente": [[6, "S"]]} for d in pylones],
            "source": "carte", "estime": ["vitesse"], "axe": [aval, amont], "sens_droite": True, "vitesse": 2.3, "debit": 1350}


def test_fusion_rejouable(tmp_path):
    r = tmp_path / "essai"
    (r / "moteur").mkdir(parents=True)
    a = _ligne("tsf_a", [46.0, 6.0], [46.003, 6.0], 333.0, 100.0, 2000.0, [100.0, 250.0])
    b = _ligne("tsf_b", [46.007, 6.0], [46.003, 6.0], 444.0, 120.0, 1980.0, [50.0, 430.0])
    for d in (a, b):
        (r / f"{d['cle']}.json").write_text(json.dumps(d), encoding="utf-8")
    (r / "moteur" / "gares.json").write_text(json.dumps({"reculs_amont": {"tsf_a": 11.0, "tsf_b": 11.0, "tk": 2.0}}), encoding="utf-8")
    table = tmp_path / "t.json"
    table.write_text(json.dumps({"essai": {"tsf_a": R}}), encoding="utf-8")
    assert C.poser(r, table) == 1
    un = (r / "tsf_a.json").read_text(encoding="utf-8")
    d = json.loads(un)
    assert d["profil"] == [[0.0, 0.0], [333.0, 100.0], [777.0, -20.0]]
    # (pylône ajouté au bord sud ; celui du bord nord, relevé à 14 m, gardé)
    assert [p["d"] for p in d["pylones"]] == [100.0, 250.0, 318.0, 347.0, 727.0]
    assert d["amont"] == b["aval"] and d["crete"] == 333.0 and d["sens_droite"] is False and d["axe"] == [a["aval"], a["amont"], b["aval"]]
    assert not (r / "tsf_b.json").exists()
    assert json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8")) == {"reculs_amont": {"tk": 2.0}}
    assert json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"] == {"tsf_a": {"crete": 333.0, "gare_alpha": "aval"}}
    assert C.poser(r, table) == 1 and (r / "tsf_a.json").read_text(encoding="utf-8") == un


def test_station_sans_crete(tmp_path):
    r = tmp_path / "ailleurs"
    r.mkdir()
    assert C.poser(r) == 0 and list(r.iterdir()) == []
