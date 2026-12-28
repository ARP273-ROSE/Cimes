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

## Fil principal par station (audit du 08/12/2026)

Machine de mesure (Ryzen 5 8500G), sans écran donc **sans rendu** : c'est le temps de calcul du jeu par image
(scripts, physique), skieur à son point de départ, après 30 s de jeu. Commande : `cimes/banc_fluidite.gd`, qui
donne aussi la part de chaque système. Budget pour 60 images par seconde : 16,7 ms, rendu compris.

| Station | moyenne | pire centième | remontées | skieurs des pistes |
|---|---|---|---|---|
| Tignes – Val d'Isère | 8,5 ms | 11,3 ms | 1,9 ms | 3,1 ms |
| Deuxième station | 10,9 ms | 16,1 ms | — | — |
| Les 3 Vallées | 11,5 ms | 17,8 ms | — | — |
| Portes du Soleil | 13,0 ms | 17,9 ms | — | — |
| Zermatt – Cervinia | 10,2 → **6,9 ms** | 15,4 → 9,8 ms | 1,7 ms | 3,3 ms |
| Chamonix – Courmayeur | 24,3 → **18,1 ms** | 34,2 → 26,3 ms | 11,2 → 5,4 ms | 4,2 ms |

(« — » : mesuré avant l'ajout du décompte par système. Avec ou sans pack haute définition : même temps à 0,5 ms près.)

Ce qui a été corrigé : le **3S générique** coûtait 7 ms par image à lui seul (22 cabines). La hauteur du câble
porteur nu aux sommets du tube dessiné — une donnée fixe de la ligne construite — était recalculée une soixantaine
de fois par cabine et par image (17 µs l'une). Gardée à la première demande : pose d'une cabine 1,48 → 0,20 ms,
cavaliers 1,2 ms → négligeable. Empreinte des 68 groupes de maillages de Tignes identique avant et après.

Ce qui reste, à Chamonix (départ au pied de cinq remontées) : environ 7 ms hors des systèmes chronométrés, un
téléski débrayable à 1,9 ms (61 perches posées par le chemin lent, sans le module C++), le 3S encore à 2,5 ms.
Ouverture d'une station : 3 à 4,5 s avant la première image, dont 0,8 à 1,4 s de contrôle du pack haute
définition (1 à 1,65 Go relus et comparés au bordereau signé à chaque lancement).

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

## Audit de la vallée de Chamonix (08/12/2026)

Mesures sans écran (fil principal seul), départ au pied de cinq remontées, 30 s après l'entrée.

| | avant | après |
|---|---|---|
| Image moyenne | 13,3 ms | **7,2 à 8,7 ms** |
| Décor (bâtiments, routes) prêt | 64 s de jeu, tout d'un coup | **26 s**, les carrés proches d'abord |
| Fil principal pris par le décor | 4 à 6 ms par image pendant 58 s | 3,6 s en tranches, le reste sur trois fils |

**Cause principale** : les 18 538 bâtiments et les routes (8,2 millions de triangles) étaient calculés sur le fil
principal, 4 ms par image, et posés d'un coup à la fin. Pendant une minute le jeu perdait 4 à 6 ms par image sans
montrer un seul bâtiment ; aucun chronomètre ne le comptait (les « 7 ms non attribuées » de la revue précédente).

Corrigé dans `scripts/decor_pc.gd` et `scripts/domaine_skiable.gd`, à géométrie identique (mêmes comptes de
bâtiments, de triangles ; empreinte du moteur identique) :
- murs et toits calculés hors du fil principal, un carré de 600 m par tâche, trois à la fois, le plus proche de la
  caméra d'abord, posé dès qu'il est prêt ;
- chaussées des routes calculées dans un fil ; seul ce qui lit le relief et les pistes reste sur le fil principal ;
- gares rangées par cases, cercle englobant par ligne : la comparaison de chaque bâtiment à chaque gare et à chaque
  ligne passe de 3,7 s à moins de 1 s ;
- pistes rangées par cases de 250 m (`hors_piste`, `sur_piste`, piste sous le skieur) : mêmes réponses, sans parcourir
  toutes les pistes du domaine à chaque appel.

**Ce qui reste, mesuré** (image de 7,2 ms) : remontées 3,1 ms, dont trois lignes font presque tout — deux téléskis à
perches débrayables à moins de 260 m (0,5 et 1,0 ms : 61 et 77 perches posées une à une en GDScript, le noyau C++ ne
prend pas les téléskis à magasin) et le 3S des Grands Montets (0,8 ms, 0,11 ms par cabine proche) ; skieurs 2,7 ms
(71 skieurs sur les pistes et 130 silhouettes dessinées, dont les files d'attente de trois gares à moins de 120 m).
Pistes pour la suite : téléskis à magasin dans le noyau C++, perches entre 100 et 250 m posées une image sur deux.
Non mesuré ici : la carte graphique (8,2 millions de triangles de bâtiments dans la vallée, portée 2 600 m).

## Décors ajoutés après la 0.2.30 (26/12/2026)

Barrières de piste fermée, jalons de crête, habillage des gares de télésiège, cabanes, abords, panneaux de plan des
pistes : moteur de la 0.2.30 contre l'arbre courant, mêmes paquets de stations, `cimes/banc_fluidite.gd` (qui donne
maintenant aussi le temps d'entrée, le nombre de nœuds et, avec écran, triangles et appels de dessin).

Sans écran (Ryzen 5 8500G, fil principal seul, une mesure par case sauf mention) :

| | Tignes – Val d'Isère avant | après | Portes du Soleil avant | après |
|---|---|---|---|---|
| Entrée (jusqu'au skieur actif) | 4,8 s | 4,6 s | 7,8 s | 7,9 s |
| Image moyenne | 5,47 ms | 5,23 et 6,12 ms (deux mesures) | 5,34 ms | 5,27 ms |
| Pire centième | 8,9 ms | 8,6 et 10,1 ms | 9,1 ms | 8,7 ms |
| Nœuds après 30 s | 83 175 | 83 375 | 61 108 | 62 031 |
| Pire image pendant la construction | 88 ms | 383 ms | 460 ms | 616 ms |

L'image courante n'a pas bougé (écart dans le bruit d'une mesure à l'autre). La construction coûte en plus, une fois, à
Tignes : 252 ms pour les crêtes et les entrées de piste, 485 ms pour les panneaux de plan des pistes. Sans écran rien
n'est étalé, d'où la pire image ; avec écran la recherche des crêtes rend la main toutes les 4 ms.

Avec écran (Ryzen 9 5900X, RTX 5070 Ti, deux mesures lancées en même temps, arbre courant seulement — la file ne sait
pas lancer l'ancien moteur) : image calée sur l'écran (16,7 ms) dans les deux stations ; Tignes 8,9 millions de
triangles, 1 719 appels de dessin (1 736 relevés le 06/12 au même départ) ; Portes du Soleil 4,9 millions, 1 394.

Rendu logiciel (machine de mesure, sans carte graphique) : devant le plus long bord de crête de Tignes, 6,2 s par
image avec les jalons et les cordes, 6,1 s en les cachant ; ailleurs 0,2 à 0,9 s, pareil avec ou sans. La lenteur de
cette vue vient du lieu, pas du décor ajouté. Les lignes `[Gel3D] … scripts N ms` de ces rendus comptaient le dessin :
le libellé dit maintenant « scripts et dessin ».

## Chargement derrière l'écran d'attente (28/12/2026)

Ryzen 9 5900X (24 fils), RTX 5070 Ti, 1600 × 900, sans pack haute définition ; `cimes/banc_gels.gd`, passages alternés
entre l'ancien moteur et le nouveau. Du lancement de la scène à la levée de l'écran.

| | avant | après |
|---|---|---|
| Vallée de Chamonix (3 passages) | 60,8 / 63,8 / 60,6 s | 31,0 / 30,8 / 32,3 s |
| — plus longue image derrière l'écran | 9,2 / 9,8 / 8,6 s | 0,8 s |
| — mémoire vive du moteur au pire | 3,5 Go | 3,9 Go |
| Les 3 Vallées (1 passage) | 33,5 s, image de 1,5 s | 26,0 s, image de 0,8 s |

- Passages à niveau cherchés dans un fil : c'était l'image de 9 s.
- Trains, édifices, courses et faune posés par étapes ; première image 3D préparée à part, dans une petite vue.
- Décor : la part de chaque image suit la durée des images derrière l'écran (4 ms en jeu).
- **Plus de fils n'est pas plus rapide** : décor en 12 et 14 s à trois tâches, 16 s à quatre, 22 s à six ou huit ; en
  priorité haute, sur vingt fils, 28 s. Les scripts se gênent entre eux et ralentissent aussi le fil principal.
- « Plus longue image » : sans la toute première (scène montée avant tout affichage, 1,2 à 1,5 s).
- Pas mesuré : machine à 4 fils, page web.
