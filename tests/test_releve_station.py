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
        {"type": "way", "id": 201, "nodes": [22, 23], "tags": {"piste:type": "downhill", "piste:difficulty": "freeride"},
         "geometry": [{"lat": 46.015, "lon": 6.003}, {"lat": 46.005, "lon": 6.003}]},
        # itinéraires : freeride balisé (nom et numéro), ancien tracé abandonné, tronçon sans nom d'une relation de piste
        {"type": "way", "id": 202, "nodes": [24, 25], "tags": {"piste:type": "downhill", "piste:difficulty": "freeride", "name": "Triftji",
                                                              "ref": "33"},
         "geometry": [{"lat": 46.015, "lon": 6.005}, {"lat": 46.010, "lon": 6.006}, {"lat": 46.005, "lon": 6.005}]},
        {"type": "way", "id": 203, "nodes": [26, 27], "tags": {"piste:type": "downhill", "piste:difficulty": "freeride", "name": "Stockhorn",
                                                              "abandoned": "yes"},
         "geometry": [{"lat": 46.015, "lon": 6.007}, {"lat": 46.005, "lon": 6.007}]},
        {"type": "way", "id": 204, "nodes": [28, 29], "tags": {"piste:type": "downhill", "piste:difficulty": "freeride"},
         "geometry": [{"lat": 46.015, "lon": 6.008}, {"lat": 46.005, "lon": 6.008}]},
        {"type": "relation", "id": 900, "tags": {"type": "route", "route": "piste", "name": "Grieschumme"},
         "members": [{"type": "way", "ref": 204, "role": ""}, {"type": "way", "ref": 200, "role": ""}]},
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

    # annexes du moteur 3D : la piste et les itinéraires balisés (pas le hors-piste), sa neige damée, le bâtiment bien formé
    pistes = json.loads((dossier / "moteur" / "pistes.json").read_text(encoding="utf-8"))
    assert [(q[0], q[1], len(q[2])) for q in pistes] == [("Grieschumme", 4, 4), ("La Combe", 2, 6), ("Triftji", 4, 6),
                                                           ("", 5, 6)], "le hors-piste sans numéro : haute montagne"
    assert json.loads((dossier / "haute_montagne.bilan").read_text(encoding="utf-8"))["bilan"]["traces"] == 1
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


def test_itineraires_balises_gardes_hors_piste_ecarte(tmp_path):
    """Freeride balisé (numéro ou relation route=piste) : itinéraire, couleur 4, tracé sans neige damée.
    Freeride sans rien, ou abandonné : écarté."""
    releve = _releve()
    osm = json.loads(_osm(tmp_path).read_text(encoding="utf-8"))
    repere = releve.Repere(46.01, 6.005)
    x0, z0, cote = -1500.0, -1500.0, 3000.0
    bilan = releve.annexes_moteur(osm, repere, tmp_path / "moteur", x0, z0, cote, cote)
    pistes = json.loads((tmp_path / "moteur" / "pistes.json").read_text(encoding="utf-8"))
    assert [(q[0], q[1]) for q in pistes] == [("Grieschumme", 4), ("La Combe", 2), ("Triftji", 4)]
    assert bilan["itineraires"] == 2 and bilan["pistes"] == 3
    # neige damée : la piste seule ; l'axe des itinéraires reste sans neige
    from PIL import Image
    masque = np.asarray(Image.open(tmp_path / "moteur" / "pistes_masque.png"))
    for q in pistes:
        x, z = q[2][2], q[2][3]                                          # deuxième point de l'axe
        px = masque[int((z - z0) * masque.shape[0] / cote), int((x - x0) * masque.shape[1] / cote)]
        assert (px > 0) == (q[1] != releve.ITINERAIRE), q[0]
    # un itinéraire relevé sans relation ni nom ni numéro n'est pas gardé
    assert not releve.itineraire({"piste:difficulty": "freeride"}, 1, {})
    assert releve.itineraire({"piste:difficulty": "freeride", "piste:ref": "7"}, 1, {})
    assert not releve.itineraire({"piste:difficulty": "freeride", "name": "X", "disused": "yes"}, 1, {})
    assert not releve.itineraire({"piste:difficulty": "freeride", "name": "X", "piste:grooming": "classic"}, 1, {})


