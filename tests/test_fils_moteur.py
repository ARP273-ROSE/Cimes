"""Fils de construction du moteur : ce que plusieurs fils écrivent à la fois reste sous verrou.

Une chaîne statique écrite par deux fils en même temps est libérée deux fois (plantage « double free » au chargement,
13/12/2026). Les lignes se construisent chacune sur un fil et fusionnent leurs maillages par MeshMerge : son nom de
fusion en cours et son premier accès au module de calcul ne s'écrivent que sous verrou.
"""
import re
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "moteur" / "scripts"


def _fonctions(texte: str) -> dict:
    """{nom de fonction: corps} d'un script."""
    morceaux = re.split(r"(?m)^(?:static )?func (\w+)\(", texte)
    return {morceaux[k]: morceaux[k + 1] for k in range(1, len(morceaux) - 1, 2)}


def test_nom_de_fusion_ecrit_sous_verrou():
    texte = (SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8")
    for nom, corps in _fonctions(texte).items():
        ecrit = re.search(r"(?m)^\s*_ctx\s*=", corps)
        lit = re.search(r"\b_ctx\b", corps)
        if nom in ("_noter_ctx", "_lire_ctx"):
            assert lit and corps.index("verrou.lock()") < lit.start() < corps.index("verrou.unlock()")
        else:
            assert not ecrit and not lit, f"{nom} touche _ctx sans verrou"


def test_module_de_calcul_cherche_sous_verrou():
    corps = _fonctions((SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8"))["_outils_cpp"]
    pose = corps.index("_outils = ClassDB.instantiate")
    assert corps.index("verrou.lock()") < pose < corps.index("_outils_cherche = true") < corps.index("verrou.unlock()")
