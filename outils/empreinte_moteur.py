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
    return {cle: [len(v), hashlib.sha256("\n".join(sorted(v)).encode()).hexdigest()[:16]]
            for cle, v in sorted(par_ligne.items())}


def main() -> int:
    mesure = mesurer()
    total = sum(n for n, _ in mesure.values())
    if "--noter" in sys.argv:
        REFERENCE.write_text(json.dumps(mesure, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"référence notée : {len(mesure)} groupes, {total} maillages")
        return 0
    reference = json.loads(REFERENCE.read_text(encoding="utf-8"))
    ecarts = sorted(c for c in set(mesure) | set(reference) if mesure.get(c) != reference.get(c))
    if ecarts:
        # quelques remontées varient d'un passage à l'autre sans changement de code (ordre des fils de
        # construction) : un écart ne compte que s'il se répète
        seconde = mesurer()
        instables = [c for c in ecarts if seconde.get(c) == reference.get(c)]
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
