# Progression de Cimes

**REPRENDRE ICI (04/12/2026)** : socle 0.1.0 commité en local sur `main`, **rien de poussé, pas de
dépôt GitHub créé**. Prochaine étape : workflow de construction multi-système (`docs/PLAN.md`,
point 1), puis essai web / iPad. Attendu de l'utilisateur : sauvegarder la clé privée des
paquets ; dire s'il faut créer le dépôt GitHub et pousser.

| Indicateur | Valeur |
|---|---|
| Tests Rust | 49 verts (avec et sans parallélisme) ; clippy, fmt, deny, audit verts |
| Tests Python | 60 verts, 1 sauté (historique git, sans objet avant le premier commit) |
| Stations | démonstration (12 lignes, versionnée) ; Tignes – Val d'Isère (67 lignes, locale) |
| Mesures | voir `docs/PERFORMANCES.md` |

- [x] Audit de l'existant, décisions (Rust, Godot gardé, lanceur PyQt6, paquet signé)
- [x] Cœur Rust, outil `cimes`, liaison Godot, scène 3D minimale
- [x] Lanceur bilingue, kit standard posé, logo
- [x] Contrôle continu écrit (`.github/workflows/controle.yml`) — jamais exécuté (rien de poussé)
- [x] Faille RUSTSEC-2026-0620 corrigée le jour même
- [ ] Construction Windows / macOS / Linux + export Godot (artefact `cimes-binaires`)
- [ ] Essai web / iPad du module Rust
- [ ] Détail du relief selon la distance, chargement en fond
- [ ] Hauteurs de pylônes mesurées (123 sur 723 par défaut à Tignes, ESTIMÉ), tension par brin
- [ ] Modèles 3D repris de Tignes ; deuxième station
- [ ] Manuel PDF fr/en ; `cargo fuzz` ; signature des binaires

Pour travailler ici : `outils/cargo.sh …` (image Docker `cimes-rust`, réglages de la machine dans
`outils/local.env`, non versionné) ; tests Python avec l'environnement du kit. Les notes d'étude
d'origine restent dans le dossier de documents du projet, hors dépôt.
