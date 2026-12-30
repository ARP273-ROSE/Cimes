# Cimes

*[English version](README.en.md)*

Simulateur de domaines skiables. On skie sur le vrai relief, on prend les remontées, on conduit la dameuse, de jour
comme de nuit, seul ou à plusieurs.

![Descente à ski](docs/captures/ski.jpg)

## Jouer

- **Windows** : téléchargez `Cimes-Setup.exe` sur la [page des versions](https://github.com/ARP273-ROSE/Cimes/releases/latest).
- **Linux** (x86_64) : l'archive `Cimes-…-linux-x86_64.tar.gz`, sur la même page.
- **Navigateur**, ordinateur ou tablette, sans rien installer : <https://cimes.giff.re> (image plus simple).

Dernière version : voir [Releases](https://github.com/ARP273-ROSE/Cimes/releases). Nouveautés : [journal](JOURNAL.md).

**[Manuel du joueur](docs/MANUEL.md)** : installation, commandes, remontées, dameuse, jeu à plusieurs, problèmes
fréquents.

## Onze stations

Tignes – Val d'Isère · Les 3 Vallées · Les Portes du Soleil · Vallée de Chamonix · Zermatt – Cervinia ·
Praz de Lys – Sommand · Les Arcs – La Plagne · Oisans (La Grave, Les Deux Alpes, Alpe d'Huez) ·
Wengen – Grindelwald – Jungfraujoch · Le Lioran · Sancy

Remontées et pistes sont à leur place réelle, d'après OpenStreetMap. Ce qui manque dans les données (certains pylônes,
sièges ou vitesses) est estimé. Un décor haute définition, facultatif, se télécharge depuis le lanceur.

![Le lanceur, stations rangées par pays et massif](docs/captures/lanceur.jpg)

| | |
|---|---|
| ![Télésiège à grand arceau](docs/captures/telesiege.jpg) | ![Télécabine, la nuit](docs/captures/cabine_nuit.jpg) |
| ![Dameuse, la nuit](docs/captures/dameuse.jpg) | ![Funiculaire souterrain](docs/captures/funiculaire.jpg) |

## Pour les développeurs

Un moteur commun, une station par paquet :

- **Cœur de calcul en Rust** (`crates/`) : relief, câbles, lignes, maillages, lecture et vérification des paquets.
- **Moteur 3D** (`moteur/`, Godot 4.6) : relief, remontées, physique, sons, et un module C++ (`moteur_cpp/`).
- **Lanceur** (`cimes_lanceur/`, PyQt6), en français et en anglais : il vérifie chaque station avant de la lancer.
- **Stations** : fichiers `.cimes`, données seulement, signés.
- **Jeu à plusieurs** : relais dans `reseau/relais/`.

Dans `docs/` : [décisions](docs/DECISIONS.md), [ajouter une station](docs/NOUVELLE_STATION.md),
[performances mesurées](docs/PERFORMANCES.md), [sécurité](docs/SECURITE.md).

### Essayer depuis les sources

```sh
docker build -t cimes-rust -f outils/Dockerfile.rust outils   # chaîne Rust figée (ou rustup)
outils/construire_moteur.sh                                    # outil + liaison Godot
# module C++ du moteur : voir moteur_cpp/ (SCons, godot-cpp), bibliothèque à poser dans moteur/bin/
godot --headless --path moteur --import                        # une fois
pip install -r requirements.txt
python run.py                                                  # lanceur
```

Godot 4.6 doit être installé (`godot` dans le chemin).

### Contrôles

```sh
outils/cargo.sh test --workspace
outils/cargo.sh clippy --workspace --all-targets -- -D warnings
outils/cargo.sh deny check && outils/cargo.sh audit
python -m pytest tests
```

## Licence et données

Code sous licence MIT. Cartes, relief et bâtiments : © les contributeurs d'OpenStreetMap (ODbL), IGN (Licence Ouverte
Etalab 2.0), © swisstopo, Office fédéral de la statistique, Regione Autonoma Valle d'Aosta et Regione Piemonte (CC BY 4.0),
données modifiées. Merci au site remontees-mecaniques.net et aux chaînes Gondelbahn Monde, lorirocks777 et AKSense - Zurich.

Détail des sources, sons, polices et licences : [docs/CREDITS.md](docs/CREDITS.md).
