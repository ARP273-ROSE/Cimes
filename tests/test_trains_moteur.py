"""Les trains dans le moteur 3D : annexe contrôlée ligne par ligne, horaire tenu, croisements sur évitement."""
import json
import math
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
pytestmark = pytest.mark.skipif(not GODOT or not (MOTEUR / ".godot").is_dir() or not (MOTEUR / "cimes" / "essai_trains.gd").is_file(),
                                reason="Godot, l'import du moteur ou l'essai des trains absents")


def essai(tmp_path, trains) -> list:
    annexe = tmp_path / "trains.json"
    annexe.write_text(json.dumps({"trains": trains}) if not isinstance(trains, str) else trains, encoding="utf-8")
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/essai_trains.gd", "--", f"--trains={annexe}"],
                          capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_ESSAI_TRAINS ")]
    assert lignes, fait.stdout[-2000:] + fait.stderr[-2000:]
    return json.loads(lignes[-1][len("CIMES_ESSAI_TRAINS "):])


def voie(longueur: float, pente: float = 0.15) -> list:
    """Voie en S de `longueur` m (points tous les 20 m) qui monte à `pente`."""
    return [[round(300.0 * math.sin(d / 900.0), 2), round(-d, 2), round(1600.0 + pente * d, 2)] for d in range(0, int(longueur) + 1, 20)]


def test_ligne_a_cremaillere(tmp_path):
    bilan = essai(tmp_path, [{
        "cle": "crem_essai", "nom": "Train d'essai", "cremaillere": "abt", "ecartement": 1000, "trace": voie(9000.0),
        "arrets": [{"nom": "Bas", "d": 0.0}, {"nom": "Milieu", "d": 3100.0}, {"nom": "Alpage", "d": 6400.0}],
        "tunnels": [[1500.0, 1800.0]], "ponts": [[4000.0, 4080.0]]}])
    assert len(bilan) == 1
    b = bilan[0]
    assert b["cle"] == "crem_essai" and b["cremaillere"] is True
    assert 9200.0 < b["longueur"] < 9300.0            # (la voie en S : plus longue que sa projection)
    assert b["arrets"] == 4                             # (les trois du relevé, et le bout du haut, qui n'en avait pas)
    assert b["rames"] >= 3 and b["evitements"] >= 2 and b["voitures"] == 2 * b["rames"]
    assert b["hors"] is False and b["conflit"] == "" and 7.0 < b["v_max"] <= 7.6
    assert b["maillages"] >= 45                         # (un morceau de voie par 200 m, les évitements, les piles)


def test_lignes_mal_formees_ecartees(tmp_path):
    bonne = {"cle": "train_bon", "nom": "Bon", "cremaillere": "", "ecartement": 1435, "trace": voie(2000.0, 0.02), "arrets": []}
    mauvaises = [
        {**bonne, "cle": "../sortie"},                                      # clé hors de l'alphabet
        {**bonne, "cle": "court", "trace": voie(100.0)},                     # trop courte pour une ligne
        {**bonne, "cle": "loin", "trace": [[0, 0, 1e9], [0, -500, 1e9], [0, -1000, 1e9]]},      # altitude hors bornes
        {**bonne, "cle": "texte", "trace": [["a", 0, 0], [0, -500, 0]]},
        {**bonne, "cle": "tunnel_faux", "tunnels": [[0, "x"]]},
        {**bonne, "cle": "train_bon"},                                       # clé en double
        "pas une ligne",
    ]
    bilan = essai(tmp_path, [bonne] + mauvaises)
    assert [b["cle"] for b in bilan] == ["train_bon"]
    b = bilan[0]
    assert b["cremaillere"] is False and b["arrets"] == 2 and b["rames"] == 1 and b["evitements"] == 0
    assert b["conflit"] == "" and 13.0 < b["v_max"] <= 14.1
    assert essai(tmp_path, "pas du json") == []
    assert essai(tmp_path, {"trains": "non"}) == []