def test_itineraire_numero_ou_relation_nom_seul_refuse():
    """Un nom seul ne fait plus un itinéraire (Vallée Blanche) ; un numéro, une relation de piste ou une inclusion
    du complément, si ; abandonnée ou désaffectée, jamais, même incluse."""
    releve = _releve()
    fr = {"piste:difficulty": "freeride"}
    assert not releve.itineraire({**fr, "name": "Vallée Blanche"}, 1, {})
    assert not releve.itineraire({**fr, "piste:name": "Envers du Plan"}, 1, {})
    assert releve.itineraire({**fr, "name": "Triftji", "ref": "33"}, 1, {})
    assert releve.itineraire({**fr, "piste:ref": "7"}, 1, {})
    assert releve.itineraire(fr, 1, {1: "Grieschumme"})
    assert releve.itineraire({**fr, "name": "Gazelle"}, 1, {}, frozenset({1}))
    assert not releve.itineraire({**fr, "name": "Gazelle"}, 2, {}, frozenset({1}))
    for hs in ({"abandoned": "yes"}, {"disused": "yes"}, {"abandoned": "abandoned"}, {"piste:abandoned": "yes"}):
        assert not releve.itineraire({**fr, "name": "Stockhorn", **hs}, 1, {}, frozenset({1})), hs


def test_complement_inclus_et_haute_montagne(tmp_path):
    """« itineraires_inclus » et « haute_montagne » du complément : identifiants justifiés dans « sources » ; une
    voie de haute montagne devient couleur 5 (tracé sans neige damée), une abandonnée reste écartée."""
    releve = _releve()
    assert releve.voies_du_complement(tmp_path / "absent.json") == {"itineraires_inclus": frozenset(), "haute_montagne": frozenset()}
    c = tmp_path / "c.json"
    c.write_text(json.dumps({"sources": "voie 201 : plan des pistes ; voie 203 : topo", "itineraires_inclus": [201],
                             "haute_montagne": [203]}), encoding="utf-8")
    assert releve.voies_du_complement(c) == {"itineraires_inclus": frozenset({201}), "haute_montagne": frozenset({203})}
    for mauvais in ({"sources": "voie 2011", "itineraires_inclus": [201]},          # sans source (2011 n'est pas 201)
                    {"sources": "201", "haute_montagne": ["201"]},                   # pas un entier
                    {"sources": "201", "itineraires_inclus": 201},                   # pas une liste
                    {"sources": "201", "itineraires_inclus": [201], "haute_montagne": [201]}):
        c.write_text(json.dumps(mauvais), encoding="utf-8")
        with pytest.raises(SystemExit):
            releve.voies_du_complement(c)
    osm = json.loads(_osm(tmp_path).read_text(encoding="utf-8"))
    repere = releve.Repere(46.01, 6.005)
    # 201 (freeride sans rien) incluse : itinéraire ; 203 (abandonnée) incluse : toujours écartée
    bilan = releve.annexes_moteur(osm, repere, tmp_path / "m1", -1500.0, -1500.0, 3000.0, 3000.0, frozenset({201, 203}))
    pistes = json.loads((tmp_path / "m1" / "pistes.json").read_text(encoding="utf-8"))
    assert sorted((q[0], q[1]) for q in pistes) == [("", 4), ("Grieschumme", 4), ("La Combe", 2), ("Triftji", 4)]
    assert bilan["itineraires"] == 3 and bilan["haute_montagne"] == 0
    # haute montagne : 201 en couleur 5 ; 203 abandonnée, écartée même là
    bilan = releve.annexes_moteur(osm, repere, tmp_path / "m2", -1500.0, -1500.0, 3000.0, 3000.0,
                                  haute_montagne=frozenset({201, 203}))
    pistes = json.loads((tmp_path / "m2" / "pistes.json").read_text(encoding="utf-8"))
    assert sorted((q[0], q[1]) for q in pistes) == [("", 5), ("Grieschumme", 4), ("La Combe", 2), ("Triftji", 4)]
    assert bilan["itineraires"] == 2 and bilan["haute_montagne"] == 1
    from PIL import Image
    masque = np.asarray(Image.open(tmp_path / "m2" / "pistes_masque.png"))
    hm = next(q for q in pistes if q[1] == 5)
    x, z = hm[2][0], (hm[2][1] + hm[2][3]) / 2
    assert masque[int((z + 1500.0) * masque.shape[0] / 3000.0), int((x + 1500.0) * masque.shape[1] / 3000.0)] == 0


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


