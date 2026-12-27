"""Téléchargement des décors contre un vrai serveur local qui coupe, remplace ou abîme : rien n'est perdu ni mélangé."""
import hashlib
import io
import threading
import time
import urllib.request
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from cimes_lanceur import packs

ID = "ma-station"


def _zip(graine: int, taille: int = 300_000) -> bytes:
    corps = (hashlib.sha256(bytes([graine])).digest() * (taille // 32 + 1))[:taille]
    f = io.BytesIO()
    with zipfile.ZipFile(f, "w") as z:
        z.writestr(f"pack_hd/{ID}/relief.pnhd", corps)
        z.writestr(f"pack_hd/{ID}/pack_hd.cimes", bytes([graine]))
    return f.getvalue()


@pytest.fixture
def serveur(monkeypatch):
    class S(BaseHTTPRequestHandler):
        contenu = b""
        coupures: list = []             # octets servis avant de couper, une valeur par requête
        abimer = 0                      # nombre de réponses abîmées
        requetes: list = []

        def log_message(self, *a):
            pass

        def do_GET(self):
            debut = int((self.headers.get("Range") or "bytes=0-")[6:-1])
            S.requetes.append(debut)
            corps = S.contenu[debut:]
            if debut and not corps:
                self.send_error(416)
                return
            self.send_response(206 if debut else 200)
            if debut:
                self.send_header("Content-Range", f"bytes {debut}-{len(S.contenu) - 1}/{len(S.contenu)}")
            self.send_header("Content-Length", str(len(corps)))
            self.end_headers()
            if S.abimer > 0:
                S.abimer -= 1
                corps = bytes([corps[0] ^ 255]) + corps[1:]
            self.wfile.write(corps[:S.coupures.pop(0)] if S.coupures else corps)

    S.coupures, S.requetes = [], []
    h = ThreadingHTTPServer(("127.0.0.1", 0), S)
    threading.Thread(target=h.serve_forever, daemon=True).start()
    monkeypatch.setattr(packs, "_ouvrir", lambda url, entetes=None, delai=30.0: urllib.request.urlopen(
        urllib.request.Request(url, headers=entetes or {}), timeout=5))
    monkeypatch.setattr(packs, "ATTENTES_REPRISE", (0.0, 0.0, 0.0))
    monkeypatch.setattr(packs, "ATTENTES_POSE", (0.0, 0.0), raising=False)
    S.url = f"http://127.0.0.1:{h.server_port}/z.zip"
    yield S
    h.shutdown()
    h.server_close()


def _entree(S, brut: bytes) -> dict:
    sha = hashlib.sha256(brut).hexdigest()
    return {"url": S.url, "taille": len(brut), "sha256": sha, "version": sha}


def _pose(d) -> bytes:
    return (packs.dossier(d, ID) / "pack_hd.cimes").read_bytes()


def _reste(d) -> list:
    return sorted(p.name for p in packs.racine_packs(d).iterdir())


def test_connexion_coupee_sans_erreur_reprend_seule(serveur, tmp_path):
    serveur.contenu = _zip(1)
    serveur.coupures = [100_000, 50_000, 0, 1]
    packs.installer(tmp_path, ID, _entree(serveur, serveur.contenu))
    assert _pose(tmp_path) == b"\x01" and serveur.requetes == [0, 100_000, 150_000, 150_000, 150_001]
    assert _reste(tmp_path) == [ID, ID + ".version"]


def test_connexion_morte_garde_le_partiel(serveur, tmp_path):
    serveur.contenu = _zip(1)
    serveur.coupures = [100_000] + [0] * 20
    e = _entree(serveur, serveur.contenu)
    with pytest.raises(OSError, match="reseau"):
        packs.installer(tmp_path, ID, e)
    assert packs.partiel(tmp_path, ID, e).stat().st_size == 100_000
    serveur.coupures, serveur.requetes[:] = [], []
    packs.installer(tmp_path, ID, e)
    assert serveur.requetes == [100_000] and packs.installe(tmp_path, ID)


def test_partiel_d_une_ancienne_version_jamais_complete(serveur, tmp_path):
    ancien = _zip(1)
    packs.racine_packs(tmp_path).mkdir(parents=True)
    packs.partiel(tmp_path, ID, _entree(serveur, ancien)).write_bytes(ancien[:200_000])
    packs.dossier(tmp_path, ID).with_name(ID + ".zip.part").write_bytes(ancien[:200_000])      # (lanceurs jusqu'à 0.2.31)
    serveur.contenu = _zip(2)
    packs.installer(tmp_path, ID, _entree(serveur, serveur.contenu))
    assert _pose(tmp_path) == b"\x02" and serveur.requetes == [0]
    assert _reste(tmp_path) == [ID, ID + ".version"]


@pytest.mark.parametrize("taille", [300_000, 310_000])
def test_liste_ancienne_relue(serveur, tmp_path, taille):
    """Lanceur ouvert avant la remise en ligne : la liste est relue avant de commencer, puis si elle change en route."""
    vieux = _entree(serveur, _zip(1))
    serveur.contenu = _zip(2, taille)
    neuf = _entree(serveur, serveur.contenu)
    packs.installer(tmp_path / "a", ID, vieux, relire=lambda: {ID: neuf})
    assert _pose(tmp_path / "a") == b"\x02" and serveur.requetes == [0]
    listes = [None, {ID: neuf}]
    packs.installer(tmp_path / "b", ID, vieux, relire=lambda: listes.pop(0))
    assert _pose(tmp_path / "b") == b"\x02" and packs.a_jour(tmp_path / "b", ID, neuf)


def test_fichier_abime_repris_une_fois(serveur, tmp_path):
    serveur.contenu = _zip(1)
    e = _entree(serveur, serveur.contenu)
    serveur.abimer = 1
    packs.installer(tmp_path / "a", ID, e, relire=lambda: {ID: e})
    assert packs.installe(tmp_path / "a", ID)
    serveur.abimer = 9
    with pytest.raises(ValueError, match="empreinte"):
        packs.installer(tmp_path / "b", ID, e, relire=lambda: {ID: e})
    assert serveur.abimer == 7 and "empreinte" in (tmp_path / "b" / "decors.log").read_text(encoding="utf-8")


def test_deux_lanceurs_ne_se_melangent_pas(serveur, tmp_path):
    serveur.contenu = _zip(1)
    e = _entree(serveur, serveur.contenu)
    with packs._seul(tmp_path):
        with pytest.raises(OSError, match="occupe"):
            packs.installer(tmp_path, ID, e)
    packs.installer(tmp_path, ID, e)
    assert packs.installe(tmp_path, ID)


def test_pose_empechee_garde_l_archive_et_l_ancien_decor(serveur, tmp_path, monkeypatch):
    serveur.contenu = _zip(1)
    packs.installer(tmp_path, ID, _entree(serveur, serveur.contenu))
    serveur.contenu = _zip(2)
    e = _entree(serveur, serveur.contenu)
    vrai = packs.Path.replace

    def refuse(self, cible):
        if self.name == ID + ".tmp":
            raise PermissionError("fichier utilisé")
        return vrai(self, cible)
    monkeypatch.setattr(packs.Path, "replace", refuse)
    with pytest.raises(OSError, match="pose"):
        packs.installer(tmp_path, ID, e)
    assert _pose(tmp_path) == b"\x01"
    monkeypatch.setattr(packs.Path, "replace", vrai)
    serveur.requetes.clear()
    packs.installer(tmp_path, ID, e)
    assert _pose(tmp_path) == b"\x02" and serveur.requetes == []


def test_annuler_pendant_l_attente(serveur, tmp_path, monkeypatch):
    monkeypatch.setattr(packs, "ATTENTES_REPRISE", (30.0,))
    serveur.contenu = _zip(1)
    serveur.coupures = [100_000]
    t = time.monotonic()
    with pytest.raises(packs.Arret):
        packs.installer(tmp_path, ID, _entree(serveur, serveur.contenu), arret=lambda: time.monotonic() - t > 0.5)
    assert time.monotonic() - t < 5


def test_reprise_plus_tard(serveur, tmp_path):
    """Pause, lanceur fermé, reprise un autre jour : la suite seulement est téléchargée."""
    serveur.contenu = _zip(1)
    e = _entree(serveur, serveur.contenu)
    serveur.coupures = [100_000, 0]
    with pytest.raises(packs.Arret):
        packs.installer(tmp_path, ID, e, arret=lambda: len(serveur.requetes) >= 2)
    assert packs.deja_recu(tmp_path, ID, e) == 100_000
    serveur.requetes.clear()
    serveur.coupures.clear()
    packs.installer(tmp_path, ID, e)
    assert serveur.requetes == [100_000] and packs.deja_recu(tmp_path, ID, e) == 0


@pytest.mark.parametrize("en_ligne, attendu", [("2020-01-01T00:00:00Z", [100_000]), ("2099-01-01T00:00:00Z", [0])])
def test_partiel_d_un_lanceur_ancien(serveur, tmp_path, en_ligne, attendu):
    """Commencé avant la 0.2.32 : repris s'il date d'après la mise en ligne de cette version, sinon recommencé."""
    serveur.contenu = _zip(1)
    e = dict(_entree(serveur, serveur.contenu), date=en_ligne)
    packs.racine_packs(tmp_path).mkdir(parents=True)
    packs.dossier(tmp_path, ID).with_name(ID + ".zip.part").write_bytes(serveur.contenu[:100_000])
    assert packs.deja_recu(tmp_path, ID, e) == attendu[0]
    packs.installer(tmp_path, ID, e)
    assert serveur.requetes == attendu and _reste(tmp_path) == [ID, ID + ".version"]
