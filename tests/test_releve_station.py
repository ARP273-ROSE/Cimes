"""Une station quelconque par la méthode : relevé (sans réseau ici) → dossier → paquet → vérification."""
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy", reason="le relevé d'une station demande numpy (outil hors du jeu)")

RACINE = Path(__file__).resolve().parent.parent


def _releve():
    spec = importlib.util.spec_from_file_location("releve_station", RACINE / "outils" / "releve_station.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _osm(tmp_path: Path) -> Path:
    """Deux remontées et de quoi les écarter : un genre inconnu, une voie trop courte, une hors emprise."""
    noeuds = {1: (46.005, 6.000), 2: (46.010, 6.000), 3: (46.015, 6.000),      # télésiège, du sud (bas) au nord (haut)
              4: (46.012, 6.004), 5: (46.008, 6.004),                           # téléski tracé du haut vers le bas
              6: (46.010, 6.010), 7: (46.0101, 6.010),                          # trop court
              8: (46.300, 6.000), 9: (46.310, 6.000)}                           # hors du relief
    elements = [{"type": "node", "id": i, "lat": la, "lon": lo} for i, (la, lo) in noeuds.items()]
    elements[1]["tags"] = {"aerialway": "pylon"}
    elements += [
        {"type": "way", "id": 100, "nodes": [1, 2, 3], "tags": {"aerialway": "chair_lift", "name": "Grand Crêt",
                                                              "aerialway:occupancy": "6", "aerialway:capacity": "2400"}},
        {"type": "way", "id": 101, "nodes": [4, 5], "tags": {"aerialway": "platter", "name": "École\x07"}},
        {"type": "way", "id": 102, "nodes": [6, 7], "tags": {"aerialway": "platter", "name": "Court"}},
        {"type": "way", "id": 103, "nodes": [8, 9], "tags": {"aerialway": "gondola", "name": "Loin"}},
        {"type": "way", "id": 200, "nodes": [20, 21], "tags": {"piste:type": "downhill", "piste:difficulty": "intermediate", "name": "La Combe"},
         "geometry": [{"lat": 46.015, "lon": 6.001}, {"lat": 46.010, "lon": 6.002}, {"lat": 46.005, "lon": 6.001}]},
        {"type": "way", "id": 201, "nodes": [22, 23], "tags": {"piste:type": "downhill", "piste:difficulty": "freeride", "name": "Hors piste"},
         "geometry": [{"lat": 46.015, "lon": 6.003}, {"lat": 46.005, "lon": 6.003}]},
        {"type": "way", "id": 300, "tags": {"building": "yes"}, "bounds": {"minlat": 46.0050, "minlon": 6.0050, "maxlat": 46.0053, "maxlon": 6.0054}},
        {"type": "way", "id": 301, "tags": {"building": "yes"}, "bounds": {"minlat": "x"}},
        {"type": "way", "id": 104, "nodes": [1, 2], "tags": {"aerialway": "canopy", "name": "Autre"}},
    ]
    f = tmp_path / "osm.json"
    f.write_text(json.dumps({"elements": elements}), encoding="utf-8")
    return f


def test_releve_puis_paquet(tmp_path, monkeypatch, capsys, besoin_outil):
    releve = _releve()

    def pente(sud, ouest, nord, est, pas_lat, pas_lon):          # relief qui monte vers le nord
        n_lat = int(np.ceil((nord - sud) / pas_lat)) + 1
        n_lon = int(np.ceil((est - ouest) / pas_lon)) + 1
        lats = nord - np.arange(n_lat) * pas_lat
        return (1500.0 + (lats - 46.0) * 20000.0)[:, None].repeat(n_lon, 1).astype(np.float32)

    monkeypatch.setattr(releve, "relief_ign", pente)
    monkeypatch.setattr(releve, "chercher", lambda *a, **k: pytest.fail("le relevé ne doit pas toucher au réseau ici"))
    dossier = tmp_path / "releve"
    monkeypatch.setattr(sys, "argv", ["releve_station.py", "--id", "essai-crete", "--nom", "Essai", "--pays", "FR",
                                      "--emprise", "46.0,5.99,46.02,6.02", "--osm", str(_osm(tmp_path)), str(dossier)])
    assert releve.main() == 0
    sortie = capsys.readouterr().out
    lignes = {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in dossier.glob("*.json") if p.stem != "station"}
    assert set(lignes) == {"tsd6_grand_cret", "tk_ecole"}
    siege, perche = lignes["tsd6_grand_cret"], lignes["tk_ecole"]
    assert siege["famille"] == "telesiege_debrayable" and siege["places"] == 6 and siege["espacement"] == 45.0
    assert siege["aval"][0] < siege["amont"][0] and len(siege["pylones"]) == 1          # pylône relevé, projeté sur l'axe
    assert abs(siege["profil"][-1][1] - 200.0) < 2.0 and abs(siege["profil"][-1][0] - 1113.2) < 1.0
    assert perche["aval"][0] < perche["amont"][0], "une remontée tracée à l'envers est remise dans le sens de la montée"
    assert perche["nom"] == "École" and "position des pylônes" in perche["estime"]
    assert "Court" in sortie and "hors du relief" in sortie and "canopy" in sortie

    # annexes du moteur 3D : la piste balisée (pas l'itinéraire hors piste), sa neige damée, le bâtiment bien formé
    pistes = json.loads((dossier / "moteur" / "pistes.json").read_text(encoding="utf-8"))
    assert [(q[0], q[1], len(q[2])) for q in pistes] == [("La Combe", 2, 6)]
    assert (dossier / "moteur" / "pistes_masque.png").stat().st_size > 100
    assert (dossier / "moteur" / "bati.bin").stat().st_size == 6

    grille = json.loads((dossier / "relief.grille").read_text(encoding="utf-8"))
    assert grille["pas"] == 25.0 and grille["nx"] >= 2 and grille["nz"] >= 2
    commande = sortie.strip().splitlines()[-1].split()
    assert commande[:2] == ["cimes", "importer"]
    paquet = tmp_path / "essai.cimes"
    assert commande[6] == "--moteur"
    fait = subprocess.run([str(besoin_outil), "importer", str(dossier), str(paquet), "--relief", commande[5], "--moteur", commande[7]],
                          capture_output=True, text=True, timeout=120)
    assert fait.returncode == 0, fait.stderr
    resume = json.loads(fait.stdout)
    assert resume["lignes"] == 2 and resume["moteur"] == 3
    verif = subprocess.run([str(besoin_outil), "paquet", "verifier", str(paquet), "--dev"], capture_output=True, text=True, timeout=60)
    assert verif.returncode == 0 and "essai-crete" in verif.stdout


def test_releve_refuse_les_entrees_douteuses(tmp_path, monkeypatch):
    releve = _releve()
    monkeypatch.setattr(releve, "chercher", lambda *a, **k: pytest.fail("aucun appel au réseau attendu"))
    for options in (["--id", "Mauvais Id"], ["--id", "ok", "--emprise", "46.0,6.0,45.0,7.0"], ["--id", "ok", "--emprise", "40,0,46,9"]):
        base = {"--id": "ok", "--nom": "x", "--pays": "FR", "--emprise": "46.0,5.99,46.02,6.02"}
        base.update(dict(zip(options[::2], options[1::2])))
        monkeypatch.setattr(sys, "argv", ["releve_station.py", *[v for kv in base.items() for v in kv], str(tmp_path / "d")])
        with pytest.raises(SystemExit):
            releve.main()
    with pytest.raises(SystemExit):
        _releve().chercher("http://exemple.org/")


def test_relief_recale_sur_le_releve_au_metre(tmp_path):
    """Le relief à 25 m prend le sol du pack haute définition là où il existe, et s'y raccorde sans marche ailleurs."""
    pytest.importorskip("scipy", reason="le recalage du relief demande scipy (outil hors du jeu)")
    module = _releve()
    nz, nx = 161, 81                                   # (4 001 × 2 001 nœuds au mètre : deux tuiles l'une sous l'autre)
    grossier = np.full((nz, nx), 2000.0, "<f4")
    tuiles = tmp_path / "mnt"
    tuiles.mkdir()
    vrai = np.full((2000, 2000), 2040.0, "<f4")        # (le relevé au mètre : 40 m plus haut, sur la moitié nord)
    vrai[500:503, 500:503] = 300.0                     # (retour parasite du LiDAR : ne doit pas peser)
    vrai[:, 1990:] = np.nan
    vrai.tofile(tuiles / "00000_00000.bin")
    relief, bilan = module.recaler_sur_hd(grossier, tuiles)
    assert relief.dtype == np.dtype("<f4") and relief.shape == (nz, nx)
    assert abs(float(relief[20, 20]) - 2040.0) < 0.01 and abs(float(relief[40, 40]) - 2040.0) < 0.01
    assert 30.0 < bilan["couvert_pct"] < 60.0 and bilan["ecart_type_m"] < 1.0
    # au sud de la couverture : la correction s'éteint avec la distance, sans saut d'un nœud au suivant
    colonne = relief[:, 40].astype(float)
    assert float(np.abs(np.diff(colonne)).max()) < 3.0
    assert abs(colonne[-1] - 2000.0) < 1.0 and colonne[85] > 2030.0
    with pytest.raises(SystemExit):
        module.recaler_sur_hd(grossier, tmp_path / "vide")
