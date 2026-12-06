"""Le moteur 3D, sans écran : il charge une station authentique par le cœur Rust, et refuse
les autres avec un message dans la langue de l'interface."""
import json
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
GODOT = shutil.which("godot") or shutil.which("godot4")
BIBLIOTHEQUE = list((RACINE / "banc_coeur" / "bin").glob("*cimes_godot*"))

pytestmark = pytest.mark.skipif(not GODOT or not BIBLIOTHEQUE, reason="Godot ou la liaison Rust absents")


def banc(station: Path | None, *options: str) -> tuple[int, dict]:
    arguments = [GODOT, "--headless", "--path", str(RACINE / "banc_coeur"), "--", "--banc", *options]
    if station is not None:
        arguments.append(f"--station={station}")
    fait = subprocess.run(arguments, capture_output=True, text=True, timeout=300)
    lignes = [l for l in fait.stdout.splitlines() if l.startswith("CIMES_BANC ")]
    assert lignes, fait.stdout[-2000:] + fait.stderr[-2000:]
    return fait.returncode, json.loads(lignes[-1][len("CIMES_BANC "):])


def test_station_de_demonstration(demo):
    code, bilan = banc(demo, "--langue=fr")
    assert code == 0 and bilan["erreur"] == ""
    assert bilan["station"] == "demo" and bilan["signe"] is True
    assert bilan["lignes"] == 12 and bilan["vehicules"] > 100 and bilan["refusees"] == []
    assert bilan["tuiles"] == 64 // bilan["saut"] ** 2 or bilan["tuiles"] > 0
    assert bilan["profil"]["fils_en_vigueur"] >= 1
    assert bilan["pose_ms_par_image"] < 5.0
    assert "Station de démonstration" in bilan["texte"] and "paquet signé" in bilan["texte"]


def test_interface_en_anglais(demo):
    code, bilan = banc(demo, "--langue=en")
    assert code == 0 and bilan["langue"] == "en"
    assert "Demo resort" in bilan["texte"] and "signed package" in bilan["texte"]
    for mot in ("Remontées", "Véhicules", "paquet", "tuiles"):
        assert mot not in bilan["texte"], mot


def test_paquet_falsifie_refuse(demo):
    octets = bytearray(demo.read_bytes())
    octets[-9000] ^= 0x01
    demo.write_bytes(octets)
    code, bilan = banc(demo, "--langue=fr")
    assert code == 3 and bilan["erreur"] == "ERREUR_EMPREINTE"
    assert "abîmé" in bilan["texte"]


def test_manifeste_falsifie_refuse(demo):
    octets = bytearray(demo.read_bytes())
    octets[60] ^= 0x01
    demo.write_bytes(octets)
    code, bilan = banc(demo, "--langue=en")
    assert code == 3 and bilan["erreur"] == "ERREUR_SIGNATURE"
    assert "rejected" in bilan["texte"]


def test_non_signe_refuse_sauf_dev(tmp_path):
    from conftest import outil
    if outil() is None:
        pytest.skip("outil cimes non compilé")
    paquet = tmp_path / "local.cimes"
    subprocess.run([str(outil()), "demo", str(paquet), "--cote", "65", "--lignes", "2"], check=True, capture_output=True, timeout=120)
    code, bilan = banc(paquet)
    assert code == 3 and bilan["erreur"] == "ERREUR_NON_SIGNE"
    code, bilan = banc(paquet, "--dev")
    assert code == 0 and bilan["signe"] is False and bilan["lignes"] == 2


def test_sans_station_ni_fichier(tmp_path):
    code, bilan = banc(None)
    assert code == 3 and bilan["erreur"] == "AUCUNE_STATION"
    code, bilan = banc(tmp_path / "absent.cimes")
    assert code == 3 and bilan["erreur"] == "ERREUR_ES"


def test_meteo_selon_l_altitude_et_piques_du_temps():
    """La température suit l'altitude, le ressenti suit l'air qui passe, les piques du temps sont complètes."""
    import shutil
    import subprocess
    from pathlib import Path
    godot = shutil.which("godot") or shutil.which("godot4")
    if godot is None:
        import pytest
        pytest.skip("godot absent")
    moteur = Path(__file__).resolve().parent.parent / "moteur"
    fait = subprocess.run([godot, "--headless", "--path", str(moteur), "-s", "res://cimes/banc_meteo.gd"],
                          capture_output=True, text=True, timeout=300)
    assert "BANC_METEO OK" in fait.stdout, fait.stdout[-1500:]
