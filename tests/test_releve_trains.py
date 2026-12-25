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


def test_altitudes_imposees_en_tunnel():
    """Un long tunnel à deux arrêts d'altitude publiée : la voie passe par eux, sans dépasser 250 ‰, raccordée (pas de
    cassure aux arrêts ni au portail), et le dehors du tunnel ne bouge pas."""
    m = _module()
    d = np.arange(0.0, 6000.0 + 1.0, 10.0)
    y = 2000.0 + 0.10 * d                                  # (la droite d'un portail à l'autre du relevé)
    tunnels = [[1000.0, 6000.0]]
    noeuds = [(3000.0, 2580.0), (5950.0, 3000.0), (400.0, 1234.0)]          # (le dernier : hors tunnel, ignoré)
    z = m.imposer_altitudes(d, y, tunnels, noeuds)
    assert abs(float(np.interp(3000.0, d, z)) - 2580.0) < 0.1 and abs(float(np.interp(5950.0, d, z)) - 3000.0) < 0.1
    assert np.allclose(z[d < 900.0], y[d < 900.0])
    pente = np.diff(z) / np.diff(d)
    assert float(np.max(np.abs(pente))) <= 0.25 + 1e-6
    # (rayon vertical le plus court : variation de pente d'un pas de 10 m au suivant)
    assert 10.0 / float(np.max(np.abs(np.diff(pente)))) > 400.0
    assert abs(pente[-1] - pente[-3]) < 1e-6                # (terminus : pas de cassure au bout)
    with pytest.raises(ValueError):
        m.imposer_altitudes(d, y, tunnels, [(3000.0, 2640.0), (3400.0, 2800.0)])        # (400 ‰ entre deux arrêts)


def test_nom_affiche():
    m = _module()
    assert m.nom_affiche("R12: Val => Mi-pente => Sommet") == "Val – Mi-pente – Sommet"
    assert m.nom_affiche("Train 68: Val => Sommet") == "Val – Sommet"
    assert m.nom_affiche("Train du Sommet") == "Train du Sommet"
    assert m.nom_affiche("Tramway du Sommet : Le Haut => Le Bas") == "Tramway du Sommet : Le Haut => Le Bas"


def test_complement_altitudes_et_arrets_non_desservis(tmp_path):
    nx = nz = 201
    relief = (1000.0 + (nz - 1 - np.arange(nz))[:, None] * 2.5 + np.zeros((nz, nx))).astype("<f4")
    relief.tofile(tmp_path / "relief.f32")
    (tmp_path / "relief.grille").write_text(json.dumps({"nx": nx, "nz": nz, "x0": -2500.0, "z0": -2500.0, "pas": 25.0}))
    (tmp_path / "station.json").write_text(json.dumps({"origine": {"lat": 46.0, "lon": 7.0}}))
    osm = {"elements": [
        {"type": "way", "id": 1, "tags": {"railway": "narrow_gauge", "gauge": "1000", "rack": "strub"},
         "geometry": [{"lat": la, "lon": 7.0} for la in (45.985, 45.990)]},
        {"type": "way", "id": 2, "tags": {"railway": "narrow_gauge", "gauge": "1000", "rack": "strub", "tunnel": "yes"},
         "geometry": [{"lat": la, "lon": 7.0} for la in (45.990, 46.000, 46.015)]},
        {"type": "node", "id": 8, "lat": 46.000, "lon": 7.0, "tags": {"railway": "halt", "name": "Fenêtre"}},
        {"type": "node", "id": 9, "lat": 46.0145, "lon": 7.0, "tags": {"railway": "station", "name": "Col"}},
        {"type": "relation", "id": 50, "tags": {"route": "train", "name": "R9: Val => Col"},
         "members": [{"type": "way", "ref": 1, "role": ""}, {"type": "way", "ref": 2, "role": ""}]}]}
    m = _module()
    sans = m.relever(tmp_path, osm)[0]
    assert sans["cle"] == "crem_r9_val_col" and sans["nom"] == "Val – Col"
    regle = {"crem_r9_val_col": {"altitudes": {"Fenêtre": 1180.0}, "arrets_non_desservis": ["Fenêtre"],
                                 "cavernes": {"Col": {"voies": 2, "hauteur": 7.0}}}}
    avec = m.relever(tmp_path, osm, None, regle)[0]
    assert next(a for a in avec["arrets"] if a["nom"] == "Col")["caverne"] == {"voies": 2, "hauteur": 7.0}

    def altitude(t, ou):
        tr, cumul = t["trace"], 0.0
        for a, b in zip(tr, tr[1:]):
            pas = ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) ** 0.5
            if cumul + pas >= ou:
                return a[2] + (b[2] - a[2]) * (ou - cumul) / pas
            cumul += pas
        return tr[-1][2]

    fenetre = next(a for a in avec["arrets"] if a["nom"] == "Fenêtre")
    assert fenetre.get("desservi") is False and "desservi" not in next(a for a in avec["arrets"] if a["nom"] == "Col")
    assert abs(altitude(avec, fenetre["d"]) - 1180.0) < 0.5 and abs(altitude(sans, fenetre["d"]) - 1180.0) > 20.0
    assert any("altitude publiée" in e for e in avec["estime"])
    with pytest.raises(SystemExit):
        m.relever(tmp_path, osm, None, {"crem_r9_val_col": {"altitudes": {"Inconnu": 1500.0}}})


