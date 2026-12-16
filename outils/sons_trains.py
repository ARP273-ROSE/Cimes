# -*- coding: utf-8 -*-
"""Sons des trains à crémaillère, SYNTHÉTISÉS (aucun enregistrement) : moteur/sounds/trains/*.wav.

Mono 22 050 Hz, 16 bits. Les boucles se referment sans saut : chaque fréquence y fait un nombre entier de périodes
et les bruits sont filtrés en circulaire (FFT sur la longueur de la boucle). Le jeu (moteur_cimes/sons_trains.gd) les
rejoue en accordant hauteur et volume sur la vitesse et la pente de la rame.

- train_cremaillere : roue dentée dans la crémaillère Abt. Pas de 120 mm, deux lames décalées d'un demi-pas : un
  engrènement tous les 60 mm, soit 139 Hz à 8,33 m/s (30 km/h, vitesse de la ligne), plus le grondement de la voie.
- train_traction : moteurs asynchrones triphasés (ligne en 725 V 50 Hz) : ronflement magnétique 100/300 Hz, raie
  d'encoches et sifflement du convertisseur des rames récentes. Fréquences des raies : ESTIMÉES.
- train_gong : carillon à trois notes avant l'annonce (notes ESTIMÉES).
- train_portes : trois bips, chuintement pneumatique, butée des vantaux (ESTIMÉ).
- train_depart : signal de départ, deux tons brefs (ESTIMÉ).
- train_arret : desserrage d'air et crissement bref à l'arrêt (ESTIMÉ).
- quai_foule : murmure de foule légère, sans voix intelligible (bruit en bande modulé lentement).

    python3 outils/sons_trains.py   (numpy)
"""
import wave
from pathlib import Path

import numpy as np

FS = 22050
SORTIE = Path(__file__).resolve().parent.parent / 'moteur' / 'sounds' / 'trains'
RNG = np.random.default_rng(20261216)


def _ecrire(nom, x, crete=0.89):
    x = np.asarray(x, dtype=np.float64)
    x = x / max(np.max(np.abs(x)), 1e-9) * crete
    SORTIE.mkdir(parents=True, exist_ok=True)
    with wave.open(str(SORTIE / (nom + '.wav')), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes((x * 32767.0).astype('<i2').tobytes())


def _bruit_bande(n, f0, f1, pente=0.0):
    """Bruit circulaire (boucle sans raccord) limité à [f0, f1] Hz, spectre en f^-pente."""
    spec = np.fft.rfft(RNG.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / FS)
    g = ((f >= f0) & (f <= f1)).astype(float)
    g[1:] *= f[1:] ** (-pente * 0.5)
    g[0] = 0.0
    x = np.fft.irfft(spec * g, n)
    return x / np.std(x)


def _t(d):
    return np.arange(int(round(d * FS))) / FS


def cremaillere():
    d = 2.0
    t = _t(d)
    n = t.size
    f_eng = 139.0                       # engrènements par seconde à 8,33 m/s (278 dans 2 s)
    x = np.zeros(n)
    # chocs d'engrènement : résonance amortie de la roue dentée, lames alternées (le demi-pas d'Abt)
    k = np.arange(int(f_eng * d))
    for i in k:
        t0 = i / f_eng
        a = (1.0 if i % 2 == 0 else 0.8) * (1.0 + 0.12 * RNG.standard_normal())
        dt = np.mod(t - t0, d)          # (circulaire : la fin du dernier choc revient au début de la boucle)
        x += a * np.exp(-dt / 0.006) * np.sin(2 * np.pi * 950.0 * dt)
    # grondement harmonique de l'engrènement et sifflement du réducteur (raies entières sur 2 s)
    for h, a in [(1, 0.5), (2, 0.25), (3, 0.12), (4, 0.06)]:
        x += a * np.sin(2 * np.pi * f_eng * h * t + RNG.uniform(0, 6.28))
    x += 0.10 * np.sin(2 * np.pi * 506.5 * t)
    # roulement de la voie : bruit grave
    x += 0.55 * _bruit_bande(n, 30.0, 700.0, 1.0)
    return x


def traction():
    d = 2.0
    t = _t(d)
    x = 0.6 * np.sin(2 * np.pi * 100.0 * t) + 0.25 * np.sin(2 * np.pi * 300.0 * t + 1.0)
    x += 0.35 * np.sin(2 * np.pi * 840.0 * t) * (1.0 + 0.2 * np.sin(2 * np.pi * 3.0 * t))
    x += 0.18 * np.sin(2 * np.pi * 1520.0 * t) + 0.08 * np.sin(2 * np.pi * 3040.0 * t)
    x += 0.25 * _bruit_bande(t.size, 80.0, 2500.0, 1.0)
    return x


def _cloche(f, d, decl):
    t = _t(d)
    x = np.zeros(t.size)
    for r, a, tau in [(1.0, 1.0, decl), (2.0, 0.35, decl * 0.6), (2.76, 0.25, decl * 0.45), (5.4, 0.08, decl * 0.25)]:
        x += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / tau)
    return x * np.minimum(1.0, t / 0.004)


