"""Fiches chiffrées des remontées : lecture d'une copie locale, balanciers, pose des pylônes par la règle."""
import importlib.util
import json
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))      # (fiches_remontees appelle axes_remontees)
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


def test_noms_numeros_places_et_jumeaux_des_fiches():
    # le code n'est pas toujours la première parenthèse (téléphériques « (bicâble) »)
    assert F.nom_propre("Téléphérique (bicâble) à va-et-vient 125 places  (TPH125) Hohtälli") == "Hohtälli"
    assert F.nom_propre("Télésiège débrayable 6 places  (TSD6) du Lac Blanc (ex Stade)") == "Lac Blanc (ex Stade)"
    assert F.nom_propre("Téléphérique (bicâble) 3S (3S) Prodains Express") == "Prodains Express"
    # numéros et pluriels : ni « 3 » ni « II » ne rapprochent deux remontées
    assert F.mots("Jardin Alpin 3") == {"jardin", "alpin"} and F.mots("Plattières 3") == {"plattiere"}
    assert F.mots("Pyramides 1") == F.mots("de la Pyramide I-II") == {"pyramide"}
    assert F.ressemblance({"cieloalto"}, F.mots("Cielo Alto")) == 1.0
    assert F.ressemblance(F.mots("Findelbahn Breitenboden"), F.mots("Findeln Breitboden")) == 1.0
    assert F.ressemblance(F.mots("Chamois"), F.mots("Chamonix")) == 0.0
    assert F.numeros("Plateau Rosa 1") == {1} and F.numeros("Arare I & II") == {1, 2}
    assert F.places_du_code("Télécabine débrayable 8/10 places  (TCD8/10) des Bruyères") == [8, 10]
    assert F.places_du_code("Téléphérique (bicâble) pulsé 3x4 places  (TPHP 3x4) Panoramic") == [4, 3, 12]
    assert F.places_du_code("Téléphérique (bicâble) 3S (3S) Prodains Express") == []
    assert F.jumeaux("d'Arare I & II") == 2 and F.jumeaux("Matterhorn Express I-II-III") == 3
    assert F.jumeaux("des Prés 1 & 2") == 2 and F.jumeaux("Saint Martin 1") == 1 and F.jumeaux("du Lac Blanc") == 1


def _ligne(cle, nom, famille, bas, haut, longueur, places=1, estime=()):
    profil = [[d, (haut - bas) * d / longueur] for d in (0.0, longueur / 2, longueur)]
    return {"cle": cle, "nom": nom, "famille": famille, "altitude_aval": bas, "profil": profil, "places": places,
            "vitesse": 3.0, "annee": 0, "constructeur": "", "pylones": [], "source": "carte", "estime": list(estime)}


def _fiche(titre, domaine, bas=None, haut=None, longueur=None, annee=1990, constructeur="Atelier"):
    f = F.fiche({"titre": titre, "ariane": ["Région", domaine, "x"], "champs": {}})
    for cle, v in (("alt_aval", bas), ("alt_amont", haut), ("longueur", longueur), ("annee", annee)):
        if v is not None:
            f[cle] = float(v)
    f["constructeur"] = constructeur
    return f


