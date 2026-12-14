"""Requêtes du jeu vers un serveur (météo, collecte des relevés) : la réponse gardée en mémoire est bornée.

Sans borne, un serveur détourné ou en panne qui rend sans fin remplit la mémoire du jeu.
"""
import re
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "moteur" / "scripts"


def _apres_creation(texte: str, variable: str, lignes: int = 8) -> str:
    k = texte.index(f"{variable} = HTTPRequest.new()")
    return "\n".join(texte[k:].splitlines()[:lignes])


def test_meteo_reponse_bornee():
    texte = (SCRIPTS / "meteo.gd").read_text(encoding="utf-8")
    suite = _apres_creation(texte, "_http")
    assert "_http.body_size_limit = REPONSE_MAX" in suite and "_http.max_redirects" in suite
    borne = int(re.search(r"const REPONSE_MAX: int = (\d+)", texte).group(1))
    assert 1024 <= borne <= 1 << 20
    # (une réponse dont « current » n'est pas une table est écartée avant d'être lue champ par champ)
    assert '.get("current") is Dictionary' in texte


def test_collecte_reponse_bornee():
    texte = (SCRIPTS / "perf_manager.gd").read_text(encoding="utf-8")
    assert "req.body_size_limit = " in _apres_creation(texte, "var req: HTTPRequest")
