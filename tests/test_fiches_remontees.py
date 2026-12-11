"""Fiches chiffrées des remontées : lecture d'une copie locale, balanciers, pose des pylônes par la règle."""
import importlib.util
import json
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("fiches_remontees", RACINE / "outils" / "fiches_remontees.py")
F = importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)

PAGE_A = """<html><body><h1>x</h1>
<div>Constructeur</div><div>:Ancien Atelier</div><div>Capacité</div><div>: 2 personne(s)</div>
<div>Débit</div><div>: 720 personnes/heure</div><div>Vitesse d'exploitation</div><div>: 2.5 m/s</div>
<table><tr><td>Constructeur</td><td>:Atelier&nbsp;Exemple</td></tr></table>
<div>Année de construction</div><div>:1998</div><div>Capacité</div><div>: 6 personne(s)</div>
<div>Longueur développée</div><div>: 1 000 m</div>
<div>Vitesse d'exploitation</div><div>: 5 m/s</div>
<div>Débit</div><div>: 2 400 personnes/heure</div>
<div>Nombre de pylônes</div><div>: 4</div>
<div>Sens de montée</div><div>: gauche</div>
<div>Espacement</div><div>: 9,6 s</div>
<div>P1</div><div>: 12C/12C</div><div>P2</div><div>: 8S/6S</div><div>P3</div><div>: 4S + 8S/6S</div><div>P4</div><div>: Support</div>
<script>var x = "Débit 9";</script></body></html>"""
PAGE_B = """<ul><li><strong>Longueur suivant la pente :</strong> 400 m</li>
<li><strong>Vitesse d'exploitation théorique :</strong> 3.2 m/s</li>
<li><strong>Nombre de pylônes :</strong> 5 (+ P1 intégré)</li></ul>"""


def copie(tmp_path: Path) -> Path:
    racine = tmp_path / "copie"
    (racine / "reportages").mkdir(parents=True)
    (racine / "reportages" / "a.html").write_text(PAGE_A, encoding="utf-8")
    (racine / "reportages" / "b.html").write_text(PAGE_B, encoding="utf-8")
    (racine / "_manifest.json").write_text(json.dumps({
        "1": {"ok": True, "nom": "a.html", "titre": "Télésiège débrayable 6 places (TSD6) du Grand Crêt",
              "ariane": ["Région", "Domaine d'Essai", "Village", "TSD6 du Grand Crêt"]},
        "2": {"ok": True, "nom": "../../b.html", "titre": "Téléski à perches débrayables (TKD) de l'École",
              "ariane": ["Région", "Domaine d'Essai", "Village", "TKD de l'École"]},
        "3": {"ok": False, "nom": "absent.html", "titre": "x", "ariane": []},
    }), encoding="utf-8")
    return racine


def test_balanciers():
    assert F.balanciers("8S/6S") == ([[8, "S"]], [[6, "S"]])
    assert F.balanciers("4S + 8S / 4S + 8S") == ([[4, "S"], [8, "S"]], [[4, "S"], [8, "S"]])
    assert F.balanciers("12C/12C") == ([[12, "C"]], [[12, "C"]])
    assert F.balanciers("4S/C - 4S/C") == ([[4, "SC"]], [[4, "SC"]])
    assert F.balanciers("Support/Compression") == ([[0, "SC"]], [[0, "SC"]])
    assert F.balanciers("Photo du pylône") is None and F.balanciers("") is None


