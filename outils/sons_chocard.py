#!/usr/bin/env python3
"""Cris de chocard à bec jaune du jeu, découpés dans deux enregistrements libres (CC BY-SA 4.0, voir docs/CREDITS.md).

Usage : sons_chocard.py DOSSIER_DES_WAV SORTIE — les deux fichiers d'origine convertis en WAV mono 44,1 kHz
(XC496698.wav et XC496677.wav). Bande 900 Hz – 11 kHz, fondus, crête à −3 dB.
"""
import sys
from pathlib import Path

EXTRAITS = [("XC496698", 0.76, 0.80), ("XC496698", 3.17, 0.74), ("XC496698", 4.05, 0.78),
            ("XC496677", 2.41, 0.33), ("XC496677", 0.50, 0.29)]


def main() -> int:
    import numpy as np
    import scipy.io.wavfile as wavfile
    import scipy.signal as signal
    source, sortie = Path(sys.argv[1]), Path(sys.argv[2])
    for i, (nom, debut, duree) in enumerate(EXTRAITS, 1):
        taux, x = wavfile.read(source / f"{nom}.wav")
        if taux != 44100 or x.ndim != 1:
            raise SystemExit(f"{nom} : WAV mono 44,1 kHz attendu")
        y = signal.sosfiltfilt(signal.butter(4, [900, 11000], "band", fs=taux, output="sos"), x / 32768.0)
        y = y[int(debut * taux):int((debut + duree) * taux)].copy()
        a, b = int(0.012 * taux), int(0.06 * taux)
        y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
        y[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
        y *= 0.708 / np.abs(y).max()
        wavfile.write(sortie / f"chocard_cri_{i}.wav", taux, (y * 32767).astype(np.int16))
        print(f"chocard_cri_{i}.wav : {duree:.2f} s")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
