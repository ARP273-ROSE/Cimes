"""Livrées des cabines : complément écrit à la main → annexe du paquet → teinte de la ligne, contrôlée à chaque pas."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
sys.path.insert(0, str(RACINE / "outils"))
import completer_station  # noqa: E402


def releve(tmp_path) -> Path:
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    (r / "station.json").write_text("{}", encoding="utf-8")
    (r / "tph_essai.json").write_text(json.dumps({"cle": "tph_essai"}), encoding="utf-8")
    return r


def test_complement_pose_l_annexe(tmp_path):
    r = releve(tmp_path)
    bilan = completer_station.completer(r, {"cabines": {"tph_essai": "#cc1a1f#ededf0"}})
    assert bilan["cabines"] == 1
    assert json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8")) == {"cabines": {"tph_essai": "#cc1a1f#ededf0"}}
    completer_station.completer(r, {})
    assert not (r / "moteur" / "livrees.json").exists()


def test_livree_d_une_ligne_inconnue_refusee(tmp_path):
    with pytest.raises(SystemExit):
        completer_station.completer(releve(tmp_path), {"cabines": {"tph_absent": "#cc1a1f"}})


@pytest.mark.skipif(not GODOT or not (MOTEUR / ".godot").is_dir() or not (MOTEUR / "cimes" / "essai_livrees.gd").is_file(),
                    reason="Godot, l'import du moteur ou l'essai des livrées absents")
def test_moteur_controle_les_livrees(tmp_path):
    annexe = tmp_path / "livrees.json"
    annexe.write_text(json.dumps({"cabines": {
        "trois": "#CC1A1F#ededf0#404247", "une": "#101112", "sans_diese": "cc1a1f", "court": "#abc", "quatre": "#111111#222222#333333#444444", "cinq": "#111111#222222#333333#444444#555555",
        "lettres": "#gggggg", "nombre": 12, "injection": "#cc1a1f|noire",
        "ronde": "#d9dbde#2b2d31/ronde", "trapeze": "#1b1c20#c8181c/trapeze", "bas": "#26272b#b8161a#26272b/bas", "lames": "#8f979b/lames", "rivetee": "#f2b705/rivetee", "courte": "#8f1420/courte", "forme_inconnue": "#d9dbde/carree", "ronde_seule": "/ronde"}}), encoding="utf-8")
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/essai_livrees.gd", "--", f"--annexe={annexe}"],
                          capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_ESSAI_LIVREES ")]
    assert lignes, fait.stdout[-2000:] + fait.stderr[-2000:]
    lu = json.loads(lignes[-1][len("CIMES_ESSAI_LIVREES "):])
    assert set(lu) == {"trois", "une", "ronde", "quatre", "trapeze", "bas", "lames", "rivetee", "courte"}
    assert (lu["ronde"]["teinte"], lu["ronde"]["caisse"], lu["ronde"]["lisere"], lu["ronde"]["toit"]) == ("#d9dbde#2b2d31/ronde", "d9dbde", "2b2d31", "")
    assert (lu["trois"]["caisse"], lu["trois"]["lisere"], lu["trois"]["toit"], lu["trois"]["vitre"]) == ("cc1a1f", "ededf0", "404247", "")
    assert (lu["une"]["caisse"], lu["une"]["lisere"], lu["une"]["toit"]) == ("101112", "", "")
    # caisse ronde : le véhicule fabriqué et sa copie tirée du modèle (second tronçon d'une même livrée) tournent tous deux
    rondes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_ESSAI_RONDE ")]
    assert rondes and json.loads(rondes[-1][len("CIMES_ESSAI_RONDE "):]) == [1.0, 1.0], fait.stdout[-2000:]
