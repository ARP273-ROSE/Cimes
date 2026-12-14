"""Outils de relevé : toute réponse d'un service est lue avec une borne de taille, en https.

Un service qui rend sans fin (ou une adresse détournée) ne doit pas remplir la mémoire de la machine de relevé.
"""
import re
from pathlib import Path

OUTILS = Path(__file__).resolve().parents[1] / "outils"


def test_reponses_bornees():
    vus = 0
    for p in sorted(OUTILS.glob("*.py")):
        lignes = p.read_text(encoding="utf-8").splitlines()
        for k, ligne in enumerate(lignes):
            if "urlopen(" not in ligne or ligne.lstrip().startswith("#"):
                continue
            vus += 1
            assert ".read()" not in ligne and "json.load(" not in ligne, f"{p.name}:{k + 1} : réponse lue sans borne"
            assert ligne.lstrip().startswith("with "), f"{p.name}:{k + 1} : réponse jamais refermée"
            suite = " ".join(lignes[k + 1:k + 3])
            assert re.search(r"\.read\([^)]+\)", suite), f"{p.name}:{k + 1} : réponse lue sans borne"
    assert vus >= 4


def test_https_exige_avant_chaque_lecture():
    for nom in ("pack_hd_station.py", "releve_station.py", "releve_trains.py"):
        texte = (OUTILS / nom).read_text(encoding="utf-8")
        assert texte.count("startswith('https://')") + texte.count('startswith("https://")') >= 1, nom
        assert "http://" not in texte, nom
