"""La fenêtre du lanceur, hors écran : liste, fiche, ajout d'un paquet, refus, langues."""
import shutil
import time
from pathlib import Path

import pytest

QtWidgets = pytest.importorskip("PyQt6.QtWidgets")
RACINE = Path(__file__).resolve().parent.parent


@pytest.fixture(scope="module")
def app():
    from cimes_lanceur import i18n, style
    i18n.definir_langue("fr")
    a = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    style.appliquer(a)
    return a


def _attendre(app, condition, delai=60):
    fin = time.monotonic() + delai
    while not condition() and time.monotonic() < fin:
        app.processEvents()
        time.sleep(0.02)
    assert condition()


@pytest.fixture
def fenetre(app, tmp_path, monkeypatch):
    from cimes_lanceur import fenetre as module
    from cimes_lanceur import i18n
    i18n.definir_langue("fr")
    w = module.Fenetre(tmp_path / "donnees")
    # seules les stations du dossier de l'essai : pas celles livrées avec le dépôt
    monkeypatch.setattr(w, "dossiers", lambda: [w.dossier_stations])
    w.actualiser()
    w.show()
    yield w
    w.close()


def _verifiees(w) -> bool:
    return all(s.code != "verification" for s in w.stations.values())


def test_style_fige(app):
    # (le style Fusion est enveloppé par la feuille de style : on contrôle police et palette)
    assert app.font().family() == "Source Sans 3"
    from PyQt6.QtGui import QPalette
    assert app.palette().color(QPalette.ColorRole.Window).name().lower() == "#14202b"


def test_ouverture_sans_station(app, fenetre):
    _attendre(app, lambda: _verifiees(fenetre))
    assert fenetre.liste.count() == 0
    assert not fenetre.btn_lancer.isEnabled()
    assert "Aucune station" in fenetre.etat.text()
    assert not fenetre.grab().isNull()


@pytest.mark.usefixtures("besoin_outil")
def test_ajout_puis_fiche(app, fenetre, demo, monkeypatch, tmp_path):
    # le nom d'origine est quelconque : le fichier installé prend l'identifiant validé
    source = tmp_path / "téléchargement (3).cimes"
    shutil.copyfile(demo, source)
    assert fenetre.installer_paquet(source)
    assert (fenetre.dossier_stations / "demo.cimes").read_bytes() == demo.read_bytes()
    _attendre(app, lambda: fenetre.stations and _verifiees(fenetre))
    assert fenetre.liste.count() == 1
    assert fenetre.nom.text() == "Station de démonstration"
    assert "Signature vérifiée" in fenetre.etat.text()
    assert "12" in fenetre.details.text() and "513" in fenetre.details.text()
    assert fenetre.btn_lancer.isEnabled()
    _attendre(app, lambda: "fils" in fenetre.machine.text())
    fenetre.grab().save(str(tmp_path / "lanceur-fr.png"))

    # changement de langue à chaud : tout suit, sans redémarrage
    fenetre._changer_langue("en")
    assert fenetre.nom.text() == "Demo resort"
    assert fenetre.btn_lancer.text() == "Start the resort"
    assert "Signature verified" in fenetre.etat.text()
    assert "threads" in fenetre.machine.text()
    fenetre._changer_langue("fr")
    assert fenetre.btn_lancer.text() == "Lancer la station"


@pytest.mark.usefixtures("besoin_outil")
def test_paquet_falsifie_jamais_installe(app, fenetre, demo, monkeypatch):
    octets = bytearray(demo.read_bytes())
    octets[-5000] ^= 0xFF
    demo.write_bytes(octets)
    vus = []
    monkeypatch.setattr(QtWidgets.QMessageBox, "warning", lambda *a, **k: vus.append(a[2]))
    assert not fenetre.installer_paquet(demo)
    assert list(fenetre.dossier_stations.glob("*")) == []
    assert vus and "abîmé" in vus[0]


@pytest.mark.usefixtures("besoin_outil")
def test_paquet_refuse_depose_a_la_main(app, fenetre):
    """Un fichier posé directement dans le dossier est montré comme refusé, et non lançable."""
    (fenetre.dossier_stations / "intrus.cimes").write_bytes(b"pas un paquet")
    fenetre.actualiser()
    _attendre(app, lambda: fenetre.stations and _verifiees(fenetre))
    assert fenetre.liste.count() == 1
    assert "Paquet refusé" in fenetre.etat.text()
    assert not fenetre.btn_lancer.isEnabled()
    fenetre.lancer()
    assert fenetre._moteur is None


