"""Fermeture et rangement des remontées : entrées réseau admises par le relais, piques à jour, fonction active, fermeture automatique éteinte."""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SCRIPTS = RACINE / "moteur" / "scripts"
sys.path.insert(0, str(RACINE / "reseau" / "relais"))

import salons  # noqa: E402


def _lire(nom):
    return (SCRIPTS / nom).read_text(encoding="utf-8")


def test_entrees_admises_par_le_relais():
    """Les entrées ajoutées passent le relais tel qu'il est en ligne : même forme que les pannes, huit nombres au plus."""
    ligne = ["tcd10_exemple_rg", 0.0, 0.0, 1.0, 0, 0, 0.0, [3.0, 1001.0, 12.345, 9328.0, 3904.0, 903.0, 5.0, 300.0]]
    station = ["station_rangement", 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0, 2.0]]
    m = salons.valider(json.dumps({"t": "lignes", "d": [station, ligne], "tc": 1.0}))
    assert [e[0] for e in m["d"]] == ["station_rangement", "tcd10_exemple_rg"]
    assert m["d"][1][7] == ligne[7]


def test_sortir_une_cabine_passe_en_ordre_connu():
    """« Sortir une cabine » est un départ de cran 9 : le relais l'admet, une version d'avant y voit un simple départ."""
    m = salons.valider(json.dumps({"t": "cmd", "l": "tcd10_exemple", "a": 2, "o": "demarrer", "k": 9, "tc": 1.0}))
    assert (m["o"], m["k"]) == ("demarrer", 9)
    assert re.search(r"const K_UNE: int = 9\b", _lire("reseau_client.gd"))


def test_jamais_plus_de_huit_nombres():
    """Trois nombres, puis les suites deux par deux : le code refuse au-delà de dix suites."""
    assert "s.size() > 11" in _lire("rangement_ligne.gd")
    assert 3 + 10 // 2 == salons.EXTRA_MAX


def test_piques_a_jour():
    source = json.loads((RACINE / "outils" / "piques_rangement.json").read_text(encoding="utf-8"))
    texte = _lire("piques_rangement.gd")
    for cle, paires in source.items():
        if cle != "a_propos":
            assert f'"RANG_{cle.upper()}"' in texte
            assert all(json.dumps(t, ensure_ascii=False) in texte for p in paires for t in p)
    connues = set(re.findall(r'"(RANG_[A-Z_]+)"', texte))
    for nom in ("rangement_ligne.gd", "rangement_station.gd"):
        assert set(re.findall(r'"(RANG_[A-Z_]+)"', _lire(nom))) <= connues


def test_cle_des_paquets(tmp_path):
    """La clé `rangement` va dans livrees.json, une fois, sans toucher aux autres réglages ; « aucun » n'est pas écrit."""
    sys.path.insert(0, str(RACINE / "outils"))
    import rangement_vehicules as R
    releve = tmp_path / "essai"
    (releve / "moteur").mkdir(parents=True)
    for cle in ("tsd4_a", "tsd4_b"):
        (releve / f"{cle}.json").write_text("{}", encoding="utf-8")
    livrees = releve / "moteur" / "livrees.json"
    livrees.write_text(json.dumps({"cabines": {}, "cables": {"tsd4_a": {"siege": "x"}}}), encoding="utf-8")
    table = tmp_path / "table.json"
    table.write_text(json.dumps({"lignes": {"essai": {
        "tsd4_a": {"type": "accole", "ou": ["aval"], "part": "tout", "nombre": 61, "nom": "A"},
        "tsd4_b": {"type": "aucun", "ou": []}, "tsd4_absente": {"type": "contour", "ou": ["aval"]}}}}), encoding="utf-8")
    R.poser(releve, table)
    une = livrees.read_text(encoding="utf-8")
    R.poser(releve, table)
    assert livrees.read_text(encoding="utf-8") == une
    assert json.loads(une)["cables"] == {"tsd4_a": {"siege": "x", "rangement": {"type": "accole", "ou": ["aval"], "part": "tout", "nombre": 61}}}


def test_table_a_part_pour_les_versions_d_avant():
    """Un champ nouveau dans REGLAGES ferait refuser toute la table à une version d'avant : le rangement a la sienne."""
    schemas = _lire("donnees_station.gd")
    assert '"RANGEMENT": ["d", "s", ["rf", {"type": "s", "ou": _CLES, "part": "s", "nombre": "i", "repartition": ["l", "i"], "contour": ["l", "i"]}]]' in schemas
    porte = (RACINE / "moteur_cimes" / "porte.gd").read_text(encoding="utf-8")
    assert 'tables["RANGEMENT"] = rangements' in porte and 'cables[cle_r].erase("rangement")' in porte


def test_fermeture_automatique_eteinte_par_defaut():
    assert "static var fermeture_auto: bool = false" in _lire("rangement_station.gd")


def test_active_par_defaut():
    """Le bouton est là pour tous ; rien ne ferme tout seul (fermeture_auto : test ci-dessus), les garages pilotes attendent."""
    assert 'static var autorise: bool = not "--sans-rangement" in OS.get_cmdline_user_args()' in _lire("rangement_station.gd")
    donnees = json.loads((RACINE / "outils" / "rangement_vehicules.json").read_text(encoding="utf-8"))
    assert '"dessin"' not in json.dumps(donnees)


def test_skieurs_du_decor_partent():
    """Dès l'ordre de fermer, plus personne ne vient : le tirage des passagers et les files suivent le même état."""
    assert "if not accueille(lg, h):" in _lire("occupation_remontees.gd")
    assert "OccupationRemontees.closes[String(l.name)]" in _lire("rangement_ligne.gd")
    assert _lire("skieurs_pistes.gd").count("OccupationRemontees.accueille(") >= 4


def test_debit_du_buron():
    """2 500 p/h : le débit d'aujourd'hui, sourcé ; à 3 000, les 76 sièges ne tiennent pas dans les gares."""
    t = json.loads((RACINE / "outils" / "remontees_actuelles.json").read_text(encoding="utf-8"))
    b = t["remontees"]["le-lioran"]["tsd6_buron_du_baguet"]
    assert b["debit"] == 2500 and "5302" in b["source"] and "vitesse" not in b
