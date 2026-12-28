"""Décors haute définition du lanceur : catalogue filtré, archive contrôlée, empreinte exigée (sans réseau)."""
import hashlib
import zipfile
from pathlib import Path

import pytest

from cimes_lanceur import coeur, packs


def _archive(chemin: Path, membres: dict) -> dict:
    with zipfile.ZipFile(chemin, "w") as z:
        for nom, contenu in membres.items():
            z.writestr(nom, contenu)
    brut = chemin.read_bytes()
    return {"url": "https://github.com/x/y/releases/download/packs-hd/z.zip", "taille": len(brut),
            "sha256": hashlib.sha256(brut).hexdigest()}


def _poser_partiel(donnees: Path, ident: str, archive: Path):
    """Le téléchargement est déjà complet sur le disque : installer() ne touche pas au réseau."""
    brut = archive.read_bytes()
    packs.racine_packs(donnees).mkdir(parents=True, exist_ok=True)
    packs.partiel(donnees, ident, {"sha256": hashlib.sha256(brut).hexdigest()}).write_bytes(brut)


def test_catalogue_ne_garde_que_les_decors_surs():
    bon = {"name": "cimes-pack-hd-ma-station.zip", "size": 1000, "digest": "sha256:" + "a" * 64,
           "browser_download_url": "https://github.com/x/y/releases/download/packs-hd/cimes-pack-hd-ma-station.zip"}
    doc = {"assets": [bon,
                      dict(bon, name="cimes-pack-hd-sans-empreinte.zip", digest=None),
                      dict(bon, name="cimes-pack-hd-ailleurs.zip", browser_download_url="https://exemple.org/a.zip"),
                      dict(bon, name="cimes-pack-hd-en-clair.zip", browser_download_url="http://github.com/a.zip"),
                      dict(bon, name="cimes-pack-hd-../fuite.zip"),
                      dict(bon, name="cimes-pack-hd-enorme.zip", size=packs.TAILLE_MAX + 1),
                      dict(bon, name="autre-chose.zip")]}
    assert list(packs.lire_catalogue(doc)) == ["ma-station"]


def test_catalogue_en_parties():
    """Un décor de plus de 2 Gio est publié en parties ….zip, ….2.zip… : réunies, et refusées s'il en manque une."""
    def actif(nom, taille):
        return {"name": nom, "size": taille, "digest": "sha256:" + "b" * 64,
                "browser_download_url": "https://github.com/x/y/releases/download/packs-hd/" + nom}
    doc = {"assets": [actif("cimes-pack-hd-grande.zip", 100), actif("cimes-pack-hd-grande.2.zip", 50),
                      actif("cimes-pack-hd-trouee.zip", 10), actif("cimes-pack-hd-trouee.3.zip", 10)]}
    cat = packs.lire_catalogue(doc)
    assert list(cat) == ["grande"]
    assert cat["grande"]["taille"] == 150 and [p["taille"] for p in cat["grande"]["parties"]] == [100, 50]


def test_installation_en_deux_parties(tmp_path):
    p1 = _archive(tmp_path / "a.zip", {"pack_hd/ma-station/relief.pnhd": b"r" * 10, "pack_hd/ma-station/pack_hd.cimes": b"b"})
    p2 = _archive(tmp_path / "b.zip", {"pack_hd/ma-station/ortho.pnhd": b"o" * 5})
    cible = packs.dossier(tmp_path / "d", "ma-station")
    _poser_partiel(tmp_path / "d", "ma-station", tmp_path / "a.zip")
    _poser_partiel(tmp_path / "d", "ma-station", tmp_path / "b.zip")
    entree = dict(p1, taille=p1["taille"] + p2["taille"], parties=[p1, p2])
    packs.installer(tmp_path / "d", "ma-station", entree)
    assert sorted(p.name for p in cible.iterdir()) == ["ortho.pnhd", "pack_hd.cimes", "relief.pnhd"]
    assert [p.name for p in packs.racine_packs(tmp_path / "d").iterdir()] == ["ma-station"]


