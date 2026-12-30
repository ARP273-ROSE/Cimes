"""Compléments écrits à la main : gare relevée à son altitude vraie (clé « lignes »)."""
import json
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
import completer_station  # noqa: E402


def releve(tmp_path) -> Path:
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    (r / "tph_essai.json").write_text(json.dumps({"cle": "tph_essai", "altitude_aval": 1000.0,
                                                  "profil": [[0.0, 0.0], [100.0, 50.0], [200.0, 120.0], [300.0, 200.0]]}), encoding="utf-8")
    return r


def test_gare_amont_relevee_en_rampe_et_rejouable(tmp_path):
    r = releve(tmp_path)
    regl = {"lignes": {"tph_essai": {"altitude_amont": 1230.0, "sur": 100.0}}}
    assert completer_station.completer(r, regl)["lignes"] == 1
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))["profil"]
    assert une == [[0.0, 0.0], [100.0, 50.0], [200.0, 120.0], [300.0, 230.0]]
    completer_station.completer(r, regl)
    assert json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))["profil"] == une


def test_ligne_retournee_et_rejouable(tmp_path):
    """Tronçon descendant d'une ligne continue, dessiné à l'envers par la carte : bouts, profil et pylônes retournés."""
    r = releve(tmp_path)
    lg = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    lg.update({"aval": [45.0, 6.0], "amont": [45.002, 6.001], "sens_droite": True,
               "pylones": [{"d": 100.0, "montee": [[8, "S"]], "descente": [[6, "S"]]}]})
    (r / "tph_essai.json").write_text(json.dumps(lg), encoding="utf-8")
    regl = {"lignes": {"tph_essai": {"inverse": True}}}
    for _ in range(2):
        completer_station.completer(r, regl)
        une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
        assert une["aval"] == [45.002, 6.001] and une["amont"] == [45.0, 6.0] and une["altitude_aval"] == 1200.0
        assert une["profil"] == [[0.0, 0.0], [100.0, -80.0], [200.0, -150.0], [300.0, -200.0]]
        assert une["pylones"] == [{"d": 200.0, "montee": [[6, "S"]], "descente": [[8, "S"]]}] and une["sens_droite"] is True


def test_doublon_retire_et_rejouable(tmp_path):
    """Ligne relevée deux fois : la seconde est retirée si elle est sur le tracé de la première, pas sinon."""
    r = releve(tmp_path)
    lg = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    lg.update({"aval": [45.0, 6.0], "amont": [45.002, 6.001]})
    (r / "tph_essai.json").write_text(json.dumps(lg), encoding="utf-8")
    (r / "tph_essai_2.json").write_text(json.dumps(dict(lg, cle="tph_essai_2")), encoding="utf-8")
    (r / "tph_autre.json").write_text(json.dumps(dict(lg, cle="tph_autre", amont=[45.003, 6.001])), encoding="utf-8")
    for _ in range(2):
        completer_station.completer(r, {"doublons": {"tph_essai_2": "tph_essai"}})
        assert not (r / "tph_essai_2.json").exists() and (r / "tph_essai.json").is_file()
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"doublons": {"tph_autre": "tph_essai"}})
    assert (r / "tph_autre.json").is_file()
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"doublons": {"tph_autre": "tph_absent"}})


