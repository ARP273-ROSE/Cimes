"""Le lanceur et le cœur : un paquet n'est accepté que s'il est authentique, de bout en bout.

Ces tests passent par le vrai outil `cimes` (le même cœur que le moteur 3D) et par le pont
du lanceur : ce qu'ils refusent ici, l'utilisateur ne peut pas le lancer.
"""
import json
import shutil
import subprocess

import pytest

from cimes_lanceur import coeur

pytestmark = pytest.mark.usefixtures("besoin_outil")


def test_demo_authentique(demo):
    s = coeur.verifier(demo)
    assert s.ok and s.signe and s.identifiant == "demo"
    assert s.lignes == 12 and s.vehicules > 100 and s.pylones > 20
    assert s.nom["fr"] and s.nom["en"] and s.relief["nx"] == 513
    assert s.refusees == []


@pytest.mark.parametrize("position", [9, 13, 40, 300, -70000, -1])
def test_un_octet_change_suffit_a_faire_refuser(demo, position):
    octets = bytearray(demo.read_bytes())
    octets[position] ^= 0x20
    demo.write_bytes(octets)
    s = coeur.verifier(demo)
    assert not s.ok and s.code in {"signature", "empreinte", "format", "tronque", "non_signe", "limite", "json", "valeur"}


def test_paquet_tronque_ou_rallonge(demo):
    octets = demo.read_bytes()
    demo.write_bytes(octets[: len(octets) // 2])
    assert coeur.verifier(demo).code == "tronque"
    demo.write_bytes(octets + b"x")
    assert coeur.verifier(demo).code == "format"


def test_non_signe_refuse_sauf_developpement(tmp_path, besoin_outil):
    paquet = tmp_path / "local.cimes"
    subprocess.run([str(besoin_outil), "demo", str(paquet), "--cote", "65", "--lignes", "2"],
                   check=True, capture_output=True, timeout=120)
    assert coeur.verifier(paquet).code == "non_signe"
    s = coeur.verifier(paquet, developpement=True)
    assert s.ok and not s.signe


def test_signe_par_une_autre_cle_refuse_meme_en_developpement(tmp_path, besoin_outil):
    cle, paquet = tmp_path / "autre.cle", tmp_path / "pirate.cimes"
    subprocess.run([str(besoin_outil), "cle", "generer", str(cle)], check=True, capture_output=True, timeout=60)
    subprocess.run([str(besoin_outil), "demo", str(paquet), "--cote", "65", "--lignes", "2", "--cle", str(cle)],
                   check=True, capture_output=True, timeout=120)
    assert coeur.verifier(paquet).code == "signature"
    assert coeur.verifier(paquet, developpement=True).code == "signature"


def test_cle_privee_jamais_ecrasee_et_protegee(tmp_path, besoin_outil):
    cle = tmp_path / "essai.cle"
    subprocess.run([str(besoin_outil), "cle", "generer", str(cle)], check=True, capture_output=True, timeout=60)
    contenu = cle.read_bytes()
    encore = subprocess.run([str(besoin_outil), "cle", "generer", str(cle)], capture_output=True, timeout=60)
    assert encore.returncode != 0 and cle.read_bytes() == contenu
    import os
    import stat
    if os.name == "posix":
        assert stat.S_IMODE(cle.stat().st_mode) == 0o600


def test_fichier_quelconque_et_absent(tmp_path):
    faux = tmp_path / "faux.cimes"
    faux.write_bytes(b"ceci n'est pas un paquet" * 100)
    assert coeur.verifier(faux).code == "format"
    assert coeur.verifier(tmp_path / "absent.cimes").code == "es"
    vide = tmp_path / "vide.cimes"
    vide.write_bytes(b"")
    assert coeur.verifier(vide).code == "tronque"


def test_nom_de_fichier_piege(tmp_path, demo):
    """Un nom qui ressemble à une option ne doit pas en devenir une."""
    piege = tmp_path / "--dev"
    shutil.copyfile(demo, piege)
    assert coeur.verifier(piege).ok
    non_signe = tmp_path / "--cle-publique"
    non_signe.write_bytes(b"x")
    assert coeur.verifier(non_signe).code in {"format", "tronque"}


def test_sortie_de_l_outil_toujours_du_json(besoin_outil, tmp_path):
    for arguments in (["hote"], ["version"], ["paquet", "verifier", str(tmp_path / "rien")]):
        fait = subprocess.run([str(besoin_outil), *arguments], capture_output=True, timeout=60)
        assert isinstance(json.loads(fait.stdout), dict), arguments
    mauvais = subprocess.run([str(besoin_outil), "commande-inconnue"], capture_output=True, timeout=60)
    assert mauvais.returncode == 2 and mauvais.stdout == b""


def test_profil_machine():
    p = coeur.profil_machine()
    assert p["hote"]["fils_disponibles"] >= 1 and p["reglage"]["fils_calcul"] >= 1
    assert p["reglage"]["classe"] in (0, 1, 2)


def test_lister_sans_doublon(tmp_path, demo):
    a, b = tmp_path / "a", tmp_path / "b"
    a.mkdir(), b.mkdir()
    shutil.copyfile(demo, a / "x.cimes")
    shutil.copyfile(demo, b / "x.cimes")
    shutil.copyfile(demo, b / "y.cimes")
    (b / "note.txt").write_text("rien")
    assert [p.parent.name + "/" + p.name for p in coeur.lister([a, b, tmp_path / "absent"])] == ["a/x.cimes", "b/y.cimes"]


def test_commande_du_moteur_sans_interpreteur(demo, monkeypatch):
    monkeypatch.setattr(coeur, "trouver_moteur", lambda: ["/chemin/moteur"])
    commande = coeur.commande_moteur(demo, "en")
    assert commande[0] == "/chemin/moteur" and commande[1] == "--fullscreen" and commande[2] == "--"
    assert commande[3] == f"--station={demo.resolve()}" and commande[4] == "--langue=en"
    assert "--dev" not in commande
    monkeypatch.setattr(coeur, "trouver_moteur", lambda: None)
    assert coeur.commande_moteur(demo, "fr") is None
