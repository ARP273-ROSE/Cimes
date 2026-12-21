"""Vitesses des remontées : moyenne longueur / durée jamais prise pour la vitesse nominale, aucune baisse, débit gardé."""
import json
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))
import fiches_remontees as F  # noqa: E402
import vitesses_remontees as V  # noqa: E402


def ligne(famille, vitesse, **k):
    return {"cle": "x", "famille": famille, "vitesse": vitesse, "places": 4, "debit": 2400.0, "espacement": 20.0, "annee": 1990,
            "profil": [[0, 0], [1000, 300]], "estime": [], **k}


def test_moyenne_remplacee_par_l_usage_et_debit_garde():
    d = ligne("telesiege_debrayable", 4.39)
    assert V.regler(d, {"moyenne": True}, 4.39)
    assert d["vitesse"] == 5.0 and "vitesse" in d["estime"]
    assert abs(d["vitesse"] * 3600 * d["places"] / d["espacement"] - 2400) < 20
    assert not V.regler(d, {"moyenne": True}, 4.39)          # rejouable


def test_nominale_sourcee_gardee_et_plancher():
    d = ligne("telesiege_debrayable", 4.25)
    assert not V.regler(d, {}, 4.25) and d["vitesse"] == 4.25
    d = ligne("telecabine", 5.0)
    V.regler(d, {"vitesse": 4.0}, 5.0)
    assert d["vitesse"] == 5.0
    d = ligne("teleski", 0.9, estime=["vitesse"], profil=[[0, 0], [90, 10]])      # fil-neige
    V.regler(d, {}, 0.9)
    assert d["vitesse"] == 0.9


def test_table_aucune_baisse_et_sources():
    t = json.loads(V.TABLE.read_text(encoding="utf-8"))
    for station, lignes in t["remontees"].items():
        for cle, r in lignes.items():
            assert cle in t["planchers"][station], cle
            assert r.get("moyenne") or r.get("source"), cle
            assert r.get("vitesse", 99.0) >= t["planchers"][station][cle], cle


def test_vehicule_des_teleskis_dans_les_livrees(tmp_path):
    for cle, code in (("tk_a", "TKE"), ("tk_b", "TKE2"), ("tk_c", "TKD"), ("tk_d", "TKF"), ("tk_e", "")):
        d = ligne("teleski", 2.5, places=1, cle=cle)
        if code:
            d["code_fiche"] = code
        (tmp_path / (cle + ".json")).write_text(json.dumps(d), encoding="utf-8")
    for _ in range(2):
        assert V.vehicules_teleskis(tmp_path) == {"perche_enrouleur": 1, "perche_tbar": 1, "perche_debrayable": 1, "sans": 2}
    c = json.loads((tmp_path / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]
    assert {k: v["vehicule"] for k, v in c.items()} == {"tk_a": "perche_enrouleur", "tk_b": "perche_tbar", "tk_c": "perche_debrayable"}


def test_releve_ne_prend_plus_la_moyenne():
    code = (RACINE / "outils" / "releve_station.py").read_text(encoding="utf-8")
    assert "if duree and vitesse < longueur / (duree * 60.0) <= 12.0:" in code


def test_fiche_de_l_appareil_actuel():
    toutes = {"a": {"nom": "Télésiège fixe 3 places (TSF3) des Brochaux", "famille": "telesiege_fixe", "annee": 1980.0, "domaine": ["X", "Y"]},
              "b": {"nom": "Télésiège débrayable 6 places (TSD6) des Brochaux", "famille": "telesiege_debrayable", "annee": 2015.0,
                    "domaine": ["X", "Y"]}}
    noms = {k: F.mots(F.nom_propre(f["nom"])) for k, f in toutes.items()}
    assert F.appareil_actuel("a", "tsd6_brochaux", toutes, noms, {}) == "b"
    assert F.appareil_actuel("a", "tsf3_brochaux", toutes, noms, {}) == "a"
    # places de la ligne déjà réécrites par l'ancienne fiche : l'actuelle n'est plus refusée
    assert F.places_compatibles({"cle": "tsd6_brochaux", "places": 3, "famille": "telesiege_debrayable"}, toutes["b"])


def test_seraussaix_debrayable_malgre_l_ancienne_fiche():
    r = json.loads(V.TABLE.read_text(encoding="utf-8"))["remontees"]["portes-du-soleil"]["tsf4_seraussaix"]
    d = ligne("telesiege_fixe", 2.3, debit=1490.0, espacement=22.2, annee=1987, estime=["fixe (déduit de la vitesse)"])
    assert V.regler(d, r, 2.3) and not V.regler(d, r, 2.3)
    assert (d["famille"], d["places"], d["annee"], d["vitesse"], d["espacement"]) == ("telesiege_debrayable", 6, 2014, 5.5, 45.7)
    assert not d["estime"]