def test_pylones_sur_les_bosses_et_dans_les_creux():
    # montée raide, replat (bosse à 300 m), reprise (creux à 600 m), replat (bosse à 800 m)
    profil = [[d, (0.5 * d if d < 300 else 150 + 0.05 * (d - 300) if d < 600 else 165 + 0.6 * (d - 600) if d < 800 else 285 + 0.1 * (d - 800))]
              for d in range(0, 1001, 25)]
    ds = F.placer_pylones(profil, ["S", "C", "S"])
    assert len(ds) == 3 and ds == sorted(ds) and all(18.0 <= d <= 982.0 for d in ds)
    assert abs(ds[0] - 300) <= 40 and abs(ds[1] - 600) <= 40 and abs(ds[2] - 800) <= 40, ds
    # terrain régulier : portées égales
    droit = [[d, 0.3 * d] for d in range(0, 1001, 25)]
    assert all(abs(d - 200 * (k + 1)) <= 10 for k, d in enumerate(F.placer_pylones(droit, ["S"] * 4)))
    assert F.placer_pylones(droit, []) == [] and len(F.placer_pylones([[0, 0], [30, 5]], ["S"])) <= 1
    assert len(F.placer_pylones(droit, ["S"] * 200)) == 200      # plus de pylônes que de places : pas d'échec


def test_de_la_copie_au_releve(tmp_path, capsys):
    racine = copie(tmp_path)
    brut, fiches = tmp_path / "brut.json", tmp_path / "fiches.json"
    F.extraire([str(racine)], str(brut))
    F.fiches(str(brut), str(fiches))
    lues = json.loads(fiches.read_text(encoding="utf-8"))
    siege, perche = lues["copie:1"], lues["copie:2"]      # (le chemin « ../../b.html » est ramené au dossier des reportages)
    assert "copie:3" not in lues
    assert siege["famille"] == "telesiege_debrayable" and siege["places"] == 6 and siege["longueur"] == 1000 and siege["vitesse"] == 5
    assert siege["debit"] == 2400 and siege["annee"] == 1998 and siege["sens"] == "gauche" and siege["pylones"] == 4
    assert [F.nature_de(b) for b in siege["pylones_detail"]] == ["C", "S", "S", "S"]
    assert perche["famille"] == "teleski" and perche["longueur"] == 400 and perche["vitesse"] == 3.2 and perche["pylones"] == 5

    releve = tmp_path / "releve"
    releve.mkdir()
    profil = [[d, 0.3 * d] for d in range(0, 1001, 25)]
    (releve / "station.json").write_text("{}", encoding="utf-8")
    (releve / "tsd6_grand_cret.json").write_text(json.dumps({
        "cle": "tsd6_grand_cret", "nom": "Grand Crêt", "famille": "telesiege_debrayable", "vitesse": 4.0, "places": 4, "debit": 0.0,
        "espacement": 30.0, "annee": 0, "constructeur": "", "sens_droite": True, "profil": profil,
        "pylones": [{"d": d, "montee": [[8, "S"]], "descente": [[6, "S"]]} for d in (100.0, 350.0, 600.0, 850.0)],
        "source": "carte", "estime": ["vitesse", "espacement", "balanciers", "places"]}), encoding="utf-8")
    (releve / "tk_ecole.json").write_text(json.dumps({
        "cle": "tk_ecole", "nom": "École", "famille": "teleski", "vitesse": 3.0, "places": 1, "debit": 0.0, "espacement": 12.0,
        "annee": 0, "constructeur": "", "sens_droite": True, "profil": [[d, 0.2 * d] for d in range(0, 401, 25)],
        "pylones": [{"d": 130.0, "montee": [[8, "S"]], "descente": [[6, "S"]]}], "source": "carte",
        "estime": ["vitesse", "position des pylônes"]}), encoding="utf-8")
    (releve / "tk_inconnu.json").write_text(json.dumps({"cle": "tk_inconnu", "nom": "Ailleurs", "famille": "teleski", "profil": profil,
                                                        "pylones": [], "estime": []}), encoding="utf-8")
    bilan = F.poser(str(fiches), str(releve), ["essai"])
    assert bilan["sans_fiche"] == ["Ailleurs"] and len(bilan["posees"]) == 2
    siege = json.loads((releve / "tsd6_grand_cret.json").read_text(encoding="utf-8"))
    assert siege["vitesse"] == 5 and siege["debit"] == 2400 and siege["places"] == 6 and siege["annee"] == 1998
    assert siege["sens_droite"] is False and siege["constructeur"] == "Atelier Exemple"
    assert siege["espacement"] == 48.0                       # 9,6 s de la fiche × 5 m/s (et non 9,6 m)
    assert [p["d"] for p in siege["pylones"]] == [100.0, 350.0, 600.0, 850.0]      # positions relevées gardées
    assert siege["pylones"][0]["montee"] == [[12, "C"]] and siege["pylones"][2]["montee"] == [[4, "S"], [8, "S"]]
    assert siege["pylones"][3]["montee"] == [[8, "S"]]        # « Support » sans nombre : nombre par défaut
    assert "vitesse" not in siege["estime"] and "balanciers" not in siege["estime"]
    perche = json.loads((releve / "tk_ecole.json").read_text(encoding="utf-8"))
    assert perche["vitesse"] == 3.2 and len(perche["pylones"]) == 5 and "position des pylônes" in perche["estime"]
    assert perche["places"] == 1