def gong():
    d = 2.6
    x = np.zeros(int(d * FS))
    for i, f in enumerate([784.0, 659.3, 523.3]):
        c = _cloche(f, d - 0.45 * i, 0.9)
        x[int(0.45 * i * FS):int(0.45 * i * FS) + c.size] += c
    return x


def portes():
    d = 2.4
    t = _t(d)
    x = np.zeros(t.size)
    for i in range(3):
        m = (t >= 0.3 * i) & (t < 0.3 * i + 0.15)
        x[m] += 0.5 * np.sign(np.sin(2 * np.pi * 1050.0 * t[m])) * 0.6
    m = t >= 0.95
    dt = t[m] - 0.95
    x[m] += 0.5 * _bruit_bande(m.sum(), 1500.0, 8000.0) * np.exp(-dt / 0.35) * np.minimum(1.0, dt / 0.05)
    m = t >= 1.7
    dt = t[m] - 1.7
    x[m] += 0.9 * np.sin(2 * np.pi * 70.0 * dt) * np.exp(-dt / 0.06) + 0.3 * _bruit_bande(m.sum(), 100.0, 1500.0) * np.exp(-dt / 0.03)
    return x


def depart():
    d = 1.4
    t = _t(d)
    env = np.zeros(t.size)
    for a, b in [(0.0, 0.45), (0.6, 1.3)]:
        m = (t >= a) & (t < b)
        env[m] = np.minimum(1.0, (t[m] - a) / 0.02) * np.minimum(1.0, (b - t[m]) / 0.03)
    x = np.zeros(t.size)
    for f, a in [(660.0, 1.0), (880.0, 0.7)]:
        for h, ah in [(1, 1.0), (2, 0.3), (3, 0.15)]:
            x += a * ah * np.sin(2 * np.pi * f * h * t)
    return x * env


def arret():
    d = 1.6
    t = _t(d)
    x = 0.8 * _bruit_bande(t.size, 2000.0, 9000.0) * np.exp(-t / 0.45) * np.minimum(1.0, t / 0.02)
    x += 0.25 * np.sin(2 * np.pi * (2400.0 - 300.0 * t) * t) * np.exp(-t / 0.2)
    return x


def foule():
    d = 8.0
    t = _t(d)
    n = t.size
    x = np.zeros(n)
    # une dizaine de « bavardages » lointains : bruit en bande de voix, enveloppe lente (sans formants : inintelligible)
    for k in range(10):
        b = _bruit_bande(n, 250.0 + 40 * k, 1800.0 + 60 * k, 1.5)
        env = np.zeros(n)
        for j in range(4):
            f = RNG.integers(1, 24) / d            # périodes entières dans la boucle
            env += np.sin(2 * np.pi * f * t + RNG.uniform(0, 6.28))
        env = np.clip(0.4 + 0.3 * env, 0.0, None)
        x += b * env
    x += 0.8 * _bruit_bande(n, 40.0, 400.0, 1.0)
    return x


def principal():
    _ecrire('train_cremaillere', cremaillere(), 0.7)
    _ecrire('train_traction', traction(), 0.7)
    _ecrire('train_gong', gong())
    _ecrire('train_portes', portes())
    _ecrire('train_depart', depart())
    _ecrire('train_arret', arret())
    _ecrire('quai_foule', foule(), 0.6)


if __name__ == '__main__':
    principal()
