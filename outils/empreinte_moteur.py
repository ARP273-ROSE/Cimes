#!/usr/bin/env python3
"""Garde-fou des reprises de structure : l'empreinte des maillages de toutes les remontées.

Lance le banc du moteur (toutes les lignes, heure de jeu fixée : sans elle l'éclairage et les
pendules suivent l'horloge et l'empreinte bouge), résume ses 45 000 sommes en une somme par
remontée, et la compare à la référence versionnée `moteur_cimes/empreintes.json`.

    outils/empreinte_moteur.py            compare ; code 1 et liste des remontées qui diffèrent
    outils/empreinte_moteur.py --noter    remplace la référence (après un changement VOULU)
    outils/empreinte_moteur.py --station=F.cimes   même contrôle, données de station tirées du paquet signé

Une reprise qui ne touche que la structure du code doit laisser l'empreinte identique.
"""
import collections
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
REFERENCE = RACINE / "moteur_cimes" / "empreintes.json"
HEURE = "--heure-jeu=2026-02-15T11:00"


def mesurer() -> dict:
    godot = os.environ.get("GODOT", "godot")
    with tempfile.TemporaryDirectory() as tmp:
        sortie = Path(tmp) / "empreinte.txt"
        fait = subprocess.run(
            [godot, "--headless", "--path", str(RACINE / "moteur"), "-s", "bench_empreinte_fusion.gd",
             "--", str(sortie), "--toutes", HEURE] + [a for a in sys.argv[1:] if a.startswith("--station=")],
            capture_output=True, text=True, timeout=3600, check=False)
        journal = fait.stdout + fait.stderr
        if "CIMES_PORTE" in journal:
            print(next(l for l in journal.splitlines() if "CIMES_PORTE" in l))
        if "SCRIPT ERROR" in journal or "Parse Error" in journal or not sortie.exists():
            sys.exit("le banc a échoué :\n" + journal[-2000:])
        par_ligne = collections.defaultdict(list)
        for texte in sortie.read_text(encoding="utf-8").splitlines():
            if " " in texte:
                par_ligne[texte.split("/")[0].split("|")[0].split(" ")[0]].append(texte)
    # deux sommes par remontée : la géométrie seule (dernier champ retiré), puis tout. Le dernier champ est la
    # distance d'affichage du maillage : un état, que le réglage de qualité automatique baisse (250 → 90 m) quand
    # la machine est chargée, et que les rails de traversée prennent ou non selon l'instant.
    def somme(lignes):
        return hashlib.sha256("\n".join(sorted(lignes)).encode()).hexdigest()[:16]
    return {cle: [len(v), somme(l.rsplit(" ", 1)[0] for l in v), somme(v)]
            for cle, v in sorted(par_ligne.items())}


def main() -> int:
    mesure = mesurer()
    total = sum(v[0] for v in mesure.values())
    if "--noter" in sys.argv:
        # une référence prise sur un seul passage a déjà capté un état rare d'une remontée (Grattalu, 05/12/2026) :
        # on ne note que la géométrie que deux passages donnent à l'identique, un troisième départageant
        autre = mesurer()
        douteux = sorted(c for c in mesure if mesure[c][:2] != (autre.get(c) or [None, None])[:2])
        if douteux:
            troisieme = mesurer()
            for c in douteux:
                if autre[c][:2] == troisieme.get(c, [None, None])[:2]:
                    mesure[c] = autre[c]
                elif mesure[c][:2] != troisieme.get(c, [None, None])[:2]:
                    sys.exit(f"{c} : trois passages, trois géométries — référence non notée")
            print("départagé par un troisième passage : " + ", ".join(douteux))
        REFERENCE.write_text(json.dumps(mesure, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"référence notée : {len(mesure)} groupes, {total} maillages")
        return 0
    reference = json.loads(REFERENCE.read_text(encoding="utf-8"))
    def geometrie(d, c):
        return (d.get(c) or [None, None])[:2]
    affichage = sorted(c for c in mesure if geometrie(mesure, c) == geometrie(reference, c) and mesure[c] != reference.get(c))
    if affichage:
        print(f"état d'affichage différent, géométrie identique ({len(affichage)} groupe(s), pas un écart) : "
              + ", ".join(affichage[:6]) + ("…" if len(affichage) > 6 else ""))
    ecarts = sorted(c for c in set(mesure) | set(reference) if geometrie(mesure, c) != geometrie(reference, c))
    if ecarts:
        # quelques remontées varient d'un passage à l'autre sans changement de code (ordre des fils de
        # construction) : un écart ne compte que s'il se répète
        seconde = mesurer()
        instables = [c for c in ecarts if geometrie(seconde, c) == geometrie(reference, c)]
        ecarts = [c for c in ecarts if c not in instables]
        if instables:
            print("instable d'un passage à l'autre (pas un écart) : " + ", ".join(instables))
    if ecarts:
        print(f"EMPREINTE DIFFÉRENTE sur {len(ecarts)} groupe(s) : " + ", ".join(ecarts))
        return 1
    print(f"empreinte identique : {len(mesure)} groupes, {total} maillages")
    return 0


if __name__ == "__main__":
    sys.exit(main())
