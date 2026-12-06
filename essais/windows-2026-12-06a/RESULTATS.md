# Essai Windows 12 — 2026-12-06a (lanceur « 3 - Tignes de jour »)

Zip vérifié : SHA-256 commence par 49622f34eebce32c. Fenêtre 1600x900, cran 0/7. Journal : 0 ligne ERROR, une [Gel3D] de 1,5 s au chargement.

## C) Mesure d'une minute, vue d'arrivée face à la gare, souris non touchée
MESURE lancée environ 100 s après le lancement. 3600 images en 60,0 s.

| | essai 7 | **essai 12** |
|---|---|---|
| image moy / p99 / max (ms) | 16,67 / 19,15 / 20,0 | 16,67 / 19,64 / 20,8 |
| principal moy / p99 / max (ms) | 4,89 / 6,84 / 8,0 | **4,71 / 6,91 / 8,2** |
| rendu p99 / gpu p99 (ms) | 1,60 / 1,45 | 1,60 / 1,43 |
| appels de dessin / objets (médiane) | 1736 / 2067 | 1736 / 2069 |
| **skieurs_pistes** (ms) | 1,86 | **1,58** |

Pas de régression : moyenne principale −0,18 ms, p99 et max dans le bruit (+0,07 / +0,2 ms), skieurs_pistes −0,28 ms. ligne_remontee 1,54 ms. Relevé envoyé au NAS (200).

## A) Dépose au pied des télésièges, vue d'arrivée sans toucher la souris
- **TSD6 du Bollin** (A1 à 1,5 s, A2 série sur ~7 s) :
  - le skieur est sur la neige plate de l'aire de départ ;
  - les sièges passent à gauche à quelques mètres et ne frôlent plus la caméra.
- **TSD4 des Lanches**, 4 places (A3, A4) : « Au pied de : TSD4 des Lanches ».
  - Le skieur est sur la neige, à côté de la cabane, ni dans un talus ni dans un bâtiment.
  - Les sièges vides passent devant, à plusieurs mètres.
- Remarque : aux Lanches, après une rotation de la vue (B4, image 1a), un siège apparaît tout près de la caméra en bas à gauche. Avec la caméra à 3-4 m derrière le skieur, un siège qui passe derrière lui peut encore la frôler quand on regarde à l'opposé du télésiège. Vue d'arrivée : rien.

## B) Entrées figées
- Situation refaite :
  - fenêtre déplacée à x=1120 (déborde à droite de l'écran 2560x1440), clics CARTE hors écran (x=2621) ;
  - 5 cycles clic + glisser (B1), puis 6 cycles clic, glisser, bascule du premier plan vers le terminal, clic ;
  - le journal montre **13 alternances** premier plan / arrière-plan.
- **Je n'ai pas reproduit le gel**. Le jeu a répondu pendant toute la séquence : les glissers tournaient, CARTE est resté gris, aucun joystick tactile n'est apparu (B2).
- Retour de la fenêtre à l'écran (B3, B4) : tout répond.
  - Le clic CARTE ouvre la carte, et CARTE est vert **avec** la carte.
  - Le glisser de 300 px tourne la vue.
  - La touche Z fait avancer le skieur (9 km/h).
- Je ne peux donc pas confirmer que la parade règle le cas de l'essai 11. Je peux seulement dire que la séquence qui l'entoure ne fige plus rien. La différence avec l'essai 11 : je ne sais pas ce qui avait fait apparaître le joystick, peut-être une entrée tactile venant de la session à distance.
