"""Aucune adresse de serveur dans le code du moteur : elles viennent d'un fichier de réglages, et seules les
liaisons chiffrées sont admises."""
import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
# services publics de météo, sans compte ni clé : seules adresses admises dans le code (modèle ; mesures de MétéoSuisse, accord
# de l'utilisateur du 02/01/2027)
ADMISES = {"api.open-meteo.com", "data.geo.admin.ch"}


def test_aucune_adresse_de_serveur_dans_le_code():
    fautes = []
    for script in sorted((MOTEUR / "scripts").glob("*.gd")):
        for n, ligne in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            code = ligne.split("#", 1)[0]
            for hote in re.findall(r"(?:https?|wss?)://([A-Za-z0-9.-]+\.[A-Za-z]{2,})", code):
                if hote not in ADMISES and not hote.startswith("exemple."):
                    fautes.append(f"{script.name}:{n} {hote}")
    assert not fautes, fautes


def banc(*options: str) -> dict:
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/banc_serveurs.gd", "--", *options],
                          capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_SERVEURS ")]
    assert fait.returncode == 0 and lignes, fait.stdout[-800:] + fait.stderr[-400:]
    return json.loads(lignes[-1][len("CIMES_SERVEURS "):])


@pytest.mark.skipif(not GODOT or not (MOTEUR / ".godot").is_dir(), reason="Godot ou l'import du moteur absents")
def test_adresses_lues_dans_le_fichier_et_triees(tmp_path):
    sans = banc(f"--serveurs={tmp_path / 'absent.cfg'}")
    assert sans["fautes"] == [] and sans["relais"] == "" and sans["collecte"] == ""
    reglages = tmp_path / "serveurs.cfg"
    reglages.write_text('[serveurs]\nrelais="wss://exemple.org/reseau"\ncollecte="http://exemple.org/en-clair"\n', encoding="utf-8")
    avec = banc(f"--serveurs={reglages}")
    assert avec["relais"] == "wss://exemple.org/reseau" and avec["collecte"] == "" and avec["source"] == "serveurs.cfg"
    reglages.write_text("ceci n'est pas un fichier de réglages [[[", encoding="utf-8")
    assert banc(f"--serveurs={reglages}")["relais"] == ""
