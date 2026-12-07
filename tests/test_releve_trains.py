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
