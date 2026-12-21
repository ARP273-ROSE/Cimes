"""Tapis d'embarquement : une source par ligne, jamais une vitesse changée, rejouable."""
import json
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE / "outils"))
import tapis_remontees as T  # noqa: E402


def test_table_sourcee_et_sans_doute():
    t = json.loads(T.TABLE.read_text(encoding="utf-8"))
    for station, lignes in t["tapis"].items():
        for cle, source in lignes.items():
            assert cle.startswith("tsf") and "remontees-mecaniques" in source, cle
            assert cle not in t["douteux"].get(station, {}), cle


def test_pose_sans_toucher_la_vitesse(tmp_path):
    r = tmp_path / "essai"
    r.mkdir()
    for cle, fam in (("tsf4_a", "telesiege_fixe"), ("tsf4_b", "telesiege_debrayable"), ("tsf4_c", "telesiege_fixe")):
        (r / f"{cle}.json").write_text(json.dumps({"cle": cle, "famille": fam, "vitesse": 2.1}), encoding="utf-8")
    table = tmp_path / "t.json"
    table.write_text(json.dumps({"tapis": {"essai": {"tsf4_a": "fiche", "tsf4_b": "fiche", "tsf4_absent": "fiche"}}}), encoding="utf-8")
    for _ in range(2):
        assert T.poser(r, table) == {"tapis": 1, "remplacees": 0}
    a, b, c = (json.loads((r / f"tsf4_{k}.json").read_text(encoding="utf-8")) for k in "abc")
    assert a["tapis_embarquement"] is True and a["source_tapis"] == "fiche" and a["vitesse"] == 2.1
    assert "tapis_embarquement" not in b and "tapis_embarquement" not in c
    assert json.loads((r / "moteur" / "livrees.json").read_text(encoding="utf-8"))["cables"] == {"tsf4_a": {"tapis_embarquement": True}}
