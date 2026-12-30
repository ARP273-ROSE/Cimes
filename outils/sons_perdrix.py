#!/usr/bin/env python3
"""Sons de l'ancienne télécabine de la Perdrix (1974), tirés des vidéos de la chaîne « Transports câblés » (avec l'accord de l'auteur).

    python outils/sons_perdrix.py <dossier des pistes gare.wav et voyage.wav (mono)> [dossier de sortie]

Pistes, non versées au dépôt : gare = ambiance de la gare du bas, une cabine tous les 52 m à 2,5 m/s (vidéo oPZsRZbmWCY) ; voyage = un trajet
entier depuis la cabine (vidéo srRLctbcdos).
  p74_gare         une période entière de la gare : 52 m / 2,5 m/s = 20,80 s, lanceur et ralentisseur compris (corrélation 0,999 au raccord)
  p74_convoyage    à bord, sur les tapis de la gare du haut : claquement tous les 0,30 s
  p74_lanceur_dec  à bord, entrée dans le ralentisseur ; p74_lanceur_acc : à bord, lanceur du bas jusqu'à la sortie de gare
Bornes des deux derniers lues sur l'image et le spectrogramme. Sons non écoutés.
"""
import sys
import wave
from math import gcd
from pathlib import Path

import numpy as np
from scipy import signal as sg

FE = 22050


def lire(f: Path) -> tuple[np.ndarray, int]:
    with wave.open(str(f)) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0, w.getframerate()


def boucle(x: np.ndarray, r: int, debut: float, periode: float, jeu: float, fondu: float) -> np.ndarray:
    """Morceau d'une période, ajustée à `jeu` secondes près au meilleur recouvrement, bout fondu dans le début."""
    i, m, k = int(debut * r), r // 2, int(jeu * r)
    a, s = x[i:i + m], x[i + int(periode * r) - k:i + int(periode * r) + m + k]
    n = int(periode * r) - k + int(sg.fftconvolve(s, a[::-1], "valid").argmax())
    b = x[i + n:i + n + m]
    c = float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b)))
    print(f"période {n / r:.4f} s, corrélation {c:.3f}")
    f = int(fondu * r)
    u = np.linspace(0.0, 1.0, f)
    g, d = (u, 1 - u) if c > 0.6 else (np.sqrt(u), np.sqrt(1 - u))
    y = x[i:i + n].copy()
    y[:f] = y[:f] * g + x[i + n:i + n + f] * d
    return y


def coupe(x: np.ndarray, r: int, a: float, b: float, entree: float, sortie: float) -> np.ndarray:
    y = x[int(a * r):int(b * r)].copy()
    e, s = int(entree * r), int(sortie * r)
    y[:e] *= np.linspace(0.0, 1.0, e)
    y[-s:] *= np.linspace(1.0, 0.0, s)
    return y


def ecrire(f: Path, x: np.ndarray, r: int, niveau: float) -> None:
    x = sg.resample_poly(x, FE // gcd(FE, r), r // gcd(FE, r))
    x = np.clip(x * 10 ** (niveau / 20) / np.sqrt((x ** 2).mean()), -1, 1)
    with wave.open(str(f), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{f.name} : {len(x) / FE:.2f} s, crête {np.abs(x).max():.2f}")


def main() -> None:
    e = Path(sys.argv[1])
    o = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur" / "sounds" / "remontees"
    g, r = lire(e / "gare.wav")
    ecrire(o / "p74_gare.wav", boucle(g, r, 294.0, 20.8, 0.01, 0.05), r, -20.5)
    v, r = lire(e / "voyage.wav")
    ecrire(o / "p74_convoyage.wav", boucle(v, r, 467.98, 3.0, 0.06, 0.12), r, -21.0)
    ecrire(o / "p74_lanceur_dec.wav", coupe(v, r, 461.2, 463.3, 0.02, 0.25), r, -20.5)
    ecrire(o / "p74_lanceur_acc.wav", coupe(v, r, 211.5, 218.5, 0.25, 0.5), r, -20.0)


if __name__ == "__main__":
    main()
