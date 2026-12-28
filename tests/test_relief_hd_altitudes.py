"""Le jeu accepte les mêmes altitudes que la fabrication des décors haute définition.

Une vallée sous 500 m faisait refuser tout le relief d'une station, après son téléchargement."""

import re
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]


def _borne(source: str, nom: str) -> float:
    trouve = re.search(rf"const float {nom} = (-?[0-9.]+)f;", source)
    assert trouve, nom
    return float(trouve.group(1))


def test_memes_bornes_que_la_fabrication():
    cpp = (RACINE / "moteur_cpp/src/relief_hd.cpp").read_text(encoding="utf-8")
    fabrique = (RACINE / "outils/pack_hd_station.py").read_text(encoding="utf-8")
    couples = set(re.findall(r"< (-[0-9.]+)\) \| \(\w+ > ([0-9.]+)\)", fabrique))
    filtres = {(float(b), float(h)) for b, h in couples}
    # (la fabrication a aussi un premier tri plus large, repassé ensuite par celui-ci)
    assert (_borne(cpp, "ALTITUDE_MIN"), _borne(cpp, "ALTITUDE_MAX")) == (max(b for b, _ in filtres), min(h for _, h in filtres))


def test_controle_fait_avec_ces_bornes():
    cpp = (RACINE / "moteur_cpp/src/relief_hd.cpp").read_text(encoding="utf-8")
    assert "if (!(v > ALTITUDE_MIN && v < ALTITUDE_MAX))" in cpp
