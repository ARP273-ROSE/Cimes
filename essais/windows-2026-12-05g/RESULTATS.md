# Essai Windows n° 7 — 2026-12-05g : lanceur 3 (Tignes de jour)

Zip SHA-256 a9e76bb3799e382a5174846813898e09a4153fbddff0a846a55bf04adff99214 (conforme).
Machine : Ryzen 9 5900X, RTX 5070 Ti, écran 4K à 60 Hz, fenêtre 1600x900, cran 0/7. Scène : 15/02 à 11 h.

## C) MESURE face à la gare, même vue que l'essai 6
Vue d'arrivée, souris non touchée, MESURE lancée environ 100 s après le lancement.

| | essai 6 L3 | essai 6 L4 | **essai 7 L3** |
|---|---|---|---|
| images | 3600 | 3600 | 3600 en 60,0 s |
| image moy / p99 / max (ms) | 16,67 / 19,22 / 20,6 | 16,67 / 18,98 / 22,1 | 16,67 / 19,15 / 20,0 |
| principal moy / p99 / max (ms) | 5,85 / 7,93 / 10,7 | 6,69 / 8,69 / 11,4 | **4,89 / 6,84 / 8,0** |
| rendu p99 / gpu p99 (ms) | 1,57 / 1,48 | 1,73 / 1,53 | 1,60 / 1,45 |
| appels de dessin / objets (médiane) | 1736 / 2067 | 1962 / 2289 | 1736 / 2067 |
| **skieurs_pistes** (ms) | 2,81 | 3,71 | **1,86** |

- skieurs_pistes : −0,95 ms par rapport à l'essai 6 (−34 %) et −1,85 ms par rapport au lanceur 4 (−50 %).
- Fil principal : −0,96 ms en moyenne par rapport à l'essai 6.
- Aucune ligne « [Pic] ». Les 4 erreurs `vertex_array.is_empty()` habituelles apparaissent au chargement.

## B) Bandeau heure/météo
- **Position :** il ne bouge plus. Il reste à la même hauteur (y ≈ 56 px sur 900) avec ou sans l'infobulle de MESURE (b_01, b_02, zoom b_03), ainsi qu'avec l'infobulle de la carte (b_04).
- **Lisibilité de jour :** elle est bonne avec le contour épaissi, sur les structures de la gare (b_03), sur la neige et un fond clair (b_04) et sur le ciel (b_05).

## A) Près d'une gare avec du monde : TSD6 du Bollin
Je m'y suis rendu par la carte, puis j'ai avancé à pied jusqu'à la zone d'embarquement.
- **Méthode :**
  - Tour lent : 6 pas de 360 px en 0,5 s, environ 1 tour et demi.
  - Tours rapides : 4 tours de 1000 à 1600 px en 0,5 s.
  - Une capture juste après chaque pas (a) et une autre 0,4 à 0,6 s plus tard (b) : planches a_01 à a_03.
- **File des portillons :** la foule est déjà entière sur la capture prise juste après la rotation, et identique sur la seconde (zooms a_04 et a_05). Personne ne manque et rien n'apparaît d'un coup au bord de l'image. Les skieurs assis sur les sièges et ceux qui marchent dans la zone d'arrivée sont présents sur les deux captures.
- **Limite :** une capture toutes les 0,5 s environ ne détecte pas un défaut qui durerait une ou deux images.
- **Quai de télécabine ou de téléphérique :** non fait. Aucun n'est visible sur la carte autour du Bollin. J'ai essayé le repère du funiculaire, mais le clic m'a envoyé au TSD4 des Lanches.

## À signaler
- **Siège traversé :** en avançant à pied dans la gare, le skieur traverse un siège en circulation (b_05).
- **Boutons :** sur la paire lente n° 4 (a_02), un bouton « SE HISSER » apparaît brièvement et décale la colonne de boutons (CAMÉRA passe à gauche). Il a disparu 0,4 s plus tard.

Relevé envoyé au NAS (réponse 200). Les chemins personnels du journal sont remplacés par <dossier>.