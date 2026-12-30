"""Pupitre du programme PC à Tignes : vrais clics de souris. Boutons actifs en service AUTO et en PAUSE, silence et rame à
quai tant que l'écran de chargement est là. Sauté sans PyQt6 ou sans CIMES_PP_SOURCES (copie faite par
outils/vendre_programme_pc.sh)."""
import importlib.util
import os
import sys
import time
from pathlib import Path

import pytest

SOURCES = os.environ.get("CIMES_PP_SOURCES", "")
if not (SOURCES and (Path(SOURCES) / "perce_neige_sim.py").is_file()):
    pytest.skip("CIMES_PP_SOURCES absent", allow_module_level=True)
pytest.importorskip("PyQt6")
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, SOURCES)

from PyQt6.QtCore import QPoint, Qt  # noqa: E402
from PyQt6.QtTest import QTest  # noqa: E402
from PyQt6.QtWidgets import QApplication  # noqa: E402


class Pont:
    """Vue 3D simulée : garde ce que le programme lui envoie."""

    def __init__(self):
        self.envois = []

    def is_running(self):
        return True

    def send_state(self, d):
        self.envois.append(d)

    def poll_messages(self):
        return []

    def __getattr__(self, _nom):
        return lambda *a, **k: None


@pytest.fixture(scope="module")
def monde(tmp_path_factory):
    import perce_neige_sim as pn
    spec = importlib.util.spec_from_file_location("lancer_pupitre", RACINE / "programme_pc" / "lancer.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    app = QApplication.instance() or QApplication(sys.argv)
    data = tmp_path_factory.mktemp("pp")
    pn._persistent_data_dir = lambda: Path(data)
    pn._writable_dir = lambda: Path(data)
    if not os.environ.get("CIMES_SANS_CORRECTIFS"):       # (pour montrer le défaut d'origine)
        for f in ("attendre_ouverture", "reprise_en_main", "commandes_en_pause", "pupitre_lisible"):
            getattr(m, f)(pn)
    win = pn.MainWindow()
    g = win.game
    g._show_help = False
    ao = g.auto_ops
    ao.force_any_hours = True
    ao.toggle()
    g.resize(1536, 1000)
    app.processEvents()
    g._godot_bridge = None
    yield app, pn, g
    win.close()


def _avancer(g, s):
    for _ in range(int(s * 60)):
        g.sounds.tick(1 / 60)
        g.auto_ops.tick(1 / 60)
        g.physics.step(1 / 60)


def _cliquer(app, g, rect):
    k = g._ui_k()
    c = rect.center()
    QTest.mouseClick(g, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(round(c.x() * k), round(c.y() * k)))
    app.processEvents()


def test_silence_et_rame_a_quai_pendant_le_chargement(monde):
    _app, pn, g = monde
    s0 = g.state.train.s
    assert pn._VOLUME_GENERAL[0] == 0.0 and pn.niveau_volume_general() > 0.0
    _avancer(g, 180)
    assert g.state.train.s == s0 and not g.state.trip_started
    g._message_3d({"jeu_ouvert": False})
    assert pn._VOLUME_GENERAL[0] == 0.0
    g._message_3d({"jeu_ouvert": True})
    assert pn._VOLUME_GENERAL[0] > 0.0
    _avancer(g, 120)
    assert g.state.train.s != s0                 # l'automate prend son service à la levée


@pytest.mark.parametrize("touche", ["Key_0", "Key_3", "Key_4", "Key_Space"])
def test_arrets_du_funiculaire_en_auto(monde, touche):
    app, _pn, g = monde
    if not g.auto_ops.enabled:
        g.auto_ops.toggle()
    g.grab()
    qk = int(getattr(Qt.Key, touche))
    tr = g.state.train
    tr.speed_cmd, tr.emergency, tr.electric_stop = 0.8, False, False
    _cliquer(app, g, {int(q): r for r, q, _h in g._hit_zones}[qk])
    assert not g.auto_ops.enabled                # la conduite est reprise en main
    if touche == "Key_0":
        assert tr.speed_cmd == 0.0
    elif touche == "Key_3":
        assert tr.electric_stop
    elif touche == "Key_4":
        assert tr.emergency
    tr.emergency = tr.electric_stop = False


def _remontee(**k):
    return {"id": "l1", "nom": "Essai", "groupe": "tsd", "mode": "auto", "etat": "marche", "v": 5.0, "v_nom": 5.0, "kw": 300.0,
            "crans": ["PETITE", "MOYENNE", "GRANDE"], "cran": 2, "secours_possible": False, "pannes": [], "evts": [],
            "trajet": "Parcouru 1 250 m · reste 1 980 m (sur 3 230 m) · arrivée dans 6 min 35 s", **k}


@pytest.mark.parametrize("pause", [False, True])
def test_boutons_des_remontees(monde, pause):
    app, pn, g = monde
    g.state.mode = pn.MODE_PAUSED if pause else pn.MODE_RUN
    g._godot_bridge = Pont()
    try:
        for cmd in ("arreter", "demarrer", "rearmer", "urgence", "cran", "mode", "secours"):
            g._remontee._attente.clear()
            g._remontee.recevoir(_remontee())
            g._godot_bridge.envois.clear()
            g.grab()
            rect = next(r for r, a in g._zones_remontee if a[0] == "cmd" and a[1] == cmd)
            if pause:                            # (le pupitre reste par-dessus la 3D : sa toile, pas celle du poste)
                assert g._clic_hud(rect.center())
            else:
                _cliquer(app, g, rect)
                g._remontee.a_envoyer()
            partis = [c[2] for e in g._godot_bridge.envois for c in e.get("remontee_cmd", [])]
            if pause:
                assert cmd in partis, f"{cmd} perdu en pause"
            else:
                assert any(c[2] == cmd for c in g._remontee.a_envoyer()), cmd
    finally:
        g._godot_bridge = None
        g.state.mode = pn.MODE_RUN
        g._remontee.recevoir(None)


def test_refus_affiche_et_trajet_entier(monde):
    _app, _pn, g = monde
    g._remontee._evts_vus.clear()
    g._recevoir_remontee(_remontee(evts=[[1, 0, "info", "x"]]))
    g._recevoir_remontee(_remontee(evts=[[1, 0, "info", "x"], [2, 0, "alerte", "Secours refusé : pas de coupure du réseau"]]))
    assert g._remontee.pique_active()[0].startswith("Secours refusé")
    t = g._remontee.d_affiche(time.monotonic())["trajet"]
    assert t.endswith("arrivée 6 min 35 s") and len(t) <= 52
    g._remontee.recevoir(None)
