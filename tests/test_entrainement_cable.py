"""Câble élastique : la copie GDScript (EntrainementCable) donne le même écart que la brique du cœur
(CimesEntrainement), et tous les appareils à câble s'en servent, module présent ou non."""
import re
import shutil
import subprocess
from pathlib import Path

import pytest

MOTEUR = Path(__file__).resolve().parent.parent / "moteur"
SCRIPTS = MOTEUR / "scripts"


def test_banc_entrainement_module_et_gdscript():
    godot = shutil.which("godot") or shutil.which("godot4")
    if godot is None:
        pytest.skip("godot absent")
    fait = subprocess.run([godot, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/banc_entrainement.gd"],
                          capture_output=True, text=True, timeout=300)
    assert "BANC_ENTRAINEMENT OK" in fait.stdout, fait.stdout[-2000:]


def test_meme_formule_que_le_coeur():
    """Les lignes du pas exact sont celles de entrainement.rs (équilibre, enveloppe, pseudo-pulsation)."""
    gd = (SCRIPTS / "entrainement_cable.gd").read_text(encoding="utf-8")
    for motif in (r"equilibre: float = -a / \(w \* w\)", r"wd: float = w \* sqrt\(1\.0 - zeta \* zeta\)",
                  r"enveloppe: float = exp\(-amorti \* dt\)", r"b: float = \(v \+ amorti \* y\) / wd"):
        assert re.search(motif, gd), motif


def test_tous_les_appareils_a_cable():
    tph = (SCRIPTS / "telepherique.gd").read_text(encoding="utf-8")
    assert "EntrainementCable.creer()" in tph
    assert 'ClassDB.instantiate(&"CimesEntrainement")' not in tph
    funival = (SCRIPTS / "funival.gd").read_text(encoding="utf-8")
    corps = funival.split("func cable_elastique() -> bool:")[1].split("\nfunc ")[0]
    assert "return _conduite == null or not _conduite.rompue" in corps      # (câble rompu : chaque voiture suit sa pente)
    ligne = (SCRIPTS / "ligne_remontee.gd").read_text(encoding="utf-8")
    assert "_maj_elastique(delta)" in ligne and "ecart_elastique(s)" in ligne
    # valeurs par défaut marquées ESTIMÉ, réglables par ligne
    for cle in ("ea_cable", "zeta_cable"):
        assert f'reglage("{cle}"' in ligne
    assert ligne.count("ESTIMÉ") >= 4
