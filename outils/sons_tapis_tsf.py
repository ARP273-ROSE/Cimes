#!/usr/bin/env python3
"""Sons d'un départ de télésiège fixe à tapis roulant, tirés d'une prise faite sur place (non versée au dépôt).

    python outils/sons_tapis_tsf.py <piste a1.wav> [dossier de sortie]

Repérage image par image sur la vidéo de la prise :
- 17,14 à 17,27 s : bip du lecteur de forfait (2 402 Hz) ; 17,3 à 18,7 s : le corps passe le tourniquet ;
- 8,6 à 15,8 s : au pied de la gare, niveau stable ; 29,9 à 34,6 s : sous la motrice (poulie à l'image à 32,4 s) ;
- 37,9 à 41,0 s : première batterie de galets après la gare.
Portillons d'embarquement : AUCUNE ouverture ni fermeture n'est à l'image. Ces deux sons sont ADAPTÉS : l'ouverture d'un choc
mécanique net (28,1 s, bras immobiles à l'image, donc une autre pièce) ; la fermeture d'un triple claquement métallique
(46,2 s), ralenti à 0,8.
Les raies de la gare sont des multiples de 39,8 Hz : elles suivent la vitesse du câble (SonsRemontees.accord).
"""
import sys
from pathlib import Path

import numpy as np

from sons_telecabine_moderne import boucle, coupe, ecrire, fondus, lire, niveau


def ralentir(y: np.ndarray, r: float) -> np.ndarray:
    return np.interp(np.arange(0.0, len(y) - 1.0, r), np.arange(len(y)), y)


def principal() -> None:
    x = lire(Path(sys.argv[1]))
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur/sounds/remontees"
    # niveaux d'après les prises des autres télésièges : tsd_forfait -25,9 dB, tsf_motrice -22,8 dB, tsd_portillons -19,6 dB
    ecrire(out, "tsft_forfait", niveau(fondus(coupe(*x, 17.02, 18.85), 0.02, 0.25), -24.0))
    ecrire(out, "tsft_gare", niveau(boucle(coupe(*x, 8.6, 15.8), 0.8), -24.0))
    # (coup isolé de 32,55 à 33,1 s retiré : il battrait à chaque tour de boucle)
    a, b = coupe(*x, 29.9, 32.55), coupe(*x, 33.1, 34.6)
    n = int(0.35 * 22050)
    u = np.linspace(0.0, np.pi / 2.0, n)
    a[-n:] = a[-n:] * np.cos(u) + b[:n] * np.sin(u)
    ecrire(out, "tsft_motrice", niveau(boucle(np.concatenate([a, b[n:]]), 0.5), -20.0))
    ecrire(out, "tsft_galets", niveau(fondus(coupe(*x, 37.9, 41.0), 0.25, 0.8), -20.0))
    ecrire(out, "tsft_portillon_ouvre", niveau(fondus(coupe(*x, 28.10, 28.75), 0.02, 0.25), -21.0))
    ecrire(out, "tsft_portillon_ferme", niveau(fondus(ralentir(coupe(*x, 46.22, 46.75), 0.8), 0.02, 0.25), -23.0))


if __name__ == "__main__":
    principal()
