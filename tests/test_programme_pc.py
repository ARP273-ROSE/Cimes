"""Programme PC des stations à funiculaire : le lanceur choisit le pupitre du Simulateur Perce-Neige pour Tignes,
le moteur seul ailleurs, et le pont reçoit la station de Cimes."""
import importlib.util
import json
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE))

from cimes_lanceur import coeur  # noqa: E402


def _lancer():
    spec = importlib.util.spec_from_file_location("lancer_pp", RACINE / "programme_pc" / "lancer.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def test_separer_arguments():
    m = _lancer()
    cimes, reste = m.separer(["--station=/x/t.cimes", "--faux-remontee", "--langue=fr", "--pack-hd=/p", "--depart=domaine"])
    assert cimes == ["--station=/x/t.cimes", "--langue=fr", "--pack-hd=/p", "--depart=domaine"]
    assert reste == ["--faux-remontee"]


def test_tignes_par_le_programme_pc(tmp_path, monkeypatch):
    sources = tmp_path / "perce_neige"
    sources.mkdir()
    (sources / "perce_neige_sim.py").write_text("", encoding="utf-8")
    monkeypatch.setenv("CIMES_PP_SOURCES", str(sources))
    monkeypatch.setenv("CIMES_PP_MOTEUR", "")          # (rendue telle quelle après le test)
    monkeypatch.setenv("CIMES_MOTEUR", str(Path(sys.executable)))
    monkeypatch.delenv("CIMES_PROGRAMME_PC", raising=False)
    # Tignes se lance comme les autres stations
    assert coeur.commande_moteur(Path("stations/tignes-val-disere.cimes"), "fr")[1:3] == ["--fullscreen", "--"]
    # l'ancien chemin reste disponible
    monkeypatch.setenv("CIMES_PROGRAMME_PC", "1")
    cmd = coeur.commande_moteur(Path("stations/tignes-val-disere.cimes"), "fr")
    assert cmd[1].endswith("lancer.py") and "--fullscreen" not in cmd
    assert any(a.startswith("--station=") for a in cmd)
    assert json.loads(coeur.os.environ["CIMES_PP_MOTEUR"]) == [str(Path(sys.executable))]
    # les autres stations : le moteur seul, en plein écran
    autre = coeur.commande_moteur(Path("stations/vallee-de-chamonix.cimes"), "fr")
    assert autre[0] == str(Path(sys.executable)) and autre[1:3] == ["--fullscreen", "--"]
    # interrupteur : moteur seul pour Tignes aussi
    monkeypatch.setenv("CIMES_PROGRAMME_PC", "0")
    assert coeur.commande_moteur(Path("stations/tignes-val-disere.cimes"), "fr")[1] == "--fullscreen"
