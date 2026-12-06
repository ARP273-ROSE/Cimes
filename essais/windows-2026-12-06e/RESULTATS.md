# Essai Windows 16 — 2026-12-06e : page web avec le module C++

Conditions identiques à l'essai 15 :
- zip SHA-256 da3afd17ea8a7c12 ;
- `http.server` lié à 127.0.0.1, port 8765 pour demo, 8766 pour tignes ;
- Chrome 158, profils vierges neufs, fenêtre 1600x1000, écran 2560x1440 à 150 % ;
- pilotage par le protocole de débogage, sans toucher à la page avant la fin du démarrage ;
- temps comptés depuis le branchement de la veille, navigation à ~2,2 s.

Module C++ :
- `Build configuration: Emscripten 4.0.20, single-threaded, GDExtension support.` présent dans les deux pages.
- `[NoyauRemontee] module C++ actif` : demo à 24,1 s (première ligne tsd6_demo_000), tignes à 82,0 s (première ligne tsd6_bollin).

## A) demo, comparée à l'essai 15
| | essai 15 | essai 16 |
|---|---|---|
| CIMES_PORTE | 6,1 s | 6,3 s |
| [Relief] prêt | 10,2 s | 11,1 s |
| [Skieur] décor prêt | 11,4 s | 12,3 s |
| Gels | 4,5 / 2,4 s | 3,9 / 2,1 / 3,5 s (le 3e à 24,1 s, au moment où le module C++ s'active) |
| Crans | 4→5 (23 i/s)→6 (31 i/s), puis 5↔6 | 4→5 (23 i/s, 20 s)→6 (31 i/s, 26 s), puis 5 « marge » à 71 s → 6 à 75,5 s (39 i/s, à-coups 0 %) |
| i/s après 1 min (rAF, 10 s) | 30,2-30,5, pire 33-50 ms | **59,9**, pire 33 ms (vers 80 s), puis 30,2, pire 50 ms (vers 100 s) |
| Mémoire, rendu / GPU / tas JS | 947 / 633 / 161 Mo | **762 / 611 / 107 Mo** |

Je n'ai cliqué sur rien dans demo cette fois ; le skieur est au pied du TSD (A1). Le 60 i/s n'a pas tenu : 20 s plus tard on était de nouveau à 30 i/s, sans doute à cause du retour au cran 6/6, plafonné à 30 i/s.

## B) tignes, comparée à l'essai 15
| | essai 15 | essai 16 |
|---|---|---|
| CIMES_PORTE | 6,1 s | 6,5 s |
| 1er gel (dans la cabine) | 9,3 s | 8,6 s |
| [Relief] prêt | 48,7 s | **53,6 s** |
| [View] skieur | 52,6 s | **57,7 s** |
| Gels après l'arrivée | 2,9 / 12,0 / 1,0 / 4,1 s | **3,3 / 11,1 s**, puis plus rien jusqu'à la fin (~3,5 min, dont 2 bascules pupitre/skieur) |
| i/s à 2 min (rAF, 10 s) | 24,9 i/s, pire 67 ms | **30,2 i/s, pire 50 ms** |
| Mémoire à 2 min, rendu / GPU / tas JS | 1300 / 1301 / 178 Mo | 1441 / 1328 / 209 Mo |

À l'essai 15, le gel de 4,1 s était survenu pendant que je skiais. Ici je n'ai pas skié : le dernier gel n'est donc pas comparable.

- **Rangée PANNE / INVERSER / PHARES : disparue à ski.** Il ne reste que MODE SKIEUR (vert) en haut à droite. « PARTIE NORMALE » a aussi disparu (B2).
- **1er clic sur MODE SKIEUR** : retour au pupitre de la cabine avec toute la rangée et PARTIE NORMALE (B3).
- **2e clic au même endroit** : il tombe sur **ANNONCES** et ouvre « ANNONCES AUDIO » (B4). Au pupitre, MODE SKIEUR n'est plus dans le coin : c'est l'avant-dernier bouton de la rangée, donc un double clic au même endroit ne fait pas l'aller-retour.
- Après FERMER et un clic sur le vrai MODE SKIEUR de la rangée : **retour au skieur** à la même place, avec la rangée effacée (B5). 59,5 i/s au pupitre, 30,4 i/s au retour au skieur.

## C) Lignes rouges nouvelles par rapport à l'essai 15
**Aucune.** Mêmes lignes :
- `warning: unsupported syscall: __syscall_prlimit64` ;
- 404 `cuites/` : demo tsd6_demo_000, tcd10_demo_001 ; tignes tsd4_lanches, tsd6_bollin, tichot, tufs, fresse, et leurs `.pyl1` ;
- `[Perf]` et `[Gel3D]`, qui sortent sur stderr.

Aucune exception. Le 404 `musique/gare_basse.mp3` de l'essai 15 n'est pas revenu, mais je n'ai pas skié jusqu'à une gare cette fois.
