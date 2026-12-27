#!/usr/bin/env python3
"""Sons du train du Gornergrat tirés d'un enregistrement réel : piste son d'une descente filmée en cabine de conduite.
Commande privée, avec autorisation ; ni la piste ni les extraits ne sont versés au dépôt (moteur/modeles_prives/sons/).

    python outils/sons_gornergrat_reels.py <piste> [dossier de sortie, avec complet/ et leger/] [--ecoute=FICHIER.mp3]

<piste> : tout fichier lu par ffmpeg. complet/ : ordinateur ; leger/ : page web (22 050 Hz, mono).

Minutage de la piste (37 min 09 s) :
  - train_cremaillere_lent, _moyen, train_cremaillere (boucles) : 24:12, 7:29 et 32:36,5 ; raies d'engrènement à 128, 162
    et 184 Hz. Les deux dernières remplacent le premier choix (7:00 et 32:20), où des claquements de 24 à 27 dB au-dessus
    du fond revenaient à chaque tour de boucle ;
  - train_traction (boucle, laissée 12 dB sous les autres prises : dans la piste, cette bande est très en dessous du
    roulement ; niveau ESTIMÉ) : 8:00 à 8:13,5, descente régulière, raie d'engrènement à 160 Hz ; au-dessus de 500 Hz
    seulement (le grave est dans les boucles de crémaillère) : souffle, raies de l'équipement électrique et des
    engrenages, en RETENUE. La vidéo ne montre que la descente : aucune prise de l'effort en montée ;
  - train_freinage : 29:31,0 à 29:44,9, arrivée à Findelbach ; les raies descendent, l'arrêt (choc, puis plus de
    roulement) est à 29:42,8, soit 11,8 s dans la prise (T_ARRET_FREINAGE de sons_trains.gd) ;
  - train_arret : 29:42,55 à 29:44,95, le même arrêt (l'ancien extrait, 11:51 à 11:55, était un ralentissement) ;
  - train_auxiliaires (boucle) : 12:05,4 à 12:11,1, à l'arrêt à Riffelberg (raies fixes à 100, 340, 510 et 680 Hz) ;
  - train_demarrage : 30:14,3 à 30:24,3, départ de Findelbach ;
  - train_gong : 35:07,95 à 35:12,9, carillon de bord qui précède chaque annonce d'arrêt (fa dièse 5, mi 5, ré 5, si 4 :
    741, 660, 593 et 494 Hz). Le même motif est à 5:39, 10:57,6, 20:04, 28:48,6 et 35:08 ; la voix commence environ
    6 s après son début, elle est hors de l'extrait. Le roulement est retiré (passe-haut, puis masque spectral réglé sur
    les 3 s qui précèdent).
Rien n'a pu être écouté : choix faits sur spectrogrammes, niveaux par bande et détection de parole.
Non identifiés avec certitude, donc non extraits : portes et signal de départ (claquements à 6:19,0 ; 12:02,0 à 12:03,5 ;
21:02,4 à 21:03,1 ; 29:50 à 29:51,5 ; 29:55,4 ; 30:09,6 ; machine qui tourne de 12:15 à 12:24,5 et de 29:58 à 30:08,5).
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal as sg

RACINE = Path(__file__).resolve().parents[1]
FE = 44100
BOUCLES = ("train_cremaillere_lent", "train_cremaillere_moyen", "train_cremaillere", "train_traction", "train_auxiliaires")


def m(mn: int, s: float) -> float:
    return 60.0 * mn + s


def lire(piste: Path, t0: float, t1: float) -> np.ndarray:
    """Extrait stéréo [n, 2] à 44 100 Hz."""
    brut = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t0:.3f}", "-t", f"{t1 - t0:.3f}", "-i", str(piste), "-vn",
                           "-ac", "2", "-ar", str(FE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(brut, "<f4").astype(float).reshape(-1, 2)


def passe_haut(y: np.ndarray, f: float, ordre: int = 4) -> np.ndarray:
    return sg.sosfiltfilt(sg.butter(ordre, f, "high", fs=FE, output="sos"), y, axis=0)


def boucle(y: np.ndarray, t: float) -> np.ndarray:
    """Raccord à puissance constante : la fin fond dans le début."""
    n = int(t * FE)
    a = np.linspace(0.0, np.pi / 2.0, n)[:, None]
    z = y[:-n].copy()
    z[:n] = y[:n] * np.sin(a) + y[-n:] * np.cos(a)
    return z


def fondus(y: np.ndarray, t0: float, t1: float) -> np.ndarray:
    z = y.copy()
    n0, n1 = int(t0 * FE), int(t1 * FE)
    z[:n0] *= np.sin(np.linspace(0, np.pi / 2, n0))[:, None] ** 2
    z[-n1:] *= np.cos(np.linspace(0, np.pi / 2, n1))[:, None] ** 2
    return z


def niveau(y: np.ndarray, db: float) -> np.ndarray:
    """Niveau efficace voulu (dBFS), crêtes arrondies au-dessus de 0,6."""
    y = y * 10 ** (db / 20.0) / (np.sqrt((y ** 2).mean()) + 1e-12)
    s = 0.6
    h = np.abs(y) > s
    y[h] = np.sign(y[h]) * (s + (0.89 - s) * np.tanh((np.abs(y[h]) - s) / (0.89 - s)))
    return y


def sans_fond(y: np.ndarray, fond: np.ndarray) -> np.ndarray:
    """Masque spectral : garde ce qui dépasse nettement le fond mesuré juste avant (16 dB retirés ailleurs)."""
    n = 4096
    z = np.zeros_like(y)
    for c in range(y.shape[1]):
        _, _, b = sg.stft(fond[:, c], FE, nperseg=n, noverlap=n * 3 // 4)
        _, _, s = sg.stft(y[:, c], FE, nperseg=n, noverlap=n * 3 // 4)
        p = np.abs(s) ** 2 / ((np.abs(b) ** 2).mean(axis=1, keepdims=True) + 1e-15)
        g = np.clip((p - 5.0) / (p + 1e-9), 0.0, 1.0)
        g = sg.convolve(g, np.ones((3, 5)) / 15.0, "same")
        _, r = sg.istft(s * np.maximum(g, 0.16), FE, nperseg=n, noverlap=n * 3 // 4)
        r = r[:len(y)]
        z[:len(r), c] = r
    return z


def extraits(piste: Path) -> dict:
    """Nom → (son stéréo, niveau efficace dans complet/, dans leger/)."""
    e = {}
    for nom, t in (("train_cremaillere_lent", m(24, 12.0)), ("train_cremaillere_moyen", m(7, 29.0)), ("train_cremaillere", m(32, 36.5))):
        e[nom] = (boucle(lire(piste, t, t + 8.8), 0.8), -15.7, -12.7)
    # jeu : à 0,87 de la vitesse de référence, courbe_traction rend une hauteur de 1,046 ; la prise est ralentie d'autant
    y = passe_haut(lire(piste, m(8, 0.0), m(8, 13.5)), 500.0)
    e["train_traction"] = (boucle(sg.resample_poly(y, 1046, 1000, axis=0), 1.2), -27.0, -27.0)
    e["train_freinage"] = (fondus(lire(piste, m(29, 31.0), m(29, 44.9)), 1.5, 0.4), -17.0, -17.0)
    e["train_arret"] = (fondus(lire(piste, m(29, 42.55), m(29, 44.95)), 0.05, 0.6), -20.0, -17.0)
    e["train_auxiliaires"] = (boucle(lire(piste, m(12, 5.4), m(12, 11.1)), 0.8), -20.0, -20.0)
    e["train_demarrage"] = (fondus(lire(piste, m(30, 14.3), m(30, 24.3)), 0.2, 1.6), -17.0, -17.0)
    y = passe_haut(lire(piste, m(35, 4.5), m(35, 12.9)), 440.0, 8)
    n = int(3.45 * FE)
    e["train_gong"] = (fondus(sans_fond(y[n:], y[:int(3.0 * FE)]), 0.03, 0.8), -16.0, -16.0)
    return e


def ecrire(f: Path, y: np.ndarray, fe: int, codec: list) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        w = Path(tmp) / "x.wav"
        with wave.open(str(w), "wb") as s:
            s.setnchannels(y.shape[1])
            s.setsampwidth(2)
            s.setframerate(fe)
            s.writeframes((np.clip(y, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(w), "-map_metadata", "-1", "-fflags", "+bitexact", *codec, str(f)], check=True)


def ecoute(e: dict, f: Path) -> None:
    """Un arrêt en gare, dans l'ordre, sons bruts à leur niveau relatif dans le jeu ; aucun son synthétisé."""
    duree = 63.0
    z = np.zeros((int(duree * FE), 2))

    def poser(nom: str, t: float, db: float, tenue: float = 0.0, f0: float = 0.02, f1: float = 0.02) -> None:
        y = niveau(e[nom][0].copy(), e[nom][1])
        if tenue:
            y = np.tile(y, (int(tenue * FE / len(y)) + 2, 1))[:int(tenue * FE)]
        y = fondus(y, f0, f1) * 10 ** (db / 20.0)
        i = int(t * FE)
        z[i:i + len(y)] += y[:len(z) - i]
    poser("train_cremaillere", 0.0, -6.0, 20.0, 0.5, 4.0)
    poser("train_traction", 0.0, -10.5, 20.0, 0.5, 4.0)
    poser("train_gong", 8.0, -4.0)
    poser("train_cremaillere_moyen", 16.0, -7.5, 6.0, 4.0, 2.0)
    poser("train_cremaillere_lent", 20.0, -10.0, 7.0, 2.0, 5.0)
    poser("train_freinage", 18.0, -8.0)
    poser("train_auxiliaires", 29.5, -20.0, 13.0, 1.0, 1.0)
    poser("train_demarrage", 42.0, -8.0)
    poser("train_cremaillere_lent", 44.0, -10.0, 8.0, 6.0, 2.0)
    poser("train_cremaillere_moyen", 50.0, -7.5, 5.0, 2.0, 2.0)
    poser("train_cremaillere", 53.0, -6.0, 10.0, 2.0, 2.0)
    poser("train_traction", 48.0, -10.5, 15.0, 6.0, 2.0)
    z *= 0.89 / np.abs(z).max()
    ecrire(f, z, FE, ["-c:a", "libmp3lame", "-b:a", "192k"] if f.suffix == ".mp3" else ["-c:a", "libvorbis", "-q:a", "6"])


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    sortie = Path(args[1]) if len(args) > 1 else RACINE / "moteur/modeles_prives/sons"
    sons = extraits(Path(args[0]))
    for d in ("complet", "leger"):
        (sortie / d).mkdir(parents=True, exist_ok=True)
    for nom, (y, db_c, db_l) in sons.items():
        ecrire(sortie / "complet" / (nom + ".ogg"), niveau(y.copy(), db_c), FE, ["-c:a", "libvorbis", "-q:a", "5"])
        # (boucle : rééchantillonnée comme un son sans fin, sinon ses deux bouts ne se raccordent plus)
        n = 4096 if nom in BOUCLES else 0
        y = y[:len(y) // 2 * 2]
        mono = sg.resample_poly(np.concatenate([y[len(y) - n:], y, y[:n]]).mean(axis=1), 1, 2)[n // 2:(len(y) + n) // 2, None]
        ecrire(sortie / "leger" / (nom + ".ogg"), niveau(mono, db_l), FE // 2, ["-c:a", "libvorbis", "-q:a", "2"])
        print(f"{nom} : {len(y) / FE:.2f} s")
    for a in sys.argv[1:]:
        if a.startswith("--ecoute="):
            ecoute(sons, Path(a.split("=", 1)[1]))
