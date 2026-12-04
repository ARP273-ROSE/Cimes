# Décisions et raisons

## 1. Langage du cœur : Rust

Le cœur fait trois choses dangereuses ou lourdes : lire des fichiers venus d'internet, calculer
sur des millions de points, et le faire sur tous les cœurs à la fois.

| Critère | Rust | C++ | GDScript | C# |
|---|---|---|---|---|
| Lecture hors bornes, usage après libération | impossibles sans `unsafe` | à la charge du développeur | impossibles | impossibles |
| Course entre fils | refusée à la compilation | à la charge du développeur | un seul fil utile | possible |
| Vitesse | native | native | 20 à 100 fois plus lent en calcul | proche du natif, ramasse-miettes |
| Windows, macOS, Linux, web | oui (web : expérimental avec Godot) | oui | oui | pas de web avec Godot 4 |
| Audit des dépendances | `cargo audit`, `cargo deny` | pas d'outil commun | sans objet | NuGet |

Rust 1.100.1, édition 2024, version figée dans `rust-toolchain.toml`.

## 2. Moteur graphique : Godot 4.6, gardé

- Tout l'acquis de Tignes (rendu, nuanceurs, version iPad) est en Godot ; l'audit du 16/11 avait
  déjà conclu qu'un changement de moteur n'apportait **aucun gain mesuré**.
- Bevy (tout en Rust) est séduisant mais change d'interface de programmation à chaque version,
  n'a pas d'éditeur stable et obligerait à réécrire le rendu : risque sans bénéfice.
- Unreal et Unity : licences, poids, pas d'iPad en page web.
- Le cœur **ne dépend pas de Godot**. La liaison (`crates/cimes-godot`, godot-rust 0.5) est une
  couche mince : changer de moteur un jour = réécrire cette couche, pas le cœur.

## 3. Interface : deux étages

- **Lanceur** PyQt6, au standard du kit : choix de la station, vérification, mises à jour,
  rapports. Léger, identique sur les trois systèmes, style figé.
- **Dans la 3D** : interface Godot, textes par table fr/en.

## 4. Station = paquet de données signé

Un fichier `.cimes` : manifeste, entrées (relief, lignes), empreinte SHA-256 de chacune, signature
Ed25519 de l'ensemble. Aucun code. Le cœur refuse tout ce qui n'est pas signé par une clé de
`cles_paquets.json` ; le mode développement accepte le non-signé, jamais le mal signé.

## 5. S'adapter à la machine

`cimes hote` relève fils, mémoire et jeux d'instructions ; il en déduit le nombre de fils de
calcul (un fil laissé à l'affichage) et une classe 0/1/2 qui fixe le détail du relief.

**Mesuré, pas supposé** : le multicœur rapporte ×3 à ×9 ; l'AVX2 ne rapporte rien (×1,0) et
faisait perdre sur la fusion de maillages, d'où son retrait. Voir `PERFORMANCES.md`.

## 6. Licence : MIT

Comme le simulateur d'origine. Les données gardent leurs licences propres (OSM : ODbL ;
IGN : Licence Ouverte Etalab 2.0), rappelées dans chaque paquet.

## Sources consultées (décembre 2026)

- godot-rust (gdext) : https://github.com/godot-rust/gdext — 0.5 compatible Godot 4.6, web expérimental.
- Bevy : https://bevyengine.org/news/ — rythme des versions et ruptures d'interface.
- Avis de sécurité Rust : https://rustsec.org