def test_lignes_jumelles_alignees_et_rejouable(tmp_path):
    """Deux téléphériques à voie unique côte à côte : la seconde ligne prend le profil et l'altitude de la première, ses
    gares viennent au droit des siennes, et l'écart en travers (signé) est rendu aux câbles des deux lignes."""
    r = releve(tmp_path)
    lg = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    lg.update({"aval": [45.0, 6.0], "amont": [45.0, 6.02]})            # (plein est : +x du repère de la ligne au sud)
    (r / "tph_essai.json").write_text(json.dumps(lg), encoding="utf-8")
    # 9 m au nord de la première, sa gare aval 3 m trop à l'est, un autre profil
    autre = dict(lg, cle="tph_essai_2", aval=[45.0 + 9.0 / 111320.0, 6.0 + 3.0 / (111320.0 * 0.70710678)],
                 amont=[45.0 + 8.0 / 111320.0, 6.02], altitude_aval=float(lg["altitude_aval"]) + 2.0)
    (r / "tph_essai_2.json").write_text(json.dumps(autre), encoding="utf-8")
    regl = {"jumelles": {"tph_essai_2": "tph_essai"}, "cabines": {"tph_essai": "#cc1a1f"}}
    for _ in range(2):
        assert completer_station.completer(r, regl)["jumelles"] == 1
        j = json.loads((r / "tph_essai_2.json").read_text(encoding="utf-8"))
        assert j["profil"] == lg["profil"] and j["altitude_aval"] == lg["altitude_aval"]
        assert abs(j["aval"][1] - 6.0) < 2e-7 and abs(j["aval"][0] - (45.0 + 9.0 / 111320.0)) < 2e-7
        cables = json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]
        assert cables["tph_essai"]["jumelle_aval"] == pytest.approx(-9.0, abs=0.02)
        assert cables["tph_essai"]["jumelle_amont"] == pytest.approx(-8.0, abs=0.02)
        assert cables["tph_essai_2"]["jumelle_aval"] == pytest.approx(9.0, abs=0.02)
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"jumelles": {"tph_essai_2": "tph_absent"}})


def test_lignes_jumelles_axe_et_ecart_mesures(tmp_path):
    """Forme mesurée : la référence va sur son axe relevé (profil relu sur le relief), la voisine à l'écart donné, le
    même aux deux gares, du côté où la carte la met. Rejouable ; un axe à plus de 30 m de la carte est refusé."""
    np = pytest.importorskip("numpy")       # (la fabrication en ligne n'a pas numpy : test sauté là-bas)
    r = releve(tmp_path)
    lg = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    lg.update({"aval": [45.0, 6.0], "amont": [45.0, 6.003], "pylones": []})      # (plein est : +x de la ligne au sud)
    (r / "tph_essai.json").write_text(json.dumps(lg), encoding="utf-8")
    # (relief : pente régulière vers l'est, 1 m tous les 10 m)
    np.tile(np.arange(41, dtype="<f4") * 2.5 + 1000.0, (21, 1)).tofile(r / "relief.f32")
    (r / "relief.grille").write_text(json.dumps({"nx": 41, "nz": 21, "x0": -250.0, "z0": -250.0, "pas": 25.0}), encoding="utf-8")
    (r / "station.json").write_text(json.dumps({"origine": {"lat": 45.0, "lon": 6.0}}), encoding="utf-8")
    pas = 1.0 / 111320.0
    autre = dict(lg, cle="tph_essai_2", aval=[lg["aval"][0] + 9.0 * pas, lg["aval"][1]], amont=[lg["amont"][0] + 7.0 * pas, lg["amont"][1]])
    (r / "tph_essai_2.json").write_text(json.dumps(autre), encoding="utf-8")
    axe = {"ligne": "tph_essai", "aval": [lg["aval"][0] - 2.0 * pas, lg["aval"][1]], "amont": [lg["amont"][0] - 3.0 * pas, lg["amont"][1]], "ecart": 13.0}
    regl = {"jumelles": {"tph_essai_2": axe}, "cabines": {"tph_essai": "#cc1a1f"}}
    vus = []
    for _ in range(2):
        completer_station.completer(r, regl)
        ref = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
        assert ref["aval"] == axe["aval"] and ref["amont"] == axe["amont"]
        assert ref["altitude_aval"] == 1025.0 and ref["profil"][-1][1] == pytest.approx(ref["profil"][-1][0] / 10.0, abs=0.02)
        cables = json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]
        for bout in ("jumelle_aval", "jumelle_amont"):
            assert cables["tph_essai"][bout] == -13.0 and cables["tph_essai_2"][bout] == 13.0
        vus.append((r / "tph_essai_2.json").read_text(encoding="utf-8"))
    assert vus[0] == vus[1]
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"jumelles": {"tph_essai_2": dict(axe, aval=[lg["aval"][0] - 60.0 * pas, lg["aval"][1]])}})


