# Sécurité

## Ce qu'on protège, contre quoi

| Menace | Parade |
|---|---|
| Paquet de station piégé ou abîmé (téléchargé) | signature Ed25519 + SHA-256 par entrée ; refus avant tout décodage |
| Fichier conçu pour faire planter ou saturer la mémoire | tailles bornées **avant** allocation, lecteurs bornés, aucune panique |
| Code caché dans un contenu | un paquet ne contient que des données ; pas de `.pck` téléchargé |
| Mise à jour falsifiée | kit : archive signée, clé distincte de celle des paquets |
| Dépendance vulnérable | `cargo audit` + `cargo deny` à chaque poussée et chaque lundi |
| Fuite de données personnelles | test de confidentialité du kit ; rapports sans nom de machine |

## Failles habituelles, langage par langage

**Rust**
- `unsafe` : interdit (`deny`) partout, sauf un module isolé (choix du jeu d'instructions).
- Paniques (`unwrap`, `expect`, index hors bornes) : interdites par clippy ; dans les lecteurs
  de fichiers, l'indexation directe est interdite aussi.
- Débordement d'entier : contrôlé **même en version finale** (`overflow-checks = true`).
- Chaîne d'approvisionnement : `Cargo.lock` versionné, `--locked`, licences et sources filtrées.

**Python (lanceur)**
- Jamais de `shell=True`, jamais d'`eval`/`pickle` ; l'outil est appelé par liste d'arguments,
  avec délai, et un nom de fichier ne peut pas devenir une option (testé avec un fichier `--dev`).
- Le nom du fichier installé vient de l'identifiant **validé par le cœur**, pas du nom reçu :
  pas d'écriture hors du dossier des stations.
- Vérification **avant** copie ; copie en fichier provisoire puis renommage.

**GDScript (moteur)**
- Aucun chargement de script ou de ressource depuis un paquet ; seules des données typées
  passent la liaison.
- Les erreurs du cœur reviennent par code stable, traduit ; pas de message brut affiché.

## Preuves (tests)

- Chaque octet d'un paquet signé, modifié un par un → refus (test Rust).
- Manifeste hostile, fichier tronqué ou rallongé, bruit → refus sans panique.
- Signé par une autre clé → refusé, même en mode développement.
- Le moteur 3D lui-même refuse un paquet falsifié (tests Godot sans écran).
- Aucune clé privée dans le dépôt (test).

## Journal des failles traitées

| Date | Faille | Action |
|---|---|---|
| 04/12/2026 | RUSTSEC-2026-0620, `curve25519-dalek` 4.1.3 (erreur de calcul, chemin AVX-512 — la machine de mesure a l'AVX-512) | passage à `ed25519-dalek` 3.0 / `curve25519-dalek` 5.1 ; paquets existants revérifiés |

## Ce que le moteur 3D reçoit de la station (05/12/2026)

- Le moteur ne lit plus ses données de lieu dans son dossier dès qu'une station est ouverte : la
  porte les tire du paquet vérifié (entrées `moteur/`), garde les petites en mémoire et dépose
  les autres dans un dossier propre au lancement, réécrit à chaque fois depuis le paquet.
- Les exceptions de station (31 tables) passent un schéma strict : type, longueur et clés de
  chaque valeur ; une table mal formée fait refuser la station (`donnees_moteur`).
- Les lignes sont décodées sans création d'objet, puis contrôlées champ par champ.
- Le pack haute définition (trop gros pour un paquet) n'est admis que si un bordereau signé de
  la même clé, au nom de la même station, reconnaît la taille et l'empreinte de chaque fichier.
- Une station qui ne porte rien pour le moteur 3D est dessinée d'après le cœur : relief, lignes et
  teinte du sol sont déduits de ce que le cœur a déjà vérifié et borné (grille de hauteurs
  plafonnée à la taille du plus gros relief admis). Un paquet à moitié décrit n'est pas complété :
  il est refusé (code 4).
- Deux jeux ouverts en même temps ont chacun leur dossier de dépôt ; un dossier n'est nettoyé que
  si son témoin n'a pas été rafraîchi depuis un jour.
- Limite connue : entre le dépôt d'un fichier et sa lecture, un programme tournant sous le même
  compte pourrait le modifier ; ce compte peut déjà tout sur l'installation.

## Page web

Un navigateur ne charge pas la liaison native qui vérifie la signature d'une station. La vérification se fait donc
**avant**, au moment de fabriquer la page (`outils/exporter_web.sh`) : la station est ouverte par la porte ordinaire,
signature comprise, puis ses fichiers sont rangés dans un seul fichier avec l'empreinte SHA-256 de chacun. Dans le
navigateur, la porte recontrôle chaque empreinte, les tailles et le format avant de remettre quoi que ce soit au moteur.

Ce que cela garantit : la page ne porte qu'une station authentique au moment de sa fabrication, et un fichier abîmé en
route est refusé. Ce que cela ne garantit pas : celui qui sert la page peut y mettre ce qu'il veut, comme pour toute
page web ; la confiance repose alors sur l'adresse d'où elle vient. Une page ne lit aucune autre station que la sienne.
Sur un ordinateur, ce chemin n'existe que pour les essais depuis les sources ; un jeu exporté n'ouvre qu'un paquet signé.

## Serveurs joints par le jeu

- Aucune adresse de serveur n'est écrite dans le moteur, sauf le service public de météo (sans compte ni clé).
  Le relais du jeu à plusieurs et le point de collecte des relevés de fluidité viennent d'un fichier
  `serveurs.cfg` posé à côté de l'exécutable par celui qui distribue le jeu (ou `--serveurs=CHEMIN`) :
  section `[serveurs]`, clés `relais` et `collecte`.
- Seules les liaisons chiffrées sont admises (`wss://`, `https://`), sans identifiants dans l'adresse ;
  exception : la machine elle-même (bancs). Adresse refusée ou fichier absent : la fonction est coupée —
  pas de relais proposé, les relevés restent sur la machine.
- Contrôlé par `tests/test_serveurs.py` (aucun nom d'hôte dans `moteur/scripts/`, tri des adresses).
- Le relais (`reseau/relais/`) valide chaque message contre un schéma strict et borne tailles et débits ;
  son image tourne sans droits ni volume.

## Clés

- Clé publique des paquets : `cles_paquets.json`. Clé privée : hors dépôt, droits 0600, à
  sauvegarder hors de la machine ; perdue, il faut publier une nouvelle clé publique.

## Reste à faire

Tests à données aléatoires **guidées par la couverture** (`cargo fuzz`) sur les lecteurs — en attendant, chaque
lecteur (paquet, lignes, relief, descripteur) reçoit 200 000 entrées abîmées au hasard à chaque `cargo test`, sans le
contrôle d'empreinte qui les arrête d'ordinaire : erreur ou donnée valide, jamais de panique ; rotation de clé ;
signature des binaires Windows et macOS.
