"""Les trains dans le moteur 3D : annexe contrôlée ligne par ligne, horaire tenu, croisements sur évitement."""
import json
import math
import shutil
import subprocess
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
GODOT = shutil.which("godot") or shutil.which("godot4")
pytestmark = pytest.mark.skipif(not GODOT or not (MOTEUR / ".godot").is_dir() or not (MOTEUR / "cimes" / "essai_trains.gd").is_file(),
                                reason="Godot, l'import du moteur ou l'essai des trains absents")


def essai(tmp_path, trains, edifices=None) -> list:
    annexe = tmp_path / "trains.json"
    annexe.write_text(json.dumps({"trains": trains}) if not isinstance(trains, str) else trains, encoding="utf-8")
    commande = [GODOT, "--headless", "--path", str(MOTEUR), "-s", "res://cimes/essai_trains.gd", "--", f"--trains={annexe}"]
    if edifices is not None:
        (tmp_path / "edifices.json").write_text(json.dumps(edifices) if not isinstance(edifices, str) else edifices, encoding="utf-8")
        commande.append(f"--edifices={tmp_path / 'edifices.json'}")
    fait = subprocess.run(commande, capture_output=True, text=True, timeout=300)
    marque = "CIMES_ESSAI_TRAINS " if edifices is None else "CIMES_EDIFICES "
    lignes = [l for l in fait.stdout.splitlines() if l.startswith(marque)]
    if edifices is not None and not lignes:
        return []
    assert lignes, fait.stdout[-2000:] + fait.stderr[-2000:]
    return json.loads(lignes[-1][len(marque):])


def voie(longueur: float, pente: float = 0.15) -> list:
    """Voie en S de `longueur` m (points tous les 20 m) qui monte à `pente`."""
    return [[round(300.0 * math.sin(d / 900.0), 2), round(-d, 2), round(1600.0 + pente * d, 2)] for d in range(0, int(longueur) + 1, 20)]


def test_ligne_a_cremaillere(tmp_path):
    bilan = essai(tmp_path, [{
        "cle": "crem_essai", "nom": "Train d'essai", "cremaillere": "abt", "ecartement": 1000, "trace": voie(9000.0),
        "arrets": [{"nom": "Bas", "d": 0.0}, {"nom": "Milieu", "d": 3100.0}, {"nom": "Alpage", "d": 6400.0}],
        "tunnels": [[1500.0, 1800.0]], "ponts": [[4000.0, 4080.0]]}])
    assert len(bilan) == 1
    b = bilan[0]
    assert b["cle"] == "crem_essai" and b["cremaillere"] is True
    assert 9200.0 < b["longueur"] < 9300.0            # (la voie en S : plus longue que sa projection)
    assert b["arrets"] == 4                             # (les trois du relevé, et le bout du haut, qui n'en avait pas)
    assert b["rames"] >= 3 and b["evitements"] >= 2 and b["voitures"] == 2 * b["rames"]
    assert b["hors"] is False and b["conflit"] == "" and 7.0 < b["v_max"] <= 7.6
    assert b["maillages"] >= 45                         # (un morceau de voie par 200 m, les évitements, les piles)


def test_arret_ferme_et_arret_en_caverne(tmp_path):
    """Un arrêt fermé n'est plus à l'horaire ; un arrêt en tunnel décrit en « caverne » est dessiné en salle (champs
    bornés : une hauteur absurde est remplacée par la valeur par défaut), un arrêt à l'air libre ne l'est pas."""
    bilan = essai(tmp_path, [{
        "cle": "crem_essai", "nom": "Train d'essai", "cremaillere": "strub", "ecartement": 1000, "trace": voie(9000.0),
        "arrets": [{"nom": "Bas", "d": 0.0}, {"nom": "Fenêtre", "d": 1650.0, "desservi": False},
                   {"nom": "Salle", "d": 3100.0, "caverne": {"voies": 2, "cote": 1, "largeur_quai": 5.0, "hauteur": 900.0, "issue": [-15.0, -11.0],
                                                             "baies": {"n": 3, "largeur": 4.0, "profondeur": [12.0, 14.0, 12.0]}}},
                   {"nom": "Alpage", "d": 6400.0, "caverne": {"voies": 1}}],
        "tunnels": [[1500.0, 1800.0], [2800.0, 3500.0]], "ponts": []}])
    b = bilan[0]
    assert b["arrets"] == 4 and b["fermes"] == 1        # (Bas, Salle, Alpage et le bout du haut)
    assert b["hors"] is False and b["conflit"] == ""
    assert len(b["cavernes"]) == 1 and "Salle : caverne de" in b["cavernes"][0] and "2 voie(s), quai à droite de 5.0 m" in b["cavernes"][0]
    assert "issue ouverte" in b["cavernes"][0] and "3 baie(s) sur la paroi (à 12 m" in b["cavernes"][0]      # (sans relief : pas de paroi trouvée)