def test_relief_lointain_lacs_remontes_au_niveau_de_l_eau(tmp_path):
    """relief_lointain.py --eau : dans l'emprise d'un lac d'OpenStreetMap, le fond relevé remonte au niveau de l'eau
    (« ele » du lac s'il s'accorde avec la rive, sinon le bas de la rive), jamais abaissé ; île et rive intactes."""
    pytest.importorskip("PIL", reason="l'emprise des lacs demande Pillow (outil hors du jeu)")
    spec = importlib.util.spec_from_file_location("relief_lointain", RACINE / "outils" / "relief_lointain.py")
    outil = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(outil)
    repere = outil.Repere(46.0, 7.0)

    def geo(points):
        return [dict(zip(("lat", "lon"), repere.geo(x, z))) for x, z in points]

    carre = [(2000.0, 2000.0), (8000.0, 2000.0), (8000.0, 8000.0), (2000.0, 8000.0)]
    ile = [(4000.0, 4000.0), (5000.0, 4000.0), (5000.0, 5000.0), (4000.0, 5000.0), (4000.0, 4000.0)]
    reponse = {"elements": [
        # relation en deux tronçons à recoudre, avec une île ; « ele » accordé à la rive
        {"type": "relation", "id": 1, "tags": {"natural": "water", "water": "lake", "ele": "372"}, "members": [
            {"type": "way", "role": "outer", "geometry": geo(carre[:3])},
            {"type": "way", "role": "outer", "geometry": geo([carre[0], carre[3], carre[2]])},
            {"type": "way", "role": "inner", "geometry": geo(ile)}]},
        # trop petit : laissé
        {"type": "way", "id": 2, "tags": {"natural": "water", "water": "lake"},
         "geometry": geo([(9000.0, 9000.0), (9300.0, 9000.0), (9300.0, 9300.0), (9000.0, 9000.0)])}]}
    fichier = tmp_path / "eau.json"
    fichier.write_text(json.dumps(reponse))
    xs = np.arange(51) * 200.0
    lacs = outil.lacs_osm(repere, 0.0, 0.0, 10000.0, 10000.0, str(fichier), None)
    assert [lac["id"] for lac in lacs] == ["relation/1"] and abs(lacs[0]["surface"] - 35e6) < 1e4
    # terrain à 372 m, cuvette de 150 m sous le lac, île à 380 m
    gx, gz = np.meshgrid(xs, xs)
    h = np.full((51, 51), 372.0, dtype="<f4")
    dans = (gx > 2000) & (gx < 8000) & (gz > 2000) & (gz < 8000)
    h[dans] = 222.0
    sur_ile = (gx >= 4000) & (gx <= 5000) & (gz >= 4000) & (gz <= 5000)
    h[sur_ile] = 380.0
    h[0, 0] = 100.0                                   # creux hors du lac : laissé
    outil.niveaux_eau(lacs, h, xs, xs, 200.0)
    assert lacs[0]["niveau"] == 372.0 and lacs[0]["source"] == "ele"
    faits = outil.remonter_eau(lacs, h, xs, xs, 200.0)
    assert faits[0]["creux_max"] == 150.0 and faits[0]["noeuds"] > 700
    assert h[dans & ~sur_ile].min() == 372.0 and h[sur_ile].min() == 380.0 and h[0, 0] == 100.0 and h.max() == 380.0
    # « ele » aberrant : le bas de la rive relevée
    lacs[0]["ele"] = 900.0
    outil.niveaux_eau(lacs, h, xs, xs, 200.0)
    assert lacs[0]["source"] == "rive" and abs(lacs[0]["niveau"] - 372.0) < 0.5
