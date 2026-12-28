"""« Télécharger tous les décors HD » : la file enchaîne, se met en pause, survit à la fermeture et aux coupures."""
import time

import pytest

QtWidgets = pytest.importorskip("PyQt6.QtWidgets")
from cimes_lanceur import fenetre as module  # noqa: E402
from cimes_lanceur import dialogues, i18n, packs, style  # noqa: E402
from cimes_lanceur.i18n import tr  # noqa: E402

CAT = {n: {"taille": t, "sha256": c * 64, "version": c * 64, "url": "", "date": "2026-01-01T00:00:00Z"}
       for n, t, c in (("grande", 3000, "a"), ("petite", 1000, "b"), ("moyenne", 2000, "c"))}


@pytest.fixture(scope="module")
def app():
    a = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    style.appliquer(a)
    return a


@pytest.fixture
def banc(app, tmp_path, monkeypatch):
    class B:
        poses, essais, questions = [], [], []
        pannes: dict = {}          # station -> exceptions à lever, dans l'ordre
        bloque = ""                # station dont le téléchargement attend l'ordre d'arrêt
        donnees = tmp_path / "donnees"

    B.poses, B.essais, B.questions, B.pannes = [], [], [], {}

    def installer(d, ident, entree, progres, arret, relire=None):
        B.essais.append(ident)
        packs.racine_packs(d).mkdir(parents=True, exist_ok=True)
        if B.pannes.get(ident):
            raise B.pannes[ident].pop(0)
        if B.bloque == ident:
            packs.partiel(d, ident, entree).write_bytes(b"x" * 400)
            while not arret():
                time.sleep(0.01)
            raise packs.Arret()
        packs.partiel(d, ident, entree).unlink(missing_ok=True)
        dossier = packs.dossier(d, ident)
        dossier.mkdir()
        for f in ("relief.pnhd", "pack_hd.cimes"):
            (dossier / f).write_bytes(b"x")
        B.poses.append(ident)

    monkeypatch.setattr(packs, "installer", installer)
    monkeypatch.setattr(module, "ATTENTE_COUPURE", 50)
    monkeypatch.setattr(dialogues, "demander", lambda *a, **k: (B.questions.append(a[2]), True)[1])
    monkeypatch.setattr(dialogues, "avertir", lambda *a, **k: B.questions.append(a[2]))
    i18n.definir_langue("fr")
    ouvertes = []

    def ouvrir():
        w = module.Fenetre(B.donnees)
        monkeypatch.setattr(w, "dossiers", lambda: [w.dossier_stations])
        w.actualiser()
        w.show()
        ouvertes.append(w)
        return w
    B.ouvrir = staticmethod(ouvrir)

    def attendre(condition, delai=15):
        fin = time.monotonic() + delai
        while not condition() and time.monotonic() < fin:
            app.processEvents()
            time.sleep(0.01)
        assert condition()
    B.attendre = staticmethod(attendre)
    yield B
    for w in ouvertes:
        w.close()


def test_tout_s_enchaine_du_plus_petit_au_plus_gros(banc):
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    assert w.btn_tous.text() == tr("tous.telecharger") and not banc.essais      # rien sans qu'on le demande
    w._action_tous()
    banc.attendre(lambda: w._tous == "")
    assert banc.poses == ["petite", "moyenne", "grande"] and len(banc.questions) == 1
    assert w.etat_tous.text() == tr("tous.installes", nombre=3) and w.btn_tous.isHidden()


def test_pause_puis_fermeture_puis_reprise(banc):
    banc.bloque = "moyenne"
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._action_tous()
    banc.attendre(lambda: w._decor.get("station") == "moyenne")
    w._action_tous()                                       # pause
    banc.attendre(lambda: not w._decor)
    assert w._tous == "pause" and w.btn_tous.text() == tr("tous.reprendre") and banc.poses == ["petite"]
    w.close()
    w2 = banc.ouvrir()                                      # en pause : ne repart pas tout seul
    w2._recevoir_catalogue(CAT)
    assert not w2._decor and w2.btn_tous.text() == tr("tous.reprendre")
    banc.bloque = ""
    w2._action_tous()
    banc.attendre(lambda: w2._tous == "")
    assert banc.poses == ["petite", "moyenne", "grande"] and len(banc.questions) == 1


