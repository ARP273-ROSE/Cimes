#!/usr/bin/env python3
"""Compléments d'une station, écrits à la main d'après photos : rames et ligne de contact de ses trains, édifices.

    completer_station.py RELEVE outils/complements/STATION.json

Ajoute aux lignes de RELEVE/moteur/trains.json (outils/releve_trains.py) les champs « rame » et « catenaire » de leur
clé, et écrit RELEVE/moteur/edifices.json. Le moteur contrôle chaque champ à la lecture ; ici, seulement la forme.
"""
import json
import sys
from pathlib import Path


def completer(releve: Path, complements: dict) -> dict:
    bilan = {"trains": 0, "edifices": 0}
    annexe = releve / "moteur" / "trains.json"
    if annexe.is_file() and isinstance(complements.get("trains"), dict):
        trains = json.loads(annexe.read_text(encoding="utf-8"))
        for t in trains.get("trains", []):
            c = complements["trains"].get(t.get("cle"))
            if isinstance(c, dict):
                for champ in ("rame", "catenaire"):
                    if isinstance(c.get(champ), dict):
                        t[champ] = c[champ]
                bilan["trains"] += 1
        annexe.write_text(json.dumps(trains, ensure_ascii=False), encoding="utf-8")
    edifices = complements.get("edifices")
    sortie = releve / "moteur" / "edifices.json"
    if isinstance(edifices, list) and edifices:
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps({"matieres": complements.get("matieres", {}), "edifices": edifices}, ensure_ascii=False),
                          encoding="utf-8")
        bilan["edifices"] = len(edifices)
    else:
        sortie.unlink(missing_ok=True)
    return bilan


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    print(json.dumps(completer(Path(sys.argv[1]), json.loads(Path(sys.argv[2]).read_text(encoding="utf-8")))))


if __name__ == "__main__":
    main()
