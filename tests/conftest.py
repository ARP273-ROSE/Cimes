"""Réglages communs des tests : données dans un dossier jetable, interface hors écran."""
import os
import shutil
import sys
import tempfile
from pathlib import Path

import pytest

os.environ.setdefault("CIMES_DONNEES", tempfile.mkdtemp(prefix="cimes-essais-"))
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE))

DEMO = RACINE / "stations" / "demo.cimes"


def outil() -> Path | None:
    from cimes_lanceur import coeur
    return coeur.trouver_outil()


@pytest.fixture
def besoin_outil():
    """Saute le test si le cœur n'est pas compilé (outils/construire_moteur.sh)."""
    if outil() is None:
        pytest.skip("outil cimes non compilé")
    return outil()


@pytest.fixture
def demo(tmp_path) -> Path:
    """Copie de la station de démonstration signée, modifiable sans risque."""
    copie = tmp_path / "demo.cimes"
    shutil.copyfile(DEMO, copie)
    return copie
