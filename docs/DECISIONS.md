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

## 2 bis. Le moteur 3D de Tignes est repris en entier (04/12/2026, soir)

La scène de preuve du socle (relief nu, câbles en tubes) n'a jamais été le rendu visé. Le rendu,
le relief haute définition, les remontées, la physique et les sons de Cimes **sont ceux du
simulateur de Tignes – Val d'Isère**, repris tels quels dans `moteur/` (131 scripts, 91 000
lignes) avec son module C++ dans `moteur_cpp/` (8 500 lignes). Refaire ce travail en repartant
de zéro aurait donné moins bien, plus tard.

- Jusqu'au 04/12 `moteur/` était une copie stricte. **Depuis le 05/12 il est modifié** (premier
  branchement sur le cœur : l'entraînement élastique des téléphériques) : c'est
  le début du retournement décrit dans `ARCHITECTURE_APPAREILS.md`.
- `outils/reprendre_moteur.sh` n'écrase donc plus rien : il applique à `moteur/` la différence
  du dépôt d'origine depuis le commit noté dans `moteur/ORIGINE` (`--essai` pour savoir si elle
  passe). Plus le retournement avance, plus ces reports demanderont de reprise à la main.
- Ce qui est entièrement neuf vit dans `moteur_cimes/` et se pose par-dessus.
- La scène de preuve reste dans `banc_coeur/` : elle sert de banc d'essai à la liaison Rust.

## 2 ter. Et le C++ ? Le meilleur outil par fonction

| Fonction | Outil | Pourquoi |
|---|---|---|
| Lire un fichier venu d'ailleurs (paquets, signatures) | **Rust** | une donnée piégée ne peut pas corrompre la mémoire |
| Calcul nouveau, parallèle (relief, pose, fusion) | **Rust** | même vitesse que le C++, courses entre fils refusées à la compilation |
| Noyau existant des remontées, du relief HD, des maillages | **C++, gardé** | 8 500 lignes déjà réglées et contrôlées par empreintes ; les réécrire = risque sans gain |
| Rendu (neige, câbles, façades, nuit) | **nuanceurs GPU** de Godot | c'est le GPU qui travaille, aucun langage hôte n'y change rien |
| Mise en scène, règles du jeu, interface 3D | **GDScript** | itération immédiate, pas dans les boucles lourdes |
| Lanceur, installeur, mises à jour | **Python / PyQt6** | kit standard |

Règle : on n'écrit plus de C++ **nouveau**. Une fonction du module C++ ne passe en Rust que le
jour où elle doit changer ou lire une donnée non sûre — avec la même empreinte de sortie.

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
