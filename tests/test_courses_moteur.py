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


def test_axe_porte_par_la_station(tmp_path):
    """Une course peut porter son axe ; un axe faux écarte la course, pas les autres."""
    def course(nom, axe):
        return {"nom": nom, "disc": "DH", "z0": 3700, "z1": 2800, "pistes": ["P"], "jour": -1, "resultats": "a", "axe": axe}
    (tmp_path / "courses.json").write_text(json.dumps({
        "courses": [course("Bon axe", [0, 0, 100.5, -200, 300, -900]), course("Impair", [0, 0, 1]),
                    course("Texte", [0, "a", 1, 2]), course("Trop court", [0, 0]), course("Pas une liste", "axe")],
        "resultats": {}}), encoding="utf-8")
    courses = essai(tmp_path)
    assert [(c["nom"], c["axe"]) for c in courses] == [("Bon axe", 3)]


def test_outil_pose_les_courses(tmp_path):
    """outils/courses_fis.py : axe par tronçons, entraînements refusés sauf demande."""
    import subprocess as sp
    import sys
    releve = tmp_path / "releve"
    (releve / "moteur").mkdir(parents=True)
    (releve / "moteur" / "pistes.json").write_text(json.dumps([
        ["Haut", 2, [0, 0, 0, -100]], ["", 1, [50, -300, 0, -100]], ["Haut", 2, [900, 900, 950, 950]]]), encoding="utf-8")
    pages = tmp_path / "pages"
    pages.mkdir()
    complement = tmp_path / "c.json"
    complement.write_text(json.dumps({"courses": [{"cle": "a", "nom": "Essai", "disc": "DH", "z0": 2000, "z1": 1500, "pistes": ["Haut"],
                                                   "troncons": [["Haut", [0, 0]], ["", [0, -100]]], "courses_fis": []}]}), encoding="utf-8")
    sp.run([sys.executable, str(RACINE / "outils" / "courses_fis.py"), "poser", str(pages), str(complement), str(releve)], check=True,
           capture_output=True)
    pose = json.loads((releve / "moteur" / "courses.json").read_text(encoding="utf-8"))
    assert pose["courses"][0]["axe"] == [0, 0, 0, -100, 50, -300] and pose["resultats"] == {"a": []}
    assert [c["axe"] for c in essai(releve / "moteur")] == [3]
