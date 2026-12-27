#!/usr/bin/env python3
"""Refait hors du jeu le mélange des sons de ski relevé par banc_sons_ski, et le mesure.

    python outils/ecoute_ski.py <journal du banc> [sortie.wav]

Chaque ligne « S » du journal donne l'amplitude et la hauteur de chaque prise, et le vent, toutes les deux images : les
mêmes boucles, lues à la même hauteur, additionnées de même. Affiche niveau et couleur (centre de gravité du spectre) selon
la vitesse ; avec une sortie, assemble un court extrait : à plat à trois vitesses, virages, chasse-neige, dérapage, freinage.
"""
import sys
import wave
from math import gcd
from pathlib import Path

import numpy as np
from scipy import signal as sg

FE = 32000
SONS = Path(__file__).resolve().parents[1] / "moteur/sounds"
PRISES = ["ski_plat", "ski_virage", "ski_derape", "ski_frein", "ski_chasse_lisse", "ski_chasse_meuble",
          "ski_plat_grains", "ski_virage_grains", "ski_plat_lent", "ski_plat_rainures"]


def lire(f: Path) -> np.ndarray:
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
        x = x.reshape(-1, w.getnchannels()).mean(axis=1)
        g = gcd(FE, w.getframerate())
        return sg.resample_poly(x, FE // g, w.getframerate() // g)


def releves(journal: Path) -> dict[str, np.ndarray]:
    """phase → lignes [t, v, a_virage, a_neige, biais, air, vent_db, amplitudes ×6, hauteurs ×6]"""
    r: dict[str, list] = {}
    for ligne in journal.read_text(errors="replace").splitlines():
        m = ligne.split()
        if len(m) == 9 + len(PRISES) and m[0] == "S":
            c = [z.split("/") for z in m[9:]]
            r.setdefault(m[1], []).append([float(z) for z in m[2:9]] + [float(z[0]) for z in c] + [float(z[1]) for z in c])
    return {k: np.array(v) for k, v in r.items()}


def rendre(a: np.ndarray, boucles: list[np.ndarray], vent: np.ndarray | None) -> np.ndarray:
    t = np.arange(int(a[0, 0] * FE), int(a[-1, 0] * FE)) / FE
    y = np.zeros(len(t))
    for i, b in enumerate(boucles):
        g = np.interp(t, a[:, 0], a[:, 7 + i])
        pos = np.cumsum(np.interp(t, a[:, 0], a[:, 7 + len(PRISES) + i])) + 0.37 * len(b)
        y += g * np.interp(pos % len(b), np.arange(len(b) + 1), np.r_[b, b[0]])
    if vent is not None:
        y += 10 ** (np.interp(t, a[:, 0], a[:, 6]) / 20) * vent[np.arange(len(t)) % len(vent)]
    return y


def db(y: np.ndarray) -> float:
    return 20 * np.log10(y.std() + 1e-9)


def centre(y: np.ndarray) -> float:
    f, p = sg.welch(y, FE, nperseg=2048)
    k = f > 180
    return float((f[k] * p[k]).sum() / p[k].sum())


def principal() -> None:
    r = releves(Path(sys.argv[1]))
    boucles = [lire(SONS / "ski" / (n + ".wav")) for n in PRISES]
    vent = lire(SONS / "vent_dehors.wav")
    p = r["plat"]
    print("à plat : vitesse (m/s), skis (dBFS), centre (Hz), vent (dBFS)")
    for v in (1, 2, 3, 5, 8, 12, 16, 20, 24):
        k = np.flatnonzero(p[:, 1] >= v)
        if len(k) and len(p) - k[0] > 20:
            # (cet instant tenu 10 s : toute la boucle, pas un seul passage)
            z = np.repeat(p[k[0]:k[0] + 1], 2, axis=0)
            z[:, 0] = [0.0, 10.0]
            s = rendre(z, boucles, None)
            print(f"  {v:3d}  {db(s):6.1f}  {centre(s):5.0f}  {db(rendre(z, boucles, vent) - s):6.1f}")
    for n, a in r.items():
        if n in ("plat", "bord"):
            continue
        s = rendre(a, boucles, None)
        print(f"{n:9s} skis {db(s):6.1f} dBFS, centre {centre(s):5.0f} Hz, crête {np.abs(s).max():.2f}")
    if len(sys.argv) < 3:
        return
    morceaux = []
    for v in (3.0, 9.0, 18.0):                       # à plat : autour de 10, 30 et 65 km/h
        i = int(np.argmax(p[:, 1] >= v * 0.93))
        morceaux.append(p[i:i + 105])
    for n, t0, t1 in (("virages", 1.0, 9.5), ("chasse", 3.0, 7.0), ("derapage", 0.2, 4.6), ("freinage", 0.0, 9.5)):
        a = r[n]
        morceaux.append(a[(a[:, 0] >= t0) & (a[:, 0] <= t1)])
    y = np.zeros(0)
    n = int(0.12 * FE)
    for a in morceaux:
        s = rendre(a, boucles, vent)
        s[:n] *= np.linspace(0, 1, n)
        s[-n:] *= np.linspace(1, 0, n)
        print(f"extrait à {len(y) / FE:.1f} s : {len(s) / FE:.1f} s, {a[:, 1].min() * 3.6:.0f} à {a[:, 1].max() * 3.6:.0f} km/h")
        y = np.r_[y, s, np.zeros(int(0.35 * FE))]
    with wave.open(sys.argv[2], "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FE)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    principal()
