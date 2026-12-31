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


def test_tous_les_scripts_se_chargent():
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/banc_charge.gd"],
                          capture_output=True, text=True, timeout=300)
    assert "BANC_CHARGE OK" in fait.stdout, fait.stdout[-2000:] + fait.stderr[-2000:]


def test_station_authentique(demo):
    code, verdict = porte(f"--station={demo}")
    assert code == 0 and verdict == {"ok": True, "station": "demo", "signe": True, "lignes": 12, "fils": verdict["fils"],
                                     "moteur_3d": True, "donnees_3d_deduites": True, "lignes_3d": 12,
                                     "deduction_ms": verdict["deduction_ms"]}
    assert isinstance(verdict["deduction_ms"], int) and verdict["deduction_ms"] >= 0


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


def test_donnees_du_moteur_mal_formees_refusees(tmp_path):
    """Un paquet valide dont les données destinées au moteur ne suivent pas leur schéma est refusé en entier."""
    from conftest import outil
    if outil() is None:
        pytest.skip("outil cimes non compilé")
    base, dossier = tmp_path / "base.cimes", tmp_path / "moteur"
    dossier.mkdir()
    subprocess.run([str(outil()), "demo", str(base), "--cote", "65", "--lignes", "2"], check=True, capture_output=True, timeout=120)

    def joint(contenu: str) -> Path:
        (dossier / "domaine.json").write_text(contenu, encoding="utf-8")
        sortie = tmp_path / "joint.cimes"
        subprocess.run([str(outil()), "paquet", "joindre", str(base), str(sortie), "--moteur", str(dossier), "--dev"],
                       check=True, capture_output=True, timeout=120)
        return sortie

    assert porte(f"--station={joint('{"tables": {"AVANCES_AVAL": {"x": "trop"}}}')}", "--dev") == (3, {"ok": False, "code": "donnees_moteur"})
    assert porte(f"--station={joint('pas du json')}", "--dev") == (3, {"ok": False, "code": "donnees_moteur"})
    code, verdict = porte(f"--station={joint('{"tables": {"AVANCES_AVAL": {"x": 12.5}}}')}", "--dev")
    assert code == 0 and verdict["ok"] is True


def test_pack_haute_definition_signe_ou_ecarte(tmp_path):
    """Le pack de gros fichiers n'est admis que si son bordereau signé reconnaît chaque fichier ; sinon le jeu
    démarre sans lui."""
    from conftest import outil
    if outil() is None:
        pytest.skip("outil cimes non compilé")
    station, pack = tmp_path / "local.cimes", tmp_path / "pack"
    pack.mkdir()
    subprocess.run([str(outil()), "demo", str(station), "--cote", "65", "--lignes", "2"], check=True, capture_output=True, timeout=120)
    (pack / "relief.pnhd").write_bytes(bytes(range(256)) * 400)
    options = (f"--station={station}", "--dev", f"--pack-hd={pack}")
    # sans bordereau : écarté
    code, verdict = porte(*options)
    assert code == 0 and verdict["ok"] is True and verdict["pack_hd"]["ok"] is False
    subprocess.run([str(outil()), "pack", "signer", str(pack), str(pack / "pack_hd.cimes"), "--station", str(station), "--dev"],
                   check=True, capture_output=True, timeout=120)
    code, verdict = porte(*options)
    assert code == 0 and verdict["pack_hd"]["ok"] is True
    # un octet changé dans le gros fichier, même taille : écarté, le jeu continue
    octets = bytearray((pack / "relief.pnhd").read_bytes())
    octets[50_000] ^= 0x01
    (pack / "relief.pnhd").write_bytes(octets)
    code, verdict = porte(*options)
    assert code == 0 and verdict["ok"] is True and verdict["pack_hd"] == {"ok": False, "code": "empreinte", "ms": verdict["pack_hd"]["ms"]}
    # bordereau non signé refusé hors du mode développement
    assert porte(f"--station={station}", f"--pack-hd={pack}")[1] == {"ok": False, "code": "non_signe"}


