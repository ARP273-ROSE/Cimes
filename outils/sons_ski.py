#!/usr/bin/env python3
"""Sons de ski, tirés de prises faites sur les skis (non versées au dépôt).

    python outils/sons_ski.py <dossier des pistes b1.wav à b5.wav> [dossier de sortie]

Prises (deux micros d'un téléphone tenu à la main) : b1, neige lisse, lent (2 à 3 m/s mesurés au défilement de la neige),
à plat puis chasse-neige ; b2, longue descente en courbes, trop rapide pour que le défilement se mesure ; b3, neige meuble,
chasse-neige lent (1,5 à 2,3 m/s) ; b4, virages dérapés, neige projetée, puis arrêt.
Retirés : le grondement du vent et de la main (sous 180 Hz, où les deux micros ne reçoivent plus le même bruit, et les
coups plus graves que 400 Hz qui dépassent le fond) ; aucun passage où une voix est détectée n'est repris.
Le niveau de chaque boucle est aplani (enveloppe lente) : c'est la vitesse du skieur du jeu qui le règle.

Prises du 25/12/2026, facultatives (traitées si le fichier est là) : g1, neige de fin de journée travaillée en grains et
boulettes, glisse entre les virages puis virages (11,5 à 14,5 s écartés : son à hauteur définie, voix possible) ; w1, vent
de crête à rafales, neige soufflée au ras du sol (8,8 à 9,9 s écartés pour la même raison). Le vent garde ses rafales
(pas d'aplanissement) et son grave au-dessus de 70 Hz : c'est le bruit du vent à l'oreille.
"""
import sys
import wave
from math import gcd
from pathlib import Path

import numpy as np
from scipy import signal as sg

FE = 32000
FONDU = 0.18          # s, d'un morceau au suivant
# boucle : (prise, morceaux en s, niveau efficace dBFS)
BOUCLES = {
    # à plat : entre deux virages de la longue descente
    "ski_plat": ("b2", [(10.9, 12.1), (22.4, 23.5), (24.4, 26.4), (30.0, 30.6), (38.0, 39.9), (44.0, 45.0), (46.4, 47.6),
                        (60.0, 61.4), (63.4, 65.4)], -20.0),
    # virage tenu, skis parallèles
    "ski_virage": ("b2", [(65.7, 71.2), (56.9, 59.4)], -20.0),
    # virages dérapés, neige projetée
    "ski_derape": ("b4", [(14.1, 18.6), (10.0, 13.2)], -20.0),
    # freinage appuyé, jusqu'à l'arrêt
    "ski_frein": ("b4", [(19.9, 22.2), (18.0, 19.0), (11.0, 12.6)], -20.0),
    # chasse-neige : neige lisse, puis neige meuble
    "ski_chasse_lisse": ("b1", [(7.6, 10.9)], -20.0),
    "ski_chasse_meuble": ("b3", [(3.2, 11.3)], -20.0),
    # neige en grains (fin de journée) : entre les virages, puis en virage
    "ski_plat_grains": ("g1", [(2.02, 5.0), (8.0, 11.0), (15.0, 18.5), (32.0, 36.0)], -20.0),
    # 27/12/2026, passages restés inexploités : skis à plat, lents, sur neige lisse (b1, avant le chasse-neige) ; skis à plat
    # sur les rainures d'une neige fraîchement damée (b5 ; écartés : 1,2 à 2,9 s et 9 à 10,3 s, son à hauteur définie, voix)
    "ski_plat_lent": ("b1", [(0.2, 5.9)], -20.0),
    "ski_plat_rainures": ("b5", [(3.6, 5.1), (5.6, 8.7), (14.1, 15.6)], -20.0),
    "ski_virage_grains": ("g1", [(19.2, 21.4), (25.0, 27.0), (29.2, 31.0), (39.2, 41.2), (42.0, 43.7)], -20.0),
}
VENT = ("w1", [(0.3, 8.7)], -22.0)      # -> moteur/sounds/vent_rafales_grave.wav et vent_rafales_aigu.wav
# Deux bandes de la même prise (filtres complémentaires : leur somme est la prise), pour que le jeu règle la couleur du vent
# — l'aigu monte avec la vitesse, un abri le coupe d'abord. L'aigu est pris dans un autre ordre : les deux boucles ne
# reviennent pas ensemble, on n'entend pas la répétition.
COUPURE_VENT = 500.0
VENT_AIGU = [(4.0, 8.7), (0.3, 4.2)]