def test_constructeur_de_la_remontee_pas_du_cable_ni_des_cabines():
    # (audit du 11/12/2026 : le constructeur du câble ou des cabines était pris pour celui de la remontée, et le bloc
    # des cabines faisait perdre vitesse et année)
    paires = [("Année de construction", "2021"), ("Constructeur", "Atelier A"), ("Année de construction", "2021"),
              ("Vitesse d'exploitation maximale", "7 m/s"), ("Longueur développée", "4945 m"),
              ("Constructeur", "Cablier X"), ("Diamètre du câble", "64 mm"),
              ("Constructeur", "Carrossier Y"), ("Capacité", "10 places assises")]
    f = F.fiche({"titre": "Télécabine débrayable 10 places (TCD10) d'Essai",
                 "champs": F.fiche_actuelle(paires, "Télécabine débrayable 10 places (TCD10) d'Essai")})
    assert (f["constructeur"], f["vitesse"], f["annee"], f["longueur"], f["cable_mm"]) == ("Atelier A", 7.0, 2021.0, 4945.0, 64.0)
    # rubriques « * Caractéristiques du câble / des véhicules »
    paires = [("Constructeur", "Atelier A"), ("Vitesse maximale", "6 m/s"), ("* Caractéristiques du câble", "Constructeur"),
              ("Constructeur", "Cablier X"), ("* Caractéristiques des véhicules", "Constructeur"), ("Constructeur", "Carrossier Y")]
    f = F.fiche({"titre": "t", "champs": F.fiche_actuelle(paires, "t")})
    assert (f["constructeur"], f["vitesse"]) == ("Atelier A", 6.0)
    # fabricant de câble connu, seul constructeur de la page : écarté ; l'adresse du reportage prime
    assert "constructeur" not in F.fiche({"titre": "t", "champs": {"Constructeur": "Fatzer"}})
    assert F.constructeur_adresse("reportage-tcd10-d-orelle-doppelmayr-8285.html") == "Doppelmayr"
    assert F.fiche({"titre": "t", "champs": {"Constructeur": "CWA"}, "constructeur": "Poma"})["constructeur"] == "Poma"


def test_pylone_manquant_seulement_ou_la_ligne_en_manque():
    # pente régulière : la ligne droite garde le câble au-dessus du sol, rien n'est inventé
    plat = [[d, d * 0.3] for d in range(0, 1001, 10)]
    assert F.completer_pylones(plat, [30.0, 250.0, 500.0, 750.0, 970.0], 2) == [30.0, 250.0, 500.0, 750.0, 970.0]
    # bosse avant l'arrivée : un pylône y est posé, loin des autres appuis
    bosse = [[d, d * 0.3 + (12.0 if 850 <= d <= 950 else 0.0)] for d in range(0, 1001, 10)]
    ds = F.completer_pylones(bosse, [30.0, 250.0, 500.0, 750.0, 970.0], 2)
    ajoutes = [d for d in ds if d not in (30.0, 250.0, 500.0, 750.0, 970.0)]
    assert ajoutes and all(840.0 <= d <= 960.0 for d in ajoutes)
    tous = [0.0] + ds + [1000.0]
    assert min(abs(d - e) for d in ajoutes for e in tous if e != d) >= 40.0