@pytest.mark.usefixtures("besoin_outil")
def test_lancement_du_moteur(app, fenetre, demo, monkeypatch, tmp_path):
    """Le bouton lance le moteur avec la station choisie, puis se réarme à sa fermeture."""
    import sys
    from cimes_lanceur import coeur
    temoin = tmp_path / "arguments.txt"
    faux = tmp_path / "faux_moteur.py"
    faux.write_text("import sys, pathlib\npathlib.Path(sys.argv[1]).write_text('\\n'.join(sys.argv[2:]))\n")
    monkeypatch.setattr(coeur, "trouver_moteur", lambda: [sys.executable, str(faux), str(temoin)])
    assert fenetre.installer_paquet(demo)
    _attendre(app, lambda: fenetre.stations and _verifiees(fenetre))
    fenetre.lancer()
    assert not fenetre.btn_lancer.isEnabled()
    _attendre(app, lambda: fenetre._moteur is None)
    recu = temoin.read_text().splitlines()
    assert recu[0] == "--fullscreen" and recu[1] == "--"
    assert recu[2].startswith("--station=") and recu[2].endswith("demo.cimes")
    assert recu[3] == "--langue=fr" and "--dev" not in recu
    assert fenetre.btn_lancer.isEnabled()


def test_moteur_absent(app, fenetre, demo, monkeypatch):
    from cimes_lanceur import coeur
    if coeur.trouver_outil() is None:
        pytest.skip("outil cimes non compilé")
    vus = []
    monkeypatch.setattr(QtWidgets.QMessageBox, "warning", lambda *a, **k: vus.append(a[2]))
    monkeypatch.setattr(coeur, "trouver_moteur", lambda: None)
    assert fenetre.installer_paquet(demo)
    _attendre(app, lambda: fenetre.stations and _verifiees(fenetre))
    fenetre.lancer()
    assert vus and "moteur 3D" in vus[0]


def test_option_check():
    import subprocess
    import sys
    fait = subprocess.run([sys.executable, str(RACINE / "run.py"), "--check"], capture_output=True, text=True, timeout=120)
    assert fait.returncode == 0 and fait.stdout.strip().endswith("OK"), fait.stderr


def test_boite_de_mise_a_jour_survit_au_clic(app, fenetre):
    """Cliquer dans la boîte « mise à jour disponible » fermait le lanceur d'un coup (la boîte, sans propriétaire,
    était détruite pendant que Qt traitait encore le clic). Ici « Plus tard » : même chemin, sans téléchargement."""
    fenetre._update_result({"version": "9.9.9", "notes": ""}, False)
    box = fenetre._boite_maj
    assert box is not None
    plus_tard = [b for b in box.buttons() if box.buttonRole(b) == QtWidgets.QMessageBox.ButtonRole.RejectRole][0]
    del box                 # (seule la fenêtre la tient, comme dans le lanceur)
    plus_tard.click()
    for _ in range(20):
        app.processEvents()
        time.sleep(0.01)
    assert fenetre._boite_maj is None


def test_decor_perime_mis_a_jour_tout_seul(app, fenetre, monkeypatch):
    # (retour d'utilisateur du 11/12/2026 : la mise à jour automatique doit tout mettre à jour, décors compris)
    from cimes_lanceur import packs
    poses = []
    monkeypatch.setattr(packs, "perimes", lambda donnees, cat: [i for i in cat if i not in poses])
    monkeypatch.setattr(packs, "installer", lambda d, ident, entree, progres, arret, relire=None: poses.append(ident))
    fenetre._recevoir_catalogue({"alpha": {"taille": 10, "sha256": "a" * 64}, "beta": {"taille": 20, "sha256": "b" * 64}})
    _attendre(app, lambda: poses == ["alpha", "beta"] and not fenetre._decor)
    # jamais pendant une partie
    fenetre._moteur = object()
    fenetre._recevoir_catalogue({"gamma": {"taille": 5, "sha256": "c" * 64}})
    app.processEvents()
    assert poses == ["alpha", "beta"] and not fenetre._decor
    fenetre._moteur = None