def test_rapprochement_global_par_les_gares(tmp_path, capsys):
    fiches = {
        "s:1": _fiche("Téléski à perches débrayables (TKD) de la Chapelle", "Essai", 1820, 1874, 337, 1979),
        "s:2": _fiche("Téléski à perches débrayables (TKD) d'Arare I & II", "Essai", 1939, 2171, 868, 1970),
        "s:3": _fiche("Télésiège fixe 4 places  (TSF4) du Golf", "Essai", 1412, 1714, 1555, 1998),
        "s:4": _fiche("Télésiège débrayable 4 places  (TSD4) du Golf", "Essai", 1412, 1714, 1524, 2009),
        "s:5": _fiche("Téléphérique (bicâble) à va-et-vient 60 places  (TPH60) des Grands Montets", "Essai", 1965, 3278, 2920),
        "s:6": _fiche("Téléski à enrouleurs (TKE) du Club", "Essai", 2326, 2408, 350, 2016),
        "s:7": _fiche("Télécabine débrayable 12 places  (TCD12) des Rhodos", "Essai", 1448, 1912, 1543, 1989),
        "s:8": _fiche("Téléski à perches débrayables (TKD) des Cascades", "Ailleurs", 777, 840, 396, 2001),
        "s:9": _fiche("Téléski à perches fixes (TKF) du Covagny", "Essai", 1300, 1327, 165, 1983),
        "s:10": _fiche("Téléski à perches fixes (TKF) des Covagnys", "Essai", 1292, 1325, 150, 1981),
        "s:11": _fiche("Télécabine débrayable 6 places  (TCD6) des Plattières 3", "Essai", 2400, 2695, 741, 1984),
        "s:12": _fiche("Téléski à perches débrayables (TKD) des Fontaines", "Ailleurs", 1200, 1230, 240, 1982),
    }
    chemin_fiches = tmp_path / "fiches.json"
    chemin_fiches.write_text(json.dumps(fiches), encoding="utf-8")
    releve = tmp_path / "essai"
    releve.mkdir()
    lignes = [
        # deux « Chapelle » : la fiche va à celle dont les gares concordent, pas à la première des fichiers
        _ligne("tk_chapelle", "Chapelle", "teleski", 1818, 1872, 323),
        _ligne("tk_chapelle_2", "Chapelle", "teleski", 1646, 1660, 140),
        # fiche de deux téléskis jumeaux : à chacun
        _ligne("tk_arare_1", "Arare 1", "teleski", 1939, 2171, 860),
        _ligne("tk_arare_2", "Arare 2", "teleski", 1934, 2158, 790),
        # l'ancien TSF et l'actuel TSD aux mêmes gares : le genre départage
        _ligne("tsd4_golf", "Golf", "telesiege_debrayable", 1418, 1717, 1509, 4),
        # le 3S de 24 places n'est pas l'ancien téléphérique de 60
        _ligne("3s_grands_montets", "3S des Grands Montets", "trois_s", 1964, 3248, 2615, 24),
        # sans nom sur la carte : la seule fiche du genre aux mêmes gares et de même longueur
        _ligne("tk_473347179", "tk_473347179", "teleski", 2326, 2405, 342),
        # ligne à deux tronçons, fiche de la ligne entière
        _ligne("tcd12_rhodos_1", "Rhodos 1", "telecabine", 1448, 1700, 700, 12),
        _ligne("tcd12_rhodos_2", "Rhodos 2", "telecabine", 1700, 1905, 828, 12),
        # remontée voisine prise dans le relevé : fiche d'un autre domaine, gares et longueur concordantes
        _ligne("tk_cascades", "Cascades", "teleski", 774, 836, 390),
        # même nom, autre domaine, autres gares : rien
        _ligne("tk_fontaines", "Fontaines", "teleski", 807, 835, 243),
        # deux fiches aussi proches l'une que l'autre : rien plutôt qu'un pari
        _ligne("tk_petit_covagny", "Petit Covagny", "teleski", 1352, 1378, 156),
        # un numéro commun ne fait pas un nom commun
        _ligne("tcd6_jardin_alpin_3", "Jardin Alpin 3", "telecabine", 2400, 2690, 740, 6),
    ]
    for l in lignes:
        (releve / (l["cle"] + ".json")).write_text(json.dumps(l), encoding="utf-8")
    complement = tmp_path / "complement.json"
    complement.write_text(json.dumps({"troncons": [["tcd12_rhodos_1", "tcd12_rhodos_2"]]}), encoding="utf-8")
    bilan = F.poser(str(chemin_fiches), str(releve), ["Essai"], complement=str(complement))
    pose = {}
    for cle in [l["cle"] for l in lignes]:
        lu = json.loads((releve / (cle + ".json")).read_text(encoding="utf-8"))
        pose[cle] = lu["annee"]
    assert pose["tk_chapelle"] == 1979 and pose["tk_chapelle_2"] == 0
    assert pose["tk_arare_1"] == pose["tk_arare_2"] == 1970
    assert pose["tsd4_golf"] == 2009
    assert pose["3s_grands_montets"] == 0
    assert pose["tk_473347179"] == 2016
    assert pose["tcd12_rhodos_1"] == pose["tcd12_rhodos_2"] == 1989
    rhodos = json.loads((releve / "tcd12_rhodos_2.json").read_text(encoding="utf-8"))
    assert rhodos["pylones"] == [] and "fiche de la ligne" in rhodos["source"]      # pylônes de la ligne entière non repris
    assert pose["tk_cascades"] == 2001 and pose["tk_fontaines"] == 0
    assert pose["tk_petit_covagny"] == 0 and bilan["ambigues"][0][0] == "Petit Covagny"
    assert pose["tcd6_jardin_alpin_3"] == 0
    assert set(bilan["sans_fiche_cles"]) == {"tk_chapelle_2", "3s_grands_montets", "tk_fontaines", "tk_petit_covagny",
                                             "tcd6_jardin_alpin_3"}


