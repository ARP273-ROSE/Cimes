"""Stations tenues à jour par le lanceur : catalogue filtré, station différente repérée, empreinte exigée (sans réseau)."""
import hashlib
import io
import json

from cimes_lanceur import packs, stations_en_ligne as sel

URL = "https://github.com/x/y/releases/download/stations/"


def _entree(brut: bytes) -> dict:
    return {"url": URL + "a.cimes", "taille": len(brut), "sha256": hashlib.sha256(brut).hexdigest()}


def test_catalogue_filtre():
    bon = "sha256:" + "a" * 64
    doc = {"assets": [
        {"name": "vallee-de-chamonix.cimes", "digest": bon, "size": 10, "browser_download_url": URL + "v.cimes"},
        {"name": "../evil.cimes", "digest": bon, "size": 10, "browser_download_url": URL + "e.cimes"},
        {"name": "sans-empreinte.cimes", "digest": "", "size": 10, "browser_download_url": URL + "s.cimes"},
        {"name": "ailleurs.cimes", "digest": bon, "size": 10, "browser_download_url": "https://exemple.org/a.cimes"},
        {"name": "notes.txt", "digest": bon, "size": 10, "browser_download_url": URL + "n.txt"},
    ]}
    assert list(sel.lire_catalogue(doc)) == ["vallee-de-chamonix.cimes"]


def test_station_differente_ou_absente(tmp_path):
    user, app = tmp_path / "user", tmp_path / "app"
    user.mkdir()
    app.mkdir()
    (app / "a.cimes").write_bytes(b"ancien")
    (app / "b.cimes").write_bytes(b"pareil")
    cat = {"a.cimes": _entree(b"nouveau"), "b.cimes": _entree(b"pareil"), "c.cimes": _entree(b"neuve")}
    fiche: dict = {}
    assert sel.a_rafraichir([user, app], cat, fiche) == ["a.cimes", "c.cimes"]
    # la copie de l'utilisateur l'emporte sur celle de l'application
    (user / "a.cimes").write_bytes(b"nouveau")
    assert sel.a_rafraichir([user, app], cat, fiche) == ["c.cimes"]


def test_telechargement_verifie(tmp_path, monkeypatch):
    brut = b"paquet signe"
    monkeypatch.setattr(packs, "_ouvrir", lambda url, entetes=None, delai=30.0: io.BytesIO(brut))
    assert sel.telecharger("a.cimes", _entree(brut), tmp_path)
    assert (tmp_path / "a.cimes").read_bytes() == brut
    # empreinte différente : rien de posé, rien qui traîne
    faux = dict(_entree(brut), sha256="0" * 64)
    assert not sel.telecharger("b.cimes", faux, tmp_path)
    assert not (tmp_path / "b.cimes").exists() and not list(tmp_path.glob("*.partiel"))
    assert not sel.telecharger("../x.cimes", _entree(brut), tmp_path)


def test_rafraichir(tmp_path, monkeypatch):
    brut = b"station a jour"
    monkeypatch.setattr(sel, "catalogue", lambda: {"a.cimes": _entree(brut)})
    monkeypatch.setattr(packs, "_ouvrir", lambda url, entetes=None, delai=30.0: io.BytesIO(brut))
    user = tmp_path / "user"
    assert sel.rafraichir([user, tmp_path / "app"], tmp_path) == ["a.cimes"]
    assert sel.rafraichir([user, tmp_path / "app"], tmp_path) == []
    assert json.loads((tmp_path / sel.FICHE).read_text(encoding="utf-8"))