@pytest.mark.usefixtures("besoin_outil")
def test_liste_des_decors_illisible_dite_et_relue(app, fenetre, demo, monkeypatch):
    from cimes_lanceur import packs
    from cimes_lanceur.i18n import tr
    assert fenetre.installer_paquet(demo)
    _attendre(app, lambda: fenetre.station_choisie() is not None and fenetre.station_choisie().ok, 15)
    ident = fenetre.station_choisie().identifiant
    fenetre._recevoir_catalogue(None)
    assert fenetre.etat_decor.text() == tr("decor.injoignable") and fenetre.btn_decor.text() == tr("decor.reessayer")
    monkeypatch.setattr(packs, "catalogue_insistant", lambda arret=None: {ident: {
        "taille": 10, "version": "v", "sha256": "0" * 64, "url": "", "date": "", "parties": []}})
    fenetre._action_decor()
    _attendre(app, lambda: fenetre._catalogue_etat == "lu")
    assert ident in fenetre._catalogue
    fenetre._recevoir_catalogue(None)                    # une panne ensuite n'efface pas la liste connue
    assert ident in fenetre._catalogue
    fenetre._catalogue = {}
    fenetre._recevoir_catalogue({})
    assert fenetre.etat_decor.text() == tr("decor.aucun")


def test_station_d_essai_masquee_des_qu_il_y_en_a_une_vraie(app, fenetre, demo):
    fenetre.dossier_stations.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(demo, fenetre.dossier_stations / "demo.cimes")
    fenetre.actualiser()
    assert list(fenetre.stations) == ["demo.cimes"]
    shutil.copyfile(demo, fenetre.dossier_stations / "autre.cimes")
    fenetre.actualiser()
    assert list(fenetre.stations) == ["autre.cimes"]


def test_decor_commence_propose_de_reprendre(app, fenetre, monkeypatch, tmp_path):
    """Connexion lente : un décor commencé dit ce qui est déjà reçu et propose « Reprendre », même au lancement suivant."""
    from types import SimpleNamespace
    from cimes_lanceur import packs
    from cimes_lanceur.i18n import tr
    monkeypatch.setattr(fenetre, "station_choisie", lambda: SimpleNamespace(ok=True, identifiant="ma-station"))
    entree = {"taille": 1000, "sha256": "c" * 64, "version": "c" * 64}
    fenetre._recevoir_catalogue({"ma-station": entree})
    assert fenetre.btn_decor.text() == tr("decor.telecharger")
    packs.racine_packs(fenetre.donnees).mkdir(parents=True, exist_ok=True)
    packs.partiel(fenetre.donnees, "ma-station", entree).write_bytes(b"x" * 430)
    fenetre._afficher_decor()
    assert fenetre.btn_decor.text() == tr("decor.reprendre") and fenetre.btn_decor.isEnabled()
    assert "43 %" in fenetre.etat_decor.text() or "43%" in fenetre.etat_decor.text()


@pytest.mark.parametrize("fin", ["code", "plantage"])
def test_relance_demandee_par_le_jeu(app, fenetre, tmp_path, fin):
    """Changement de version d'une remontée : le jeu se ferme avec CODE_RELANCE, le lanceur relance la même commande ;
    un plantage à la fermeture ne fait pas perdre la demande. La seconde partie se finit normalement : plus de relance."""
    import sys

    from cimes_lanceur import fenetre as module
    trace = tmp_path / "parties"
    sortie = "sys.exit(%d)" % module.CODE_RELANCE if fin == "code" else "os.abort()"
    programme = ("import os,sys;t=open(sys.argv[1],'a');t.write(os.environ['CIMES_RELANCE']+' '.join(sys.argv[2:])+'\\n');t.close()\n"
                 "if len(open(sys.argv[1]).readlines())==1:\n print('CIMES_RELANCE',flush=True);" + sortie)
    fenetre._journal_moteur = tmp_path / "moteur.log"
    fenetre._commande = [sys.executable, "-c", programme, str(trace), "--station=x"]
    fenetre._demarrer_moteur(fenetre._commande)
    _attendre(app, lambda: fenetre._moteur is None)
    assert trace.read_text(encoding="utf-8").splitlines() == ["1--station=x"] * 2
