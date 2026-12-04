"""La porte de Cimes dans le vrai moteur 3D : aucune scène ne se charge sans station authentique."""
import json
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
pytestmark = pytest.mark.skipif(
    not GODOT or not list((MOTEUR / "bin").glob("*cimes_godot*")) or not (MOTEUR / ".godot").is_dir(),
    reason="Godot, la liaison Rust ou l'import du moteur absents")


def porte(*options: str) -> tuple[int, dict]:
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/essai_porte.gd", "--", *options],
                          capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_PORTE ")]
    return fait.returncode, (json.loads(lignes[-1][len("CIMES_PORTE "):]) if lignes else {})


def test_station_authentique(demo):
    code, verdict = porte(f"--station={demo}")
    assert code == 0 and verdict == {"ok": True, "station": "demo", "signe": True, "lignes": 12, "fils": verdict["fils"]}


def test_station_falsifiee(demo):
    octets = bytearray(demo.read_bytes())
    octets[-9000] ^= 0x01
    demo.write_bytes(octets)
    code, verdict = porte(f"--station={demo}")
    assert code == 3 and verdict == {"ok": False, "code": "empreinte"}


def test_non_signee_refusee(tmp_path):
    from conftest import outil
    if outil() is None:
        pytest.skip("outil cimes non compilé")
    paquet = tmp_path / "local.cimes"
    subprocess.run([str(outil()), "demo", str(paquet), "--cote", "65", "--lignes", "2"], check=True, capture_output=True, timeout=120)
    assert porte(f"--station={paquet}") == (3, {"ok": False, "code": "non_signe"})
    code, verdict = porte(f"--station={paquet}", "--dev")
    assert code == 0 and verdict["signe"] is False


def test_copie_posee_identique_a_la_source():
    """moteur/cimes/ ne se retouche pas : il se repose depuis moteur_cimes/."""
    for script in (RACINE / "moteur_cimes").glob("*.gd"):
        assert (MOTEUR / "cimes" / script.name).read_bytes() == script.read_bytes(), script.name
    assert 'CimesPorte="*res://cimes/porte.gd"' in (MOTEUR / "project.godot").read_text(encoding="utf-8")
    assert (MOTEUR / "ORIGINE").read_text().startswith("commit ")
