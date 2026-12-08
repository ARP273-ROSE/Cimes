"""Trains d'une station : deux voies mises bout à bout, un tunnel, un arrêt, une desserte en double écartée."""
import importlib.util
import json
from pathlib import Path

import pytest

np = pytest.importorskip("numpy", reason="le relevé des trains demande numpy (outil hors du jeu)")

RACINE = Path(__file__).resolve().parent.parent


def _module():
    spec = importlib.util.spec_from_file_location("releve_trains", RACINE / "outils" / "releve_trains.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_trains_releves(tmp_path):
    nx = nz = 201                                       # (5 km de côté, pente régulière vers le nord)
    relief = (1000.0 + (nz - 1 - np.arange(nz))[:, None] * 2.5 + np.zeros((nz, nx))).astype("<f4")
    relief.tofile(tmp_path / "relief.f32")
    (tmp_path / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": -2500.0, "z0": -2500.0, "pas": 25.0}))
    (tmp_path / "station.json").write_text(json.dumps({"origine": {"lat": 46.0, "lon": 7.0}}))

    def voie(ident, lats, **tags):
        return {"type": "way", "id": ident, "tags": {"railway": "narrow_gauge", "gauge": "1000", **tags},
                "geometry": [{"lat": la, "lon": 7.0} for la in lats]}

    osm = {"elements": [
        voie(1, [45.990, 45.995, 46.000], rack="abt"),
        voie(2, [46.010, 46.005, 46.000], rack="abt", tunnel="yes"),          # (tracée dans l'autre sens)
        voie(3, [45.990, 45.9901], service="yard"),
        {"type": "node", "id": 9, "lat": 45.995, "lon": 7.0001, "tags": {"railway": "station", "name": "Mi-pente"}},
        {"type": "relation", "id": 50, "tags": {"route": "train", "name": "Train du Sommet"},
         "members": [{"type": "way", "ref": 1, "role": ""}, {"type": "way", "ref": 2, "role": ""}, {"type": "way", "ref": 3, "role": ""}]},
        {"type": "relation", "id": 51, "tags": {"route": "train", "name": "Même voie, autre desserte"},
         "members": [{"type": "way", "ref": 1, "role": ""}]},
    ]}
    trains = _module().relever(tmp_path, osm)
    assert [t["cle"] for t in trains] == ["crem_train_du_sommet"]
    t = trains[0]
    assert t["cremaillere"] == "abt" and t["ecartement"] == 1000
    assert abs(t["longueur"] - 2226.4) < 5.0 and 150.0 < t["denivelee"] < 230.0
    assert t["trace"][0][2] < t["trace"][-1][2]                               # (du bas vers le haut)
    assert [a["nom"] for a in t["arrets"]] == ["Mi-pente"] and abs(t["arrets"][0]["d"] - 556.6) < 15.0
    assert len(t["tunnels"]) == 1 and abs(t["tunnels"][0][0] - 1113.2) < 15.0


def test_voie_relevee_au_metre(tmp_path):
    """Sur le relief au mètre d'un pack : la voie suit la plateforme à 10 %, sans prendre la galerie qui la couvre
    (non signalée sur la carte) ni le ravin sous le pont."""
    nx = nz = 201
    relief = (1000.0 + (nz - 1 - np.arange(nz))[:, None] * 2.5 + np.zeros((nz, nx)) + 30.0).astype("<f4")   # (25 m : 30 m trop haut)
    relief.tofile(tmp_path / "relief.f32")
    (tmp_path / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": -2500.0, "z0": -2500.0, "pas": 25.0}))
    (tmp_path / "station.json").write_text(json.dumps({"origine": {"lat": 46.0, "lon": 7.0}}))
    tuiles = tmp_path / "pack" / "mnt"
    tuiles.mkdir(parents=True)
    for ti in (0, 2000):                                # (la voie court à x = 0 : colonne 2500, tuiles de la colonne 2000)
        i = ti + np.arange(2000)[:, None]
        sol = 1000.0 + (5000 - i) * 0.1 + np.zeros((2000, 2000))
        sol[(i[:, 0] >= 2800) & (i[:, 0] < 2820)] += 10.0                     # galerie : z de 300 à 320 m
        sol[(i[:, 0] >= 1900) & (i[:, 0] < 1960)] -= 20.0                     # ravin : z de -600 à -540 m
        sol.astype("<f4").tofile(tuiles / ("%05d_02000.bin" % ti))
    m = 111320.0

    def voie(ident, z0, z1, **tags):
        return {"type": "way", "id": ident, "tags": {"railway": "narrow_gauge", "gauge": "1000", "rack": "abt", **tags},
                "geometry": [{"lat": 46.0 - z / m, "lon": 7.0} for z in (z0, z1)]}

    osm = {"elements": [voie(1, 1000.0, -530.0), voie(2, -530.0, -610.0, bridge="yes"), voie(3, -610.0, -1000.0),
                        {"type": "relation", "id": 60, "tags": {"route": "train", "name": "Train du Sommet"},
                         "members": [{"type": "way", "ref": k, "role": ""} for k in (1, 2, 3)]}]}
    module = _module()
    t = module.relever(tmp_path, osm, tuiles)[0]
    assert t["au_metre_pct"] == 100.0 and len(t["ponts"]) == 1 and not t["tunnels"]
    assert abs(t["ponts"][0][0] - 1530.0) < 5.0 and abs(t["ponts"][0][1] - 1610.0) < 5.0
    assert 9.5 < t["pente_maxi_pct"] < 10.5
    ecarts = [abs(y - (1000.0 + (2500.0 - z) * 0.1)) for _, z, y in t["trace"]]
    assert max(ecarts) < 0.3
    assert "altitude de la voie (relief à 25 m lissé)" not in t["estime"]
    # sans le pack, la même voie reste sur le relief à 25 m
    assert "altitude de la voie (relief à 25 m lissé)" in module.relever(tmp_path, osm)[0]["estime"]