def test_installation_puis_suppression(tmp_path):
    entree = _archive(tmp_path / "a.zip", {"pack_hd/ma-station/relief.pnhd": b"r" * 100, "pack_hd/ma-station/ortho.pnhd": b"o",
                                           "pack_hd/ma-station/pack_hd.cimes": b"bordereau"})
    _poser_partiel(tmp_path / "d", "ma-station", tmp_path / "a.zip")
    phases = []
    packs.installer(tmp_path / "d", "ma-station", entree, lambda f, t, p: phases.append(p))
    assert packs.installe(tmp_path / "d", "ma-station")
    assert sorted(p.name for p in packs.dossier(tmp_path / "d", "ma-station").iterdir()) == ["ortho.pnhd", "pack_hd.cimes", "relief.pnhd"]
    assert phases == ["verification", "pose"]
    assert packs.taille_installee(tmp_path / "d") == 110
    assert not list(packs.racine_packs(tmp_path / "d").glob("*.part"))
    packs.supprimer(tmp_path / "d", "ma-station")
    assert not packs.installe(tmp_path / "d", "ma-station")


def test_archive_a_plat_acceptee(tmp_path):
    entree = _archive(tmp_path / "a.zip", {"pack_hd/relief.pnhd": b"r", "pack_hd/pack_hd.cimes": b"b"})
    _poser_partiel(tmp_path / "d", "ma-station", tmp_path / "a.zip")
    packs.installer(tmp_path / "d", "ma-station", entree)
    assert packs.installe(tmp_path / "d", "ma-station")


@pytest.mark.parametrize("membres", [
    {"pack_hd/ma-station/relief.pnhd": b"r", "pack_hd/ma-station/pack_hd.cimes": b"b", "pack_hd/ma-station/../../fuite.txt": b"x"},
    {"pack_hd/ma-station/relief.pnhd": b"r", "pack_hd/ma-station/pack_hd.cimes": b"b", "pack_hd/ma-station/outil.exe": b"x"},
    {"pack_hd/autre-station/relief.pnhd": b"r", "pack_hd/autre-station/pack_hd.cimes": b"b"},
    {"relief.pnhd": b"r", "pack_hd.cimes": b"b"},
    {"pack_hd/ma-station/ortho.pnhd": b"o"},
])
def test_archive_inattendue_refusee(tmp_path, membres):
    entree = _archive(tmp_path / "a.zip", membres)
    _poser_partiel(tmp_path / "d", "ma-station", tmp_path / "a.zip")
    with pytest.raises(ValueError):
        packs.installer(tmp_path / "d", "ma-station", entree)
    assert not packs.installe(tmp_path / "d", "ma-station")
    assert not (tmp_path / "fuite.txt").exists() and not (tmp_path / "d" / "fuite.txt").exists()
    assert [p.name for p in packs.racine_packs(tmp_path / "d").iterdir()] == []


def test_empreinte_fausse_refusee(tmp_path):
    entree = _archive(tmp_path / "a.zip", {"pack_hd/ma-station/relief.pnhd": b"r", "pack_hd/ma-station/pack_hd.cimes": b"b"})
    faux = dict(entree, sha256="0" * 64)
    packs.racine_packs(tmp_path / "d").mkdir(parents=True)
    packs.partiel(tmp_path / "d", "ma-station", faux).write_bytes((tmp_path / "a.zip").read_bytes())
    with pytest.raises(ValueError):
        packs.installer(tmp_path / "d", "ma-station", faux)
    assert not packs.installe(tmp_path / "d", "ma-station")


def test_identifiant_et_adresse_refuses(tmp_path):
    with pytest.raises(ValueError):
        packs.dossier(tmp_path, "../ailleurs")
    assert not packs.installe(tmp_path, "../ailleurs")
    with pytest.raises(ValueError):
        packs._ouvrir("https://exemple.org/decor.zip")


