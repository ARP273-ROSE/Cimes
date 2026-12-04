# Plan

## Fait (0.1.0, socle)

Cœur Rust (relief, câbles, lignes, maillages, paquets signés) · outil `cimes` · liaison Godot et
scène 3D minimale · lanceur bilingue au standard du kit · station de démonstration et reprise de
Tignes – Val d'Isère (67 lignes) · contrôle continu écrit · documents.

## Fait le 04/12 au soir

Moteur 3D de Tignes repris en entier dans `moteur/` (rendu, relief HD, remontées, physique, sons,
module C++) ; porte d'entrée Cimes : aucune scène ne se charge sans station authentique.

## Ensuite, dans l'ordre

1. **Sortir les données de Tignes du moteur** : aujourd'hui le moteur lit encore ses propres
   fichiers (`data/`, 21 Mo) ; la station signée n'est que vérifiée. Entrée par entrée (lignes,
   relief fin, décor, horizon, sons propres aux lieux), elles passent dans le paquet `.cimes`
   et le moteur les lit par la porte. C'est ce qui rend possible une deuxième station.
2. **Pack haute définition** (relief au mètre, photo aérienne, arbres : 780 Mo) : le signer comme
   un paquet Cimes au lieu d'un dossier posé à côté de l'exécutable.
3. **Construction multi-système** : module C++ et liaison Rust sous Windows, macOS, Linux, export
   Godot, artefact `cimes-binaires` pour le workflow du kit.
4. **Textes du moteur en deux langues** : l'interface 3D reprise est surtout en français.
5. **Essai web / iPad** avec la liaison Rust (le module C++ y tourne déjà).
6. **Deuxième station** par la méthode, pour prouver que rien de propre à Tignes ne reste.
7. Manuel PDF fr/en ; tests à données aléatoires ; signature des binaires.

## Règles tenues à chaque étape

Mesurer avant d'annoncer · tout estimé marqué ESTIMÉ · tests et audits verts avant de pousser ·
publier seulement sur demande.