def test_ferme_en_route_repart_a_la_reouverture(banc):
    banc.bloque = "moyenne"
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._action_tous()
    banc.attendre(lambda: w._decor.get("station") == "moyenne")
    w.close()
    banc.bloque = ""
    w2 = banc.ouvrir()
    w2._recevoir_catalogue(CAT)
    banc.attendre(lambda: w2._tous == "")
    assert sorted(banc.poses) == sorted(CAT)


def test_coupure_et_decor_abime_n_arretent_pas_la_file(banc):
    banc.pannes = {"petite": [OSError("reseau"), OSError("reseau")], "moyenne": [ValueError("empreinte")]}
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._action_tous()
    banc.attendre(lambda: w._tous == "pause")
    assert banc.poses == ["petite", "grande"] and banc.essais.count("petite") == 3
    w._action_tous()                                       # réessayer : le dernier passe
    banc.attendre(lambda: w._tous == "")
    assert banc.poses == ["petite", "grande", "moyenne"]


def test_passer_en_premier(banc, monkeypatch):
    from types import SimpleNamespace
    banc.bloque = "petite"
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._action_tous()
    banc.attendre(lambda: w._decor.get("station") == "petite")
    monkeypatch.setattr(w, "station_choisie", lambda: SimpleNamespace(ok=True, identifiant="grande"))
    w._afficher_decor()
    assert w.btn_decor.text() == tr("tous.premier") and w.btn_decor.isEnabled()
    w._action_decor()
    banc.attendre(lambda: banc.poses == ["grande"])
    assert w._tous == "oui"


def test_la_station_jouee_attend_la_fin_de_la_partie(banc):
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._moteur, w._jouee = object(), "petite"
    w._action_tous()
    banc.attendre(lambda: banc.poses == ["moyenne", "grande"] and not w._decor)
    assert w._tous == "oui"
    w._moteur = None
    w._maj_decors_auto()
    banc.attendre(lambda: w._tous == "")
    assert banc.poses[-1] == "petite"


def test_pas_assez_de_place_dit_avant_de_commencer(banc, monkeypatch):
    monkeypatch.setattr(packs, "place_pour", lambda *a: (30_000_000_000, 12_000_000_000))
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._action_tous()
    assert not banc.essais and w._tous == "" and "30,0" in banc.questions[0] and "12,0" in banc.questions[0]


def test_place_pour(tmp_path):
    faut, libre = packs.place_pour(tmp_path / "absent", CAT, list(CAT))
    assert faut == 6000 + 3000 + (200 << 20) and libre > 0


def test_abandonner_efface_le_partiel_pas_le_decor_pose(banc, monkeypatch):
    """Un décor en pause se jette sur demande ; celui qui est installé (on mettait à jour) reste."""
    from types import SimpleNamespace
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    d = packs.dossier(w.donnees, "grande")
    d.mkdir(parents=True)
    for f in ("relief.pnhd", "pack_hd.cimes"):
        (d / f).write_bytes(b"x")
    recu = packs.partiel(w.donnees, "grande", CAT["grande"])
    recu.write_bytes(b"x" * 300)
    voisin = packs.partiel(w.donnees, "petite", CAT["petite"])
    voisin.write_bytes(b"x" * 300)
    monkeypatch.setattr(w, "station_choisie", lambda: SimpleNamespace(ok=True, identifiant="grande", nom_affiche=lambda lg: "Grande"))
    w._abandonner_decor()
    assert not recu.exists() and voisin.exists() and packs.installe(w.donnees, "grande") and len(banc.questions) == 1


def test_la_carte_est_la_des_le_debut_et_sait_reessayer(banc, monkeypatch):
    """Liste illisible : la carte le dit et son bouton relit la liste (avant, le cadre n'existait pas)."""
    w = banc.ouvrir()
    w._recevoir_catalogue(CAT)
    w._catalogue = {}
    w._recevoir_catalogue(None)
    assert w.etat_tous.text() == tr("tous.injoignable") and w.btn_tous.text() == tr("decor.reessayer") and w.btn_tous.isEnabled()
    monkeypatch.setattr(packs, "catalogue_insistant", lambda arret=None: CAT)
    w.btn_tous.click()
    banc.attendre(lambda: w._catalogue == CAT)
    assert w.btn_tous.text() == tr("tous.telecharger") and not banc.essais
