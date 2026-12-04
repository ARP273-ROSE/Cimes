# Audit de départ (04/12/2026)

## Ce qui existait

« Cimes » n'était pas un programme mais un **dossier d'étude** : architecture visée, méthode de
collecte, liste des optimisations, données OSM de plusieurs stations. Le seul code réel est le
simulateur de Tignes – Val d'Isère (Godot 4.6, environ 80 000 lignes de GDScript, un petit module
C++), construit **pour une station** : données, exceptions et moteur y sont mêlés.

| Constat | Conséquence | Réponse dans ce dépôt |
|---|---|---|
| Moteur et données d'une station mêlés | chaque nouvelle station = copie du dépôt | cœur commun + **paquet de station** (données seules) |
| Calcul lourd en GDScript, sur un fil | à-coups au chargement, un cœur utilisé sur douze | cœur **Rust**, parallèle, indépendant du moteur |
| Module C++ sans garde-fou mémoire | lecture hors bornes possible sur une donnée abîmée | Rust sans `unsafe`, lecteurs bornés, aucune panique |
| Contenu téléchargeable = `.pck` Godot (peut contenir du **code**) | un paquet piégé exécute ce qu'il veut | paquet = données, **signé Ed25519**, empreinte par entrée |
| Réglages de détail choisis à la main | mauvais réglage sur machine modeste | relevé de la machine → classe et nombre de fils |
| Textes français en dur par endroits | pas de seconde langue | tables fr/en, tests qui refusent un texte en dur |
| Pas d'audit des dépendances | faille connue invisible | `cargo audit` + `cargo deny`, à chaque poussée et chaque lundi |

## Ce qui est gardé tel quel

- La **méthode** de collecte et de consolidation des données d'une station (elle a fait ses preuves).
- **Godot 4.6** pour l'affichage (voir `DECISIONS.md`).
- Le **kit standard** des applications (installeur, mises à jour signées, rapports d'incident).

## Limites connues de ce socle (rien n'est caché)

- **Le moteur repris lit encore les données de Tignes embarquées** : la station signée est
  vérifiée à l'entrée, mais ne nourrit pas encore le rendu. Tant que ce n'est pas fait, Cimes
  n'affiche qu'une station.
- Les valeurs ci-dessous concernent le cœur Rust et la scène de preuve (`banc_coeur/`), pas le
  moteur repris, qui a ses propres données mesurées.

- Hauteurs de pylônes : 123 sur 723 à Tignes prennent une valeur par défaut — **ESTIMÉ**.
- Tension du câble : modèle simple (une tension par ligne) ; la déviation maximale calculée
  (75,6°) est celle du modèle, pas celle de l'appareil réel.
- Hauteur de gare 4 m : **ESTIMÉ**.
- Niveau de détail du relief : fixé par la classe de machine, pas encore par la distance.
- Le module Rust n'a pas été essayé en version web (iPad) : godot-rust y est encore expérimental.
- Les paquets Windows et macOS ne sont pas construits : le contrôle continu n'a jamais tourné,
  rien n'étant poussé.
