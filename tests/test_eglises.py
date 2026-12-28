"""Églises et chapelles (outils/eglises.py) : fiches complètes, formes de la région, pièces lisibles par le moteur, rien sur une
piste ni sous une ligne."""
import json
import math
import re
import sys
from pathlib import Path

import pytest

DEPOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DEPOT / "outils"))
import eglises  # noqa: E402

FICHES = sorted((DEPOT / "outils" / "complements" / "eglises").glob("*.json"))
STATIONS = [p.stem for p in FICHES]
ORIGINE = (45.9, 6.8)
BULBES = ("bulbe", "bulbe_double", "bulbe_lanternon", "aiguille_lanterne")
# nombre d'arguments de chaque pièce, comme ARGUMENTS de moteur/scripts/eglises.gd
ARGUMENTS = {"V": 14, "A": 12, "B": 9, "P": 9, "C": 7, "F": 9, "X": 5}
TEINTES = {"V": (10, 12), "A": (10, 12), "B": (8,), "P": (6,), "C": (7,), "F": (9,), "R": (6,)}


def fiches(station):
    return eglises.lire_fiches(station)["eglises"]


def coins(f, origine):
    x, z = eglises.en_jeu(f, origine)
    a = math.radians(f["cap"] - 90)
    c, s = math.cos(a), math.sin(a)
    u0, u1, w0, w1 = eglises.emprise(f)
    return [(x + u * c - w * s, z + u * s + w * c) for u, w in ((u0, w0), (u1, w0), (u1, w1), (u0, w1))]


def separes(a, b):
    """Vrai si une droite sépare les deux rectangles."""
    for p in (a, b):
        for k in range(4):
            nx, ny = p[k][1] - p[k - 1][1], p[k - 1][0] - p[k][0]
            pa, pb = [nx * x + ny * y for x, y in a], [nx * x + ny * y for x, y in b]
            if max(pa) <= min(pb) or max(pb) <= min(pa):
                return True
    return False


def test_onze_stations_et_la_prochaine():
    assert len(STATIONS) == 12 and "tignes-val-disere" in STATIONS and "megeve-contamines-saisies" in STATIONS


@pytest.mark.parametrize("station", STATIONS)
def test_place_forme_source(station):
    vus = set()
    for f in fiches(station):
        ou = "%s %s" % (f["id"], f["nom"])
        assert f["id"] not in vus, ou
        vus.add(f["id"])
        assert 44.5 < f["place"][0] < 47.2 and 2.4 < f["place"][1] < 8.4, ou
        assert 0 <= f["cap"] <= 360 and len(f["nef"]) == 4 and all(math.isfinite(v) for v in f["nef"]), ou
        L, l, he, hf = f["nef"]
        assert 1.5 < L < 70 and 1.5 < l < 40 and 1.0 < he <= hf < 25, ou
        assert f["source"] and f["mesure"] in ("lidar", "emprise") and isinstance(f["estime"], list), ou
        assert all(e in eglises.ELEMENTS for e in f["facade"]), ou
        eglises.hexa(f["murs"]), eglises.hexa(f["couverture"])
        if f["mesure"] == "emprise" or not f["vu"]:
            assert f["estime"], ou + " : rien n'est dit estimé"
        for c in eglises._clochers(f):
            assert c["forme"] == "mur" or c["forme"] in eglises.FORMES, ou
            assert c["haut"] > c["fut"] > c.get("base", 0) and c["haut"] < 60 and 0.8 <= c["cote"] <= 10, ou


@pytest.mark.parametrize("station", STATIONS)
def test_bulbe_savoyard_en_savoie_seulement(station):
    for f in fiches(station):
        for c in eglises._clochers(f):
            if c["forme"] in BULBES:
                assert f["region"] == "savoie" and f["vu"], "%s %s : bulbe sans photo ou hors de Savoie" % (f["id"], f["nom"])


