#!/usr/bin/env python3
"""Sons de téléphérique va-et-vient tirés d'un enregistrement réel (piste son, non versée au dépôt).

    python outils/sons_tph_reels.py <piste.wav> [dossier de sortie]

Source : « Meiringen-Reuti », chaîne Gondelbahn Monde, https://youtu.be/bahA1ftSevs, utilisé avec
l'autorisation de l'auteur (crédit dans docs/CREDITS.md), 48 kHz stéréo.
Passages retenus (minutage de la piste, sans voix) :
  - depuis le quai : 3:03,5 à 3:19,4, départ (la note la plus nette monte de 83 à 188 Hz, le niveau de 15 dB) ;
    3:19,4 à 3:24,4, vitesse de croisière ;
  - dans la cabine : 4:00 à 4:13, croisière (note 144 Hz) ; 3:26 à 3:34 l'accélération, 7:00 à 7:26 le
    freinage (note 144 → ~100 Hz, niveau −22 dB) ont servi à mesurer les courbes du jeu (SonsRemontees.accord).
Écartés : 5:02 à 5:12 (passage de pylône, gardé en prise de synthèse dans le jeu), 6:42 à 6:58 (bruit sourd
de +8 dB), le quai avant le départ (2:42 à 3:03 : chocs et pas sans rapport avec la machine).
Boucles : raccord à puissance constante ; la hauteur et le niveau suivent la vitesse dans le jeu.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sons_telecabine_moderne import FE, boucle, coupe, ecrire, lire, niveau, redresser, suivre_note  # noqa: E402


def principal() -> None:
    x, fe = lire(Path(sys.argv[1]))
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[1] / "moteur/sounds/remontees"
    out.mkdir(parents=True, exist_ok=True)
    m = lambda mn, s: 60.0 * mn + s  # noqa: E731
    # quai : croisière en boucle ; départ redressé à la note de croisière (couche « en accélération »)
    ecrire(out, "tph_quai_marche", niveau(boucle(coupe(x, fe, m(3, 19.4), m(3, 24.4)), 0.8), -21.0))
    y = coupe(x, fe, m(3, 3.5), m(3, 19.4))
    t, note = suivre_note(y, 85.0, 186.0)
    ecrire(out, "tph_quai_effort", niveau(boucle(redresser(y, t, note, 186.0), 0.8), -21.0))
    # cabine : croisière en boucle
    ecrire(out, "tph_cabine", niveau(boucle(coupe(x, fe, m(4, 0.0), m(4, 13.0)), 1.2), -24.0))
    print(f"(fréquence d'échantillonnage {FE} Hz, mono)")


if __name__ == "__main__":
    principal()
