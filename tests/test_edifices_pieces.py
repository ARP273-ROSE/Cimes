"""Le jeu ne dessine que les PIECES_MAX premières pièces d'un édifice, sans rien dire : au-delà, des murs manquent."""
import json
import re
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = (RACINE / "moteur_cimes" / "edifices_domaine.gd").read_text(encoding="utf-8")
PIECES_MAX = int(re.search(r"const PIECES_MAX: int = (\d+)", MOTEUR).group(1))


@pytest.mark.parametrize("fichier", sorted((RACINE / "outils" / "complements").glob("*.json")), ids=lambda f: f.stem)
def test_aucun_edifice_tronque(fichier):
    d = json.loads(fichier.read_text(encoding="utf-8"))
    edifices = d.get("edifices", []) if isinstance(d, dict) else []
    trop = {e.get("cle"): len(e.get("pieces", [])) for e in edifices if len(e.get("pieces", [])) > PIECES_MAX}
    assert not trop, "pièces au-delà de %d, jamais dessinées : %s" % (PIECES_MAX, trop)
