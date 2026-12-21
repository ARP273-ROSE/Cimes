# Cimes

Simulateur de domaines skiables : **un moteur commun, une station par paquet**.

*[English version](README.en.md)*

- **Cœur de calcul en Rust** : relief, câbles, lignes, maillages ; parallèle, sans `unsafe`.
- **Moteur 3D** (`moteur/`, Godot 4.6) : celui du simulateur de Tignes – Val d'Isère, repris en
  entier — relief haute définition, remontées détaillées, physique, sons, module C++ (`moteur_cpp/`).
- **Lanceur** (PyQt6) en français et en anglais : il vérifie chaque station avant de la lancer.
- **Stations** : fichiers `.cimes`, données seulement, signés.

État : socle 0.1.0, non publié. Voir `docs/` (audit, décisions, plan, sécurité, performances).

## Essayer depuis les sources

```sh
docker build -t cimes-rust -f outils/Dockerfile.rust outils   # chaîne Rust figée (ou rustup)
outils/construire_moteur.sh                                    # outil + liaison Godot
# module C++ du moteur : voir moteur_cpp/ (SCons, godot-cpp), bibliothèque à poser dans moteur/bin/
godot --headless --path moteur --import                        # une fois
pip install -r requirements.txt
python run.py                                                  # lanceur
```

Godot 4.6 doit être installé (`godot` dans le chemin).

## Contrôles

```sh
outils/cargo.sh test --workspace
outils/cargo.sh clippy --workspace --all-targets -- -D warnings
outils/cargo.sh deny check && outils/cargo.sh audit
python -m pytest tests
```

## Licence et données

Code sous licence MIT. Données des stations : © les contributeurs d'OpenStreetMap (ODbL 1.0) ;
IGN — RGE ALTI et LiDAR HD (Licence Ouverte Etalab 2.0). Polices Source Sans 3, Liberation Sans et Nunito (SIL OFL 1.1).
Pack haute définition, côté suisse : swissALTI3D, swissSURFACE3D Raster et SWISSIMAGE, source : Office fédéral de topographie swisstopo (« © swisstopo », données ouvertes OGD, conditions d'utilisation de geo.admin.ch).
Sifflements de marmotte (`moteur/sounds/marmotte_sifflement_*.wav`) : extraits de « Alpine marmot call », TanguyLoïs,
Wikimedia Commons, CC BY-SA 4.0 (découpés, filtrés, normalisés ; mêmes conditions).
Modèle 3D de dameuse : auteur cgjoe (2020), commande privée, utilisé avec autorisation.
Modèle 3D de cabine de télécabine (8 et 10 places) : HOSP Creative Design, licence achetée (modèle modifié, logo retiré ; fichier hors dépôt, utilisé s'il est présent).
Modèle 3D de siège de télésiège 4 places : licence achetée (modèle modifié ; auteur non indiqué dans le fichier ; hors dépôt, utilisé s'il est présent).
Maquettes 3D à imprimer de la cabine du téléphérique de l'Aiguille du Midi, de la télécabine « œuf » et du siège « goutte d'eau » : Idest Design, fichiers achetés (remis à l'échelle réelle, assemblés, siège adapté en 2 places ; hors dépôt, utilisés s'ils sont présents).
Modèles 3D de la cabine Omega V, de la cabine et du pylône de 3S (découpé en tête, module de treillis et ancrage) et des skis et chaussures : licences achetées (modèles modifiés, textures de marque non reprises ; auteurs non indiqués ; hors dépôt, utilisés s'ils sont présents).
Enregistrements sonores de la ligne du Gornergrat (roulement de la crémaillère à trois vitesses, arrêt ; `modeles_prives/sons/`) : commande privée, utilisés avec autorisation (hors dépôt, utilisés s'ils sont présents ; sinon sons synthétisés).
Sons de téléphérique va-et-vient (`moteur/sounds/remontees/tph_cabine.wav`, `tph_quai_marche.wav`, `tph_quai_effort.wav`) : extraits de la piste son de la vidéo « Meiringen-Reuti », chaîne Gondelbahn Monde (https://youtu.be/bahA1ftSevs), utilisés avec l'autorisation de l'auteur (découpés, filtrés, mis en boucle ; `outils/sons_tph_reels.py`).