def test_poser_recherche_par_cle(tmp_path):
    """Fiche de recherche posée par clé ; places de la clé prioritaires ; lieu tiré de la station ; projet écarté."""
    fr = F
    rel = tmp_path / "rel"
    rel.mkdir()
    (rel / "tsf4_essai.json").write_text(json.dumps({"cle": "tsf4_essai", "nom": "Essai", "famille": "telesiege_fixe",
                                                     "places": 4, "source": "carte"}), encoding="utf-8")
    (rel / "tcd8_projet.json").write_text(json.dumps({"cle": "tcd8_projet", "nom": "Projet", "famille": "telecabine",
                                                      "source": "carte"}), encoding="utf-8")
    web = tmp_path / "web.json"
    web.write_text(json.dumps({
        "tsf4_essai": {"station": "Village (Domaine)", "constructeur": "Poma", "annee": 2002, "places": 2, "note": ""},
        "tcd8_projet": {"station": "Ailleurs", "constructeur": "X", "annee": 2028, "note": "valeurs de projet"}}),
        encoding="utf-8")
    b = fr.poser_web(web, rel)
    assert b["posees_web"] == ["tsf4_essai"] and b["ecartees_web"] == ["tcd8_projet"]
    d = json.loads((rel / "tsf4_essai.json").read_text(encoding="utf-8"))
    assert d["constructeur"] == "Poma" and d["annee"] == 2002 and d["places"] == 4 and d["quartier"] == "Village"
    assert "fiche (recherche)" in d["source"]


# --- caractéristiques écrites dans le corps du texte (extraits inventés) ---
TITRE_TSD = "Télésiège débrayable 4 places  (TSD4) de l'Essai"


def lu(corps, titre=TITRE_TSD):
    return F.lire_texte(corps, titre, F.famille_du_titre(titre))


def test_texte_valeurs_et_unites():
    v, doutes = lu("<p>Capacité : 4 personnes<br>Débit à la montée : 1 900 personnes/heure (100 %)<br>"
                   "Débit à la descente : 300 p/h<br><b>Vitesse d'exploitation</b> maximale : 4,75 m/s<br>Vitesse de secours : 0,8 m/s<br>"
                   "Longueur développée : 910 m<br>Nombre de véhicules : 57 + 1 véhicule de service<br>Espacement : 9 secondes</p>")
    assert v == {"debit": 1900.0, "vitesse": 4.75, "vehicules": 57.0, "espacement_s": 9.0, "longueur": 910.0} and not doutes
    for ecrit, attendu in (("1'800 p/h", 1800), ("1.800 p/h", 1800), ("env. 1800 pers./h", 1800), ("1800p/h (2400 p/h au final)", 1800),
                           ("1800 skieurs par heure", 1800), ("1800 p/h | 1800 p/h", 1800)):
        assert lu("<li>- Débit : %s</li>" % ecrit)[0].get("debit") == attendu, ecrit
    assert lu("Débit horaire : 1200 personnes")[0]["debit"] == 1200
    assert lu("Vitesse : 18 km/h")[0]["vitesse"] == 5.0
    assert lu("<div>Débit</div><div>: 1500 p/h</div>")[0]["debit"] == 1500


def test_texte_au_moindre_doute_rien():
    for corps in ("Débit : 1800", "Débit : 900 / 1200 p/h", "Débit : 720 p/h puis 900 p/h", "Débit : 90 %", "Débit : 9000 p/h",
                  "Vitesse : 5", "Vitesse d'exploitation : 25 m/s", "Débit provisoire : 1500 p/h<br>Débit définitif : 2000 p/h",
                  "Débit : 3900 p/h<br>Capacité : 4 personnes"):
        v, doutes = lu(corps)
        assert "debit" not in v and "vitesse" not in v and doutes, corps
    assert lu("Le débit de 1800 p/h, atteint à la vitesse de 5 m/s, suffisait.") == ({}, [])


ANCIEN = "Capacité : 2 personnes<br>Débit : 700 p/h<br>Vitesse d'exploitation : 2 m/s<br>"
ACTUEL = "Capacité : 4 personnes<br>Débit : 2200 p/h<br>Vitesse d'exploitation : 5 m/s<br>"


