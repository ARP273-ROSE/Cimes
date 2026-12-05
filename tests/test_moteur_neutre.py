"""Le moteur 3D ne nomme aucune remontée d'une station : ce qui est propre à un lieu vit dans ses
données (`moteur/data/station/`, portées par le paquet signé), pas dans le code."""
import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SCRIPTS = RACINE / "moteur" / "scripts"
# « funival » est aussi le nom d'un TYPE d'appareil (funiculaire à deux rames), employé comme tel.
TYPES = {"funival"}


def test_aucune_cle_de_ligne_dans_le_code():
    cles = set(json.loads((RACINE / "moteur" / "data" / "station" / "fiches_info.json").read_text(encoding="utf-8"))) - TYPES
    assert len(cles) > 50
    motif = re.compile('"(' + "|".join(re.escape(c) for c in sorted(cles)) + ')"')
    trouves = []
    for script in sorted(SCRIPTS.glob("*.gd")):
        for numero, ligne in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            if motif.search(ligne.split("#")[0]):
                trouves.append(f"{script.name}:{numero}: {ligne.strip()[:100]}")
    assert not trouves, "clé de ligne d'une station écrite dans le moteur :\n" + "\n".join(trouves)
