# Progression de Cimes

**REPRENDRE ICI (04/12/2026, soir)** : poussé sur le dépôt GitHub **privé** `ARP273-ROSE/Cimes` (branche `main`). Le moteur 3D de Tignes est repris en entier dans `moteur/` (commit d'origine dans
`moteur/ORIGINE`) et tourne dans Cimes, derrière la porte qui vérifie la station signée.
Prochaine étape : **sortir les données de Tignes du moteur vers le paquet `.cimes`**
(`docs/PLAN.md`, point 1) — tant que ce n'est pas fait, le moteur lit ses fichiers embarqués.
Attendu de l'utilisateur : sauvegarder la clé privée des paquets ; dire quand passer le dépôt en public.

Pour lancer ici : bibliothèques dans `moteur/bin/` (liaison Rust par `outils/construire_moteur.sh`,
module C++ copié du dépôt d'origine), `godot --headless --path moteur --import` une fois, pack
haute définition par `--pack-hd=dossier`. Le dépôt d'origine avance encore : reprendre par
`outils/reprendre_moteur.sh <dépôt> <commit>`.

| Indicateur | Valeur |
|---|---|
| Tests Rust | 56 verts (avec et sans parallélisme) ; clippy, fmt, deny, audit verts |
| Tests Python | 65 verts (porte du moteur comprise) |
| Stations | démonstration (12 lignes, versionnée) ; Tignes – Val d'Isère (67 lignes, locale) |
| Mesures | voir `docs/PERFORMANCES.md` |

- [x] Audit de l'existant, décisions (Rust, Godot gardé, lanceur PyQt6, paquet signé)
- [x] Cœur Rust, outil `cimes`, liaison Godot, scène 3D minimale
- [x] Lanceur bilingue, kit standard posé, logo
- [x] Contrôle continu écrit (`.github/workflows/controle.yml`) — premier passage au 04/12, voir l'onglet Actions
- [x] Faille RUSTSEC-2026-0620 corrigée le jour même
- [ ] Construction Windows / macOS / Linux + export Godot (artefact `cimes-binaires`)
- [ ] Essai web / iPad du module Rust
- [ ] Détail du relief selon la distance, chargement en fond
- [ ] Hauteurs de pylônes mesurées (123 sur 723 par défaut à Tignes, ESTIMÉ), tension par brin
- [x] Moteur 3D de Tignes repris en entier (rendu, relief HD, remontées, physique, sons, C++)
- [x] Audit du moteur repris (`docs/AUDIT_MOTEUR.md`) et architecture cible (`docs/ARCHITECTURE_APPAREILS.md`)
- [x] Brique Entraînement commune (`entrainement.rs`) et tension variable du câble, dans le cœur
- [ ] Brancher l'entraînement commun sur Funival et téléphériques (à la place de la cinématique)
- [ ] Données de Tignes sorties du moteur vers le paquet signé ; pack HD signé
- [ ] Textes du moteur en deux langues
- [ ] Deuxième station
- [ ] Manuel PDF fr/en ; `cargo fuzz` ; signature des binaires

Pour travailler ici : `outils/cargo.sh …` (image Docker `cimes-rust`, réglages de la machine dans
`outils/local.env`, non versionné) ; tests Python avec l'environnement du kit. Les notes d'étude
d'origine restent dans le dossier de documents du projet, hors dépôt.
