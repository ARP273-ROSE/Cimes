#!/usr/bin/env python3
"""Sons d'une télécabine débrayable moderne, tirés de quatre prises faites sur place (non versées au dépôt).

    python outils/sons_telecabine_moderne.py <dossier des pistes a1.wav à a4.wav> [dossier de sortie]

Prises : a1, dehors sous la gare, la ligne reprend de la vitesse (sa note la plus nette monte d'environ 340 à 750 Hz) ; a2, dehors,
régime établi, une cabine passe ; a3, en cabine, ligne ; a4, en cabine, gare, fermeture des portes, départ, ligne.
Aucune prise de la porte qui s'ouvre ni du freinage à l'arrivée : ces deux sons sont ADAPTÉS des prises voisines
(portes : les bruits du mécanisme sans le claquement final ; freinage : l'accélération à rebours).
Passages de pylône : prises déjà au dépôt (tcd_pyl_*), rien ici.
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
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
        return x.reshape(-1, w.getnchannels()).mean(axis=1), w.getframerate()


def coupe(x: np.ndarray, fe: int, t0: float, t1: float) -> np.ndarray:
    y = sg.sosfiltfilt(sg.butter(2, 25.0, "high", fs=fe, output="sos"), x)[int(t0 * fe):int(t1 * fe)]
    g = gcd(FE, fe)
    return sg.resample_poly(y, FE // g, fe // g)


def niveau(y: np.ndarray, db: float) -> np.ndarray:
    """Niveau efficace voulu (dBFS) ; les crêtes au-dessus de -1 dB sont arrondies, sans écrêtage dur."""
    y = y * 10 ** (db / 20.0) / (np.sqrt((y ** 2).mean()) + 1e-12)
    s = 0.6
    h = np.abs(y) > s
    y[h] = np.sign(y[h]) * (s + (0.89 - s) * np.tanh((np.abs(y[h]) - s) / (0.89 - s)))
    return y


def boucle(y: np.ndarray, t: float = 0.8) -> np.ndarray:
    """Raccord à puissance constante : la fin fond dans le début, la boucle ne claque pas."""
    n = int(t * FE)
    a = np.linspace(0.0, np.pi / 2.0, n)
    z = y[:-n].copy()
    z[:n] = y[:n] * np.sin(a) + y[-n:] * np.cos(a)
    return z


def fondus(y: np.ndarray, t0: float, t1: float) -> np.ndarray:
    z = y.copy()
    n0, n1 = int(t0 * FE), int(t1 * FE)
    z[:n0] *= np.sin(np.linspace(0, np.pi / 2, n0)) ** 2
    z[-n1:] *= np.cos(np.linspace(0, np.pi / 2, n1)) ** 2
    return z


def suivre_note(y: np.ndarray, f0: float, f1: float) -> tuple[np.ndarray, np.ndarray]:
    """Note qui monte régulièrement de f0 à f1 : la droite (à peine courbée) qui passe par le plus d'énergie."""
    f, t, s = sg.spectrogram(y, FE, nperseg=8192, noverlap=7168)
    l = 10 * np.log10(s + 1e-15)
    l = np.clip(l - sg.medfilt(l, (31, 1)), 0.0, 14.0)
    u, k = (t - t[0]) / (t[-1] - t[0]), np.arange(len(t))
    meilleur, choix = -1.0, (f0, f1, 0.0)
    for a in np.arange(f0 - 30.0, f0 + 30.1, 2.0):
        for b in np.arange(f1 - 30.0, f1 + 30.1, 2.0):
            for c in np.arange(-40.0, 40.1, 4.0):
                n = a + (b - a) * u + c * u * (1.0 - u) * 4.0
                v = l[np.round(n / f[1]).astype(int), k].mean()
                if v > meilleur:
                    meilleur, choix = v, (a, b, c)
    a, b, c = choix
    print(f"note : {a:.0f} à {b:.0f} Hz, courbure {c:.0f} Hz, {meilleur:.1f} dB au-dessus du fond")
    return t, a + (b - a) * u + c * u * (1.0 - u) * 4.0


def redresser(y: np.ndarray, t: np.ndarray, note: np.ndarray, cible: float) -> np.ndarray:
    """Rejoue la prise à vitesse variable pour que sa note reste à la cible : la hauteur suit alors la vitesse du jeu."""
    ti = np.arange(len(y)) / FE
    r = cible / np.interp(ti, t, note)
    u = np.concatenate([[0.0], np.cumsum(1.0 / r)])        # position de sortie de chaque échantillon… inverse
    pos = np.interp(np.arange(0, int(u[-1])), u[:-1], np.arange(len(y)))
    return np.interp(pos, np.arange(len(y)), y)


def ecrire(d: Path, nom: str, y: np.ndarray) -> None:
    with wave.open(str(d / (nom + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FE)
        w.writeframes((np.clip(y, -0.95, 0.95) * 32767).astype("<i2").tobytes())
    print(f"{nom}: {len(y) / FE:.2f} s, {20 * np.log10(np.sqrt((y ** 2).mean())):.1f} dB")


def principal() -> None:
    src = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur/sounds/remontees"
    out.mkdir(parents=True, exist_ok=True)
    a = {n: lire(src / f"a{n}.wav") for n in (1, 2, 4)}
    # dehors : régime établi, puis la prise en accélération redressée à la même note
    ecrire(out, "tcdm_gare_dehors", niveau(boucle(coupe(*a[2], 0.5, 5.0)), -18.0))
    y = coupe(*a[1], 4.0, 22.4)
    t, note = suivre_note(y, 330.0, 700.0)
    ecrire(out, "tcdm_gare_effort", niveau(boucle(redresser(y, t, note, 751.5)), -18.0))
    ecrire(out, "tcdm_cabine_a", niveau(fondus(coupe(*a[2], 4.8, 11.4), 1.2, 1.8), -19.0))
    ecrire(out, "tcdm_cabine_b", niveau(fondus(coupe(*a[1], 22.6, 29.6), 1.2, 1.8), -19.0))
    # en cabine
    ecrire(out, "tcdm_gare", niveau(boucle(coupe(*a[4], 3.6, 8.6)), -24.0))
    ecrire(out, "tcdm_ligne", niveau(boucle(coupe(*a[4], 20.8, 30.4), 1.2), -29.0))
    ecrire(out, "tcdm_portes_ferme", niveau(fondus(coupe(*a[4], 1.95, 3.35), 0.08, 0.35), -19.0))
    ecrire(out, "tcdm_portes_ouvre", niveau(fondus(coupe(*a[4], 2.62, 3.4), 0.05, 0.3), -24.0))
    acc = coupe(*a[4], 12.2, 16.4)
    ecrire(out, "tcdm_lanceur_acc", niveau(fondus(acc, 0.8, 0.9), -20.0))
    ecrire(out, "tcdm_lanceur_dec", niveau(fondus(acc[::-1], 0.6, 1.0), -21.0))


if __name__ == "__main__":
    principal()
