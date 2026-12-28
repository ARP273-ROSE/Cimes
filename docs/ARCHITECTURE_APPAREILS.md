# Architecture cible : tous les appareils au même niveau

But : une seule technique de remontée, réaliste et réglée une fois, que chaque station
réutilise par ses données. Le funiculaire n'est plus le centre du jeu : c'est un appareil.

## 1. Un appareil = six briques communes

| Brique | Rôle | Où | Vient de |
|---|---|---|---|
| **Tracé** | profil, appuis (pylônes, sabots, voie, tunnel), gares | cœur Rust | `ligne.rs` + profils de Tignes |
| **Câble** | chaînette par portée, tension **variable** le long de la ligne, charges ponctuelles | cœur Rust | `cable.rs` ; le moteur repris le fait déjà en GDScript et C++, à réunir |
| **Entraînement** | modèle de **forces** : gravité, moteur, freins, câble élastique k = EA/L, rebond | cœur Rust (`entrainement.rs`) | généralise la physique du Perce-Neige à **tous** les appareils |
| **Véhicules** | attache (pince fixe, débrayable, chariot, rame), pendule, charge | cœur Rust + modèles 3D | `vehicule_remontee`, noyau C++ |
| **Gares et ligne** | carénages, quais, pylônes, galets, voie, tunnel | moteur (GDScript, C++ existant) | bâtisseurs actuels, pilotés par les données |
| **Exploitation** | pupitre, pannes, portes, sons, horaires, vent | moteur | `exploitation_remontee`, `pupitre_conduite` étendus à tous |

## 2. Les familles ne sont que des réglages de ces briques

| Famille | Tracé | Câble | Entraînement | Véhicule |
|---|---|---|---|---|
| Télésiège / télécabine débrayable | pylônes | monocâble en boucle | continu | pince débrayable, lanceur en gare |
| Télésiège fixe, téléski | pylônes | monocâble en boucle | continu | pince fixe / perche |
| Téléphérique, 3S | pylônes à sabots | porteurs + tracteur | va-et-vient ou continu | chariot |
| Funiculaire (Perce-Neige, Funival) | voie, tunnel, viaduc | tracteur (+ retour) | va-et-vient | rame sur rails |
| Tapis | sol | bande | continu | — |

Un appareil hors gabarit = une combinaison nouvelle ou une brique en plus, jamais un `if` sur
un nom. Les exceptions sont des **champs de données** (règle déjà posée dans la méthode).

## 3. La station apporte tout ce qui est propre au lieu

Paquet `.cimes` signé : relief, lignes (les six briques, par appareil), pistes, décor, horizon,
sons propres aux lieux, textes et noms, coordonnées pour la météo. Pack haute définition :
second paquet signé, facultatif. Dans le moteur : **zéro nom de lieu** (aujourd'hui 1 179).

## 4. Le jeu autour

`main.gd` devient une coquille : joueur (à ski, à pied, à bord, au pupitre), heure, météo,
relief, domaine. Monter dans le Perce-Neige ou dans un télésiège passe par le même chemin ;
tout appareil peut être conduit depuis son poste avec le même niveau de détail.

## 5. Ordre des travaux (chaque étape garde les bancs verts)

1. **Entraînement commun en Rust** (`entrainement.rs`, contrôlé contre les valeurs du
   Perce-Neige). ✅ 05/12 : branché sur les téléphériques par `CimesEntrainement`, à la place
   du calcul propre au script. Funival : essayé, non retenu (rebond contraire à l'observation ;
   câble tenu pour rigide faute de rigidités mesurées). Reste : y faire passer
   le Perce-Neige lui-même (`train_physics`), et la loi de marche (consigne de vitesse).
2. **Câble à tension variable** : déjà fait dans le moteur repris (`_a_portee`). Reste à y
   brancher le côté réel de la tension (fiches : aval ou amont), ligne par ligne, profil mesuré
   à l'appui, puis à porter le calcul dans la brique Câble du cœur.
3. **Données hors du moteur** : lignes, puis relief, décor, sons → paquet signé, lus par la porte.
   ✅ 05/12, première tranche : les exceptions de station (têtes de pylônes imposées, teintes,
   jumelages, replats, origine géographique, point météo, tapis, réglages par appareil…) sont
   dans `data/station/domaine.json`, validées par `DonneesStation` et remises par la porte depuis
   l'entrée `moteur/domaine.json` du paquet. Garde-fou : `outils/empreinte_moteur.py` (67 lignes,
   69 253 maillages, identique avant/après). Deuxième tranche le même jour : lignes, relief
   fin, décor, horizon, fiches. Reste : relief principal et orthophotos, sons, pack HD.
