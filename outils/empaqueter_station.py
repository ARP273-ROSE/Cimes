#!/usr/bin/env python3
"""Refait le paquet d'une station avec les données que le moteur 3D attend d'elle.

    outils/empaqueter_station.py PAQUET.cimes [--cle CLE_PRIVEE] [--sortie AUTRE.cimes]

Rassemble dans un dossier provisoire tout ce qui est propre au lieu dans le moteur
(`moteur/data/station/` : exceptions, lignes, relief fin, décor, horizon, fiches ; et le relief
principal avec ses photos aériennes, encore rangés dans `moteur/textures/`), puis le joint au
paquet par `cimes paquet joindre` — mêmes relief et lignes du cœur, entrées `moteur/` remplacées,
paquet signé de nouveau. Sans --cle, le paquet sort non signé (essais avec --dev seulement).
"""
import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
MOTEUR = RACINE / "moteur"
# images du relief principal : importées par Godot pour les bancs, brutes dans le paquet
IMAGES = ["relief_hauteurs.png", "relief_lointain_hauteurs.png", "relief_ortho.jpg", "relief_lointain.jpg",
          "pistes_masque.png"]


def outil() -> Path:
    for profil in ("release", "debug"):
        candidat = RACINE / "target" / profil / "cimes"
        if candidat.exists():
            return candidat
    sys.exit("outil cimes non compilé : outils/construire_moteur.sh")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("paquet", type=Path)
    p.add_argument("--cle")
    p.add_argument("--sortie", type=Path)
    a = p.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        for f in sorted((MOTEUR / "data" / "station").iterdir()):
            if f.is_file() and not f.name.endswith((".import", ".uid")):
                shutil.copyfile(f, Path(tmp) / f.name)
        for nom in IMAGES:
            shutil.copyfile(MOTEUR / "textures" / nom, Path(tmp) / nom)
        commande = [str(outil()), "paquet", "joindre", str(a.paquet), str(a.sortie or a.paquet), "--moteur", tmp, "--dev"]
        if a.cle:
            commande += ["--cle", a.cle]
        fait = subprocess.run(commande, capture_output=True, text=True, check=False)
    print(fait.stdout.strip() or fait.stderr.strip())
    return fait.returncode


if __name__ == "__main__":
    sys.exit(main())