def test_station_a_moitie_decrite_refusee_proprement(demo, tmp_path):
    """Une station qui porte des données pour le moteur 3D, mais pas toutes (ici : ses exceptions sans ses lignes
    ni son relief), passe la porte mais le jeu ne se lance pas dessus : code 4, ce qui manque est dit, sans erreur
    de script. Rien n'est déduit du cœur dans ce cas : on ne mélange pas données fournies et données déduites."""
    donnees = tmp_path / "moteur"
    donnees.mkdir()
    (donnees / "domaine.json").write_text('{"tables": {}}', encoding="utf-8")
    moitie = tmp_path / "moitie.cimes"
    outil = next(c for c in (RACINE / "target" / "release" / "cimes", RACINE / "target" / "debug" / "cimes") if c.exists())
    subprocess.run([str(outil), "paquet", "joindre", str(demo), str(moitie), "--moteur", str(donnees), "--dev"],
                   check=True, capture_output=True)
    code, verdict = porte(f"--station={moitie}", "--dev")
    assert code == 0 and verdict["ok"] is True and verdict["moteur_3d"] is False and "donnees_3d_deduites" not in verdict
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "--", f"--station={moitie}", "--dev",
                           "--depart=domaine"], capture_output=True, text=True, timeout=300)
    assert fait.returncode == 4
    assert '"code":"station_sans_3d"' in fait.stdout and "SCRIPT ERROR" not in fait.stdout + fait.stderr


@pytest.mark.parametrize("option, attendu", [("--sans-funiculaire", "absent"), ("--avec", "construit")])
def test_depart_a_ski_avec_et_sans_funiculaire(option, attendu):
    """Le jeu démarre à ski et tourne trente secondes sans erreur de script, que la station ait un funiculaire ou
    non (sans lui : rien de lui n'est construit, on arrive au pied de la première remontée)."""
    fait = subprocess.run([GODOT, "--headless", "--fixed-fps", "60", "--path", str(MOTEUR), "-s", "res://cimes/banc_depart.gd",
                           "--", "--mode=normal", "--depart=domaine", "--heure-jeu=2026-02-15T11:00", option],
                          capture_output=True, text=True, timeout=600)
    sortie = fait.stdout + fait.stderr
    assert fait.returncode == 0 and "DEPART_DOMAINE OK" in sortie and f"funiculaire {attendu}" in sortie, sortie[-1500:]
    assert "SCRIPT ERROR" not in sortie, [l for l in sortie.splitlines() if "SCRIPT ERROR" in l][:5]


def test_doigts_sans_funiculaire():
    """Doigts posés et glissés sur l'écran d'une station sans funiculaire : aucune erreur de script. Les boutons retirés
    avec le funiculaire restaient dans la liste des boutons ; le premier doigt lisait l'un d'eux, libéré — erreur ici,
    plantage 0xC0000005 dans la version publiée (0.2.8 à 0.2.11, reproduit le 11/12/2026)."""
    fait = subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/banc_entrees.gd", "--",
                           "--mode=normal", "--depart=domaine", "--sans-funiculaire", "--duree=12", "--tactile"],
                          capture_output=True, text=True, timeout=600)
    sortie = fait.stdout + fait.stderr
    assert "BANC_ENTREES fin" in sortie, sortie[-1500:]
    assert "SCRIPT ERROR" not in sortie, [l for l in sortie.splitlines() if "SCRIPT ERROR" in l][:5]


def test_station_du_coeur_seul_jouable(demo):
    """La station de démonstration ne porte rien pour le moteur 3D : la porte déduit relief, lignes et teinte du sol
    de ce que le cœur a vérifié, et le jeu y démarre à ski, sans funiculaire, trente secondes sans erreur."""
    fait = subprocess.run([GODOT, "--headless", "--fixed-fps", "60", "--path", str(MOTEUR), "-s", "res://cimes/banc_depart.gd",
                           "--", "--mode=normal", "--depart=domaine", "--heure-jeu=2026-02-15T11:00", f"--station={demo}"],
                          capture_output=True, text=True, timeout=600)
    sortie = fait.stdout + fait.stderr
    assert fait.returncode == 0 and "DEPART_DOMAINE OK" in sortie and "funiculaire absent" in sortie, sortie[-1500:]
    assert '"donnees_3d_deduites":true' in sortie and "SCRIPT ERROR" not in sortie


