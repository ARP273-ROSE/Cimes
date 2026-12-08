"""Courses de compétition dans le moteur : chaque station porte les siennes, contrôlées à la lecture."""
import json
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
pytestmark = pytest.mark.skipif(not GODOT or not (MOTEUR / ".godot").is_dir() or not (MOTEUR / "cimes" / "essai_courses.gd").is_file(),
                                reason="Godot, l'import du moteur ou l'essai des courses absents")
PARTANTS = [[1, "PREMIER Dossard", "FRA", 61.5], [2, "ABANDON Sur La Piste", "SUI", -1.0]]


def essai(dossier=None) -> list:
    commande = [GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/essai_courses.gd", "--"]
    if dossier is not None:
        commande.append(f"--dossier={dossier}")
    fait = subprocess.run(commande, capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_ESSAI_COURSES ")]
    assert lignes, fait.stdout[-2000:] + fait.stderr[-2000:]
    return json.loads(lignes[-1][len("CIMES_ESSAI_COURSES "):])


def test_courses_du_dossier_du_moteur():
    """Sans station ouverte : les courses d'origine, avec leurs éditions réelles."""
    courses = essai()
    assert len(courses) == 4 and {c["disc"] for c in courses} == {"GS", "SL", "SG", "DH"}
    assert all(c["editions"] >= 1 and c["partants"] > 20 for c in courses)


def test_station_sans_courses(tmp_path):
    (tmp_path / "autre.bin").write_bytes(b"x")
    assert essai(tmp_path) == []


def test_station_avec_ses_courses(tmp_path):
    (tmp_path / "courses.json").write_text(json.dumps({
        "courses": [{"cle": "a", "nom": "Stade — géant", "disc": "GS", "z0": 2100, "z1": 1800, "pistes": ["Stade"], "jour": 0, "resultats": "a"},
                    {"cle": "b", "nom": "Stade — slalom", "disc": "SL", "z0": 1950, "z1": 1800, "pistes": ["Stade"], "jour": 1, "resultats": "b"}],
        "resultats": {"a": [["2024-01-10", 1, PARTANTS, 2110, 1805], ["2025-01-10", 2, PARTANTS, 0, 0]], "b": []}}), encoding="utf-8")
    courses = essai(tmp_path)
    assert [c["nom"] for c in courses] == ["Stade — géant", "Stade — slalom"]
    assert courses[0]["editions"] == 2 and courses[0]["partants"] == 2
    assert (courses[0]["z0"], courses[0]["z1"]) == (2110, 1805)            # altitudes de l'édition du jour
    assert courses[1]["editions"] == 0 and (courses[1]["z0"], courses[1]["z1"]) == (1950, 1800)


@pytest.mark.parametrize("contenu", [
    "pas du json", "[]", json.dumps({"courses": "x", "resultats": {}}),
    json.dumps({"courses": [{"nom": "Sans discipline", "z0": 2000, "z1": 1800, "pistes": ["P"]},
                            {"nom": "Discipline inconnue", "disc": "XX", "z0": 2000, "z1": 1800, "pistes": ["P"]},
                            {"nom": "À l'envers", "disc": "GS", "z0": 1800, "z1": 2000, "pistes": ["P"]},
                            {"nom": "Sans piste", "disc": "GS", "z0": 2000, "z1": 1800, "pistes": []},
                            {"nom": "Altitudes en texte", "disc": "GS", "z0": "haut", "z1": "bas", "pistes": ["P"]}],
                "resultats": {"GS": [["2024", 1, [["un", "x"]], 0, 0], "n'importe quoi"]}}),
])
def test_courses_fausses_ecartees(tmp_path, contenu):
    (tmp_path / "courses.json").write_text(contenu, encoding="utf-8")
    assert essai(tmp_path) == []
