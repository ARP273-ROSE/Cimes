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