def lire(f: Path) -> tuple[np.ndarray, int]:
    with wave.open(str(f)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
        return x.reshape(-1, w.getnchannels()), w.getframerate()


def sans_vent(x: np.ndarray, fe: int) -> np.ndarray:
    """Un seul micro (les additionner creuse les aigus), sans grondement ; les bouffées graves ramenées à leur fond."""
    y = sg.sosfiltfilt(sg.butter(4, 180.0, "high", fs=fe, output="sos"), x[:, 0])
    f, _, s = sg.stft(y, fe, nperseg=2048, noverlap=1536)
    m = np.abs(s)
    fond = np.median(m, axis=1, keepdims=True) * 1.6
    g = np.where((f < 400.0)[:, None], np.minimum(1.0, fond / (m + 1e-12)), 1.0)
    return sg.istft(s * g, fe, nperseg=2048, noverlap=1536)[1][:len(y)]


def aplanir(y: np.ndarray, t: float = 0.35) -> np.ndarray:
    n = int(t * FE) | 1
    h = np.hanning(n)
    e = np.sqrt(np.maximum(sg.fftconvolve(np.pad(y ** 2, n // 2, "reflect"), h / h.sum(), "valid"), 0.0))
    return y / np.maximum(e, 0.15 * np.median(e))


def enchainer(m: list[np.ndarray]) -> np.ndarray:
    """Morceaux fondus l'un dans l'autre à puissance constante, le dernier dans le premier."""
    n = int(FONDU * FE)
    a = np.linspace(0.0, np.pi / 2.0, n)
    y = m[0]
    for z in m[1:]:
        y = np.concatenate([y[:-n], y[-n:] * np.cos(a) + z[:n] * np.sin(a), z[n:]])
    z = y[:-n].copy()
    z[:n] = y[:n] * np.sin(a) + y[-n:] * np.cos(a)
    return z


def niveau(y: np.ndarray, db: float) -> np.ndarray:
    y = y * 10 ** (db / 20.0) / (np.sqrt((y ** 2).mean()) + 1e-12)
    s, haut = 0.3, 0.55                 # (crêtes arrondies : plusieurs prises s'ajoutent sans saturer)
    h = np.abs(y) > s
    y[h] = np.sign(y[h]) * (s + (haut - s) * np.tanh((np.abs(y[h]) - s) / (haut - s)))
    return y


def ecrire(d: Path, nom: str, y: np.ndarray) -> None:
    with wave.open(str(d / (nom + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FE)
        w.writeframes((np.clip(y, -0.95, 0.95) * 32767).astype("<i2").tobytes())
    p = int(0.1 * FE)
    r = 20 * np.log10([y[k:k + p].std() for k in range(0, len(y) - p, p)])
    j = np.r_[y[-p:], y[:p]]
    print(f"{nom}: {len(y) / FE:.2f} s, {20 * np.log10(y.std()):.1f} dB, par 0,1 s {r.min():.1f} à {r.max():.1f} dB, "
          f"raccord : saut {abs(y[0] - y[-1]) / np.abs(np.diff(j)).max():.2f} du plus grand pas voisin")


def principal() -> None:
    src = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur/sounds/ski"
    out.mkdir(parents=True, exist_ok=True)
    prises = {}
    for nom, (b, morceaux, db) in BOUCLES.items():
        if not (src / f"{b}.wav").exists():
            print(f"{nom}: prise {b} absente, boucle laissée telle quelle")
            continue
        if b not in prises:
            x, fe = lire(src / f"{b}.wav")
            y = sans_vent(x, fe)
            g = gcd(FE, fe)
            prises[b] = sg.resample_poly(y, FE // g, fe // g)
        y = prises[b]
        ecrire(out, nom, niveau(enchainer([aplanir(y[int(t0 * FE):int(t1 * FE)]) for t0, t1 in morceaux]), db))
    b, morceaux, db = VENT
    if (src / f"{b}.wav").exists():
        x, fe = lire(src / f"{b}.wav")
        y = sg.sosfiltfilt(sg.butter(4, 70.0, "high", fs=fe, output="sos"), x[:, 0])
        g = gcd(FE, fe)
        y = sg.resample_poly(y, FE // g, fe // g)
        def boucle(z: np.ndarray, m: list) -> np.ndarray:
            return enchainer([z[int(t0 * FE):int(t1 * FE)] for t0, t1 in m])
        # (passe-bas à phase nulle ; l'aigu est le reste ; un seul gain pour les deux : le niveau d'ensemble est celui d'avant)
        bas = sg.sosfiltfilt(sg.butter(2, COUPURE_VENT, "low", fs=FE, output="sos"), y)
        gain = 10 ** (db / 20.0) / boucle(y, morceaux).std()
        for nom, z, m in (("grave", bas, morceaux), ("aigu", y - bas, VENT_AIGU)):
            z = boucle(z, m) * gain
            ecrire(out.parent, "vent_rafales_" + nom, niveau(z, 20 * np.log10(z.std())))


if __name__ == "__main__":
    principal()