4. **Découpe de `ligne_remontee`** selon les six briques ; le Perce-Neige et le Funival passent
   par la brique Tracé « voie » au lieu de leur pile à part.
   ✅ 12/12, première pièce : la brique Tracé (profil, chaînette, têtes de pylônes, galets,
   câble entre les appuis) sort dans `moteur/scripts/ligne_remontee_trace.gd`, classe de base
   `LigneRemonteeTrace` dont `LigneRemontee` hérite — code déplacé sans changement, mêmes appels.
   ✅ 28/12, deuxième pièce : les gares (nez, quais, capots, poulies, rails, portillons) sortent dans
   `moteur/scripts/ligne_remontee_gare.gd`, classe `LigneRemonteeGare` entre les deux — même règle.
5. **`main.gd` en coquille** ; pupitre et salle des machines pour tous.
6. **Noms de lieux → données**, textes en deux langues.
7. **Deuxième station** : la preuve.

Garde-fous : empreintes de maillage identiques tant qu'on ne change que la structure ; toute
valeur estimée marquée ESTIMÉ ; mesure avant/après pour toute optimisation.

## 6. Le funiculaire hors de `main.gd` : état et plan (05/12/2026)

Mesuré : `main.gd` (4 169 lignes) tient lui-même le funiculaire — physique (196 mentions), tunnel
(110), cabines (127), salle des machines, gares, pannes, annonces, conduite automatique : environ
650 mentions, et il le construit d'office, quelle que soit la station. C'est ce qui empêche une
deuxième station : la démonstration recevrait le tunnel de Tignes.

Ordre retenu, chaque pas vérifié par les bancs existants et l'empreinte :

1. Un nœud `Funiculaire` reçoit, sans changer une ligne de calcul, tout ce que `main.gd` possède
   pour lui (`physics`, `tunnel`, `track`, `stations`, `station_halls`, `machine_room`, `cabin`,
   `cabin_ghost`, `lights`, `audio`, annonces, pannes, automate). `main.gd` garde des accès qui
   renvoient vers lui : les autres scripts ne changent pas encore.
2. `main.gd` ne le crée que si la station le décrit (table `FUNICULAIRE` de ses données) ; partout
   où il est absent, les chemins « à ski » marchent seuls. Banc : démarrage sans funiculaire.
3. Outil qui fabrique les données 3D d'une station à partir du cœur (relief en image, lignes au
   format du moteur) : la démonstration devient jouable — la preuve « un moteur, une station par
   paquet ».
4. Le profil en long, les gares et la loi de marche du funiculaire passent en données ; sa
   physique rejoint la brique commune d'entraînement.

**05/12, pas 3 fait, sans outil** : la porte déduit elle-même les données 3D d'une station du
cœur seul (`moteur_cimes/porte.gd`, `_deduire_3d`). La démonstration est jouable : quatre familles
prises de bout en bout par un banc qui ne connaît aucun nom de ligne (`banc_station.gd`).
Téléphérique, 3S, funiculaire et funitel restent hors de portée d'une station sans réglages : ce
sont les familles dont la description doit encore passer en données (pas 4).

**05/12, pas 2 fait avant le pas 1** : le funiculaire n'est construit que si la station le déclare
(table `FUNICULAIRE`), et le jeu tourne sans lui — une douzaine de gardes ont suffi, les chemins
« à ski » ne dépendaient presque pas de lui. Le pas 1 (le sortir de `main.gd`) reste à faire, il
touche 650 endroits d'un fichier jamais vu à l'écran ici : à faire d'un
bloc, avec tous les bancs du funiculaire rejoués avant et après.

