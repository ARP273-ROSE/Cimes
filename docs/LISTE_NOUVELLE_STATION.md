# Nouvelle station : liste de contrôle

La méthode détaillée est dans [NOUVELLE_STATION.md](NOUVELLE_STATION.md). Ici, l'ordre des étapes et, pour chacune, ce
qui a déjà mal tourné dans les onze premières stations. **Une étape n'est finie que si son contrôle est passé.** Une
case qu'on ne peut pas cocher s'écrit dans le bilan de la station (« non vu », « non écouté », ESTIMÉ), jamais sous silence.

**Cette liste vit.** À chaque défaut corrigé dans une station ou dans le moteur, se demander s'il aurait touché une
nouvelle station. Si oui, la même correction ajoute ici la ligne et le contrôle qui l'auraient évité (ou précise ceux qui
existent), et le note au journal en bas. Un défaut n'est pas clos avant.

## 0. Cadrer

- [ ] Emprise fixée avec **toutes** les liaisons voulues et 600 m de marge : l'élargir après coup oblige à refaire relief, décor et paquet.
- [ ] Liste des remontées attendues (nom, genre), des trains, des bâtiments remarquables, des remontées d'époque **demandées** (aucune autre).
- [ ] Reportage de chaque remontée ouvert **avant** de dessiner ou d'estimer quoi que ce soit.
- [ ] Chaîne « Transports câblés » (sons permis, images en référence seulement) cherchée par le nom de chaque remontée **et** de la station, en même temps que le reportage et avant toute question : sens de montée, côté des doubles, pylônes, passage des galets, vitesse chronométrée, sons des gares, versions disparues.
- [ ] Taille du décor et temps de chargement estimés ; au-delà de la plus lourde station actuelle, on découpe en deux.
- [ ] Sources et droits : données ouvertes seulement ; aucune photo, aucun plan des pistes, aucune trace GPS dans le dépôt.

## 1. Données au mètre d'abord

- [ ] Relief au mètre téléchargé **avant** le relevé définitif, puis relevé recalé dessus (`--relief-hd`) : sinon remontées, voies et pistes ne tombent pas sur le sol du décor (jusqu'à 40 m d'écart hors de France).
- [ ] Domaine à cheval sur une frontière : coutures du relief contrôlées, versant sans donnée au mètre signalé.
- [ ] Degrés et mètres : une seule valeur, 111 320 m par degré de latitude, dans tout outil et tout script de mesure ; chaque gare bâtie à 0,2 m au plus du bout de sa ligne.

## 2. Relevé des remontées

- [ ] `releve_station.py`, puis `corriger_remontees.py` : genres (fixe ou débrayable), appareils disparus encore sur la carte, doublons.
- [ ] `axes_remontees.py` : virages des téléskis, visibles aussi sur le plan.
- [ ] `cretes_remontees.py` : télésiège qui passe une crête = une seule ligne.
- [ ] Tronçons (`troncons`) : descente possible ou non à la gare intermédiaire, sens de chaque tronçon, même côté montée partout.
- [ ] `fiches_remontees.py`, puis `vitesses_remontees.py` : vitesse, débit, nombre de véhicules. **Une vitesse n'est jamais baissée.** Écart de plus de 25 % avec le reportage : à expliquer.
- [ ] `tapis_remontees.py` ; sens de marche (gauche ou droite) ; marche pulsée ou va-et-vient quand c'est le cas réel.
- [ ] `fiches_info_station.py` : une fiche par remontée au poste de conduite (oubli : cinq stations sans fiche).

## 3. Pylônes et câbles