def test_ligne_inconnue_refusee(tmp_path):
    with pytest.raises(SystemExit):
        completer_station.completer(releve(tmp_path), {"lignes": {"tph_absent": {"altitude_amont": 1.0}}})


def test_gares_decalees_et_palier(tmp_path):
    r = releve(tmp_path)
    regl = {"gares_decalees": {"reculs_amont": {"tph_essai": 14}},
            "paliers": [[[["tph_essai", False, 10.0, False]], 1200.0, 5.0, 12.0]]}
    bilan = completer_station.completer(r, regl)
    assert bilan["gares_decalees"] == 1 and bilan["paliers"] == 1
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["reculs_amont"] == {"tph_essai": 14.0} and g["paliers"][0][1] == 1200.0
    for mauvais in ({"gares_decalees": {"reculs_amont": {"tph_absent": 5}}},
                    {"gares_decalees": {"reculs_amont": {"tph_essai": 500}}},
                    {"gares_decalees": {"vers_le_ciel": {"tph_essai": 5}}},
                    {"paliers": [[[["tph_essai", "oui", 10.0, False]], 1200.0, 5.0, 12.0]]}):
        with pytest.raises(SystemExit):
            completer_station.completer(r, mauvais)
    completer_station.completer(r, {})
    assert not (r / "moteur" / "gares.json").exists()


def test_pylones_de_la_carte_a_la_place_de_ceux_de_la_regle(tmp_path):
    r = releve(tmp_path)
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    defaut = {"montee": [[8, "S"]], "descente": [[6, "S"]]}
    une.update({"pylones": [dict(defaut, d=d) for d in (50.0, 100.0, 150.0, 200.0, 250.0)],
                "estime": ["voie", "balanciers", "position des pylônes"]})
    (r / "tph_essai.json").write_text(json.dumps(une), encoding="utf-8")
    regl = {"lignes": {"tph_essai": {"pylones_carte": [82.5, 171.0, 262.25]}}}
    completer_station.completer(r, regl)
    lue = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    assert [q["d"] for q in lue["pylones"]] == [82.5, 171.0, 262.25]
    assert all(q["montee"] == [[8, "S"]] and q["descente"] == [[6, "S"]] for q in lue["pylones"])
    assert lue["estime"] == ["voie", "balanciers"]
    avant = (r / "tph_essai.json").read_text(encoding="utf-8")
    completer_station.completer(r, regl)
    assert (r / "tph_essai.json").read_text(encoding="utf-8") == avant
    for mauvais in ([], [82.5, 85.0], [2.0, 100.0], [100.0, 299.0], ["a"]):
        with pytest.raises(SystemExit):
            completer_station.completer(r, {"lignes": {"tph_essai": {"pylones_carte": mauvais}}})
    # (des galets relevés pylône par pylône vont avec leurs positions : pas de remplacement)
    lue["pylones"][1]["montee"] = [[12, "C"]]
    (r / "tph_essai.json").write_text(json.dumps(lue), encoding="utf-8")
    with pytest.raises(SystemExit):
        completer_station.completer(r, regl)


def test_genre_publie_remplace_celui_de_la_carte(tmp_path):
    r = releve(tmp_path)
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    une.update({"famille": "telepherique", "places": 35, "voie": 6.0,
                "estime": ["voie", "tricâble débrayable (3S), relevé comme un téléphérique"]})
    (r / "tph_essai.json").write_text(json.dumps(une), encoding="utf-8")
    completer_station.completer(r, {"lignes": {"tph_essai": {"famille": "trois_s", "voie": 10.0, "vitesse": 7.0}}})
    lu = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    assert (lu["famille"], lu["voie"], lu["vitesse"], lu["type"]) == ("trois_s", 10.0, 7.0, "téléporté tricâble (3S) 35 places")
    assert lu["estime"] == []
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"lignes": {"tph_essai": {"famille": "fusee"}}})


