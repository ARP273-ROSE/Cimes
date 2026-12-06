# Progression de Cimes

**REPRENDRE ICI (05/12/2026)** : dépôt GitHub **public depuis le 05/12** (demande de l'utilisateur ; contrôlé avant : auteurs, historique, chemins, clés — rien de personnel) `ARP273-ROSE/Cimes` (branche `main`). Le moteur 3D de Tignes
(`moteur/`) n'est plus une copie : premier branchement sur le cœur Rust, l'élasticité du câble des
téléphériques passe par `CimesEntrainement`. Le Funival reste à câble rigide (essai élastique : 11 cm
de rebond à quai, contraire à l'observation à bord ; à rouvrir avec des rigidités mesurées).
Les données propres à Tignes sortent du moteur : `moteur/data/station/` (31 tables d'exceptions lues
contre un schéma, les 67 lignes, relief fin, décor, horizon, fiches, bruits du Funival) est porté par le
paquet signé (`cimes paquet joindre … --moteur moteur/data/station`) et remis au moteur par la porte.
Sans `--station`, le moteur lit ce même dossier (bancs).
**Avant tout commit qui touche le moteur : `outils/empreinte_moteur.py`**, sans puis avec
`--station=…/stations/tignes-val-disere.cimes` (2 min chacun, doit dire « identique »).
Relief principal et photos aériennes : aussi dans le paquet (`outils/empaqueter_station.py`). Pack HD : signé par
bordereau (`cimes pack signer DOSSIER DOSSIER/pack_hd.cimes --station …`), vérifié par la porte.
Emprise du relief et lieux nommés : dans les données de la station (tables RELIEF, LIEUX_NOMMES).
Relief lointain : idem (table RELIEF_LOINTAIN).
Aussi faits le 05/12 : messages du jeu à plusieurs filtrés à l'entrée, liste blanche des matières des fichiers
cuits, départ à ski sur le domaine (`--depart=domaine`, passé par le lanceur), course corrigée entre le fil du
relief et l'annonce des gares du funiculaire (quatre lignes du glacier ; référence d'empreinte renotée).
**Rien de tout cela n'a été vu à l'écran** (le NAS n'a pas de carte graphique).
Reste dans le moteur : sons,
plus aucune clé de ligne dans le code (test `tests/test_moteur_neutre.py`) : tunnel de piste, arrivée du
téléski lié et départ du téléphérique dans la gare du funiculaire sont des données ;
181 clés de sons, textes. La tension variable du câble était déjà faite à l'origine (audit corrigé).
Attendu de l'utilisateur : sauvegarder la clé privée des paquets.

Pour lancer ici : bibliothèques dans `moteur/bin/` (liaison Rust par `outils/construire_moteur.sh`,
module C++ copié du dépôt d'origine), `godot --headless --path moteur --import` une fois, pack
haute définition par `--pack-hd=dossier`. Le dépôt d'origine avance encore : ses changements se
reportent par `outils/reprendre_moteur.sh [--essai] <dépôt> <commit>` (différence appliquée, plus de copie en bloc).

| Indicateur | Valeur |
|---|---|
| Tests Rust | 62 verts (avec et sans parallélisme) ; clippy, fmt, deny, audit verts |
| Tests Python | 73 verts (porte du moteur comprise) |
| Stations | démonstration (12 lignes, versionnée) ; Tignes – Val d'Isère (67 lignes, locale) |
| Mesures | voir `docs/PERFORMANCES.md` |

- [x] Audit de l'existant, décisions (Rust, Godot gardé, lanceur PyQt6, paquet signé)
- [x] Cœur Rust, outil `cimes`, liaison Godot, scène 3D minimale
- [x] Lanceur bilingue, kit standard posé, logo
- [x] Contrôle continu écrit (`.github/workflows/controle.yml`) — premier passage au 04/12, voir l'onglet Actions
- [x] Faille RUSTSEC-2026-0620 corrigée le jour même
- [ ] Construction Windows / macOS / Linux : workflow `binaires.yml` ÉCRIT, **jamais lancé** (à la demande seulement, coût en minutes : décision de l'utilisateur). Export Godot : pas commencé
- [x] Contrôle continu rendu sobre le 05/12 : Linux seul à chaque poussée, Windows et macOS le lundi et à la demande (23 passages complets avaient tourné en deux jours, macOS compté ×10 sur dépôt privé)
- [x] Plantage de `run.py --check` à la sortie (1 sur 23 en contrôle continu, 2 sur 40 ici) : un fil de travail émettait vers la fenêtre en cours de destruction ; fils suivis et attendus à la fermeture, 0 sur 60 depuis
- [x] Station sans données 3D (la démonstration) : passe la porte, mais le jeu refuse de se lancer (code 4) et le lanceur l'explique ; avant, il partait en erreurs de script
- [x] **Le funiculaire n'est plus construit d'office** : seulement si la station le déclare (table FUNICULAIRE). Sans lui on arrive à ski (table DEPART_SKIEUR, sinon pied de la première remontée). Essayé avec `--sans-funiculaire` sur les données de Tignes : départ + 30 s de jeu, téléski de bout en bout, embarquement, 3S, Funival, carte « aller à » — tous verts, aucune erreur de script. Non vu à l'écran. Pas essayé : jeu à plusieurs, mode client, nuit, pannes
- [x] **Deuxième station jouable (05/12)** : pas d'outil à part — la porte déduit elle-même, d'un paquet fait pour le cœur seul, ce que le moteur 3D exige (relief, relief lointain = bord prolongé à plat, lignes, teinte du sol neige/roche selon la pente). Sur la démonstration : départ à ski, puis télésiège débrayable, télécabine, télésiège fixe et téléski pris de bout en bout (`moteur_cimes/banc_station.gd`, banc sans aucun nom de ligne). Non vu à l'écran. Limites : téléphérique, 3S, funiculaire, funitel ne sont pas dessinés sans réglages propres au lieu (laissés, comptés dans `lignes_laissees`) ; ni pistes, ni décor, ni photo aérienne ; un paquet à moitié décrit reste refusé (code 4)
- [x] **Fuites de Tignes dans le moteur, trouvées le 05/12 en préparant l'export** (j'avais écrit trop vite « plus rien de Tignes dans le code » : le test ne cherchait que les clés de lignes) : pistes OpenStreetMap (420), bâtiments (2 572) et descentes GPS (101) étaient des tableaux écrits dans trois scripts, et le masque des pistes était chargé du dossier du moteur — toute station les recevait. Sortis dans `moteur/data/station/` (`pistes.bin`, `bati.bin`, `fantomes.bin`), lus par le paquet ; test « aucun bloc de données dans le code ». Reste connu : le panorama de la salle des machines (modèle du funiculaire). (`fantomes.bin` = descentes GPS réelles, lissées, sans date : déjà publiques dans le dépôt d'origine)
- [ ] 🟡 Course restante : la géométrie du TSD Grattalu prend parfois un second état (2 passages de l'empreinte sur ~12 le 05/12, avec ou sans paquet). Même famille que la course du relief corrigée le matin (Grattalu en faisait partie) ; cause non trouvée
- [x] `banc_station.gd` sur Tignes : rejoué seul le 05/12, vert sur les 18 modèles (après le correctif du skieur resté embarqué). Funiculaire et téléphérique non couverts par ce banc (ils ont les leurs)
- [x] **Vu à l'écran pour la première fois (05/12, PC Windows, RTX 5070 Ti, par une autre session)** : comptes rendus, journaux et captures sur la branche `essai-windows` (`essais/`). Le moteur compilé d'ici tourne sous Windows, sans DLL manquante. Tignes : rendu cohérent (relief, village, remontées, skieurs), 59 images/s en moyenne sur une minute, pires images à 77 ms. Démonstration : 60 images/s. Corrigé après ces essais : sélecteur de scénario du funiculaire affiché par-dessus le départ à ski, encart de conduite, boutons du funiculaire sur une station qui n'en a pas, sol uniforme de la démonstration
- [x] **Sol invisible sur une station sans funiculaire (05/12)** : trois essais Windows décrivaient un « plan gris uniforme ». Cause : `main.gd` ne rendait le relief visible que si la cabine du funiculaire existait. Les bancs sans écran ne pouvaient pas le voir (les collisions, elles, étaient là). Outil ajouté pour ne plus dépendre d'un autre poste : `moteur_cimes/banc_capture.gd` (capture d'écran en rendu logiciel sous Xvfb, plusieurs minutes l'image). Aussi : limite d'enneigement lue dans la table `RELIEF` (`neige_bas`, `neige_haut`) au lieu de 1 750–1 950 m écrits dans le nuanceur
- [x] **Démonstration jouée à l'écran sous Windows (05/12, essai n° 4, `essais/windows-2026-12-05d/` sur la branche `essai-windows`)** : relief visible (neige vallonnée, horizon, ombres portées), gare posée sur le sol, dépose par la carte puis embarquement à pied sur le télésiège Démo 1, montée normale (câble, pylônes, sièges cohérents). 60 images/s, pire centième d'image 25 ms, 1 021 appels de dessin
- [ ] 🟡 Relevé à cet essai, non traité : on entre dans la gare par le côté, entre les piliers, sans passer les portillons ; la caméra traverse une fois la maçonnerie de la gare ; vers 15 s de montée la caméra rase la neige (bosse sous la ligne d'une station déduite ?) ; vitesse restée à 9 km/h une trentaine de secondes après la sortie de gare avant 18 km/h. Sans gravité : « l'aide qui cache la carte » est l'infobulle du bouton CARTE ; les 4 `vertex_array.is_empty()` viennent d'une vérification de surface vide dans le code repris (`mesh_merge.valider_indexe`)
- [x] **Banc de station vert sur Tignes (05/12)** : les 18 modèles de remontée que la station porte sont pris, emportés et déposés en haut par `banc_station.gd` (3S, 3 télécabines, 3 téléskis, 11 télésièges ; funiculaire et téléphérique hors de ce banc). Il a fait trouver un défaut du jeu repris : resté immobile dans une cabine arrivée puis déposé ailleurs par la carte, le skieur restait « embarqué » sans être à bord, et plus rien ne le prenait (`remontees_domaine.gd`, `_lacher_reste_cabine`). Le banc sait ne jouer que certains modèles (`--modeles=`) et dit l'état de la ligne et du skieur à chaque échec. Durée : environ une heure, à lancer seul
- [x] **Funiculaire hors de `main.gd`, première tranche (05/12)** : `moteur/scripts/funiculaire.gd` reçoit son état (17 variables) et 32 fonctions, 635 lignes sorties sans changer un calcul ni l'arbre de scène ; `main.gd` garde un renvoi par nom. Empreinte identique, relevé de la salle des machines identique, bancs du funiculaire sans échec, trajet complet rejoué. Suite : les fonctions où funiculaire et skieur se mêlent (détail dans `docs/ARCHITECTURE_APPAREILS.md` §6)
- [x] **Funiculaire hors de `main.gd`, deuxième tranche (05/12)** : 49 fonctions et 19 variables en tout dans `funiculaire.gd` (1 144 lignes) ; `main.gd` est passé de 4 232 à 3 355 lignes. Mêmes contrôles, mêmes résultats
- [x] **Funiculaire hors de `main.gd`, tranches 3 à 5 (05/12)** : boucle principale, entrées clavier et souris, et le skieur face au funiculaire (collisions des gares, poste, départ en gare, carte, quais, écoute) découpés puis sortis. `main.gd` : 3 096 lignes au lieu de 4 232 ; `funiculaire.gd` : 1 544. Ce qui reste et pourquoi : `docs/ARCHITECTURE_APPAREILS.md` §6
- [x] Bancs du jeu repris crus en échec sans écran : faux, il manquait `--fixed-fps 60` (voir plus bas)
- [x] **À-coup d'une image par seconde supprimé (05/12)** : relevé sur PC à Tignes (pire centième d'image à 77 ms), reproduit sans écran. Cause : le placement du bandeau heure / météo parcourait trois fois tout l'arbre de la scène chaque seconde pour y chercher des boutons. La recherche ne descend plus dans les objets 3D : mêmes 73 boutons et panneaux trouvés, en 0,14 ms au lieu de 55. Mesuré sans écran sur 10 s à Tignes (`moteur_cimes/banc_fluidite.gd`) : pire image 79 → 9,5 ms, pire centième 72 → 8 ms, moyenne 7,9 → 5,0 ms. À confirmer à l'écran sur le PC
- [x] **À-coup confirmé parti à l'écran (05/12, PC, essai n° 5)** : Tignes, pire centième d'image 76,9 → 19,4 ms, fil principal 65,9 → 5,9 ms (max 72,5 → 7,6), plus aucune ligne « [Pic] » ; bandeau intact. Mesure de nuit, skieur immobile
- [x] **Skieurs des pistes hors du champ de vision non posés (05/12)** : ils avancent toujours, mais ne sont calculés (jambes, skis) que dans le champ élargi de 15°, et toujours à moins de 40 m. **Vu à l'écran (PC, essai n° 6)** : aucune apparition brusque en tournant la vue, lentement ou vite ; `skieurs_pistes` 3,71 → 2,81 ms par image, 226 appels de dessin de moins. Étendu ensuite aux files des gares et aux piétons : sans écran, à Tignes à 11 h, 2,7 → 1,4 ms par image (cette extension reste à voir à l'écran). `--skieurs-tous` : ancien comportement ; sans écran tout reste posé (bancs), `--skieurs-champ` force le tri
- [x] **Essai n° 7 à l'écran (05/12, PC)** : tri étendu aux gares confirmé — `skieurs_pistes` 1,86 ms par image (2,81 à l'essai 6, 3,71 sans tri), fil principal moy 4,89 / p99 6,84 / max 8,0 ms, file du TSD6 du Bollin entière en tournant la vue ; bandeau immobile et lisible de jour. Quai de télécabine / téléphérique non vu
- [x] **Essai n° 8 à l'écran (05/12, PC)** : journal de chargement sans aucune ligne ERROR ; clic sur les deux gares du funiculaire : le skieur y arrive, au sol ; « SE HISSER » ne clignote plus
- [x] **Retours de l'essai n° 8 corrigés (05/12), à voir à l'écran** : dépose à la gare amont entre deux tables et non contre le banc (`GareAmont.point_terrasse`, vérifié sans écran : corps libre, 8 directions dégagées) ; « SE HISSER » n'apparaît que si l'on monterait vraiment (plus face à un vitrage), et il est le dernier de la colonne, donc ne déplace plus aucun bouton sous le doigt
- [x] **Suite complète des 105 bancs du moteur, jouée d'un bloc (nuit du 05 au 06/12, 4 h 30)** : 101 verts, 1 396 cas, aucun échec, aucune erreur de script — après la sortie du funiculaire de `main.gd`, le tri des figurants et les correctifs du jour. Les 4 autres ne peuvent pas tourner ici : `bench_nuanceurs_3d` (il faut un écran) et les 3 bancs du mode réseau (leur relais `reseau/relais/relais.py` n'a pas été repris dans ce dépôt). Outil : `outils/suite_bancs.sh` (reprenable). À rejouer avant toute publication ; je n'en rejouais qu'une poignée, d'où la régression de la carte attrapée par la session d'origine
- [x] **Mode réseau repris dans Cimes (06/12, décision de l'utilisateur)** : relais (`reseau/relais/` : `relais.py`, `salons.py`, `Dockerfile`) et ses 21 tests (`tests/test_reseau_relais.py`) repris de l'origine sans changement. Les 4 bancs réseau passent : positions à ski (médiane 0,10 m, max 0,18 m entre deux joueurs), commandes et entrée par la liste des salons, corde chacun son tour, rame rangée. La suite complète est donc à 104 sur 105 (reste le banc des nuanceurs, qui demande un écran)
- [ ] Mode réseau : l'adresse du relais public est en dur dans `moteur/scripts/reseau_client.gd` (`RELAIS_PUBLIC`) ; à sortir vers les réglages ou les données, comme les autres adresses de serveurs (voir `docs/AUDIT_MOTEUR.md`)
- [x] **Essai n° 11 à l'écran (05/12, PC)** : caméra — 5 essais sur 5 sans plongée à la verticale ; rotation immédiate à 40 px comme à 300 px, aux deux boutons ; molette et carte inchangées
- [ ] 🟡 **Entrées figées une fois (essai n° 11)** : fenêtre débordant de l'écran en session à distance, clics tombés hors écran, 22 allers-retours premier plan / arrière-plan ; ensuite CARTE vert sans carte, joystick tactile affiché, plus de réaction aux clics ni au clavier. Parade posée sans pouvoir reproduire : les doigts « posés » sont oubliés quand la fenêtre perd ou reprend le premier plan (`commandes_skieur.gd`). Cause exacte non établie
- [x] **Essai n° 10 à l'écran (05/12, PC)** : hall de la gare aval propre (plancher visible, plus de neige) ; aucun trou autour des gares du funiculaire, du téléphérique de la Grande Motte ni du Bollin ; journal sans erreur. La caméra basculait encore (le saut du curseur arrive après les 0,4 s) → le premier déplacement de chaque glisser est maintenant ignoré, à revoir à l'écran. Noté : la dépose par la carte au Bollin est très près de la trajectoire des sièges
- [x] **Caméra qui bascule à la verticale au premier glisser (essais 6, 8, 9)** : reproduit par le PC seulement quand la fenêtre revient au premier plan juste avant le glisser (le premier déplacement porte tout le chemin fait ailleurs). Corrigé : pendant 0,4 s après le retour de la fenêtre, les glissers ne tournent pas la vue. À voir à l'écran
- [x] **Hall de la gare aval du funiculaire : relief enneigé au-dessus du plancher (essai n° 9, PC)** — cause : la grille fine du relief (rendu complet seulement) n'était jamais percée à l'emplacement des gares, et depuis l'attente des gares avant le déblai (correctif de l'empreinte du 05/12) le relief n'est plus creusé près de celles du funiculaire. Trouvé et corrigé par la session d'origine dans son conteneur Vulkan (grille fine percée sous les pièces des gares), repris ici : empreinte identique, bancs relief et relief fin verts. **À voir à l'écran**
- [ ] 🟡 Carte (essai n° 9) : là où deux remontées se chevauchent à 500 m, le clic prend parfois la voisine (Lanches → Bollin, Tichot → Tufs) ; le dézoom s'arrête au domaine
- [x] **Les 4 erreurs `vertex_array.is_empty()` du chargement de Tignes : parties (05/12)** — le test de surface vide (`MeshMerge.valider_indexe`) faisait lui-même l'erreur ; il se lit maintenant au nombre de surfaces après la pose. Empreinte identique (69 240 maillages), relevé de la salle des machines identique, journal de démarrage sans aucune ligne ERROR
- [x] **Deux défauts de l'essai n° 7 corrigés (05/12)** : sur la carte, cliquer une gare du funiculaire y dépose le skieur à pied (`main.aller_a_gare_funiculaire`, vérifié sans écran aux deux gares : au sol, au point prévu) au lieu de l'envoyer à la remontée voisine ; le bouton « SE HISSER » n'apparaît que si l'obstacle est là à deux relevés de suite (0,5 s). À voir à l'écran
- [ ] **À pied dans une gare, le skieur traverse les sièges en circulation** (essai n° 7) : les sièges n'ont aucune collision pour le piéton. À concevoir avec un écran (siège qui pousse, ou appareil qui s'arrête) — pas fait à l'aveugle
- [x] **Bandeau heure/météo (05/12, retours de l'essai n° 6)** : il ne descend plus quand une infobulle s'affiche ; contour épaissi pour le lire de jour sur la neige. À voir à l'écran
- [x] **Où part le temps du fil principal à Tignes, mesuré sans écran le 05/12 (11 h, à l'arrivée à ski)** : skieurs des pistes 3,1 ms par image (boucle des figurants 1,9, files des gares 1,0), animation des remontées 1,0 à 1,2 (52 lignes appelées, 5 animées de près : noyau C++ 0,47, galets 0,21, pneus 0,10, passagers 0,09 — pas de point chaud unique), `main` 0,5. Sur le PC d'essai le fil principal tient en 3,5 ms pour 16,7 ms d'image à 60 Hz : c'est l'écran qui cadence, plus le script. Le prochain gain utile est pour les machines modestes (files des gares, même tri par le champ de vision)
- [x] **Bancs quai, secours, skieur, conduite : verts (05/12)** — ils n'échouaient que parce que je les lançais sans `--fixed-fps 60` (pas de calcul au rythme réel de la machine). Avec l'option : 3/3, 5/5, 16/16, 8/8, après la sortie du funiculaire de `main.gd`. Règle notée dans `docs/ARCHITECTURE_APPAREILS.md`
- [x] **Écart d'empreinte de Grattalu (05/12)** : les pièces élémentaires du kit (cylindres, boîtes, coussins) étaient mises en cache sous une clé arrondie mais gardaient les dimensions exactes du premier demandeur ; selon l'ordre de construction, le rail du lanceur de Grattalu sortait sous deux formes. Les pièces ont maintenant les dimensions de leur clé ; référence d'empreinte reprise. Dix passages sans écart (il en apparaissait environ un sur dix : à surveiller encore)
- [x] `bench_conduite_3d.gd`, cas `pied_diagonale` : stable avec `--fixed-fps 60`
- [ ] 🟡 Relevé à l'écran, non traité : neige striée « en flou radial » sur les deux stations ; pas d'ombre portée visible ; l'aide de la carte cache sa moitié basse ; la dépose par la carte laisse dos à la gare ; embarquement en télécabine non obtenu à la main sur la démonstration (le banc sans écran, lui, embarque) ; 4 erreurs `vertex_array.is_empty()` au démarrage de Tignes (construction des rames du funiculaire) ; « ObjectDB instances leaked » à la fermeture
- [x] **Export du moteur (05/12)** : `outils/exporter_moteur.sh linux|windows` → `moteur_exporte/` ; exécutable sans aucune donnée de station (refuse de démarrer sans `--station`, code 3). Linux essayé ici : démonstration et Tignes jusqu'à l'entrée à ski, sans erreur de script. Windows compilé d'ici par compilation croisée (image `cimes-windows`, MinGW) : **jamais lancé sous Windows**. Piège : la bibliothèque C++ d'essai chargée par un moteur exporté corrompt la mémoire — il faut celle de publication
- [x] Deux jeux lancés en même temps s'effaçaient les fichiers de station déposés (`OS.is_process_running` ne connaît que ses propres enfants) : témoin `vivant` rafraîchi chaque minute, dossier tenu pour abandonné après un jour
- [ ] 🟡 Vu une fois, machine chargée par un second jeu : embarquement en télécabine de la démonstration raté en 60 s (réussi deux fois seul, à l'identique). Le banc se replace une fois ; cause non cherchée
- [ ] Essai web / iPad du module Rust
- [ ] Détail du relief selon la distance, chargement en fond
- [ ] Hauteurs de pylônes mesurées (123 sur 723 par défaut à Tignes, ESTIMÉ), tension par brin
- [x] Moteur 3D de Tignes repris en entier (rendu, relief HD, remontées, physique, sons, C++)
- [x] Audit du moteur repris (`docs/AUDIT_MOTEUR.md`) et architecture cible (`docs/ARCHITECTURE_APPAREILS.md`)
- [x] Brique Entraînement commune (`entrainement.rs`) et tension variable du câble, dans le cœur
- [x] Entraînement commun branché sur les téléphériques (banc `cimes/banc_entrainement.gd`) ; Funival essayé, gardé rigide
- [ ] Perce-Neige et loi de marche dans la brique commune ; rigidités mesurées du Funival
- [x] Exceptions de station (31 tables) sorties du code, validées par schéma, portées par le paquet signé
- [x] Lignes, relief fin, décor, horizon, fiches de Tignes portés par le paquet signé
- [x] Relief principal et photos aériennes dans le paquet ; pack HD signé par bordereau
- [x] Emprise du relief et lieux nommés dans les données de station
- [x] Sol de quatre lignes du glacier dépendant de la vitesse de la machine : corrigé (`docs/AUDIT_MOTEUR.md` §2), à voir à l'écran
- [x] `tsd6_fresse` instable dans l'empreinte : état d'affichage de six rails, pas la géométrie (audit §2)
- [x] Relief lointain dans les données de station
- [x] Empreinte : passages différents sur les télésièges expliqués (qualité automatique), outil corrigé
- [x] Tunnel de piste et arrivée du téléski lié décrits par la station (banc du tunnel vert)
- [x] Plus aucune clé de ligne de Tignes dans le code du moteur (test)
- [x] Repris de l'origine le 05/12 (`moteur/ORIGINE` à jour, branche `nas-funival`) : tunnel de piste refait là-bas sur les mêmes bouches (têtes aux bouches, sol presque plat à 2 936 m calé sur le sol affiché) — sa version remplace ma retouche, avec les positions lues dans la station ; roues de renvoi du téléphérique de la Grande Motte à la même hauteur
- [x] Tunnel de piste recalé sur les deux bouches relevées par l'utilisateur le 05/12 (ouest à 1,2 m, est à 4,8 m de l'ancien tracé ; 61 m au lieu de 63). Altitudes du relevé (2 929,6 et 2 946,4 m) NON reprises : le jeu garde son relief (2 936,0 et 2 940,6 m) — écart à trancher à l'écran
- [ ] Sons : rangés par type d'appareil, ils restent au moteur ; seuls les modèles de bâtiments propres à Tignes (gares du Fornet, de la Grande Motte, du funiculaire) restent à sortir
- [ ] Textes du moteur en deux langues
- [ ] Deuxième station
- [ ] Manuel PDF fr/en ; `cargo fuzz` ; signature des binaires

Pour travailler ici : `outils/cargo.sh …` (image Docker `cimes-rust`, réglages de la machine dans
`outils/local.env`, non versionné) ; tests Python avec l'environnement du kit. Les notes d'étude
d'origine restent dans le dossier de documents du projet, hors dépôt.
