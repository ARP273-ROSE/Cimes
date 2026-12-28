#!/usr/bin/env python3
"""Pose dans moteur/ ce qui est propre à Cimes (dossier moteur_cimes/), après chaque reprise.

- moteur/cimes/porte.gd, chargé avant toute scène (autoload CimesPorte) ;
- moteur/cimes.gdextension : la liaison vers le cœur Rust ;
- project.godot : nom « Cimes » et déclaration de l'autoload.
Rejouable : ne fait rien de plus s'il a déjà été lancé.
"""
import re
import shutil
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
MOTEUR, SOURCE = RACINE / "moteur", RACINE / "moteur_cimes"
AUTOLOAD = 'CimesPorte="*res://cimes/porte.gd"'


def main() -> None:
    (MOTEUR / "cimes").mkdir(exist_ok=True)
    for script in sorted(SOURCE.glob("*.gd")):
        shutil.copyfile(script, MOTEUR / "cimes" / script.name)
    shutil.copyfile(SOURCE / "attente_dessin.tres", MOTEUR / "cimes" / "attente_dessin.tres")   # (écran de chargement)
    shutil.copyfile(SOURCE / "cimes.gdextension", MOTEUR / "cimes.gdextension")
    projet = MOTEUR / "project.godot"
    texte = projet.read_text(encoding="utf-8")
    texte = re.sub(r'^config/name="[^"]*"', 'config/name="Cimes"', texte, count=1, flags=re.M)
    if AUTOLOAD not in texte:
        if re.search(r"^\[autoload\]$", texte, re.M):
            texte = re.sub(r"^\[autoload\]\n", f"[autoload]\n\n{AUTOLOAD}\n", texte, count=1, flags=re.M)
        else:
            texte = texte.rstrip("\n") + f"\n\n[autoload]\n\n{AUTOLOAD}\n"
    projet.write_text(texte, encoding="utf-8")
    print("posé : moteur/cimes/, moteur/cimes.gdextension, project.godot")


if __name__ == "__main__":
    main()
