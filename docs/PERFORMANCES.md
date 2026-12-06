# Performances mesurées

Machine de mesure : Ryzen 5 8500G, 12 fils (11 pour le calcul), 30 Gio, Linux.
Commande : `cimes banc` (ou `cimes banc --leger` pour le contrôle continu). Un chiffre qui n'est
pas dans ce tableau n'a pas été mesuré.

| Travail | 1 fil | tous les fils | Gain |
|---|---|---|---|
| 256 tuiles de relief (127 × 127 mailles) | 75 ms | 7,8 ms | ×9,5 |
| 2 millions de hauteurs lues sur le relief | — | — | ×5 |
| Fusion de maillages (câbles, pylônes) | — | — | ×3,4 |
| Pose de 23 829 véhicules | — | 0,2 ms | tient dans une image (16,7 ms) |

Dans Godot (station de démonstration) : ouverture du paquet 6 ms, 256 tuiles 15,9 ms, pose des
véhicules 0,18 ms par image.

## Le jeu à l'écran (mesuré les 05 et 06/12/2026)

Machine d'essai : Ryzen 9 5900X, RTX 5070 Ti, Windows, écran 4K à 60 Hz, fenêtre 1600 × 900, réglage de
détail le plus haut. Tignes - Val d'Isère, 15 février à 11 h, skieur immobile face à une gare, une minute.

| | avant | après | ce qui a changé |
|---|---|---|---|
| Pire centième d'image | 76,9 ms | 19,2 ms | bandeau heure/météo : il parcourait toute la scène chaque seconde |
| Fil principal, moyenne | 6,69 ms | 4,71 ms | figurants hors du champ de vision non calculés |
| Fil principal, pire cas | 72,5 ms | 8,2 ms | les deux |
| Skieurs des pistes | 3,71 ms | 1,58 ms | idem, étendu aux files des gares et aux piétons |
| Appels de dessin | 1 962 | 1 736 | idem |

L'image sort à 60 par seconde (16,7 ms) : c'est l'écran qui cadence, le script en occupe moins d'un tiers et
la carte graphique 1,4 ms. Démonstration : fil principal 1,3 ms en moyenne, 2,6 ms au pire.
Chargement de Tignes : collisions du décor 2,5 s, une image figée de 1,5 s (compilation des nuanceurs).

Ce qui reste dans le fil principal, sans point chaud unique : animation des remontées (1,0 à 1,7 ms, une
quinzaine d'étapes), skieurs des pistes (1,6 ms), `main` (0,5 ms).

Non mesuré : puce graphique intégrée, portable, iPad / navigateur, écran à 120 ou 144 Hz.

## Ce qui n'a pas marché (et qu'on a retiré)

- **AVX2** choisi à l'exécution : ×1,0 à ×1,06 sur le relief, **×0,65 à ×0,82 sur la fusion**
  (plus lent). Retiré de la fusion. Le compilateur vectorise déjà le reste.

## Règles

1. Pas de gain annoncé sans mesure avant / après sur la même machine.
2. Le résultat doit être **identique** quel que soit le nombre de fils (tests).
3. Un appel par image pour tous les véhicules (un MultiMesh), un maillage pour tous les câbles,
   un pour tous les pylônes : le nombre d'appels de dessin ne dépend pas du nombre de lignes.
4. Rien de long sur le fil de l'interface (lanceur : vérifications sur un fil de travail).

## À mesurer ensuite

Puce graphique intégrée et iPad en vrai rendu ; relief à 5 m ; détail selon la distance.
