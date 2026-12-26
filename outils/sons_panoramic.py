#!/usr/bin/env python3
"""Boucles du Panoramic (télécabine pulsée) refaites dans des passages à vitesse CONSTANTE (26/12/2026).

    python outils/sons_panoramic.py <piste cabine.wav> <piste machinerie.wav> [dossier de sortie]

Pistes son de deux vidéos privées (non versées au dépôt). Défaut corrigé : l'ancienne boucle de ligne (18 s) était
prise pendant un démarrage — sa note montait de 150 à 320 Hz et son niveau de 12 dB à chaque tour de boucle, avec un
passage de pylône dedans ; rejouée en boucle, elle « accélérait » toutes les 18 s quelle que soit la vitesse du jeu.
L'ancienne boucle de gare (10 s) portait un passage de cabine (+ 8 dB) qui revenait toutes les 10 s.
  - pano_ligne : première piste, la plage la plus régulière de 26:25 à 26:51 — note du roulement à 256–257 Hz sans
    bouger (pleine vitesse ; elle vaut 150 Hz au sortir de la gare : la note suit la vitesse), niveau à ± 1,5 dB ;
  - pano_gare : seconde piste, 5:37,3 à 5:42,6, machinerie entre deux passages de cabine (niveau à ± 0,7 dB).
Dans le jeu, hauteur = vitesse du câble rapportée à sa vitesse de ligne (SonsRemontees.accord). Non écouté : plages
choisies sur la note suivie par demi-seconde, les niveaux par bande et la détection de parole (aucune).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sons_jungfrau_reels import plage_reguliere  # noqa: E402
from sons_telecabine_moderne import boucle, coupe, ecrire, lire, niveau  # noqa: E402


def principal() -> None:
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else Path(__file__).resolve().parents[1] / "moteur/sounds/remontees"
    x, fe = lire(Path(sys.argv[1]))
    t = plage_reguliere(x, fe, 26 * 60 + 25.0, 26 * 60 + 51.0, 15.5)
    ecrire(out, "pano_ligne", niveau(boucle(coupe(x, fe, t, t + 15.5), 1.5), -23.0))
    x, fe = lire(Path(sys.argv[2]))
    ecrire(out, "pano_gare", niveau(boucle(coupe(x, fe, 337.3, 342.6), 0.8), -19.0))


if __name__ == "__main__":
    principal()