def test_copie_posee_identique_a_la_source():
    """moteur/cimes/ ne se retouche pas : il se repose depuis moteur_cimes/."""
    for script in (RACINE / "moteur_cimes").glob("*.gd"):
        assert (MOTEUR / "cimes" / script.name).read_bytes() == script.read_bytes(), script.name
    assert 'CimesPorte="*res://cimes/porte.gd"' in (MOTEUR / "project.godot").read_text(encoding="utf-8")
    assert (MOTEUR / "ORIGINE").read_text().startswith("commit ")


def cuire(station, sortie, *options: str) -> int:
    return subprocess.run([GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/cuire_web.gd", "--",
                           f"--station={station}", f"--sortie={sortie}", *options],
                          capture_output=True, text=True, timeout=300).returncode


def test_station_cuite_pour_le_web(demo, tmp_path):
    """La station cuite pour la page web s'ouvre, et un seul bit changé la fait refuser."""
    cuite = tmp_path / "demo.cuit"
    assert cuire(demo, cuite) == 0
    code, verdict = porte(f"--station-cuite={cuite}")
    assert code == 0 and verdict == {"ok": True, "station": "demo", "cuite": True, "signe": True, "lignes": 12,
                                     "moteur_3d": True}
    octets = bytearray(cuite.read_bytes())
    for place in (-100, 20, 50, 90, 200):         # un fichier, l'empreinte du sommaire, puis le sommaire
        abime = bytearray(octets)
        abime[place] ^= 0x01
        cuite.write_bytes(abime)
        code, verdict = porte(f"--station-cuite={cuite}")
        assert code == 3 and verdict["ok"] is False
    cuite.write_bytes(octets[:-1])                # tronquée
    assert porte(f"--station-cuite={cuite}")[0] == 3
    cuite.write_bytes(octets + b"x")              # octets en trop
    assert porte(f"--station-cuite={cuite}")[0] == 3


def test_station_falsifiee_jamais_cuite(demo, tmp_path):
    octets = bytearray(demo.read_bytes())
    octets[-9000] ^= 0x01
    demo.write_bytes(octets)
    cuite = tmp_path / "demo.cuit"
    assert cuire(demo, cuite) == 3 and not cuite.exists()


def test_anneau_lointain_a_deux_mailles(demo, tmp_path):
    """Relevé lointain « net » avec un relevé fin (outils/relief_lointain.py --net --fin) : la porte déduit un anneau
    fin près du relief détaillé et une couronne grossière au-delà, posée sur ses nœuds ; sans le relevé fin, l'anneau
    net reste seul (comportement inchangé)."""
    np = pytest.importorskip("numpy")
    dossier = tmp_path / "moteur"
    dossier.mkdir()

    def releve(nom: str, x0: float, nx: int, pas: float, **tete) -> None:
        xs = x0 + np.arange(nx) * pas
        h = (1500.0 + 0.01 * xs[None, :] + 0.02 * xs[:, None]).astype("<f4")      # plan incliné
        (dossier / (nom + ".f32")).write_bytes(h.tobytes())
        (dossier / (nom + ".json")).write_text(json.dumps(dict({"nx": nx, "nz": nx, "x0": x0, "z0": x0, "pas": pas}, **tete)))

    releve("relief_lointain", -40000.0, 401, 200.0, pas_moteur=200.0)

    def joint(nom: str) -> dict:
        sortie = tmp_path / nom
        subprocess.run([str(next(c for c in (RACINE / "target" / "release" / "cimes", RACINE / "target" / "debug" / "cimes")
                                 if c.exists())), "paquet", "joindre", str(demo), str(sortie), "--moteur", str(dossier), "--dev"],
                       check=True, capture_output=True, timeout=120)
        code, verdict = porte(f"--station={sortie}", "--dev")
        assert code == 0 and verdict["ok"] is True and verdict["moteur_3d"] is True
        return verdict

    seul = joint("net.cimes")
    assert "couronne" not in seul["lointain"] and seul["lointain"]["pas"] == 200.0
    releve("relief_lointain_fin", -10000.0, 401, 50.0)
    deux = joint("deux.cimes")
    assert deux["lointain"]["pas"] == 50.0 and deux["lointain"]["couronne"]["pas"] == 200.0
    assert deux["lointain"]["couronne"]["n"] > (deux["lointain"]["n"] - 1) // 4 + 1