**05/12, pas 1, première tranche** : `moteur/scripts/funiculaire.gd` (classe `Funiculaire`) possède l'état du
funiculaire (17 variables : physique, tunnel, voie, gares, salle des machines, rames, éclairage, sons, annonces,
pannes, automate, journal, défi) et 32 fonctions sorties telles quelles de `main.gd` (construction, exploitation,
annonces, pupitre, inversion, scénario, suivi en réseau) : 635 lignes, `main.gd` passe de 4 232 à 3 663. Rien ne
change dans l'arbre de scène : les nœuds restent posés sous `main`, et `main.gd` garde pour chaque nom un renvoi d'une
ligne, si bien qu'aucun autre script n'a bougé. Vérifié : empreinte identique avec et sans Tignes, relevé de la salle
des machines identique ligne à ligne (56 791), bancs conduite, pannes et pupitre sans échec, trajet complet par
`--drivetest`. Reste pour finir le pas 1 : les fonctions mêlées (`_suite_process`, `_maj_skieur`, `_entrer_skieur`,
entrées clavier), où le funiculaire et le skieur s'entrecroisent — à découper avant de déplacer ; puis retirer les
renvois en faisant appeler `main.funi` par les autres scripts.

**05/12, pas 1, deuxième tranche** : 17 fonctions de plus (essai de conduite, réception d'état, sortie de secours,
éclairage du tunnel et des rames, commandes tenues, position au poste, sécurité autour du tunnel, issues) et 2
variables. `main.gd` : 3 355 lignes ; `funiculaire.gd` : 1 144. Mêmes vérifications, mêmes résultats. L'outil qui fait
le déplacement préfixe par `main.` ce qui reste à `main.gd` et laisse un renvoi ; le contrôle de compilation de Godot
(`--check-only`) attrape tout nom oublié.

**05/12, pas 1, tranches 3 à 5** : les fonctions mêlées sont découpées. Boucle principale : `_avancer_funiculaire`
(entrées, physique à pas fixe, position de rendu, animation), `_funi_alarme`, `_funi_gares`, `_funi_salle_visible`,
`_funi_fin_image`. Entrées : `_input` (vues de la rame et de la salle des machines), `_touche_conduite`,
`_maj_souterrain`. Skieur face au funiculaire : `zones_collisions`, `poser_skieur_au_poste`, `depart_en_gare`,
`liberer_apres_skieur`, `couper_ecoute_skieur`, `decrire_sur_carte`, `regler_quais`, `suivre_skieur`.
`main.gd` : 3 096 lignes (4 232 au départ) ; `funiculaire.gd` : 1 544.

Ce qui reste dans `main.gd` et parle encore du funiculaire, volontairement : l'éclairage d'ambiance et le ciel (ils
lisent où est la rame et quelle vue est active), la seconde moitié de `_maj_skieur` (voie occupée, retenue de la rame :
c'est la vie du skieur, qui consulte le funiculaire), `basculer_skieur` / `_sortir_skieur`, et `_ready` (ordre de
construction). Les sortir demande de changer des enchaînements, plus seulement de les déplacer : à faire avec un écran.
Reste aussi : retirer les renvois de `main.gd` en faisant appeler `main.funi` par les autres scripts, et remplacer les
`main.` de `funiculaire.gd` par des paramètres.

Bancs du jeu repris : toujours les lancer avec `--fixed-fps 60` (`godot --headless --fixed-fps 60 --path moteur -s
bench_X_3d.gd`). Sans cette option le pas de calcul suit le temps réel de la machine et `bench_quai_3d`,
`bench_secours_3d`, `bench_skieur_3d`, `bench_conduite_3d` échouent à tort (cru un temps « déjà en échec » : faux).
Vérifié le 05/12 après la sortie du funiculaire : quai 3/3, secours 5/5, skieur 16/16, conduite 8/8.