def test_texte_deux_appareils_sur_la_page():
    assert lu(ANCIEN + ACTUEL)[0] == lu(ACTUEL + ANCIEN)[0] == {"debit": 2200.0, "vitesse": 5.0}
    v, doutes = lu(ANCIEN)
    assert not v and doutes                                 # (l'ancien seul : ses places ne sont pas celles du titre)
    tk = "Téléski à perches débrayables (TKD) de l'Essai"
    un, deux = "Débit : 600 p/h<br>Vitesse : 2,5 m/s<br>", "Débit : 900 p/h<br>Vitesse : 3,5 m/s<br>"
    v, doutes = lu(un + deux, tk)
    assert not v and len(doutes) == 2
    assert lu("Année de construction : 1970<br>" + un + "Année de construction : 1995<br>" + deux, tk)[0] == {"debit": 900.0, "vitesse": 3.5}


def test_texte_ne_remplace_pas_en_silence():
    f = F.fiche({"titre": TITRE_TSD, "champs": {"Débit": "2000 p/h"}, "texte": {"debit": 2400.0, "vitesse": 5.0, "longueur": 800.0},
                 "doutes": ["x"]})
    assert f["debit"] == 2000 and f["vitesse"] == 5 and f["du_texte"] == ["vitesse"] and f["desaccords"] == {"debit": [2000.0, 2400.0]}
    assert f["longueur_texte"] == 800 and "longueur" not in f and f["doutes"] == ["x"]


def test_espacement_debit_garde_et_contradictions():
    d = {"famille": "telesiege_debrayable", "places": 4, "vitesse": 5.0, "profil": [[0, 0], [900, 0]]}
    assert F.espacement_de(d, {"debit": 2000.0, "vitesse": 4.0}) == 36.0
    assert F.espacement_de(d, {"debit": 2000.0, "vitesse": 4.0, "espacement": 28.8}) == 36.0       # même intervalle, plus vite
    assert F.espacement_de(d, {"debit": 2000.0, "espacement": 7.2}) == 36.0                        # des secondes notées en mètres
    assert F.espacement_de(d, {"debit": 2000.0, "espacement": 60.0, "vehicules": 30.0}) == 60.0    # le nombre écrit départage
    assert F.espacement_de(d, {}) == 0.0
    assert F.espacement_de({"famille": "teleski", "places": 1, "vitesse": 3.0}, {"debit": 900.0, "code": "TKE2"}) == 24.0


def test_debits_seuls_sans_baisse_de_vitesse(tmp_path, capsys):
    releve = tmp_path / "essai"
    releve.mkdir()
    base = {"cle": "tsd4_essai", "nom": "Essai", "famille": "telesiege_debrayable", "vitesse": 5.0, "places": 4, "debit": 200.0,
            "espacement": 360.0, "profil": [[0, 0], [900, 200]], "pylones": [{"d": 300.0, "hauteur": 12.0}], "estime": ["vitesse"],
            "source": "carte ; fiche de la remontée"}
    (releve / "tsd4_essai.json").write_text(json.dumps(base), encoding="utf-8")
    fiches = tmp_path / "fiches.json"
    f = {"nom": TITRE_TSD, "domaine": ["R", "Domaine d'Essai"], "famille": "telesiege_debrayable", "code": "TSD4", "places": 4.0,
         "debit": 2000.0, "vitesse": 4.25, "vehicules": 57.0, "longueur": 920.0, "du_texte": ["debit", "vitesse"]}
    fiches.write_text(json.dumps({"c:1": f}), encoding="utf-8")
    bilan = F.debits(str(fiches), releve, ["essai"], ecrire=True)
    d = json.loads((releve / "tsd4_essai.json").read_text(encoding="utf-8"))
    assert d == {**base, "debit": 2000.0, "espacement": 36.0} and len(bilan["changees"]) == 1 and not bilan["ecarts_vehicules"]
    assert not F.debits(str(fiches), releve, ["essai"], ecrire=True)["changees"]                   # rejouable
    # « poser » non plus ne ralentit pas une remontée déjà posée
    F.poser(str(fiches), str(releve), ["essai"])
    d = json.loads((releve / "tsd4_essai.json").read_text(encoding="utf-8"))
    assert (d["vitesse"], d["debit"], d["espacement"]) == (5.0, 2000.0, 36.0)
    # deux véhicules trop proches (deux appareils comptés ensemble) : ligne laissée
    fiches.write_text(json.dumps({"c:1": {**f, "debit": 5000.0}}), encoding="utf-8")
    assert len(F.debits(str(fiches), releve, ["essai"], ecrire=True)["refusees"]) == 1
