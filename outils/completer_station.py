#!/usr/bin/env python3
"""Compléments d'une station, écrits à la main d'après photos : rames et ligne de contact de ses trains, livrées de ses
cabines, édifices.

    completer_station.py RELEVE outils/complements/STATION.json

Ajoute aux lignes de RELEVE/moteur/trains.json (outils/releve_trains.py) les champs « rame » et « catenaire » de leur
clé, et écrit RELEVE/moteur/edifices.json et RELEVE/moteur/livrees.json (clé « cabines »). Le moteur contrôle chaque champ à la lecture ; ici, seulement la forme.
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
    # livrées des cabines : {clé de ligne: "#caisse#liseré#toit"} (hexadécimal, les deux dernières facultatives)
    cabines = complements.get("cabines")
    sortie = releve / "moteur" / "livrees.json"
    if isinstance(cabines, dict) and cabines:
        connues = {json.loads(f.read_text(encoding="utf-8")).get("cle") for f in releve.glob("*.json")
                   if f.name not in ("station.json",) and not f.name.startswith("geometrie")}
        for cle in cabines:
            if cle not in connues:
                raise SystemExit("livrée d'une ligne absente du relevé : %s" % cle)
        sortie.parent.mkdir(parents=True, exist_ok=True)
        annexe_c = {"cabines": cabines}
        # câbles : {clé: {"porteurs": 1, "cavaliers": false}} pour une ligne à un seul porteur par voie, sans cavaliers
        cables = complements.get("cables")
        if isinstance(cables, dict) and cables:
            for cle in cables:
                if cle not in connues:
                    raise SystemExit("câbles d'une ligne absente du relevé : %s" % cle)
            annexe_c["cables"] = cables
            bilan["cables"] = len(cables)
        sortie.write_text(json.dumps(annexe_c, ensure_ascii=False), encoding="utf-8")
        bilan["cabines"] = len(cabines)
    else:
        sortie.unlink(missing_ok=True)
    # gares posées à leur altitude vraie là où le relief de la station (maille large) l'écrase : {clé: {"altitude_amont": m,
    # "sur": m}} relève la fin du profil, en rampe sur les derniers « sur » mètres. Rejouable : l'écart restant est nul.
    lignes = complements.get("lignes")
    geometrie: dict = {}
    if isinstance(lignes, dict):
        for cle, regl in lignes.items():
            f = releve / f"{cle}.json"
            if not f.is_file() or not isinstance(regl, dict):
                raise SystemExit(f"ligne : « {cle} » n'est pas une ligne du relevé")
            lg = json.loads(f.read_text(encoding="utf-8"))
            change = False
            if "altitude_amont" in regl:
                profil = lg["profil"]
                ecart = float(regl["altitude_amont"]) - (float(lg["altitude_aval"]) + float(profil[-1][1]))
                sur = float(regl.get("sur", 100.0))
                fin = float(profil[-1][0])
                if abs(ecart) > 0.05:
                    for pt in profil:
                        pt[1] = round(pt[1] + ecart * min(max((pt[0] - (fin - sur)) / sur, 0.0), 1.0), 2)
                    change = True
            # vitesse publiée (m/s), à la place de la valeur estimée du relevé
            if "vitesse" in regl and (lg.get("vitesse") != float(regl["vitesse"]) or "vitesse" in lg.get("estime", [])):
                lg["vitesse"] = float(regl["vitesse"])
                lg["estime"] = [e for e in lg.get("estime", []) if e != "vitesse"]
                change = True
            # hauteurs publiées des pylônes, de l'aval vers l'amont (une par pylône du relevé)
            if "hauteurs_pylones" in regl:
                hauts = [float(h) for h in regl["hauteurs_pylones"]]
                if len(hauts) != len(lg.get("pylones", [])):
                    raise SystemExit(f"ligne « {cle} » : {len(hauts)} hauteurs pour {len(lg.get('pylones', []))} pylônes")
                geometrie[cle] = [{"k": k, "h": h} for k, h in enumerate(hauts)]
            if change:
                f.write_text(json.dumps(lg, ensure_ascii=False), encoding="utf-8")
            bilan["lignes"] = bilan.get("lignes", 0) + 1
    sortie_g = releve / "geometrie_complement.json"
    if geometrie:
        sortie_g.write_text(json.dumps(geometrie, ensure_ascii=False), encoding="utf-8")
    else:
        sortie_g.unlink(missing_ok=True)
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
