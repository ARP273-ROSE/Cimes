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

Code sous licence MIT. Données des stations : © les contributeurs d'OpenStreetMap (ODbL 1.0) ;
IGN — RGE ALTI et LiDAR HD (Licence Ouverte Etalab 2.0). Polices Source Sans 3, Liberation Sans et Nunito (SIL OFL 1.1).
Bâtiments et routes de décor hors de France : en Suisse, swissBUILDINGS3D 3.0, swissTLM3D, swissSURFACE3D Raster, swissALTI3D et
SWISSIMAGE (« © swisstopo », données ouvertes OGD) et Registre fédéral des bâtiments et des logements (Office fédéral de la statistique ;
étages, usage et époque, sans aucune adresse) ; en Vallée d'Aoste, contours et routes d'OpenStreetMap (ODbL) et hauteurs des modèles
régionaux de surface et de terrain ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.it), rééchantillonnés et réduits à une
hauteur de murs et de toit par bâtiment) : « Dati estratti dal Modello Digitale delle Superfici (DSM) della Regione Autonoma Valle
d'Aosta. » Au Piémont, contours, usages et hauteurs de la base BDTRE 2024 : « Regione Piemonte — BDTRE », sous la même
licence, données modifiées.

Arbres des versants suisses et italiens absents du pack haute définition (`outils/arbres_voisins.py`, fichier
`arbres_voisins.pnhd` du paquet de station) : en Suisse, sommets de swissSURFACE3D Raster moins swissALTI3D dans les bois de
swissTLM3D ; en Vallée d'Aoste, sommets du DSM 2005-2008 moins le terrain ; au Piémont, bois de la BDTRE, où la place et la
hauteur de chaque arbre sont ESTIMÉES. Mêmes sources et mêmes licences que ci-dessus.

Pack haute définition, côté suisse : swissALTI3D, swissSURFACE3D Raster et SWISSIMAGE, source : Office fédéral de topographie swisstopo (« © swisstopo », données ouvertes OGD, conditions d'utilisation de geo.admin.ch).
Itinéraires de haute montagne (carte et panneaux) : © les contributeurs d'OpenStreetMap (ODbL 1.0 ; voies et relations
`piste:type=skitour` et `freeride`, `route=ski`), glaciers compris ; en Suisse et sur ses bords, couche « Itinéraires à ski »
(`ch.swisstopo-karto.skitouren`, produite avec le Club alpin suisse), source : Office fédéral de topographie swisstopo
(« © swisstopo », [conditions d'utilisation](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) :
usage, diffusion, transformation et usage commercial permis, source obligatoire). Tracés simplifiés, raccordés et en
partie estimés pour le jeu : ne pas s'en servir en montagne.
Sifflements de marmotte (`moteur/sounds/marmotte_sifflement_*.wav`) : extraits de « Alpine marmot call », TanguyLoïs,
Wikimedia Commons, CC BY-SA 4.0 (découpés, filtrés, normalisés ; mêmes conditions).
