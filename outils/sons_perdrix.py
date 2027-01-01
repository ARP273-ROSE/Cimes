#!/usr/bin/env python3
"""Sons de l'ancienne télécabine de la Perdrix (1974), tirés des vidéos de la chaîne « Transports câblés » (avec l'accord de l'auteur).

    python outils/sons_perdrix.py <dossier des pistes gare.wav, voyage.wav et hiver.wav (mono)> [dossier de sortie]

Pistes, non versées au dépôt : gare = ambiance de la gare du bas, une cabine tous les 52 m à 2,5 m/s (vidéo oPZsRZbmWCY) ; voyage = un trajet
entier depuis la cabine (vidéo srRLctbcdos) ; hiver = les gares en hiver (vidéo HxMywolfY2g).
  p74_gare         une période entière de la gare : 52 m / 2,5 m/s = 20,80 s (corrélation 0,999 au raccord), claquements retirés
  p74_convoyage    à bord, sur les tapis de la gare du haut, claquements retirés
  p74_lanceur_dec  à bord, entrée dans le ralentisseur ; p74_lanceur_acc : à bord, lanceur du bas jusqu'à la sortie de gare
  p74_dent         une dent de la chaîne anti-retour ; p74_prise : la dent qui prend la cabine, sourd
  p74_tac          une pince qui prend la crémaillère (entrée, 461,28 s ; au départ, deux coups à 0,32 s l'un de l'autre, 218,01 et
                   218,33 s : les deux pinces d'une cabine). Joué une fois par pince ; retiré des deux prises du lanceur
Les claquements tous les 0,30 s ne sont pas ceux des tapis : sur le voyage, leur périodicité apparaît à l'arrivée de la cabine et cesse dix
secondes après, toujours sur les tapis ; c'est la chaîne, qui ne marche qu'après une arrivée (0,6 m/s : une dent tous les 18 cm). Le jeu les
joue donc au passage de chaque dent, et les boucles d'ambiance n'en gardent rien.
Bornes lues sur l'image et le spectrogramme ; « prise » : le coup le plus sourd de l'arrivée (+17 dB entre 80 et 800 Hz). Sons non écoutés.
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


def sans_coups(x: np.ndarray, r: int) -> np.ndarray:
    """Retire les coups brefs : chaque bande ramenée à sa médiane sur 0,35 s, là où tout l'aigu dépasse la sienne de 3 dB."""
    n = 512
    f, _, z = sg.stft(x, r, nperseg=n, noverlap=n * 3 // 4)
    a = np.abs(z) + 1e-9
    k = int(0.35 * r / (n // 4)) | 1
    med = sg.medfilt(a, (1, k))
    aigu = (f > 2000) & (f < 10000)
    e = 20 * np.log10(a[aigu]).mean(0)
    coup = sg.medfilt(e, k)
    masque = np.convolve(e - coup > 2.0, np.ones(7), "same") > 0
    g = np.where(masque & (a > med), med / a, 1.0)
    _, y = sg.istft(z * g, r, nperseg=n, noverlap=n * 3 // 4)
    print(f"coups retirés : {100 * masque.mean():.0f} % du temps")
    return y[:len(x)]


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
    ecrire(o / "p74_gare.wav", boucle(sans_coups(g[int(293 * r):int(317 * r)], r), r, 1.0, 20.8, 0.01, 0.05), r, -20.5)
    v, r = lire(e / "voyage.wav")
    ecrire(o / "p74_convoyage.wav", boucle(sans_coups(v[int(472 * r):int(482 * r)], r), r, 1.0, 6.0, 0.06, 0.3), r, -21.0)
    ecrire(o / "p74_lanceur_dec.wav", coupe(v, r, 461.58, 463.3, 0.10, 0.25), r, -20.5)
    ecrire(o / "p74_lanceur_acc.wav", coupe(v, r, 211.5, 217.95, 0.25, 0.5), r, -20.0)
    ecrire(o / "p74_tac.wav", coupe(sg.sosfiltfilt(sg.butter(2, 180, "high", fs=r, output="sos"), v), r, 461.268, 461.455, 0.004, 0.11), r, -17.0)
    ecrire(o / "p74_prise.wav", coupe(v, r, 465.36, 465.80, 0.01, 0.25), r, -15.0)
    h, r = lire(e / "hiver.wav")
    h = sg.sosfiltfilt(sg.butter(2, 250, "high", fs=r, output="sos"), h[int(800 * r):int(820 * r)])
    ecrire(o / "p74_dent.wav", coupe(h, r, 9.895, 10.06, 0.004, 0.09), r, -19.0)


if __name__ == "__main__":
    main()
