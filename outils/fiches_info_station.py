#!/usr/bin/env python3
"""Fiches affichées au poste de conduite (bouton « FICHE DE LA REMONTÉE ») pour une station relevée.

  fiches_info_station.py RELEVE      écrit RELEVE/moteur/fiches_info.json : une entrée par remontée, lue par le moteur
                                     (FichesRemontees) quand la station est posée

Chaque valeur vient du relevé de la ligne : type, constructeur, année, débit, vitesse, places, câble, gares motrice
et de tension quand une source les donne ; longueur, dénivelé et altitudes mesurés sur le profil (pas de pente
maximale : celle du profil est celle du sol, pas celle de la ligne).
Une valeur estimée (liste « estime » de la ligne) ou absente n'est pas écrite : le moteur ne l'affiche pas.
Appelé à la fin de completer_station.py : la fiche suit toujours le relevé.
"""
import json
import math
import sys
from pathlib import Path

SANS_FICHE = ("train",)


def fiche_de(d: dict) -> dict:
    estime = set(d.get("estime") or [])
    profil = d.get("profil") or []
    f = {"nom": d.get("nom") or d.get("cle"), "type": d.get("type") or d.get("famille")}
    if d.get("constructeur"):
        f["constructeur"] = d["constructeur"]
    if int(d.get("annee") or 0) > 0:
        f["annee"] = int(d["annee"])
    if d.get("quartier"):
        f["secteur"] = d["quartier"]
    if len(profil) >= 2:
        longueur = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(profil, profil[1:]))
        z0 = float(d.get("altitude_aval") or 0.0)
        f["longueur"] = round(longueur)
        f["denivele"] = round(profil[-1][1] - profil[0][1])
        if z0 > 0.0:
            f["z_aval"] = round(z0 + profil[0][1])
            f["z_amont"] = round(z0 + profil[-1][1])
    if float(d.get("debit") or 0.0) > 0.0:
        f["debit"] = round(float(d["debit"]))
    if float(d.get("vitesse") or 0.0) > 0.0 and "vitesse" not in estime:
        f["vitesse"] = float(d["vitesse"])
    if int(d.get("places") or 0) > 0 and ("places" not in estime or " places" in str(d.get("type", ""))):
        f["capacite"] = int(d["places"])
    pylones = d.get("pylones") or []
    if pylones and "nombre de pylônes" not in estime:
        f["pylones"] = len(pylones) - (0 if d.get("code_fiche") else len(d.get("pylones_ajoutes") or []))
    if float(d.get("diametre_cable") or 0.0) > 0.0 and not ({"diametre_cable", "diamètre du câble"} & estime):
        f["cable"] = "%d mm" % round(float(d["diametre_cable"]))
    for gare in ("motrice", "tension"):
        if d.get(gare):
            f[gare] = d[gare]
    return f


def ecrire(releve: Path) -> dict:
    fiches = {}
    for chemin in sorted(releve.glob("*.json")):
        if chemin.name == "station.json" or chemin.name.startswith("geometrie"):
            continue
        d = json.loads(chemin.read_text(encoding="utf-8"))
        if not isinstance(d, dict) or not d.get("cle") or "famille" not in d or "profil" not in d:
            continue
        if str(d["famille"]).startswith(SANS_FICHE):
            continue
        fiches[d["cle"]] = fiche_de(d)
    sortie = releve / "moteur" / "fiches_info.json"
    sortie.parent.mkdir(parents=True, exist_ok=True)
    sortie.write_text(json.dumps(fiches, ensure_ascii=False, sort_keys=True), encoding="utf-8")
    return {"fiches": len(fiches), "avec_constructeur": sum(1 for f in fiches.values() if "constructeur" in f)}


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    print(json.dumps(ecrire(Path(sys.argv[1]))))
