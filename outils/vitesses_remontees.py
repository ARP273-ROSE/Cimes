#!/usr/bin/env python3
"""Vitesses nominales et appareils en service d'un relevé — dernière étape, après les fiches et le complément.

    vitesses_remontees.py RELEVE [--table remontees_actuelles.json]     (appelé aussi par completer_station.py et « poser-recherche »)

1. valeurs sourcées de l'appareil actuel (`remontees` de la table) : vitesse, places, débit, année, constructeur, genre ;
2. une vitesse estimée, ou qui n'est qu'une moyenne longueur / durée (gares comprises, donc trop basse), monte à
   l'usage du type, marquée estimée — une vitesse nominale sourcée reste telle quelle, même basse ;
3. plancher : aucune ligne ne finit sous sa vitesse du 21/12/2026 (`planchers`) ;
4. l'espacement suit : débit gardé (espacement = vitesse × 3600 × places / débit) ;
5. véhicule des téléskis d'après le code de leur fiche (TKD, TKE, TKE2), dans moteur/livrees.json.
Rejouable : un second passage ne change rien.
"""
import json
import sys
from pathlib import Path

TABLE = Path(__file__).resolve().parent / "remontees_actuelles.json"
GENRES = {"telesiege_debrayable": "télésiège débrayable %d places", "telesiege_fixe": "télésiège fixe %d places",
          "telecabine": "télécabine %d places"}


def usage(famille: str, annee: int, longueur: float) -> float:
    """Vitesse usuelle du type (m/s), 0 si l'on n'en suppose pas (va-et-vient, funiculaires, tapis, téléskis courts :
    fil-neige et babys roulent bien de 0,9 à 2 m/s)."""
    if famille == "teleski":
        return 2.5 if longueur >= 200.0 else 0.0
    return {"telesiege_debrayable": 5.0, "telesiege_fixe": 2.3, "telecabine": 6.0 if annee >= 2000 else 5.0,
            "trois_s": 7.5}.get(famille, 0.0)


def regler(d: dict, regl: dict, plancher: float) -> bool:
    """Règle la remontée `d` sur place ; vrai si quelque chose a changé."""
    avant = json.dumps(d, sort_keys=True)
    v0 = float(d.get("vitesse", 0.0) or 0.0)
    estime = d.setdefault("estime", [])

    def marquer(oui: bool, quoi: str = "vitesse"):
        if oui and quoi not in estime:
            estime.append(quoi)
        elif not oui and quoi in estime:
            estime.remove(quoi)

    for champ in ("places", "debit", "annee", "constructeur", "famille"):
        if champ in regl:
            d[champ] = regl[champ]
            marquer(False, champ)
    if "famille" in regl:
        marquer(False, "fixe (déduit de la vitesse)")
    if ("places" in regl or "famille" in regl) and d.get("famille") in GENRES:
        d["type"] = GENRES[d["famille"]] % int(d["places"])
    v = v0
    if "vitesse" in regl:
        v = float(regl["vitesse"])
        marquer(bool(regl.get("estime")))
    elif regl.get("moyenne") or "vitesse" in estime:
        longueur = float(d["profil"][-1][0]) if d.get("profil") else 0.0
        u = usage(str(d.get("famille", "")), int(d.get("annee") or 0), longueur)
        if u > v:
            v = u
            marquer(True)
    v = max(v, plancher)
    d["vitesse"] = v
    # (l'espacement suit quand la vitesse, les places ou le débit ne sont plus ceux d'où il venait)
    if (v != v0 or any(c in regl for c in ("places", "debit", "vitesse", "moyenne"))) and float(d.get("debit") or 0.0) > 0.0 \
            and d.get("famille") not in ("telepherique", "funiculaire", "tapis"):
        d["espacement"] = min(max(round(v * 3600.0 * float(d.get("places") or 1) / float(d["debit"]), 1), 6.0), 400.0)
        marquer(False, "espacement")
    return json.dumps(d, sort_keys=True) != avant


def vehicule_teleski(code: str, places: int) -> str:
    """Véhicule du moteur d'après le code de la fiche ; vide (choix du moteur) pour un TKF ou sans fiche. Un « TKE »
    que la carte dit à deux places reste une ancre, même si sa fiche dit « TKE1 » : deux téléskis jumeaux du même
    nom partagent une fiche (Ripaille 1, une place, et Ripaille 2, deux places — retour d'utilisateur du 23/12/2026)."""
    if code == "TKE2" or (code in ("TKE", "TKE1") and places >= 2):
        return "perche_tbar"
    return {"TKE": "perche_enrouleur", "TKE1": "perche_enrouleur", "TKD": "perche_debrayable"}.get(code, "")


def vehicules_teleskis(releve: Path) -> dict:
    """Pose « cables.<clé>.vehicule » des téléskis dans moteur/livrees.json (une valeur du complément prime)."""
    sortie = Path(releve) / "moteur" / "livrees.json"
    livrees = json.loads(sortie.read_text(encoding="utf-8")) if sortie.is_file() else {"cabines": {}}
    compte = {}
    for f in sorted(Path(releve).glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if not isinstance(d, dict) or d.get("famille") != "teleski":
            continue
        v = vehicule_teleski(str(d.get("code_fiche", "")), int(d.get("places") or 1))
        if v:
            v = livrees.setdefault("cables", {}).setdefault(str(d.get("cle", f.stem)), {}).setdefault("vehicule", v)
        compte[v or "sans"] = compte.get(v or "sans", 0) + 1
    if compte and set(compte) != {"sans"}:
        sortie.parent.mkdir(parents=True, exist_ok=True)
        sortie.write_text(json.dumps(livrees, ensure_ascii=False), encoding="utf-8")
    return compte


def regler_releve(releve: Path, table: Path = TABLE) -> dict:
    t = json.loads(Path(table).read_text(encoding="utf-8"))
    remontees = t.get("remontees", {}).get(Path(releve).name, {})
    planchers = t.get("planchers", {}).get(Path(releve).name, {})
    bilan = {"lignes": 0, "reglees": 0, "sous_plancher": 0}
    for f in sorted(Path(releve).glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if not isinstance(d, dict) or "famille" not in d or not d.get("vitesse"):
            continue
        cle = str(d.get("cle", f.stem))
        bilan["lignes"] += 1
        if regler(d, remontees.get(cle, {}), float(planchers.get(cle, 0.0))):
            f.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
            bilan["reglees"] += 1
        bilan["sous_plancher"] += d["vitesse"] < planchers.get(cle, 0.0)
    bilan["teleskis"] = vehicules_teleskis(releve)
    from tapis_remontees import poser               # (tapis d'embarquement sourcés, appareils remplacés)
    bilan["tapis"] = poser(releve)
    from cretes_remontees import poser as poser_cretes     # (deux lignes relevées, un seul câble par-dessus une crête)
    bilan["cretes"] = poser_cretes(releve)
    from rangement_vehicules import poser as poser_rangement     # (où sont rangés les véhicules à la fermeture)
    bilan["rangement"] = poser_rangement(releve)
    return bilan


def main() -> None:
    if len(sys.argv) not in (2, 4) or (len(sys.argv) == 4 and sys.argv[2] != "--table"):
        raise SystemExit(__doc__)
    print(json.dumps(regler_releve(Path(sys.argv[1]), Path(sys.argv[3]) if len(sys.argv) == 4 else TABLE)))


if __name__ == "__main__":
    main()
