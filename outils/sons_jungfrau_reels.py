#!/usr/bin/env python3
"""Sons de la Jungfrau tirés d'enregistrements réels (pistes son de vidéos, non versées au dépôt ; crédits : README.md).

    python outils/sons_jungfrau_reels.py train <piste.wav> [dossier]     → moteur/sounds/trains/prises/*.ogg
    python outils/sons_jungfrau_reels.py annonce <piste.wav> [dossier]   → moteur/sounds/remontees/3s_annonce_eiger.ogg

« train » : montée Kleine Scheidegg – col, prise à l'avant de la rame, derrière le poste de conduite (chaîne
AKSense - Zurich, https://youtu.be/GtSnut0R_DI, utilisée avec l'autorisation de l'auteur). Minutage de la piste :
  - train_traction (boucle) : la plage la plus régulière de 21:12 à 23:05, en tunnel à vitesse de ligne (raie
    d'engrènement à 76 Hz : 7,6 m/s avec une crémaillère au pas de 100 mm, ESTIMÉ) ; le bas du spectre (< 180 Hz) est
    retiré, il revient à la boucle de crémaillère du jeu ;
  - train_demarrage : 19:21,3 à 19:29,4, départ d'Eismeer (raies de la traction qui montent de 0 à 1 500 Hz en 8 s) ;
  - train_freinage : 17:17,5 à 17:31, arrivée à Eismeer (raies qui descendent, arrêt à 17:29,3 : 11,8 s dans la prise) ;
  - train_sifflet : 0:58,35 à 0:59,25 (1 173 Hz et son harmonique 3, tuyau fermé), juste avant le départ.
Écartés : 0:20 à 0:57 et 18:15 à 19:15 (voix sur le quai), 6:35 à 7:50 (croisement d'une autre rame), les suites de
claquements de 7:05 à 7:11 et de 19:01 à 19:06 (portes probables, non identifiées avec certitude), 26:00 à la fin
(quai du col, voix). Rien n'a pu être écouté : choix faits sur spectrogrammes, niveaux par bande et détection de parole.

« annonce » : annonce de bienvenue à bord du tricâble, en anglais puis en français, 2:28 à 3:16 (chaîne AKSense -
Zurich, https://youtu.be/rExb4ZwZ77A, avec l'autorisation de l'auteur). La partie en allemand, couverte par le bruit de
la gare, est écartée ; le grondement de la cabine (< 220 Hz) est retiré.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy import signal as sg

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sons_telecabine_moderne import FE, boucle, coupe, ecrire, fondus, lire, niveau  # noqa: E402

RACINE = Path(__file__).resolve().parents[1]


def passe_haut(y: np.ndarray, f: float) -> np.ndarray:
    return sg.sosfiltfilt(sg.butter(4, f, "high", fs=FE, output="sos"), y)


def plage_reguliere(x: np.ndarray, fe: int, t0: float, t1: float, duree: float) -> float:
    """Début de la plage de `duree` s dont les niveaux par bande d'octave bougent le moins."""
    h = fe // 4
    y = x[int(t0 * fe):int(t1 * fe)]
    nb = len(y) // h
    s = np.abs(np.fft.rfft(y[:nb * h].reshape(nb, h) * np.hanning(h), axis=1)) ** 2
    bords = [100, 200, 400, 800, 1600, 3200, 6400]
    lb = 10 * np.log10(np.stack([s[:, a * h // fe:b * h // fe].sum(axis=1) for a, b in zip(bords, bords[1:])], axis=1) + 1e-12)
    n = int(duree * 4)
    ecarts = [np.abs(lb[i:i + n] - np.median(lb[i:i + n], axis=0)).max() for i in range(0, nb - n, 2)]
    i = 2 * int(np.argmin(ecarts))
    print(f"plage la plus régulière : {t0 + i / 4:.2f} à {t0 + i / 4 + duree:.2f} s (écart maxi {min(ecarts):.1f} dB)")
    return t0 + i / 4.0


def ecrire_ogg(d: Path, nom: str, y: np.ndarray) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        ecrire(Path(tmp), nom, y)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{tmp}/{nom}.wav", "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "4", str(d / (nom + ".ogg"))], check=True)


def train(x: np.ndarray, fe: int, out: Path) -> None:
    m = lambda mn, s: 60.0 * mn + s  # noqa: E731
    t = plage_reguliere(x, fe, m(21, 12.0), m(23, 5.0), 13.2)
    ecrire_ogg(out, "train_traction", niveau(boucle(passe_haut(coupe(x, fe, t, t + 13.2), 180.0), 1.2), -15.0))
    ecrire_ogg(out, "train_demarrage", niveau(fondus(coupe(x, fe, m(19, 21.3), m(19, 29.4)), 0.4, 1.4), -17.0))
    ecrire_ogg(out, "train_freinage", niveau(fondus(coupe(x, fe, m(17, 17.5), m(17, 31.0)), 1.5, 1.2), -17.0))
    ecrire_ogg(out, "train_sifflet", niveau(fondus(passe_haut(coupe(x, fe, 58.35, 59.25), 700.0), 0.03, 0.06), -12.0))


def annonce(x: np.ndarray, fe: int, out: Path) -> None:
    y = passe_haut(coupe(x, fe, 148.05, 196.0), 220.0)
    # trois plans de la vidéo, trois fonds : chacun ramené au même niveau de parole (crêtes de l'enveloppe)
    for a, b in ((0.0, 14.9), (14.9, 31.95), (31.95, 48.0)):
        i, j = int(a * FE), min(int(b * FE), len(y))
        e = np.sqrt(sg.convolve(y[i:j] ** 2, np.ones(FE // 10) / (FE // 10), "same"))
        y[i:j] *= 0.2 / np.percentile(e, 90)
    ecrire_ogg(out, "3s_annonce_eiger", niveau(fondus(y, 0.05, 0.8), -20.0))


if __name__ == "__main__":
    genre, src = sys.argv[1], Path(sys.argv[2])
    son, fe_src = lire(src)
    if genre == "train":
        dossier = Path(sys.argv[3]) if len(sys.argv) > 3 else RACINE / "moteur/sounds/trains/prises"
        train(son, fe_src, dossier)
    else:
        dossier = Path(sys.argv[3]) if len(sys.argv) > 3 else RACINE / "moteur/sounds/remontees"
        annonce(son, fe_src, dossier)
