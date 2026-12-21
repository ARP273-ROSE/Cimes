#!/usr/bin/env python3
"""Sons d'une gare de 3S entendue du quai, tirés d'une prise faite sur place (non versée au dépôt).

    python outils/sons_gare_3s.py <piste.wav> [dossier de sortie]

Prise à vitesse constante : la boucle suit la vitesse du câble dans le jeu (hauteur et niveau, loi ESTIMÉE). Les trois
sifflements fixes du variateur (2435, 2500, 2564 Hz) ne dépendent pas de la vitesse : ils sont retirés de la boucle.
Cabine qui sort : aucune prise, ADAPTÉE de celle qui arrive.
"""
import sys
from pathlib import Path

import numpy as np
from scipy import signal as sg

from sons_telecabine_moderne import FE, boucle, coupe, ecrire, fondus, lire, niveau


def sans_variateur(y: np.ndarray) -> np.ndarray:
    for f in (2435.0, 2500.0, 2564.0):
        y = sg.sosfiltfilt(sg.butter(2, [f - 18.0, f + 18.0], "bandstop", fs=FE, output="sos"), y)
    return y


def plage_calme(x: np.ndarray, fe: int, t0: float, t1: float, duree: float) -> float:
    """Début de la plage au niveau le plus régulier entre t0 et t1."""
    k = fe // 4
    e = np.array([10 * np.log10((x[i:i + k] ** 2).mean() + 1e-12) for i in range(int(t0 * fe), int(t1 * fe), k)])
    n = int(duree * 4)
    return t0 + int(np.argmin([e[i:i + n].std() for i in range(len(e) - n)])) / 4.0


def principal() -> None:
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur/sounds/remontees"
    x, fe = lire(Path(sys.argv[1]))
    t = plage_calme(x, fe, 4.0, 52.0, 11.0)
    print(f"boucle prise de {t:.2f} à {t + 11.0:.2f} s")
    ecrire(out, "3s_gare_dehors", niveau(boucle(sans_variateur(coupe(x, fe, t, t + 11.0)), 1.2), -18.0))
    ecrire(out, "3s_cabine_a", niveau(fondus(coupe(x, fe, 57.0, 64.0), 0.8, 2.0), -18.0))
    ecrire(out, "3s_cabine_b", niveau(fondus(coupe(x, fe, 57.6, 62.2), 0.4, 2.2), -20.0))


if __name__ == "__main__":
    principal()
