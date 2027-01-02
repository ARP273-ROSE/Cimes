"""Rangement des véhicules : toute ligne débrayable d'une station a son entrée, et les valeurs se tiennent."""
import json
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))
import rangement_vehicules as R  # noqa: E402

T = R.lire_table()
LIGNES = [(st, k, x) for st, lignes in T["lignes"].items() for k, x in lignes.items()]


@pytest.mark.parametrize("station", sorted(R.DOMAINES))
def test_toute_ligne_debrayable_a_une_entree(station):
    lignes = R.debrayables(station)
    if not R.lignes_station(station):
        pytest.skip("relevé absent de cette machine")
    assert set(lignes) == set(T["lignes"].get(station, {})), \
        "relancer rapprocher, batiments, calculer (outils/rangement_vehicules.py)"


def test_station_du_moteur_toujours_controlee():
    assert len(R.debrayables(R.DU_MOTEUR)) > 30


def test_valeurs_coherentes():
    assert LIGNES
    for st, k, x in LIGNES:
        ou = "%s/%s" % (st, k)
        assert x["type"] in R.TYPES and x["certitude"] in ("reportage", "emprise", "ESTIMÉ") and x["source"], ou
        assert set(x["ou"]) <= set(R.LIEUX), ou          # (intermédiaire : ligne d'un seul tenant à gare du milieu)
        assert bool(x["ou"]) == (x["type"] != "aucun") or x.get("par_le_troncon_voisin"), ou
        assert x["vehicules_jeu"] >= 2, ou
        assert 0 < x["par_gare"]["realiste"] <= x["par_gare"]["serre"], ou
        assert x["reste_en_ligne_si_tasses"] == max(x["vehicules_jeu"] - 2 * x["par_gare"]["realiste"], 0), ou
        if x["certitude"] == "reportage" and x["source"].startswith("fiche"):
            assert x["fiche"] in T["faits"], ou
        if x["certitude"] == "emprise":
            assert x["batiment"][x["ou"][0]]["capacite"] >= x["vehicules_jeu"], ou
        for b in x["batiment"].values():
            assert not b or (b["longueur"] >= b["largeur"] > 0 or b["aire"] > 0) and b["ecart"] <= R.ACCOLE, ou


def test_faits_courts_et_bien_formes():
    """Des faits, pas des phrases recopiées : note courte, valeurs prises dans des listes fermées."""
    assert not set(T["faits"]) & set(T["muets"])
    for f, d in T["faits"].items():
        assert set(d) <= {"type", "ou", "nombre", "part", "mode", "moyen", "note", "repartition", "contour"}, f
        for k in ("repartition", "contour"):       # [bas, haut] : places des garages, véhicules laissés au contour
            assert k not in d or len(d[k]) == 2 and all(isinstance(n, int) and 0 <= n < 300 for n in d[k]), f
        assert d["type"] in R.TYPES and set(d.get("ou", [])) <= set(R.LIEUX), f
        assert d.get("part") in (None, "tout", "partie") and d.get("mode") in (None, "automatique", "semi-automatique", "manuel"), f
        assert len(d.get("note", "")) <= 110 and 0 < d.get("nombre", 1) <= 300, f
        assert (d["type"] == "aucun") == ("part" not in d), f


def test_troncons():
    assert R.lieux_du_troncon(["aval"], ["a", "b"], "a", None) == ["aval"]
    assert R.lieux_du_troncon(["aval"], ["a", "b"], "b", None) == []
    assert R.lieux_du_troncon(["intermediaire"], ["a", "b"], "a", None) == ["amont"]
    assert R.lieux_du_troncon(["intermediaire"], ["a", "b", "c"], "b", None) == ["aval", "amont"]
    assert R.lieux_du_troncon(["intermediaire"], ["a", "b", "c"], "b", [2]) == ["amont"]


def test_geometrie():
    carre = [(0.0, 10.0), (20.0, 10.0), (20.0, 20.0), (0.0, 20.0)]
    assert R.aire(carre) == 200.0 and R.rectangle(carre) == (20.0, 10.0)
    ecart, commun = R.ecart_a_la_gare(carre)
    assert abs(ecart - 4.5) < 0.01 and commun == 0.0
    cabines = {"famille": "telecabine", "places": 10, "voie": 6.0}
    assert R.capacite({"longueur": 29.0, "largeur": 8.0}, cabines) == 30           # 3 files de 10
    assert R.capacite(None, cabines) == 0 and R.capacite({"trop_grand": True}, cabines) is None


def test_contour_cale_sur_les_gares_connues():
    """Le calcul du contour reste à 25 % des gares dont un reportage donne le nombre."""
    for c, n in T["calage_contour"].items():
        st, k = c.split("/")
        assert abs(T["lignes"][st][k]["par_gare"]["realiste"] - n) <= 0.25 * n, c


def test_taux_de_la_regle_ecrit_tel_quel():
    if not all(R.lignes_station(st) for st in R.DOMAINES if T["lignes"].get(st)):
        pytest.skip("relevés absents de cette machine")
    assert json.loads(json.dumps(R.verifier(T))) == T["verification"]


def test_piques_du_rangement():
    p = json.loads((RACINE / "outils" / "piques_rangement.json").read_text(encoding="utf-8"))
    situations = {k: v for k, v in p.items() if k != "a_propos"}
    assert len(situations) == 19          # dont s'asseoir, se lever, câble à vide, portes, chute du quai, défi
    textes = [t for v in situations.values() for paire in v for t in paire]
    for k, v in situations.items():
        assert len(v) >= 6 and all(len(paire) == 2 and all(paire) for paire in v), k
    assert len(set(textes)) == len(textes) and max(map(len, textes)) <= 130