- [ ] Position : relevé laser ou photo aérienne libre (`pylones_image.py`), registre suisse (`pylones_suisse.py`, **entre** le complément et l'import), carte, puis fiche ; le reste ESTIMÉ.
- [ ] Aucun pylône ajouté à un téléski, sauf près des gares.
- [ ] Même type et même taille de pylône le long d'une ligne ; hauteurs tirées du relief, garde au sol contrôlée.
- [ ] Câble horizontal à l'entrée des gares, sur les galets, sans arrondi ni angle fantôme ; tracteur de téléphérique qui pend.
- [ ] Après l'ajout d'un pylône ou une gare en porte-à-faux : 2,1° de déviation au plus par galet, câble horizontal à l'entrée (`banc_audit_pylones --lignes=… --nez`).
- [ ] Tronçons enchaînés du même côté de montée (`completer_station.py` refuse sinon) ; hauteurs imposées données en liste complète, puis auditées ; débit et espacement de la fiche : nombre de véhicules plausible face au reportage (ligne « LIGNE … véhicules » ; pour Tignes, c'est `lignes.bin` qui compte, pas le `.json`).
- Contrôle : `banc_audit_pylones`, `banc_cables_tph`, `banc_perches_ligne`.

## 4. Gares

- [ ] Gares calées sur leur bâtiment (`caler_gares_batiments.py`) ; aucun chevauchement (`chevauchement_gares.py`, `resoudre_chevauchements.py`).
- [ ] Bonne famille : pas de gare de télésiège fixe sur un débrayable ; 3S, funitels et téléphériques avec leur **propre** bâtiment, d'après reportage.
- [ ] Nos édifices : aucun bâtiment de la carte par-dessus, vue de près de chacun (banc_batiments_rocher).
- [ ] Conversion à 111 320 m par degré partout ; chaque gare à 0,2 m au plus du bout de sa ligne (tests/test_metres_par_degre.py).
- [ ] Garage des véhicules : emprise réelle, deux ouvertures au plus ; sinon véhicules visibles au contour ou sur le câble (banc_garages.gd, images avec et sans HD).
- [ ] Télécabine pulsée (pince fixe) : gare à elle, avec grande poulie et quai à la longueur du train ; jamais la gare d'un débrayable (lanceur, pneus, contour).
- [ ] Quais à 60 cm pour les télécabines récentes et les 3S ; pas de marche infranchissable à pied.
- [ ] Sols : aucune paire de surfaces au même niveau (c'est ce qui clignote), relief sous la table de la gare.
- [ ] Bon modèle de cabine ou de siège selon le constructeur et l'année ; portes ouvertes à quai ; pinces **sur** le câble ; bras à la bonne longueur ; ferme-porte et porte-skis à leur place.
- [ ] Rangement des véhicules de chaque débrayable renseigné (contour des gares, garage accolé, souterrain, partiel) : reportage, puis emprise des bâtiments ; sinon ESTIMÉ. Station ajoutée à DOMAINES de `rangement_vehicules.py`, puis `rapprocher`, `batiments`, `calculer`, `bilan` ; contradictions relues (`test_rangement_vehicules`).
- [ ] Funitels : câble DANS les quatre mors, 1,2 cm d'écart au plus (`banc_pinces_funitel`, une ligne à la fois).
- [ ] Bâtiment à ailes ou à couloir : aucun toit ni plancher au même niveau qu'un autre ou que la neige ; aucune cabine dans un mur (`banc_gabarit_cabines --halle=aval`, puis `amont`) ; pas de plaque de numéro qui flotte devant un pylône à dessin propre.
- [ ] Famille et vitesse vérifiées pour chaque TSF, TSD, TCD et 3S : la durée du démarrage en dépend (vitesse ÷ accélération du type ; `test_demarrages`, `banc_demarrages`).
- [ ] Bras de chaque modèle posé sur sa pince (`banc_pinces`) ; porte fermée infranchissable (`banc_sortie_cabine`, étape C) ; gares intermédiaires sans saut (`banc_station`, `banc_arret`).
- [ ] Clé nouvelle d'une fiche déclarée dans `porte.gd` ET `donnees_station.gd` (sinon ignorée ou refusée) ; pièce posée au sol d'une gare : son dessus au-dessus du sol fini ; intérieur des gares regardé en image (teintes, reflets, poteau devant une porte, garage ouvert sur la halle).
- [ ] Entraînement des véhicules en gare lu dans le reportage (pneus, chaîne, tapis au sol, gravité) : une vieille remontée n'a pas forcément celui des modernes (réglage `trainage`, `banc_trainage`).
- [ ] Ouvrage ajouté (gare, rocher, terrasse) : la hauteur du sol commune le connaît ; dépose directe essayée à chaque sommet, téléportation et réapparition comprises (`banc_sols_edifices`).
- [ ] Téléphérique : le quai est sous la porte de la halle quand la cabine s'arrête (longueur de la ligne comparée à celle du bâtiment) ; portes ouvertes franchies en image, les écritures suivent les vantaux.
- [ ] Pince sur le câble après un pylône, à l'arrêt, au ralenti et pendant la fermeture, pour chaque ligne (`banc_pince_cable`).
- [ ] Rangement sans garage connu : les véhicules restent visibles, on n'invente pas de garage ; aucun ne disparaît sous les yeux du joueur.
- Contrôle : `banc_altitude_gares`, `banc_sols_gares`, `banc_acces_gare`, `banc_pinces`, `banc_gabarit_cabines`, `banc_nuit_structures`.

## 5. Trains et funiculaires

- [ ] Voie relevée **après** le relief au mètre ; tunnels fermés, bouches dégagées, aucun décor dans le gabarit ; roues sur les rails.
- [ ] Quais, numéros de voie, direction affichée ; sons propres à la ligne, conformes aux autorisations.
- Contrôle : `banc_voie_sol`, `banc_trains`, `banc_funi_air_libre` ou `banc_funi_souterrain`.

## 6. Pistes et montagne

- [ ] Pistes, itinéraires, neige damée ; plan des pistes par secteur ; panneaux hors des gares et des axes.
- [ ] **Haute montagne : étape obligatoire** ; les classiques absents des sources ouvertes sont tracés à part et marqués ESTIMÉ. Départ jamais sur une arête ni du mauvais côté d'un col ; couloir tracé par son creux ; arrivée à un vrai bas ; chaque descente skiée de bout en bout (`banc_ski_itineraire --trajet`), sinon retirée ; nom entier sur la carte.
- [ ] Chaque classique tracée à la main est skiée de bout en bout, écart au tracé lu et champ `essai` rempli ; impossibles notées avec la raison ; départ 40 m après le bout du câble, jamais sur le fil d'une arête ni à travers le départ d'une remontée (`test_haute_montagne`, `test_classique_part_hors_de_la_gare`, `banc_ski_itineraire`).
- [ ] Le plus long itinéraire est skié de bout en bout ; barres rocheuses signalées.
- [ ] Météo : points de relevé au bas, au milieu et au sommet du domaine.
- Contrôle : `banc_haute_montagne`, `banc_ski_itineraire`, `banc_plan_pistes`, `banc_ambiance`.

## 7. Décor haute définition

- [ ] Édifices écrits, puis `completer_station.py`, **puis** l'étape `decor` (sinon un chalet générique recouvre l'édifice).
- [ ] **Bâtiments des villages** (France : `batiments_releves`, pilote Val Thorens du 28/12) : zones et fiches dans `complements/batiments/STATION.json`, sans nom ni marque ; volumes et toits lus au LiDAR, 2 % au plus de bâtiments à plus de 3 m (`mesurer_batiments.py`) ; aucune lame ni bande de toit étroite ; emprises sans bâti et bâtiments neufs relus sur photo ; teintes lues au soleil ramenées à l'ombre ; aucun doublon avec une gare (ligne « bâtiments relevés : … écartés ») ; environ 100 Ko par village, pas toute la vallée.
- [ ] Bâtiments relevés : une famille de façades par village ; édifices modelés à part (gares) écartés ; églises gardées dans `batiments.bin` ; chaque zone contient des bâtiments ; position GPS des photos vérifiée ; captures une fois le décor fini, décor HD chargé (sinon pas d'arbres) ; page web : temps de pose et mémoire mesurés. Arbre ou grue pris pour une tour par le lidar : écarté ; deux voisins confondus sur une photo : comparer à une vue de rue ; murs contrôlés aussi en OpenGL ; taille du paquet vérifiée (l'importateur ignore les liens symboliques). Hauteur relevée comparée au nombre d'étages de la carte ; avant-toits regardés par-dessous ; murs voisins des gares regardés (sol aplani) ; lignes `[ReliefHD]` du journal lues pour être sûr que le décor HD est chargé ; jamais effacer un paquet cité par un essai en file.
- [ ] Bâtiments relevés : le journal du jeu dit « bâtiments relevés : N posés » (sans cette ligne, le fichier a été refusé en bloc) et le temps « [Decor] … fin à » est comparé à celui d'une station pareille ; essai d'au moins 4 000 images.
- [ ] Station à cheval sur une frontière : compter les arbres du pack HD par pays ; zéro d'un côté → `outils/arbres_voisins.py`, après `lieux_voisins.py` et `batiments_releves.py`.
- [ ] Le « second arbre » du moteur tombe jusqu'à 12 m du premier : le contrôler aussi contre toits, routes et pistes. Forêt estimée : densité calée sur les bois mesurés voisins.
- [ ] `banc_degagement` sans écran : `--relief-fin` avec `--foret --pack-hd=…`, sinon « pas de forêt relevée ».
- [ ] Tuiles d'altitude : ne pas supposer une taille fixe ; une bande vide et droite sur la carte de densité signale une tuile jetée.
- [ ] Forêt : coût mesuré par poste avant de corriger (les arbres moyens à plusieurs kilomètres coûtaient plus que ceux de près) ; clarté des versions lointaines réglée sur la version détaillée.
- [ ] `banc_degagement` passé sur TOUTES les lignes à la fois : une ligne seule peut donner OK à tort.
- [ ] Hors de France : le journal du jeu ne doit pas dire « 0 bâtiments » (la BD TOPO s'arrête à la frontière ; prendre les relevés ouverts du pays).
- [ ] Routes : réseau en une seule surface, regardé à quatre carrefours de jour et de nuit (`banc_routes`) ; matière vérifiée sur PC ; talus au pied des murs en neige, sans effacer de vrais rochers.
- [ ] Églises et chapelles recensées (`eglises_mesure.py`), une photo libre regardée pour chacune, clochers sans photo relus (un arbre passe pour un clocher), style propre à la région, `test_eglises`, puis `eglises.py ecrire`. Chacune regardée dans son village de jour et de nuit : pas d'immeuble devant, pas de mur voisin dans l'église.
- [ ] Le fichier `batiments.bin` est bien copié dans `RELEVE/moteur/` avant l'import (sinon le village reste à l'ancienne).
- [ ] Archive au bon format : `pack_hd/<fichier>` ; découpée en parties si elle est trop grosse ; **passée dans l'extraction du lanceur avant l'envoi**.
- [ ] Interruption et reprise du téléchargement essayées ; rien n'est jeté.
- [ ] Le jeu a été regardé **avec** ce décor : gares, tunnels, départ, sommet.
- [ ] Aucun arbre ni bâtiment dans le passage des véhicules et des câbles (`banc_degagement`) ; câbles que le lidar prend pour des sapins retirés (`cables_lidar.py`).
- [ ] Altitudes, départs et sols des gares REFAITS avec le décor HD chargé (`banc_altitude_gares`, `banc_depart`, `banc_sols_gares`).
- Contrôle : `test_batiments_releves`, `banc_batiments`, `test_packs`, `test_packs_reseau`, `test_tous_decors`, `banc_chargement`.

## 8. Fabriquer le paquet, dans cet ordre

1. relevé recalé ; 2. corrections, axes, crêtes ; 3. fiches ; 4. `completer_station.py` ; 5. `pylones_suisse.py` si la Suisse est concernée ;
6. étape `decor` ; 7. `cimes importer` signé ; 8. comparaison avec le paquet en ligne : aucune remontée perdue, aucune vitesse baissée.

- [ ] Paquet fait par `outils/fabriquer_station.py`, jamais par un script à part : garages, tapis, crêtes et vitesses sont cherchés sous le NOM du dossier de relevé.
- [ ] `outils/controler_station.py PAQUET --pack-hd DOSSIER` sans manque : garages et tapis comptés DANS le paquet, bâtiments et arbres comptés par pays, crédits conformes aux données utilisées.
- [ ] Bancs lancés avec le paquet seul, sans fichier de données à part (`--rangements=` interdit pour l'essai final).
- [ ] `outils/fabriquer_station.py sceller STATION` après chaque publication.

- [ ] Dameuses placées après les remontées, les pistes et le décor : au moins une au pied de chaque groupe de remontées.
- [ ] Nouvelle classe du moteur : registre refait (`godot --import`) avant tout essai dans une copie.

## 9. Essais dans le jeu

- [ ] Départ : devant la gare, sur la neige, face à elle, jamais dans une halle ni contre un mur.
- [ ] **Toutes** les remontées montées au banc (et non une par modèle), descente comprise ; chemins à pied et correspondances.
- [ ] Remontée d'époque essayée avec son choix, puis le choix par défaut (`banc_station --version=CLÉ`).
- [ ] De jour, de nuit, par tempête ; à deux joueurs ; sortie du jeu sans plantage.
- [ ] Images regardées : départ, chaque gare principale, chaque édifice, un vol au-dessus du domaine.
- [ ] Fluidité et mémoire comparées à une station de même taille ; essai sur une machine à quatre cœurs.
- [ ] Page web : chargement, câbles et tunnels présents, durée sur tablette.
- [ ] Reportage lu EN ENTIER, images comprises : tableaux et plans en image, légendes ; chaque mécanisme visible comparé à sa photo sous le même cadrage avant d'être montré.
- [ ] Nouvelle télécabine : trajet complet du joueur (`banc_trajet_cabine`), passagers sortis regardés dans une halle longue ; position d'un pylône lue dans le jeu (`banc_vues --pylones=…`), elle diffère de la fiche.
- [ ] Remontée en deux versions : nom « LIEU : QUOI ANNÉE », version actuelle par défaut, panneau regardé et `banc_versions` au vert SUR LE PC À ÉCRAN, dans les deux sens (sans écran, le choix du joueur n’est jamais lu ; la page web a son propre chemin) ; à relancer avant chaque publication qui touche ce réglage.
- [ ] Reportage : lire d'abord ses tableaux et légendes (nombre de véhicules, écart, débit) ; mesurer sur photo redressée par le calcul, jamais à l'œil.
- [ ] Deux gares dos à dos à des hauteurs différentes : palier commun, files d'attente regardées.
- [ ] Funitels et gros pylônes : galets comptés sur photo, longueur des trains mesurée au laser ; au-delà de 1° par galet le train est sans doute trop court ; ni échelle ni entretoise dans le passage des cabines (`banc_audit_pylones --nez`, `banc_batteries --pylones`, `banc_pinces_funitel`, `banc_gabarit_cabines`).
- [ ] Rangement des véhicules : chaque débrayable a sa clé `rangement` (`outils/rangement_vehicules.py poser`, appelé par `vitesses_remontees.py`) ; fermeture, véhicules gardés à quai aux deux gares, remise en ligne, joueur à bord (`banc_rangement`, `test_rangement`).
- [ ] Pannes : aucune par beau temps sans cause ; passagers, urgence, recul et vent donnent cause, message, effet et reprise (`banc_pannes_physique --lignes=CLÉ`, images avec `--sorties=DOSSIER`)  ; vent de travers : message si et seulement si 8,6° est passé, vitesse gardée si le vent est ignoré (`--essais=vent`, sans `--fixed-fps`); funiculaires : `banc_pannes_funi`. Nouvelle panne : fiche dans `PhysiquePannes.FICHES` et ligne dans `docs/PANNES.md`.
- [ ] Pupitre : chaque type de remontée essayé par clics, en AUTO, depuis la gare et à bord ; gares voisines : passer d'un pupitre à l'autre ; silence et immobilité pendant le chargement (`banc_ouverture`).
- [ ] Fluidité : descente du Sancy rejouée avant chaque version (`banc_ski_regulier`), `banc_teleskis_cout` sur chaque nouvelle station. Un essai sur un ordinateur puissant ne vaut pas un essai sur une petite machine.
- Contrôle : `banc_station`, `banc_traversee`, `banc_correspondance`, `banc_reseau_joueur`, `banc_fluidite`, `banc_fermetures`.

## 10. Publier

- [ ] Station visible dans le lanceur, au bon pays et au bon massif, avec son image ; page de choix du web à jour.
- [ ] La version précédente du jeu ouvre encore le paquet, ou refuse avec un message clair.
- [ ] Nouveau réglage de station : ajouté au schéma de `donnees_station.gd` et à `porte.gd` ; paquet publié AVEC ou APRÈS le jeu qui le connaît, jamais avant.
- [ ] Décor HD ouvert par LE JEU, pas seulement par la porte (qui répondait « bon » alors que le relief était refusé) : `[ReliefHD]` donne la lecture du sol, jamais « pack illisible » ni « hors du domaine ».
- [ ] Lanceur : station ajoutée à `STATIONS` et à `CONNUES`, second pays dans `AUSSI`, villages dans `LIEUX` ; image faite par `banc_images_lanceur.gd` puis `outils/images_lanceur.py`, décor HD chargé, sans texte ni emblème (`test_lanceur_tri`).
- [ ] Crédits, manuel, journal ; test de confidentialité ; aucune marque ni nom de personne.
- [ ] Paquet et décor en ligne relus et identiques à ceux d'ici ; installation et téléchargement essayés comme un joueur.
- [ ] Bilan de la station : ce qui est relevé, ce qui est ESTIMÉ, ce qui n'a pas été vu ou écouté.

## Journal de la liste

| Date | Défaut rencontré | Ce que la liste demande depuis |
|---|---|---|
| 28/12/2026 | liste créée à partir des onze premières stations | étapes 0 à 10 |
| 28/12/2026 | départ du jeu dans la halle ou contre un mur dans quatre stations | étape 9, départ devant la gare |
| 28/12/2026 | fabrication arrêtée au bout de 40 min par un essai qui exigeait numpy | tout essai ajouté pour une station passe sans numpy (`test_flux_fabrication`) |
| 28/12/2026 | rangement des véhicules la nuit : inconnu dans les onze stations | étape 4, rangement renseigné ligne par ligne |
| 28/12/2026 | immeubles à la mauvaise hauteur (jusqu'à 23 m d'écart), toits plats, façades toutes pareilles | étape 7, bâtiments des villages |
| 28/12/2026 | câble à côté des pinces des funitels (11 cm) | étape 4, câble dans les quatre mors |
| 28/12/2026 | paquet du Sancy refusé par la version en ligne (réglage inconnu) | étape 10, ordre de publication |
| 28/12/2026 | relief HD des Portes du Soleil refusé par le jeu : vallée sous 500 m | étape 10, décor ouvert par le jeu ; `test_relief_hd_altitudes` |
| 28/12/2026 | toutes les remontées démarraient en 50 s | étape 4, famille et vitesse vérifiées |
| 28/12/2026 | sapins dans le passage des cabines avec le décor HD | étape 4 et 6, `banc_degagement` |
| 28/12/2026 | chargement figé pour de bon (verrou tenu en attendant le fil principal) | étape 9 : chaque station chargée trois fois de suite À L'ÉCRAN jusqu'au skieur dehors, avant publication ; `test_fils_moteur` |
| 28/12/2026 | gels de 1 à 9 s pendant le chargement | étape 9 : `banc_gels` à l'écran, `BANC_GELS_OK` trois fois de suite, aucune image de plus de 1 s hors la première ; fermeture en plein chargement avec `--quitter` |
| 28/12/2026 | défauts des remontées vus seulement avec le vrai sol HD | étapes 3, 4 et 7 |
| 28/12/2026 | « balancement excessif » annoncé sans que la cabine bouge | étape 9 : la cause physique d'abord, le message ensuite |
| 29/12/2026 | skieurs qui attendaient devant une remontée fermée ; élèves effacés quand leur moniteur changeait de piste | étape 9 : `banc_rangement`, aucun skieur dans une gare fermée, aucun effacé sous les yeux du joueur |
| 29/12/2026 | véhicules mal placés au retour près d'une ligne fermée | étape 9 : `banc_rangement`, justes dès la première image |
| 29/12/2026 | Buron du Baguet à 76 sièges au lieu de 62 : débit d'origine pris pour le débit actuel | étape 3 : lire le « débit actuel » du reportage |
| 29/12/2026 | garages et tapis absents de dix stations publiées : relevé copié sous un autre nom, bancs nourris par un fichier à part | étape 8 : outil unique, contrôle du paquet, bancs avec le paquet seul |
| 30/12/2026 | gares du Sancy décalées de 0,3 à 0,8 m, chaînes à côté des garde-corps : deux longueurs du degré | étape 1 : 111 320 m partout |
| 30/12/2026 | cabine arrêtée 11 m avant la halle ; joueur tombé sous la gare du sommet | étape 4 : quai sous la porte, hauteur du sol des ouvrages |
| 30/12/2026 | pince jusqu'à 72 cm au-dessus du câble pendant une fermeture | étape 4 : `banc_pince_cable` sur chaque ligne |
| 30/12/2026 | sons et train en marche pendant le chargement, boutons du pupitre figés | étape 9 : pupitre essayé par clics, `banc_ouverture` |
| 30/12/2026 | descente au Sancy à 23 images par seconde, saccades sous les skis | étape 9 : `banc_ski_regulier`, `banc_teleskis_cout` |
| 30/12/2026 | Questions posées alors que la réponse était dans un reportage ou une vidéo ; téléskis doubles tous montés du même côté | étape 0 : reportage et chaîne d'abord, question en dernier |

## Contrôles ajoutés le 30/12/2026

- [ ] Pylônes : nombre égal à la fiche, places, hauteurs et voie relevées (photo ou laser) ; réglages `pylones_bas`, `masse_vehicule`, `tension_cable`. Aucun pylône au plafond sans mesure ni `raison_plafond` : `banc_audit_pylones --strict`, puis `banc_pylones_modele`, `banc_batteries`, `banc_degagement`
- [ ] Voie de chaque ligne à sa vraie largeur (jamais 6,00 m par défaut sans le dire) : gares, quais et files suivent
- [ ] Câbles : aucun changement de direction sans poulie ni galet, `banc_appuis_cable`
- [ ] Neige : elle n'entre pas dans les bâtiments fermés, `banc_neige_abri` ; toiles et banderoles au vent, `banc_toiles_vent`
- [ ] Laser : `outils/releve_pylones_laser.py lire`, regarder la figure de chaque ligne douteuse, comparer l'année du vol à celle de l'appareil ; paquet d'essai, `banc_audit_pylones --strict` et `banc_batteries --monocables`, puis `ceder` jusqu'à « aucune ». Comparer les défauts ligne par ligne : une ligne qui gagne un vrai défaut n'est pas enregistrée
- [ ] Croisements : lire au laser quelle ligne passe au-dessus (ne pas se fier au rang des familles), puis `croisements.imposer`. Un « pylône » lu très haut près d'un croisement peut être celui de l'autre ligne
- [ ] Pylône de la carte non lu au laser : le garder, hauteur vide ; appui à moins de 6 m d'un autre près d'une gare : souvent sous la gare du jeu, à retirer
- [ ] Téléphérique au câble trop bas : vérifier d'abord l'altitude du quai aval, puis la tension
- [ ] Ligne sans mesure sûre : `releve_pylones_laser.py bas`, puis hauteur ESTIMÉE si un pylône reste au plafond
- [ ] Logos : passer `banc_logos_controle` (aucun logo d’une autre station, à l’envers ou caché).
- [ ] Pylône ancien à sabot : renseigner `sabot_pylone`, pas de galets. Appui hors norme : écrire `raison_plafond`. Siège 2 places cintré : `siege: fixe_2_cintre`.
- [ ] Remontées anciennes : un seul réglage pour toute la station, « anciennes » ou « actuelles ». Remontée remplacée : `version` (même groupe pour l’ancienne et la nouvelle). Remontée supprimée sans remplaçante : toujours présente, aux deux époques ; vérifier qu’elle ne passe dans aucune actuelle. Bouton contrôlé AUSSI sur la page web.
- [ ] Téléphérique ou télécabine à pince fixe : renseigner `roues_gare` (sinon les cabines tournent sur un cercle large comme la voie) ; chemin du quai faisant le tour de la roue ; balanciers du BON tronçon.
- [ ] Toute nouvelle valeur de réglage (caisse, pylônes) entre dans la liste fermée de `porte.gd`, sinon elle est refusée sans message.
- [ ] `banc_degagement` avec `--hd-niveau=1 --relief-fin` ; sol laser lissé au mètre près des murets.
- [ ] Descentes rejouées (`fantomes.bin`) : refaire `dameuses.json` avec `placer_dameuses.py`, aucune place à moins de 9 m d'une descente.
- [ ] Télésiège ou télécabine à virage : `axe_sur_pylones` et `pylones_geo` de chaque pylône ; un pylône collé à une gare est la batterie de nez du jeu, il ne va pas dans la liste ; passer `banc_siege_virage`. Sans laser d'époque : hauteurs d'après les ombres d'une photo aérienne IGN.
- [ ] Télécabine pulsée : un ou deux câbles (`pulse.monocable`), boucle ou va-et-vient (`va_et_vient`), vraie largeur de voie, `longueur_gare`, quai entre les voies (`quai_central`), gare de plain-pied avec le sol du jeu ; temps d'image mesuré debout sur le quai, train arrêté.
- [ ] Gare d'après photos : regarder face, arrière ET côté avant de dessiner la charpente ; chaque appui doit porter quelque chose.

## Contrôles ajoutés le 02/01/2027 (à passer sur toute nouvelle station)

- `banc_bords_chute` : aucun bord sans garde-corps où un piéton tombe de plus de 1,5 m ; une gare où le banc n'a presque rien parcouru compte comme un échec.
- `banc_cotes_quai` et `banc_portes_tph` : portes ouvertes seulement du côté d'un quai, passage libre à chaque niveau.
- `banc_guides_tph` : la cabine ne touche pas la baie en balançant. `banc_fonds_cables` : pas de câble qui tourne sans poulie.
- `banc_reglages_tiennent` : marche, arrêt, vitesse, câble à vide gardés quand on s'éloigne puis revient.
- `banc_sieges_voitures` : tout nouveau train ou funiculaire déclare ses places assises (`places_assises`, méta `assises`).
- `banc_meteo_reglee` ; en Suisse, ajouter au besoin les stations de mesure proches (`MeteoMesures.STATIONS`).
- Lignes jumelles : axes mesurés (`jumelles` avec `aval`, `amont`, `ecart`) ET mêmes reculs de gare pour les deux, sinon les deux moitiés se décalent.
- Terrain déblayé plus large que les murs : reboucher. Après un outil qui réécrit le complément, comparer avant et après.
- Sortie de gare : regarder sur photo où le câble commence à s'incliner. S'il plonge dès la porte, rentrer le nez dans la halle (`longueur_gare`, `gares_decalees`), ouvrir la dalle sous les voies et vérifier au rayon la marge sous les cabines jusqu'à 12 m devant.
- Après chaque réglage d'un téléphérique à tracteur libre, d'un téléski ou d'un funiculaire : banc_ligne_tph (tracteur hors du sol), banc_portique, banc_appuis_cable (aucun virage sans roue), banc_conduite_funi.
- Gare de sommet ou gare imbriquée (Helbronner, 02/01/2027) : commencer par la photo aérienne avec les lignes et les bâtiments du jeu par-dessus
  (place, longueur et largeur vraies), puis les photos lointaines pour comparer les niveaux de deux gares voisines, et retrouver le dénivelé publié.
- Matières du complément : 96 au plus par station, les suivantes sont ignorées et les pièces sortent grises ; réutiliser une matière proche.
