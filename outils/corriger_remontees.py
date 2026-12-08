#!/usr/bin/env python3
"""Audit des remontées d'un relevé et corrections de cohérence (genre, vitesse, places).

La carte se trompe souvent de genre : un télésiège débrayable noté « chair_lift » sans autre précision, une vitesse
déduite d'une durée de trajet affichée (gares comprises), un téléski à « 4 places ». Les règles :

  télésiège fixe à 3,5 m/s et plus (vitesse relevée)          → débrayable (un fixe ne dépasse pas 2,8 m/s)
  télésiège débrayable à moins de 3,3 m/s, genre déduit       → fixe
  télésiège débrayable à moins de 3,3 m/s, genre relevé       → 5 m/s (estimé)
  télésiège fixe hors de 1,5 – 2,8 m/s                        → ramené dans ces bornes (estimé)
  télécabine de plus de 700 m à moins de 3,5 m/s, ou > 7 m/s  → 5 ou 6 m/s (estimé)
  télécabine de 20 places et plus                             → tricâble (comme outils/releve_station.py)
  téléphérique de plus de 800 m à moins de 4 m/s              → 8 m/s (estimé)
  téléski à plus de 2 places                                  → 1 place (estimé)

    corriger_remontees.py RELEVE [--ecrire]     sans --ecrire : liste seulement

Un changement de genre change la clé (tsf4_x → tsd4_x) et le nom du fichier. Restent listés sans correction : portées
de plus de 330 m sur un monocâble (pylônes manquants sur la carte), pylônes de position estimée.
"""
import json
import sys
from pathlib import Path

TYPES = {"telesiege_fixe": "télésiège fixe %d places", "telesiege_debrayable": "télésiège débrayable %d places",
         "trois_s": "téléporté tricâble (3S) %d places"}
PREFIXES = {"telesiege_fixe": "tsf", "telesiege_debrayable": "tsd", "trois_s": "3s", "telecabine": "tcd"}


def corriger(d: dict) -> list:
    """Corrige la ligne sur place ; rend la liste de ce qui a changé."""
    faits = []
    estime = d.setdefault("estime", [])
    famille, v, places = d["famille"], float(d.get("vitesse", 0.0)), int(d.get("places", 0))
    longueur = float(d["profil"][-1][0])
    v_estimee = "vitesse" in estime

    def vitesse(nouvelle):
        d["vitesse"] = nouvelle
        if "vitesse" not in estime:
            estime.append("vitesse")
        faits.append("vitesse %.2f → %.1f m/s (estimée)" % (v, nouvelle))

    def genre(nouveau, raison):
        d["famille"] = nouveau
        d["type"] = TYPES[nouveau] % places
        if raison not in estime:
            estime.append(raison)
        faits.append("%s → %s" % (famille, nouveau))

    deduit = any(e.startswith("débrayable (déduit") for e in estime)
    if famille == "telesiege_fixe":
        if v >= 3.5 and not v_estimee:
            genre("telesiege_debrayable", "débrayable (déduit de la vitesse)")
        elif not 1.5 <= v <= 2.8:
            vitesse(min(max(v, 2.0), 2.8) if v > 0.0 else 2.3)
    elif famille == "telesiege_debrayable" and v < 3.3:
        if deduit:
            d["estime"] = estime = [e for e in estime if not e.startswith("débrayable (déduit")]
            genre("telesiege_fixe", "fixe (déduit de la vitesse)")
            if not 1.5 <= v <= 2.8:
                vitesse(min(max(v, 2.0), 2.8))
        else:
            vitesse(5.0)
    elif famille == "telecabine":
        if places >= 20:
            genre("trois_s", "tricâble (déduit des places)")
            d["voie"], d["diametre_cable"] = 10.0, 56.0
            if not 5.0 <= v <= 8.6:
                vitesse(7.5)
        elif v > 7.0:
            vitesse(6.0)
        elif v < 3.5 and longueur > 700.0:
            vitesse(5.0)
    elif famille == "telepherique" and v < 4.0 and longueur > 800.0:
        vitesse(8.0)
    elif famille == "teleski" and places > 2:
        d["places"] = 1
        d["type"] = "téléski"
        if "places" not in estime:
            estime.append("places")
        faits.append("places %d → 1" % places)
    # la cadence suit la vitesse : même débit, autre espacement
    if d["famille"] != famille and d["famille"].startswith("telesiege"):
        debit = float(d.get("debit") or 0.0)
        d["espacement"] = round(min(max(float(d["vitesse"]) * 3600.0 * places / debit, 6.0), 400.0), 1) if debit > 0 else 36.0
    return faits


def a_voir(d: dict) -> list:
    longueur = float(d["profil"][-1][0])
    ds = [0.0] + [float(p["d"]) for p in d["pylones"]] + [longueur]
    notes = []
    if d["famille"] in ("telesiege_fixe", "telesiege_debrayable", "telecabine", "teleski"):
        if d["pylones"] and max(b - a for a, b in zip(ds, ds[1:])) > 330.0:
            notes.append("portée de %.0f m" % max(b - a for a, b in zip(ds, ds[1:])))
    if "position des pylônes" in d.get("estime", []):
        notes.append("pylônes estimés")
    return notes


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    releve, ecrire = Path(sys.argv[1]), "--ecrire" in sys.argv
    bilan = {"lignes": 0, "corrigees": 0, "pylones_estimes": 0, "grandes_portees": 0}
    for f in sorted(releve.glob("*.json")):
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except ValueError:
            continue
        if not isinstance(d, dict) or "pylones" not in d or "famille" not in d:
            continue
        bilan["lignes"] += 1
        avant = d["famille"]
        faits = corriger(d)
        notes = a_voir(d)
        bilan["pylones_estimes"] += "pylônes estimés" in notes
        bilan["grandes_portees"] += any(n.startswith("portée") for n in notes)
        cible = f
        if d["famille"] != avant:
            ancien, neuf = PREFIXES[avant], PREFIXES[d["famille"]]
            reste = d["cle"][len(ancien):].lstrip("0123456789")
            d["cle"] = "%s%s%s" % (neuf, "" if neuf == "3s" else d["places"], reste)
            cible = f.with_name(d["cle"] + ".json")
            if cible.exists():
                print("  ! %s : la clé %s existe déjà, genre laissé" % (f.name, d["cle"]))
                continue
        if faits:
            bilan["corrigees"] += 1
            print("%-44s %s" % (cible.name[:44], " ; ".join(faits)))
            if ecrire:
                cible.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
                if cible != f:
                    f.unlink()
        for n in notes:
            if n.startswith("portée"):
                print("%-44s à voir : %s sur un monocâble" % (cible.name[:44], n))
    print(json.dumps(bilan, ensure_ascii=False))


if __name__ == "__main__":
    main()