@pytest.mark.parametrize("station", STATIONS)
def test_noms_de_lieux_seulement(station):
    # une église porte le nom d'un saint ou d'un lieu : ni architecte, ni auteur de photo, ni marque
    for f in fiches(station):
        t = json.dumps(f, ensure_ascii=False).lower()
        assert not re.search(r"\barchitecte|photographe|\bauteur|\bpar [a-z]+ [a-z]+\b|©|user:|@", t), f["id"]


@pytest.mark.parametrize("station", STATIONS)
def test_aucun_doublon(station):
    c = [(f, coins(f, ORIGINE)) for f in fiches(station)]
    for i, (f, a) in enumerate(c):
        for g, b in c[:i]:
            assert separes(a, b), "%s et %s se chevauchent" % (f["id"], g["id"])


@pytest.mark.parametrize("station", STATIONS)
def test_pieces_lisibles_par_le_moteur(station):
    d = eglises.assembler(station, ORIGINE)
    n = len(d["teintes"])
    assert len(d["eglises"]) == sum(not f.get("relevee") for f in fiches(station))
    assert len(json.dumps(d, ensure_ascii=False, separators=(",", ":"))) < 100_000
    for e in d["eglises"]:
        assert 0 < len(e["e"]) < 160, e["n"]
        for p in e["e"]:
            assert all(isinstance(v, int) and abs(v) <= 20000 for v in p[1:]), (e["n"], p)
            if p[0] == "R":
                assert len(p) >= 12 and len(p) % 2 == 0 and 3 <= p[4] <= 16, (e["n"], p)
            else:
                assert len(p) - 1 == ARGUMENTS[p[0]], (e["n"], p)
            assert all(0 <= p[k] < n for k in TEINTES.get(p[0], ())), (e["n"], p)


@pytest.mark.parametrize("station", STATIONS)
def test_ni_sur_une_piste_ni_sous_une_ligne(station):
    dossier = DEPOT / "target" / "releves" / station
    if not (dossier / "moteur" / "pistes.json").exists():
        pytest.skip("relevé absent")
    shapely = pytest.importorskip("shapely.geometry")
    s = json.loads((dossier / "station.json").read_text(encoding="utf-8"))
    o = (s["origine"]["lat"], s["origine"]["lon"])

    def jeu(q):
        return eglises.en_jeu({"place": q}, o)
    traits = [(p[0], 1.5, shapely.LineString(list(zip(p[2][::2], p[2][1::2])))) for p in json.loads(
        (dossier / "moteur" / "pistes.json").read_text(encoding="utf-8")) if len(p[2]) > 3]
    for f in dossier.glob("*.json"):
        t = json.loads(f.read_text(encoding="utf-8"))
        if isinstance(t, dict) and t.get("aval") and t.get("amont"):
            traits.append((t["nom"], float(t.get("voie") or 6) / 2 + 2, shapely.LineString([jeu(q) for q in t.get("axe") or [t["aval"], t["amont"]]])))
    for f in fiches(station):
        b = shapely.Polygon(coins(f, o))
        for nom, marge, t in traits:
            assert t.distance(b) > marge, "%s %s : sur « %s »" % (f["id"], f["nom"], nom)


def test_repli_option_coupee():
    """Tant que « --eglises » manque, le module ne lit rien ; et le décor ne retire une église (carte ou relevé) que si le
    module en dessine une à sa place. (Le banc banc_eglises.gd --repli le vérifie en marche.)"""
    code = open(DEPOT / "moteur/scripts/eglises.gd", encoding="utf-8").read()
    corps = code.split("static func octets()")[1].split("\n\n\n")[0]
    assert corps.index("if not allumees():") < corps.index("DonneesStation.octets")
    decor = open(DEPOT / "moteur/scripts/decor_pc.gd", encoding="utf-8").read()
    lignes = [x.strip() for x in decor.split("\n") if "eglises.couvre(" in x]
    assert len(lignes) == 2                       # la carte, les relevés
    assert all("eglises != null and eglises.couvre(" in x for x in lignes)