def test_profil_raccorde_au_dessus_du_sol():
    """Profil raccordé : au-dessus du sol après le lissage du jeu, rayon vertical et pente tenus, points fixes intacts."""
    pytest.importorskip("scipy", reason="le raccord du profil demande scipy")
    rt = _module()
    d = np.arange(0.0, 1200.0, 2.0)
    y = 1000.0 + 0.10 * d
    bas = y - 1.0 + 6.0 * np.exp(-((d - 600.0) / 25.0) ** 2)        # une bosse du sol de 5 m au-dessus de la voie
    bas[(d > 880) & (d < 960)] = -np.inf                              # un ouvrage : pas de sol
    fixes = d < 100.0
    neuf = rt.raccorder_profil(d, y, bas, 320.0, 0.25, 12.0, fixes)
    assert np.all(neuf[fixes] == y[fixes])
    assert np.max(np.abs(np.diff(neuf, 2))) <= 4.0 / 320.0 + 1e-6
    assert np.max(np.abs(np.diff(neuf))) <= 0.25 * 2.0 + 1e-6
    lisse = rt.lissage_du_jeu(neuf, 6)
    assert np.all(lisse[~fixes] >= bas[~fixes] - 1e-6)
    assert 4.5 < neuf[300] - y[300] < 6.5 and abs(neuf[-1] - y[-1]) < 0.01      # (levé à la bosse seulement)


def test_coupe_au_rebroussement():
    """Une pointe où la voie repart en arrière : deux parties, arrêtées où les voies sont à l'entraxe de gare."""
    import math
    rt = _module()
    aller = [[float(x), 0.0, 0] for x in range(0, 501, 50)]
    retour = [[500.0 - 20.0 * k, 2.0 * k, 0] for k in range(1, 26)]
    suite = aller + [list(aller[-1])] + retour                        # (point doublé à la jonction)
    a, b = rt.couper_au_rebroussement(suite, [(480.0, 0.0)])
    assert a[0][0] == 0.0 and b[-1] == retour[-1]
    assert rt.ENTRAXE_GARE <= math.dist(a[-1][:2], b[0][:2]) < rt.ENTRAXE_GARE + 0.5
    assert rt.couper_au_rebroussement(aller, [(480.0, 0.0)]) is None
    assert rt.couper_au_rebroussement(suite, [(0.0, 900.0)]) is None
