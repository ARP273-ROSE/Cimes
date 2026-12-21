#!/usr/bin/env python3
"""Tapis roulants d'embarquement des télésièges fixes, et appareils remplacés encore sur la carte.

    tapis_remontees.py RELEVE [--table tapis_embarquement.json]     (appelé aussi par vitesses_remontees.py)

1. remplacements : la ligne remplacée est mise de côté (`cle.json.remplacee`), la nouvelle est écrite d'après sa source, son
   profil relu sur le relief du relevé, ses pylônes répartis d'après le terrain (ESTIMÉ) ;
2. `tapis_embarquement` (vrai) et `source_tapis` dans la fiche de chaque ligne sourcée, et le réglage du même nom dans
   moteur/livrees.json (« cables »), lu par le moteur. La vitesse n'est jamais touchée.
Rejouable : un second passage ne change rien.
"""
import json
import math
import sys
from pathlib import Path

TABLE = Path(__file__).resolve().parent / "tapis_embarquement.json"


def remplacer(releve: Path, cle: str, r: dict) -> bool:
    ancien = releve / f"{cle}.json"
    if not ancien.is_file():
        return False
    import numpy as np
    from fiches_remontees import placer_pylones
    from releve_station import Repere, bilineaire

    avant = json.loads(ancien.read_text(encoding="utf-8"))
    grille = json.loads((releve / "relief.grille").read_text(encoding="utf-8"))
    nx, nz = int(grille.get("nx", grille.get("noeuds", 0))), int(grille.get("nz", grille.get("noeuds", 0)))
    relief = np.fromfile(releve / "relief.f32", dtype="<f4").reshape(nz, nx)
    origine = json.loads((releve / "station.json").read_text(encoding="utf-8"))["origine"]
    rep, pas = Repere(float(origine["lat"]), float(origine["lon"])), float(grille["pas"])
    a, b = rep.local(*r["aval"]), rep.local(*r["amont"])
    longueur = math.dist(a, b)
    m = max(2, math.ceil(longueur / pas))
    t = np.arange(m + 1) / m
    h = bilineaire(relief, ((a[0] + (b[0] - a[0]) * t - grille["x0"]) / pas)[None, :], ((a[1] + (b[1] - a[1]) * t - grille["z0"]) / pas)[None, :])[0]
    profil = [[round(longueur * float(u), 2), round(float(y - h[0]), 2)] for u, y in zip(t, h)]
    n = max(1, round(longueur / float(r["portee"])) - 1)
    d = {"cle": r["cle"], "nom": r["nom"], "famille": "telesiege_fixe", "type": "télésiège fixe %d places" % r["places"],
         "constructeur": r["constructeur"], "station": avant.get("station", ""), "quartier": avant.get("quartier", ""),
         "annee": r["annee"], "vitesse": r["vitesse"], "places": r["places"], "debit": r["debit"],
         "espacement": round(r["vitesse"] * 3600.0 * r["places"] / r["debit"], 1), "voie": 6.0, "diametre_cable": r["diametre_cable"],
         "sens_droite": r["sens_droite"], "aval": r["aval"], "amont": r["amont"], "altitude_aval": round(float(h[0]), 2), "profil": profil,
         "pylones": [{"d": x, "montee": [[8, "S"]], "descente": [[6, "S"]]} for x in placer_pylones(profil, ["S"] * n)],
         "source": r["source"], "estime": list(r["estime"]), "quartier_source": avant.get("quartier_source", "")}
    (releve / f"{r['cle']}.json").write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
    ancien.rename(releve / f"{cle}.json.remplacee")
    return True


def poser(releve: Path, table: Path = TABLE) -> dict:
    releve = Path(releve)
    t = json.loads(Path(table).read_text(encoding="utf-8"))
    remplacements = t.get("remplacements", {}).get(releve.name, {})
    bilan = {"tapis": 0, "remplacees": sum(remplacer(releve, cle, r) for cle, r in remplacements.items())}
    sortie = releve / "moteur" / "livrees.json"
    livrees = json.loads(sortie.read_text(encoding="utf-8")) if sortie.is_file() else {"cabines": {}}
    avant = json.dumps(livrees)
    for cle in remplacements:
        livrees.get("cables", {}).pop(cle, None)
    for cle, source in t.get("tapis", {}).get(releve.name, {}).items():
        f = releve / f"{cle}.json"
        if not f.is_file():
            continue
        d = json.loads(f.read_text(encoding="utf-8"))
        if d.get("famille") != "telesiege_fixe":            # (appareil changé depuis : pas de tapis de télésiège fixe)
            continue
        if d.get("source_tapis") != source:
            d.update({"tapis_embarquement": True, "source_tapis": source})
            f.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        livrees.setdefault("cables", {}).setdefault(cle, {})["tapis_embarquement"] = True
        bilan["tapis"] += 1
    if json.dumps(livrees) != avant:
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps(livrees, ensure_ascii=False), encoding="utf-8")
    return bilan


def main() -> None:
    if len(sys.argv) not in (2, 4) or (len(sys.argv) == 4 and sys.argv[2] != "--table"):
        raise SystemExit(__doc__)
    print(json.dumps(poser(Path(sys.argv[1]), Path(sys.argv[3]) if len(sys.argv) == 4 else TABLE)))


if __name__ == "__main__":
    main()
