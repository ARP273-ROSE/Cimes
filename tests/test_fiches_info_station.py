"""Fiches du poste de conduite d'une station relevée (outils/fiches_info_station.py)."""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "outils"))
import fiches_info_station  # noqa: E402


def _ligne(**plus):
    d = {"cle": "tsd6_essai", "nom": "Essai", "famille": "telesiege_debrayable", "type": "télésiège débrayable 6 places",
         "constructeur": "Constructeur", "annee": 2018, "quartier": "Village", "vitesse": 6.0, "places": 6, "debit": 2800.0,
         "diametre_cable": 46.0, "altitude_aval": 1800.0, "profil": [[0.0, 0.0], [300.0, 400.0]],
         "pylones": [{"d": 100.0}, {"d": 200.0}], "estime": ["voie"], "motrice": "amont"}
    d.update(plus)
    return d


def test_valeurs_du_releve():
    f = fiches_info_station.fiche_de(_ligne())
    assert f["longueur"] == 500 and f["denivele"] == 400 and f["z_aval"] == 1800 and f["z_amont"] == 2200
    assert f["constructeur"] == "Constructeur" and f["annee"] == 2018 and f["debit"] == 2800 and f["vitesse"] == 6.0
    assert f["capacite"] == 6 and f["pylones"] == 2 and f["cable"] == "46 mm" and f["motrice"] == "amont"


def test_valeur_estimee_ou_absente_non_ecrite():
    f = fiches_info_station.fiche_de(_ligne(constructeur="", annee=0, debit=0.0, type="téléski", places=1,
                                            estime=["vitesse", "diametre_cable", "places"]))
    for champ in ("constructeur", "annee", "debit", "vitesse", "cable", "capacite"):
        assert champ not in f


def test_fichier_de_la_station(tmp_path):
    (tmp_path / "tsd6_essai.json").write_text(json.dumps(_ligne()), encoding="utf-8")
    (tmp_path / "train_essai.json").write_text(json.dumps(_ligne(cle="train_essai", famille="train")), encoding="utf-8")
    (tmp_path / "station.json").write_text("{}", encoding="utf-8")
    assert fiches_info_station.ecrire(tmp_path)["fiches"] == 1
    assert list(json.loads((tmp_path / "moteur" / "fiches_info.json").read_text(encoding="utf-8"))) == ["tsd6_essai"]