def test_le_moteur_recoit_le_dossier_des_decors(tmp_path, monkeypatch):
    monkeypatch.setattr(coeur, "trouver_moteur", lambda: ["moteur"])
    assert not any(a.startswith("--pack-hd=") for a in coeur.commande_moteur(tmp_path / "s.cimes", "fr", packs=tmp_path / "absent"))
    (tmp_path / "packs_hd").mkdir()
    assert f"--pack-hd={(tmp_path / 'packs_hd').resolve()}" in coeur.commande_moteur(tmp_path / "s.cimes", "fr", packs=tmp_path / "packs_hd")


def test_emblemes(tmp_path):
    """Un paysage dessiné par station connue, un par défaut, et l'image personnelle de l'utilisateur qui les remplace."""
    from PyQt6 import QtGui, QtWidgets
    from cimes_lanceur import composants, emblemes
    app = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    assert app is not None
    connus = emblemes.paysage("zermatt-cervinia", 64, 40).toImage()
    defaut = emblemes.paysage("station-inconnue", 64, 40).toImage()
    assert connus.size().width() == 64 and connus != defaut
    (tmp_path / "logos").mkdir()
    rouge = QtGui.QPixmap(10, 10)
    rouge.fill(QtGui.QColor("red"))
    assert rouge.save(str(tmp_path / "logos" / "zermatt-cervinia.png"))
    perso = composants.vignette("zermatt-cervinia", 68, 44, 1.0, tmp_path).toImage()
    assert QtGui.QColor(perso.pixel(32, 32)) == QtGui.QColor("red")
    assert emblemes.personnel(tmp_path, "../zermatt-cervinia") is None and composants.photo("../zermatt-cervinia") is None


def test_decor_remis_en_ligne_propose_a_la_mise_a_jour(tmp_path):
    """La fiche de version écrite à la pose fait foi ; sans fiche (lanceur ancien), la date de pose est comparée à la
    date de mise en ligne."""
    import os
    p1 = _archive(tmp_path / "a.zip", {"pack_hd/ma-station/relief.pnhd": b"r", "pack_hd/ma-station/pack_hd.cimes": b"b"})
    donnees = tmp_path / "d"
    _poser_partiel(donnees, "ma-station", tmp_path / "a.zip")
    entree = dict(p1, parties=[p1], version=p1["sha256"], date="2026-12-09T21:33:00Z")
    packs.installer(donnees, "ma-station", entree)
    assert packs.a_jour(donnees, "ma-station", entree)
    assert packs.perimes(donnees, {"ma-station": entree}) == []
    nouveau = dict(entree, version="f" * 64)
    assert packs.perimes(donnees, {"ma-station": nouveau}) == ["ma-station"]
    # décor posé par un lanceur sans fiche
    packs._fiche(donnees, "ma-station").unlink()
    borne = packs.dossier(donnees, "ma-station") / "pack_hd.cimes"
    os.utime(borne, (1765000000, 1765000000))                      # 06/12/2025 : avant la mise en ligne
    assert not packs.a_jour(donnees, "ma-station", nouveau)
    assert packs.a_jour(donnees, "ma-station", dict(nouveau, date="2025-01-01T00:00:00Z"))
    packs.supprimer(donnees, "ma-station")
    assert not packs._fiche(donnees, "ma-station").exists() and not packs.installe(donnees, "ma-station")


def test_liste_illisible_n_est_pas_une_liste_vide(monkeypatch):
    # (retour d'utilisateur du 27/12/2026 : « pas encore proposé » affiché pour une station dont le décor est en ligne)
    def refuse(*a, **k):
        raise OSError("réseau")
    monkeypatch.setattr(packs, "_ouvrir", refuse)
    assert packs.catalogue() is None
    lus = iter([None, None, {"a": {}}])
    monkeypatch.setattr(packs, "catalogue", lambda: next(lus))
    assert packs.catalogue_insistant(attentes=(0, 0, 0)) == {"a": {}}
    monkeypatch.setattr(packs, "catalogue", lambda: None)
    assert packs.catalogue_insistant(attentes=(0, 0)) is None
