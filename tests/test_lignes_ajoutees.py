"""Remontée absente de la carte, ajoutée par le complément (completer_station.ajouter_ligne)."""
import json
import sys
from pathlib import Path

import pytest

np = pytest.importorskip("numpy")

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "outils"))
import completer_station  # noqa: E402

M = 111320.0


def releve(tmp_path) -> Path:
    # plan incliné : 0,4 m de montée par mètre vers le nord (z décroît)
    n, pas = 81, 25.0
    z = np.arange(n) * pas - 1000.0
    np.repeat((1000.0 - 0.4 * z)[:, None], n, axis=1).astype("<f4").tofile(tmp_path / "relief.f32")
    (tmp_path / "relief.grille").write_text(json.dumps({"nx": n, "nz": n, "x0": -1000.0, "z0": -1000.0, "pas": pas}))
    (tmp_path / "station.json").write_text(json.dumps({"nom": {"fr": "Essai"}, "origine": {"lat": 45.0, "lon": 3.0}}))
    return tmp_path


def ligne(**k) -> dict:
    return {"nom": "Vieille", "famille": "telepherique", "aval": [45.0, 3.0], "amont": [45.0 + 800.0 / M, 3.0],
            "pylones_geo": [[45.0 + 600.0 / M, 3.0]], **k}


def test_profil_et_pylone_sur_le_relief(tmp_path):
    r = releve(tmp_path)
    for _ in range(2):          # rejouable
        completer_station.ajouter_ligne(r, "tph30_vieille", ligne())
    d = json.loads((r / "tph30_vieille.json").read_text(encoding="utf-8"))
    assert d["profil"][-1][0] == pytest.approx(800.0, abs=3.0)
    assert d["profil"][-1][1] == pytest.approx(320.0, abs=2.0)
    assert [p["d"] for p in d["pylones"]] == [pytest.approx(600.0, abs=3.0)]
    assert "pylones_geo" not in d and d["station"] == "Essai"


@pytest.mark.parametrize("cle, d", [
    ("station", ligne()), ("../x", ligne()), ("courte", ligne(amont=[45.0 + 20.0 / M, 3.0])),
    ("loin", ligne(pylones_geo=[[45.0 + 600.0 / M, 3.001]]))])
def test_refus(tmp_path, cle, d):
    with pytest.raises(SystemExit):
        completer_station.ajouter_ligne(releve(tmp_path), cle, d)


def test_ligne_coudee_et_ses_anciennes_pistes(tmp_path):
    r = releve(tmp_path)
    coude = [45.0 + 400.0 / M, 3.0004]
    pistes = [{"nom": "Vieille piste", "couleur": 2, "avec": "tk_vieux", "source": "photo d'époque",
               "points": [[45.0 + 780.0 / M, 3.001, "vu"], [45.0 + 20.0 / M, 3.001, "estime"]]}]
    completer_station.completer(r, {"lignes_ajoutees": {"tk_vieux": ligne(famille="teleski", axe_geo=[coude], pylones_geo=[])},
                                    "pistes_anciennes": pistes})
    d = json.loads((r / "tk_vieux.json").read_text(encoding="utf-8"))
    assert d["axe"][1] == coude and "axe_geo" not in d
    (p,) = json.loads((r / "moteur" / "pistes_plus.json").read_text(encoding="utf-8"))
    assert p[0] == "Vieille piste" and p[3] == {"avec": "tk_vieux"} and len(p[2]) == 4 and p[2][1] < p[2][3]
    for faux in ({"avec": "tk_absent"}, {"source": ""}, {"points": [[45.0, 3.0, "sûr"], [45.1, 3.0, "vu"]]}):
        with pytest.raises(SystemExit):
            completer_station.completer(r, {"pistes_anciennes": [dict(pistes[0], **faux)]})


def test_ligne_a_virage_suit_ses_pylones(tmp_path):
    r = releve(tmp_path)
    pyl = [[45.0 + 200.0 / M, 3.0005], [45.0 + 400.0 / M, 3.001], [45.0 + 600.0 / M, 3.0005]]     # 79 m à l'est au milieu
    lg = ligne(famille="telesiege_fixe", pylones_geo=pyl, axe_sur_pylones=True)
    completer_station.completer(r, {"lignes_ajoutees": {"tsf3_vieux": lg}, "cables": {"tsf3_vieux": {"masse_vehicule": 130}}})
    d = json.loads((r / "tsf3_vieux.json").read_text(encoding="utf-8"))
    assert d["axe"][1:-1] == pyl and "axe_sur_pylones" not in d and len(d["pylones"]) == 3
    c = json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"]["tsf3_vieux"]
    assert c["axe_pylones"] == pyl and c["masse_vehicule"] == 130
    with pytest.raises(SystemExit):
        completer_station.ajouter_ligne(r, "tsf3_envers", dict(lg, pylones_geo=pyl[::-1]))