def test_fiche_d_un_autre_appareil_retiree(tmp_path):
    """Deux remontées du même nom : la fiche posée sur la mauvaise est effacée, la vitesse reste ; une année publiée l'emporte."""
    r = releve(tmp_path)
    une = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    une.update({"famille": "teleski", "places": 2, "type": "téléski 2 places", "vitesse": 2.0, "constructeur": "X", "annee": 1994,
                "quartier": "Loin", "quartier_source": "fiche", "code_fiche": "TKD", "source": "OpenStreetMap, voie 1 ; fiche de la remontée"})
    (r / "tph_essai.json").write_text(json.dumps(une), encoding="utf-8")
    for regl in ({"fiche": True, "quartier": "Ici"}, {"fiche": False}):
        with pytest.raises(SystemExit):
            completer_station.completer(r, {"lignes": {"tph_essai": regl}})
    for annee in (0, 0, 1987, 1987):
        regl = {"fiche": False, "quartier": "Ici", "places": 1, **({"annee": annee} if annee else {})}
        completer_station.completer(r, {"lignes": {"tph_essai": regl}})
        lu = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
        assert (lu["constructeur"], lu["annee"], lu["quartier"], lu["source"]) == ("", annee, "Ici", "OpenStreetMap, voie 1")
        assert (lu["type"], lu["vitesse"], "code_fiche" in lu) == ("téléski", 2.0, False)