def test_lignes_mal_formees_ecartees(tmp_path):
    bonne = {"cle": "train_bon", "nom": "Bon", "cremaillere": "", "ecartement": 1435, "trace": voie(2000.0, 0.02), "arrets": []}
    mauvaises = [
        {**bonne, "cle": "../sortie"},                                      # clé hors de l'alphabet
        {**bonne, "cle": "court", "trace": voie(100.0)},                     # trop courte pour une ligne
        {**bonne, "cle": "loin", "trace": [[0, 0, 1e9], [0, -500, 1e9], [0, -1000, 1e9]]},      # altitude hors bornes
        {**bonne, "cle": "texte", "trace": [["a", 0, 0], [0, -500, 0]]},
        {**bonne, "cle": "tunnel_faux", "tunnels": [[0, "x"]]},
        {**bonne, "cle": "train_bon"},                                       # clé en double
        "pas une ligne",
    ]
    bilan = essai(tmp_path, [bonne] + mauvaises)
    assert [b["cle"] for b in bilan] == ["train_bon"]
    b = bilan[0]
    assert b["cremaillere"] is False and b["arrets"] == 2 and b["rames"] == 1 and b["evitements"] == 0
    assert b["conflit"] == "" and 13.0 < b["v_max"] <= 14.1
    assert essai(tmp_path, "pas du json") == []
    assert essai(tmp_path, {"trains": "non"}) == []


def test_rame_et_ligne_de_contact_bornees(tmp_path):
    base = {"cle": "train_bon", "nom": "Bon", "cremaillere": "abt", "ecartement": 1000, "trace": voie(2000.0, 0.1), "arrets": []}
    decrite = {**base, "cle": "decrite", "catenaire": {"fils": 2, "hauteur": 4.6, "ecart": 0.9, "portee": 35},
               "rame": {"longueur_caisse": 15.4, "largeur": 2.65, "plancher": 0.6, "girouette": "SOMMET", "caisse": [0.8, 0.25, 0.09]}}
    folle = {**base, "cle": "folle", "catenaire": {"fils": 40, "hauteur": 900, "ecart": "x", "portee": 0.001},
             "rame": {"longueur_caisse": 4000, "largeur": -3, "plancher": 55, "girouette": "A\n" * 400, "caisse": [9, "r", None]}}
    b = {x["cle"]: x for x in essai(tmp_path, [base, decrite, folle])}
    assert set(b) == {"train_bon", "decrite", "folle"}
    assert b["decrite"]["fils"] == 2 and b["decrite"]["girouette"] == "SOMMET" and abs(b["decrite"]["plancher"] - 0.6) < 1e-6
    assert b["train_bon"]["fils"] == 0
    # valeurs folles : la rame par défaut, pas de ligne de contact, aucun texte de girouette démesuré
    assert b["folle"]["fils"] == 0 and b["folle"]["plancher"] == b["train_bon"]["plancher"]
    assert b["folle"]["demi_rame"] == b["train_bon"]["demi_rame"] and len(b["folle"]["girouette"]) <= 24
    assert all(x["conflit"] == "" and x["hors"] is False for x in b.values())


def test_edifices_controles(tmp_path):
    bonne = {"f": "boite", "c": [0, 0, 0], "t": [10, 6, 8], "m": "mur"}
    annexe = {"matieres": {"mur": {"c": [0.5, 0.5, 0.5]}, "../x": {"c": [1, 1, 1]}, "faux": {"c": [7, 0, 0]}}, "edifices": [
        {"cle": "refuge", "x": 100.0, "z": -200.0, "cap": 30, "y": 2000.0, "pieces": [
            bonne, {"f": "cylindre", "c": [8, 0, 0], "r": 3, "h": 12, "m": "inconnue"},
            {"f": "coupole", "c": [8, 12, 0], "r": 3, "m": "mur", "fente": [200, 25]},
            {"f": "toit", "c": [0, 6, 0], "t": [10, 3, 8], "retrait": [5, 0], "m": "mur"},
            {"f": "fenetres", "c": [0, 2, 4.01], "vers": 90, "n": 3, "pas": 3, "l": 1, "h": 1.5, "m": "mur", "cadre": "mur", "volets": "mur"},
            {"f": "garde_corps", "c": [8, 12, 0], "r": 3.5, "m": "mur"},
            {"f": "prisme", "c": [0, 0, 0], "pts": [[0, 0], [6, 0, 5], [4, 4], [0, 6]], "h": 3, "m": "mur"},
            {"f": "prisme", "c": [0, 0, 0], "pts": [[0, 0], [6, "x"], [4, 4]], "h": 3},
            {"f": "boite", "c": [0, 0, 1e9], "t": [1, 1, 1]},              # hors bornes
            {"f": "boite", "c": [0, 0, 0], "t": [1, "x", 1]},
            {"f": "cylindre", "c": [0, 0, 0], "r": -4, "h": 2},
            {"f": "inconnue", "c": [0, 0, 0]}, "pas une pièce", {"f": 3, "c": [0, 0, 0]}]},
        {"cle": "vide", "x": 0, "z": 0, "pieces": [{"f": "boite"}]},        # aucune pièce valable : écarté
        {"cle": "loin", "x": 1e12, "z": 0, "pieces": [bonne]},
        {"cle": "sans_pieces", "x": 0, "z": 0}, "pas un édifice"]}
    bilan = essai(tmp_path, [], annexe)
    assert [e["cle"] for e in bilan] == ["refuge"]
    assert bilan[0]["pieces"] == 7 and 300 < bilan[0]["triangles"] < 5000
    assert essai(tmp_path, [], "pas du json") == []
    assert essai(tmp_path, [], {"edifices": "non"}) == []
    # trop d'édifices, trop de pièces : coupés aux bornes
    foule = {"edifices": [{"cle": f"e{k}", "x": 0, "z": 0, "pieces": [bonne] * 1200} for k in range(30)]}
    bilan = essai(tmp_path, [], foule)
    assert len(bilan) == 24 and all(e["pieces"] == 1000 for e in bilan)
    # annexe de plus de quatre mébioctets : ignorée en entier
    foule["edifices"] = foule["edifices"] * 8
    assert essai(tmp_path, [], foule) == []
