# Plan

## Fait (0.1.0, socle)

Cœur Rust (relief, câbles, lignes, maillages, paquets signés) · outil `cimes` · liaison Godot et
scène 3D minimale · lanceur bilingue au standard du kit · station de démonstration et reprise de
Tignes – Val d'Isère (67 lignes) · contrôle continu écrit · documents.

## Ensuite, dans l'ordre

1. **Construction multi-système** : workflow qui compile l'outil et la liaison sous Windows,
   macOS, Linux, exporte le moteur Godot et fournit l'artefact `cimes-binaires` au workflow du
   kit. Sans lui, aucun paquet installable.
2. **Essai web / iPad** du module Rust (godot-rust sans fils). Si échec : repli GDScript pour
   le web, cœur Rust pour le bureau.
3. **Détail selon la distance** pour le relief, chargement des tuiles en fond.
4. **Vraies données de ligne** : hauteurs de pylônes mesurées, tension par brin, gares.
5. **Reprise des modèles** de Tignes (véhicules, gares, pylônes) dans le moteur commun.
6. **Deuxième station** par la méthode (`PROGRESSION_STATION_TYPE`), pour prouver que rien de
   propre à Tignes n'est resté dans le moteur.
7. Manuel PDF fr/en ; tests à données aléatoires ; signature des binaires.

## Règles tenues à chaque étape

Mesurer avant d'annoncer · tout estimé marqué ESTIMÉ · tests et audits verts avant de pousser ·
publier seulement sur demande.