def test_ligne_coupee_aux_gares_intermediaires_et_arrets(tmp_path):
    """Une ligne de la carte à gares en ligne (Jardin Alpin) : coupée en tronçons droits d'une gare à l'autre, profil
    relu sur le relief, pylônes reportés ; arrêt réel déclaré à part dans gares.json ; rejouable."""
    np = pytest.importorskip("numpy")       # (la fabrication en ligne n'a pas numpy : test sauté là-bas)
    from releve_station import Repere
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    nx, nz, pas = 41, 41, 25.0
    x0 = z0 = -500.0
    xs = x0 + np.arange(nx) * pas
    zs = z0 + np.arange(nz) * pas
    relief = (1000.0 - 0.5 * zs[:, None] + 0.0 * xs[None, :]).astype("<f4")      # pente vers le nord (z < 0)
    (r / "relief.f32").write_bytes(relief.tobytes())
    (r / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": x0, "z0": z0, "pas": pas}), encoding="utf-8")
    (r / "station.json").write_text(json.dumps({"origine": {"lat": 45.0, "lon": 6.0}}), encoding="utf-8")
    rep = Repere(45.0, 6.0)
    aval, gare, amont = rep.geo(0.0, 200.0), rep.geo(60.0, 0.0), rep.geo(0.0, -200.0)
    (r / "tcd_essai.json").write_text(json.dumps({
        "cle": "tcd_essai", "nom": "Essai", "aval": list(aval), "amont": list(amont), "altitude_aval": 900.0,
        "profil": [[0.0, 0.0], [400.0, 200.0]],
        "pylones": [{"d": 100.0, "montee": [[8, "S"]], "descente": [[6, "S"]]},
                    {"d": 300.0, "montee": [[8, "S"]], "descente": [[6, "S"]]}]}), encoding="utf-8")
    regl = {"decoupes": {"tcd_essai": [list(gare)]}, "troncons": [["tcd_essai_1", "tcd_essai_2", "arret"]]}
    bilan = completer_station.completer(r, regl)
    assert bilan["decoupes"] == 1 and bilan["arrets"] == 1
    assert not (r / "tcd_essai.json").exists() and (r / "tcd_essai.json.avant_decoupe").is_file()
    t1 = json.loads((r / "tcd_essai_1.json").read_text(encoding="utf-8"))
    t2 = json.loads((r / "tcd_essai_2.json").read_text(encoding="utf-8"))
    longueur = (60.0 ** 2 + 200.0 ** 2) ** 0.5
    assert t1["nom"] == "Essai 1" and abs(t1["profil"][-1][0] - longueur) < 0.05
    assert abs(t1["altitude_aval"] - 900.0) < 0.05 and abs(t1["profil"][-1][1] - 100.0) < 0.05
    assert abs(t2["altitude_aval"] - 1000.0) < 0.05 and abs(t2["profil"][-1][1] - 100.0) < 0.05
    # pylône à mi-tronçon sur l'axe entier → à mi-tronçon sur le tronçon droit
    assert [abs(q["d"] - longueur / 2) < 0.05 for q in t1["pylones"] + t2["pylones"]] == [True, True]
    assert t1["amont"] == t2["aval"]
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["jumelages"] == [["tcd_essai_1", "tcd_essai_2", "continu"]] and g["arrets"] == [["tcd_essai_1", "tcd_essai_2"]]
    avant = (r / "tcd_essai_1.json").read_text(encoding="utf-8")
    completer_station.completer(r, regl)
    assert (r / "tcd_essai_1.json").read_text(encoding="utf-8") == avant
    for mauvais in ({"troncons": [["tcd_essai_1", "tcd_essai_2", "vite"]]}, {"decoupes": {"tcd_absent": [list(gare)]}}):
        with pytest.raises(SystemExit):
            completer_station.completer(r, mauvais)
    # gare d'angle (Grand Paradis) : « angles » à part, pas d'« arrets »
    bilan = completer_station.completer(r, {"troncons": [["tcd_essai_1", "tcd_essai_2", "angle"]]})
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert bilan["angles"] == 1 and "arrets" not in g and g["angles"] == [["tcd_essai_1", "tcd_essai_2"]]
    assert g["jumelages"] == [["tcd_essai_1", "tcd_essai_2", "continu"]]


def test_gare_aval_decalee_en_travers_et_rejouable(tmp_path):
    """Gare aval déplacée en travers de la ligne (télésiège des 3 Vallées, quai sur celui du funitel voisin) : à droite
    en regardant l'amont, amont fixe, altitude et profil relus sur le relief, pylônes à la même fraction ; rejouable."""
    np = pytest.importorskip("numpy")
    from releve_station import Repere
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    nx, nz, pas = 41, 41, 25.0
    x0 = z0 = -500.0
    xs = x0 + np.arange(nx) * pas
    zs = z0 + np.arange(nz) * pas
    relief = (1000.0 - 0.5 * zs[:, None] + 0.1 * xs[None, :]).astype("<f4")   # monte vers le nord et vers l'est
    (r / "relief.f32").write_bytes(relief.tobytes())
    (r / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": x0, "z0": z0, "pas": pas}), encoding="utf-8")
    (r / "station.json").write_text(json.dumps({"origine": {"lat": 45.0, "lon": 6.0}}), encoding="utf-8")
    rep = Repere(45.0, 6.0)
    (r / "tsd_essai.json").write_text(json.dumps({
        "cle": "tsd_essai", "aval": list(rep.geo(0.0, 200.0)), "amont": list(rep.geo(0.0, -200.0)), "altitude_aval": 905.0,
        "profil": [[0.0, 0.0], [400.0, 200.0]], "estime": [],
        "pylones": [{"d": 100.0, "montee": [[8, "S"]], "descente": [[6, "S"]]}]}), encoding="utf-8")
    regl = {"lignes": {"tsd_essai": {"decalage_aval_droite": 10.0}}}
    completer_station.completer(r, regl)
    lg = json.loads((r / "tsd_essai.json").read_text(encoding="utf-8"))
    x, z = rep.local(*lg["aval"])
    assert abs(x - 10.0) < 0.05 and abs(z - 200.0) < 0.05          # ligne vers le nord : la droite est l'est
    assert lg["amont"] == list(rep.geo(0.0, -200.0)) and lg["aval_releve"] == list(rep.geo(0.0, 200.0))
    assert abs(lg["altitude_aval"] - 906.0) < 0.05                   # 905 + 0,1 × 10 m vers l'est
    longueur = (10.0 ** 2 + 400.0 ** 2) ** 0.5
    assert abs(lg["profil"][-1][0] - longueur) < 0.05 and abs(lg["profil"][-1][1] - 199.0) < 0.05
    assert abs(lg["pylones"][0]["d"] - 100.0 * longueur / 400.0) < 0.05
    assert "position de la gare aval" in lg["estime"]
    avant = (r / "tsd_essai.json").read_text(encoding="utf-8")
    completer_station.completer(r, regl)
    assert (r / "tsd_essai.json").read_text(encoding="utf-8") == avant
    for mauvais in (0.0, 25.0, "13"):
        with pytest.raises(SystemExit):
            completer_station.completer(r, {"lignes": {"tsd_essai": {"decalage_aval_droite": mauvais}}})


def _ligne(r: Path, cle: str, famille: str, aval, amont, altitude: float) -> None:
    """Ligne droite sur un plat, un pylône tous les 100 m."""
    import math
    lg = math.hypot((amont[0] - aval[0]) * 111_320.0, (amont[1] - aval[1]) * 111_320.0 * math.cos(math.radians(aval[0])))
    (r / f"{cle}.json").write_text(json.dumps({
        "cle": cle, "famille": famille, "aval": list(aval), "amont": list(amont), "altitude_aval": altitude,
        "profil": [[0.0, 0.0], [lg, 0.0]], "pylones": [{"d": float(d)} for d in range(100, int(lg) - 50, 100)]}),
        encoding="utf-8")


def test_croisements_deduits_imposes_interdits(tmp_path):
    r = releve(tmp_path)
    # deux télésièges en croix sur un plat, câbles à la même hauteur au croisement : candidat, mesuré par le moteur
    _ligne(r, "tsd_a", "telesiege_debrayable", (45.0, 6.0), (45.0, 6.02), 1500.0)
    _ligne(r, "tsd_b", "telesiege_debrayable", (44.995, 6.01), (45.005, 6.01), 1500.0)
    # un téléski qui croise tsd_a au fond d'un creux de 30 m : candidat aussi (l'écart, c'est le moteur qui le mesure),
    # téléski dessous
    _ligne(r, "tk_c", "teleski", (44.996, 6.004), (45.004, 6.004), 1470.0)
    paires, candidats, detail, hauteurs = completer_station.croisements(r, None)
    assert hauteurs == []
    assert len(detail) == 2 and paires == []
    assert ["tsd_a", "tk_c"] in candidats and len(candidats) == 2
    assert ["tsd_a", "tsd_b"] in candidats or ["tsd_b", "tsd_a"] in candidats
    assert completer_station.croisements(r, {"interdire": [["tsd_b", "tsd_a"]]})[1] == [["tsd_a", "tk_c"]]
    imp = completer_station.croisements(r, {"imposer": [["tk_c", "tsd_a"]]})
    assert imp[0] == [["tk_c", "tsd_a"]] and len(imp[1]) == 1
    for mauvais in ({"imposer": [["tsd_a", "tph_essai"]]}, {"imposer": [["tsd_a", "absente"]]},
                    {"imposer": [["tsd_a", "tsd_b"]], "interdire": [["tsd_b", "tsd_a"]]}, {"forcer": []},
                    {"pylones": [["tsd_a", 99, 0, 10]]}, {"pylones": [["tsd_a", 0, 12, 10]]},
                    {"pylones": [["absente", 0, 0, 10]]}, {"pylones": [["tsd_a", 0, 0]]}):
        with pytest.raises(SystemExit):
            completer_station.croisements(r, mauvais)
    bilan = completer_station.completer(r, {})
    assert bilan["croisements_candidats"] == 2 and "croisements" not in bilan
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["croisements_candidats"] == candidats and "croisements" not in g
    completer_station.completer(r, {"croisements": {"imposer": [["tsd_a", "tsd_b"]]}})
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["croisements"] == [["tsd_a", "tsd_b"]] and g["croisements_candidats"] == [["tsd_a", "tk_c"]]
    # hauteur bornée du pylône voisin d'un croisement
    assert completer_station.completer(r, {"croisements": {"pylones": [["tsd_a", 1, 0, 9.5]]}})["hauteurs_croisement"] == 1
    g = json.loads((r / "moteur" / "gares.json").read_text(encoding="utf-8"))
    assert g["hauteurs_croisement"] == [["tsd_a", 1, 0.0, 9.5]]


def test_hors_domaine_retire_et_rejouable(tmp_path):
    """Ligne d'une station voisine prise dans l'emprise : retirée par sa clé, deux fois de suite sans erreur."""
    r = releve(tmp_path)
    lg = json.loads((r / "tph_essai.json").read_text(encoding="utf-8"))
    (r / "tk_voisin.json").write_text(json.dumps(dict(lg, cle="tk_voisin")), encoding="utf-8")
    (r / "station.json").write_text("{}", encoding="utf-8")
    for _ in range(2):
        completer_station.completer(r, {"hors_domaine": ["tk_voisin"]})
        assert not (r / "tk_voisin.json").exists() and (r / "tph_essai.json").is_file()
    for mauvaise in ("station", "../ailleurs", 3):
        with pytest.raises(SystemExit):
            completer_station.completer(r, {"hors_domaine": [mauvaise]})
    assert (r / "station.json").is_file()


def test_gare_amont_reportee_a_sa_place_mesuree_et_rejouable(tmp_path):
    """Bout de la voie de la carte en deçà de la vraie poulie de retour (deux téléskis des Portes du Soleil) : amont
    reporté, profil relu sur le relief, pylônes gardés ; rejouable ; plus de 200 m refusés."""
    np = pytest.importorskip("numpy")
    from releve_station import Repere
    r = tmp_path / "releve"
    (r / "moteur").mkdir(parents=True)
    zs = -500.0 + np.arange(41) * 25.0
    (r / "relief.f32").write_bytes(np.repeat((1000.0 - 0.5 * zs)[:, None], 41, axis=1).astype("<f4").tobytes())
    (r / "relief.grille").write_text(json.dumps({"nx": 41, "nz": 41, "x0": -500.0, "z0": -500.0, "pas": 25.0}), encoding="utf-8")
    (r / "station.json").write_text(json.dumps({"origine": {"lat": 45.0, "lon": 6.0}}), encoding="utf-8")
    rep = Repere(45.0, 6.0)
    (r / "tk_essai.json").write_text(json.dumps({
        "cle": "tk_essai", "aval": list(rep.geo(0.0, 200.0)), "amont": list(rep.geo(0.0, 0.0)), "altitude_aval": 900.0,
        "profil": [[0.0, 0.0], [200.0, 100.0]], "estime": [], "pylones": [{"d": 100.0}]}), encoding="utf-8")
    regl = {"lignes": {"tk_essai": {"amont_mesure": [float(v) for v in rep.geo(0.0, -150.0)]}}}
    completer_station.completer(r, regl)
    avant = (r / "tk_essai.json").read_text(encoding="utf-8")
    lg = json.loads(avant)
    assert abs(lg["profil"][-1][0] - 350.0) < 0.05 and abs(lg["profil"][-1][1] - 175.0) < 0.05
    assert lg["pylones"][0]["d"] == 100.0
    completer_station.completer(r, regl)
    assert (r / "tk_essai.json").read_text(encoding="utf-8") == avant
    with pytest.raises(SystemExit):
        completer_station.completer(r, {"lignes": {"tk_essai": {"amont_mesure": [45.0, 6.1]}}})
