"""Jeu de sons par ligne : la donnée « sons » des compléments est connue du moteur et arrive dans l'annexe des trains."""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "outils"))
from completer_station import completer  # noqa: E402


def jeux_du_moteur() -> set:
    code = (RACINE / "moteur_cimes" / "sons_trains.gd").read_text(encoding="utf-8")
    table = code.split("const JEUX: Dictionary = {", 1)[1].split("\n}", 1)[0]
    return set(re.findall(r'^\t"([a-z]*)": \{', table, re.M))


def lignes() -> dict:
    out = {}
    for f in sorted((RACINE / "outils" / "complements").glob("*.json")):
        for cle, t in json.loads(f.read_text(encoding="utf-8")).get("trains", {}).items():
            if "sons" in t.get("rame", {}):
                out[cle] = t["rame"]["sons"]
    return out


def test_jeux_connus():
    assert lignes() == {"crem_r48_cc_zermatt_ggb_gornergrat": "gornergrat", "crem_cc65_kleine_scheidegg_jungfraujoch": "jungfrau"}
    assert set(lignes().values()) <= jeux_du_moteur()


def test_la_donnee_arrive_dans_l_annexe(tmp_path):
    cle = "crem_r48_cc_zermatt_ggb_gornergrat"
    (tmp_path / "moteur").mkdir()
    annexe = tmp_path / "moteur" / "trains.json"
    annexe.write_text(json.dumps({"trains": [{"cle": cle, "arrets": []}, {"cle": "autre", "arrets": []}]}), encoding="utf-8")
    completer(tmp_path, {"trains": {cle: {"rame": {"sons": "gornergrat"}}}})
    trains = json.loads(annexe.read_text(encoding="utf-8"))["trains"]
    assert trains[0]["rame"]["sons"] == "gornergrat"
    assert "rame" not in trains[1]
