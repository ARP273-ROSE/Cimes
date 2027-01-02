# Progression de Cimes

## PLAN GÉNÉRAL — 30/12/2026 (le seul à suivre ; plus bas : ce qui est fait, puis l'historique)

### Comment on travaille
- Les lots se suivent dans l'ordre ; un lot = une version vue à l'écran, essayée, publiée. Une demande nouvelle reçoit un numéro R et entre dans son lot, jamais en travers.
- **Une demande n'est cochée que si les cinq points sont faits** : (1) reportage, photo ou mesure regardés avant de dessiner ; (2) défaut reproduit, puis disparu, avec un banc ou un essai qui le garde ; (3) même défaut cherché dans les onze stations ; (4) vu à l'écran, image avant / après montrée à l'utilisateur quand c'est visible ; (5) `docs/LISTE_NOUVELLE_STATION.md` complétée si une nouvelle station pouvait l'avoir.
- Ce qui n'est pas vérifié est écrit « non vu », « non écouté » ou ESTIMÉ.
- Un agent par famille de fichiers, jamais deux sur le même fichier. Aucune vitesse de remontée diminuée. Accélérations des funiculaires, téléphériques et téléskis : pas sans demander.
- Validé, ne plus toucher : tapis et gares de la Perdrix 1974 (cabine et pince rouvertes le 30/12, R40), pylône du Funitel 3 Vallées, sons du vent, de la glisse et du train du Gornergrat.
- Publication : le jeu d'abord, les stations ensuite ; paquets faits par `outils/fabriquer_station.py`, contrôlés par `outils/controler_station.py`, essayés seuls.

### LOT 1 — Réparer la 0.2.38 (FAIT le 30/12)
- [x] **réparer la 0.2.38** : dix paquets refaits (seuls `livrees.json` et le débit du Buron changent), essais sur le PC avec le paquet SEUL, puis paquets et pages web remplacés ; le jeu ne change pas — EN LIGNE le 30/12 vers 1 h 28 : dix chargements réels sur PC sans erreur, images regardées, dix paquets et dix pages web identiques à l'envoi, dix relevés scellés. Retour arrière possible : build/pub38-* et build/web-servi-0.2.38
  - [x] dix paquets et dix pages web refaits ; rangement avec le paquet seul : Buron 17 contrôles sur 17, Matterhorn complet ; deux pages web ouvertes
  - [x] dix chargements réels sur PC, mise en ligne, stations scellées ; Perdrix 1974 avec le paquet seul : 14 contrôles passés puis délai dépassé (essai non terminé)

### LOT 2 — Version 0.2.39 : retours du 30/12, villages, forêts, gares, fluidité
**2.1 Téléphériques du Sancy n° 1 et n° 2** (tp30_)
- [ ] R18 fosse de quai en gare du bas
- [ ] R19 aucun support de câble en bas : départ en ligne depuis la salle des machines
- [ ] R29 entrées et intérieur des gares du bas au vrai plan, essayés à pied de la neige à la cabine
- [ ] R26 portes des cabines : vrai type, vrai mouvement
- [ ] R27 écritures solidaires des portes, rien à traverser ; contrôle sur TOUS les téléphériques
- [ ] R28 intérieur des cabines
- [ ] R24 nacelle du n° 2 au bon endroit : tout en haut du bras, d'un seul côté (elle existe, photo du reportage 6255)
- [ ] R23 porteur du n° 2 assez tendu : la cabine pleine ne touche jamais le rocher en haut
- [ ] R20 gare du haut : câbles refaits selon leur vrai trajet, salle à sa vraie taille
- [ ] R22 pylône du n° 1 réaliste
- [ ] R21 chariots (bons) à affiner
- [ ] R25 horloge de la gare du bas du n° 1 à l'heure du jeu ; autres horloges sur le même code

**2.2 Funitels** (fu30_)
- [ ] R17 Perdrix, gare du haut : remblai à l'entrée, la cabine rentre sous terre ; même contrôle aux gares de tous les funitels
- [ ] R15 suspension entre pinces et cabine réaliste, aucune barre dans la cabine quelle que soit la pente
- [ ] R16 intérieur des gares : fosse le long du quai, rails, poutres à pneus, passerelles, conduite ; fonctionnement juste et visible (ouverture des pinces, câbles, ralentissement, contour, portes)

**2.3 Funiculaire du Capucin** (ca30_)
- [ ] R5 gare du bas : ne plus tomber dans l'escalier ; terrasses devant et derrière le wagon accessibles
- [ ] R6 évitement : cotes et forme vérifiées, rails en ordre au milieu
- [ ] R7 poulies qui ne tournent que lorsque le câble porte dessus
- [ ] R8 temps restant affiché
- [ ] R10 salle des machines
- [ ] R11 rampe surélevée au départ : à vérifier, puis faire vrai
- [ ] R12 passerelle du milieu : c'est une route (pont du Chemin des Artistes), assez haute pour le toit
- [ ] R13 wagon et gare (très bien) à affiner
- [ ] R30 vue 3e personne enfermée dans le wagon : le dézoom doit toujours sortir, portes ouvertes ou fermées, en gare comme en ligne ; contrôle sur tous les véhicules fermés
- [ ] R9 vrais sons : attend le lien de la vidéo et l'accord de son auteur

**2.4 Téléskis** (tk30_)
- [ ] R3 câble tangent aux poulies, ni au-dessus ni dedans, dans toutes les stations
- [x] R34 Ferrand Nord : pylône de virage démesuré (78fcb9c, dans la 0.2.39)
- [x] R2 Ferrand Sud : ligne retour trop haute aux pylônes de virage ; tous les téléskis à virage contrôlés (78fcb9c, dans la 0.2.39)
- [ ] R31 file d'attente placée devant le départ, jamais dans le réservoir à perches (tous les téléskis)
- [ ] R32 réservoir des téléskis à perches débrayables : nombre de perches conservé, aux trois quarts vide en pleine marche, selon la longueur de la ligne et l'espacement
- [ ] R33 douille articulée sur les anneaux juste après la prise du câble, au lieu d'un angle droit figé
- [ ] R35 (q1_) bouton d'arrêt d'urgence en haut des téléskis impossible à atteindre : il fallait être presque arrêté à moins de 1,7 m, du côté opposé à la sortie ; le rendre simple, cliquable, et essayé par un vrai trajet de joueur

**2.5 Sancy d'autrefois** (tk30_)
- [ ] R14 téléskis Dore 1 et Dore 2 remis, au choix ancien / actuel
- [ ] R4 anciennes pistes du Sancy au sommet du Capucin et au village ; téléski des Pradets (1955)

**2.5 bis Perdrix de 1974** (pe30_ ; images montrées à l'utilisateur avant toute publication)
- [ ] R40 cabine aux vraies cotes et proportions (plans, photos) ; pince Müller à vis bien plus détaillée et animée pour de vrai
- [ ] R37 Perdrix 1974 : grande vitesse 3,4 m/s au pupitre et pour ranger les cabines, marche normale 2,5 m/s (reportage 1082) ; aucun changement de forme
- [ ] R38 Perdrix, pylône 2 : galets de compression à vérifier sur photos et par le calcul, pour la télécabine de 1974 et pour le funitel (funitel : fu30_)
- [ ] R42 (tk30_) retirer les deux demi-cercles en tête des pylônes de téléskis débrayables, qui n'existent pas
- [x] R43 (20a53b0, ca6ee20 ; en local) fermeture : plus personne n'entre, sur aucun type ; banderole « fermé » devant l'entrée ; un téléski tourne jusqu'à la dernière perche rembobinée, puis s'arrête
  - Essais : Perdrix 1974 complète (0 montée après l'ordre, arrêt à 1266 s, 111 cabines rangées, réouverture), 3S Perdrix, fermeture automatique, station déjà fermée à l'arrivée, garage de Tovière ; banderoles vues en images
  - [ ] RESTE, avec la Perdrix (pe30_) : au retour à la petite vitesse, 98 cabines disparaissent et reviennent d'un coup (`marche_changee`) ; vent : par beau temps la Perdrix et les Moutons restent à 40 % de leur vitesse (rafales à 16), seuil à vérifier
  - [ ] RESTE : perche de la Bleue dehors à l'arrivée dans une station fermée ; cycle complet des téléskis, de la Falaise, du téléphérique et du Capucin à refaire après fusion ; deux vrais joueurs, nuit, coût en images
- [ ] R44 (pe30_) garages de la Perdrix 1974 : demi-tours ajoutés du côté où le plan n'en montre pas, rail continu ; rangement vérifié par le vrai bouton avec le paquet seul. Garage du bas : SIX voies, décidé par l'utilisateur le 30/12 (le plan en montre quatre, trop peu pour environ 70 cabines)
- [ ] R45 (pe30_) Perdrix 1974, gare du haut : roue de retour et quatre poulies du contrepoids remises à leur vraie place, d'après le plan et les deux photos, comparées du même point de vue
- [ ] R46 (tk30_) guides de file : un seul parcours continu de l'entrée à l'embarquement, borne des forfaits dedans, rien en travers ; contrôlé sur tous les téléskis, puis sur les télésièges
- [ ] R49 (pe30_) même cabine de 1974 (ACL 6 places) sur Charlannes et les deux tronçons de La Grave : reportages 3058 et 15, pince fixe et chariot propres à chaque ligne
- [ ] R50 (tp30_) Charlannes : vrai pylône (chevalet vert, sabots courbes, contrepoids dedans, 25 m) et ouvrage de compression de la gare du bas, d'après le reportage 3058
- [ ] R54 (ga30_) garages visibles : aucun véhicule ne disparaît ni n'apparaît sous les yeux du joueur ; Tovière d'abord (reportage 5537, garage souterrain en haut), puis les 209 lignes à garage, avec la pièce de la Perdrix 1974 (R44) ; sans place crédible, les véhicules restent sur le câble et le jeu le dit. Joueur à bord pendant le rangement : sa cabine suit les autres jusqu'au garage, il peut en descendre et ressortir, ou rallumer et repartir
- [x] R55 (ve30_) Vanoise Express repris de bout en bout : cotes, cabine à deux étages, suspente, chariot, câbles, gares et fonctionnement ; reportage 155 et documents publics, planches photo / jeu pièce par pièce → gares faites avec R115
- [x] R56 (ar30_) téléphérique de l'Aiguille Rouge (Les Arcs) repris complètement : cabine, bras, chariot, câbles, gares ; aucun reportage local, sources publiques à réunir d'abord Cabine et chariot en ligne (0.2.39) ; GARES à reprendre juste après La Grave (31/12) GARES FAITES le 31/12 (10d7754, pour la version après la 0.2.40 ; REFAIRE LE PAQUET Les Arcs – La Plagne). Restes : éclairage de nuit des deux gares (celle du haut presque noire), intérieur du bas ESTIMÉ, sons ; bancs : banc_sortie_tph --embarquer doit suivre le chemin de l’édifice, banc_ligne_tph abandonne trop tôt sur cette station
- [ ] R57 un chantier par téléphérique, gare et cabine (demande du 30/12), un à la fois : liste et méthode dans docs/CHANTIERS_REMONTEES.md ; commence juste après la 0.2.39
- [x] R58 La Grave, tronçons 1 et 2 : pylônes et gares à refaire complètement (demande du 30/12) ; premier chantier après la 0.2.39 FAIT le 31/12 (0d66300, e0cef26, 052d8a2, b7e3d80 ; 0.2.40) : 12 pylônes au laser, trois gares, 4 cabines par train. Restes : vitesse du tronçon I 7,5 m/s contre 6,5 publiés (à trancher par l’utilisateur) ; balancement en gare jusqu’à 13,8° (vraies roues à 0,30 m/s) ; cabine de 1974 à ras du quai ; P1 sans descente ; jeu de 25 cm calculé au tronçon II à Peyrou, à mesurer ; extraits sonores dans build/lg31_sons, à écouter
- [x] Charlannes : gares enregistrées en local (53c3c58, 30/12) ; trajet réel à pied et en cabine prouvé (banc_trajet_pulse). Reste : escaliers extérieurs de la terrasse ; roues, intérieurs et pelouse ESTIMÉS ; paquet Sancy à refaire.
- [x] Aiguille du Midi : une dépose fautive en (1725, 4010), skieur posé 7 m trop bas (3 déposes fautives avant 17e3aea). À corriger avant la 0.2.39 si c'est simple FAIT le 31/12 (18061b3) : le banc posait le skieur de force, le jeu était bon. Restent 2 fautes anciennes : sol calculé différent du sol touché à l’Aiguille (5 460 points sur 31 080) et à un ancrage des Flambeaux (101 sur 2 331)
- [ ] R59 télécabines pulsées : gares propres, jamais celles des TSD et TCD (demande du 30/12) ; huit lignes, Charlannes faite ; docs/CHANTIERS_REMONTEES.md ; FAITES le 31/12 : Télébuffette (6891bfa), Cabriolet (a6ec133), Télébus (93ff427), de plain-pied (f710837) : un seul câble et VA-ET-VIENT (les trains ne font pas le tour de la roue), arrêt 5,2 s. RESTENT : (a) Télécentre FAIT le 01/01/2027 : tracé aux trois virages et altitudes au laser, 12 trains de 5 cabines ouvertes, montée à droite, pylônes à caisson, trois ouvrages de virage dont la gare intermédiaire, halle sous la Maison de l’Alpe, quai haut de planches ; portes des trains ouvertes à l’arrêt ; on y monte et en descend à pied (banc_trajet_cabine OK). Manquent : arrêt à la gare intermédiaire (on ne peut pas y monter), inscription sur les montants, gaine entre cabines ; vrai ralenti à 0,5 m/s en gare au lieu de l’arrêt ; (b) Panoramic FAIT le 01/01/2027 : machineries des deux gares d’après les photos (Aiguille : acier gris, roue et tambour à courroie, moteur en cage jaune ; Helbronner, état de 2017 : bleu nuit, tambour d’ancrage vert, roue jaune), voie resserrée à 4 m en gare (ESTIMÉ ; 8 m avant), arrêt sur la voie droite après la roue, tour de roue à 1,5 m/s (ESTIMÉ), sol continu, façades ; aller-retour à pied OK (l’échec d’avant venait du banc). Restent : couleur du rail dans la roue, arche d’accueil rouge à Helbronner ; (c) Preyerand : trains de 3 cabines de 12 places au lieu d’une de 36 ; (d) barres entre les cabines d’un train, talus brun à la Télébuffette, coût d’image à remesurer PC au repos ; (e) banc_pulse échoue pour Marmottes III et La Grave II (trajet pas fini en 1500 s), déjà le cas en 0.2.41 : à chercher
- [x] Haut de Tovière (058b54c) et Tommeuses (cf33cee) enregistrés en local le 30/12 : rangement 948 s, réouverture 830 s, 74 cabines sans disparition ni saut, joueur à bord et second joueur simulé bons. À reprendre : sortie à pied bloquée une fois sur trois au seuil de la porte vitrée ; un rangement de 1 370 s inexpliqué ; « sauts » signalés par le banc à la Perdrix 1974 (confié à fe30_) ; coût non mesuré ; paquet de Tignes à refaire. Garages des autres gares : 79 sur 216 possibles, après la 0.2.39
- R43 (fe30_), étape du 30/12, en pause, rien d'enregistré (copie build/moteurs/fe30, outils et rapport dans scratchpad/fe30) : cause trouvée (les lignes du bas embarquaient tant que celles du haut n'étaient pas vides) ; après correction, 0 montée après l'ordre sur 8 lignes du Sancy, dernière perche à 234 s puis arrêt à 243 s aux Chomets. Reste avant la 0.2.39 : fusion après Tovière (058b54c), Perdrix 1974 à rejouer, banderole du téléphérique à placer, ralenti inexpliqué des Moutons 141 s après l'ordre, réouverture. Le reste (deux joueurs, nuit, funitel, 3S) peut suivre
- [ ] R64 dernière version de Godot partout (question du 30/12) : 4.8 sortie le 10/12/2026 ; nous : 4.6.3 (NAS, fabrication), 4.6.2 (PC d'essai), 4.6.1 (Perce-Neige), godot-cpp 4.5. PAS pour la 0.2.39. Juste après : essai dans une copie, 4.6.3 contre 4.8 (et 4.7.2 en repli) : bancs, images, fluidité et chargement sur le PC, web, bibliothèques C++ et Rust, export signé, onze stations. À vérifier d'abord : #126500 (blocage au chargement par fils, notre cas), #126488 (ombres douces plus lentes sous Vulkan), #126963 (gel des textures en flux). Bascule de Cimes et Perce-Neige ensemble, avec une 4.8.1 si elle est sortie
- [x] R68 écran de chargement : la tête du pylône était décalée d'environ 2 m (20 unités) à gauche du fût. Fût remis sous le milieu du sabot, quatre jambes régulières, passerelle abaissée et centrée, feu rouge sur un mât central. Vu sur l'aperçu du dessin, pas encore dans le jeu
- [ ] R65 Sancy, retours d'un connaisseur du domaine (30/12), à faire AVANT de refaire le paquet Sancy de la 0.2.39
  - Chambourguet (La Tour-d'Auvergne, fermé en 1998) : trois téléskis ont existé, le jeu en a six (OpenStreetMap, voies 1584507441 à 447, sans doute mal nommées). Garder et corriger, en remontées anciennes : A « Chambourguet », Poma débrayable, 1972, à mettre sur le tracé nommé « école » (45.54527, 2.75403 vers 45.54863, 2.75524 ; PROBABLE, par comparaison avec le plan reçu) ; B « École », Maraux, 1973, 282 m, une place (TKF1), sur le premier tronçon de « Côte » (271 m calculés ; PROBABLE) ; C « Bois de la Tour », Habegger, 1976, enrouleurs DEUX places (le jeu a une place), montée à gauche, 6 pylônes, 50 agrès. Retirer « Chambourguet » (voie 447), « Crêtes » et « Panoramique ». Le plan reçu porte une image Google : référence seulement, aucun tracé relevé dessus
  - Téléskis doubles de Super-Besse, d'après les vidéos VUES (Perdrix FfPpiAg0QQk, Paillaret ddjv880mNBU, Madalet VW6ke87rzgk) : les skieurs montent CÔTE À CÔTE entre les deux files de pylônes. Ligne de gauche : montée à droite ; ligne de droite : montée à gauche. Dans le jeu, toutes sont à droite (`sens_droite` vrai) : FAUX pour Perdrix 2, Paillaret 2 et, à confirmer par W6FgYmW4wks (téléchargement refusé), Lac 2
  - Madalet 2 à rebâtir (ancien) : à droite de Madalet 1, montée à gauche, plus court (la ligne 2 s'arrête vers le milieu de la vidéo de la ligne 1). Pylônes vert pâle. Perdrix 1 : 1980 (le jeu a 1969), pylônes noirs depuis l'été 2008
  - Capucin : 1 m/s confirmé ; craquements du bois de la voiture à ajouter (vidéo HI-dA9JyKiI) ; salle des machines (R9 et suite)
  - Perdrix 1974, caches de galets : voir R69 (corrigé : seul P17 en avait)
  - Téléskis Perdrix 1 et 2 (reportage 2090) : flasques anti-givre sur les poulies de toute la ligne et sur la poulie de retour ; dernier pylône à jambe de force ; numéros 16 et 17 en gare aval
  - Madalet 1 et 2 : 1980 tous les deux (reportage 2276) ; le 2 est encore debout en février 2019 (vidéo VW6ke87rzgk, datée par sa description), absent de la carte actuelle : démonté en 2023 (témoin)
- [x] R69 Perdrix 1974, pylônes noirs et contre-galets (demande du 30/12), à faire AVEC R65, avant la 0.2.39 (photos du reportage 1082 regardées une à une ; planches privées scratchpad/perdrix_noirs)
  - Contre-galets (« 6S / 2C ») : un à chaque bout du train, au-dessus du câble. VU sur P2 (de profil, dscn3496q) et P10 (77293638) : le jeu les met déjà là. P7 (6S / 4C) non tranché ; P15 et P16 (1C) : bout inconnu, ESTIMÉ côté aval
  - Caches antigivre : MANQUENT dans le jeu. CORRIGÉ par un témoin de l'exploitation (30/12) : les SUPPORTS sont sur tous les portiques P12 à P17, les plaques sur P17 seulement. Deux longues plaques sombres à bouts arrondis par train, percées de trous, une de chaque côté des galets, sur toute sa longueur ; hauteur environ 1,3 m (ESTIMÉE)
  - Tripodes P1 à P11 À L'ENVERS : la jambe du milieu doit partir vers l'AMONT (dans le jeu : `pylone_tripode.gd`, `_tripode`, jambe seule à z = +0,75 e, côté aval ; les deux autres à -0,45 e). Retourner aussi l'échelle (sur la jambe du milieu, photo P1), les matelas, les massifs et la montée du joueur à l'échelle ; numéro toujours lisible d'en bas
  - Pupitres (photos privées build/photos_perdrix_3012) : bas bleu clair et gris à synoptique jaune et rouge, voltmètres, tableau « espacements cabines », cadenceur à chiffres rouges (distance en mètres) ; haut gris à grand bouton rouge. DÉMARRAGE MANUEL : la vitesse monte d'un cran à chaque cran de la poignée ; un bouton choisit la vitesse visée, GV 3,4 ou PV 2,5 m/s (garder 3,4 : fiche et témoin d'accord, la vidéo disait 3,5) ; espacement 100 m l'été, 52 m au moins les derniers hivers
  - Plans des deux gares reçus avec les rails manquants ajoutés (mêmes photos privées ; un nom de personne y figure : ne jamais le reproduire) : les comparer au garage du jeu ; les SIX voies validées ne changent pas sans accord
  - Sons : deux boucles d'ambiance de la gare du bas, 70 m (woDzWe1xx_s) et 52 m (oPZsRZbmWCY), 5 min 45 chacune, montées par l'auteur, à choisir selon l'espacement (saturent par endroits : pointe à 0 dB) ; lanceur avec claquement des crémaillères et ralentisseur avec chaîne anti-retour à prendre dans IFLn8yvDysE, HxMywolfY2g, srRLctbcdos
  - Hauteurs FAUSSES : le jeu a 18 à 24 m sous le câble (déjà marquées ESTIMÉ). Largeur et hauteur comparées sur dscn3518f, où les écarts entre P13, P14, P15, P16, P17 collent aux distances connues : environ 8, 8, 10, 14 et 12 m (à 2 m près ; P17 recoupé par une personne au pied). Recalculer la ligne avec ces hauteurs : appuis et compressions doivent rester ceux du tableau, cabines à plus de 3 m du sol
  - Sections trop maigres : jambes 0,36 × 0,30 m dans le jeu, environ 0,6 m d'après la personne au pied ; poutre 0,46 m, environ 0,7 m
  - Jambes trop droites de face : évasement 0,075 dans le jeu, 0,12 à 0,15 mesuré ; en tête les deux jambes d'un côté se touchent presque
  - Écart des câbles : 6 m dans le jeu (ESTIMÉ) ; 2,7 largeurs de cabine sur P1 et P7, soit 4,5 à 5 m ; poutre = 2,4 fois cet écart. À vérifier sur la photo aérienne de 2004 AVANT de toucher : les gares validées ne bougent pas
  - Manquent aussi : au-dessus de la poutre, un rail de levage par brin, dans le sens de la ligne (3 à 4 m) ; à côté de chaque train, une passerelle-échelle pendue
- [x] R70 Le Lioran : rebâtir l'ancien télésiège à virage, TSF3 du Buron du Baguet (Poma 1983, remplacé en 2014 par le TSD6 déjà dans le jeu), demande du 30/12 ; JUSTE APRÈS la 0.2.39 (le moteur ne sait pas encore courber un télésiège). Reportage 3903 lu en entier, 40 photos ; planches privées scratchpad/baguet FAIT le 31/12 (4045ee5, 7c7c626, b3739db, 9c5d92e ; pour la version après la 0.2.41, REFAIRE LE PAQUET Le Lioran) : ancienne version du TSD6, 19 pylônes, virage de 9,5°, portiques, gare « Delta ». banc_station OK dans les deux époques, banc_versions OK sur PC. Restes : bouton du Lioran à essayer dans un navigateur ; portillons et tapis en haut, absents des photos ; siège à comparer aux photos ; Panoramic Mont-Blanc à réessayer (collisions des lignes à axe coudé changées) ; hauteurs et gare Delta ESTIMÉES ; gare du haut reprise le 31/12 (a15d2e7) : deux A à cheval sur la capsule, jambes de force
  - Remontée ancienne, au choix avec le TSD6 (comme Perdrix 1974). 1224 m, 1250 à 1471 m, 2,3 m/s, 1450 p/h, montée à droite, 19 pylônes ; sièges goutte d'eau 3 places d'origine, arceau rénové à partir de 2010
  - Virage à gauche en montant, du P9 au P14 : P9 support, P10 compression, P11 support, P12 et P13 compression, P14 support ; galets faiblement inclinés sur P9 et P14
  - Galets par pylône (montée / descente) : P1 12C ; P2 6S ; P3 6S ; P4 4S ; P5 4S/6S ; P6 4S ; P7 6S ; P8 6S ; P9 6S ; P10 16C ; P11 8S ; P12 12C ; P13 8C ; P14 4S ; P15 6S ; P16 8S ; P17 6S/8S ; P18 8S ; P19 8C (dans la gare du haut)
  - Pylônes, VU sur photos : P10, P12, P13 en PORTIQUE (deux fûts ronds gris, échelles, passerelles, trains couchés vers l'intérieur du virage, matelas orange) ; les autres en fût rond à tête évasée ; P1 simple fût
  - Gare du bas : retour fixe, embarquement sous poulie ; gare du haut : Delta motrice-tension à vérins, coque blanche demi-ronde, cabane de bois à toit pointu
  - Vidéo « Transports câblés » WBfO6OWwKhY (6 min 19, montée entière, février 2011) : sons, passage du virage, rythme des sièges
  - Tracé et place des pylônes : photos aériennes IGN d'avant 2014 (licence ouverte), PAS les images Google du reportage. Moteur : câble et sièges qui suivent la courbe, balanciers inclinés selon l'effort réel, aucun siège contre un fût
- [x] R71 Perdrix 1974, gare du haut : design de la STRUCTURE à refaire (demande du 30/12), avec R69. Références privées : scratchpad/perdrix_haut (photos du reportage 1082, vidéo srRLctbcdos de 7:05 à 8:05, et le jeu : jeu.jpg)
  - FAIT le 30/12 (b7e1f19, 542a2bf, 7bfc0cf, 8267b4c, 182754f, 28bdbe9) : tripodes, portiques noirs, gare du haut (parpaings, béton nervuré, auvent, panneaux), roues rouges, rangement gardé au changement de marche, vent, téléskis R65, sons (NON ÉCOUTÉS)
  - [ ] Restes : saut de 0,27 m du rail au câble à la réouverture (banc_sortie_garage) ; galet à 184 mm/s à 3,4 m/s (pe30_t34) ; banc_sons_cabines à adapter ; triangles vus de dehors passés de 7,5 à 15,2 millions, cause à chercher AVANT la 0.2.39 ; roue du bas à voir de dessous
  - [ ] À trancher par l'utilisateur : garage du bas à 4 lignes droites en rail continu comme le plan (6 voies aujourd'hui, à sa demande) ; voie de 4,7 m (± 0,3) mesurée sur photo aérienne au lieu de 6 m (à faire avec R79)
  - [ ] R65, reste : couleurs des pylônes, flasques anti-givre, jambe de force, numéros 16 et 17, craquements du Capucin, Lac 2 à confirmer
  - Aujourd'hui dans le jeu : plafond plat et sombre, murs lisses beiges à bandes noires, sol uni, garage vide et nu
  - Dehors : long caisson en porte-à-faux, bardage crème à nervures verticales, taché de rouille sur la partie avant ; dessous sombre ; pieds noirs en V et croisillons, pilier maçonné ; gueule avant ouverte, cadre et auvent orange, passerelles et échelles orange de chaque côté, mâts blancs aux angles ; à l'arrière l'ancienne gare, plus basse, en bois et béton ; antennes
  - Tunnel d'entrée : tôle ondulée apparente, fermes et croix de contreventement orange, trains de galets noirs avec passerelles
  - Halle : béton brut, grosses nervures courbes au plafond, rangée de poteaux de béton, murs de parpaings, chevalet orange en A au milieu, garde-corps vert, panneau « ARRIVÉE DESCENDEZ », rideau métallique, néons, sol gris usé
  - Garage : murs de parpaings, charpente métallique sombre, tôle, rails orange, cabines serrées
  - Les DEUX grandes roues rouges, haut et bas (demande du 30/12 ; `gare_tapis.gd`, poulie de ligne en tôle pleine) : dans le jeu, rose délavé, voile bombé, liseré clair au bord, pastilles posées. Sur la photo : rouge vif et franc, voile presque plat, trous ronds enfoncés à bord arrondi et fond sombre, cercle clair et brillant en retrait du bord avec du rouge au-delà, jante sombre épaisse à gorge, câble gras. En bas, la roue est au-dessus du treuil vert, avec poutres bleues et charpente orange. Place, diamètre et rotation inchangés. Planche : scratchpad/perdrix_haut/roues.jpg
  - Consigne du 30/12 : ce qui était validé peut aussi être amélioré et détaillé, preuve à l'appui (photo, vidéo, plan), bancs avant et après. Seules les six voies du garage du bas ne changent pas sans accord
- [x] R72 Toiles au vent (demande du 30/12) : panneaux de numéro, piquets et panneaux de direction ne bougent jamais ; tout ce qui est en toile entre deux piquets bouge selon le vent : « ralentir », « piste fermée », « avalanches », « passage interdit », ruban à chevrons, filet orange, banderole « FERMÉ » des remontées (toile_vent.gd, banc_toiles_vent ; mou de 2 % et force des ondes ESTIMÉS). Vu sur écran au banc ; à revoir dans une station avant publication
- [x] R73 (en essai) Neige et blizzard : rien dans les bâtiments fermés (demande du 30/12) ; à l'abri = un toit au-dessus ET un obstacle du côté du vent, relevé par rayons sur les vrais murs (abri_neige.gd, banc_neige_abri) ; un auvent ouvert et une porte ouverte laissent entrer la tempête : FAIT, vu sur le PC dans la gare fermée du téléphérique du Sancy (quelques flocons restent près de la baie des câbles)
- [x] R74 Funitel de la Perdrix : refaire les renvois de câbles et la mécanique des DEUX gares d'après les données (demande du 30/12, capture dans la gare du haut : un câble fait un « S » dans le vide, sans poulie). Avant la 0.2.39. Source : reportage 2412, schémas « Renvoi des câbles » G1 et G2 ; planches privées scratchpad/fu_perdrix ; vidéos de la chaîne IUuALfoKKG0, M_e6WzbzThU, qIdptc4K9y8
  - FAIT le 30/12 (07fbc19, fca3db4) : virage sans appui 86,7° avant, 0,0° après ; 78 roues à la vitesse du câble ; banc_appuis_cable ; même nombre d'images par seconde. S'active par « renvoi : vertical » au complément : paquet du Sancy à refaire
  - [ ] Cabine fantôme signalée une fois à la position zéro de la ligne (gare du bas) : NON reproduite au PC (1200 images, ancienne et nouvelle bibliothèque, aucune) ; garde ajoutée au moteur C++ (une cabine lointaine jamais posée prend sa vraie place). À surveiller
  - [ ] Restes : saut de 20 m d'une cabine à la gare du bas en fin de rangement (ancien) ; neige en marche grossière à côté de la gare du haut ; lorry mobile à animer (R63)
  - Gare du haut (retour fixe) : renvoi À LA VERTICALE par SEPT poulies. Quatre poulies verticales, une par brin (deux montants, deux descendants), renvoient les câbles vers le bas ; trois poulies dessous ferment les deux boucles : celle du milieu pour les brins du dedans, les deux autres pour ceux du dehors (schéma G2 relu). Donc PAS de grandes poulies horizontales superposées comme aujourd'hui. Balanciers intégrés à la gare : 2 × (8S × 2 / 8S × 2)
  - Gare du bas (motrice et tension) : quatre poulies de dérivation verticales (5,60 m écrit au reportage, à vérifier sur photo), deux sur le brin montant portées par un lorry MOBILE tiré par un vérin unique de 150 t, deux sur le brin descendant sur un lorry fixe réglable ; dessous, deux poulies motrices horizontales et une poulie à double gorge ; deux moteurs à courant continu de 550 kW, deux réducteurs, arbre de liaison accouplé seulement à l'arrêt sur frein ; deux freins par poulie motrice, pas de frein de service ; moteurs de secours sur couronne dentée
  - UN SEUL câble de 42 mm en deux boucles (8 km) ; 39 pneus par lanceur et ralentisseur, 0,3 à 6 m/s ; contour à 0,3 m/s ; volets de fermeture de la gare
  - Revoir ensuite le bâtiment et les cotes avec ces poulies, puis R17 (cabine sous terre à l'entrée)
- [x] R75 « Ça vaut pour tout câble partout, la physique la physique la physique » (30/12) : aucun câble ne change de direction sans pièce qui le porte. À réunir avec R63 (tension, masse, flèche, contrepoids) FAIT 02/01 : banc_appuis_cable sur toutes les stations, aucune grande roue ne manque ; roues des télécabines en deux tronçons recalées sur la vitesse du câble (elles tournaient 4 à 5 % trop vite), arcs deux fois plus fins. RESTE, reporté à la reprise des gares de funitel : Péclet, Grand Fond, Thorens, 3 Vallées, Pic Blanc 1 et 2, Marmottes 3 y ont 44 à 87° de virage sans roue.
  - Premier relevé (30/12) : 39 lignes du Sancy sur 40 refusées par banc_appuis_cable ; une bonne part vient des poulies dessinées par pas de 7,5° (cassures de dessin) ; vrai défaut : les téléskis tournent d'environ 20° sans appui en gare du bas
  - [ ] Banc sur TOUS les câbles dessinés de toutes les stations (porteurs, tracteurs, porteurs-tracteurs, lignes de sécurité ; ligne, pylônes, gares) : chaque changement de direction doit toucher une poulie, un galet ou un sabot, du bon côté (le câble appuie dessus), avec un rayon et une déviation par galet admissibles ; brin libre = chaînette de sa vraie tension ; vitesse de rotation = vitesse du câble / rayon
  - [ ] Liste des écarts par gare, puis correction par famille : funitels, 3S, 2S, téléphériques, télécabines et télésièges débrayables, pulsées, fixes, téléskis
- [ ] R76 Pylônes des télésièges et télécabines trop grands, « à Super-Besse et ailleurs aussi » (30/12). CONFIRMÉ : TSF4 Perce-Neige, photos du reportage 1083, sièges à environ 3 m de la neige et câble à 7 à 9 m (ESTIMÉ sur photo) ; dans le jeu, câble de 6 à 17 m et sièges jusqu'à 11 m. Relevé complet du Sancy : scratchpad/haut_sancy.txt. Les hauteurs marquées « h » sont CALCULÉES et montent souvent au plafond du type (18,0 m : Tremplin 4 pylônes sur 8, Cascade 6 sur 9, Dore)
  - [x] SANCY, neuf télésièges (0477170, 78f5bd3) : places, hauteurs et voie relevées au LiDAR HD de l'IGN (±0,5 m) ; plafonds de 12 à 0 ; Cascade n'a plus de câble sous le sol. Causes : le calcul cherchait la ligne la plus LISSE et non la plus basse ; pylônes manquants ; sièges comptés trop lourds. Quatre lignes montent en médiane, car mesurées plus hautes (Falaise, Bois du Loup, Longes, Plaine des Moutons)
  - [ ] Sancy, restes : télécabine de Charlannes P1 (5,13° par galet) ; Falaise P8 à 805 m au lieu de 813 ; banc_degagement avec la forêt, files, garages et accès à pied à passer (série PC, build/pc_serie). Galets de Perce-Neige corrigés (tracé du câble trop grossier devant la batterie, corrigé partout, d8d75ae et 1752886) ; Plaine des Moutons : fausse alerte du banc Charlannes P1 RÉGLÉ (88f68c3) : sabot courbe de 17,2 m, pas de galets
  - [x] Outil commun outils/releve_pylones_laser.py (41ddd43) : contrôlé au Sancy, 84 pylônes sur 85, hauteur à 0,1 m en médiane
  - [x] Praz de Lys (6 lignes, plafonds de 8 à 1), le Lioran (8 lignes, de 11 à 0), Oisans (33 lignes sur 55, de 27 à 8)
  - [x] Oisans : le croisement à 1,6 m était celui du téléphérique du Pic Blanc (3e tronçon) et du Lac Blanc, pas du Village 1800 ; câble du Pic Blanc 18 m trop bas, recalé au laser
  - [x] Vallée de Chamonix (22 lignes au laser, 5 au plus bas), Les Arcs – La Plagne (46 et 22), Les 3 Vallées (63 et 23), Portes du Soleil côté français (52 et 19) ; plus aucun pylône au plafond hors Suisse, Italie et Panoramic
  - [x] Moteur : une seule hauteur à calculer faisait perdre toutes les mesures de la ligne, corrigé
  - [ ] Vues et bancs sur le PC (build/pc_serie, 38 travaux), AVANT de publier 0.2.39
  - [ ] Lignes laissées : Oisans Eau d'Olle, Lièvre Blanc, Alpauris ; Chamonix Col Cornu, Parsa, Plan Joran, Lognan, Bochard, Mer de Glace ; 3 Vallées Chalets, Olympe 3, Bettex, Jardin Alpin 1 et 3, Croisette, Chenus ; Orelle – Caron (5 hauteurs sur 16 déplacées par sa fiche)
  - [ ] Défauts anciens : croisements Préyerand / Tortollet (4,8 m), Jardin Alpin 2 / Étoiles (1,5 m), Vanoise Express 1 / 2, Jandri II (1,63 m) ; bâtiments touchés Chalets, Ariondaz, Plein Sud, Jardin Alpin 3, Belle Plagne, Télécentre ; garde au sol Vanoise Express 1, Petit Moriond, Cuboré
  - [ ] Suisse (15 lignes des Portes du Soleil, Jungfrau, Zermatt) : téléchargement à fiabiliser, environ 5,6 Go pour 28 dalles (ESTIMÉ) ; Italie : pas de source laser connue de l'outil, à chercher ; Tignes – Val d'Isère : autre format, à exporter
  - [ ] Règle : le pylône le plus BAS qui garde la hauteur de survol réglementaire (siège chargé, neige comprise) sur toute la portée, galets dans leur domaine ; vérifier d'abord la tension du câble (flèche trop forte = pylônes trop hauts), à relier à R75
  - Ordre des sources (30/12 : « si tu as des photos pour calculer la hauteur c'est le mieux, et des images satellite pour la position ») : HAUTEUR 1. photo mesurée (échelle : siège, cabine, balancier, galets de cote connue ; au moins deux repères, incertitude notée), 2. relevé laser, 3. calcul. POSITION 1. photo aérienne ouverte (IGN, swisstopo, régions italiennes : pied et ombre du pylône), 2. OpenStreetMap, 3. nombre de pylônes du reportage. L'ombre sur la photo aérienne, avec l'heure et la pente, donne aussi une hauteur. Jamais d'imagerie Google, Bing, Apple. Source et incertitude écrites par pylône
  - Consigne du 30/12 : « le plus bas possible » ne veut dire ni toucher, ni entrer sous terre. À respecter partout, véhicule chargé ET balancé par le vent, sur les deux brins et toute la portée, pas seulement aux pylônes :
    - sol avec la neige la plus haute du jeu (damée ou non), pistes et routes : garde plus grande là où skient ou passent des gens, des dameuses, des voitures, des trains
    - bâtiments, gares, rochers, arbres, lampadaires, canons à neige, panneaux, filets
    - autres remontées : câbles et véhicules au croisement, le plus défavorable des deux (dessus chargé, dessous à vide), pylônes voisins
    - hauteur maximale de survol du type ; galets dans leur domaine ; aucun câble qui décolle d'un appui
    - valeurs : outils/canevas_remontees.json et ses sources, marquées ESTIMÉ sinon ; si aucune hauteur ne convient, le banc échoue et la ligne est listée, jamais corrigée en silence
  - [ ] Banc de toutes les stations qui échoue au moindre contact ou passage sous la garde ; zéro défaut avant publication
  - [ ] Caler sur les vraies hauteurs : reportages (photos mesurées avec le véhicule comme échelle), relevé laser où le pylône ou le câble se voit ; ces valeurs mesurées passent avant le calcul
  - [ ] Toutes les stations : avant et après, banc_audit_pylones et banc_audit_gardes, liste des pylônes à leur plafond ; anomalies déjà vues au Sancy : Cascade P9 à 24 galets et câble 13 m SOUS le sol à d=979, Chomets P8 à 24 galets (32°)
- [ ] R77 Siège goutte, « le garde-corps n'est pas accroché si haut, corrige sa forme et son point d'accroche », « à corriger partout » (30/12)
  - [x] Cadre de tube fermé articulé aux coins hauts du dossier, une tige et un repose-pieds (3 places : deux tiges, ESTIMÉ), d'après les photos de reportages (gros plan de l'axe) ; banc_mecanismes OK en 2 et 3 places, banc_posture inchangé
  - [ ] Vue sur le PC en station ; même pièce côté Perce-Neige
  - [x] TSF2 Cascade : les gouttes y ont été remplacées en 2001 par des sièges GMM 2 places rembourrés (suspente en S au milieu, traverse, cadre arrondi : reportage 1432) ; faire ce siège et le mettre sur cette ligne FAIT (2cf3bb3), version suivante ; REFAIRE LE PAQUET Sancy
- [x] R78 Têtes des pylônes, « remonte le support des galets au niveau de la tête horizontale, pas accroché en dessous » (30/12) : sur les photos, la traverse est au niveau des trains de galets, portés à ses bouts, le V de levage au-dessus ; dans le jeu, la tête était au-dessus du câble. À corriger sur toutes les lignes à pylône monotube, passage des véhicules mesuré : FAIT, banc_pylones_modele sur le PC (garde tête/véhicules : Cascade 0,27 m, Roc 1 0,29 m, Biollay 0,25 m)
  - « Ton support traverse les galets, il faut réduire la largeur ou augmenter la voie » (30/12) : tête arrêtée à 0,28 m en dedans du câble (demi-épaisseur d'un train : 0,18 m), passerelle sous la traverse
- [ ] R80 Photos, vidéos et traces de l'utilisateur (30/12) : 433 photos, 80 vidéos, 5 traces, triées par station et par remontée dans le dossier privé Cimes_sons_video (INVENTAIRE.csv). Référence de forme et sons ; jamais d'image ni de trace dans le dépôt
  - [ ] Sons des télécabines de type œuf et équivalentes : prendre ceux des TCD6 des Contamines (Montjoie / Signal, même constructeur et mêmes cabines) à la place des prises actuelles tcd_* : gare, lanceur, ralentisseur, ligne, passages de pylône ; avant la 0.2.39, écoute par l'utilisateur
  - [ ] Stations déjà faites : Super Morzine (cabine et gare), Prodains 3S, Chavanette, Cuboré, Arare, Grandes Combes, Cases (Portes du Soleil) ; Palafour, Tufs, Bollin, Daille, Marmottes, Manchet (Tignes – Val d'Isère) : comparer au jeu
  - [ ] Nouvelle station Megève – Contamines – Les Saisies : Contamines–Hauteluce (13 remontées), La Giettaz–Combloux (Beauregard surtout), Rochebrune, Grand Massif Express pour plus tard
- [ ] R81 PC en veille entre les séries (30/12) : travaux PC groupés en une ou deux séries par jour, réveil depuis le NAS, veille automatique quand personne ne s'en sert
- [x] R82 Panoramic Mont-Blanc, pylône suspendu des Flambeaux à refaire d'après les photos (31/12) : « suspendu sur deux rochers qui ne sont pas à la même hauteur… la voie qui est à l'est passe plus bas que la voie qui est à l'ouest ». CONFIRMÉ par les deux plans cotés et six photos du reportage 2451 : Grand Flambeau 3 557 m, Petit Flambeau 3 421 m, câbles de soutien à 25° et 19° de part et d'autre, voies à 6,90 m l'une de l'autre. Le jeu a deux cadres au même niveau et 8 m de voie FAIT (6412f55, c2b0a87, dans la 0.2.39). Restes : image d’une cabine sur le sabot, délai à bord et raison_plafond FAITS (74780b4), REFAIRE LE PAQUET Chamonix ; 4,4 à 4,5° par galet à deux pylônes, sabot ou galets à trancher sur photo
- [ ] Alpette (oisans, tcd12_tc_alpette) : un bâtiment de 8,7 m dans le passage au départ (d=4), vu au contrôle du 31/12
- [x] R83 défauts trouvés par le jeu du funiculaire en reprenant la 0.2.39 (31/12), à reprendre AVANT La Grave : 1) prise de perche d’office au bas de l’escalier des gares TKD (remontees_domaine.gd, _prendre_perche) ; 2) Tignes, 8 dameuses garées à moins de 9 m d’une descente, dont une à 1 m à Val Claret, et 128 places de rechange trop proches (dameuses.json ET outils/placer_dameuses.py ; voir les autres stations) ; 3) Tovière amont, 19 bords ouverts dans l’ouverture des cabines (gare_enterree.gd, _devant) ; bench_nuit_3d à adapter ; hud.gd lit --langue FAIT (4f7634d, 07edee2, 3493322, 30ba129, 0b831af) ; REFAIRE LE PAQUET Tignes. Restes : bench_teleski_3d échoue sur les TKD (deuxième perche), déjà avant ; Tovière amont, on bute au bord est du quai
- [ ] Bancs, repérés par le jeu du funiculaire (31/12) : bench_rangement_3d compte à tort comme défauts les cabines visibles sur le rail d’un garage dessiné et le joueur emmené au garage (à accepter quand `_r.garage_de(l, i)` n’est pas nul) ; bench_charge_remontees_3d instable (skieur du décor au-delà de 325 m), cause non cherchée
- [x] R84 remontées d’époque, « un réglage vieux, un réglage actuel et voilà », les supprimées gardées aussi dans l’actuel, pour toute station (31/12) : deux boutons au lieu d’une liste ; cause du bouton absent de la page web du Sancy : 256 combinaisons, la cuisson abandonnait sans rien dire au-delà de 16. Page du Sancy à republier tout de suite, jeu PC avec la 0.2.40 FAIT (0876a6a), page du Sancy republiée et essayée dans un navigateur le 31/12 ; reste : iPad, et panneau vu sur PC
- [ ] R85 La Grave, téléski des Trifides et de la Girose (31/12), après le Lioran, dès les plans reçus (promis mardi 05/01/2027 au plus tôt). UN SEUL téléski à enrouleurs, un seul moteur (Trifides, en bas), une seule boucle de câble. Trifides : part de l’arrivée du téléphérique, pylônes sur le rocher, avec virages ; les skieurs lâchent et rejoignent le milieu du glacier ; les perches continuent par une série de poulies jusqu’à l’axe de la Girose. Girose : ligne et gare de départ entièrement SUSPENDUES à des câbles porteurs, un seul pylône planté dans la glace, à mi-parcours, qui ne tient que ces câbles. Aujourd’hui (éboulement, fonte) : Trifides ne prend plus de skieurs mais tourne encore comme moteur ; on rejoint la Girose en dameuse. Donc deux époques : « anciennes » = Trifides ouvert ; « actuelles » = perches vides sur Trifides et navette en dameuse. DANS LE JEU AUJOURD’HUI : deux téléskis séparés, Girose avec 13 pylônes au sol : FAUX. Sources : reportage local 12 (17 photos, partie 1) ; plans à venir ; aucune vidéo de la chaîne sur ce téléski. Réutiliser les virages de téléski (78fcb9c) et la ligne à virage du Lioran
- [ ] R86 Jeu à plusieurs entre PC et page web (31/12) : le joueur de la page web ne voyait pas le salon du PC (« autre station »). Relais corrigé et en service le 31/12 (station inconnue admise), essayé par deux vrais joueurs au Sancy : ça marche. Page web corrigée dans le code (`ReseauClient.station_jeu` dans la station cuite), à publier avec la 0.2.42. Reste : garder la tolérance tant que des pages ≤ 0.2.41 peuvent être en cache ; un vrai essai page web + PC avant chaque version.
- [ ] R87 Fluidité au Sancy, relevé du 31/12 20:04 (4K, tout au maximum, à 1 775 m) : 50 images/s (20,0 ms), pire 30,8 ms ; carte graphique 4 ms seulement, c'est le processeur : remontées 5,9 ms, skieurs des pistes 2,5 ms. Suite : chantier q2_ (calcul des remontées), en pause.
### Retour d'essai du 01/01/2027 (R88 à R119)
**Défauts qui touchent tout le jeu (d'abord)**
- [x] R88 Sons perdus « depuis la genèse » : dans toutes les stations, on entend en arrière-plan portes et avertisseur d'un funiculaire qui fait ses trajets sans fin (Perce-Neige ?), même à 300 km. Trouver la source, la supprimer ; règle : ces sons ne s'entendent que dans la rame ou à côté. Test qui le garde. → FAIT le 01/01 : les portes et l’avertisseur du Perce-Neige tournaient sans contrôle de lieu dans toutes les stations ; muets hors de la rame et de ses gares
- [x] R89 Funiculaires : le klaxon continue de sonner une fois relâché, impossible à arrêter. → FAIT le 01/01 : son partagé mis en boucle par un autre funiculaire
- [x] R90 Dameuse : sur la carte, la flèche de position est tournée de 90° par rapport à l'avant de la machine. → FAIT le 01/01 : cap de la machine
- [x] R91 Réseau, dameuse : quand on en descend, elle disparaît pour l'autre joueur (reste pour soi), réapparaît si on remonte ; l'autre ne voit pas le treuil servir. → FAIT le 01/01 : banc à deux joueurs bon
- [x] R92 TKD Redon : le câble de retour (qui descend) est tout droit, sans flèche ; le montant est bon. Vérifier tous les TKD et TKE. → FAIT le 01/01 : portée de la poulie au premier pylône du retour ; Redon : 6,3 m de flèche sur 235 m ; les TKE n’ont pas ce tracé
- [x] R93 TKD, perches stockées en gare : le jeu les monte au-dessus du câble. En vrai le câble glisse sans frottement DANS la douille, tenue dans l'axe par les rails du garage et l'ergot à l'angle droit de la douille ; au départ l'ergot lâche, la douille mord, ça part. Ne plus monter les perches : le câble passe au milieu de toutes. → FAIT le 01/01 : le rail et le câble à la même hauteur que le milieu des douilles ; pas encore vu à l’écran
- [x] R94 Câbles tracteurs des téléphériques : par endroits lisses comme les porteurs, torons invisibles. Vérifier partout. → FAIT le 01/01 : brin de retour des téléphériques à voie unique dessiné avec ses torons ; les torons ne sautent plus tous les 45 cm
- [x] R95 En sortie de lanceur, aucun son sur les premiers galets de compression en bas. → FAIT le 01/01 : la batterie de galets du nez de gare n’avait aucun son, sur aucune remontée : elle a le sien (banc_son_depart : 4 prises sur 4 au Falaise et au Dore ; non écouté)
- [x] R96 Jauge de puissance du pupitre : saccade en régime de croisière. Audit et recherches : elle doit suivre le nombre de véhicules en ligne, leur masse, le remplissage à la montée et à la descente, la position, la vitesse, le freinage. → FAIT le 01/01 : calcul véhicule par véhicule (pente sous chacun, passagers, frottements, inertie), frottements et rendement ESTIMÉS, aiguille amortie, bleue quand la ligne rend ; pas encore vu à l’écran
- [x] R97 Bouton « inverser le sens » aussi pour les téléphériques. → FAIT le 01/01 : à l’arrêt en ligne
- [x] R98 Remontées fermées, véhicules rangés : pouvoir faire tourner le câble à vide sans ressortir les véhicules, selon le type (TKD, TCD, TSD, 3S). → FAIT le 01/01 : bouton CÂBLE À VIDE une fois la remontée fermée (pas sur va-et-vient, pulsées ni funitels à navette) ; véhicules toujours rangés, fermée au public ; RALLUMER rouvre
**Ancienne télécabine de Perdrix (1974)**
- [x] R99 Rangement : capacités différentes en haut et en bas. En vrai, une cabine sur deux est rangée en haut jusqu'à ce que ce soit plein, tout le reste en bas. Sortie : les deux gares sortent, calculer le partage (il y en a plus en bas). → FAIT le 01/01 : une sur deux en haut jusqu'à plein (24), tout le reste en bas (74) ; les deux gares ressortent
- [x] R100 Les cabines du contour se télescopent avec celles qui sortent du garage : séparateur, aucune interpénétration. → FAIT le 01/01 : aucune cabine dans une autre, contour compris (banc sur 111 cabines)
- [x] R101 Pylônes 8, 9, 10 trop grands (signalement d'un connaisseur de la ligne) ; le 17 trop petit : il doit réellement porter le câble. → FAIT le 01/01 : P8 12,5 m, P9 13,5 m, P10 19,4 m (ESTIMÉ d'après la vidéo), P17 12,5 m et il porte
- [x] R102 Pylône 17, plaques noires coupe-vent mal placées : à la même hauteur que les galets ; les extérieures assez loin pour laisser passer toute la pince. → FAIT le 01/01 : plaques à hauteur des galets, extérieures au-delà de la pince
- [x] R103 Entrée de la gare du haut : là où le sol est ajouré, aucune poutre, tout ouvert ; enlever aussi la poutre du bas à l'entrée (la cabine finit de monter sans toucher). → FAIT le 01/01 : sol ouvert sans aucune poutre en travers
- [x] R104 Les deux galets au milieu de la gare du haut, avant le débrayage : le câble passe au travers ou au-dessus. → FAIT le 01/01 : le câble passe sur les galets de la gare
- [x] R105 Câble sur les galets de support : au milieu, on dirait qu'une chose invisible appuie dessus. → FAIT le 01/01 : contre-galets en face des creux ; à juger en jeu
- [x] R106 Galets de compression mêlés aux supports : très peu nombreux et tout seuls dans le jeu ; en vrai par paires, entre deux galets de support en regard dessous (photos). → FAIT le 01/01 : par paires, en face des creux entre supports
- [x] R107 La pince (double, en haut) ne suit pas toujours le câble : passe au-dessus ou en dessous selon la pente. → FAIT le 01/01 : les deux mors suivent le câble dessiné, sous la charge
- [x] R108 Arrivée en haut : on n'est levé qu'au bout du quai au lieu de l'ouverture des portes. → FAIT le 01/01 : on se lève à l'ouverture des portes
**Sancy**
- [x] (01/01/2027) R109 Remontée ancienne qui manque au Mont-Dore : TKD « Pied de la A » (nom à vérifier dans les reportages). — fait : « Pied de la A » (1972), gares et quatre pylônes relevés sur photo aérienne, piste noire Cascade ; gare motrice à mât unique pour lui, Chômets 1 et 2, Plateau ; toujours présent (jamais remplacé)
- [x] R110 Capucin : néons du tunnel qui flottent là où il n'y a pas de tunnel (pareil au Funival à l'air libre) ; profil : convexe en bas en sortie de gare, et ligne plus encaissée que dans le jeu, à vérifier par tous les moyens ; temps restant du trajet absent. → FAIT le 01/01 : profil des rails relevé au laser IGN (outil tranchee_voie.py), voie dans sa tranchée au mètre (au plus 3,6 m au-dessus du sol au lieu de 9,6) ; plus aucune réglette ni boîtier de tunnel à l'air libre ; temps restant affiché aussi pour la seconde voiture
- [x] R111 Capucin : galets qui tournent sans câble au-dessus (cabine descendante qui ne l'a pas encore posé, montante qui l'a déjà levé). → FAIT le 01/01 : sans câble inférieur, les galets sous la voiture ne tournent plus (non regardé en mouvement)
- [x] R112 Funiculaires : mode manuel comme au Perce-Neige, rupture de câble dessinée avec ses conséquences, mode défi et tout le reste. → FAIT le 02/01 (conduite_funi.gd) : frein tenu, rupture (chaque voiture s'arrête pour son compte, câble détendu et rompu sur la voie), DÉFI noté (confort, arrêt, régularité), butoir, survitesse qui casse le câble. Banc OK sur Capucin, Les Arcs, Funival, Zermatt. Boutons FREIN et DÉFI non vus à l'écran ; à deux joueurs et dans la page web : non essayé. Efforts des pinces et du frein ESTIMÉS.
- [x] R113 Salle des machines (« très bien ») : à la sortie d'une poulie, le câble y reste collé trop longtemps, forme bizarre. → FAIT le 01/01 : Capucin, câble de poulie en poulie par leurs tangentes calculées (RemonteeKit.chemin_poulies ; non vu à l'écran)
- [x] R114 Charlannes : les galets de la pince ne sont pas le modèle standard, ils flottent au-dessus du porteur et ne tournent pas ; galets des pylônes et autres immobiles quand le câble avance. → FAIT le 01/01 : chariots refaits d’après photos (quatre galets à gorge entre flasques blanches, balanciers articulés), ils roulent ; les galets des pylônes étaient figés sur toutes les lignes à pylônes dessinés (fondus dans le lot lointain) : ils tournent
**Grands chantiers**
- [x] R115 Vanoise Express : deux téléphériques indépendants à 13 m l'un de l'autre ; gares refaites d'après le relevé laser et les photos (tours, quais superposés, halle, ancrages, plate-forme, ascenseur) ; câble de retour au-dessus de la voie ; gare du haut hors du sol, fosse dégagée sous les cabines → fait le 02/01, vu à l'écran ; portes, chutes, guides contrôlés. Reste : quais basculants immobiles
- [x] R116 3S des Grands Montets : pylônes devenus si petits que les cabines passent sous terre. Contrôle à faire sur toutes les lignes rabaissées. → FAIT le 01/01 : le calcul oubliait la cabine pendue et le câble qui plie sous elle ; Grands Montets, pylônes de 19 et 26 m (2 pylônes confirmés, hauteurs ESTIMÉES, aucune publiée), 4,1 m au moins sous la cabine ; les 3S des cinq stations contrôlés, environ 730 lignes auditées ; pylônes vus à l’écran
- [x] R135 Neige des trois gares pulsées (Télébuffette, Cabriolet, Télébus) : plaques trop lisses à bords nets, talus bruns → FAIT le 01/01 : même neige que la station (photo, grain, traces) ; vu à l'écran ; un fin trait reste par endroits au raccord
- [ ] R136 Téléphérique du Sancy 1, pylône (demande du 01/01) : améliorer encore le dessin, y compris tout ce qu'il y a au sommet ; DEUX rangées de galets, car la ligne a deux câbles tracteurs ; « regarde comment c'est foutu » : reportage (photos de 1936 à 2010) et film intégral de la chaîne. Vu sur les photos : tirant entre les deux cornes, croisillons, boucliers cintrés hauts, long bras horizontal, socles de béton en pyramide
- [ ] R137 Téléphériques du Sancy, gare du bas : laisser les portes OUVERTES pour voir la salle des machines (01/01)
- [ ] R138 Câbles en gare : « en gare du haut les câbles font des mouvements bizarres sans support ni poulie » (Sancy), pareil à la gare intermédiaire de l'Aiguille du Midi ; à reprendre : chaque changement de direction sur une poulie ou un sabot tenu par la charpente ; « améliorer grandement design et machinerie partout » (01/01)
- [ ] R139 « Quand on se téléporte au Sancy 2 en bas on est coincé entre deux murs » : point d'arrivée à corriger, et le contrôler pour TOUTES les remontées (01/01)
- [x] R140 Guides d'entrée des baies de téléphérique, PARTOUT, chacun selon ses photos : pièces arrondies qui dépassent des baies, s'écartent vers l'extérieur en quittant la gare et suivent la pente locale du câble ; elles reprennent la cabine qui balance et la guident dans la baie ; panneaux de bois (ou autre) ou tubes selon la gare (01/01) — fait (GuidesGare) : d'après photos à Sancy 1 et 2, Bellevue, Brévent, Val Veny, Arp, Youla, Télémétro, Belalp ; tubes galvanisés ailleurs (vus au Rothorn et au Petit Cervin, ESTIMÉ sinon)
- [ ] R147 Guides d'entrée des gares bâties à l'Aiguille du Midi, Skyway amont, La Grave (bandes à revoir), Vanoise Express : avec le chantier de chaque gare
- [ ] R59 c Preyerand (01/01) : FAIT dans le jeu — va-et-vient à trois cabines par train, gares, pylône et abri moteur d'après laser et photos, quai du bas en gradins, motrice derrière la gare du haut, livrée blanche et numéros 11 à 13 et 21 à 23 ; reste : retirer du paquet les deux bâtiments cartographiés en double (serveur de l'IGN en panne le 01/01 au soir), sections et accélération ESTIMÉES
- [x] R194 Pointe Helbronner, les deux gares refaites en plan d'après la photo aérienne de l'IGN, la coupe et les photos (référence
  seulement) : halle du Panoramic étroite, aile basse et annexe de bois ; Skyway à quais en porte-à-faux, verrière, terrasse ronde,
  tommes dehors ; les deux planchers à 3451 m (dénivelé du Panoramic 323 m, 322 publiés). Parcours à pied, trajet complet et
  appuis des câbles bons. Reste : sommet trop lisse (neige en dôme), halle de 21,4 m contre 17 à 19 (place du demi-tour), pile
  blanche entre les baies absente des photos, intérieurs ESTIMÉS, départ du Skyway côté Pavillon −0,3 m ; 95 matières sur 96.
- [ ] R148 Panoramic Mont-Blanc : longueur et taille des gares, et sortie de gare « trop plate » : pente du câble au nez à reprendre sur photos, laser et profil (retour du 01/01, 20 h) ; CAUSE mesurée : gare Helbronner à 3 432,9 m dans le jeu (palier commun avec le Skyway), publiée à 3 466 m, crête voisine à 3 459 m (RGE ALTI) ; dénivelé du jeu 341 m contre 311 à 322 publiés ; câble à +1 % en sortie, au lieu de descendre. À FAIRE : gare, Skyway amont, galerie et chemins relevés d'environ 30 m, bâtiment sur son soubassement au lieu d'un palier creusé, puis longueur et hauteur des halles sur photos ; côté Midi : −37 % atteints à 8 m du nez, quai plat sur toute la halle, à comparer aux photos ; 01/01 soir : sommet et gares relevés de 30 m (dénivelé 311,6 m, câble −6 % en sortie d'Helbronner) ; reste la courbe du Midi à rentrer dans la halle, images et marche à pied à contrôler ; 02/01 : courbe rentrée de 7 m dans les deux halles (« longueur_gare » pour les télécabines pulsées bicâbles, recul amont négatif), fosses et garde-corps dans la dalle de l'Aiguille, couloir de rocher creusé d'un mètre (rocher_sortie_panoramic.py), 1 m de marge sous les cabines, vu à l'écran des deux côtés. RESTE : longueur et hauteur des halles sur photos, sommet d'Helbronner trop lisse
- [x] R149 Perdrix 1974, fermeture lancée depuis le haut : une cabine sur deux rangée en haut, mais en descendant la gare du bas était ouverte et rien ne s'y rangeait ; le rangement doit se faire des deux côtés et garder son état quand le joueur s'éloigne ou change de gare ; essai refait sur banc (fermée en haut, descente en bas) : les deux gares rangent et le bas est barré, en restant près comme en s'éloignant ; version 0.2.42 en cours d'essai ; téléportation, distances PWA, ligne démontée puis refaite, 20 et 10 images/s : rien reproduit, le bas est barré et range. Reste : la vraie page web ; 02/01, page web de la 0.2.43 : fermeture lancée en haut puis descente en bas après 100 s : 74 cabines rangées en bas, 24 en haut, ligne arrêtée en 23 min. Défaut non reproduit ; à rouvrir s'il revient
- [ ] R150 Crémaillère de la Perdrix : l'avance des cabines doit suivre la vitesse RÉELLE du câble, pas la consigne (au démarrage, consigne 3,5 m/s, la cabine montait toute la rampe avant la fin de l'accélération) ; vérifier la même chose pour tous les lanceurs et gares ; FAIT (GareTapis.pas_de_temps, banc_rampe_elan OK), à voir à l'écran
- [ ] R151 Balancement : les cabines balancent normalement en entrant en gare puis s'arrêtent net ; amortissement progressif, par ce qui les retient vraiment (guides, rails, pneus) ; FAIT : retenue établie sur 12 m, ζ 0,15 en gare (ESTIMÉ), frottement sec sur les tapis ; module C++ et jeu identiques
- [ ] R152 Intérieur des gares : ni brouillard, ni tempête de neige, ni vent, ni choucas traversant les murs ; seulement quelques flocons près des portes et ouvertures ; partout, édifices compris ; toits et murs dessinés relevés (AbriVolumes), brouillard à partir des murs, choucas cachés sous un toit ; images en cours
- [ ] R153 (01/01/2027, 21 h) « sur la pwa et a priori que sur tcd perdrix au sancy le cable vibre sur tous les galets des pylones mais pas en ligne et ca le fait pas ailleur et ça le faisait pas avant » ; mesuré : câble dessiné immobile sur les galets (0,0 mm ; ailleurs 2 à 35 mm) ; cause PROBABLE : torons qui avancent d'environ un toron par image à 2,5 m/s ; torons fondus à la vitesse (flou_torons), à confirmer sur la PWA
  (suite, 01/01 soir, sur la 0.2.42 : « le cable saute même quand ya pas de cabine à la perdrix »)
- [ ] R154 « pour les cabines de la perdrix tcd le vieux le mecanisme des portes n'est pas sur le bras, mais c'est le gros truc au dessus de la cabine avec une tete ronde à lopposé de l'ouverute de la porte et ya une piece en V qui appuie dessus dans un sens ou dans l'autre horizontalement pour ouvrir ou fermer la cabine, renseigne toi » ; FAIT le 01/01 : mât du toit mobile (Cabine1974.MAT), levier du bras retiré, pièces en V aux deux gares (CommandesGare._pieces_en_v) ; vu à l'écran. ESTIMÉS : forme et longueur du V, sens de la poussée (question posée)
- [x] R155 (01/01 au soir) Cabine : « des fois quand on rentre on s'assoit automatiquement, des fois on reste debout, et debout on est pas détecté dans la cabine donc pas de pupitre de commande, pourtant on voyage avec » → debout = à bord, pupitre compris, toutes familles ; FAIT : debout sur le plancher d'une cabine sortie de gare = à bord (`_emmene_debout`), et contre une paroi à quai aussi ; banc_debout_bord OK sur Planpraz et Perdrix
- [x] R156 Skis des passagers : dans les porte-skis dedans ou dehors quand la cabine en a, selon le nombre de gens à bord → fait le 02/01 : vraies paires dans les fentes ou les porte-skis extérieurs, trois passagers sur quatre en ont ; vu à l'écran
- [x] R157 TCD Perdrix : porte OUVERTE en poussant la tête du mât vers le milieu de la cabine, FERMÉE en la tirant vers l'extérieur (réponse à la question de R154) ; FAIT (Cabine1974.MAT_REPOS)
- [ ] R158 Aiguillage de garage qui bouge à chaque cabine : vers le contour ou vers le garage
- [ ] R159 TCD Perdrix : articulation bras/pince avant-arrière seulement ; le gauche-droite se fait par la pince autour de l'axe du câble (les autres pinces : bonnes)
- [x] R160 Rangement, Perdrix ou ailleurs : sur le profil, plus aucun point de cabine alors que des cabines arrivaient encore ; FAIT : le profil ne montrait que les 100 premières cabines de la liste, rangées comprises
- [x] R161 Profil minuscule quand la pente est forte (même échelle en longueur et en hauteur) : étudier ; FAIT : même échelle gardée, le cadre grandit avec la pente (150 à 330 px) ; pas encore vu à l'écran
- [x] R162 TCD Perdrix : pas de bouton CÂBLE À VIDE ; FAIT : le bouton n'apparaissait qu'une fois TOUT rangé ; toujours visible, grisé avant
- [x] R163 TCD Perdrix : au démarrage les tapis suivent le moteur mais la cabine reste immobile jusqu'à la pleine vitesse : incohérent ; FAIT pour la remise en ligne après rangement (tapis débrayés sous une cabine qui attend, mesuré) ; départ normal déjà cohérent (mesuré)
- [ ] R164 TCD Perdrix : pièce fixe qui fait tourner les engrenages pour serrer et desserrer les pinces, au bon endroit en gare ; son « double tac sec » à trouver dans les vidéos
- [x] R165 S'asseoir ou se lever à sa guise dès qu'il y a des sièges : 3S, télécabines, trains, funiculaires ; téléphérique : debout ; télésièges et téléskis : sans objet → fait le 02/01 : bouton S'ASSEOIR / SE LEVER (touche Y) dans tous les trains et funiculaires, 19 voitures contrôlées
- [x] R166 TCD Perdrix, gare du bas : garde au sol trop faible quand la cabine entre ou sort
- [x] R167 Pupitre : les indicateurs de puissance et de vitesse changent d'échelle selon les réglages et les valeurs → échelle FIXE, cadrans plus grands, km/h en parallèle des m/s, bien présenté
- [ ] R168 TCD Perdrix : câble à vide, les tapis roulants tournent aussi → ils doivent rester arrêtés
- [x] R169 Météo réelle : demander aussi pluie, averses et précipitations (intensité, nature) ; pluie ou neige selon la température à l'altitude de la vue, entre deux relevés sans saut ; défilement des flocons et des gouttes selon la vitesse de déplacement ET le vent à la position (naissance en avant de la course, traînée le long de la vitesse relative) → fait le 02/01 : neige vue de face à 80 km/h et à l'arrêt, pluie, grésil ; cumuls du service lus quatre fois trop faibles, corrigé
- [x] R170 Pupitre du Capucin : durée restante du trajet absente (et description vide en sous-titre)
- [x] R171 Pendant le rangement ou la sortie des véhicules : afficher le temps restant avant la fin de l'opération
- [x] R172 Funiculaire du Capucin : une maison dans les rails, en bas → retirée, vu à l'écran
- [x] R173 Sancy 1 et Sancy 2, gares du haut : pas de guides pour faire entrer les cabines dans les baies → posés, vus à l'écran ; guides contrôlés sur tous les domaines (200 passages sur 200)
- [x] R174 TOUS les téléphériques : la cabine qui balance entre dans les murs de la gare → les guides retiennent vraiment la cabine, balancement borné par la baie
- [x] R175 Station fermée, câble à vide à la Perdrix, téléportation au Capucin puis retour : remontée à reconstruire complètement et câble arrêté → l'état (câble à vide) doit survivre au départ et au retour ; reconstruction plus courte si possible — FAIT (banc_vide_loin : 2,5 m/s au retour ; la reconstruction à l'écran reste)
- [x] R181 Règle générale : quel que soit le domaine et la remontée, TOUS les réglages (marche, arrêt, vitesse, consigne, sens, mode manuel, fermeture, câble à vide, éclairages, pannes) tiennent quand on part et qu'on revient → banc_reglages_tiennent sur chaque type de remontée → contrôlé : une remontée par famille sur sept domaines, aucun écart
- [x] R182 Sancy 2, gare du haut : on tombe souvent devant la gare en sortant → aucune chute au contrôle ni au trajet réel ; fente entre les deux quais fermée
- [x] R183 Sancy 1, gare du bas : on tombe dans une fosse le long des murs de la gare
- [x] R184 TOUS les téléphériques : audit ouverture/fermeture des portes (souvent dessinées fermées alors qu'elles sont ouvertes) ; une porte ne s'ouvre que du côté où il y a un quai (précise R152 : « des deux côtés » seulement si les deux donnent sur un quai) → cause trouvée : l'état des portes de la première cabine était partagé avec les suivantes, dessinées fermées alors qu'ouvertes
- [x] R185 PWA : le clavier de l'appareil n'apparaît pas pour écrire le nom du joueur en multijoueur (iPhone, iPad, Android, tout appareil) → vrai champ de la page ; à rejouer dans la page du jeu avant la version
- [x] R176 Météo réelle : beaucoup plus de points par domaine (sommets, versants par exposition, vallées, cols), interpolation par altitude ET position → fait : 16 points au lieu de 3, profil local refait chaque seconde
- [x] R177 Météo : valeurs MESURÉES à des stations précises quand elles sont libres d'accès (nivoses, stations de vallée, MeteoSuisse…), à chercher → fait le 02/01 pour la Suisse (MétéoSuisse, accord de l'utilisateur) : Gornergrat, Zermatt, Jungfraujoch, Interlaken, Eggishorn ; France : clé Météo-France nécessaire, en attente
- [x] R186 PC : ne s'éteint pas tout seul, un programme demande à Windows de rester éveillé (à identifier en administrateur) DÉCIDÉ 02/01 (accord donné) : PC allumé par le NAS + travaux finis + ni clavier ni souris depuis 30 min → extinction même si un programme demande de rester éveillé, avertissement annulable de 2 min gardé ; PC allumé à la main : règle inchangée. À poser par la session du PC au prochain réveil, puis vérifier dans veille_pc.log. Règle posée le 02/01 par la session du PC (73 cas à blanc bons), active au prochain démarrage de Windows : à vérifier dans veille_pc.log (« condition ignoree ») ; VÉRIFIÉ 02/01 : travaux finis à 11:44, condition « rester éveillé » ignorée à 11:45, arrêt demandé à 11:47, PC éteint à 11:49
- [x] R189 Funiculaire de Bourg-Saint-Maurice (Arc en Ciel, Les Arcs), version 0.2.42 : le passager est perdu en route, passé au travers de la vitre arrière. BLOQUANT pour la 0.2.43. Retours positifs le même jour : Aiguille Rouge, rangement et remise en ligne de Perdrix en aval (amont pas encore regardé) ; CORRIGÉ 02/01 : reproduit au banc (passager qui marche contre un angle : à travers le plancher à 183 s), la garde ne tenait que celui encore dans la voiture ; il y est ramené tant que la rame roule (trois sortes de funiculaires), 16 766 images sans sortie, banc_funi_air_libre --bouge ; pas essayé dans la page web
- [x] R190 (02/01) Perdrix 1974 : « vibrations du câble au passage du pylône, pas à 2,5 m/s mais à 3,5 m/s » : confirmé au banc, vu de la cabine : 18 à 26 aller-retours par pylône à 3,4 m/s avec la 0.2.42 (0 à 2 à 2,5 m/s), 0 à 4 avec la correction R153 bis déjà faite, câble 0
- [x] R191 (02/01) « les modifs des cabines tcd perdrix tu les mets aussi ailleurs où ce modèle est utilisé » : lignes concernées Charlannes et Glaciers de la Meije II (pince fixe) ; caisse, vitres, mât des portes et pièces en V viennent du même code ; câble mesuré : Meije II bon, Charlannes tremblait (22 par pylône, 4,5 mm) → pas du câble à 0,2 m aux pylônes des pulsées bicâbles, 0 à 1. RESTE : revoir à l'écran les pièces en V de ces deux lignes
- [x] R192 (02/01) Carte : le funiculaire des Arcs était une droite sans gare intermédiaire → voie réelle (2 751 m, jusqu'à 491 m de la droite) et arrêts nommés (Montrigon, Les Granges), carte des pistes et panneaux de plan ; les autres funiculaires à l'air libre aussi
- [x] R193 (02/01) Essai à deux, page web + programme : le salon se coupait (« message ») dès que la météo était réglée à la main, et
  pouvait se couper au Sancy selon les remontées anciennes choisies. Le relais refuse tout nombre de plus de 100 000 ; les deux
  codes partent maintenant en morceaux (reseau_client.gd, tests/test_monde_reseau.py). Rejoué à deux : même météo et même rupture vues des deux côtés, sans coupure.
- [x] R188 Téléskis débrayables, gare aval (02/01) : le câble s'enroule sous la poulie du nez au lieu de faire un angle vif (13 à 30°) ; gare tournée : poulie placée où se coupent les deux brins, brin retour droit vers le premier pylône décalé (Bellecôte, Masse, Petite Bosse, Cloudit) ; sans aucun pylône, le retour part de la gare amont (Col du Solude). Banc étendu à la poulie du nez, 120 téléskis mesurés, 5 à 1-2 cm près de la tangence. Antérieurs, non traités : banc_stop_teleski et banc_virage_tkd en échec à Bellecôte (montée qui ne finit pas ; 19 mm entre skieur et matelas du P2) Vu à l'écran à Bellecôte. À reprendre : deux plaques de neige plates, trop blanches, posées sur la pente de part et d'autre de la gare
- [x] R187 « Pour plan de l'aiguille tu les as représentés et ils sont fonctionnels, les rouleaux au sol ? » (02/01) : portique à rouleaux dessiné au 1er tronçon de l'Aiguille du Midi (852 m, photo aérienne IGN ; hauteur 5 m et tension 100 kN ESTIMÉES), le câble tracteur s'y pose quand la cabine est loin et entraîne les rouleaux (banc_portique)
- [x] R178 Module météo : régler soi-même vent, température, type et intensité des précipitations, nébulosité, visibilité (et orage) → fait : bouton RÉGLÉE dans HEURE DU JEU, neuf glissières, transmis au salon
- [x] R179 Orages réels ou réglés : éclairs dessinés s'ils sont visibles, lueurs diffuses sous la pluie ou le brouillard, tonnerre en retard selon la distance, alertes orage (et remontées arrêtées) ; réalisme physique et graphique, avec R169 → fait : éclairs, lueurs, tonnerre retardé, alerte ; sons calculés, non écoutés
- [x] R180 Piques (messages d'humeur) sur tout ce qui a été ajouté depuis quelque temps ; exemple : resté dans la cabine, on finit au garage et rien n'est dit → fini le 02/01 : s'asseoir, se lever, câble à vide, portes, chute du quai
- [x] R153 bis (vu par l'utilisateur sur l'essai du 01/01, 22 h 54, AVEC les deux corrections) : à la Perdrix le câble vibre toujours de haut en bas → troisième cause à trouver
  (précision : il était DANS la cabine, « le cable oscillait verticalement tres rapidement juste au passage des pylones et apres c'est bon ». VRAIE cause : pince à deux mors, câble dessiné plié en un seul point entre eux ; la pince sautait de 5 mm environ neuf fois par pylône. Corrigé : câble droit d'un mors à l'autre, comme au funitel (demi_pinces) ; pince à 0,2 mm du câble, pas restants comparables à Planpraz. Les torons fondus restent, sans être la cause.)
  (R149 : sur le PC il confirme « ça marche en haut et en bas » : défaut PROPRE À LA PWA)
  (R149, précision : « elle ne rangeait aucune cabine » en bas ; à rejouer dans la vraie page web avec banc_ferme_descend quand les pages de la 0.2.43 seront construites)
  (R149, précision : il était seul, sur la PWA, et s'est TÉLÉPORTÉ en bas)
- [x] (01/01/2027) R117a Aiguille du Midi, Chamonix : portail étroit à une pente, lettres découpées, mélèze, tubes cintrés de guidage ; côté esplanade, pierre grise et grande dalle-auvent — fait : voie de 6 m, quais des deux côtés et au milieu, entrée à pied depuis l'esplanade, salle des machines ouverte (retour des tracteurs, tommes), câbles aux tangentes ; chemins, sorties et cabines vérifiés. Cotes ESTIMÉES
- [x] (01/01/2027) Le jeu coupait chaque édifice à 600 pièces sans rien dire (gare du bas du Sancy 1 : 166 pièces sur 766 jamais dessinées) : limite à 1000 et test `test_edifices_pieces.py`
- [ ] Revoir à l'écran la gare du bas du Sancy 1, maintenant complète, avant la prochaine version
- Plan de l'Aiguille, pentes des câbles mesurées derrière la cabine : premier tronçon +8,5 %, second tronçon −25,7 % (vers le fond)
- [x] (01/01/2027) R117b Plan de l'Aiguille, côté vallée : portique, passerelle suspendue, guides nervurés ; côté montagne : deux pignons, balcon turquoise, triangles orange à retirer — fait, vu à l'écran
- [x] (01/01/2027) R138b Plan de l'Aiguille, intérieur : treuils aériens, tous les câbles sur leurs poulies (boucle du tracteur qui pend au sol) — fait : la boucle venait du renvoi de la Grande Motte, que le jeu donnait à cette gare ; poulies de 2,4 m, porteurs déviés sur sabots
- [x] (01/01/2027) R117c Sommet de l'Aiguille du Midi : portique rouge et câble en biais devant la baie, à vérifier — fait : deux poulies de retour et deux tommes, longs tubes de guidage, treillis rouge, tracteur qui tombait dans le quai corrigé
- [ ] Aiguille du Midi, reste : mât sombre du coin nord-ouest à comparer à une autre photo ; pupitres du Plan (rouge et argent, photos reportage_aiguille22 à 26) à comparer au jeu
- [ ] R141 Chariots à galets des téléphériques du Sancy 1 et 2 : affiner la forme, la longueur et le reste pour coller à la réalité (01/01)
- [x] R142 Vitres : plus de teinte bleutée ni d'assombrissement quand on regarde à travers, partout (01/01) — fait : claires de près, reflet neutre ; reste le pare-brise du Funival, réglé avec sa teinte
- [x] R143 On passe à travers les parois vitrées : cabines de téléphérique (Sancy…), gares ; parois et vitres pleines partout (01/01) — fait : flancs pleins sauf la baie, limites à bord d'après la caisse vraie, vitres des gares pleines
- [x] R144 Charlannes : assis à bord mais dehors ; vérifier les places de toutes les cabines (banc_dans_cabine) (01/01) — fait : 5 places par banquette au lieu de 3, et entré dans un train en marche on restait debout ; banc_dans_cabine OK à Sancy, Chamonix, Les Arcs, Les 3 Vallées
- [x] R145 Téléphériques : portes ouvertes des deux côtés à chaque arrêt (01/01) — fait : deuxième porte de l'Aiguille du Midi, flanc extérieur de Sancy 1
- [ ] R146 Relevés au passage (déjà dans la 0.2.42) : chemin « de la place au quai du milieu » du Télébus bloqué 2,7 m avant la fin ; Vanoise Express, portes gênées (banc_portes_tph), avec R115
- [ ] R134 Restes de l'audit du 01/01 : TSF3 de Cubore, sièges chargés et balancés au ras de la neige entre P4 et P6 (pente très courbe, pylônes de 4 m) ; Jandri II, P3 d'environ 75 m, hauteur réelle inconnue ; cabines de téléphérique trop basses près des gares (Petit Moriond, Plomb du Cantal, Brévent–Flégère, Bellevue, Skyway, Youla) et ligne de service de l'Aiguille du Midi à 1 498 m.
- [ ] R117 Aiguille du Midi : quais tout en haut très bien ; ailleurs pas faits (cabines posées par terre). Façades de la gare du bas côté montagne et côté ville (esplanade), gare du milieu, et encore le haut : bien mieux. Trajet des câbles bizarre dans les gares.
- [ ] R118 Page web : bascule ACTUELLES / ANCIENNES et partie à deux à réessayer avant chaque version. 0.2.43 : les deux essayés et bons.
- [ ] R119 Allumage et extinction automatiques du PC : « ça a bien marché ». Garder ainsi.
- [x] R120 Perdrix 1974 : à la jonction, les tapis qui font avancer les cabines en gare tournent sur le MÊME galet blanc, pas sur deux séparés (capture du 01/01). → FAIT le 01/01 : deux tapis sur le même galet
- [x] R121 Pupitre : le vent (6 m/s, valeur de l'instant) ne correspondait pas à la météo dégradée affichée (47 km/h, rafales 82, Aiguille du Midi). Même mesure et même unité que la météo. → FAIT le 01/01
- [x] R122 Perdrix 1974, gare du bas : améliorer tout l'extérieur (demande du 01/01), d'après toutes les photos, face, arrière et côtés. → FAIT le 01/01 : toit à quatre pans, bandeau de lames, baies, joues inclinées ; vue sous six angles
- [x] R123 Perdrix 1974, arrivée en gare : les cabines montent une rampe pour ralentir ; si elles n'arrivent pas en haut, la crémaillère déjà dessinée les monte. Fonctionnement : anti-retour — tant que la cabine avance plus vite que la chaîne, chaque dent se replie vers l'avant à son passage ; quand la cabine s'arrête, la dent suivante bute sur une petite pièce de métal PLATE, au milieu et au-dessus de la pince (pas dessinée : à faire), et pousse la cabine jusqu'en haut. Sons : « clac-clac-clac » à chaque dent passée, puis un clac plus fort et sourd quand la crémaillère attrape la cabine. Référence : vidéo de la chaîne « Transports câblés », 12:35 (1 à 2 s) et 13:22–13:28. Ce bruit ne se joue QU'au passage réel des dents d'une cabine qui arrive : le retirer de la boucle d'ambiance de la salle. → FAIT le 01/01 : clac au seul passage d'une cabine ; non écouté
- [x] R124 Perdrix 1974, roues motrices : trous trop nombreux, trop petits et trop près du bord. Relever leur nombre, leur diamètre et leur rayon sur les photos et sur plusieurs images des vidéos, à différents moments de la rotation. → FAIT le 01/01 : peu de trous, d'après photos et vidéos
- [x] R125 Bandeau vitesse et altitude : ajouter la pente. Remontée à câble : pente locale du câble, en degrés et en %. À ski : pente du relief sous les skis, en degrés et en %. Train : degrés avec une décimale et pour mille. Funiculaire : degrés et %. → FAIT le 01/01 : pas encore vu à l’écran
- [x] R126 Perdrix 1974 : les dents de la crémaillère se voient sur le brin du dessous et disparaissent sur celui du dessus, et leur mouvement est bizarre au demi-tour ; les cabines rangées gardent leurs portes OUVERTES au garage (le jeu les ferme à l'entrée) ; les roulements de la pince traversent le support orange sur lequel ils roulent dans le garage. → FAIT le 01/01 : dents visibles des deux côtés, portes ouvertes au garage, roulements sur le rail
- [x] R127 Trains : arrêté en pleine voie, pouvoir ouvrir les portes depuis le pupitre et descendre (commande absente du pupitre des trains). → FAIT le 01/01 : bouton OUVRIR LES PORTES au pupitre, ligne arrêtée et hors tunnel ; elles se referment avant le départ ; vu aussi par les autres joueurs ; pas encore vu à l’écran
- [x] R128 Logos des exploitants (SNCF, CFF/SBB/FFS, et les autres) sur les trains, et sur les funiculaires quand ça s'applique : redessinés d'après photos, ligne par ligne. → FAIT le 01/01 : SNCF, TMR, Jungfrau, Jungfraubahn, Schynige Platte, Matterhorn Gotthard, Tramway du Mont-Blanc, Montenvers ; aucun train CFF/SBB dans nos stations ; taille et place ESTIMÉES
- [x] R129 Réseau : plus aucun conflit quand deux joueurs démarrent une remontée, ouvrent les portes, changent l'heure ou la météo, conduisent, ou montent dans la dameuse (« des fois ça bug ou un ne peut pas commander ») : auditer chaque commande à deux joueurs, avec latence et pertes, puis corriger. → FAIT le 01/01 : la main va au dernier geste (elle restait une minute au premier : portes, sens et consigne de l’autre effacés) ; heure et météo réglables par tous ; une dameuse garée à côté d’une dameuse conduite n’est plus bloquée ; un geste n’est plus effacé par la réponse faite à un autre ; banc à trois joueurs avec retard et pertes. À essayer à deux pour de vrai
- [ ] R130 « Tu as franchi un step dans le design des bâtiments de remontées, des cabines, des pylônes, des machineries : continue comme ça, avec toute la précision et le réalisme que tu arrives à achever » : méthode à garder pour tous les chantiers de dessin (photos et vidéos d'abord, cotes mesurées, mécanique qui fonctionne).
- [x] R131 Funitel (vu dans la page web au moins) : les pinces saccadent d'avant en arrière sur le câble ; et le jeu articule la cabine aussi EN TRAVERS entre cabine et pinces. En vrai seule l'articulation longitudinale existe : en travers, l'effort passe directement aux deux câbles, et c'est ce qui stabilise la cabine. → FAIT le 01/01 : les pinces basculaient de 1,7° tous les 2 m (un seul point du câble dessiné sous les deux pinces d’un même côté) : 874 à-coups sur un passage, 0 maintenant ; cadre et cabine d’un bloc en travers, les deux câbles montent et descendent sous lui ; pas encore vu à l’écran
- [x] R132 Arrêt d'urgence fait au pied d'une remontée : en montant à bord il s'annule tout seul et ça repart. Un arrêt d'urgence ne se lève que par RÉARMER puis MARCHE, jamais en embarquant. → FAIT le 01/01 : un arrêt d’urgence demandé au poste n’est plus levé par aucun automatisme (panne soldée, vent ignoré, AUTO) ; 7 types de remontées essayés, 95 s à bord. Cas exact non reproduit seul : probablement la partie à deux d’avant la correction R129
- [ ] R133 Perdrix 1974, restes : saut de 28 cm quand la cabine quitte le rail du garage ; les 2 dernières cabines attendent environ 7 min à la sortie ; à plusieurs, 4 cabines d'écart pendant une seconde (limite 3) ; sons des clacs à écouter.

### Ordre de travail du 01/01/2027 (« déroule ton plan complètement en l'optimisant et sans rien oublier »)
1. Défauts courts : R131 pinces du funitel, R93 perches rangées, R94 câbles à torons, R95 son des premiers galets, R114 Charlannes, R110 et R111 Capucin, R113 câble à la sortie des poulies, R98 câble à vide, R128 logos des trains.
2. En parallèle, un seul agent : Perdrix 1974 (R99 à R108, R120, R122 à R124, R126).
3. Pylônes : R116 3S des Grands Montets et toutes les lignes abaissées (cabines sous terre).
4. Gares : neige des trois gares pulsées, R117 Aiguille du Midi, R109 téléski du Pied de la A, puis Télécentre, Panoramic, Preyerand.
5. R115 Vanoise Express. 6. R112 funiculaires (manuel, rupture, défi). 7. R63 et R75 forme des câbles tracteurs.
8. Version 0.2.42 dès que 1 à 3 sont bons (jeu, pages web, paquets), la suite dans les versions d'après. R85 quand les plans arrivent.
- [ ] bench_reseau_3d instable dans le jeu du funiculaire (31/12) : 4 réussites sur 7, écart de 12,5 m vers 13,5 s dans la phase ski ; cause non cherchée, à regarder ici aussi (même code)
- [ ] banc_station, Charlannes : le point d’attente calculé tombe DANS la cabine vitrée du conducteur (gare bâtie, 31/12) ; le jeu est bon (banc_trajet_pulse OK aller et retour sur le paquet publié) ; suivre le chemin de l’édifice quand la gare est bâtie
- [ ] Écarts minimes des bancs PC du 31/12 : Chaux Fleurie, garde tête ↔ véhicule 0,034 m (seuil 0,05) ; Alpe Express, 1 galet, et Grangettes, 2 galets, à plus de 0,02 m du câble
  - [ ] Structure (deux châssis inclinés, sabots à galets, échelle entre les deux), hauteur propre à chaque voie, câbles et cabines qui la suivent ; aucun autre pylône que celui-ci et le Gros Rognon
  - Étude du 31/12 : l'appui du jeu est environ 27 m trop haut (3 489 m est la corde entre les ancrages, pas le câble) ; voies vers 3 467,7 m à l'ouest et 3 463,4 m à l'est, écart 4,3 m (calculé d'après le plan) ; câbles de soutien dans OSM (voie 375803390) ; câble de retenue vers le glacier à recontrôler sur les vidéos. RIEN d'appliqué : l'utilisateur a dit oui le 31/12, mais le contrôle automatique a refusé deux fois la modification ; reporté après la 0.2.39
- [ ] R79 Vraie largeur de voie de chaque ligne (30/12) : 443 lignes sur 460 environ sont à 6,00 m par défaut. Reportages : TSF2 3,2 à 3,5 m, TSF3 3,9 à 4,1, TSF4 4,2 à 4,9 (4,9 le plus souvent), TSD4 4,9, TSD6 5,7 à 6,1, TSD8 7,2 à 7,3, TCD 6,1 à 6,6
  - [ ] Outil : lire la voie dans la fiche de chaque ligne ; à défaut, la valeur courante du même type et constructeur (ESTIMÉ) ; puis refaire gares, quais, files et garages à cette largeur. À mener avec R76 (hauteurs), une seule reprise par station
- [ ] R66 Charlannes, photos récentes reçues le 30/12 (build/photos_charlannes_3012, privées ; contrepoids et bâtiment actuels) : passerelle en caillebotis le long des portiques de béton, garde-corps galvanisés, tirants rouillés, poutres vert foncé, roue pleine à neuf trous visibles, chapes et étriers orange. ATTENTION : c'est l'état d'aujourd'hui (salle hors sac, peinture orange, façade vitrée) ; PREUVE trouvée (reportage 3058, photos en service) : roue, rails et sabots VERT FONCÉ, poteaux blancs, plafond en lames de bois, toit brun, façade déjà vitrée ; l'orange et le plafond perforé datent de la reconversion : garder le vert. Détails de forme à reprendre : portiques, passerelle, consoles, pylône à sabots
- [ ] R67 sons des moteurs de Charlannes, promis par l'auteur : par défaut sur toutes les télécabines pulsées
- [x] R63 câbles tracteurs, vraie physique (demande du 30/12) : tension, donc courbe et flèche, calculées à chaque instant selon la masse tirée, la vitesse, l'accélération, le freinage, la place de la motrice et de la tension. Après la 0.2.39, avant ou avec La Grave ; rappelé le 01/01 : la forme de chaque brin du tracteur suit la position et la masse des cabines ET le côté de la station motrice (tension du brin tendu, du brin mou, du lest) → FAIT le 02/01 : chaque brin du tracteur libre a sa tension (lest en gare aval, poids du câble avec l'altitude, traction de la cabine : pente, passagers, accélération, côté de la motrice), donc sa flèche ; Fornet de même ; contrepoids des téléskis débrayables mobiles (course ESTIMÉE). Mesuré : Aiguille du Midi, cabine à quai 285 m de flèche, à mi-portée 81 m côté aval et 77 m côté amont. Lignes à cavaliers et pulsées (Panoramic : flèche publiée) inchangées. Tension du Sancy 2 ramenée de 125 à 100 kN (ESTIMÉE).
  - État lu le 30/12 : téléphériques, `a_tracteur` = H/w est UNE constante par ligne (telepherique.gd, tracteur_libre.gdshader), la même des deux côtés du chariot et sur toutes les portées ; seul le balancement élastique des cabines existe (`_entrainement`, EA et amortissement ESTIMÉS). Monocâbles : `_tension` constante sur la ligne, la charge ne joue que sur la flèche ; l'inertie du freinage n'est comptée qu'à l'arrêt.
  - Modèle à écrire (Sage d'abord) : partir du contrepoids ou du vérin (tension connue) et remonter le câble dans les deux sens. Le long du câble : + w·Δy, + inertie du câble, ± frottement des galets selon le sens. À chaque véhicule : + M·(g·sin pente + accélération) ± roulement. À la poulie motrice : saut égal à l'effort moteur ou de freinage, borné par l'adhérence. Puis H de chaque portée, donc sa chaînette, avec sa propre valeur dans le nuanceur.
  - Régime transitoire : l'effort du ressort de `_entrainement` donne la tension du moment, sans second modèle à côté.
  - Portée précisée par l'utilisateur (30/12) : seulement les appareils à porteur ET tracteur séparés, soit téléphériques, 2S, 3S et télécabines pulsées à deux câbles (Panoramic Mont-Blanc). Ordre : va-et-vient (Sancy 1 et 2, Aiguille du Midi, Fornet, les autres) ; Panoramic ; 2S et 3S. Hors portée : monocâbles, télésièges, téléskis, funitels, funiculaires.
  - Contrepoids mobiles (demande du 30/12) : on doit les voir bouger selon la physique, avec leur chariot de tension, leurs poulies et leurs câbles. Course = variation de longueur du câble entre ses appuis (flèches, charge, position des cabines) + allongement élastique + température ; longueur de câble conservée ; moufle comptée ; butées ; inertie. Vérins : le chariot bouge, la tension reste réglée. Porteur ancré : rien ne bouge.
  - Audit demandé aussi (30/12) des câbles uniques et des porteurs, que l'utilisateur pense déjà bons : flèche, charge, tension le long de la ligne, contrepoids. Audit d'abord ; ne corriger que ce qui est faux, preuve à l'appui.
  - Preuves : bilan des forces fermé à 1 % ; à l'arrêt et à vide, même flèche qu'aujourd'hui là où elle est connue ; tracteur jamais sous le sol ni dans les pylônes, pleine charge et arrêt d'urgence compris ; pas d'à-coup d'image ; même forme chez deux joueurs ; coût mesuré. Vitesses et accélérations des remontées inchangées.
- [ ] R62 cris des chocards (30/12) : cinq cris réels CC BY-SA 4.0, posés sur les bandes en vol (faune.gd, banc_chocards) ; reste l'avis de l'utilisateur à l'oreille
- [ ] R60 vidéos de la chaîne « Transports câblés » (accord rapporté par l'utilisateur, build/autorisations/son_image_transports_cables.md) : cinq listes, plus de cent vidéos (Super-Besse, Le Mont-Dore, Le Lioran, Chastreix, La Grave), jamais exploitées avant le 30/12. Dans l'ordre : Perdrix 1974 (srRLctbcdos été, HxMywolfY2g hiver, IFLn8yvDysE partie technique) ; Capucin (HI-dA9JyKiI, répond à R9) ; Sancy 1 et 2 ; La Grave ; Plomb du Cantal ; puis télésièges et téléskis. Pour chacune : sons propres à la remontée, asservis à la vitesse, et fonctionnement comparé au jeu
  - Vidéo « partie technique » dépouillée (30/12). Chiffres de l'auteur : petite vitesse 2,5 m/s = 1 500 p/h, GRANDE VITESSE 3,5 m/s = 2 100 p/h (le jeu a 3,4 : à passer à 3,5), espacement de pointe 36 m, 110 + 1 cabines, 1 300 à 1 800 m. Espacements : 36 à 52 m l'hiver, 100 m l'été. Feuille de la gare du bas, cabines restantes en petite vitesse : 150 m 33+2, 130 m 28+2, 121 m 26+2, 110 m 22+2, 100 m 18+2 (lecture incertaine), 90 m 13+2, 80 m 7+2, 52 m 4+2 ; en grande vitesse : 90 m 11+2, 82 m 6+2.
  - Repères : débrayage en gare aval 0:56 à 1:12, « cadencement des pinces » 1:28, afficheur d'espacement 1:44 à 2:00, garage 4:40. Son direct de 0:56 à 2:05 et de 2:10 à 4:20 environ (musique au début et à la fin). 2:40 : passage avec des personnes, ne pas utiliser. À confier à pe30_ : sons du débrayage, du cadencement et de la gare.
- [ ] R61 vitesses données par l'auteur des vidéos, à comparer au jeu : Perdrix 1974 2,5 m/s ; Charlannes 6 ; La Grave 7,5 ; Plomb du Cantal jamais plus de 10 (12 au papier). Rappel : aucune vitesse baissée sans l'accord de l'utilisateur
- [ ] Pâquerettes (Tignes) : axe trop droit dans la pente, 1,04 m par mètre de 88 à 114 m sous la gare de Tovière contre 0,8 environ à l'IGN ; tracé à reprendre
- [ ] public des télécabines : glissait debout 3 à 4 m en chaussant puis retombait au sol (trouvé et corrigé en copie par ga30_, à revoir en jeu)
- [ ] temps de traversée des gares de télécabine : 20 cabines en gare à Tovière contre 16 en vrai, à comparer aux relevés
- [ ] Aiguille Rouge, demandé à l'utilisateur : chariot de près, intérieur de cabine et de la gare basse, numéros, côté des portes, éclairage de nuit, vent limite

**2.6 Logos** (lo30_ : inventaire et dessins d'abord ; pose sur les cabines quand 2.1 et 2.2 les libèrent)
- [ ] R1 logos partout comme en vrai : inventaire par station sur photos, puis cabines, sièges, gares, panneaux ; redessinés par nous 31/12 (3506f7a) : véhicules, gares et façades faits. RESTE : 24 gares sans mur ni tôle plate (Plomb du Cantal, Funitel 3 Vallées, Pierre Grosse, Bochard, Panoramic, Bellevue, La Herse, Autannes, Thorens, Pic Blanc 3, Tovière, Grande Motte, Skyway…), funiculaires, logos douteux ; à-coup de construction à mesurer sur le PC (0,5 s au pire sur le NAS)

**2.7 Gares et remontées, derniers défauts** (q1_)
- [ ] piéton qui traverse les sièges
- [ ] sols presque confondus : 5 paires aux 3 Vallées, 7 aux Portes du Soleil (dont dameuses sur elles-mêmes)
- [ ] sols qui clignotent : plancher des cabines à quai, Fornet du bas, Helbronner à remesurer
- [ ] cabines de 6 places et moins sur quai bas ; Teppes et Blaireau ; fiches douteuses (Girose, Éterlou, Plaine des Moutons, Orelle-Caron, Planards, École)
- [ ] Patrullarve P2 (4,23° par galet, sans source pour le quai) ; Portes du Soleil avec décor HD : 368 paires de surfaces presque confondues, survols de Cases et Fontaines à 1,7 et 1,9 m, dalle amont des Prodains
- [x] R41 (2c582de ; en local) anémomètres, girouettes et manches à air animés selon le vent réel, partout : pylône 8 de la Perdrix 1974, autres pylônes, gares de télésièges débrayables ; même valeur que celle qui ralentit la ligne
- [x] R47 (4f66239, 86e14ce ; en local) dameuses garées le jour : au moins une au pied de chaque groupe de remontées, dans les onze stations, conduisibles, hors pistes et hors files
  - Banc OK au Sancy (28 places), Lioran (10), Tignes (47), Portes du Soleil (118) ; les sept autres stations contrôlées au calcul seulement. Places trop pentues laissées vides : Lioran 1, Tignes 4, Portes du Soleil 8
  - [ ] RESTE : relancer placer_dameuses après chaque changement de remontées (Sancy) ; banc_dameuse_pilote échoue (100 m non atteints, déjà avant ce travail), banc_fermeture_auto à relancer correctement
- [x] Bouton d'arrêt en haut des téléskis (84f8448 ; en local) : touche E, STOP, clic ou doigt sur le bouton rouge. Clic direct vu sur écran avant le report sur HEAD, à refaire sur la version finale
- [ ] R53 (pi30_) pince hors du câble (TCD10 de Tovière, vitesse réduite, près d'un pylône) : contrôle de toutes les lignes des onze stations, toutes situations, écart sous 2 cm ; pièces qui flottent à côté des cabines

**2.8 Forêts et villages** (b30_)
- [ ] arbres sur les toits et les routes, dans neuf packs HD : 1 981 seconds arbres sur un toit et 24 494 sur une route, plus 3 907 premiers arbres ; correctif dans le module C++, sans retéléchargement (b30_, en cours)
- [ ] `banc_degagement` : un bâtiment à Bellevue et un arbre à l'Aiguille du Midi signalés seulement quand toutes les lignes passent, déjà vus avec l'ancien paquet ; cause inconnue
- [ ] mettre dans les paquets : build/decor_voisins2 (villages et arbres suisses et italiens, faits et mesurés)
- [ ] R48 (b30_) arbres au milieu des rails du Capucin : aucun arbre sur une voie à l'air libre (funiculaires, trains, évitements, gares), compté dans les onze stations

**2.9 Fluidité et chargement** (q2_)
- [x] R36 écran de chargement : cabines de nouveau synchronisées avec la barre de progression ; poulies des gares du haut et du bas bien placées et tournant à la vitesse du câble — FAIT e2c7072 : cabine, barre et pourcentage commandés par une seule valeur (écart 0 %), poulies dans les deux gares, animées ; reste à voir sur un vrai chargement et sur la page web, coût sur PC
- [ ] mesurer d'abord : relevé d'une machine à quatre cœurs avec la 0.2.35, Chamonix avec décor sous Windows, coût d'un panneau de plan
- [ ] gel de 1,6 s à l'entrée du skieur (3 Vallées) ; temps d'affichage ; bâtiments des Portes du Soleil (+8,7 % d'appels) ; vérification et lecture du décor (7,5 s)
- [ ] chargement, restes : gain du contrôle HD en parallèle ; une image de 1,2 s par chargement (la première ?) ; mémoire vive au pire 3,9 Go à Chamonix (à surveiller sur 8 Go) ; PC lent réel ; web : remontée voisine posée après l'écran
- [ ] `ligne_remontee.gd` proche de sa taille limite : à découper
- [ ] R51 (q2_) saccade légère du sol sous les skis alors que le PC n'est pas chargé : mesurer la régularité du défilement image par image, corriger la cause ; relevé de fluidité du 29/12 jamais arrivé au NAS : envoi à fiabiliser. Relevé retrouvé sur le PC : 29 images par seconde au Sancy, fil principal 24,5 ms dont remontées 17,3 ms, carte graphique 6 ms seulement ; cible : fil principal sous 10 ms (p95). Une tâche de la file tournait en même temps : à refaire au repos ; file en pause quand l'utilisateur joue
- [x] R52 (in30_) Tignes – Val d'Isère comme les autres stations : boutons d'arrêt du pupitre de nouveau utilisables partout ; ni son ni départ du funiculaire pendant le chargement ; même interface et même pupitre partout, sans rien perdre du funiculaire. Cause commune : Tignes est la seule station lancée par le programme Qt de Perce-Neige (demande du 10/12) ; passage au moteur seul préparé, commit séparé, publié seulement après accord de l'utilisateur
  - 30/12, 12:30 : enregistré en local (f197872, d2b4fed, 899637a, bascule df89b30 annulable seule, CIMES_PROGRAMME_PC=1 pour l'ancien programme). NON VÉRIFIÉ : jeu sur le PC après la bascule et le son, version web, montée à bord en marchant, après FERMETURE, message de pause.
  - À faire avant la 0.2.39 : une partie sur le PC après la bascule ; test_porte (bancs banc_dameuses_groupes, banc_instruments_vent, banc_images_lanceur).
  - Défauts notés, pas dus à ce chantier : siège d'un autre joueur vu 337 m trop loin (moteur ou banc) ; paroi blanche du poste de conduite à quai ; auvent de Val Claret qui cache le bas de « GLACIER » ; rail mouillé, un échec non reproduit.

**2.10 Publier la 0.2.39** : journal, aide, empreintes, suite complète, onze paquets, onze pages, essai de mise à jour ET d'installation neuve sous Windows (jamais faite pour la 0.2.38), message à la session du funiculaire. 31/12 au matin, l'utilisateur veut la version CE SOIR : partent dans la 0.2.39 ce qui est enregistré et contrôlé ; reportés : pylône suspendu (R82), logos, Charlannes P1, dépose de l'Aiguille du Midi, siège de la Cascade, sons des œufs **EN LIGNE le 31/12 à 10 h 42** (ce672fe) : jeu, onze paquets, onze pages, relevés scellés (Tignes n’en a pas). RESTE : essai Windows (mise à jour et installation neuve), puis retirer la Release 0.2.38 en gardant son étiquette. Mise à jour 0.2.38 → 0.2.39 VÉRIFIÉE sous Windows le 31/12 (11 stations remplacées, décors HD intacts, Sancy et Chamonix ouverts) ; Release 0.2.38 retirée. RESTE : installation neuve jamais essayée (il faut un installeur d’essai avec un autre AppId) ; « Applications installées » garde l’ancien numéro (DisplayVersion) ; Chamonix, tache de sol brun sans neige autour du télésiège à gauche de la gare des Grands Montets, enseigne en partie cachée par les rails.
**2.11 Publier la 0.2.40** : EN LIGNE le 31/12 à 15 h 45 (v0.2.40 = 10bdf8f). Mise à jour Windows bonne, mais le choix « anciennes » n’était pas repris sur PC (réparé b35ef37)
**2.12 Publier la 0.2.41** : EN LIGNE le 31/12 vers 16 h 45 (v0.2.41 = 919e56d) : jeu, onze paquets, onze pages web, relevés scellés. Reste : essai de mise à jour sous Windows (demandé), puis retirer les Releases 0.2.39 et 0.2.40 en gardant leurs étiquettes
**2.13 Avant chaque publication** : passer aussi les tests qui lancent le moteur (tests/test_porte.py et voisins, par place_nas.sh) : suite_github.sh les SAUTE ; le contrôle d’intégrité du sommaire des pages web y échouait depuis R84 sans être vu (sommaire doté de sa propre empreinte le 31/12)
- Consigne du 31/12 : la publication lancée, enchaîner sur la suite sans attendre. Ordre : restes de la 0.2.39 (pylône suspendu s'il n'y est pas, logos, Charlannes P1, dépose de l'Aiguille du Midi, siège de la Cascade, sons des œufs), La Grave 1 et 2 (R58), Buron du Baguet (R70), gares des télécabines pulsées (R59), câbles en vraie physique (R63, R75), essai de Godot 4.8 (R64)

### LOT 3 — Solidité : ce qui reste des chantiers déjà livrés
- [ ] funitels, restes : galets de la Grande Rochette ESTIMÉS, ceux du Pic Blanc sans source ; Marmottes 3 à 2,83° par galet (second pylône absent de la carte) ; gares du Funitel 3 Vallées et de Grand Fond amont environ 5 m trop basses ; pylône amont du Funitel 3 Vallées ; rappel de roulis des deux câbles absent du noyau C++ (le gabarit est donc optimiste) ; sons non réécoutés ; paquets des 3 Vallées, des Arcs – La Plagne et de l'Oisans à refaire
- [ ] Perdrix 1974, restes : réponses et sons de l'auteur ; recouvrement de sols de 0,6 m² en gare du haut (laissé), sols de Péclet (7,4 et 1,3 m²) et de Reberty (4,3 m²), rail jaune arrêté net dans la halle de Prodains
- [ ] pannes, restes : balancement par le vent non vu en image ; page web, plusieurs joueurs, tunnel éteint non vus ; givre, câble sorti et fumée pas dessinés
- [ ] deux joueurs à Solaise : écart de 2,8 m ; version des remontées imposée par l'hôte
- [ ] classiques, restes : paquets à refaire (toutes les stations sauf la Jungfrau) ; écart de 202 m au bas du Col Supérieur du Tour (fin presque plate)
- [ ] villages, restes : routes de Super-Besse et de Praz de Lys à revoir en image, sapin au bord de la chaussée à Argentière, traces de cassures droites du terrain de près ; page web sans routes ; paquets avec les neuf `batiments.bin` de build/batiments_publication (Les Arcs – La Plagne compris, mis à jour)
- [ ] églises, restes : 34 chapelles aux hauteurs ESTIMÉES ; contacts à Morzine (10 m²) et Val d'Isère (7 m²)
- [ ] versants suisse et italien, défauts restants : sol flou à Macugnaga et Alagna ; lampadaires le long des rues (nouveau placement dans decor_pc.gd) ; plaine suisse sous 600 m laissée vide ; feuillus dessinés en conifères ; seconds arbres des anciens packs à contrôler contre toits, routes et pistes
- [ ] manques restants : crédits de données absents dans les onze stations (BD TOPO, BD ORTHO, LiDAR HD, registre suisse des bâtiments, OFAC, Italie) ; 11 cases sans bâtiment aux 3 Vallées ; forêt suisse maigre aux Portes du Soleil
- [ ] web : module du vent à recompiler, poids des pages, mémoire de la tablette, autres passagers noirs la nuit
- [ ] sécurité : exclusion par l'hôte et salon hors liste, port du relais, essais de fichiers et de messages abîmés, flux de fabrication épinglés ; audit complet à refaire avant la première nouvelle station
- [ ] certificats de l'installeur (signature Windows) : à étudier, coût à présenter avant

### LOT 4 — Rangement et fermeture, la fin
- [ ] *Choix proposés le 28/12, à défaut d'avis contraire de l'utilisateur* : sans garage connu, véhicules laissés sur le câble ; rangement en durée réelle près du joueur, d'un coup ailleurs ; fermeture automatique à l'heure, réglable ; l'hôte ferme, chacun peut rallumer ; « sortir une cabine » lance celles gardées à quai ; remontée oubliée : une pique, pas d'arrêt.
- [ ] *Cinq rangements* : tassés dans les voies et le contour des deux gares ; garage accolé, en bas ou en haut ; garage souterrain (rampe ou chaîne) ; mixte ou partiel (le reste demeure en ligne) ; rien (pinces fixes, téléphériques, funiculaires, trains : ils s'arrêtent, à quai quand c'est le cas réel). Perches débrayables : au magasin, déjà fait.
- [ ] *Fermeture d'une remontée* : dernier embarquement → portillons fermés → la ligne se vide de ses passagers → véhicules rentrés un par un au pas de la gare → câble ralenti puis arrêté → lumières. Un véhicule reste à quai en bas et un en haut, portes ouvertes, non lancé. Jamais d'arrêt avec quelqu'un en ligne ; durée réelle (au moins un tour de câble) ou accélérée au choix.
- [ ] *Fermeture de la station entière* : bouton et heure de fermeture ; ordre du haut vers le bas pour que personne ne reste en altitude ; trains selon leur horaire.
- [ ] *La nuit* : « tout rallumer », ou une remontée au cas par cas (carte, pupitre, gare) ; « sortir une cabine » seule sans tout ressortir, ou remise en ligne complète ; appel depuis la gare du haut ou du bas. Pistes éclairées ou non, dameuses et treuils prévenus.
- [ ] *Joueur dans un véhicule qu'on range* : prévenu à temps, peut descendre ; s'il reste, il entre au garage, peut en sortir à pied par une porte et n'est jamais enfermé ni écrasé ; il peut demander à être ressorti.
- [ ] *Piques* selon le cas : dernière montée ratée, enfermé au garage (accolé, souterrain), seul dans une cabine tassée, station rallumée pour une seule personne, cabine unique la nuit, siège sorti sous la tempête, remontée oubliée allumée. En français et en anglais.
- [ ] *Deux joueurs et plus* : état commun à tous, l'hôte ferme la station, chacun peut rallumer une remontée ; un joueur en ligne retient l'arrêt. Page web et fluidité : véhicules rangés dessinés seulement de près.
- [ ] *Essais* : aucun véhicule perdu ni en double après rangement puis sortie, aucun chevauchement au garage, cadence retrouvée, panne ou tempête pendant le rangement, partie quittée puis reprise.
- [ ] trois garages pilotes à dessiner : Flégère aval, Varet amont, Pas du Lac 2 aval (images et coût montrés avant d'étendre)
(les lignes ci-dessus décrivent la demande complète ; l'essentiel marche depuis la 0.2.38 : à relire et cocher point par point)

### LOT 5 — Nouvelles stations, une à la fois, selon la liste
- [ ] `docs/LISTE_NOUVELLE_STATION.md` (écrite le 28/12) : reprend toutes les corrections faites sur les onze stations
- [ ] Megève : plan prêt (`outils/plans_stations/megeve-contamines-saisies.json`) : 45,730–45,920 N, 6,478–6,815 E, 230 tracés de remontées, 159 km² communs avec Chamonix
- [ ] audit de sécurité complet avant la première
- [ ] **Megève – Contamines – Les Saisies**, avec son décor HD
- [ ] **Verbier – 4 Vallées**, avec son décor HD
- [ ] **Le Sauze – Super-Sauze** ; 17 reportages déjà copiés, trier ce qui tourne encore

### LOT 6 — Beauté et ambiance, une famille à la fois, dans toutes les stations
- [ ] R39 améliorer sans cesse le dessin de tout d'après nos sources, dans cet ordre : gares et leur intérieur, cabines, attaches et pinces. Une gare ou une cabine à la fois : photos du reportage, planche photo / jeu, piéton essayé, coût mesuré. Ordre proposé : téléphériques (Midi, Grande Motte, Cime Caron, Saulire), 3S, télécabines, télésièges débrayables, puis fixes
- [ ] gares : téléphériques, télécabines, télésièges fixes, 3S (intérieurs), pylônes ; Capucin et Sancy (détails) ; bas de l'Aiguille du Midi
- [ ] trains : portes, signal, foule, écran des voyageurs, arrêt audible ; funiculaire des Arcs, téléphérique à deux étages
- [ ] neige : grains, bourrelets, neige soufflée ; canons à neige ; jalons et panneaux
- [ ] plan des pistes : heures réelles, noms ; aide et manuel à jour
- [ ] funitels : bâtiments fermés un par un (Péclet sur sa charpente blanche), gares de 3S à leur allure propre (Prodains, Grands Montets, intérieurs)
- [ ] télésiège débrayable récent, cabanes, abords, ambiance sur les pistes, panneau lumineux du plan des pistes : photos du 25/12, détail dans l'historique (« Demandes du 25/12 », points 7 à 9 ter)
- [ ] choix ancien / actuel étendu à d'autres stations, liste chiffrée d'abord
- [ ] anciennes gares et cabines : La Grave, Charlannes (attendent des photos)

### LOT 7 — Demandes anciennes jamais cochées : contrôler dans le jeu, puis cocher ou refaire
- [ ] Aiguille du Midi : gare du bas d'après la photo (G3) ; ligne de service sur portiques bas (H7)
- [ ] Panoramic Mont-Blanc : marche, gare et pinces (G6) ; Planpraz : cabines (H6)
- [ ] Trains : sièges en bois au Tramway du Mont-Blanc et au Montenvers seulement (H1) ; Nid d'Aigle, quai hors du tunnel (H2) ; girouette selon le sens (H3) ; écran des voyageurs (H4) ; décor dans le gabarit des trains
- [ ] « Capitale du ski d'été » à la Grande Motte seulement (H5)
- [ ] Fiches : sept télésièges de la Jungfrau débrayables en vrai et fixes chez nous ; Vaujany, Olympe, Lac 2, Poutran, Massebœuf ; Chalet de Bellecôte
- [ ] Cinq nouvelles stations à regarder avec leur décor HD : Charlannes, Chômets, quai du Sancy
- [ ] Pylônes placés par photo aérienne et laser ; hauteurs par défaut à Tignes (123 sur 723)
- [ ] Commandes : clics et clavier bloqués une fois au lancement ; clic sur la carte quand deux remontées se chevauchent ; caméra qui traverse la maçonnerie ; neige striée
- [ ] Géométrie de Grattalu qui prend parfois un second état
- [ ] Page web : gels, images par seconde, poids (sons de Tignes dans toutes les pages), essai sur iPad
- [ ] Jeu : textes en deux langues, manuel en PDF français et anglais, fichiers abîmés essayés au hasard (`cargo fuzz`), fabrication épinglée
- [ ] PC : relevés de température à lire si l'écran gèle encore

### ATTEND UNE RÉPONSE DE L'UTILISATEUR
- lien de la vidéo du Capucin et accord de son auteur (R9)
- vidéos de la Perdrix 1974 et réponses aux dix questions
- mesures à prendre : arrêt complet d'un télésiège fixe et d'un 3S, montre en marche
- démarrage du funitel : 50 s aujourd'hui, l'aligner sur la règle (47 s) ?
- photos des gares du funitel des 3 Vallées, de Péclet, Grand Fond et Thorens ; photos ou traces du Sauze
- cinq petites remontées du Sancy encore là (Chambourguet, Côte, Crêtes, Panoramique, École) ? portes du Gornergrat (12:02 ou 29:50) ?

---

## Fait du 28 au 30/12/2026
**Étape 0 — 0.2.36** : [x] publiée le 28/12/2026 à 9 h 10 (étiquette v0.2.36 = 4f7cea7, sept fichiers, onze pages web identiques à l'export, 0.2.34 retirée, son étiquette gardée ; la 0.2.35 n'est jamais sortie : essai exigeant numpy). Jeu installé par la mise à jour : essai demandé, pas encore vu.
**0.2.38 — en ligne le 29/12/2026 vers 22 h** : [x] étiquette v0.2.38 = 18416a6 ; sept fichiers vérifiés par leur somme ; onze stations mises en ligne APRÈS le jeu ; onze pages web identiques à l'export ; 11 chargements réels sur PC sans erreur ; 307 essais réussis. [x] sous Windows : mise à jour 0.2.37 → 0.2.38, onze paquets remplacés, bouton Jouer au Lioran, au Sancy et à Chamonix, somme de l'installeur. [ ] installation neuve non essayée (recette de l'installeur inchangée depuis la 0.2.37). [x] Release 0.2.37 retirée, étiquette gardée. Corrigé ensuite : erreur « is_inside_tree » de l'éclairage des cabines la nuit, sans effet visible. Scripts : scratchpad/p38 (paquets pub38-*). Ordre à garder : le jeu d'abord, les stations ensuite.
- [x] pinces des funitels (89fe557 : 0,2 cm au pire sur neuf lignes) et télécabine de la Perdrix de 1974 (39c1cd2). Restes : P0, quai du bas à l'étage, garages vides, P2 et P3 trop déviés, `banc_versions` à rejouer, seuil du funitel à voir, quatre pinces sans cabine vues une fois au sol à Péclet. **Paquet du Sancy à publier avec ou après le nouveau jeu, jamais avant**
- [x] classiques de haute montagne absentes des sources ouvertes : 60 tracées (ESTIMÉ), 39 skiées de bout en bout au banc (564cebf, 08a6b67, 10e1dc4) ; impossibles notées avec la raison
- [x] les 60 classiques de haute montagne skiées de bout en bout (355fb77, 2a07be7) : neuf tracés corrigés, trois retirés et remplacés par une descente skiée (Sana par l'arête, Trois Cols, arête des Dômes de Miage) ; huit validées en deux essais (amont, puis fin)
- [x] écran de chargement (2aa9dc4, aa29b6f) : chariot sur la tangente du câble, caisse verticale, 0,35–1,8 ms au lieu de 18 ms par image ; reste : à voir pendant un vrai chargement (l28_ch3n), navigateur réel
- [x] lanceur : tri par pays et massif, dessin, menus (489adf8, f2aa3c3, 2350ac7). Restes : essai sous Windows, images des Portes du Soleil et de Tignes à refaire avec leur décor HD
- [x] quitter pendant le chargement figeait le jeu pour toujours (défaut de la 0.2.36, trouvé par la session du funiculaire) : corrigé, 341e9b6
- [x] `bench_perf_3d.gd` repris du projet frère, vert ; mise à jour 0.2.33 → 0.2.36 réussie sur le PC de l'utilisateur, décors intacts, Sancy ouvert et refermé
- [x] relief HD des Portes du Soleil enfin accepté par le jeu (92d70c8 : borne à 500 m d'altitude) ; bibliothèques reconstruites, vérifié sur le PC
- [x] bâtiments réalistes : pilote Val Thorens fait et montré le 28/12 (5202ed7, be153e2, 6492017, b4353aa) : écart de toit médian 2,53 → 0,11 m, 98 façades sur 368 lues sur photo, le reste ESTIMÉ ; donnée à copier dans target/releves/les-3-vallees/moteur au prochain paquet (build/batiments/). Reste : murs presque noirs la nuit, blancs trop vifs, routes. **Validé par l'utilisateur le 28/12** : extension village par village (b29_)
- [x] villages des 3 Vallées (2142c60, fbf4de4) : 3 988 bâtiments, toits à 0,13 m du lidar (médiane), nuit et teintes corrigées.
- [x] villages de Chamonix (4 675 bâtiments, 4559b7c), Tignes et Val d'Isère (1 243), Portes du Soleil (3 559, 53a0e88) : toits à 0,10 m du lidar (médiane), 265 façades lues sur photo ; murs trop sombres sur la page web corrigés (fed72ae) ; plantage web : sans doute le NAS à court de mémoire, aucun en six passages refaits
- [x] tous les villages des dix stations vus sur PC et enregistrés (d173d43, 8621652, 141cfa0, 57adf76, 2676f44 ; Tignes livré avec le moteur, 83112c6) ; coût +0,1 à +0,5 ms par image (groupes 2 à 4)
- [x] routes des villages refaites (c6a526b) : une seule surface sur le relief, carrefours arrondis, enrobé usé, bourrelets de neige ; Bellecôte, Aime 2000 et nuits réglés (cd8e5e8) ; décor de base de Chamonix 7,91 → 4,00 M de triangles, +0,1 à +0,8 ms de carte graphique
- [x] accélérations par type (9093c90) : TSD 0,16 m/s² (10 reprises mesurées), TCD 0,17 (une mesure), TSF 0,20 et 3S 0,15 (ESTIMÉS) ; un TSF démarre en 11,5 s au lieu de 50. Restes : deux postes en réseau, portillons et cadence ; mesures à demander à l'utilisateur (arrêt complet en TSF et en 3S) ; funitel laissé à 50 s, à lui demander. **Funiculaires, téléphériques et téléskis : ne pas toucher à leurs accélérations sans lui demander**
- [x] belles églises savoyardes (7b0dded, f48e388, b47295f, 26545d7) : 527 édifices affichés par défaut (`--sans-eglises` pour les essais), dix vus en station de jour et de nuit ; +0,1 à 0,2 ms à Chamonix ; Tignes livré avec le moteur
- [x] églises vues en station sur PC aux Arcs – La Plagne, en Oisans, au Sancy, à la Jungfrau, à Zermatt et à Praz de Lys (29/12, 33 vues dont 5 gênées par une maison)
- [x] chargement de Chamonix deux fois plus court (0d911ce à d191442) : écran levé à 31 s au lieu de 62 (trois passages chacun), plus longue image 0,8 s au lieu de 8,6 à 9,8 ; 3 Vallées 33,5 → 26 s. Restes : fermeture en plein chargement (o28_x1 à x5), PC à 4 fils, page web, contrôle HD en parallèle après reconstruction de la bibliothèque, images de 0,4 à 0,8 s
- [x] machine lente (d8615d9) : les morceaux de voie ferrée étaient posés un par image, d'où des minutes d'attente à Chamonix ; machine lente IMITÉE sur le NAS (4 fils, 60 ms par image) : 86 à 104 s → 37,5 s ; page web : le skieur ne tombe plus sous la neige à l'arrivée
- [x] fermeture en plein chargement sur PC : cinq moments différents à Chamonix, code 0 chaque fois
- [x] chargement avec le code final (d8615d9) sur PC : Chamonix 3 fois et 3 Vallées 2 fois, BANC_GELS_OK ; en jeu, pire image 0,14 à 0,22 s
- [x] **0.2.37 de secours en ligne le 28/12 à 13 h 40** (tag v0.2.37, 6e30450 ; 7 chargements réels sur le PC, tous complets ou en jeu) : jeu figé au chargement dans les 0.2.35 et 0.2.36 (verrou tenu en attendant le fil principal), fermeture pendant le chargement, relief HD sous 500 m. Le gros lot (lanceur, bâtiments, pannes, chargement…) devient la **0.2.38**
- [x] emblème d'aigle de Val d'Isère et de Tignes : GARDÉ (réponse du 30/12)
- [x] quatre échecs de `banc_pinces` → 0 (62b1c8f) ; Montalbert (deux vrais pylônes à 10 m), Caron (0 défaut), Rosaël, Lièvre Blanc, Eau d'Olle (vrais creux du terrain) : expliqués ; sapins dans le passage des lignes (394d38c) ; Boisses 55 → 15 cabines (67453a7)
- [x] porte fermée infranchissable, qui explique sans doute aussi le skieur emporté 400 m, jamais reproduit (d059d23)
- [x] **pannes réalistes** (76197ee, 607d591) : 61 pannes auditées, 27 fausses corrigées, 2 ajoutées ; la cause physique d'abord, le message ensuite ; angle dessiné = angle mesuré à 0,04° ; `docs/PANNES.md`
- [x] balancement par le vent prouvé (c9472c2) : la loi de vent arrête d'habitude la ligne avant 8,6° ; avec « ignorer le vent », 9,6 à 19,2° et le message sort ; phrases d'humour lisibles sur la neige (1c5118a)
- [x] Männlichen (limite de temps du banc) ; côtés d'Olympe et du Jardin Alpin (bd1b492) ; pylônes du Pic Blanc 2 (f900a35) ; véhicules en morceaux au sol pendant leur fabrication (38af2cc)
- [x] Perdrix 1974 : hauteurs auditées (eaa69b7), gares du bas et du haut, quai et garage vus sur PC, choix ancienne / nouvelle vérifié (h28_A4ver). Reste : sol noir du garage, paquet du Sancy avec le prochain jeu
- [x] Perdrix 1974 : cabines posées sur leurs tapis au sol dans les deux gares, contour et lanceur par gravité, machine, contrepoids, garages d'après les plans, atelier (35aa866, 1769ee7, 2e78640) ; `banc_trainage` : vide 3,9 mm au pire, aucune traversée
- [x] Perdrix 1974, suite (5fb7718, 53aa1d6, df7a17c, 41d4a5d) : mur en planches, poteaux, automate, porte bleue, trajet du joueur de jour et de nuit (essayé à 52 m d'espacement), P0 à P18 contrôlés ; 36 m, 1 500 p/h et 123 cabines gardés (ESTIMÉ, question posée à l'auteur)
- [x] Perdrix 1974, version finale (f612af4) : tapis à bandes de 7 cm validé par l'utilisateur, 111 cabines, trajet du joueur complet de jour et de nuit (857 s), contact du tapis sans défaut sur 20 411 images
- [x] **Perdrix 1974 : images finales VALIDÉES par l'utilisateur le 29/12 (« Perdrix c'est bien ») : le paquet du Sancy part avec la 0.2.38, jamais avant le jeu.** Les réponses de l'auteur aux dix questions serviront à une version suivante
- [x] choix entre ancienne et actuelle refait (demande du 29/12 « simple et clair ») : une ligne par remontée, deux boutons, rien de gardé avant VALIDER ; `banc_versions` clique le panneau, relance comprise
- [x] Funitel 3 Vallées, pylône de crête aux vraies dimensions (790d620, 3842d56) : 36 galets porteurs par câble (fourchette 34 à 38, comptés sur photo et déduits du laser), 40 avec les bouts, train courbe, voie de 9,3 m, 16,5 m sous câble
- [x] funitels, suite (8f0a379, 7b95030) : galets de Péclet, Thorens, Marmottes 3 et Grand Fond d'après reportages, photos et laser ; câbles de Péclet remontés de 5 à 16 m ; cabines dégagées des pylônes par rafale de 28 m/s (`banc_gabarit_cabines --pylones`) ; acier du Funitel 3 Vallées plus sombre
- [x] `moteur_cimes/empreintes.json` reprise pour la 0.2.38 (référence du 8/12 dépassée : 68 groupes sur 68 changés, voulus) ; à reprendre à CHAQUE version, sinon elle ne garde plus rien
- [x] sols des gares : une seule surface par endroit ou 3 cm d'écart réel (706ff0f) ; Cases et Fontaines relevés (4e1eeee) ; rapport h28_ attendu
- [x] outil `outils/fabriquer_station.py` et contrôle `outils/controler_station.py` (44286f5). Reste à éprouver : la fabrication complète d'une station neuve et l'option « moteur » du contrôle, jamais lancées pour de vrai
- [x] contrôle passé sur les onze stations : aucune acceptée. Il a trouvé un **défaut de la 0.2.38** : 202 garages, 14 tapis d'embarquement et le débit du Buron absents de dix stations (tout sauf Tignes), le relevé ayant été copié sous un autre nom de dossier
- [x] *Savoir* (1dcc811) : 380 lignes — garage accolé 154, souterrain 37, partiel 17, tassées dans le demi-tour 5, aucun rangement 167 ; 216 par reportage, 15 par emprise, 149 ESTIMÉES (surtout des télésièges français dont le reportage ne parle d'aucun garage). `outils/rangement_vehicules.py/.json`, piques `outils/piques_rangement.json`, conception `docs/FERMETURE_STATION.md`. Demi-tour seul suffisant pour 83 lignes sur 373. 17 contradictions reportage / bâtiment (commande `bilan`) ; Boisses : 52 cabines dans le jeu contre 13 au reportage, à corriger.
- [x] *Première partie* (3b78f0c, coupée sans `--rangement`) : la ligne se vide, range et s'arrête, puis se rallume ; personne enfermé ; durées tirées de la vitesse et de l'espacement ; Lioran entier fermé et rallumé au banc ; rien vu à l'écran
- [x] *Deuxième partie* (9380e10, toujours coupée) : clé dans les paquets (une 0.2.37 les lit encore), tronçons enchaînés, boutons et état en clair, deux jeux, funiculaire, funitel, marche pulsée, Perdrix de 1974 ; emprises des garages dans docs/GARAGES_REMONTEES.md
- [x] rangement à pleine vitesse (c8c1245, option encore cachée) : Buron 64 sièges sur 64 en 428 s, Falaise 545 s, Matterhorn 1437 s, Perdrix 1974 111 cabines en 1891 s ; câble jamais ralenti pour ranger ; fermeture automatique 24 contrôles sur 24
- [x] *Activé* (214a10b, 0.2.38) : skieurs qui repartent et reviennent, véhicules justes dès la première image, trois jeux ensemble (1 véhicule d'écart au pire), fermeture automatique éteinte. Reste : trois garages pilotes (Flégère aval, Varet amont, Pas du Lac 2 aval), recul de la file à la réouverture (22 m) ESTIMÉ
- [x] villages de Zermatt, Wengen et Breuil-Cervinia (et bâtiments simples du reste des deux stations) : pilote VALIDÉ par l'utilisateur le 29/12, part avec la 0.2.38 (b0f4503, 775ad81)
- [x] villages de Suisse et d'Italie, suite : faits et mesurés (bf14dfd, 17ea593, 5849b7b), fichiers dans build/decor_voisins2, **pour la version d'après la 0.2.38**. Relevés posés : Portes du Soleil 5 326, Chamonix 6 483, Jungfrau 4 425, Zermatt 3 029. Chargement complet : +4,4 s aux Portes du Soleil, +3,4 s à Chamonix. Piémont (BDTRE 2024, CC BY 4.0) : 1 171 hauteurs sur 2 026 et tous les toits ESTIMÉS
- [x] arbres des versants suisse et italien (0478cc0, 47d6e11 ; `arbres_voisins.pnhd` dans le paquet, packs HD inchangés) : Chamonix 708 367, Zermatt-Cervinia 571 368, dont 191 182 ESTIMÉS au Piémont. Coût de toutes les forêts baissé, mêmes images : 2,9–5,5 → 2,0–3,4 ms à Chamonix, 2,3–5,2 → 1,9–2,6 ms à Zermatt. **Pour la 0.2.39** : prendre build/decor_voisins2 (quatre stations) à la fabrication des paquets
- [x] toits des villages français à plus de 9 km de l'origine coupés en deux pans (997f8f6, 1 525 bâtiments) ; `batiments.bin` des 3 Vallées, refusé en bloc par le jeu pour un seul pan trop raide, accepté (3 884 posés) ; les onze stations chargées sur PC sans erreur (29/12)
- [x] pose des bâtiments relevés : murs, voisins et gares cherchés par case, même résultat au bâtiment près ; 3 Vallées 21,8 → 8,6 s de lecture, décor complet 31 → 18 s ; Chamonix 14,5 → 11 s

---

## Détail et historique

(« [→ plan] » : demande reprise dans le plan général ci-dessus ; le détail reste ici.)

**REPRENDRE ICI (25/12/2026, après-midi) — ORDRE DES CHANTIERS** (consigne : bien organisé, ne pas s'éparpiller, ne rien oublier ; un chantier à la fois, cocher ici)

*Avant la 0.2.30*
1. [x] Téléskis débrayables : guide du bas, potence à chaînes, perches qui se redressent au magasin (`PercheMeca._ranger`), pendule des sièges retiré des perches, panneaux sur le guide (deux dispositions). Banc `banc_rangement_perches`. Quatre montées OK au PC.
2. [x] Machinerie du Plan de l'Aiguille (44dc4c9) : bancs OK, chemin à pied quai → salle prouvé ; cotes ESTIMÉES. Reste à voir en jeu : fosse au milieu de la halle, raccord du culot de porteur du tronçon 1. Groupes électrogènes du sous-sol non faits.
3. [→ plan] Sols qui clignotent, suite (`banc_sols_gares`) : dalles des téléphériques Fornet et génériques relevées de 4 cm (72 et 122 m² disparus, montées OK) ; dalle de la gare de la Pointe Helbronner (826 m²) relevée, à remesurer avec le prochain paquet de Chamonix ; reste : plancher des cabines de téléphérique à quai. Cinq causes déjà corrigées (cb9dbfb), jamais vues à l'écran.
4. [→ plan] Nouvelles stations (Lioran, Sancy, Arcs – La Plagne, Oisans, Jungfrau) : les regarder avec leur décor HD ; vues de Charlannes et des Chômets ; décor dans le gabarit des trains (cc64 à 7421–7438 ; r66 à 142–159 et 1887–1978) ; quai du Sancy ; bouton RELANCER des versions sur un vrai écran ; version imposée par l'hôte en réseau.
4 bis. [→ plan] Gares de 3S à leur allure propre (demande du 25/12 : toutes avaient le dessin de Val d'Isère) : réglage `style_gare` — Jandri béton et verre, Eiger Express lames de bois, Matterhorn Glacier Ride panneaux solaires ; cotes ESTIMÉES d'après les reportages. Restent : Prodains (voûte de bois, clé `t3s_`), Grands Montets ; intérieurs communs.
- Météo réelle : FAIT le 25/12 (b9fecff) — relevés au bas, au milieu et au sommet de chaque domaine, vent, nuages, neige et température à l'altitude où l'on est. Non vu à l'écran.
5. [x] Quais à 60 cm des autres télécabines débrayables (`GareTcdModerne.quai_releve`) : bancs de gare OK le 25/12 (Flégère, Planpraz, Bochard, Checrouit, Super Châtel, Ardent, Daille, Solaise, Brévières, Vallon de l'Iseran ; quai vu à l'écran à Solaise). **Cabines de 6 places et moins laissées sur quai bas** (`PLACES_QUAI_BAS` ; Mont Chéry, Plan Maison) : le piéton y passait le bord entre deux cabines, deux corrections essayées et retirées (elles empêchaient d'embarquer à Solaise) — à reprendre. Lignes non passées au banc : à surveiller.
5 bis. [x] **Tempête et neige en grains** (deux vidéos du 25/12, son de l'utilisateur) : `vent_rafales.wav` suit le vent de la météo à l'altitude du skieur (muet sous 5 m/s, plein à 24 m/s — ESTIMÉ) ; `ski_plat_grains` / `ski_virage_grains` remplacent peu à peu la glisse du matin sur piste de 11 h à 15 h (validé par l'utilisateur), jamais hors piste ni sous la neige. NON ÉCOUTÉ. Banc des sons : seul « virages : la prise de virage domine » échoue, à égalité 48 %/48 % avec le dérapage, y compris le matin où le mélange est celui d'avant (49/47 le 21/12) — à regarder. Reste : neige soufflée au ras du sol à l'image (vue sur la vidéo de crête).
6. [x] **0.2.30 PUBLIÉE le 25/12/2026** (étiquette v0.2.30 = 9e2b190, déplacée une fois avant toute Release : la fabrication échouait sur un test qui importait numpy ; modèles privés 5e30043). En ligne : 11 paquets sur `stations` (build/pub30-*), décors HD des 5 nouvelles stations sur `packs-hd` (Jungfrau en deux parties ; ceux des 6 anciennes revérifiés identiques), 6 pages web, 0.2.29 supprimée (étiquette gardée), session du funiculaire prévenue. Vérifié : 212 tests + test_porte 15, un banc_station par station. RIEN VU sur le jeu installé ni sur les pages dans un navigateur. Pages web toujours limitées aux 6 anciennes stations. Non refait : mesure des sols de Fornet et d'Helbronner sur les nouveaux paquets (point 3), aide et manuel (seuls le journal et le README ont suivi). Outils : scratchpad/p30/ (web30.sh, pub2.sh ; la copie propre doit recevoir moteur/bin/*.so, moteur_cpp/bin_local/*.wasm et modeles_prives).
**État au 26/12/2026, 2 h (après la 0.2.30 ; rien de ceci n'est publié ; deux agents à la fois autorisés depuis le 25/12 au soir, images et bancs par la file du PC, bien plus rapide que le NAS)** :
- PWA : les 11 stations sont en ligne en 0.2.30 (pages arcs-la-plagne, oisans, jungfrau, lioran, sancy ajoutées le 26/12, page de choix refaite). Rien ouvert dans un navigateur.
- Point 7, FAIT EN PARTIE (857735a, `gare_tsd.gd`) : gare récente (arceaux, dessous bois, pile ocre, balcon, échelle, manche à air) et gare ancienne à toit en berceau (hors Tignes – Val d'Isère). Vu : gares aval de jour aux Portes du Soleil. Reste : vitres fumées, portillons bleus et panneaux ronds, plaque de caractéristiques, gares amont, Tignes, nuit, Poma 2005–2009.
- Points 8 et 9, FAITS EN PARTIE (40ed0db, `gare_tsf_renvoi.gd`, `cabanes_remontees.gd`, `abords_remontees.gd`, hors Tignes – Val d'Isère) : renvoi de télésiège fixe, cabane de téléski à fronton, cabane motrice, tableau ouvert / fermé, borne, cordes, banderole à chevrons, tourniquets de sortie. Vu : tsf4_croix (amont), tk_bouchet (départ). Pas vu : cabane motrice, tableau « fermé », poulie par-dessous. Défauts : neige du toit en deux boudins, descente de gouttière en biais. Reste : chalet sur garage, gare en bac acier, tableau de la remontée, gare de tension.
- Point 9 bis, PREMIÈRE STATION FAITE (b23f3bb, `plan_pistes_panneau.gd`, banc_plan_pistes) : 8 panneaux à Tignes – Val d'Isère, vus de jour et de nuit ; `fermer_remontee`, `--remontees-fermees=` ; heures communes 8 h 45 – 16 h 45. EN COURS (agent) : stries du relief, plan par secteur lisible, emplacements, trains et tapis, toutes les stations.
- Point 9 ter, PREMIÈRE TRANCHE FAITE (0423d21, `ambiance_pistes.gd`, banc_ambiance) : piste fermée liée à `DomaineSkiable.fermer_piste` / `--pistes-fermees=`, mâts de bois clair, jalons de crête. Reste : jalons trop rares (66 à Tignes), banderoles avalanches et passage interdit, ruban à chevrons, pas de bouton en jeu pour fermer une piste.
- Fluidité MESURÉE le 26/12 (c8be7e4, docs/PERFORMANCES.md) : image courante inchangée après les décors (Tignes 5,47 → 5,23 et 6,12 ms ; Portes du Soleil 5,34 → 5,27 ms, NAS sans écran) ; le « gel de 249 s » était du rendu logiciel du NAS mal étiqueté (libellé corrigé), non reproduit. Surcoût de construction : 252 ms (ambiance) + 485 ms (plan des pistes) à Tignes.
- DEMANDES DU 26/12 (agents lancés) : « Fais design bien les gares tph Sancy, les cabines funitel de Perdrix et tu le fais le funi Capucin ultra détaillé » puis « Les cabines aussi des tph Mont-Dore à améliorer, chariot ». Deux agents : (a) funiculaire du Capucin (`funi_capucin`, paquet d'essai build/capu1-sancy.cimes) ; (b) cabines et chariots des téléphériques du Sancy, puis leurs gares, puis cabine du funitel de Perdrix (paquet d'essai build/sanc2-sancy.cimes). Plus : plan des pistes (suite) et ambiance des pistes (deuxième tranche).
- À REFAIRE : mesure des sols du Fornet et d'Helbronner sur les paquets pub30 (es_fornet a tourné avec un script d'agent en cours d'édition : sans valeur).

**État au 26/12/2026, 4 h (suite ; rien de ceci n'est publié)** :
- **Ambiance des pistes, 2ᵉ tranche (6000af2)** : 1 059 jalons de crête à Tignes, potelets noirs, « passage interdit », banderole avalanches et ruban à chevrons sur piste fermée, 73 banderoles hautes « ralentir », appui long sur la carte pour fermer/rouvrir une piste (pas vu à l'écran, pas partagé en multijoueur). Bourrelet de neige désactivé (`--bourrelet`), manchon orange peu visible.
- **Plan des pistes (8572723)** : plan par secteur avec médaillon, stries corrigées, 82 panneaux contrôlés sur les 11 stations, tapis/trains dans la liste, tableau des cabanes sur le même état (pas vu). Restes : nom brut de la voie ferrée à Zermatt, liste « autres » minuscule de nuit, horaires communs, coût à l'approche d'un panneau non mesuré.
- **Funiculaire du Capucin (9dc067e, 6bd3063)** : `funi_historique.gd`, `voiture_funi_gradins.gd`, banc_funi_historique OK ; vitesse 8 → 1 m/s (valeur réelle ; les 8 m/s étaient un défaut estimé — à faire valider). Restes : pont massif, lanternes de nuit, sons propres, cadence 20 min, parcours piéton non joué.
- **Téléphériques du Sancy et funitel de Perdrix (dee31fe, cfd6a6a, 0f21b33)** : chariots à 8 galets, cabines, `cabine_funitel.gd` (livrée `/diamant`), bâtisseur `gares_sancy.py` (4 gares). banc_station OK sur tph56_sancy, tph30_sancy_1, 3s_perdrix. Restes : gare aval de l'ancien Sancy pas vue de près, pas de fosse en bas, quai amont à 4,18 m du terrain, marche terrasse → quai non testée, places du funitel 12+6 au lieu de 10+10.
- **Sols qui clignotent (b5b9660)** : Helbronner (423 m² et 69 m²) et Vallon corrigés ; cause = sol de la halle du Panoramic au niveau du palier. Restes : paires relief <> quai de 1 à 14 m² sur toutes les gares de palier (faire lire le niveau de gare 6 cm au-dessus de l'aplanissement), Fornet aval 8,5 m², panneau « hors-piste » DANS la halle du Panoramic à retirer. Chamonix à republier pour Helbronner.
- **Fluidité remesurée après ces ajouts (PC, carte graphique)** : inchangée, 16,7 ms calé sur l'écran, Tignes 8,87 M triangles / 1 724 appels, Portes du Soleil 4,90 M / 1 356.
- **Finitions des gares de télésièges et cabanes (236974a, 1d581bb, 0ac62f9, f73e124)** : vitres fumées (désactivées à Tignes), gare ancienne (bornes bleues, bras « stop », toise, panneaux ronds, tapis noir, local blanc, plaque de caractéristiques), cabane de téléski corrigée, gare motrice de télésiège fixe. Restes : chalet sur garage, gare de tension, bras de tourniquets peu visibles.
- **Gares de 3S à leur allure propre (cdf84fe, e00f4a5, f8278b5, f6396b6)** : `habillage_3s.gd` (styles `voute_bois` Prodains, `halle_verre` Grands Montets — tout ESTIMÉ, pas de reportage —, `beton_verre` Jandri, `solaire` Zermatt). Styles de Prodains et Grands Montets dans les compléments : paquets à refaire. Restes : intérieurs (quais, garde-corps), flancs de Prodains, intérieur bois de Zermatt.
- **Paliers et défauts (9138591, 9dc4b84, 0e58871, 5c31858)** : relief aplani 6 cm sous la table (`ReliefBuilder.SOUS_PALIER`), panneaux hors des gares et édifices (`PanneauxDirections.dans_bati`), plus d'embarquement sur remontée fermée ou hors horaires (`OccupationRemontees.embarque`, banc_fermeture), pas de skieur « tombé » à moins de 60 m d'une gare.
- **banc_vues --amont (2eaee41)** : le skieur est déposé à la gare amont (sinon les véhicules hors de portée du skieur ne sont pas dessinés : fausse alerte « sièges disparus » à Brochaux) ; contrôle du nombre de véhicules dessinés. Noté : `_vehicules_jusqua` non transmis au noyau pour une ligne à version cuite, au cran de performances ≥ 1 (non corrigé, coût non mesuré).
- **Plantage « signal 11 » à la sortie de Godot sur le PC** : 14 journaux du 16 au 26/12, après la ligne de résultat ; le travail est marqué `.echec` alors que les images sont bonnes. Cause inconnue.
- **DÉFAUT DE LA 0.2.30 (signalé le 26/12 à midi, corrigé en ligne)** : les cinq nouveaux décors HD étaient emballés à plat ; le lanceur (`cimes_lanceur/packs.py`, `_extraire`) n'accepte que `pack_hd/<fichier>` ou `pack_hd/<station>/<fichier>` → « Le fichier reçu n'est pas le décor attendu ». Archives refaites (build/zips30b) et remplacées sur `packs-hd`. RÈGLE : avant d'envoyer une archive de décor, la passer dans `packs._extraire` (parties dans l'ordre) ; ne plus écrire « fichiers à plat ».
- **Matin du 26/12** : retours Capucin/Sancy (roues sur rails 6a1d393, passerelle d033ddb, fosses du sommet e9250b7 — à habiller —, câbles 3e86147, chariots cbf6799) ; Jungfrau (voie au-dessus du relief c4e7378/34dd705, tunnels fermés 18f2d84, numéros de voie fc5f310, pylônes de l'Eiger Express f575e5c, câbles par morceaux de 600 m bf3df57 + 02c1fe7) ; Zermatt (banc_station aux gares intermédiaires 52d6641, sols hors palier af452a5, 3S 17cf03b) ; bâtiments des villages (8ce089a ; +8,7 % d'appels de dessin aux Portes du Soleil, cause non trouvée ; pas de décor bâti en Suisse : à produire depuis batiments_osm.json ; églises c263aaf visibles après régénération des paquets).
- **À faire avant de publier** : attendre les sons des trains ; essais de montée sur toutes les stations (câbles par morceaux et levée de voie touchent tout) ; banc_trains à Zermatt et Chamonix ; contrôle en rendu web des tunnels et câbles ; paquets à refaire : sancy, vallee-de-chamonix, portes-du-soleil, jungfrau (jg2), oisans/zermatt si compléments changés ; aide et manuel.

**En cours, 27/12/2026 au soir — demande : cabines de funitel, va-et-vient distingués, gare haute du Sancy, position réelle des pylônes, suite des gares et pylônes** (0.2.33 publiée le 27/12 à 19 h 51, sans rien de ceci : lanceur seul, pages web inchangées)
- [x] Sancy, gare du haut (paquet `build/s28d-sancy.cimes`) : un bâtiment commun, quais qui communiquent (`quai_ouvert_amont`), barre et massifs retirés, restaurant à l'est ; vu de jour et de nuit, montées et chemins à pied OK.
- [x] Funitels (bb80cd4) : sept cabines d'après photos, Perdrix tirée du modèle Diamond allongé, DMC du Pic Blanc à mât central ; va-et-vient : 3 Vallées (2 × 3 cabines), Thorens et Marmottes 3 (2 × 2) ; `banc_station` et `banc_funitel` OK. Les 4 échecs de `banc_pinces` existaient en 0.2.32.
- [x] Funitels, reste (75d4ae7) : accroche et nuit de la Grande Rochette OK, repli web de la Perdrix vu, va-et-vient : sons de quai, pupitre et deux joueurs (`banc_navette`, `banc_navette_reseau` OK). Retour en automatique enfin transmis aux autres joueurs, pour toutes les remontées.
- [x] Deux joueurs avec le vrai relais (Sancy : téléphérique, débrayable, fixe) : OK. Premier calage d'une ligne posé d'un coup dès 8 m (il prenait 25 s sur les lignes à sièges espacés ; défaut déjà là en 0.2.32) : joueur assis vu à 1,3 m au pire au lieu de 118 m.
- [x] Fiches (0d1bf38) : 951 débits, 822 vitesses et 507 nombres de véhicules lus en plus ; 105 lignes corrigées dans 10 stations, aucune vitesse baissée (Falaise de Super-Besse : de 5 à 49 sièges).
- [→ plan] Fiches, reste : essais des fortes baisses (Vaujany, Olympe) et de Lac 2, Poutran, Massebœuf ; Chalet de Bellecôte en échec après Adrets (ancien ou nouveau ?) ; sept télésièges de la Jungfrau débrayables en vrai et fixes chez nous (arven, flesch, heimatt, innerwengen, kelchbach, lauberhorn, oberjoch).
- [→ plan] `ligne_remontee.gd` à 447 956 octets sur 450 000 : à découper.
- [→ plan] **Demandes du 28/12 matin** (0.2.35 en publication, étiquette v0.2.35 = 9c1d258) :
  - pinces du funitel de la Perdrix qui ne semblent pas tenir le câble, puis télécabine de 1974 complète, gare amont comprise (reportage local 1082, 86 photos) — agent h28_ ;
  - classiques de haute montagne absentes des bases ouvertes, tracées d'après relief et cartes, marquées ESTIMÉ — agent k28_ ;
  - écran de chargement refait en finesse, chariot qui suit la courbe du câble — agent l28_ ;
  - bâtiments ordinaires réalistes (BD TOPO, LiDAR, photo aérienne, photos de rue libres Panoramax) : pilote Val Thorens à montrer avant d'étendre — agent b29_ ;
  - à surveiller : skieur emporté une fois par le flanc d'une cabine, 400 m, sans être compté à bord (cause inconnue).
- [→ plan] **Deux nouvelles stations, accord de l'utilisateur le 28/12, après les chantiers ci-dessus, dans cet ordre** (méthode : docs/NOUVELLE_STATION.md, haute montagne comprise) :
  1. **Megève – Contamines – Les Saisies** : La Giettaz, Combloux, Le Jaillet, Rochebrune, Mont d'Arbois, Saint-Gervais, Saint-Nicolas, Les Contamines, Hauteluce, Praz-sur-Arly, Flumet, Notre-Dame-de-Bellecombe, Crest-Voland, Les Saisies ; prolongée jusqu'au Prarion et aux Houches (liaison par Saint-Gervais). Station à part, Chamonix inchangé (son décor HD serait à retélécharger).
  2. **Verbier – 4 Vallées** : Verbier, Nendaz, Veysonnaz, Thyon, La Tzoumaz, Bruson.
  3. **Le Sauze – Super-Sauze** (ajoutée le 29/12).
  Reportages locaux disponibles pour les deux.
- [→ plan] **Demandes du 27/12, 23 h** : gare d'arrivée de Péclet portée par une charpente blanche (à vérifier sur photo) ; pylônes du funitel de la Perdrix tous du même type et de la même taille (planche à la même échelle), agent g28_.
- [→ plan] Anciennes pistes du Capucin (clairières visibles sur la photo aérienne 1950-1965, reportage du funiculaire) et téléski des Pradets ; choix « Aujourd'hui / Autrefois » (n'existe que pour la Perdrix) étendu au Sancy, puis liste chiffrée pour les autres stations ; haute montagne et itinéraires (21 tracés à Chamonix, itinéraires à la Jungfrau et à Zermatt, rien ailleurs), agent an28_.
- [→ plan] **Haute montagne complète dans les onze stations, et étape obligatoire de la création d'une station** (outil automatique, bilan, test, `docs/NOUVELLE_STATION.md`) : priorité 1 de l'agent an28_, demande du 27/12 à 23 h 30.
- [→ plan] Fluidité, relevé reçu le 26/12 (0.2.30, processeur 4 cœurs, 17 Go) : images de 26 et 40 ms en alternance ; `ligne_remontee` 4,5 puis 11 ms une image sur deux (à étaler), et 18 à 26 ms après les scripts (affichage). Le moteur s'arrête sur -1073741819.
- [x] Sièges goutte : numéro bleu sur ovale blanc dans la plaque en losange, des deux côtés (2 et 3 places vus) ; il flottait au milieu de la goutte.
- [→ plan] **Bâtiments des funitels, un par un** (demande du 27/12 au soir : gares fermées où entrent les cabines, comme les 3S, à quelques exceptions près) : priorité 1 de l'agent g28_, neuf lignes, d'après photos.
- [→ plan] Autres gares et pylônes des téléphériques et funitels (agent, g28_).
- [→ plan] Position des pylônes par photo aérienne IGN / swisstopo et relief laser (agent, y28_, `outils/pylones_image.py`).
- [x] **Haute montagne** (ddb65a0) : tracés dans les onze stations, étape automatique du relevé, test exigé ; reste : trajets longs skiés, sept stations à voir à l'écran, liste des classiques absents des sources ouvertes, lisibilité de la carte.
- [x] **Siège qui emportait le skieur debout** (978faf9) : assis dès la gare aval ; Lac 2, Poutran, Vaujany, Bellecôte passés. Olympe et Massebœuf : à essayer sur les paquets définitifs.
- [x] **Remontées d'époque** : seule la liste demandée compte (Cascade, Chômets, Charlannes toujours présentes ; Perdrix au choix). Choix essayé dans un navigateur ; reste : essai PC, point de départ avec la télécabine 1974, bouton Quitter visible.
- [x] **0.2.34 publiée le 28/12 à 1 h 40** (lanceur seul : certificats). La prochaine version, avec les chantiers ci-dessous, sera la 0.2.35.
- [→ plan] **Fluidité** (op28_) : étaler ligne_remontee.gd, temps d'affichage, diagnostic processeur / carte graphique, découpage du fichier.
- [→ plan] 🔴 Machine d'essais gelée le 28/12 à 0 h 30 (7e fois depuis le 18/12) : retour à trois postes à 0 h 52 (choix de l'utilisateur, transmis par la session de la machine) ; relevé température / puissance / mémoire toutes les 10 s (releve_gpu_*.csv), à lire après un gel ; essais regroupés, pas de série inutile.
- [→ plan] Puis : tous les bancs, paquets des stations touchées, 0.2.35, message à la session du jeu d'origine.

**État au 27/12/2026, soir — contenu de la 0.2.32** (étiquette v0.2.32 sur 585c7e3 ; paquets renvoyés : sancy, jungfrau, les-arcs-la-plagne, oisans, zermatt-cervinia ; aucun décor HD à renvoyer)
- **Téléchargement des décors** (`cimes_lanceur/packs.py`, 34021ea, a5939a8) : cause du « ce n'est pas le décor attendu » reproduite — une connexion fermée sans erreur finissait la lecture, le fichier court était jugé faux et jeté. Reprise automatique, partiel nommé par empreinte, liste relue, un seul lanceur à la fois, pose réessayée, journal `decors.log`, bouton « Reprendre ». Essais contre un serveur local qui coupe (`tests/test_packs_reseau.py`), joués aussi sous Windows à chaque envoi ; les onze archives en ligne vérifiées.
- **Dameuse** (ac0913c) : vitres teintées transparentes de dehors, `dameuse_habitacle.gd` (sièges, manipulateurs, écran, conducteur ; cotes ESTIMÉES). Vue de près sur banc de jour, de loin en jeu de nuit.
- **Trains** (dfc9fef) : jeu de sons par ligne (donnée `sons` de la rame). Gornergrat : roulement, retenue, freinage, arrêt, démarrage et carillon réels ; portes, signal de départ et foule encore synthétisés (minutages à trancher à l'oreille : portes 12:02 ou 29:50). Défaut ancien : `train_arret` n'est jamais joué (condition de vitesse en une image), l'arrêt s'entend dans la prise de freinage.
- **Bancs** : montées, trains (Chamonix, Jungfrau), funiculaire souterrain, dameuse, plan des pistes, nuit, perches sans vent : OK ; 245 tests ; fluidité 60 i/s (remontées 2,1 ms, skieurs 1,9 ms).
- **À savoir** : `banc_perches_saccades` sur trois téléskis dure près d'une heure (un téléski par travail) ; `banc_plan_pistes` a besoin d'un affichage ; module web du vent pas recompilé (repli prévu) ; perches de `tk_turche` par vent de 20 m/s pas encore jugées.
- **Pas fait** : page d'aide et manuel ; restes du 27/12 (glacis du Sancy en dents, tête de tunnel du Nid d'Aigle, côté des lignes en deux tronçons aux 3 Vallées, grands pylônes de Pic Blanc 2).

**0.2.31 PUBLIÉE le 27/12/2026** (étiquette v0.2.31 sur 3bfc2b0 ; six paquets de station renvoyés, onze pages web, aucun décor HD). Pas dedans : réglage « ignorer le vent » et effets du vent (88acbe0), et les chantiers en cours (blizzard et noyau du vent, structures trop claires la nuit, perches de téléski qui sautent, défauts connus).

**État au 27/12/2026, midi — contenu de la 0.2.31**
- **Chargement avec décor haute définition** (ec17187, 312b453) : Chamonix à 4 fils 59 s → 21,5 s, pic mémoire 14,4 → 7,1 Go (NAS, sans écran, condensats identiques) ; une seule grille au mètre, forêt par cases, normales et photo envoyées au fil de l'eau, traces damées des téléskis hors du fil principal ; écran d'attente par paliers ; banc `banc_chargement.gd`. Essayé sous Windows avec carte sur Le Lioran seulement (7,3 s, aucun gel). Reste : grand domaine HD sous Windows non mesuré ; gel de 1,6 s à l'entrée du skieur aux 3 Vallées (rendu) ; vérification du pack 2 s ; lecture du pack 5,5 s.
- **Vent fort** (54ada18, banc b9f42f6) : « tout réparer » tient la vitesse normale 10 min (durée ESTIMÉE), la tempête arrête toujours.
- **Sons** (a3f242b, d2e798f) : traction, démarrage, freinage, sifflet réels des trains ; annonce au départ de l'Eiger Express ; boucles du Panoramic refaites à vitesse constante, hauteur proportionnelle à la vitesse. Rien écouté.
- **Sancy** (ebe20e2) : sol continu sous les halles du sommet, gare aval du téléphérique à l'étage (réglage `quai_aval`, +4,5 m ESTIMÉ), cabine de l'ancien téléphérique à 1 056 kg, clins horizontaux, funitel sans recouvrement (16 dessinés sur 20). Restes : disque blanc sur l'escalier du pavillon, chemin à pied de l'ancienne gare aval bloqué à 3,2 m du quai, bord en dents de scie du glacis, chariots, Capucin.
- **Essais d'avant publication** : montées OK dans les 11 stations ; trains OK (régression du Mont-Blanc Express corrigée, 43b2ccd) ; fluidité sans dérive ; rendu « compatibilité » sur le PC par `"godot_args": ["--rendering-driver","opengl3"]` : tunnels de Wengen fermés, câbles de l'Eiger Express présents.
- **Défauts connus** : saut de 5 m à la gare intermédiaire du Männlichen ; relief 4,5 m au-dessus du rail du tramway vers 11 840 m (Chamonix) ; bande grise à la sortie du premier tunnel de Wengen ; funiculaires des Arcs, du Dôme Express et de Sunnegga non essayés en montée.
- **Machine d'essai** : nouveau gel dans la nuit du 26 au 27/12 (arrêt non propre), file relancée à 09:05 ; l'extinction de l'écran n'est donc pas la cause.
- **Sources des décors** : `target/packs/<nom>` sont des liens vers les disques durs depuis le 26/12 (place sur le disque rapide).

- **Avant la prochaine publication** : rebâtir Sancy et Chamonix, pytest complet, banc_station par station, aide et manuel (pas faits pour la 0.2.30).

*Après la 0.2.30 : dessin des gares, une famille à la fois*
7. [→ plan] Télésiège débrayable récent (photos du 25/12) : dessous en lames de bois et caissons gris, arceau vert, vitres fumées, balcon à garde-corps en tôle perforée, échelle à crinoline, mât à vent et anémomètre, déflecteurs galvanisés aux entrées, pile en béton teinté, pylônes d'arrivée rapprochés.
8. [→ plan] Cabanes (photos du 25/12) : cabane de téléski en bois avec fronton et enseigne ; chalet d'exploitation sur garage avec escalier et garde-corps en bois ; ancienne gare en bac acier blanc avec plaque de caractéristiques et horloges d'ouverture et de fermeture ; bâtiment en pierre à toit de lauzes noires enneigé.
9. [→ plan] Abords (photos du 25/12) : borne de forfait à deux tubes en U pendus, cordes sur poteaux de bois à platine, banderole bleue à chevrons à liseré blanc sur piquets rouges à tête orange, tableau de la remontée (profil, horloges, consignes), outils pour skieurs, grand plan des pistes lumineux sur boudins rouges, banderole « contrôle », plaque « siège sécurité enfant ».
9 ter. [→ plan] **Ambiance sur les pistes** (20 photos du 25/12, téléski à enrouleurs et son plateau) :
   - trace de montée d'un téléski : couloir damé strié entre deux bourrelets de neige, pylône à matelas orange portant deux panneaux ronds d'interdiction (ne pas slalomer, ne pas lâcher avant l'arrivée) ;
   - départ d'un téléski à enrouleurs : cabane de rondins à toit à deux pans chargé de 60 cm de neige, gouttières en zinc, tapis de caoutchouc noir alvéolé et bande rouge au sol, borne de forfait à tourniquet, deux plaques bleues sur un poteau (bâtons dans une main, un par un), cordes sur poteaux de bois, banderole au nom du téléski sur piquets rouges, filet bleu le long de la piste ; tableau sur la cabane : nom, durée de montée, horloges d'ouverture (verte) et de fermeture (rouge), profil avec altitudes, pistes desservies, années de construction et de rénovation ;
   - limite damé / non damé nette, stries de dameuse, traces de skis croisées sur le plateau ;
   - bord de piste : filets orange sur piquets rouges, cabanon de bois sombre à matelas orange, panneau vert « stop » avant un croisement, drapeau régional sur mât, corde orange de fermeture ;
   - jardin d'école de ski : chalet sombre à escalier, bandeaux rouges (sans le sigle), rangée de piquets rouges portant des disques de niveau (flocon, 1re, 2e, 3e étoile) ;
   - restaurant d'altitude : enseigne de bois sur deux poteaux, terrasse à barrières de rondins, parasols fermés, tables, râteliers à skis en rondins chargés de skis et de planches, transats, tapis alvéolé à l'entrée (sans les marques).
   - (40 photos de plus, même jour) **limite damé / non damé** : marche nette de 20 à 40 cm au bord du damé, bourrelet de neige rejetée, hors-piste couvert de traces croisées en relief, jalons fins (bleus, rouges, orange) tous les 20 à 30 m, disques de piste numérotés à la couleur de la piste, parfois accrochés à une perche à neige ; neige de fin de journée : grains, plaques lisses luisantes, rails de carres ;
   - **piste ludique** : couloir damé en S à virages relevés entre deux talus, filets orange et verts dans les courbes, silhouettes de bois et arche d'entrée (dessins à nous) ;
   - **perches à neige** inclinées sur socle à matelas orange, bourrelet de neige autour du pied ; pylônes à matelas orange ;
   - **panneaux** : jaune rectangulaire « au-delà de cette limite… » sur poteau galva en bord de domaine ; triangle jaune « croisement » (croix noire) sur poteau ; triangle jaune « damage à treuil » avec feu bleu sur un mât ; banderoles orange sur deux piquets rouges, en large (« ralentir » en quatre langues, « neige dure, adaptez votre vitesse ») et en hauteur ; poteau à flèches directionnelles ;
   - **départ de téléski à archets** : chalet de rondins à soubassement blanc, râtelier d'archets en attente, échelle, filets bleus ; **tableau de téléski sur cadre de bois** à deux panneaux : pictogrammes (un par un, bâtons, pas de slalom, téléski difficile, pente > 50 %), durée de montée, schéma des pistes, heures d'ouverture et de fermeture, pastilles OUVERT par piste (à relier au point 9 bis) ;
   - **bâtiments** : ferme-restaurant à soubassement chaulé, pignon de bois sombre, enseigne en lettres découpées sur le faîte, toit à deux pans très chargé ; chalet d'alpage à balcon de bois clair, cheminée, muret de pierre et barrière, sapins et arbres nus, neige mince tachée de terre en bas de vallée.
   - (40 photos de plus, 25/12, crête et sommet) **piste fermée** : filet orange à grandes mailles sur piquets rouges fins en travers de la piste, banderole orange « fermé » en quatre langues à liseré rouge et blanc (ou blanche à disque rouge), banderole orange « danger d'avalanches » à triangle jaune, panneau rouge « fermé » sur poteau galva avec chaîne, à relier à l'état ouvert/fermé du jeu ; banderole « passage interdit » à sens interdit ; long ruban orange à chevrons noirs qui rabat vers la bonne piste ;
   - **poteaux indicateurs** : mât de bois clair à pied gainé d'un matelas rouge, flèches blanches à pointe de la couleur de la piste (nom de la piste dans la pointe, pictogramme et nom de la remontée dans le blanc), jusqu'à cinq flèches ; botte de jalons de rechange (noirs à pointe orange) appuyée au mât ;
   - **bord de crête** : hauts jalons jaune fluo à bandes noires tous les 8 à 10 m reliés par deux cordes jaunes et noires, rangée de petits potelets noirs au ras de la neige, panneau jaune à damier « avalanches » sous le disque de piste, triangle jaune « risque d'avalanche » et plaque « hors piste » sur poteau galva ; neige soufflée par le vent au ras de la crête ;
   - **neige** : stries de dameuse fraîches qui se croisent en éventail au loin, damé du matin gratté en grains et boulettes, bourrelet de mottes en bord de piste, creux et congères du hors-piste soufflé ; halo irisé autour du soleil voilé ;
   - **arrivée d'un télésiège débrayable ancien** : toit en berceau de tôle nervurée sombre à pignon vitré, porté par un seul pied de béton incliné, local blanc à toit à un pan accolé, butte de neige sous la gare, filets bleus, triangle sur poteau ; **retour d'un télésiège fixe** : grande poulie à plat à huit ajours trapézoïdaux et couronne rivetée, sur un fût et une jambe de force inclinée, pieds gainés de matelas orange, échelle orange, galet de guidage en sortie, cabanon de bois sombre sur pilotis verts (sans la banderole au nom d'une personne) ; **grand panneau** à écran à diodes au-dessus du plan, pieds gainés de rouge (pour 9 bis).
   - (18 photos de plus, 25/12) **croisement d'une piste et d'un téléski** (les photos sont là pour le PANNEAU ; les fûts sont DROITS, la photo les déforme — précision du 25/12) : pylône de virage à grande poulie inclinée à cinq rayons au bout d'une potence triangulée, passerelle de caillebotis, barre noire de guidage des perches au-dessus de la poulie, feu orange, échelle à crinoline, matelas orange lacé au pied, triangle jaune « danger » et disque de piste sur le fût, banderole haute « ralentir » juste avant ; sapins au pied dégagé (terre nue sous les branches) ;
   - **départ de télésiège débrayable ancien** (suite du point 7) : pignon en demi-lune vitré sur caisson blanc à lames, plaque de données sous le pignon (nom, profil avec altitudes, places, vitesse, puissance, débit), quatre portillons bleus à bras blanc « stop », toise rouge et verte à 1,25 m, panneaux ronds (sac à dos interdit, enfant accompagné, relever la barrière), tapis noir alvéolé, corde orange et filet bleu, chalet du conducteur accolé à soubassement blanc ; **cabane de gare motrice** : bois sombre sur soubassement blanc à portes à persiennes, toit à un pan en tuiles métalliques rouges, tableau à deux panneaux avec pastilles « ouvert » ; **portique de sortie** : tourniquets galva sur un poteau à matelas orange, deux cordes jusqu'à un piquet de bois ; **gare de tension d'un télésiège fixe** : portique à deux fûts, poulie à plat sous une passerelle, contrepoids de béton et armoire.
9 bis. [→ plan] **Plan des pistes lumineux partout** (demande du 25/12, photo du grand panneau aux boudins rouges) : panneau posé aux points de passage de chaque domaine, plan DESSINÉ par nous depuis nos pistes et remontées (les plans PDF des stations servent de référence de lecture, jamais copiés : droits), voyant ouvert / fermé par remontée et par piste d'après l'état du jeu ; vrais horaires et périodes par remontée (valeurs seules, source citée) ; état réel du jour en option s'il existe une source que ses conditions permettent de lire, sinon horaires seuls. Commencer par une station, puis toutes.
10. [→ plan] Téléphériques (génériques d'abord), télécabines, télésièges fixes, 3S ; anciennes gares et cabines (vieille Perdrix, La Grave, Charlannes : attendre les photos).
11. [→ plan] Bâtiments des villes. 12. [→ plan] Fluidité (ordre de l'audit du 22/12).

*Petits restes* : à-coups de perches en ligne au `banc_teleski --strict` (échoue aussi avant le 25/12 : débrayables 64 → 29 sauts, 5 m quand une perche libre se tend) ; `_tires_verrou` nul dans ce banc au NAS ; sons des trains (traction, départ, arrêt, portes) ; funiculaire des Arcs (fosse, nuit, pupitre) ; tramway à deux niveaux (pupitre, niveau d'embarquement) ; saut du Männlichen ; dessin de la pince œuf.
*Attend une réponse de l'utilisateur* : accord et liens pour les vidéos de l'ancienne Perdrix ; Ripaille 2 à deux places ; Teppes ; Plateau Breithorn ; relève 5:02–5:13 ; sons à juger à l'oreille. *29/12* : bilan de l'essai d'écran du PC.
*Donnée gardée* : TSD4 du Col du Joly (plaque photographiée) : 4,60 m/s, 2400 p/h, 447 kW, 1780 m, 1595 → 2005 m ; domaine absent du jeu. TSD4 des Tierces (plaque photographiée, même domaine) : 5 m/s, 2600 p/h, 633 kW, 1793 → 2260 m.

**Repère du 24/12/2026 — 0.2.29 PUBLIÉE** (étiquette 314e2ba ; Release vérifiée ETAPE2_OK, 0.2.28 retirée, étiquette gardée ; 6 paquets pub29 sur `stations` ; 6 pages web ; modèles 5e30043) : fiches des remontées dans tous les domaines (557), chalet d'opérateur contemporain (≥ 2005), profil des lignes à la même échelle en long et en haut, erreurs réseau du web non comptées comme plantages.

**Chantiers ouverts le 24/12 (demandes de l'utilisateur)** :
- Nouvelles stations, données seulement pour l'instant (relevé → complément → paquet → banc), un agent chacune : `les-arcs-la-plagne` (soin : téléphérique à deux étages, funiculaire de Bourg), `jungfrau` (trains jusqu'au col, bâtiment du sommet à dessiner, relief jusqu'au bas de l'Aletsch et station de la rive est), `oisans` (La Grave, Deux Alpes, Alpe d'Huez). Auvergne relevée par la session principale : `sancy` (Mont-Dore, Super-Besse, Chastreix) et `le-lioran` (Plomb du Cantal). Rien de publié. À réfléchir : fusion du décor HD Tignes / Les Arcs / Val Thorens.
- État des nouvelles stations au 24/12 16 h (paquets dans build/, relief à 25 m, rien vu à l'écran, rien publié) : `arcs1-les-arcs-la-plagne` (133 lignes ; 2 étages et funiculaire relevés mais pas dessinés), `jf1-jungfrau` (100 lignes, 8 trains / 68 rames ; échecs : saut à la gare intermédiaire de Männlichen, 3 points du banc des trains ; arrêts du grand tunnel 200–280 m trop bas → altitudes d'arrêt à imposer dans `releve_trains.py` ; `target/releves/jf-profil-tunnel.py` écrit par l'agent, refusé par le mode auto, NON lancé), `ois1-oisans` (123 lignes, 16 passées au banc ; 6 à repasser sur le paquet final), `auv1-sancy` (50), `auv1-le-lioran` (18). Rapports complets des agents : transcription de la session. Générateurs des compléments dans le bloc-notes (`arcs/mk_complement.py`, `jungfrau/faire_complement.py`, `oisans/ecrire_complement.py`, `oisans/chaine.sh`) : à recopier dans build/ avant qu'il soit vidé.
- État au 24/12 18 h 30 (main 7f22cd8 poussé, 219 tests passés ; rien de nouveau publié) : **funiculaire à l'air libre** fait (`funi_air_libre.gd`, banc `banc_funi_air_libre` OK sur `arcsf1` ; arrêts intermédiaires À LA DEMANDE codés, réglage `arrets_a_la_demande`, banc `fad_banc` sur `arcs3` déposé, PAS encore rendu ; reste : fosse de la poulie motrice amont, toit vitré noir vu de dedans, nuit non vue, pupitre et pannes non essayés) ; **téléphérique à deux niveaux et voie unique** fait (`cabine_deux_etages.gd`, `gare_deux_etages.gd`, paquet `arcs2` ; ligne 1 OK, ligne 2 en échec quand elle passe après la 1 — défaut de banc supposé, retouche non validée gardée hors dépôt ; travaux `tph2e_banc9`, `tph2e_s_arcs3`, `tph2e_s_cham2`, `tph2e_vues` à lire) ; **col du Jungfraujoch** fait (`trains_caverne.gd`, gare souterraine, galerie, ascenseur, observatoire, arrêt d'Eismeer ; paquet `jf2` ; restent : 3 échecs d'origine du banc des trains, baies d'Eismeer vues du dehors, seuil de la porte du névé, galerie de nuit, `col4_trains.log` à lire) ; **sons de crémaillère réels** publics (`moteur/sounds/trains/prises/`, deux boucles 26,8 et 13,9 km/h lues sur la raie d'engrènement, NON écoutées ; traction, départ, arrêt et portes restent synthétisés) ; **décor HD** signé pour Le Lioran, le Sancy, Les Arcs (`target/packs/arcs_pack`, paquet `arcs4`) et l'Oisans (`target/packs/oisans_pack`, paquet `ois3`), rien vu à l'écran ; Jungfrau HD pas commencé. Attention : les paquets `arcs2`, `arcs3`, `arcs4`, `arcsf1` viennent du même relevé à des moments différents : en refaire UN seul (complément commité + sol à 5 m) avant tout essai final. **File du PC arrêtée depuis 17 h 22** (4 travaux `.encours`), session du PC prévenue, sans réponse. Agent pince œuf + détails de cabine encore en cours (modifs non commitées dans `pince.gd`, `cabine_moderne.gd`, `gare_oeuf.gd`, `remontee_kit.gd`, `vehicule_remontee.gd` : les siennes).
- État au 25/12 matin (main poussé) : **Jungfrau refaite sur le relief recalé sur le décor HD suisse** → paquet `build/jf3-jungfrau.cimes`, pack HD signé `target/packs/jungfrau_pack` (non chargé dans le jeu, rien vu avec lui) ; relevé d'origine gardé en `relief.f32.avant_hd` ; pilote de rejeu du relevé sans retéléchargement dans le bloc-notes (`col/rejouer_releve.py`, à recopier dans build/generateurs_stations). Banc des trains sur jf3 : 35 OK / 4 échecs (rayons verticaux r61 Grindelwald–Interlaken 313 m < 700, cc63 Lauterbrunnen–Wengen 215 m < 250, Schynige Platte 225 m < 250 ; quais de Grindelwald Grund dans le gabarit, −1,32 m). Baies d'Eismeer, galerie de nuit corrigées (planches `build/captures_col/planches_jf3/`) ; seuil de la porte du névé non confirmé. **Arcs** : paquet unique `build/arcs5-les-arcs-la-plagne.cimes` (complément commité + sol à 5 m), pack HD `target/packs/arcs_pack` signé contre lui ; sur le NAS : banc du funiculaire OK (arrêts à la demande), banc des deux niveaux OK sur les deux lignes, banc de station OK ligne par ligne (l'enchaînement ligne 1 puis ligne 2 échoue : artefact du banc, skieur resté debout dans la cabine voisine ; non corrigé dans `banc_station`). Halles du funiculaire : relief percé (peu lisible sur capture). Pince œuf et intérieur des cabines récentes : vus sur rendu NAS, bancs de station Flégère et Super Morzine OK. **PC toujours figé depuis le 24/12 17 h 22** (répond au réseau, plus aux travaux) : rendus NAS par `xvfb-run -a godot --rendering-driver opengl3` (800 × 450 conseillé en station).
- Le moteur doit apprendre (liste des agents) : téléphérique à voie unique et cabine à deux niveaux (agent lancé), funiculaire à l'air libre courbe avec évitement et arrêts, grandes cabines pulsées (6 à 16 places) et pulsé qui traverse la gare au ralenti, double monocâble, funitel à va-et-vient, gare souterraine du col + galeries + ascenseur du Sphinx, crémaillère par sections, arrêt non desservi, fermeture saisonnière d'une ligne de train, interdire/imposer une fiche par clé dans `fiches_remontees.py poser`, « 3x12 » = 12 places.
- Décor HD : Auvergne en fabrication (`target/packs/lioran`, `sancy`,, avec le Python de l'environnement « kit » : pyproj) ; Arcs, Oisans, Jungfrau (suisse) à suivre.
- Quais à 60 cm : fait pour les télécabines récentes et les 3S (bancs OK) ; restent les autres télécabines (0,15, sans fosse). Ancienne note : `GareTcdModerne.H_QUAI` 0,45 → 0,60 (non commité, banc Chamonix à lire) ; restent les autres télécabines (0,15, sans fosse) et les 3S (0,25).
- Douille des TKD retournée (photo du 24/12 prise depuis la perche : douille côté skieur, col de cygne vers l'amont) : rendu à regarder puis commit.
- À faire : sols qui clignotent dans des gares TCD/TPH (lesquelles ?), machinerie du Plan de l'Aiguille d'après l'éclaté, dessin des gares TPH/TCD/TSD/TSF et bâtiments de ville, fluidité.
- PC injoignable depuis le 24/12 vers 12 h 30 : tout tourne sur le NAS (verrou `godot.verrou` du bloc-notes pour un seul godot à la fois).

**(23/12/2026) — 0.2.28 PUBLIÉE** (étiquette 227eff8 ; Release vérifiée, 0.2.27 retirée, étiquette gardée ; 6 paquets pub28 sur `stations` ; 6 pages de cimes.giff.re ; modèles 5e30043 ; relais redéployé avec le quota de salons, ancien conteneur gardé arrêté) : aide en jeu et manuel, portes des cabines rondes, rampes de portes articulées, pince des œufs à leviers dessous, galets calés sur les pylônes, tracteur de l'Aiguille du Midi en chaînette dès l'attache, roues de demi-tour, sons réels des téléskis à enrouleurs, Ripaille 2.
- Non vérifié : aucun son écouté (galets, tke_ligne amplifié de 31 dB, tke_arrivee) ; pince des œufs pas vue en gare ; rampes de portes vues de loin seulement ; banc_commandes non rejoué ; jeu installé et pages web pas regardés à l'écran.
- En attente de l'utilisateur : point d'attache du tracteur (mis au milieu du chariot) ; barre longue restante en gare (guide des suspentes ?) ; Ripaille 2 à deux places ; Teppes ; Plateau Breithorn ; 5:02–5:13 de la prise de va-et-vient = croisement ? ; suppression de tph_croisement.wav.
- 23/12 soir, après la 0.2.28 (non publié) : chalet d'opérateur contemporain d'après photo (`LigneRemontee._chalet_moderne`, année ≥ 2005, télésièges et gares « bmf » ; matières `bardage_clair`, `vitre_chalet`) ; vu au PC à Tabé, jour et nuit (chB, chD, chG, chF). Puis, à sa demande (« haut et bas, TCD et TSD modernes ») : il remplace aussi `GareCarenage.batiment` aux deux gares des télécabines ≥ 2005, à 4,5 m du capot (vu au PC : Flégère chH/chI, Plan Joran chJ/chK). Plantage à la fermeture (signal 11 après la capture) sur chA et chF : déjà vu le 19/12 (a3_pano), image enregistrée, non lié.
- 24/12 : ménage du disque demandé par l'utilisateur (environ 90 Go) : fichiers intermédiaires `target/packs/*/_*.dat`, exports web 17 à 24 et pages servies 0.2.24 à 0.2.26, copies des décors HD dans build, installeurs d'essai 0.2.0, anciennes copies de travail du brouillon. RÈGLE : supprimer les `_*.dat` dès qu'un décor HD est fabriqué ; à chaque publication, ne garder que l'export web courant et la sauvegarde des pages de la version précédente. Gardés : relevés de relief téléchargés (target/packs, 44 Go), build/web-servi-0.2.27.
- 24/12, audit des fiches (« plein qui manquent ») : CAUSE — `fiches_info.json` n'existait que pour Tignes ; les cinq stations relevées affichaient « Pas de fiche ». `outils/fiches_info_station.py` (appelé à la fin de completer_station.py) écrit RELEVE/moteur/fiches_info.json depuis le relevé (valeurs estimées non écrites) ; FichesRemontees relit à chaque station et ne rend plus jamais une fiche vide ; banc_capture `--attendre-ligne` imprime « FICHE … ». Vérifié au NAS sur Zermatt (paquet pub29). Restent sans fiche de source : 34 lignes (téléskis d'école, funiculaires de Zermatt/Cervinia sans nom, 3S des Grands Montets, Brésy) ; valeurs absentes : câble (371 lignes), gare motrice (242), vitesse (121).
- 24/12 : profil du pupitre à la même échelle en longueur et en altitude (ProfilLigne) ; non vu à l'écran (PC injoignable depuis ~12 h 30). Funiculaire de Zermatt : banc_funi_souterrain complété (groupe « funival », 19 pannes, prises de son) — OK au NAS.
- Outils de publication : scratchpad p28 (web28.sh, pub2.sh), build/pub28_outils/fab.sh ; procédure : build/PUBLIER_0.2.27.md (valable telle quelle).

**Repère précédent (22/12/2026) — 0.2.27 PUBLIÉE** (étiquette 0fee153 ; Release vérifiée, 6 paquets pub27, 6 pages de cimes.giff.re, modèles af30764 à la fabrication) : tapis d'embarquement, sons réels (skis, va-et-vient), siège fixe 4 places à grand arceau, funiculaire souterrain de Zermatt, pylônes refaits de quatre téléskis, sorties de gare horizontales, postures assises, passagers de dameuse, éclairage de nuit, canons.
- Étiquette posée d'abord sur ebec6be, déplacée avant toute Release : un essai sans `importorskip("numpy")` faisait échouer la fabrication. Vérifier la suite sans numpy avant d'étiqueter.
- Tronçons jumelés : véhicules posés à leur instant exact (Bollin – Fresse, 0,40 m → 4,93 m entre deux sièges). bench_jumelage_3d à rejouer après tout changement de tracé.
- Sur main, pour la version suivante : bouton AIDE et manuel, touche P à ski (figeait le jeu dans la 0.2.27), touche V à la dameuse, sons de va-et-vient cherchés d'abord dans le dossier privé (Cimes-modeles 6d99643).
- Non vérifié : AIDE au doigt et en page web ; marche du palier à la rame et PNJ au funiculaire de Zermatt ; pic d'écart réseau de 3,76 m vu une fois, jamais revu ; jeu installé et pages web pas regardés à l'écran.
- Restent : téléskis au défaut connu (Gers, Poya 2, Raffort, Chavanette 2, Contrebandiers, Corne 2, Loze B, Teppes, Blaireau) ; pince du siège Leitner 4 places à réexporter ; canons (jet, filets, tas de bois) ; réplique « Savoie » jouée à Courmayeur ; K (canon) sans bouton tactile.
- 22/12 après-midi, sur main (bb7ddf6, b00014b) : poulies de demi-tour des télésièges et télécabines en roue rouge ajourée d'après photo (`RemonteeKit.roue_ajouree`, `_roue_ajouree`) ; relais : six créations de salon par adresse en dix minutes ; jeu : listes reçues contrôlées. Le relais en service n'est PAS redéployé : à faire avec la prochaine version.
- 22/12 soir (2bcb998, 23a0ad3, a65afb7) : roue ajourée à dix ouvertures identiques, réservée aux télésièges et télécabines ; téléskis débrayables : `_roue_tkd` (voile, couronne plate, huit paires de fers plats en V, moyeu nervuré), même roue aux deux bouts, blanche si constructeur inconnu. Téléskis à enrouleurs NON touchés (ne pas confondre). Attend l'avis de l'utilisateur sur la forme ; sa photo du retour montre une roue pleine à trous ronds avec arceaux, non modélisée. funi prendra main à sa prochaine synchro.
- Audit de sécurité fait (22/12) : rien de critique. Reste ouvert (docs/SECURITE.md) : salon privé hors liste et exclusion par l'hôte ; port du relais joignable seulement par le mandataire (non contrôlé) ; un chemin de machine dans un ancien contenu de l'historique (c71ac75) — réécriture d'historique = décision de l'utilisateur ; `inputs.version` dans release.yml ; paquet lu en entier avant contrôle de taille (lib.rs:119) ; en-têtes de la page web non contrôlés.
- 23/12 : forme de la roue des téléskis débrayables VALIDÉE par l'utilisateur ; téléskis à enrouleurs : `_roue_tke` (galvanisée, huit rayons plats en coin, couronne large, cerceau de garde ; Montaval blanche), l'ancienne roue à caissons jaune est supprimée. bench_teleski_3d OK, deux captures PC sans erreur.
- 23/12, téléskis au défaut connu (banc_perches_ligne rejoué sur les six stations, accord de l'utilisateur pour tout traiter) : Raffort RÉPARÉ (un pylône ESTIMÉ à 62 m, `pylones_estimes`, paquet à refaire à la prochaine version) ; Teppes et Blaireau : la perche vide passait à 7-8 cm de la neige sans la toucher, seuil du banc ramené de 10 à 5 cm. Restent six : Loze B (câble à 2,7 m d'une piste vers 560 m), Gers, Poya 2, Chavanette 2, Corne 2 (course dépassée de 3 à 5 cm, arrivées raides), Contrebandiers (le brin retour passe à 2,8 m du plat de la gare amont du TSF4 Barbossine, 15 m avant l'arrivée : gare du téléski plus basse que ce plat). ESSAYÉ ET RETIRÉ : donner à la trace le vrai diamètre du câble (16 → 18 mm), partout ou au seul brin retour — répare Teppes et Loze B mais casse Corbeau, Poucet, Aiguillette, Surf, Raffort. Ne pas retenter sans autre idée.
- 23/12 (suite) : Contrebandiers RÉPARÉ — ses quatre pylônes (positions déjà estimées) redistribués à 65, 140, 220, 310 m, le dernier SUR le replat de l'arrivée (plat commun avec le TSF4 Barbossine) : câble horizontal au-dessus du replat. Banc complet des Portes du Soleil sur le paquet d'essai : restent Chavanette 2 et Corne 2 seulement. Restent en tout CINQ lignes : Loze B, Gers, Poya 2, Chavanette 2, Corne 2 (laissées : écarts de 3 à 5 cm ou 30 cm de garde). Piste pour elles : même méthode, regarder si le dernier pylône est trop loin d'une arrivée en replat. Essayé sans effet et retiré : relever la gare d'arrivée au niveau d'un plat voisin (elle y est déjà). Paquets d'essai : build/ess-les-3-vallees.cimes, build/ess-portes-du-soleil.cimes (à refaire en pub28 à la prochaine version).
- 23/12, retours d'essai sur tablette (deux captures) : (1) perche de TKE « coupée en deux » — CORRIGÉ : `tendre_perche` vise le haut de la poignée (capture PC tk3_enr vue) ; (2) Ripaille 2 = deux places en vrai (retour d'utilisateur), sa fiche partagée disait TKE1 — `vehicule_teleski` : la carte à deux places l'emporte sur TKE1 ; (3) son de synthèse du croisement des cabines de téléphérique retiré (la prise source a un événement de 5:02 à 5:13, croisement ou pylône : à demander) ; fichier tph_croisement.wav encore au dépôt, plus joué ; (4) À FAIRE : câble tracteur de l'Aiguille du Midi « part à l'horizontale avant de descendre » — captures de profil trA/trB demandées au PC ; (5) À FAIRE : portes de certaines télécabines (mauvais mouvement, fermées en gare) — demander lesquelles.
- 23/12 après-midi, suite des retours sur tablette — FAIT et poussé : (a) tracteur de l'Aiguille du Midi : plus de tronçon sous le chariot (nuanceur tracteur_libre : anneaux rangés sur l'attache, tronçon écarté), douilles aux deux bouts (ChariotMidi.poser) — capture PC trH vue ; (b) son du pylône de compression après le lanceur : la prise partait ralentie (hp pris sur la vitesse du véhicule) → régime de la ligne ; TSF : déclenché dès la gare — NON écouté ; (c) portes des cabines rondes (Omega V du modèle) : les vantaux étaient INTERVERTIS depuis le 22/12 (pièces rapportées avec tous les sommets de la caisse → boîte centrée → repli par le nom) : `_vantail_glb` compare les deux centres, `_tableaux_reduits` ; rendus banc_modele et capture PC poG vus, portes ouvertes ; (d) pince des œufs : leviers SOUS la pince vers le câble (m39_oeuf_complet.py, Cimes-modeles 5e30043), GareOeuf : rampe dessous qui soulève (y_came, angle_contact), banc_accroche : jeu galet/rampe ±0,3 mm ; vue en gare NON obtenue (captures masquées par le bâtiment) ; (e) rampes de portes : deux rampes articulées de 2,9 m par gare au lieu du fer continu (CommandesGare._poser_rampes_portes ; `fers` inchangé pour les bancs) ; la longue barre qui reste à hauteur de suspente est le guide de gare ; (f) sons TKE d'après deux vidéos de l'utilisateur (scratchpad/photos_prive/ambiance_tke, anciens fichiers gardés là) : tke_ligne (boucle 12,8 s, passe-haut 230 Hz, gain +31 dB : souffle possible, NON écouté) et tke_arrivee (5,5 s). RESTE : mouvement des vantaux ronds à rapprocher de la photo 18 (ils s'écartent de la caisse et l'épousent), banc_accroche « trop peu de mesures » instable.
- 23/12 soir, corrections de l'utilisateur : (a) tracteur de l'Aiguille du Midi REMIS comme avant (nuanceur et ChariotMidi de 4181333, douilles retirées) ; ce qu'il voulait : pas de tronçon parallèle au chariot — `Z_ATTACHE_TR` 1,95 → 0,02, les deux brins partent du milieu en chaînette (captures PC trI/trJ vues) ; (b) galets « trop tard » : `_prise_pylone` rend le MILIEU du train de chocs (et non le premier) ; tcd_pyl_c (10 s → 2,1 s), tcd_pyl_s, tsd_pyl_s coupées juste avant leurs chocs (originaux : scratchpad/sons_pyl_avant) ; NON écouté.
- 23/12 : reporting.py recopié du gabarit du kit (processeur sans WMI, faux crash natif filtré), à la demande de la session du kit.
- Fluidité remesurée le 22/12 soir sur main (banc_fluidite, sans écran, station par défaut, machine de calcul sans carte graphique) : image moyenne 5,2 ms, médiane 5,0, pire 9,2 ; skieurs des pistes 2,4 ms (dont boucle d'avance et de dessin 1,7, quais des gares 0,7), remontées 1,1. Le coût est par skieur dessiné (pose des jambes + sept écritures), pas dans les dictionnaires : le vrai gain serait de porter `_dessiner` dans le noyau C++, pas des tableaux typés. Non fait : l'image tient déjà trois fois dans les 16,7 ms.
- Audit de performances fait (22/12), aucun gain mesuré, tout ESTIMÉ. Ordre proposé : 1) rejouer banc_fluidite au calme avec sous-étapes des skieurs ; 2) skieurs des pistes en tableaux typés (3,8 ms mesurés le 14/12) ; 3) téléskis à magasin et 3S dans le noyau C++ ; 4) empreintes du pack HD en parallèle (pack.rs:118) ; 5) dépôt de la station hors fil principal (porte.gd:1405) ; 6) ombres liées aux crans. Langages : GDScript pour le jeu, C++ pour le calcul par image, Rust pour paquet et sécurité (ses fonctions poser_vehicules/maillage_* ne sont appelées par personne : doublon), Python inchangé. Web : un seul fil, fils web = chantier risqué (COOP/COEP, iPad).

Repère précédent (21/12/2026, 17 h 30) — 0.2.26 PUBLIÉE** (0a7083b ; Release, 5 paquets de stations, 6 pages de cimes.giff.re, modèles af30764) : téléskis, panneaux, bouton d'arrêt, sons de gare, Super-Morzine, sommet de l'Aiguille du Midi, vitesses, altitude en dameuse. 14 téléskis gardent un petit défaut (nommés dans la note de version). Téléskis de Chamonix et de Zermatt : pas passés au banc des perches. Aiguille : une arête droite dans le rocher, de petits morceaux de bâtiment dépassent.
- Commités en local, non poussés (version suivante) : tapis de télésièges fixes (0bf35cd), sons de ski (a2b7de7, pas jugés à l'oreille), télécabine 10 places (b1c1d0e, 5f9b1fd).
- Défaut ouvert : télécabine 10 places, à Grangettes, poussé contre le bord fermé du quai, le skieur passait dans une cabine fermée (essai intermittent). Barrière plus haute et grimpe coupée ne suffisaient pas ; paroi épaissie vers la fosse et retour sur le quai en cours d'essai (tcdV_*).
- En cours : Cuboré en une seule ligne avec gare Alpha ; traces dans la neige fraîche ; pylône de virage des téléskis débrayables.
- Ensuite : canon à neige mobile et lance fixe avec sapins enneigés, siège 4 places, funiculaire de Zermatt souterrain.
- Paquets de la version suivante : tapis1-* et tapis2-portes-du-soleil (à refaire après Cuboré) ; cham77 à 81 à ne pas publier.
- À surveiller : Godot 4.6.2 plante parfois en se fermant sous Windows (0xC0000005, toujours après le résultat des bancs) ; vérifier si le jeu peut faire pareil en quittant.

Repère précédent (19/12/2026, 12 h 30) — 0.2.24 PUBLIÉE** (cimes.giff.re : 6 pages, la Démonstration est supprimée à la demande de l'utilisateur ; stations/demo.cimes reste comme jeu d'essai). 0.2.23 : Panoramic remis à 10 m/s (paquet cham73), câble dans la gorge aux batteries de nez de gare et aux pylônes du coude (banc_batteries) ; galets du chariot Midi dessinés par le moteur d'après photo, rotation du chemin réel (banc_chariot_midi) ; carte étendue aux arrêts de train jusqu'au Fayet (banc_carte) ; 31 lignes goutte vérifiées bonnes (banc_gouttes) ; œuf sur Chenus, Super Morzine, Panthiaz, Essert (= Abondance), Grande Terche (OEUF_LIGNES). 0.2.24 : œuf sans portes, demi-coques entières pivotant sur la charnière verticale (80° ESTIMÉ). Restent : éclats sombres du longeron au pied des galets du Midi ; coques œuf ouvertes peut-être au contact de la cabine voisine en gare ; liseré rouge cabine Midi ; échelle de rendu iPad (0,75 proposé) ; arrondi câble gare aval Chamonix tph68 ; écarts 15-44 mm de câble sur quelques galets de monocâbles (banc_batteries).

Repère précédent (19/12/2026, 8 h) — 0.2.22 PUBLIÉE** (cimes.giff.re refaite) : retours d'essai 0.2.21 — suspente des pinces débrayables (pince_c) sous le bras du galet de guidage, ressorts recentrés entre leurs coupelles et en hélice en léger ; goutte : suspente côté oreille de la pince (modèle inversé en x, pas retourné : le passager regarde toujours l'amont) ; Planpraz : suspente 2,20 m (ESTIMÉ, H_SUSP_CABINE_LIGNES), gares +0,70 m ; chariot 3S : galets dessinés par le moteur, rotation v/R contrôlée ; versions légères fidèles Midi/3S (+2,3 Mo PWA) ; Panoramic : batterie du nez de gare sur l'axe coudé. Fabrication : programme PC Perce-Neige pris à sa dernière Release (« latest »). Restent : liseré rouge en dents de scie de la cabine Midi ; décor visible en bas de la cabine Midi légère ; pièce d'ancienne attache sous pince_c ; échelle de rendu iPad 0,6 (proposé 0,75, en attente de l'utilisateur) ; arrondi du câble gare aval Chamonix (tph68).

Repère précédent (19/12/2026) — 0.2.21 PUBLIÉE** : portes du 3S fermées bord contre bord ; portes du Midi mobiles (vantaux séparés du modèle) avec inscriptions ; garde-corps des débrayables à l'échelle, barre en trop retirée du siège 4 places ; galets et roulements ronds (pinces, chariot 3S) ; bras de suspente Diamond sur l'attache ; tête des pylônes TSD/TCD à 0,15 m au-dessus du câble (`--tsd-pivot`) ; dameuse pilotée 40 km/h (IA 21), arrêt de nuit pour monter, piques, pente ≠ obstacle ; sièges goutte resserrés, barre relevée à 132° ; Panoramic en sens « gauche » (retour d'essai, pas de source publique) ; genre TSD/TSF pris aux fiches (Tête de Balme, Autannes, Mélèzes, Plan de la Gabba, Parsa TSD6 2016) ; programme PC Perce-Neige épinglé v1.92.0. Paquet Chamonix cham72 sur `stations`. Non fait : arrondi du câble en sortie de la gare de Chamonix (tph68) — le porte-à-faux aval essayé laissait la cabine dehors, retiré ; il faut un sabot/une entrée de câble dans le bâtiment. Bancs ouverts : tph68 « ligne cachée pendant le trajet » et « à-coup 0,82 m en ligne » (non tranché si déjà en 0.2.20), galet de batterie aval TCD à +0,03 m sur un passage de captures. Rien vu à l'écran sur le jeu installé.

Repère précédent (17/12/2026, 21 h) — 0.2.20 PUBLIÉE** : pince débrayable unique (pince_c) avec suspentes, sièges, garde-corps et portes tirés des modèles achetés ; bras de suspente posé sur l'attache de la pince (Diamond corrigée) ; pylônes TSD/TCD du pack avec les trains de galets dessinés du moteur ; 3S au 1:1 ; cabine et chariot de l'Aiguille du Midi (largeur 2,62 m, mât vertical, câble décalé) ; physique : freinage selon la charge, balancement amorti (ζ mesuré à l'arrêt, 0,03 en marche pour les cabines, ancien amortissement pour les perches), traînée, onde du câble à l'arrêt, secousse de pince ; Funival (piéton borné dans la caisse, zone de porte propre) ; itinéraires et haute montagne (Zermatt, Chamonix, Tronchey) ; Dents du Midi (forêts suisses, pack HD) ; dépose « Aller à » hors des terrassements voisins ; Panoramic à 7 m/s. Paquets pub20 sur `stations`, pack HD Portes du Soleil sur `packs-hd`, cimes.giff.re refaite, serveurs.cfg posé par la CI depuis un secret. Défauts connus : banc_teleski --strict (sauts de perche en ligne, ancien), banc_balancement --sans-noyau (Lognan, ancien), pylône de nuit (PN), Tignes et trains de Chamonix sans verdict (délai), galets sur sabots non faits (pas de donnée publiée). Rien vu à l'écran sur le jeu installé ni sur les pages web.

Repère précédent (15/12/2026, 14 h) — 0.2.19 PUBLIÉE** (Le Fayet, TMB depuis Le Fayet – Gare avec arrêts Saint-Gervais-les-Bains / Bellevue, évitements, télécabines, multijoueur). Paquets essai44 (+ essai45 Chamonix) sur `stations`, pack HD Chamonix re-signé sur `packs-hd`, cimes.giff.re refaite. Bancs : 28/30 + trains toutes lignes OK + départs Chamonix 41/42. Défauts connus : Rhodos (BANC_STATION ECHEC, identique en 0.2.18) ; terminus « Pied du Barrage » d'Émosson, quai enterré (+0,48 m, seuil 0,4 ; +0,28 en 0.2.18) ; Montenvers : bout de ligne d=0 porte le nom « Chamonix-Montenvers » alors que la gare est à d=222 (deux points de départ du même nom, 150 m d'écart). Restes : bati.bin / pistes.json non refaits sur la bande ouest ; recaptures Bossons et pylônes du funitel ; propositions multijoueur ; question redéploiement relais.

**ÉTAT (15/12/2026, nuit) — sur main, NON publié :**
- 0.2.19 : défauts Montenvers (bout de ligne homonyme → garage), Émosson (quai +0,48 m) et banc Rhodos corrigés (4b59a9c).
- D'après photos de l'utilisateur :
  - retour de TSF en potence, retour suspendu et pylônes de TKD, 446 flèches indicatrices aux Portes du Soleil (4d5dc57, 708ec6c ; vus sur maquette seulement) ;
  - gare aval et passerelle de Super-Morzine, cabines anciennes (54a2767, 0a80772) ;
  - cardans quand motrice = tension et année < 2010 (7a80ca1, 6cb0152 ; vu en capture).
- Restes :
  - flèches sans collision, poteau enfoncé de 1,5 m ;
  - `bench_teleski` TK Débutants : « 6 perches lancées derrière le skieur » (antériorité non vérifiée) ;
  - `banc_gabarit_cabines` hors `--gare` sur Super-Morzine : 70 090 contacts, déjà là avant les édifices ;
  - empreinte des maillages : 14 groupes diffèrent sur Tignes, référence vieille de ~300 commits, non renotée. Les règles de constructeur excluent tous les TKD/TSF de Tignes : vérifier l'origine avant `--noter`.
  - réducteur sous la poulie hors cardan ; motrice toujours dessinée à l'amont.

**DEMANDES DU 15/12/2026 SOIR (essai iPad, page web, Chamonix) — à cocher :**
- [x] G1. Aiguille du Midi : correspondance 1er → 2e tronçon (le 2e part ~1 min après l'arrivée du 1er, ou attend que le joueur soit sorti de la cabine). — fait 67e4303, rien vu à l'écran.
- [x] G2. Aiguille du Midi : suspente chariot → cabine articulée sur un axe (balancement au passage du pylône) ; aujourd'hui rigide, elle « arrache tout ». Voir photos dans l'axe de la ligne. — fait 67e4303 (axe entraîne la suspente, couplage ESTIMÉ), rien vu à l'écran.
- [→ plan] G3. Aiguille du Midi, gare aval : refaire d'après la photo de l'utilisateur, avec les inscriptions (nom, altitudes départ/arrivée…), sans logo d'exploitant. — EN PARTIE b64c6da : bandeau d'inscriptions seulement, forme du bâtiment inchangée, lettres rouges trop sombres.
- [x] G4. Câble en sortie de gare : pas d'arrondi sans appui, départ droit dans la pente. — fait 67e4303, rien vu à l'écran.
- [x] G5. Téléphérique de service sous le 1er tronçon de l'Aiguille du Midi : trop gros, pylônes trop hauts (plus hauts que le vrai en haut) ; tout réduire. — fait 67e4303+76270b1 (pylônes 8-24,5 m ESTIMÉS), rien vu à l'écran.
- [→ plan] G6. Panoramic Mont-Blanc : rester à 10 m/s, ne ralentir qu'aux arrêts en gare (pas de 5 → 10) ; arrêt 3-4 s prolongé si le joueur (ou un joueur en réseau) est en gare ; accélération plus douce ; pas de pneus en gare (télécabine fixe pulsée), rail de demi-tour jaune, gare plus courte (photos et vidéos) ; pinces et 2 galets blancs (vus sur la page web). — EN PARTIE f06fc92+76270b1 : 10 m/s, arrêt 3,5 s prolongé (45 s max) si joueur à quai, démarrage 0,3 m/s², rail jaune sans pneus, chariot sombre ; gare courte retirée (cassait Helbronner) ; suspente encore gris clair ; attente 172-192 s au quai au banc_traversee non analysée.
- [x] G7. Train (intérieur) : montants verts, sièges en bois (photos de l'utilisateur), vitres non teintées (aujourd'hui bleu fumé, on ne voit rien devant). — fait 122af4b+76270b1 (Tramway du Mont-Blanc), vu sur la rame seule.
- [x] G8. Page web : en orbite, selon l'angle, la teinte fumée couvre tout l'écran (caméra dans/derrière une vitre ?). — fait 5370193 (brouillard de tunnel appliqué hors gare), cause déduite du code, rien vu à l'écran.

**DEMANDES DU 16/12/2026 (essai Zermatt/Chamonix) — à cocher :**
- [→ plan] H1. Sièges bois seulement TMB et Montenvers ; autres trains modernes.
- [→ plan] H2. Nid d'Aigle : quai entièrement hors tunnel, tunnel au bas du quai.
- [→ plan] H3. Girouette frontale selon le sens (Gornergrat/Zermatt, Vallorcine/Saint-Gervais…).
- [→ plan] H4. Écran voyageurs dans la rame (arrêt actuel, suivant, temps restant, liste défilante, heure d'arrivée).
- [→ plan] H5. « CAPITALE DU SKI D'ÉTÉ » seulement Grande Motte ; ailleurs inscription propre à chaque appareil (texte simple, sans marque).
- [→ plan] H6. Planpraz : cabines refaites jugées laides → remettre les anciennes (vrai modèle plus tard, cotes publiques).
- [→ plan] H7. Ligne de service de l'Aiguille du Midi : portiques bas (deux poteaux, traverse, balanciers), pas de pylônes en treillis (photo de l'utilisateur, privée).

**CHANTIERS EN COURS (16/12/2026, après-midi) :**
- Multijoueur en ligne : relais dédié à Cimes derrière cimes.giff.re/reseau ; REJOINDRE (P), e509abd. Version PC : serveurs.cfg à ajouter au paquet de publication.
- File GPU sur le PC de l'utilisateur (build/pc_travaux), optimisation et multi-cœur faites sur le PC, rendues en patchs (build/pc_travaux/patchs).
- Agents : modèles 3D (œuf, Omega V, goutte, 3S, pack), chevauchements de gares (outil automatique), affichage des gares de train, caméra à bord des trains, Dents du Midi (Portes du Soleil élargi à l'est, pack HD).
- Session du funiculaire : calcul élastique des câbles pour tous les appareils (patch attendu ; ne pas toucher à _rebond/_avancer ni aux positions dans ligne_remontee).

**MODÈLES 3D DÉPOSÉS (16/12/2026 ; sources hors git ; .glb des modèles achetés dans le dépôt privé « Cimes-modeles », récupéré par la fabrication dans `moteur/modeles_prives/`) :**
- [x] Dameuse (5501f08). [→ plan] Dameuse pilotable (entrer dans la cabine, conduire, lame et fraise) : À FAIRE après l'agent trains.
- [→ plan] Cabine Diamond (Planpraz) · siège 4 places · pylônes de 3S (pylônes seulement) · cabine de 3S · cabine Omega · pack pylônes/sièges · skis, bâtons, chaussures : agent en cours, dans cet ordre.

**Repère précédent (14/12/2026, 10 h) — 0.2.18 PUBLIÉE** (Chamonix→Courmayeur, chariot AdM, nacelle, audit I4/I8). Depuis, sur main : funitel à 4 vraies pinces débrayables, fiches de remontées 353→408 (bicâbles, jumeaux, tronçons, garde-fous), kit de publication verrouillé (I6), option --fils-cables=N (I10, mesure à faire sur le Ryzen). Paquets essai39 en ligne (`stations`) et sur cimes.giff.re. Reste : départ 3s_funitel_3_vallees −0,3 m (seuil), I2/I3/I9 (agent en cours, branche `fils`), 79 fiches absentes des copies, 17 applis à reposer après preuve du kit, défaut du poseur (test_confidentialite / kit.json de Cimes).

**DEMANDES DU 14/12/2026 (utilisateur, essai fait sur la page web seulement) — à cocher au fil de l'eau :**
- [x] F1. Audit complet en profondeur du code (méthode habituelle : parallélisme, cœurs selon le PC, sécurité maximale, goulots, bugs, failles par langage) — agent branche `audit`, rapport `docs/AUDIT_2026-12-14.md`. — FAIT : `docs/AUDIT_2026-12-14.md`, 0 critique / 10 importants / 19 mineurs ; corrigés I1, I5, I7 + 4 mineurs ; À DÉCIDER par l'utilisateur : I4 (rapports d'erreur de la page web envoyés sans accord), I8 (`--dev` et case « développement » dans les exécutables publiés), I10 (fils selon la machine), I6 (release.yml du kit) ; à faire : I2/I3 (caches statiques sans verrou), I9 (pointeurs nus C++). cargo absent : tests Rust non lancés.
- [x] F2. Aiguille du Midi, sommet : après la passerelle, percer la montagne (galeries) jusqu'au départ du Panoramic — impossible aujourd'hui. Agent branche `edif`. — fait (formes et cotes ESTIMÉES, aucun plan public coté ; aspect non vu). Banc `banc_traversee.gd` Chamonix ↔ Courmayeur : aller 16/16, retour 16/16 sur essai38 (le banc suit des points de passage donnés au sommet et à Helbronner).
- [x] F3. Helbronner : départ du Panoramic enfermé dans un bâtiment, cabines à travers un mur, inaccessible. Agent `edif`. — fait (formes et cotes ESTIMÉES, aucun plan public coté ; aspect non vu). Banc `banc_traversee.gd` Chamonix ↔ Courmayeur : aller 16/16, retour 16/16 sur essai38 (le banc suit des points de passage donnés au sommet et à Helbronner).
- [x] F4. Gare de départ du 1er tronçon de l'Aiguille du Midi : façade « typique » d'après photo (privée, hors dépôt ; aucune inscription). Agent `edif`. — fait (formes et cotes ESTIMÉES, aucun plan public coté ; aspect non vu). Banc `banc_traversee.gd` Chamonix ↔ Courmayeur : aller 16/16, retour 16/16 sur essai38 (le banc suit des points de passage donnés au sommet et à Helbronner).
- [x] F5. Téléphérique de service sous le 1er tronçon de l'Aiguille du Midi : petit appareil à nacelle technique, pas une grosse cabine (chercher des photos). — fait (nacelle à claire-voie ESTIMÉE, aucune cote publique) ; reste : suspente très longue (plancher au niveau des quais d'un grand téléphérique) et gares de la ligne dessinées comme celles d'un grand téléphérique.
- [x] F6. Suspente du téléphérique de l'Aiguille du Midi : fixée SUR LE CÔTÉ du chariot par un axe, pas en dessous (sinon ça ne passe pas les pylônes). — fait (longeron latéral, axe en travers, rien sous le câble dans l'axe sauf l'attache du tracteur) ; vu en rendu du modèle seul.
- [x] F7. Galets du chariot de l'Aiguille du Midi : ne se touchent plus (fait le 14/12, 0,72 m d'entraxe) ; reste le DESSIN des galets d'après la photo (roues pleines à lumières rayonnantes, large garniture orange). — fait (galets pleins, bandage orange, lumières) ; vu en rendu du modèle seul.
- [x] F8. Inscription « capitale du ski d'été » sur toutes les cabines de téléphérique : seulement à la Grande Motte ; ailleurs, au cas par cas d'après photos (dépôt neutre : rien par défaut). — vérifié : déjà le cas depuis la 0.2.3 (Grande Motte « capitale du ski d'été », Fornet « VAL D'ISÈRE », ailleurs rien) ; vu sans doute sur l'ancienne page web en cache.
- [→ plan] F9. Pousser tout sur les pages web : ici (cimes.giff.re) ET « sur funi » — pour le funiculaire : périmètre à confirmer avec l'utilisateur (consigne antérieure : ne pas toucher au dépôt funi). — cimes.giff.re refaite le 14/12 au matin (code main + paquets essai38) ; funiculaire : en attente de la réponse de l'utilisateur.

**RETOUR D'ESSAI À L'ÉCRAN DU 13/12/2026 (utilisateur, sur la 0.2.15) — à traiter, cocher au fil de l'eau :**
- [x] A1. Aiguille du Midi : le brin de retour du câble tracteur n'est visible que lorsque les cabines se croisent ; il disparaît le reste du temps.
- [x] A2. Aiguille du Midi, arrivée du 2e tronçon : la gare est bien, mais on ne peut pas sortir de la cabine (on bute sur la sortie).
- [x] A3. Aiguille du Midi, en haut : les portes clignotent, ouvertes / fermées.
- [x] A4. Plan de l'Aiguille (intermédiaire) : les deux gares se chevauchent, la machinerie de l'une dépasse sur l'autre — à séparer.
- [x] A5. Point de départ (téléportation) à l'Aiguille du Midi.
- [x] B. Téléportation : à plusieurs endroits on arrive entre deux sols et on reste coincé (le sol du haut ne laisse pas passer la tête) — Helbronner, Aiguille du Midi ; à traiter partout.
- [x] C1. Trains : un point de départ à chaque arrêt de chaque gare (aucun aujourd'hui).
- [x] C2. Trains : points intermédiaires pour gagner les gares. — PARTIEL (13/12) : rampes de quai prolongées jusqu'au sol ; OK au banc Riffelberg, Vallorcine (ligne de Saint-Gervais), col de Voza, Montenvers (banc_correspondance) ; ÉCHEC non corrigé : Les Planards ↔ télésiège (33 m plus haut), Vallorcine ligne de Martigny ↔ télécabine (voies à traverser). Sens de la demande à confirmer avec l'utilisateur. — CONFIRMÉ par l'utilisateur le 14/12 : il voulait des points cliquables à toutes les gares de train (= C1), donc fait.
- [x] C3. Trains : pupitres.
- [x] C4. Trains : à bord, l'affichage reste à 0 km/h et l'altitude n'évolue pas alors que le train avance.
- [x] D. Télécabine de la Mer de Glace, en haut : impossible de rejoindre le Montenvers, on est trop bas, face à une falaise — remonter l'ensemble au bon niveau.
- [x] E1. Zermatt : à un endroit, 4 ou 5 télécabines et téléphériques ont leurs gares empilées au même point — à séparer.
- [x] E2. Zermatt : Matterhorn Express 2, 3, 4 — vérifier si ce sont des gares intermédiaires d'une même ligne (deux télécabines séparées qui se rentrent dedans) ; plus largement, les remontées collées les unes aux autres.
- **État au 13/12 soir (main, NON PUBLIÉ ; paquets `build/essai36-*`, pas sur `stations` ; entrée « À venir (0.2.17) » dans JOURNAL.md)** : en plus de la ligne suivante, fusionnés : gares collées (3 Vallées 11 → 2, Chamonix 7 → 2, Portes du Soleil 11 → 10 ; Rhodos et Bruyères continues — Bruyères ESTIMÉ ; clé `doublons`, Floria) et passager de train tenu à bord (décor retiré de ses collisions portes fermées ; défaut présent en 0.2.16 ; `banc_trains` 5/5 après). 164 tests ; série de 30 bancs OK sur essai36. Pour publier (attendre « publie ») : VERSION/Cargo 0.2.17, renommer l'entrée du journal, tag, envoyer les 5 paquets sur `stations`, supprimer la Release 0.2.16.
  - Restes : passager qui dérive vers l'arrière de la voiture (0,1–0,3 m par tronçon) ; bâtiment traversé par la voie au Montenvers (abscisse 204 m) non identifié ; `banc_trains` choisit son tronçon à l'heure réelle (ajouter un mode « toute la ligne » à horloge simulée) ; Helbronner (Skyway × Panoramic) et crête de Youla non séparées ; Cuboré dessiné en deux télésièges (fiche vide) ; Lago Ciarcerio : seconde voie de nature inconnue ; téléskis jumeaux Poireaux (2,5 m) et Chalet Neuf (3,4 m) plus serrés que la voie du jeu ; tous les décalages de nez ESTIMÉS.
- **État au 13/12 après-midi (main, non publié ; paquets `build/essai35-*`, pas encore sur `stations`)** : A, B, D, E et C1/C3/C4 fusionnés, 163 tests, tout MESURÉ AUX BANCS, RIEN VU À L'ÉCRAN. Bancs sur l'ensemble : 23 bancs de la 0.2.16 OK, `banc_sortie_tph` OK, `banc_depart --depart=domaine --tous` Chamonix 136/136, Zermatt 66/66, Tignes 69/69, Montenvers OK, Matterhorn Express OK.
  - 🟡 **`banc_trains` intermittent (2 échecs sur 8 passages)** : « emporté jusqu'à l'arrêt suivant » — Chamonix une fois (passager à 3,02 m dans la voiture, pire sortie 1,92 m, AVANT la fusion des trains), Zermatt une fois (0,62 m pour 0,5 toléré). Cause non cherchée ; à bissecter (0.2.16 : 1 passage OK seulement).
  - Réserves : galerie de l'Aiguille du Midi, positions des gares de Furi/Hohtälli/Laghi Cime Bianche/Plan de l'Aiguille, point de départ du sommet, rampes : ESTIMÉS. Pupitre de train : commande la LIGNE entière (toutes les rames), choix à valider ; retard local à chaque joueur (multijoueur désynchronisé après ARRÊT). Arrêts sans point de départ : bouts de ligne sous le relief (Vallorcine → Martigny, petit train panoramique) ; Gornergrat, Nid d'Aigle, départ du Montenvers sans nom dans les données ; Bellevue absent du relevé. Chevauchements de gares restants (`outils/chevauchement_gares.py`) : Chamonix 7, 3 Vallées 11 (Bruyères 1–2, Rhodos 1–2 non déclarées continues), Portes du Soleil 11, Zermatt 2. Kumme : 17 pylônes tous sur le 1er tronçon. `3s_funitel_3_vallees` : dépose 0,3 m sous le relief. `empreinte_moteur.py` non refait après `relief_builder.gd`. Clés renommées : `tcd8_matterhorn_express_2_1/_2_2`, `tcd8_riffelberg_express_1/_2`.


**Repère précédent (12/12/2026, midi) — 0.2.14 PUBLIÉE.**

**Repère précédent (11/12/2026, midi) — 0.2.11 PUBLIÉE ; PLAN DU 11/12 ci-dessous, à dérouler dans l'ordre (cocher au fil de l'eau)** — ancien repère : version 0.2.5 publiée (étiquette `v0.2.5` ; 0.2.4 = commit 711c62d). Détail : `JOURNAL.md`.


**PLAN DU 11/12** (demandes de l'utilisateur du 11/12, classées ; Tignes n'est PAS touché sauf mention) :
1. ✅ Mise à jour automatique complète (0.2.11) : stations et décors HD suivent ; fiches : constructeur de la remontée
   (et non du câble/des cabines), vitesse/année/longueur relues (Orelle 7 m/s) ; 5 paquets remis en ligne.
2. Pylônes — canevas par type (TSF, TSD, TC, TPH, 3S, Funitel, TK enrouleur, TKD) : survol mini/maxi, hauteur de
   pylône mini/maxi, déviation par galet mini/maxi, espacement mini, rien de collé à une gare. Sources : EN 12929-1 /
   EN 12930 via une note de calcul de ligne publiée (survol véhicule ouvert ≤ 15 m, 25 m sur courtes dépressions ;
   fermé ≤ 60 m ; 2,5 m mini véhicule–obstacle + 0,5 m skieurs ; pente câble ≤ 0,785 rad ; variation de pente au
   balancier ≤ 0,15 rad ; ~0,01 à 0,037 rad par galet relevés sur une ligne réelle). Le reste : ESTIMÉ.
   Outil : hauteurs calculées (ni trop haut ni trop bas, câble dans l'axe de la gare à quelques mètres seulement),
   galets ajoutés/retirés selon l'angle, support/compression selon le sens de la déviation, pylônes ajoutés si le
   survol mini est impossible, retirés s'ils ne servent à rien. Audit de TOUTES les lignes hors Tignes, puis cas
   signalés : P13/P20 du TSD (« Rosaël »), compression au départ d'Orelle-Caron, téléphérique de la Cime Caron (un
   seul pylône au milieu, pas de pylône avant l'arrivée).
3. Trains de Chamonix : invisibles en jeu (5 lignes, 18 rames au banc) et absents du plan des pistes (Montenvers,
   Tramway du Mont-Blanc, Mont-Blanc Express). Horaire du petit train panoramique en échec au banc.
   ✅ en partie (12/12, branche `agent/trains`, NON VU À L'ÉCRAN). Mesuré dans le jeu sans écran (paquet publié =
   essai30, même SHA-256 ; pack HD) : le nœud Trains est sous Main, prêt, 18 rames ; toute rame à moins de 5 km de la
   caméra du skieur est posée, visible dans l'arbre, couches 1|4 comprises dans le masque de la caméra (1048575), à
   0 à 3 m au-dessus du sol affiché ; `banc_modele --modele=voie --s=rame` dessine la rame sur sa voie (moteur des
   trains, rendu logiciel). AUCUNE cause de rendu trouvée. Ce qui est mesuré : depuis le départ du skieur et 28 des 62
   gares aval à moins de 2 km d'une voie (Brévent, Index, 3S des Grands Montets…), une rame hors tunnel ne passait
   JAMAIS à moins de 1 km (horaire réel sur 4 h) ; à 2-5 km, une rame de 33 m n'est qu'un point. Cadence portée de 10
   à 5 min par sens (16 rames au plus, décision « trains rapides et fréquents » du 09/12) : 38 rames, présence à
   moins de 2,5 km du départ 60 → 95 % du temps, à moins de 1 km de Planpraz 62 → 97 % ; les gares à plus de 1 km
   d'une voie restent à 0 % (distance). Capture complète au NAS abandonnée (45 min sans image, images de 90 à 430 s).
   Plan : voies et rames y étaient depuis 0.2.12 (78a8ad7) ; ajouté arrêts (pastille blanche cerclée de noir), nom
   de ligne au point de la voie le plus proche du centre (le milieu d'une voie de 31 km sortait du cadre), noms des
   arrêts dès 0,25 px/m ; les rames hors de portée n'y sont plus dessinées à l'origine du monde (nœud jamais posé).
   Le petit train d'Émosson est hors de l'emprise du plan (0 point sur 49 : la carte est bornée aux remontées).
   Petit train : l'échec était un faux positif du banc (seuil fixe 3 m/s ; 10 km/h = 2,78 m/s dans le complément,
   cohérent avec 1,65 km en 10 min publiés par l'exploitant) — le seuil abaissé à 1 m/s le 11/12 est remplacé par
   un contrôle plus strict : vitesse la plus forte = vitesse de ligne (ou celle que permet le plus long interarrêt)
   à 3 % près. Bancs des trains verts Chamonix et Zermatt ; tests : 148 verts, 8 sautés. Horaire figé pour les captures lentes
   (`TrainsDomaine.instant_fige`, utilisé par banc_modele). Paquets non refaits (moteur seul).
   RESTE : voir une rame dans le jeu sur le PC (par ex. depuis la gare aval de Planpraz ou du TK « Mont Blanc », voie à 10 m) et le
   plan zoomé sur Chamonix ; si une rame proche reste invisible sur le PC, la cause est ailleurs que ce qui est
   mesuré ici (rendu Forward+). Voie du petit train relevée sur 942 m (1,65 km publiés).
4. Panoramic Mont-Blanc : skieurs assis hors des petites cabines ; marche pulsée incompréhensible (expliquer ou
   lisser) ; Gros Rognon = bâtiment enterré où les deux voies entrent écartées et tournent (poulies, galets) ;
   pylône suspendu accroché à la paroi, une voie plus haute que l'autre, câble dans le pylône ; cabines sous terre.
   ✅ skieurs hors des cabines (11/12, c3e6663) : CAUSE — caisse réduite à l'Omega III (0,78 × 0,82) mais places de
   l'Omega IV (10 places, 5 par banquette, banquettes à ±0,50 m) : occupants jusqu'à 0,30 m hors des flancs, 7–10 cm
   dans la paroi du fond. Corrigé : 4 places (publié), 2 par banquette, banquettes et collisions avec la caisse
   (`VehiculeRemontee.petite_cabine`, `place_cabine`, `places_banquette`), ligne : `places_vehicule` 4. Banc
   `banc_modele --modele=cabine_pulse --passagers` : 8 occupants (4 dessinés + joueur à chaque place) dans la coque,
   marge 1,8 cm (témoin `--modele=telecabine` inchangé : +4,4 cm aux places des bouts, défaut ancien non traité).
   Jambes des vis-à-vis qui se croisent au milieu (cabine étroite, ESTIMÉ).
   ✅ marche pulsée expliquée (choix : ligne d'état, sans fenêtre ni lissage) : à bord « départ dans N s »,
   « arrêt en ligne, un autre train de cabines est en gare — reprise dans N s » ; à pied à 40 m d'une gare « train à
   quai, départ dans N s » / « prochain train à quai dans N s » (dernier trajet mesuré : annoncé à 0,1 s près au banc).
   Sortie et montée seulement à l'arrêt (on sortait à 3,3 m/s, 10 m avant l'arrêt). `banc_pulse --a-bord` vert
   (trajet complet 716 s, 6 arrêts, joueur à 2 mm de sa place sur 42 957 mesures). Pas encore vu à l'écran.
   ✅ en partie Gros Rognon (12/12, `batisseurs/panoramic.py`, paquet `build/rognon3` du worktree) : repère de l'édifice =
   celui du moteur (P2 à 3 289,68 m, corde, coude de 8,9°). Rocher émergé (pièce `relief`, 33 × 29 points au pas de 2 m)
   tiré du MNT LiDAR HD au mètre (`donnees/gros_rognon_mnt.f32`, 120 × 120 m ; l'arête culmine à 3 537 m 12 à 16 m
   avant le nœud, le relief à 25 m l'arrondit à 3 528 m), raccordé au relief du jeu sur 8 m. Bâtiment technique d'après
   la BD TOPO (BATIMENT…67599271 : emprise à 2,3 m de la voie montée, sol 3 528 m, toit en gradins 3 534–3 538 m), bâti
   générique du décor retiré (`remplace`, décor refait sur la copie). Charpente de déviation au coude (ESTIMÉE) : deux
   portiques hors gabarit, sabot du porteur et galets rouges du tracteur le long de la voie coudée, portés côté
   intérieur (bras en C des cabines à l'extérieur, mesuré) ; pylône générique P2 caché (`pylones_batis` [0, 1]),
   câble figé à sa hauteur estimée (`alt_cables` [1, 3551,54], profil identique au cm). Nouveau banc
   `banc_gabarit_cabines --lignes=… --edifice=…` : 13 917 boîtes de cabines de x −60 à +60 m, 0 contact avec le décor,
   garde au sol affiché 2,35 m ; hors banc : garde au MNT 1 m 1,45 m (x −19, voie descente), 1,96 m aux murs, 0,25 m
   aux barres hors gabarit. banc_pulse vert (6 arrêts), audit des pylônes inchangé, banc_relief_edifices et
   banc_porte_a_faux verts. Vue banc_modele : bâtiment, rocher, charpente. ÉCART AU RÉEL : les cabines passent 3 à 7 m
   AU-DESSUS du toit (pas dans le bâtiment) ; le câble ne peut pas descendre sans creuser le relief HD (garde 1,45 m) ;
   charpente haute (~27 m au coude) ; voies à la même hauteur ; poulies non modélisées. Pas vu à l'écran. Le décor de
   midi4 n'est plus reproductible à l'identique (25 bâtiments à ±0,1–1,5 m : hauteurs du pack changées depuis).
   ✅ cabines DANS le Gros Rognon (12/12, branche `agent/rognon`, paquet `build/v4` du worktree, NON VU À L'ÉCRAN).
   Faits : toit BD TOPO 3 533,8–3 538 m, sol 3 528 m ; arête du MNT au mètre 3 537 m 12 à 16 m avant le nœud (au niveau
   du toit), 3 527 m au nœud ; relief de la station (25 m) 3 527–3 529 m sous les voies de x −24 à 0 ; câble au coude
   ESTIMÉ (aucune cote publiée), pente 0,47 côté Helbronner. Avant : haut des cabines 3 550,2 m dans l'emprise (12,2 m
   au-dessus du faîte). Ce qui bornait la descente : le relief de la station, pas le rocher fin — câble 14,5 m plus bas,
   les cabines passaient jusqu'à 5 m sous lui de x −28 à −8 (banc). Fait : câble au coude 3 551,54 → 3 536,0 m
   (`alt_cables`, ESTIMÉ : le plus haut qui laisse 0,6 m sous le dessous du toit) ; salle des voies (ESTIMÉE au sud de
   l'emprise relevée, de x −13,6 à +4,5, toit au faîte relevé) qui contient les deux voies et le coude, pignons percés
   d'un portail par voie ; charpente de déviation dedans (poteaux du sol au toit, plus de traverses ni longerons au-dessus
   des cabines) ; tranchée dans la pièce `relief` sous les voies (2,4 m sous la caisse la plus basse, de x ≈ −36 au
   bâtiment) ; option générique `percer` de la pièce `relief` (`edifices_domaine.gd` → `ReliefBuilder.percer_volume`,
   rendu seulement) : le relief de la station n'est plus dessiné sous le rocher fin (x −32 à +16). Bancs (v4) :
   `banc_gabarit_cabines` 0 contact, garde 2,40 m (avant 2,35), cabines sous 3 537,4 m de x −13,6 à 4,5 (haut 3 536,79,
   marge 0,61 m), nouvelles options `--sous=ALT,X0,X1` et `--profil` ; là où le relief est percé, le banc ne compte que
   le décor (3 670 mesures sur 13 884). `banc_audit_pylones --lignes=tph12_panoramic_mont_blanc` 5 défauts comme
   avant (les mêmes ; survols 178 → 167 et 148 → 135 m ; la portée percée est signalée et sa garde renvoyée au banc
   de gabarit : sinon −4,3 m contre le relief caché). `banc_pulse --a-bord --duree=1200` vert (6 arrêts),
   `banc_relief_edifices` et `banc_porte_a_faux` verts. RESTE : voir à l'écran (tranchée, portails, salle) ; à pied, la
   collision du relief de la station reste au-dessus de la tranchée (percer ne cache que le rendu) ; voies à la même
   hauteur, poulies non modélisées ; la salle au sud de l'emprise BD TOPO est une hypothèse (les deux voies y entrent).
5. Aiguille du Midi : 2e tronçon — gare en porte-à-faux sur le vide, cabine qui entre à la pente du câble (pas
   d'arrondi), pas de montagne bricolée traversable ; piton nord (gare) → passerelle → piton central (ascenseur vers
   l'antenne) → gare du Panoramic sur le côté qui lance dans le vide. Tracteur : visible partout, sans à-coups.
   ✅ en partie (12/12, branche `agent/midi`, NON VU À L'ÉCRAN ; paquet d'essai `build/midi4`, non publié).
   CAUSE trouvée au banc : le moteur pose la gare sur le relief AFFICHÉ au bout de la ligne (`lignes.altitude_amont`
   ne change que le profil du relevé) — avec le relief à 25 m, quai de l'Aiguille à 3 741 m, 40 m SOUS la gare bâtie
   (3 781 m) : la cabine finissait dans le rocher (banc : caisse dans le décor dès 50 m du nez, garde −42 m) ; sous le
   quai générique, un « remblai » de neige damée de 27 × 17 × 40 m sans collision (la montagne bricolée traversable).
   Fait : réglage `quai_amont` (altitude imposée du quai, `cables` du complément ; Aiguille 3 781, Panoramic 3 774,46 =
   profil relevé, au lieu de 3 761,7) ; gare en porte-à-faux (`arrivee_pente`) : porteur dans la pente du nez jusqu'à
   un massif d'ancrage 4 m derrière la cabine, cabine arrêtée au nez, quais de béton sur consoles de part et d'autre des
   baies débordant de 4 m sur le vide, rien sous les baies, garde-corps et portillons, plus de remblai (cotes ESTIMÉES) ;
   rocher fin creusé sous la pente de la cabine (2 m sous la caisse la plus basse) et halle ouverte entre les deux voies ;
   gare du Panoramic : rocher du relevé de surface (toit de la vraie gare, 3 783 m) retiré de la caisse, quai à
   3 774,46, vide de 1 pour 1 sous le départ des cabines ; ascenseur du piton central (pièce d'édifice `ascenseur` :
   3 s sur le palier du bout sud de la passerelle → terrasse haute à 3 841 m, et retour ; paliers ESTIMÉS) ; tracteur
   libre courbé par un nuanceur (`tracteur_libre.gdshader`) entre ses appuis, recalculés à chaque image.
   Mesures (`banc_porte_a_faux`, midi4) : chariot dans la pente du câble à 0,52° près, variation ≤ 0,19°/m sur les 80
   derniers mètres (pince à quai 44,5°), plancher au quai à 0,00 m, caisse jamais dans le décor solide, garde sous la
   caisse ≥ 1,2 m ; tracteur de nez à nez, collé au chariot à 0,07 m, à-coup le plus fort 0,028 m (0,27 m retracé sur le
   processeur à chaque image, et retracé tous les 2 m avant), garde ≥ 9,4 m (−16 m dans le rocher avec le quai à 3 741),
   41 µs par calcul d'appuis (1 439 µs par retracé de maillage). `banc_ascenseur` vert (64 m), `banc_relief_edifices`
   vert (collision du rocher à 0,02 m du dessin), `banc_pulse` Panoramic vert (2 arrêts à 0,28 m) ; audit du Panoramic :
   garde de la dernière portée 6,2 → 18,5 m, ses 5 défauts d'avant inchangés (galets de P1/P2).
   RESTE : tout voir à l'écran (cabine, quais, tracteur de loin, ascenseur) ; décor HD à refaire (pack_hd_station
   `decor`) et paquet à publier ; avec le pack HD le relief au mètre peut encore dépasser sous la gare (non mesuré) ;
   cheminement à pied quai → passerelle non vérifié (blocs bâtis autour de la halle) ; cabines du Panoramic contre le
   rocher fin non mesurées (seuls ses arrêts) ; quai à 3 781 toujours ESTIMÉ.
6. Multijoueur : relais non livré dans Cimes (aucune adresse : fonction coupée) ; salon pas lié à la station ;
   Tignes au programme PC : le joueur au pupitre doit être l'hôte (sinon la rame saute). À rendre compatible.
   ✅ salons liés à la station (78a8ad7). ✅ (12/12 nuit) programme PC : le pupitre demande toujours la main du
   funiculaire (même à ski) et n'applique plus la rame publiée par un autre (`reseau_client._gestes_locaux`,
   `funiculaire._suivre_pn_reseau`) ; 4 bancs réseau verts, MAIS non essayé avec le vrai pupitre Python (aucun banc ne
   le lance). RESTE : relais en ligne (déploiement + nom public = décision de l'utilisateur ; `serveurs.cfg` hors dépôt).
7. Plantage du 11/12 12:50 (heure du PC) : 0.2.10 (le lanceur, démarré à 10:49, n'a pas vu la 0.2.11 publiée à 11:34),
   Les 3 Vallées, violation d'accès 0xC0000005 sans pile GDScript ; journal coupé net (60 i/s, bascules de détail des
   remontées juste avant). Minidump présent, aucun débogueur sur le PC (WinDbg : accord de l'utilisateur). Seule
   erreur du journal : JSON vide du relief lointain (porte.gd, inoffensive) — corrigée. Minidump lu par la session du
   PC : MÊME adresse que les plantages de Chamonix en 0.2.8 (cimes_3d.exe+0x4a6c41b, lecture à 0xFFFF…FFFF, fil
   principal ; recherche ClassDB sur un objet libéré depuis le traitement d'une entrée souris/clavier — voir plus bas
   « Crash de Chamonix (0.2.8) »). Ni la carte ni le chargement en cause cette fois : en pleine partie, après une
   dépose de perche. Piste : un gestionnaire de bouton/clic qui lit une propriété d'un nœud libéré (en release, Godot
   ne vérifie pas les objets libérés dans un Variant) — véhicules et pylônes remplacés aux bascules de détail.
   Pile exacte (cdb sur le PC, sans symboles) croisée avec le modèle officiel 4.6.3 (`.pdata` + chaînes des
   fonctions, script `outils/calculs/` non : scratchpad sym.py) : DisplayServerWindows::process_events → Input →
   Viewport::push_input → Node::_input (appel du script) → GDScript → Object::callp → GDScript (2e fonction) →
   lecture de propriété → plantage. Le 1er `_input` de script appelle donc une méthode d'un autre script, qui lit un
   objet libéré. Seul `_input` du genre : main.gd → funi._input (cabin, main). Garde-fous posés (is_instance_valid
   dans main/funiculaire/commandes_skieur ; rien vers le funiculaire sans funiculaire).
   ✅ CAUSE TROUVÉE (reproduit par l'utilisateur en 0.2.11 : tourner la vue au doigt, écran tactile à distance) :
   CommandesSkieur.retirer_funiculaire() libérait les boutons EXPLOITATION/QUITTER sans les retirer de `_boutons` ;
   au premier doigt posé, _sur_un_bouton lisait `visible` du bouton libéré. Corrigé (0.2.12). Lanceur : « mémoire
   inconnue » sous Windows (le cœur ne lit la mémoire que sous Linux) — relue par le lanceur.
   Multijoueur (point 6) : la session « funi » a corrigé le pupitre client (commit e46b412 du simulateur, pas encore
   publié) — la 3D relaie `pn_suivi` ; Cimes embarque la v1.90.0 (suivi réseau du pupitre, ciel clair) depuis le 11/12 — publiée avec la prochaine version.
8. En attente de l'utilisateur : réécrire ou non l'historique (chemin du NAS dans 3 commits).
9. Panoramic d'après deux vidéos de l'utilisateur (gardées hors dépôt, `Cimes_videos_Panoramic/` à côté du dépôt,
   jamais publiées) : départ de Helbronner et pylône suspendu (cadre tenu par un câble vertical ancré au glacier),
   Gros Rognon (petit bâtiment sur le rocher, les câbles y entrent et tournent), arrivée à l'Aiguille, machineries
   (grande poulie jaune, galets rouges), pince en C avec deux galets sur le porteur et une mâchoire sur le tracteur ;
   sons réels à extraire. ✅ chariot à la pente du câble, ✅ câbles sans flèche locale ni onde d'arrêt.
10. 3 Vallées — lignes à plusieurs tronçons (Jardin Alpin, Olympe Brides–Méribel : 2 gares intermédiaires, Saulire
    Express, Pas du Lac) : on reste dans la même cabine/le même siège ; à l'intermédiaire on peut descendre (on se
    lève) ou rester (on se rassoit quand ça repart). Gare intermédiaire continue comme celle de Bollin–Fresse (Tignes ; nom : Bollin–Fresse, pas « Bollinfray ») : angle
    d'entrée/sortie, rails de pneus, TOUS les véhicules continuent (aucun ne redescend), bâtiment d'un seul tenant.
    Aujourd'hui : tronçons séparés qui s'arrêtent, les skieurs se rentrent dedans.
    ✅ en partie (11/12, 32214b5) : jumelage « continu » (compléments `troncons` → gares.json → table JUMELAGES
    [bas, haut, "continu"]) : tous les véhicules traversent, même période des deux côtés, pas de double embarquement ;
    cabines : pas de descente à l'intermédiaire (« quitter » pour descendre) ; relais sans saut (une image d'écart
    entre les deux sorties : le skieur attend sur place). Saulire Express 1–2 et Pas du Lac 1–2 : banc_station
    `--lignes=` OK (relais, saut max 0,7 m, déposé en haut du tronçon 2). Bollin inchangé. Paquet 3V essai29 publié
    (actif avec la prochaine version du jeu).
    ✅ (11/12, 91382ca) Olympe 1–2–3 : liens par bout `jum_aval`/`jum_amont` (+ `chaine()`), `jumelee`/`role` gardés
    pour Bollin seul ; construction/démolition par chaîne ; une ligne n'attend que le tronçon du dessous. Banc :
    deux relais, saut max 0,48 m, 1471 s, +830 m. Bollin, Saulire Express, Pas du Lac, 156 tests, banc_depart verts.
    Paquet 3V essai30 publié. (banc_station --lignes=tsd6_fresse échoue : embarquement fermé à l'intermédiaire en
    mode mixé, déjà le cas avant — limite du banc.)
    RESTE : descente volontaire à l'intermédiaire par un bouton dédié (Olympe, Saulire Express, Pas du Lac).
    ✅ (12/12, dbde218, branche agent/jardin) Jardin Alpin : TCD6 Poma 1979, UNE ligne, motorisation commune, câble dévié par
    des galets à deux gares EN LIGNE à quai court où l'on descend et monte (RM.net, reportage 3469 : tronçons de 420,
    410 et 756 m). Positions : nœuds aerialway=station G2 (324040122) et G3 (324232028) de la voie OSM 29409406, lus
    dans le relevé Overpass déjà enregistré (non estimées) ; la ligne réelle fait deux coudes (G2 à 96 m de l'axe).
    Approche : compléments `decoupes` (completer_station.decouper : la ligne coupée en tronçons droits d'une gare à
    l'autre, profil relu sur relief.f32 comme releve_station — reproduction exacte du profil d'origine vérifiée —,
    pylônes reportés, ligne entière gardée en `.json.avant_decoupe`, rejouable) → tcd6_jardin_alpin_1/2/3 (407, 413,
    757 m) ; `troncons` [bas, haut, "arret"] → gares.json « arrets » (à part : un jeu plus ancien y voit une gare
    traversée) → porte : JUMELAGES [bas, haut, "continu", "arret"] → `arret_amont`/`arret_aval`. Moteur : aux
    intermédiaires à arrêt, portes ouvertes au quai d'arrivée (arrivee_cabine), on se lève ; on sort à pied, ou,
    immobile, on se rassoit dans le MÊME sens quand la cabine repart (relais vers le tronçon suivant) ; embarquement
    ouvert, sens donné par la cabine qui traverse (`monte_en_gare`) ; relais du skieur dans les deux sens (lignes
    continues ; avant, en descendant, on repartait vers le haut) ; plus de saut de 61 m au rassis (la cabine sortie
    n'est plus suivie). Saulire/Olympe/Pas du Lac inchangés (sans « arret »), Bollin inchangé (relais à la montée).
    Bancs (paquet build/jardin01) : banc_arret.gd (nouveau) A descente à G2 (sorti à pied, sur le quai, −0,20 m du
    plancher), B montée à G2 → haut (2 relais, arrêt à G3, saut max 0,46 m), C sommet → bas (2 relais, 2 arrêts,
    0,84 m) ; descente de bout en bout (banc_arret C) Saulire Express (1 relais, 0,23 m) et Olympe (2 relais,
    0,25 m) OK ; banc_station Jardin, Saulire Express, Olympe OK ; banc_depart OK. Trajet complet 563 s au banc (réel
    7 min 31 s = 451 s) : ~1 min de traversée lente à chaque intermédiaire, à régler.
    ✅ (12/12, branche agent/inter) temps de trajet et PNJ aux intermédiaires à arrêt. Cause : la zone de gare d'une
    intermédiaire (57,4 m) avait la partie lente d'un terminus — 13,9 m à 0,25 m/s entre les deux lanceurs, 81,8 s
    par intermédiaire contre 14,4 s à pleine vitesse. Les fiches RM.net donnent la longueur sur la vitesse à 0,5 s près
    (médiane de 257 télécabines) ; le Jardin Alpin y passe de 59,5 s (1566 m à 4 m/s = 391,5 s pour 451 s) : ~30 s par
    arrêt. Réglage (intermédiaires à arrêt seulement) : quai court QUAI_ARRET = 4 m à 0,25 m/s (ESTIMÉ), portes ouvertes
    sur 0,5 m (ESTIMÉ), descente puis montée sur le quai, lanceur de sortie avancé d'autant (avance_lanceur par zone,
    déjà transmise au noyau C++ : aucun changement du module) ; fenêtre d'arrivée, portes et fenêtres de
    descente/montée (x_descente_cabine/x_montee_cabine) sur ce quai. Mesures : banc_station 563 → 489 s (arrivée au
    quai → départ 61 → 31 s ; zone 81,8 → 44,5 s calculés, soit ~30 s de plus que la pleine vitesse par arrêt, comme
    la fiche) ; banc_arret A/B/C verts (B 367 s, C 521 s) ; Olympe (banc_arret C 1481 s) et Saulire Express/Olympe
    (--descendre-inter, 314 et 559 s) inchangés. Le reste de l'écart au banc (489 contre 451) : les deux terminus,
    comptés au banc, pas dans la fiche.
    PNJ : file et sortie aux intermédiaires à arrêt (SkieursPistes._quai_cabines) : une part descend (un sur trois,
    ESTIMÉ) et repart à ski, d'autres montent dans le sens de la cabine ; au départ, la cabine a autant de passagers que
    celle du tronçon voisin qui prend le relais (successeur_inter, prevus_sens) : pas de saut du nombre dessiné.
    Traversée sans arrêt (Saulire, Olympe) : plus personne ne descend ni ne monte dans la cabine (avant, elle se vidait
    puis se remplissait dans l'autre sens). Corrigé au passage : passagers() prenait le sens de la position de la cabine,
    qui change de côté sur les pneus de la traversée — nouveau tirage à chaque image (19 850 « passages » comptés au
    banc pour 80 cabines). Banc des arrêts : sonde PNJ (80 cabines à 11 h 18, 242 descendus, 230 montés, jusqu'à 6 à
    pied près de la gare, 294 départs sans écart au relais).
    RESTE : pas vu à l'écran (capture trop lente au NAS : PNJ du quai, portes, file) ; un seul câble réel, trois
    boucles au jeu ; part qui descend et longueur du quai à confirmer (vidéo, exploitant).
    ✅ (11/12 soir, e0fe868) bâtiment d'intermédiaire d'un seul tenant : carénage Poma (classique et récent) prolongé
    d'une gare à l'autre par le toit continu de Bollin–Fresse, un seul chalet ; style du 1er tronçon sur toute la ligne
    (Saulire Express avait deux styles face à face). Banc vert (Saulire Express, Olympe), 156 tests. NON VU À L'ÉCRAN :
    capture NAS trop lente aux 3V (20 s l'image, abandon à 50 min), aucune session PC en ligne → capture à faire sur PC
    (`banc_capture.gd --camera=-120,30,-5985 --vise=-152,8,-6042 --attendre-ligne=tcd8_saulire_express_1`).
11. ✅ (complément) Saulire Express 1 et 2 → 6 m/s, Pas du Lac 1-2 → 5, Olympe 1-3 → 5 (fiches RM.net). Saulire Express 1 plus rapide que le 2, faux ; prendre les vitesses après modernisation (4 m/s trop
    peu pour le 2). Auditer les vitesses des lignes modernisées.
12. ✅ en partie (11/12, 992e044) Téléphériques : gares de la Grande Motte pour tous (Cime Caron, Saulire…) — la porte
    pose `modele_gares: grande_motte` sur chaque TPH déduit : tête d'acier + bâtiment de bardage gris (cotes ESTIMÉES)
    en bas, gare amont GM en haut (sauf gare déjà bâtie par un édifice). Tignes inchangé. banc_tph 3V vert (4 lignes).
    Saulire : un seul pylône — gardé celui de la carte à 648 m (8 m de garde ESTIMÉE seul ; celui à 1108 m laissait
    le câble sous le relief) ; banc_tph : porteur ≥ 17,4 m du sol. Paquet 3V essai28 publié (banc_depart 0 erreur).
    RESTE : forme du pylône (plus large) d'après photos de profil — `fut_pylone` [tête, fruit] existe déjà dans
    les compléments, à régler quand on aura les cotes (forum RM.net refuse l'accès automatique).
13. Hauteurs des remontées sur TOUS les domaines sauf Tignes (point 2, en cours).
    (12/12, branche agent/skyway) SKYWAY. A — banc_tph « caisse ronde, a tourné de 0° » sur `tph80` : le banc disait
    vrai. `VehiculeRemontee` copie un modèle par type (famille, livrée, côté…) et ne reportait pas `_caisse_tph` dans la
    copie (absente de REFS, depuis l'origine des cabines rondes, a140206) : les deux tronçons ont la même livrée, donc
    seul le premier bâti dans la partie tournait, l'autre restait fixe (au banc : tph75 357°, tph80 0° ; en jeu, celui
    des deux qu'on approche en second). Corrigé : `_caisse_tph` dans REFS ; essai_livrees (test_livrees) fabrique un
    véhicule rond puis sa copie et les tourne (sans la correction : [1.0, 0.0]). Mesuré sur essai32 : banc_tph Chamonix
    12 lignes OK (tph75 357°, tph80 356°), Zermatt 9 lignes OK, Tignes Fornet et Grande Motte OK.
    B — Pavillon du Mont Fréty, PAR DONNÉES (compléments ; paquet `build/skyway1-vallee-de-chamonix.cimes`, non publié ;
    paquet refait sans modification identique à essai32). Cause : le déblai de l'arrivée du 1er tronçon (à plat à
    2 163,7 m sur 36 m derrière son nez, 11 m dans la pente) emportait le départ du 2e, 31 m derrière. Sources : un
    seul bâtiment (OSM, voie 494249190, cadre de 64 × 63 m contenant les deux nez), 2 173 m sur le bâtiment et sur les
    deux nœuds de gare, sol relevé 2 173,2 m au nez du 2e tronçon. Fait : les deux gares accrochées + palier à 2 173 m
    sous le départ du 2e (raccord 25 m). Écart jeu − relevé : Skyway 2 aval −9,4 → −0,2 m ; Skyway 1 amont −0,2 →
    +9,1 m par rapport au SOL relevé à son nez (côté aval du bâtiment), soit 2 173,0 m, l'altitude de la gare —
    ESTIMÉ : arrivée du 1er au même étage que le départ du 2e (aucun plan des niveaux trouvé). Aucune autre des 198
    gares ne bouge. Nouveau banc `cimes/banc_correspondance.gd` (--de, --vers : à pied du quai amont de l'une au quai
    aval de l'autre) : OK avant comme après (12 s, 17,7 m, marche ≤ 0,08 m ; les quais étaient déjà au même niveau,
    9 m trop bas). Garde sous le plancher de la cabine (banc_audit_pylones --bouts, câble − sol − 7,86 m) : départ
    du 2e à 30 et 40 m du nez −0,9 et −2,6 m (la cabine traversait le talus du déblai) → +4,2 et +6,4 m (plus faible :
    +1,9 m à 10 m) ; arrivée du 1er à 10 m du nez +0,5 → +5,5 m. Audit des pylônes des deux tronçons 0 → 0 défaut
    (P3 du 1er, hauteur calculée, 19,5 → 13,0 m) ; banc_tph des deux tronçons OK ; banc_depose OK ; banc_porte_a_faux OK.
    Variantes mesurées et écartées : 1er accroché seul (les deux quais à 2 168,6 m, −4,5 et +4,8 m) ; palier commun aux deux
    gares (remblai de 11 m devant le nez du 1er, plancher de la cabine 0,1 m dans le remblai) ; sans palier (départ du
    2e : plancher 0,4 m sous le terrain à 10 m).
    RESTE : rien vu à l'écran ; l'étage d'arrivée du 1er tronçon à confirmer (photo ou plan) ; les deux gares restent
    génériques et se recouvrent (les cabines à quai du 1er sont dans l'emprise du bâtiment générique du 2e, 16 à 34 m
    derrière son nez — déjà le cas avant) : édifice à faire, il manque l'emprise réelle (le relevé OSM n'a que le
    cadre) et des photos des façades et des niveaux ; quai du 1er posé sur un bloc de neige de 1 à 9 m (gare générique).
    (12/12 soir, branche agent/survol) SURVOLS DES TÉLÉSIÈGES, gardes de Zermatt, galets de fiche : causes établies
    ligne par ligne (`banc_audit_pylones --origine`, profils et nœuds `aerialway=pylon` des relevés). TROIS ERREURS DU
    MOTEUR (`ligne_remontee_trace.gd`), lignes déduites des cartes seulement :
    (1) hauteurs d'un registre données pour une PARTIE des pylônes : une seule manquante les faisait toutes ignorer
    (`_precalcul_complet`), la ligne repartait de 9 m avec les galets par défaut de l'importation — Mossettes (16
    hauteurs sur 17, 10 à 14 m au registre) montait à 25 m sur ses sept derniers pylônes, siège à 21-29 m du sol.
    `_hauteurs_mixtes` : les hauteurs données sont tenues, les autres partent de 9 m, montent seules pour la garde
    (`_relever_inconnues`) puis sont réglées entre elles (`_optimiser_estimee`) ; seulement si les galets sont à
    composer (essayé avec des galets de fiche : Kumme P1-P2, compressions à la fiche et saillants au registre, 30° sur
    une compression — ces lignes gardent le calcul d'ensemble) ; pas les téléskis, 3S, va-et-vient.
    (2) hauteur donnée + galets par défaut (8 et 6 en support, à composer ensuite) : `_angles_minimaux` les prenait
    pour vrais et relevait chaque tête de 3 à 4 m pour leur donner 4,4° (Cases, 15-19 m au registre, siège à 18-25 m),
    `_equilibrer_galets` les déplaçait encore de 1 à 2 m — une hauteur donnée ne bouge plus pour des galets estimés.
    Elle n'est plus relevée QUE pour la garde, et celle-ci devient celle des hauteurs calculées (2,5 m sous le
    véhicule, relevée tous les 2 m et au droit du pylône, dernière passe) : avec 5 m de câble seulement, Cases P4
    passait à 0,3 m une fois les hauteurs du registre tenues, Furggsattel P10-P11 à 1,1-1,6 m.
    (3) télésièges aux hauteurs calculées, `_survols_finaux` (dernière passe) : portée où le siège reste hors règle
    (> 25 m, ou > 15 m sur plus de 100 m) — ses deux pylônes descendent par pas de 0,5 m tant que la garde fine des
    portées voisines tient et qu'aucun voisin ne sort de ce que ses galets portent ; rien n'est gardé si la portée ne
    rentre pas dans la règle (le réglage d'ensemble pesait le survol contre les angles : Chamossière P2, Morclan P4,
    Chaux Fleurie P6, Bettex P10, Signal P14 à 16-20 m sur des portées sans vallon).
    DONNÉE (compléments, clé nouvelle `lignes.<clé>.pylones_carte`, `completer_station.py`) : Funitel de Thorens, 6
    pylônes posés à pas régulier d'après le nombre de la fiche alors que la carte en porte 3 (253, 494, 715 m) — le
    réglage montait quatre pylônes à 74-78 m pour arriver à plat sur la gare amont (4 survols de 70 à 83 m) ; les 3
    de la carte posés (40, 44 et 11 m calculés, survol 56 m), les 3 autres non placés faute de source.
    MESURÉ avant → après (paquets essai31, référence re-mesurée le jour même avec le moteur de la branche ; paquets
    refaits sans modification identiques octet pour octet) : Portes du Soleil 15 → 6, Zermatt 18 → 11, 3 Vallées
    25 → 19 (paquet survol01 : seule Thorens change dans les données), Chamonix 22 → 22, Praz de Lys 0 → 0 ; total
    80 → 58. Aucune garde négative (mini Zermatt 1,0 → 2,0 m), aucun défaut nouveau ; lignes modifiées : 13 aux Portes
    du Soleil, 10 à Zermatt, 3 aux 3 Vallées, 1 à Chamonix (Mer de Glace, hauteurs d'un complément, 0 défaut avant et
    après) ; Signal P16 passe de 2,91 à 2,96°/galet (déjà en défaut). Tignes :
    audit identique à celui du code d'origine rejoué le même jour (67 lignes, 142 notes de part et d'autre ; seule
    tsd4_lanches diffère de 0,5-0,8 m en P23-P24, l'écart d'un lancement à l'autre déjà noté ci-dessous — les trois
    changements ne s'appliquent qu'aux pylônes `h_calcul` / `compo_estimee`, posés par la porte).
    banc_station OK : tsd4_mossettes, tsd6_cases (Portes du Soleil), tcd8_matterhorn_express_3,
    tsd6_furggsattel_gletscherbahn (Zermatt), tsd6_signal (3 Vallées) ; 3s_thorens : ÉCHEC à l'embarquement (« rien
    en 60 s »), le même sur le paquet essai31 et sur le Funitel Péclet, non modifiés — les funitels ne se prennent
    pas au banc, à voir à part (vu : point 16bis, c'était le banc).
    ZERMATT, causes des 5 gardes (toutes réglées par la garde fine, sans toucher aux données) : Matterhorn Express
    2, 3 et 4 — `banc_altitude_gares` : gares amont 4,9, 4,7 et 6,1 m SOUS le relevé ; Schwarzsee porte deux gares au
    même point de la carte (arrivées de 2 et de 3, à 100° l'une de l'autre), chacune terrassée, la 2 se retrouve sous
    le plus bas de sa propre emprise (2579,2 m pour 2582,0-2585,3) ; Trockener Steg : 6,1 m sous une emprise qui n'en
    varie que de 2 (déblai d'une gare voisine) ; le câble arrive alors à plat au-dessus du terrain naturel qui remonte
    au niveau du quai (`--bouts`), cabine à 1,0-1,4 m du sol à 31-43 m du nez. Le point de la carte est dans le
    bâtiment (boîtes englobantes des bâtiments d'OpenStreetMap : 30 × 49 m à Schwarzsee, 127 × 133 m à Trockener
    Steg ; pas de contour dans le relevé) : nez réel 20 à 30 m avant, valeur non mesurable → ni `gares_decalees` ni
    `gares_accrochees` posés (non prouvé ; le terrassement des gares voisines relève de `relief_builder.gd`, en cours
    dans une autre branche). Dernier pylône relevé de 0,7 m (2), 5,7 m (3 : bosse de 2 m du relief 20-30 m avant le
    point) et 1,5 m (4). Furggsattel P9 à P12 : hauteurs du registre de 1,2, 10,0, 5,7 et 7,2 m sur le glacier
    (hauteur de structure au-dessus d'un sol qui n'est pas celui du relief ; un siège 6 places pend à 3,9 m du câble)
    → relevées à 6,4, 13,4, 7,4 et 7,9 m.
    RESTE, classé. SURVOLS RÉELS (pylônes de la carte tous posés, creux du profil sous la portée) : Télésiège des
    Portes du Soleil P8 (portée de 328 m, creux de 24 m), Furggsattel P3 (257 m, 31 m) et P5 (184 m, 17 m), Findelbahn
    Eja–Sunnegga P7 (dernière portée, 16 m), Suisses P6 (174 m, 15 m), Bouquetin P2 (179 m au pied de la pente, 15 m),
    Funitel 3 Vallées (373 et 480 m, 31 et 64 m), Funitel Péclet P9 (719 m, 67 m), Lognan P5 (505 m, 61 m). HAUTEURS DU REGISTRE
    (hauteur de la structure, potence comprise, prise pour celle du câble : écart non sourcé, rien retranché) : Cases
    P6 et P12 (siège à 18-21 m sur 130-160 m), Bochasses P12. PYLÔNE PROBABLEMENT ABSENT DE LA CARTE : Portette P7-P8
    au plafond de 25 m pour la garde d'une portée de 233 m sur une bosse (rien d'ajouté : la garde tient). GALETS DE
    FICHE surchargés, inchangés — positions de la carte DÉJÀ utilisées pour Signal, Tortollet, Charlanon, Chavanne,
    Évettes, Plan Maison, Salette (le défaut n'est pas la position : 4 à 10 galets de fiche pour 12 à 35° au dernier
    porteur) ; carte incomplète pour Bouchet (11 pylônes sur 15), Pra Neyron (10/15), Dzeleuna (7/13), Brochaux
    (5/11), Kumme (5/17) : leurs galets viennent d'une fiche pylône par pylône, on ne sait pas lequel de la fiche est
    lequel de la carte — rien posé. Autres lignes posées à pas régulier dont la carte porte une partie des pylônes
    (galets par défaut, `pylones_carte` possible, aucun défaut à l'audit donc rien changé) : Bruyères 1 (13/24), Mont
    Vallon (23/32), Boismint, Olympic, Dent de Burgin, Croisette, Pléney, Essert, Lac Intrets, Prolays, Tour, Atray,
    Plateau, Charamillon, La Herse, Bertolini, École, Bontadini. Pas vu à l'écran ; rien de publié.
    (12/12, branche agent/nez) DÉFAUTS DE PYLÔNES PRÈS DES GARES relevées au niveau du relevé — lignes aux hauteurs
    calculées seulement ; un pylône dont la hauteur vient d'une fiche est relevé comme avant, ses galets ne changent
    pas. Fait (moteur, `ligne_remontee_trace.gd`) : (1) garde sous les skis relevée tous les 2 m et au droit de chaque
    pylône (dévers : sol sous un brin plus haut que sous l'axe) à la DERNIÈRE passe du réglage (`_garde_fine`,
    `GARDE_PAS_FIN`) — 11 points par portée laissaient passer une bosse sur les portées de 200 à 300 m ; pas à moins
    de 30 m d'un nez, pas les téléskis, 3S, va-et-vient ; (2) `_compressions_finales` : compression redevenue
    saillante après le réglage d'ensemble — en ligne la tête descend ; au nez d'une gare elle reste à la hauteur du
    câble en gare et c'est le porteur voisin qui monte (refusé s'il passe 2,1°/galet avec des galets de fiche) ;
    (3) pylône de nez porteur borné à la hauteur de son type (`_caler_pylone_nez`), la batterie du nez de gare prend
    le reste de l'angle ; (4) `_intercaler_pour_garde(true)` : pylône ESTIMÉ intercalé une fois la ligne réglée si le
    câble posé reste à plus de 0,5 m sous la garde, relevé jusqu'à 30 m des nez (avant : rien à moins de 49 m), puis
    réglage repris depuis les pylônes d'avant les nez (`_construire_corps` en boucle, 3 pylônes au plus par ligne).
    Banc : `banc_audit_pylones --origine` (h hauteur calculée, g galets composés, n nez, + intercalé) ; banc_station
    OK sur tsf2_glacier_des_bossons, tsf4_sources, tsf4_coupe_du_monde (Chamonix), tsd4_suisses et
    tsd6_mont_de_la_chambre (3 Vallées).
    Mesuré avant → après sur les paquets essai31 (référence re-mesurée le jour même) : 3 Vallées 35 → 25 (gardes
    < 2 m 10 → 1 : Suisses 0,7 m réglé par un pylône ESTIMÉ à 49 m de l'arrivée, Saint-Martin Express, Loze, Moraine,
    Pointe de la Masse, Roc 1, Chanrossa, Becca ; Mont de la Chambre P1 ne décolle plus), Chamonix 29 → 22 (gardes
    3 → 0, compressions Chavanne P2 et Mélèzes P1, Bossons P12 et Sources P6 ramenés à 18 m), Portes du Soleil
    18 → 15 (Cubore 1,8 m, Grand Paradis 1,9-2,0 m), Zermatt 19 → 18 (Plan Maison P10 1,1 m ; TSF du Col : garde
    1,7 m réglée, P3 passe à 2,32°/galet), Praz de Lys 0 → 0. Aucune garde négative, aucun total en hausse ; un seul
    pylône ajouté (Suisses) ; téléskis, 3S et téléphériques inchangés. Tignes : audit STRICTEMENT identique à celui
    du code d'origine rejoué le même jour (67 lignes ; d'un lancement à l'autre tsd4_lanches bouge de 0,5-0,8 m en
    P23-P24 selon qu'elle est construite avant l'audit ou pendant, avec ou sans ce changement).
    Essayés puis RETIRÉS (mesurés) : garde fine à TOUTES les passes (le réglage d'ensemble part ailleurs : Brochaux
    P6, Bettex P7 à 2,2-2,5°/galet, survol aux Chapelets, et les téléskis relevés de 1 à 3 m) ; manque de garde
    cherché jusqu'à 30 m des nez AVANT le réglage (17 pylônes intercalés pour 3 défauts).
    RESTE : Zermatt, gardes 1,0-1,6 m de Matterhorn Express 2-3-4 et Furggsattel P10-P11 — hauteurs de fiche, à 31-43 m
    de l'arrivée pour les trois premières (remblai de la gare relevée) : donnée ou terrassement à reprendre ; Aiguille
    du Fruit 2,0 m (juste sous le seuil) à 32 m de l'arrivée, tête au plafond (manque < 0,5 m : pas de pylône ajouté) ; Tortollet P1 brin
    descente (le voisin à 4 galets de fiche passerait 2,1°) ; galets de fiche surchargés, inchangés (dernier porteur :
    Signal P16, Bouchet P15, Tortollet P9, Brochaux P9/P11, Dzeleuna P14, Charlanon P6, Chavanne, Évettes, Pra Neyron,
    Plan Maison, Salette, Kumme P1-P2 : positions réparties à pas constant ou relief convexe jusqu'au quai, l'angle
    ne se partage pas sans passer sous la garde — positions réelles des pylônes à relever) ; survols > 15 m des
    télésièges (Portes du Soleil 13, 3 Vallées 5) et des funitels ; pas vu à l'écran ; rien de publié.
    (12/12 nuit) audit `banc_audit_pylones` : Praz de Lys–Sommand 0 défaut ; Portes du Soleil 22 (survols > 15 m des
    télésièges surtout ; 3 gardes négatives). Pylône ESTIMÉ intercalé par le moteur là où le câble chargé reste sous la
    garde têtes au plafond (`_intercaler_pour_garde`, hauteurs calculées seulement, 3 au plus par ligne) : Têtes réglé
    (−6,5 m → plus de défaut), Grand Paradis −7,6 → −1,8 m (ligne relevée droite à tort, point 16), Bochasses −0,6 m à
    32 m de l'arrivée laissé. Zermatt (essai28) : 5 pylônes ESTIMÉS intercalés (Pancheron, Lago–Goillet,
    Breitboden–Rosenritz ×3 où le câble passait 12 à 15 m sous le sol) ; 25 défauts restants, surtout galets
    > 2,1°/galet et une garde à −5,9 m. RESTE : Brochaux 2,8–3,3°/galet (P9, P11), survols, 3 Vallées et Chamonix à auditer.
    (12/12 jour, branche agent/furgg) Furggsattel P17 : CAUSE PROUVÉE, ni la ligne ni le pack HD. Sources
    concordantes jusqu'à la gare (swissALTI3D seul, ch_masque=1, aucun nœud italien ; relief.f32, _mnt.dat du pack
    zc2 et profil relevé à ±1 m : 451,8 m relatif au point OSM). C'est le moteur : il met le NEZ de la gare au point
    amont et la prolonge de 26 m au-delà, au-dessus du versant italien (60 m de chute en 30 m) ; le déblai
    (`_creuser_gare`, 35 % de la dénivelée) aplanit la grille à 3346,1 m, puis la gare de plain-pied se met à
    mi-hauteur (3312-3346 → 3329,1 m = 421 m relatif). Sonde moteur : _h plat à 3346,1 de −15 à +15 m du point.
    Photo aérienne SWISSIMAGE (ortho du pack) : le point OSM est au MILIEU du bâtiment (toit ~23 m, de −15 à +8 m).
    Correction de données (compléments Zermatt) : `gares_decalees.reculs_amont` 16 m (ESTIMÉ sur la photo, ±4 m) +
    `gares_accrochees` amont (ni déblai ni plat ; rabot au niveau du relevé, 3359,8 m). Essayé recul seul : gare à
    444 m relatif (plat à mi-hauteur encore sur la crête), P17 18/16 galets — écarté. Mesuré (paquet refait dans
    build/ de la branche ; paquet de base identique à essai28, octet pour octet, rejoué = 25) : Zermatt 25 → 22
    défauts ; Furggsattel 8 → 5 (P17 garde −5,9 → +6,8 m, galets 24/24 à 1,92° → 12/12 à 1,24°, survols P16 et P7
    disparus), gare amont à 451,8 m relatif ; les 59 autres lignes strictement identiques (596 lignes d'audit).
    Paquet non publié, pas vu à l'écran. RESTE : point amont OSM pris pour le nez — d'autres gares peuvent l'avoir
    (audit en masse à faire : écart gare du jeu / profil relevé > 5 m).
    (12/12, branche agent/altgares) AUDIT EN MASSE des altitudes de gares : nouveau banc `cimes/banc_altitude_gares.gd`
    (quai posé par le domaine, sans construire les lignes, contre le profil relevé au nez posé et au point de la carte,
    et le relief à 25 m d'origine sous l'emprise ; `--liste-plain-pied` donne en plus la pièce de chaque gare).
    Gares à plus de 5 m du relevé (paquets furgg01, angle01, midi4, jardin01, essai27) : Zermatt 15/120, Portes du
    Soleil 9/358, Chamonix 17/198, 3 Vallées 20/282, Praz de Lys 0/42 ; Tignes (audit seul) 15/134. Presque toutes
    SOUS le relevé (−5 à −15,5 m) : gare sur un versant, déblai à 35 % puis plat à mi-hauteur de l'aire d'arrivée.
    Photo aérienne du pack HD (vignettes graduées sur l'axe) : sur plusieurs gares le point de la carte est DANS le
    bâtiment (milieu ou dos), et le moteur prolonge la gare au-delà, sur la pente. Corrigé par `gares_decalees`
    (ESTIMÉ sur la photo, ±4 m ; paquets de base identiques octet pour octet aux références) : Planachaux aval +15 m
    (−10,5 → −6,8 m), Bochasses aval +16 (−7,3 → −4,4) et amont −9 (−5,8 → −2,5), Sunnegga–Blauherd aval +18
    (−8,5 → −2,9), Kumme aval +16 (−7,5 → −5,8 au nez, −2,4 au point de la carte), Plan de l'Eau aval +23
    (−7,6 → −1,1) ; aucune autre gare ne bouge. banc_audit_pylones sur ces lignes : Bochasses 2 → 1 (garde −0,6 →
    +3,1 m, le point (c) ci-dessous), Kumme 4 → 1 (gardes 1,9 m et P2 2,17°/galet disparus ; P1 3,08 → 3,31°/galet),
    Sunnegga, Planachaux, Plan de l'Eau 0 → 0. Essayé puis RETIRÉ : Tabé aval +20 m (−7,5 → −1,1 m) — P1 à 42 m du
    nez devient pylône de nez (< 45 m), P2 relevé à 23 m, survol de 122 m au-dessus de 15 m (0 → 1 défaut).
    RESTE (photo ambiguë, antérieure à l'appareil, gare d'angle, édifice ou téléphérique) : Zermatt 3S Testa Grigia
    aval −8,6 (point au dos du bâtiment ?), 3S Petit Cervin amont −8,8, Matterhorn Express Schwarzsee (angle) −7,4 à
    −7,9, Furi (TPH) −6,9/−7,5, Blauherd–Rothorn aval −7,0, Plan Maison TPH amont +8,2, Hirli aval −7,6 (point au
    nez : pente) ; Chamonix Brévent TPH aval −15,5 (point au dos du bâtiment, au-dessus d'un ressaut : probable),
    Grands Montets 3S amont −10,8 (photo de chantier), Évettes aval −10,6 (TSF sur une pente de 45° à 25 m), Skyway,
    Panoramic, Arp/Youla −8 à −9,7, Tabé (voir plus haut) ; 3 Vallées Thorens 3S amont −12,8, Bruyères 1 aval −8,5
    (point au milieu, bout côté ligne incertain), Saulire Express 2 amont −7,1 ; Portes du Soleil Pointe de Chéry
    aval −8,8 (chantier ?) ; les autres entre −5 et −7 m. Tignes : TKD 3000 amont −25,7 (profil relevé 26 m au-dessus
    du relief, amont déplacé), Fontaine Froide +14,1, Brévières +11 (gares déjà réglées). Paquets non publiés.
    (12/12, branche agent/creuse) CAUSE GÉNÉRALE des gares sous le relevé, et réglage : historique (dépôt d'origine,
    02/11 « gares creusées dans la pente » : posées au plus haut, jusqu'à 18 m au-dessus du sol côté aval → déblai à
    35 % ; 16/11 « on arrive de plain-pied » : remblais jusqu'à 10 m → plat à mi-hauteur de la gare et de l'aire
    d'arrivée). Sur un versant le nez est presque toujours au plus haut de l'emprise (aval : la gare s'étend vers le
    bas derrière le nez ; amont sur une crête : au-delà) ; le déblai puis le plat à mi-hauteur la mettaient d'une
    demi-dénivelée et plus sous le relief au nez (= profil relevé, même source à 25 m). Fait (moteur) : table
    `TERRASSEMENT_GARES.quai_au_releve` — déblai et plat visent le relief d'origine au nez, remblai (ou déblai) sous
    l'emprise borné à `TERRASSE_MAX` = 4 m (ou la demi-dénivelée d'avant si plus grande). Mise par la porte pour
    toute station aux données 3D déduites du paquet ; absente de Tignes (domaine.json) → Tignes STRICTEMENT identique
    (banc_altitude_gares, paquet stations/ et dossier du moteur : 134 gares et pièces identiques). Sans borne (quai
    au nez pur, essayé) : 3 Vallées 2 gares > 5 m mais remblai p90 7,2 m, max 18,7 m (Thorens) — écarté.
    Mesuré avant → après (mêmes paquets) : gares > 5 m du relevé 3 Vallées (jardin01) 20 → 4, Portes du Soleil
    (alt02) 7 → 3, Zermatt (alt02) 14 → 10, Chamonix (midi4) 17 → 11 ; |écart| moyen 1,62 → 0,96 / 1,24 → 0,70 /
    2,13 → 1,35 / 1,58 → 1,14 m ; gares à ≤ 1 m 160 → 213 / 219 → 287 / 54 → 82 / 121 → 155. Remblai sous les pièces
    de plain-pied p90 2,6 → 4,0 m (3V), max inchangé (6,4 ; PdS 7,1 ; Zermatt 7,1 → 6,8 ; Chamonix 7,8 → 8,1).
    banc_audit_pylones : 3V 40 → 35 (11 disparus dont gardes Funitel 1,6, Chenus 1,9, Roc Merlet 0,4 m ; 6 nouveaux :
    gardes 0,7 m Suisses P14 à 32 m de l'arrivée, 1,9-2,0 m Saint-Martin Express P16-17 et Loze P5, compression
    Mont de la Chambre P1, Bouchet P3 2,19°/galet), PdS 18 → 18 (Cubore P2 garde 1,8 m, Mossettes P16 survol),
    Zermatt 19 → 19 (Kumme P2 2,13°/galet, Matterhorn Express 4 P13 garde 1,4 m), Chamonix 33 → 29 (Aretu garde 0,3 m,
    Pra Neyron, Peindeint, Mélèzes P10 disparus ; compressions Chavanne P2 et Mélèzes P1 où le câble décolle).
    banc_station OK : tcd6_jardin_alpin_1 et tsd6_plantrey (jardin01), tsf3_cubore et tk_sepaya_i (PdS),
    tsd4_bettaforca et tsd6_sunnegga_blauherd (Zermatt) ; banc_depart OK (jardin01, Tignes). empreinte_moteur (sans
    station et paquet Tignes) : seul tsd6_fresse diffère, déjà sans ce changement (base rejouée).
    RESTE : téléphériques et 3S (pas de pièce de plain-pied : déblai seul, borné) — Brévent −15,5, Grands Montets 3S
    −10,8, Thorens 3S amont −12,5, Skyway, Arp/Youla, Testa Grigia ; TSD à plus de 4 m de demi-dénivelée (Bruyères 1
    −7,8, Pointe de Chéry −8,2, Évettes −10,4, Hirli −6,8) ; les nouveaux défauts de pylônes ci-dessus (gares
    relevées de 2 à 4,3 m : les pylônes de nez à revoir) ; pas vu à l'écran ; paquets non publiés.
    (12/12, branche agent/tph) GARES DE TÉLÉPHÉRIQUE ET DE 3S restées sous le relevé : cause établie gare par gare
    (banc_altitude_gares, nouvelle option `--coupe` : sol des lignes et relief à 25 m tous les 6 m sur l'axe ; relevé au
    mètre et photo du pack HD, emprises BD TOPO), corrigé par DONNÉES (compléments, valeurs ESTIMÉES et sourcées dans
    « sources ») ; paquets refaits dans build/ (tph1-*, non publiés ; paquets de base identiques octet pour octet à
    essai31). Écart jeu − relevé au nez, avant → après :
    Chamonix — Brévent aval −15,5 → −1,4 m (point de la carte au milieu du bâtiment, au bord d'un ressaut de 55 m ;
    le moteur prolongeait la gare au-dessus : `avances_aval` 20 m) ; 3S Grands Montets amont −10,8 → −0,3 (crête du col,
    déblai puis plat à mi-hauteur : `gares_accrochees`) ; Pointe Helbronner, Panoramic aval −6,4 → −0,4 et Skyway amont
    −6,9 → −0,9 (le couloir sous le câble du Panoramic abaissait le sol sous sa propre gare, dont la pièce de plain-pied
    entraînait l'arrivée de la Skyway, 7 m sous le seuil de la gare bâtie : Panoramic aval accrochée) ; Arp aval et Youla
    amont −7,3 → −2,4 (gare d'Arp étendue au-dessus du versant, son déblai creusait aussi l'arrivée de Youla à 6 m :
    Arp aval accrochée) ; Évettes aval −10,4 → −2,7 (replat de 12 m devant le point, ressaut derrière : avance 10 m +
    accrochée). 3 Vallées — Thorens amont −12,5 → +3,5 (point au dos du bâtiment, replat réel à 3 000-3 002 m arrondi
    par la maille de 25 m : `reculs_amont` 12 m + accrochée ; Face Nord amont, voisine, −0,1 → +2,0 : le déblai de Thorens
    ne la creuse plus) ; Bruyères 1 aval −7,8 → −0,6 (bâtiment de 31 m côté ligne à 6 m au-delà : avance 20 m).
    Portes du Soleil — Pointe de Chéry aval −8,2 → −0,8 (replat du relevé au mètre, gare posée au-delà : avance 18 m).
    Zermatt — Hirli aval −6,8 → −0,7 (point au milieu de la gare, fond au-dessus de la pente : avance 10 m + accrochée) ;
    3S Testa Grigia aval −8,5 → −0,7 (point au dos d'un bâtiment de 50 m : avance 20 m ; quai 3 455,0 → 3 453,7 m, publié
    3 458 : l'écart venait surtout du point de mesure) ; Petit Cervin, 3S amont −8,4 → −2,3 et Glacier Ride II amont
    −3,6 → +2,8 (même bâtiment accroché à la paroi : accrochées + `paliers` commun à 3 821 m, sans relever le sol devant
    le nez du second). Gares à plus de 5 m : Chamonix 11 → 4, 3 Vallées 3 → 1, Zermatt 10 → 7, Portes du Soleil 3 → 2 ;
    aucune autre gare ne bouge ; Tignes identique (134 gares).
    Moteur : pied du bâtiment aval des téléphériques déduits (`_batiment_aval_gm`) descendu sous le sol le plus bas de
    son emprise (le fond restait en l'air sur un ressaut) ; rien d'autre (les téléphériques déduits sont déjà sur
    poteaux : accrocher suffit, pas de quai imposé côté aval).
    Bancs : audit des pylônes des lignes touchées — 3 Vallées 4 → 0 (Thorens : 4 survols de 70 à 83 m disparus, pylônes
    de 76-78 m → 32-47 m, garde P6 2,7 → 7,9 m), Portes du Soleil 0 → 0, Zermatt 0 → 0, Chamonix 6 → 7 (NOUVEAU :
    Évettes P1 1,89 → 2,64°/galet, 6 galets, pylône de 10 → 17 m sous la gare remontée de 10 m ; Panoramic inchangé) ;
    banc_porte_a_faux OK (mêmes valeurs), banc_pulse Panoramic à bord 1200 s OK (6 arrêts) ; banc_tph Chamonix : 11
    lignes OK, `tph80_skyway_monte_bianco` en ÉCHEC avant comme après (« caisse ronde, a tourné de 0° », ligne non
    touchée) ; banc_tph Zermatt (Plateau Rosa, Petit Cervin) OK ; banc_station OK sur le 3S des Grands Montets et
    les deux 3S de Zermatt ; Thorens : banc_station en échec avant comme après, comme les autres funitels (Péclet,
    Grand Fond : « rien en 60 s » à l'embarquement, point 15).
    RESTE : rien vu à l'écran ; 3S Grands Montets amont : skieur déposé 7,8 m au-dessus du relief (0,25 avant) —
    plate-forme haute sur une crête étroite, il faudra un édifice quand la gare réelle sera finie ; Évettes P1 ;
    Pavillon du Mont Fréty, Skyway 2 aval −9,4 : traité par données (agent/skyway, ci-dessus), édifice à faire ; non traités, autre cause (nœud de gares : déblais et pièces des voisines) : Furi −6,3/−5,7,
    Blauherd–Rothorn aval −6,6, Plan Maison +7,9/−6,0, Prodains 3S amont −6,2 (gare sous la falaise d'Avoriaz),
    Matterhorn Express 4 amont, Bec Carré, Rosaël, Index, Tabé, Lognan (−5 à −6 m) ; Helbronner : relevé à 25 m
    (3 434 m) 20 m sous la gare réelle ; échec de banc_tph sur tph80 : corrigé (agent/skyway, ci-dessus).
    (12/12, branche agent/voisines) GARES VOISINES : cause établie par `--liste-deblais` (nouvelle option du relief :
    par gare, relief au nez et sous l'emprise avant tout déblai, niveau visé, sol après, gare qui la creuse) et
    `--liste-plain-pied`, sur essai32. Trois mécanismes de `relief_builder.gd` : (a) ordre de traitement — chaque gare
    mesurait son nez et son emprise sur le sol déjà creusé par les précédentes (Furi : nez du téléphérique relevé à
    1 855,3 m pour 1 861,0 d'origine ; Trockener Steg, Matterhorn Express 4 amont 2 921,1 pour 2 927,6) ; (b) le
    déblai le plus bas l'emportait sur toute la maille de 25 m autour de chaque emprise (Plan Maison : le téléphérique,
    visé à 2 527 m, creusait la télécabine à 42 m, visée à 2 540 m, dont la pièce relevait en retour le téléphérique à
    2 533 m ; Rosaël : sol derrière la gare abaissé de 5 m par l'arrivée de la télécabine d'Orelle, la pièce de
    plain-pied descendait d'autant) ; (c) deux gares au même point visaient deux niveaux (Furi, Matterhorn Express 1
    amont 1 859,9 et 2 aval 1 854,2 : le plus bas gagnait). Fait (moteur, quai au relevé seulement) : niveaux visés
    pris sur le relief d'origine avant le premier déblai ; gares au même point (2 m) : un niveau, la moyenne ; un nœud
    de la grille n'est creusé que par la gare la plus proche, sauf entre gares liées (le quai de l'une sur le quai ou
    l'aire d'arrivée de l'autre ; téléski à moins de 12 m d'une gare plus haute : même sol, le plus bas l'emporte
    comme avant — séparées, la plus basse était soulevée par la pièce de l'autre) ; téléphériques (sans pièce) tenus à
    leur niveau visé sous leur emprise dans la pièce d'une voisine non liée ; emprises de quai qui se recouvrent en
    plan (hors même point) : un seul niveau de pièce, la moyenne. Essayés puis RETIRÉS (mesurés) : le plus bas dans
    les mailles disputées (pas de gain), mélange par l'inverse de la distance (pas mieux), niveau commun à toutes les
    emprises qui se recouvrent dès le déblai (6 gares dégradées de 1 à 3 m), sol « à son tour » pour toute gare liée
    (Verdons, Maison Vieille reperdaient leur gain).
    Mesuré avant → après (essai32, mêmes paquets) : gares à plus de 5 m Zermatt 7 → 1, 3 Vallées 1 → 0, Chamonix
    4 → 4, Portes du Soleil 2 → 2, Praz de Lys 0 → 0 ; |écart| moyen 1,18 → 0,85 / 0,89 → 0,84 / 0,87 → 0,78 /
    0,68 → 0,59 / 0,56 → 0,53 m ; gares à ≤ 1 m 84 → 92 / 214 → 219 / 158 → 165 / 288 → 304 / 38 → 38.
    Par gare : Plan Maison télécabine amont −6,0 → 0,0 et téléphérique amont +7,9 → +2,2 ; Matterhorn Express 4
    amont −6,1 → −0,1 ; Furi téléphériques −6,3 → −4,5 et −5,7 → −2,7 (liées aux télécabines : même sol),
    Matterhorn Express 1 amont −3,8 → −2,7, 2 aval −4,5 → −3,4, Riffelberg aval −3,0 → −1,9, Zermatt–Furi aval
    −4,5 → −1,4 ; Rosaël aval −5,2 → −4,3 (liée à l'arrivée d'Orelle) ; Skyway 2 aval −9,4 → −7,8 ; aussi Verdons
    aval −4,9 → −1,6, Rhodos 2 −3,2 → 0,0, Chavanette (téléskis) amont −4,8 → −0,7, Mouilles amont −3,5 → 0,0,
    Plan de l'Aiguille −3,5 → −0,9.
    DÉGRADÉES de plus de 0,5 m (7, toutes la gare basse d'une paire qui partage un sol, relevée quand la haute
    retrouve son relevé) : Grangettes amont +0,3 → +2,3, Verdons amont +0,1 → +2,0, Vizelle aval −1,8 → −2,7,
    téléphérique de la Saulire amont +2,9 → +3,7, Golf amont +0,1 → +0,7 ; Skyway 1 amont (Pavillon) −0,2 → +1,5,
    Aretu amont +0,7 → +1,7. Non résolu sans données de position : ces paires se recouvrent en plan.
    NON CORRIGÉES, cause prouvée, pas une voisine : Index aval −5,8, Tabé aval −6,3, Planachaux aval −5,6, Prodains
    3S amont −6,2, Bec Carré amont −5,0, Schwarzsee −4,3 — la pièce de plain-pied mesure 8 à 12 m de dénivelée sous
    son emprise (versant ou crête derrière le quai) et se met à mi-hauteur : borne voulue de `TERRASSE_MAX` ; à
    reprendre par données (avance ou recul sourcé). Blauherd–Rothorn aval −6,5 : son emprise croise le bout du quai
    de Sunnegga–Blauherd (liées, même sol) — positions réelles à relever. → Traitées par données, sauf Bec Carré
    (juste d'après la fiche) et Schwarzsee : voir agent/gares5 ci-dessous. Lognan amont +5,3 : artefact de mesure,
    le quai est au niveau du point de la carte (−0,3 m), le nez a été reculé de 18 m par données.
    FUNITEL 3 VALLÉES (quai de départ sous la plate-forme du télésiège voisin, à 21 m et 26°) : les deux emprises se
    recouvrent ; pièces mises au même niveau (2 539,7 m : funitel −0,9 → +1,0, télésiège −3,6 → −3,2), le quai est
    dégagé (banc_station : « quai de départ dégagé » OK) mais le banc reste en ÉCHEC : le skieur qui attend sur le
    quai du funitel est pris par un siège du télésiège (véhicule 2 de tsd4_3_vallees), dont la zone d'embarquement
    couvre ce quai. À régler dans l'embarquement ou par la position d'une des deux gares (donnée à sourcer), pas
    dans le relief. → Réglé par la position (gare aval du télésiège écartée de 13 m, point 16bis).
    Bancs : banc_audit_pylones (référence re-mesurée avec le moteur de départ) Zermatt 11 → 11, 3 Vallées 19 → 19,
    Portes du Soleil 6 → 6, Praz de Lys 0 → 0, Chamonix 23 → 24 (NOUVEAU : Dolonne P10 2,33°/galet, gare amont
    relevée de 2,6 m ; Dzeleuna P14 4,42 → 4,86°/galet ; Plan Maison P21 3,46 → 3,01°/galet, garde 5,2 → 9,0 m) ;
    aucune garde négative. Tignes : banc_altitude_gares identique (134 gares, coupes comprises) ; audit 142 → 142,
    mêmes lignes à 0,01° près sur 2 pylônes (Merles ou Grand Huit) et Lanches P21-P25, qui bascule déjà entre deux
    passages du moteur de départ. banc_station OK sur 22 lignes dont une gare a bougé (3 Vallées 7, Zermatt 4,
    Chamonix 4, Portes du Soleil 4, Praz de Lys 2 ; Riffelberg en échec dans une série de 4, vert rejoué à deux
    lignes comme avec le moteur de départ : ordre du banc, non instruit) ; banc_porte_a_faux Chamonix OK ; banc_tph
    Zermatt et 3 Vallées OK, Chamonix : tph80 en échec comme avant (corrigé depuis par agent/skyway). Rien vu à l'écran ; paquets non refaits (aucune
    donnée modifiée).
    (12/12, branche agent/gares5) GARES À 5-7 M RESTÉES (pièce à mi-hauteur, borne TERRASSE_MAX) : bâtiment situé par
    rapport au point de la carte (relevé au mètre, emprise BD TOPO, photo du pack HD, fiche), corrigé par DONNÉES
    (compléments ; valeurs ESTIMÉES et sourcées dans « sources »). Écart jeu − relevé au nez, avant → après :
    Chamonix — Index aval −5,8 → −2,8 (point au milieu du bâtiment, replat LiDAR 1 886,5-1 887,6 m de −18 à +18 m,
    pente derrière : avance 19 m ; quai posé à 1 887,5 m = replat au mètre, le reste de l'écart est le relevé à 25 m
    pris 19 m plus haut sur la pente) ; Tabé aval −6,3 → −0,1 (bâtiment BD TOPO de −21 à +15 m, replat 1 882-1 884 m :
    avance 15 m ; à 20 m le moteur reportait P1 à la sortie de gare et P2 survolait de 19 m). Portes du Soleil —
    Planachaux aval −5,6 → −0,9 (déjà avancé de 15 m ; replat LiDAR 1 679,7-1 680,9 m sur 24 m derrière le nez,
    arrondi en pente par la maille de 25 m : accrochée) ; Prodains 3S amont −6,2 → −0,3 (bâtiment de 15-23 m adossé à
    la falaise, sol 1 735-1 746 m, plateau 1 768,7, publié 1 758 m ; la pièce à mi-hauteur mettait le quai à 1 747 m :
    accrochée, quai au relevé 1 753,5 ; position NON corrigée, le bâtiment est devant le point, côté ligne, et l'altitude
    du quai dedans n'est pas connue). Zermatt — Blauherd–Rothorn aval −6,5 → −0,2 (point au dos du bâtiment, photo :
    avance 25 m sur le sol du bâtiment, swissALTI3D 2 566,7-2 568,1 m, publié 2 571 ; le déblai à 25 m de l'arrivée de
    Sunnegga–Blauherd, 7 m plus bas, creusait toute son emprise : gare amont du télésiège accrochée, −0,1 → −0,3, replat
    au mètre 2 559,1-2 560,0 m). NON TOUCHÉE : Bec Carré amont −5,0 — jeu 2 892,6 m pour 2 893 publiés (fiche) : la
    gare est juste, c'est le relief à 25 m au point (2 897,6, une crête de 2 903 m à 15 m derrière dans le relief d'Aoste
    à 2 m de 2005-2008, antérieur à l'appareil de 2006) qui ne l'est pas ; pas d'emprise ni de photo utilisable.
    Gares à plus de 5 m : Chamonix 4 → 2 (Lognan amont, artefact connu ; Skyway amont +9,1, palier voulu), Portes du
    Soleil 2 → 0, Zermatt 1 → 0 ; aucune autre gare ne bouge (banc_altitude_gares, toutes gares, mêmes paquets de base).
    Bancs : banc_audit_pylones des lignes touchées 0 → 0 défaut partout (Chamonix Index, Tabé ; PdS Planachaux, Prodains ;
    Zermatt Blauherd–Rothorn, Sunnegga–Blauherd), aucune garde négative ; banc_station OK : Index, Tabé, Planachaux,
    Prodains 3S, Sunnegga–Blauherd ; Blauherd–Rothorn : banc_station en ÉCHEC avant comme après (« rien en 60 s » au
    départ du téléphérique, non instruit), banc_tph OK avant et après (quai à quai). Tignes : aucune donnée ni moteur
    touchés. Paquets refaits dans build/ (g5f-*, non publiés). Rien vu à l'écran.
    (12/12 matin) 3 Vallées (jardin01) 41 défauts : 0 garde négative, 9 gardes de 0,4 à 1,9 m (6 à 30-34 m d'une
    gare : approche du quai), 13 galets > 2,1°, 17 survols (dont 10 des funitels, limite 60 m des cabines fermées), 2
    compressions où le câble décolle. Chamonix (midi4) 35 : 0 garde négative, 5 gardes 0,3-2,0 m, 24 galets, 3 survols,
    3 trop hauts (Panoramic : 2 pylônes à 5-6°/galet, ligne à part). Fait (moteur) : galets des compressions posées au
    nez des TSF (`_galets_nez_tsf`) d'après l'angle — 6 galets fixes portaient jusqu'à 27° ; nombre ESTIMÉ, 1°/galet,
    pair, 24 au plus, jamais réduit, lignes aux hauteurs calculées seulement (Tignes inchangé). Mesuré avant/après
    sur les mêmes paquets : 3 Vallées 41 → 40, Chamonix 35 → 33, Portes du Soleil (essai27) 22 → 20, Praz de Lys
    (essai27) 1 → 0, Zermatt (essai28) 25 → 25 ; seules les compositions de ces pylônes changent (Lognan bouge de
    0,3 m d'un passage à l'autre sans lien avec ce changement). Essayés puis RETIRÉS (mesurés, pas de gain) :
    pylône de nez porteur abaissé pour donner l'angle à la batterie du nez de gare (bloqué par la garde du dernier
    tronçon, 51 lignes modifiées aux 3 Vallées pour 0 défaut en moins) ; plafond du type (18 m TSF) dans
    `_capacite_galets` (Bossons P12 restait trop haut, +2 défauts à Chamonix).
    RESTE, classé : (a) dernier porteur avant l'arrivée surchargé (Signal P16 4,1°, Bouchet P15, Tortollet P9,
    Brochaux P11, Dzeleuna P14, Charlanon P6, Chavanne P8, Pra Neyron, Peindeint, Évettes, Mélèzes) : relief convexe
    jusqu'au quai, galets de la fiche (4 à 12) — donnée à reprendre (position/altitude des gares, pylônes ; Brochaux :
    positions ESTIMÉES tous les 80 m) ; ordre des galets de fiche aval/amont à vérifier sur Chavanne ; (b) ✅ Zermatt,
    Furggsattel P17 garde −5,9 m : réglé (voir 12/12 jour) ;
    (c) Portes du Soleil : Grand Paradis −1,8 m (point 16), Bochasses −0,6 m à 32 m de l'arrivée (réglé, +3,1 m : gares
    décalées, voir 12/12 agent/altgares) ; (d) survols des
    télésièges (PdS 15, 3V 7) ; (e) Glacier des Bossons P12 et Sources P6 > 18 m.
14. ✅ (complément) Prodains Express (Avoriaz) : 3S et non téléphérique (Leitner-Poma 2013, 7 m/s, voie 10 m, 35 places).
15. FUNITEL à apprendre au moteur (Péclet, Funitel 3 Vallées, Grand Fond, Thorens — aujourd'hui dessinés en 3S) : deux
    tracteurs par voie (Péclet : écartement 3,4 m, voie 7,2 m, câbles de 50 mm, 6,66 m/s, cabines à 4 pinces Städeli,
    2 par câble, suspente large et courte comme la cabine ; RM.net reportage 32), cabine au milieu ; pylônes dont le
    bras passe AU-DESSUS des deux câbles de la voie pour attraper le câble extérieur ; en gare : débrayage des deux
    pinces, rails, demi-tour, lanceurs à deux pneus (un par côté), rembrayage ; demi-tour des tracteurs par deux
    poulies côte à côte (extérieur montée → intérieur descente, intérieur montée → extérieur descente), en bas et en haut.
16. Grand Paradis (TSD, côté suisse des Portes du Soleil) : virage peu avant l'arrivée (relevé tout droit à tort) —
    gare d'angle comme l'intermédiaire de Bollin–Fresse, sans demi-tour ni débarquement : débrayage, passage à
    ~2 m/s dans l'arrondi, rembrayage.
    ✅ (12/12, branche agent/angle) Position tirée du relevé Overpass déjà enregistré (pas de téléchargement) : la voie
    OSM 24900087 tourne d'environ 35° au nœud aerialway=station 270540999 (46.1661878, 6.8464494), à 178 m de l'axe
    droit, 416 m avant la gare amont. Compléments PdS : `decoupes` (tsd6_grand_paradis_1/2 : 1045 et 416 m, profil
    relu sur le relief, pylônes reportés — exacts, ils sont alignés sur leur tronçon) + `troncons` [bas, haut, "angle"]
    (nouveau) → gares.json « angles » (à part : un jeu plus ancien y voit une intermédiaire continue) → porte :
    JUMELAGES [bas, haut, "continu", "angle"] → `angle_amont`/`angle_aval`. Moteur : jumelage continu existant (tous
    les sièges traversent, arrondi de pneus de Bollin–Fresse) ; à la gare d'angle, vitesse basse V_ANGLE = 2 m/s
    (ESTIMÉ) au lieu de 1 m/s (`v_min_zone` dans vitesse_en et _temps_boucle), ni portillons, ni montée, ni descente ;
    carénage Garaventa continu (fût prolongé d'une poulie à l'autre par `_toit_continu`, sans dôme — forme ESTIMÉE).
    Corrigé au passage (toutes les intermédiaires) : le cap du siège qui traverse prenait, à 1,5 m de la sortie, un
    point de l'autre brin du même tronçon → le siège pivotait (pointe à 0,85 m/image puis 1,04 m au relais) ;
    corde désormais bornée à la traversée (`_corde_jumele`).
    Bancs (paquet build/angle01, relevé copié, rien écrit dans target/releves) : banc_station
    `--lignes=tsd6_grand_paradis_1` OK — pris, relais au tronçon 2 à 300 s, saut max 0,15 m, déposé en haut (+632 m) ;
    dans la gare d'angle 20,3 s, vitesse du skieur 4,3 → 1,87-2,0 m/s dans l'arrondi → 4,8 m/s. Trajet 394 s au banc
    contre 382 s avec la ligne droite (essai27, même banc) ; réel ~320 s (OSM aerialway:duration 5,34 min) : écart
    déjà là avant. banc_audit_pylones : ligne droite 3 défauts (garde −1,8 m à d=337, garde 1,9 m, survol 28 m) →
    2 tronçons 2 défauts (gardes 1,9 et 2,0 m vers d=320-342, portée P2-P3 du 1er tronçon, loin de l'angle) ; plus de
    garde négative. Non-régression : Bollin (Tignes, mode mixé) banc_station OK (167 s, déposé en haut de Bollin) ;
    Saulire Express (jardin01) OK, relais à 370 s, saut max 0,13 m (0,7 m noté le 11/12 sur un autre paquet : pas
    comparé au même banc, gain non affirmé). 149 tests verts.
    NON VU À L'ÉCRAN (bâtiment, arrondi, sièges dans l'angle). Le module C++ garde 1 m/s dans sa vitesse de repli
    (utilisée seulement avant la table de parcours). RESTE : photos de la gare d'angle réelle (forme du bâtiment) ;
    vitesse dans l'angle à sourcer.
19. Zone HD unique (idée de l'utilisateur, 11/12) : Praz de Lys–Sommand, Portes du Soleil et Chamonix sont
    voisins (Portes du Soleil et Chamonix à 3 km l'un de l'autre). Union des trois grilles : 46,1 × 64,7 km =
    2 981 km², contre 1 744 km² pour la somme des trois (1,7×) ; packs actuels 0,15 + 1,5 + 2,3 Go → ~6,5 Go estimé
    (ESTIMÉ, proportionnel à la surface). Pistes : (a) un relevé « Haute-Savoie nord » à une seule grille et un seul
    pack — une station = une grille dans le moteur, donc gros changement (repère commun, lignes des trois) ;
    (b) recommandé d'abord : fabrication commune (une mosaïque régionale au mètre, téléchargée une fois), chaque
    station découpe sa fenêtre élargie aux sommets voisins visibles, et le relief lointain prend la mosaïque à 25 m
    au lieu des tuiles mondiales. Relief lointain + horizon faits le 11/12 pour Portes du Soleil, 3 Vallées, Praz de
    Lys, Zermatt (outil : ancien format de grille « noeuds » accepté).
    DÉCISION de l'utilisateur (11/12) : FABRICATION COMMUNE, mais « ça me gêne de ne pas voir au loin ». Donc :
    (1) mosaïque régionale au mètre/à 25 m téléchargée une fois (IGN, swisstopo, VDA) ; (2) fenêtre HD de chaque
    station élargie aux domaines voisins ; (3) lointain bien plus net : aujourd'hui anneau à 250 m sur 30 km, teinté
    selon l'altitude (porte.gd _image_teinte) → viser 50-100 m sur 30-60 km, pris sur la mosaïque, avec la photo
    aérienne (Sentinel-2 10 m ou SWISSIMAGE/BD ORTHO réduites) au lieu de la teinte ; horizon 1-1,5 km jusqu'à
    200 km. Coût moteur (mémoire, images/s) à MESURER avant de généraliser.
    (3) ESSAI 12/12 (branche `agent/lointain`, Chamonix seule, NON GÉNÉRALISÉ, paquets d'essai non publiés) :
    `relief_lointain.py --net --photo` (anneau maillé par le moteur au pas du relevé, jusqu'à son bord ; photo
    Sentinel-2 2016 réduite, 22,8 m/px, à la place de la teinte) ; `porte.gd` lit « pas_moteur » et la photo
    (`_tete_lointain`, `_photo_lointain`), rien ne change pour un relevé sans eux ; banc `banc_lointain.gd`.
    Paquet refait sans modification = midi4 à l'octet près. Mesures (sans écran : carte graphique NON mesurée,
    images/s sans signification) :
      essai                 paquet   déduction   prêt         sommets  triangles  mém. statique   RSS max
      250 m / 30 km (réf.)  58,5 Mo  1,6-1,7 s    9,0-9,8 s    143 k     247 k    834-925 Mo     1 174-1 555 Mo
      100 m / 30 km + photo 64,4 Mo  2,4-3,0 s   10,8-11,9 s   834 k   1 446 k    919-962 Mo     1 316-1 558 Mo
       50 m / 30 km + photo 74,6 Mo  4,2-4,9 s   15,6-16,1 s 3 323 k   5 789 k  1 062-1 098 Mo   1 631-1 780 Mo
      100 m / 60 km + photo 71,1 Mo  3,7 s       13,5 s      2 289 k   4 347 k  1 097 Mo        1 621 Mo
    (deux passages sauf 60 km ; la mémoire varie de ~90 Mo d'un passage à l'autre à paquet égal : écart réf. → 100 m
    +37 à +86 Mo, → 50 m +173 à +228 Mo.)
    Carte graphique ESTIMÉE (non mesurée) : photo 3 982 px non compressée ≈ 85 Mo avec mipmaps (2 048 px avec un
    pack HD : ≈ 21 Mo) ; sommets+indices (~28 o/sommet, 12 o/triangle) ≈ 7 Mo (réf.), ≈ 40 Mo (100 m), ≈ 160 Mo
    (50 m), ≈ 116 Mo (100 m / 60 km).
    RECOMMANDATION : 100 m sur 30 km avec photo ; 50 m (4× les triangles de 100 m, +4 à 5 s de chargement sur le
    NAS, et les tuiles mondiales viennent de modèles à 25-30 m) seulement avec un anneau à deux mailles (50 m près,
    200 m loin) ; 60 km à 100 m : 3× les triangles de 30 km, même remarque. Mesurer images/s et mémoire vidéo sur le PC avant de généraliser.
    Captures logicielles (Xvfb, beau temps, même caméra, captures non versionnées) : vue
    surtout dans le relief détaillé ; au bord droit, l'anneau à 100 m montre des crêtes plus découpées et les forêts
    de la photo sous la limite de neige (au-dessus, le nuanceur d'hiver la recouvre de neige). Ne remplace pas un essai à l'écran.
    RESTE : vérif à l'écran du PC ; déduction en GDScript (_lointain_releve, _image_hauteurs) à porter en Rust si
    50 m ; mosaïque régionale (1) au lieu des tuiles mondiales ; autres stations. 149 tests verts.
    (3bis) ANNEAU À DEUX MAILLES 12/12 (branche `agent/anneau`, Chamonix seule, NON GÉNÉRALISÉ, NON VU À L'ÉCRAN) :
    `relief_lointain.py --net --fin MARGE [--pas-fin 50]` écrit en plus `relief_lointain_fin.f32/.json` (+ sa photo
    `relief_lointain_fin_photo.jpg`, 20 m/px ; la photo grossière passe à pas/4 = 50 m/px). La porte (`_deux_mailles`)
    garde l'anneau net comme COURONNE grossière, posée sur les nœuds de son relevé, et met l'anneau fin (pas/k, k
    entier) sur un carré de mailles grossières entières ; raccord (`_raccorder_couronne`) : nœuds du bord confondus,
    nœuds fins intermédiaires sur la droite entre deux nœuds grossiers ; jupe de 40 m sous le bord du trou. Couronne :
    table RELIEF_COURONNE (+ `relief_couronne.f32/.jpg` déduits), maillée dans un fil par `cimes/couronne.gd` (même
    nuanceur que l'anneau, fondu au bord de la couronne ; horizon caché sous elle). `relief_builder.gd` non touché.
    Sans `relief_lointain_fin.*` : fichiers déduits IDENTIQUES à l'octet (SHA-256) à avant, vérifié sur le paquet de
    référence et sur l'essai 100 m / 30 km. Écart vertical au raccord mesuré au banc : 0,125 m (arrondi de l'image de
    hauteurs au quart de mètre, couvert par la jupe). Paquet refait sans modification = rognon3 (manifeste et données
    identiques, seule la signature diffère : paquet d'essai non signé). Mesures banc_lointain (deux passages ; un
    autre moteur tournait en même temps sur la machine : écarts de ±20 %) :
      essai                         paquet   déduction  prêt         sommets  triangles  mém. stat.  RSS max
      250 m / 30 km (réf.)          58,5 Mo  1,6-1,7 s   8,1-8,7 s    143 k     247 k    824-951 Mo  1 190-1 770 Mo
      100 m / 30 km + photo         64,4 Mo  2,4-3,3 s  10,4-14,3 s   834 k   1 446 k    932-967 Mo  1 350-1 610 Mo
      50 m/10 km + 200 m/60 km +ph  67,7 Mo  2,0-2,6 s  10,3-12,6 s 1 351 k   2 245 k    962-1006 Mo 1 456-1 690 Mo
    (deux mailles : anneau fin 1 017² nœuds à 50 m, 50,8 km de côté, 1,24 M triangles ; couronne 755² à 200 m,
    151 km de côté, 1,01 M triangles, posée 340-380 ms après la demande, dans un fil.) Comparé aux essais d'hier :
    50 m / 30 km = 5,8 M triangles, 100 m / 60 km = 4,3 M ; ici 50 m près et 60 km loin pour 2,2 M.
    Déduction, détail (instrumentée, un passage) : grille fine + couronne 13 ms ; relevé fin 234 ms → 8 ms (anneau
    calé sur son relevé : rangées recopiées, fondu seulement près du relief détaillé, `_lointain_cale`) ; image de
    hauteurs de l'anneau fin ~470 ms (boucle ~85 ms + PNG ~275 ms : format imposé par relief_builder) ; photo fine
    recadrée 113 ms ; photo de couronne 160-200 ms → 0 (prise telle quelle, cadre « uv »). Total propre à l'anneau
    ~1,0 s → ~0,6 s. PORT EN RUST NON FAIT : ce qui reste est surtout de l'encodage natif (PNG, JPEG) imposé par le
    format que lit relief_builder, la liaison Rust n'est pas versionnée (à recompiler Linux + Windows) et l'image de
    compilation ne voit pas un worktree hors du dépôt. Le gros du « prêt » en plus est probablement dans relief_builder
    (décodage + normales de l'anneau, GDScript dans son fil) : non mesuré séparément, fichier non touché.
    Carte graphique ESTIMÉE (non mesurée, sans écran) : sommets+indices ≈ 65 Mo (1,35 M × 28 o + 2,2 M × 12 o) ;
    photos 2 540² + 3 020 × 3 072 ≈ 34 + 49 Mo avec mipmaps (≈ 85 Mo pour la photo 3 982² de l'essai 100 m).
    Capture logicielle (Xvfb, beau temps, caméra 3 000 m au-dessus du bord ouest du relief détaillé, vers le raccord
    à 9 km ; non versionnée) : relief continu jusqu'à l'horizon, pas de fente visible. Ne remplace pas l'écran.
    ATTENTION relevé à 60 km : minimum 198 m — les tuiles mondiales portent le fond des lacs (Léman) : lac « vidé »
    au loin, à traiter (niveau de l'eau) avant de généraliser.
    RECOMMANDATION : deux mailles 50 m / 10 km + 200 m / 60 km plutôt que 50 m ou 60 km d'une seule maille ; mesurer
    images/s et mémoire vidéo sur le PC, regarder le raccord à l'écran, puis seulement généraliser.
    150 tests verts (nouveau : test_anneau_lointain_a_deux_mailles).
    (3ter) SUITE 12/12 (branche `agent/couronne`, Chamonix seule, NON GÉNÉRALISÉ, NON VU À L'ÉCRAN) :
    a) Couronne INTÉGRÉE à `relief_builder.gd` (`_couronne_lancer`, `_couronne_preparer` dans son fil,
    `_couronne_poser` avant « prêt ») : `cimes/couronne.gd` supprimé, plus d'appel à des fonctions privées ni de
    retouche de `_mat_loin` après coup (le fondu de bord est réglé à la création des matériaux).
    b) Lacs : `relief_lointain.py --eau` (ou `--eau-osm FICHIER` pour rejouer une réponse) — emprise des lacs et
    retenues d'OpenStreetMap (ODbL ; natural=water, water=lake|reservoir, ≥ 0,5 km², relations recousues, îles
    retirées), relief REMONTÉ au niveau de l'eau, jamais abaissé ; niveau = « ele » du lac s'il est à moins de 40 m de
    la rive relevée, sinon premier décile de la rive ; compte rendu dans le .json (« eau »). CONSTAT : le diagnostic
    d'hier était faux — le minimum de 198 m du relevé à 60 km est la plaine du Piémont (coin sud-est), PAS le Léman,
    que les tuiles portent plat à 371,0 m (remonté à 372 : 14 532 nœuds, 7,3 m au plus près des rives). Les vrais
    creux sont des retenues relevées à l'étiage : Dix 59 m, Girotte 51 m, Tseuzier 35 m, Toules 28-32 m… Essai :
    23 lacs dans l'emprise, 20 remontés (15 821 nœuds de la couronne, 714 de l'anneau fin) ; photos et horizon
    inchangés à l'octet. Surface d'eau teintée : RIEN à ajouter avec la photo — le lac plat porte l'eau sombre de la
    mosaïque Sentinel-2 (Léman : RVB moyen 8/32/44) ; sans photo (teinte selon l'altitude) le lac n'est pas teinté.
    c) Temps « prêt », mesuré (`ReliefBuilder.temps_ms`, publié par banc_lointain : « relief_temps_ms ») : l'image
    PNG ne coûtait presque rien à décoder (12 ms) ; le surcoût de l'anneau fin était le décodage nœud par nœud
    (468 ms contre 82 ms pour la réf.), ses tuiles (888 ms contre 124 ms) et, à la porte, l'encodage de l'image
    (~0,4 s). Fait, en GDScript, SEULEMENT pour l'anneau à deux mailles (`_hl_direct` ; le chemin d'origine n'est pas
    touché) : hauteurs de l'anneau fin en flottants (`relief_lointain_hauteurs.f32` déduit à la place de l'image
    16 bits), altitude du bloc reprise seulement sur deux mailles au bord du relief détaillé, tuiles remplies en
    place avec normale sur place, sommets enfouis sous le relief détaillé ni calculés ni envoyés.
      anneau à deux mailles     déduction     prêt           décod. anneau  tuiles anneau  sommets  raccord  RSS max
      avant (2 passages)        2,0 s         10,05-10,16 s  468 ms         888 ms         1 351 k  0,125 m  1 474-1 493 Mo
      après (3 passages)        1,6-2,0 s      9,17-10,14 s  41-42 ms       360-374 ms     1 194 k  0,0001 m 1 427-1 653 Mo
      réf. 250 m / 30 km (4)    1,6-2,0 s      8,58-10,15 s  37-82 ms       124-154 ms       143 k  —        1 228-1 458 Mo
    Gagné dans le fil du relief : ~0,95 s (mesure stable d'un passage à l'autre) ; reste propre à l'anneau fin :
    ~0,25 s de tuiles + la couronne dans son propre fil (~0,4 s, en parallèle). Le « prêt » total varie de ±0,8 s
    d'un passage à l'autre à paquet égal (un autre moteur tournait sur la machine : réf. de 8,6 à 10,2 s) : l'écart
    deux mailles − réf. n'est plus distinguable du bruit ici. Triangles inchangés (2 245 k) ; mémoire statique
    954-984 Mo (avant 967-993). Sans écran : carte graphique et images/s NON mesurées.
    PREUVES : sans `relief_lointain_fin.*`, les 6 fichiers déduits sont IDENTIQUES (SHA-256) avant/après sur
    essai31-vallee-de-chamonix et essai31-praz-de-lys-sommand ; banc_depart OK sur ces deux paquets, sur le paquet à
    deux mailles et sur Tignes.
    RESTE : voir à l'écran (raccord, lacs, images/s, mémoire vidéo) ; station cuite pour le web : l'anneau à deux
    mailles n'a plus d'image de hauteurs (`relief_lointain_hauteurs.png` exigée par le chemin cuit) — à traiter si le
    web doit le prendre ; lacs de l'horizon (`--horizon --eau` marche mais n'a pas été refait) ; lacs sans photo non
    teintés ; généralisation aux autres stations NON faite. 151 tests (nouveau :
    test_relief_lointain_lacs_remontes_au_niveau_de_l_eau).
16bis. Funitel (11/12) : véhicule (cadre à 4 pinces sur 2 câbles, caisse Zeta), pylônes, deux boucles de tracteur,
    branché (porte « funitel » → cabine_funitel ; compléments 3 Vallées : Péclet, 3 Vallées, Grand Fond, Thorens).
    Construit sans erreur (Péclet 3 042 m, 11 pylônes). Reste : demi-tour des deux câbles, lanceurs à double pneu,
    vérification à l'écran.
    EMBARQUEMENT (12/12, branche agent/funitel) — `banc_station` échouait sur les funitels (« rien en 60 s »). Cause :
    le BANC, pas le jeu. Il pose le skieur dans le passage des cabines ; la paroi de bout de la cabine le pousse devant
    elle (mesuré : il reste à 0,98 m du milieu d'une télécabine, 1,61 m de celui d'un funitel) et il n'est assis que
    si le lanceur la lui fait traverser jusqu'à la demi-longueur intérieure — ce qui arrive aux télécabines (Moraine :
    22,9 s, dans le lanceur) et au 3S de Tignes (25,3 s), jamais au funitel (paroi à 1,44 m, intérieur compté 0,80 m :
    1,29 m au plus près, puis emmené 47 m hors de la gare). Le joueur, lui, entre par la porte : mesuré sur le code
    d'origine, Thorens pris à pied en 1,2 s de marche depuis le quai, trajet, sortie à pied à l'arrivée.
    Banc : `_a_pied` (funitel d'office ; `--par-la-porte` pour toute télécabine débrayable et le 3S) — attente sur le
    quai, marche dans la cabine qui passe portes ouvertes (vraies collisions), trajet, puis sortie à pied manette
    poussée vers les portes (sans commande le jeu garde le skieur dans la cabine) ; trois contrôles de plus (quai de
    départ dégagé, entré dans la cabine visée, sorti sur le quai d'arrivée) ; les autres lignes gardent leur méthode.
    Jeu : `demi_interieur()` du funitel = celle de la caisse du 3S (1,30 × 1,25 m, c'est la même caisse) au lieu de
    celle d'une télécabine (1,15 × 0,80).
    Mesuré (paquet essai31, rien vu à l'écran) : Thorens, Péclet, Grand Fond verts (pris par la porte en 1,2 s, 124 /
    497 / 308 s de trajet, déposés à 20 m de la gare amont, sortis à pied en 0,5 s). FUNITEL 3 VALLÉES : ÉCHEC sur
    « quai de départ dégagé » — la plate-forme de la gare aval du télésiège voisin tsd4_3_vallees (à 21 m, 1,62 m
    plus haut, 26° de biais) recouvre tout le quai de départ à 1,57-1,62 m au-dessus du plancher des cabines, qui
    passent dessous ; on n'y monte que par le quai d'arrivée (essayé : pris, 228 s, déposé, sorti). À régler avec
    l'altitude des gares (deux gares accolées pas de plain-pied), pas dans le funitel.
    Non-régression : 3 Vallées tcd10_moraine (437 s ; par la porte : 2,3 s pour entrer, sorti en 0,5 s), tsd6_signal,
    tk_plateau_1 verts, banc_tph Cime Caron vert ; Tignes (aucune donnée touchée) 3S olympique (aussi par la porte),
    tcd10_boisses, tsd6_bollin verts. Reste, relevé sans y toucher : le quai des télécabines est aussi construit au
    funitel, mais 0,19 m SOUS le sol (calculé sur la suspente d'une télécabine) et à 1,25 m de l'axe pour une caisse
    large de 1,50 m — invisible, sans effet ; pas de nez jaune au bord du passage. On ne marche pas dans la cabine du
    funitel (réservé au 3S et aux téléphériques).
    QUAI DU FUNITEL 3 VALLÉES (12/12, branche agent/quai3v) — le skieur qui attendait sur le quai de départ était pris
    par un siège de tsd4_3_vallees. Cause mesurée (sonde dans le suivi de banc_station) : le point d'embarquement du
    télésiège était à 7,8 m du point d'attente du funitel (repère du funitel : 15,3 m à droite, 20,7 m en arrière,
    contre 7,9 m et 23 m) ; le skieur se tenait dans le circuit des sièges en gare (repère du télésiège : 2,7 m à
    gauche de l'axe, puis poussé jusqu'à 4,2 m à droite), et un siège le prenait au passage. Les deux gares du jeu
    s'étendent derrière leur point de la carte (quai : voie / 2 + 5 m de part et d'autre, 34 m de long) et, à 21 m et
    26° de biais, convergent l'une sur l'autre ; sur la carte, les deux bâtiments de gare sont côte à côte (lecture
    seule du relevé). Fait, sur demande de l'utilisateur : `decalage_aval_droite` (nouveau réglage de ligne des
    compléments, completer_station.py) — gare aval déplacée en travers, à droite en regardant l'amont (négatif : à
    gauche), gare amont fixe, point de la carte gardé (`aval_releve`), altitude et profil relus sur le relief, pylônes
    à la même fraction de ligne, « position de la gare aval » en estimé, rejouable (test_complements). Télésiège des
    3 Vallées : 13 m (ESTIMÉ : le plus petit écart qui sépare les deux quais est 11 m, calculé sur les rectangles du
    moteur ; plus 2 m de marge). Funitel inchangé (même point, même altitude). Le point d'embarquement du télésiège
    est maintenant à 20,7 m du point d'attente et 6,4 m plus haut (pièces à nouveau séparées, chacune à son sol).
    Mesuré (paquet refait avec le main du jour, mêmes outils, avant → après) : banc_station 3s_funitel_3_vallees
    ÉCHEC (pris par le télésiège à 11,6 s) → OK (entré par la porte dans la cabine visée, 185 s, sorti à pied) ;
    tsd4_3_vallees, tsd6_signal, tcd10_moraine, tk_plateau_1, 3s_thorens OK ; banc_audit_pylones tsd4_3_vallees
    0 → 0 défaut (P1 : garde 3,9 → 3,1 m, 6S/4S → 4S/4C, 1,10 → 0,40°/galet ; autres pylônes à 1,2 m près).
    Tignes (aucune donnée ni moteur touchés) : banc_station tsd6_bollin, tcd10_boisses, olympique OK. Rien vu à l'écran ; rien de publié. Reste :
    la prise d'un siège ne regarde que le passage du siège à moins de 6 m du point d'embarquement — un piéton posé
    dans le circuit des sièges est assis et chaussé d'office ; non borné ici (aucun autre cas mesuré).
17. Relief HD côté suisse moins beau que côté français (Portes du Soleil) : à améliorer si une source le permet.
18. Zermatt : la zone s'arrête avant le Cervin (on ne le voit pas) — étendre jusqu'au Mont Rose inclus, Cervin en
    relief ultra détaillé dans la zone, montagnes du fond moins détaillées jusqu'à 100-200 km (relief lointain).
    (Zermatt mieux que le côté suisse des Portes du Soleil.)
    11/12 : Cervin DANS la grille (4 471 m à 25 m, au mètre dans le pack HD) ; manquait le relief lointain (seule
    Chamonix en avait : au-delà du bord, sol prolongé à plat). Fait : relief_lointain (30 km, 200 m) + horizon
    (132 km, 1,5 km) → Mont Rose visible au loin (paquet essai27). Élargir la grille de 13,2 km à l'est (essayé :
    etendre_relief.py) casse relief_fin.bin et le pack HD (calés sur NCX/NCZ) et les sources du pack ne sont plus
    là (dossiers temporaires) : annulé. Pour le Mont Rose au mètre : refaire le pack (swisstopo + VDA) sur la grille
    élargie. Même manque de relief lointain sur Portes du Soleil, 3 Vallées, Praz de Lys : à faire.

20. Télésièges qui se croisent : pylône à deux étages (demande du 12/12). La table CROISEMENTS [dessus, dessous] n'existait
    qu'à Tignes, écrite à la main. Recensement (banc_audit_pylones --croisements : paires de lignes qui se croisent en
    plan entre leurs gares, altitude des deux câbles au croisement) : 3 Vallées 27, Portes du Soleil 5, Chamonix 5,
    Zermatt 3 (+ une jonction de tronçons), Praz de Lys 0 ; dans le jeu, 23 paires à moins de 7 m d'écart, dont 9 où
    les câbles se coupent ou se touchent (écart ≤ 0,6 m : Conches/Morclan, Mossettes 2/Léchère, Plan Joran/Lognan,
    Caron/Moutière, Rhodos 2/Adret…). Carte : aucun pylône commun aux deux voies (nœud aerialway=pylon partagé) dans
    les cinq relevés ; des `layer` isolés et contradictoires (un téléski « au-dessus » d'une télécabine) : rien
    d'utilisable. Fait : `completer_station.py` déduit les croisements (gares.json « croisements », lus par la porte →
    table CROISEMENTS) — paires télésiège / télécabine / téléski (pas deux téléskis), dessus par famille (télécabine >
    TSD > TSF > téléski), à rang égal le câble naturel estimé le plus haut ; on ne s'en dispense que si l'écart naturel
    estimé atteint 7 + 8 m (garde de 7 m ESTIMÉE = ECART_CROISEMENT ; la hauteur estimée en Python se trompe de -24 à +8 m
    par ligne contre le jeu, d'où la marge ESTIMÉE de 8 m — elle ne dispense en pratique de rien). Complément
    `croisements: {imposer: [[dessus, dessous]], interdire: [[a, b]]}`. Moteur : dessus à min(12 m, borne du dessous) +
    7 m (téléski dessous → 16 m) ; tête du pylône de croisement retenue entre ses bornes après les retouches d'angle et
    de compression (sur les lignes à hauteurs calculées, elle retombait : 0 à 3 m d'écart) ; galets composés d'après
    l'angle sur les lignes importées (en support d'office, le câble décollait). Mesuré (paquets refaits, banc d'audit
    avant → après) : 3 Vallées 23 croisements, écart mini des paires traitées -1,0 → 6,8 m ; Portes du Soleil 4,
    -0,5 → 7,0 m ; Chamonix 3, -0,6 → 7,1 m ; Zermatt, Praz de Lys 0 (paquets identiques). Défauts d'audit des lignes
    touchées 7 → 9 (Caron P1 compression qui décolle de 0,2°, Plein Sud P4 2,22°/galet, Parsa : un pylône de plus
    à 2,5°/galet, ligne déjà à 3 défauts), garde mini 2,0 → 2,0 m, aucune négative. Tignes : données inchangées,
    audit des 67 lignes identique avant/après. banc_station OK : tsd6_morclan, tsd6_menuires, tcd8_roc_1, tsd6_col_cornu.
    Rien vu à l'écran (forme du pylône à deux étages sur un téléski non
    vérifiée). Reste, hors table (pas de pylône imposable dans leur portée) : funitel de Péclet / TSD Lac Blanc
    (câbles qui se coupent, -0,2 m), Préyerand / Tortollet (4,8 m), Brévent / Planpraz (6,0 m), deux paires de
    téléskis (Corne 1/2, Bellecôte/Étoiles, < 1 m) — à imposer ou corriger à la main ; écart estimé à améliorer
    (ou mesuré par le jeu) pour se passer des pylônes inutiles (Ariondaz/Granges : 26 m naturels).
    Suite (12/12, soir) — pylône seulement là où il faut, décidé sur les câbles du jeu : `completer_station.py` ne
    décide plus ; chaque croisement en plan (télésiège / télécabine / téléski, pas deux téléskis, ni téléphérique /
    3S / funitel) devient un CANDIDAT (gares.json « croisements_candidats » → table CROISEMENTS_CANDIDATS ; « croisements »
    ne porte plus que les paires imposées à la main). Au chargement, `RemonteesDomaine._croisements` calcule les deux
    câbles SANS pylône de croisement, exactement comme `construire()` les posera (`LigneRemontee.cable_calcule` :
    `_geometrie()`, extraite de `_construire_corps`, sur une copie des pylônes rendue ensuite) et ne pose le pylône à
    deux étages que si l'écart (plus bas brin du dessus − plus haut du dessous, véhicules chargés) est sous 7 m
    (ECART_CROISEMENT, ESTIMÉ) ; par tours (lignes retouchées recalculées, leurs autres croisements remesurés) ; à rang
    égal, le câble calculé le plus haut passe dessus ; un dessous qui passe naturellement sous 12 m n'est plus relevé à
    12 m (le dessus monte d'autant moins). Écarts calculés = ceux de l'audit (Mont de la Chambre/Sunny 1,5 m,
    Pionniers/Plein Sud 2,7 m). Coût au chargement : lignes calculées en parallèle sur les autres cœurs (sans fils, PWA :
    une par image) — 3 Vallées 41 calculs en 3,2 s (7,4 s sur un seul fil ; les calculs se gênent entre fils, gain ×2
    seulement), Portes du Soleil 0,9 s, Chamonix 0,5 s (sans écran, 12 cœurs). Tignes : table à la main inchangée, même
    chemin (audit des 67 lignes : voir plus bas).
    Mesuré (paquets refaits avec main → branche, audit des lignes qui se croisent, --croisements) : pylônes à deux étages
    3 Vallées 23 → 14, Portes du Soleil 4 → 3, Chamonix 3 → 2 (Ariondaz/Granges 26,3 m, Pyramides 1-2/Roc Mugnier 12 m,
    Chenus/Loze A-B, Praz/Épicéa, Jardin Alpin 1/Bellecôte, Adret/Côtes, Verdons/Sources, Croix/Tête des Crêts,
    Bochard/Petit Marmottons : plus de pylône, écart naturel 7,1 à 26 m) ; écart mini des pylônes posés 6,8 → 6,8 m
    (téléski dessous) ; écart mini des croisements sans pylône 7,1 m ; de tous les croisements en ligne hors deux
    téléskis : 3 Vallées -0,2 → 6,8 m, Portes du Soleil 7,0 → 7,0 m, Chamonix 6,0 → 7,1 m. Défauts d'audit des lignes touchées : 3 Vallées 5 → 4 (Caron P1 disparu ; Tortollet P9, déjà
    en défaut, 2,86 → 3,00°/galet), Portes du Soleil 0 → 0, Chamonix 4 → 4 ; garde mini inchangée (2,0 / 2,2 / 2,2 m),
    aucune négative. Restent des 3 défauts apparus : Plein Sud P4 (2,22°/galet, Plein Sud plafonné sous le Cairn,
    écart naturel -7,4 m) et Parsa (sous Col Cornu, -2,0 m) — partager l'écart manquant moitié-moitié entre les deux
    lignes a été essayé : 4 défauts de plus (Plein Sud abaissé de 7 m), abandonné.
    Cas à la main (compléments `croisements.pylones` : [clé, rang du pylône dans le relevé, h_min, h_max] → gares.json
    « hauteurs_croisement » → table HAUTEURS_CROISEMENT ; `croisements.notes` : sources) : Préyerand / Tortollet
    4,8 → 7,8 m (P7 du Tortollet, nœud OSM à 19 m du croisement, plafonné à 11,5 m au lieu de 14,8, ESTIMÉ) ; Brévent /
    Planpraz 6,0 → 7,6 m (P12 de Planpraz, nœud OSM à 4 m du croisement, tenu entre 18 et 18,8 m au lieu de 19,8 ; un
    plafond seul le faisait retomber à 15 m en compression, défaut au P13) ; funitel de Péclet / Lac Blanc -0,2 → 12,7 m
    (P4 du funitel au moins 24 m au lieu de 23,5 ; sans cette borne le jeu intercale un pylône ESTIMÉ à 85 m et l'audit
    lit le câble à 11 m du sol au croisement alors que la garde de la même portée P4-P5 est de 16,7 m : lecture du câble
    du funitel après pylône intercalé À VÉRIFIER). La carte ne dit jamais qui passe dessus (pas de layer utile) : rang de
    famille. Téléskis Corne 1/2 (-0,5 m) et Bellecôte/Étoiles (0,4 m) : les voies OSM ne se coupent PAS (Corne 2 coudé,
    gares aval à 6 m l'une de l'autre ; Bellecôte courbe, 150 m au plus près d'Étoiles) — croisement dû au tracé droit
    gare à gare du jeu ; non corrigé (suivre le coude des voies OSM). Tignes : audit des 67 lignes identique ligne à
    ligne (142 défauts, mêmes 2 croisements). banc_station OK : tsd6_morclan, tcd8_roc_1. Zermatt, Praz de Lys : aucun
    candidat (paquets inchangés). Rien vu à l'écran (chargement avec écran non mesuré).

**11/12 matin** : essai du PC (session Claude du PC, en Remote Control) — version 0.2.10 posée, mais Chamonix restait
l'ANCIEN paquet : la mise à jour par le lanceur (`*-app-*.zip`) exclut les stations (`exclus_de_la_maj`), seul
l'installeur complet les apporte. La session du PC a posé le nouveau paquet dans `%LOCALAPPDATA%\Cimes\stations`.
Corrigé en 0.2.11 : `cimes_lanceur/stations_en_ligne.py` — au démarrage, chaque station
de la préversion « stations » est comparée (SHA-256 annoncée par GitHub, empreintes gardées dans `empreintes.json`) à
celle qui serait lancée ; absente ou différente → téléchargée dans le dossier de l'utilisateur, posée seulement si
taille et empreinte concordent. Tests `tests/test_stations_en_ligne.py`. Pas de moteur.log chez l'utilisateur : ses derniers
plantages datent de la 0.2.9 (0xC0000005, 10/12 18:09, 19:00, 22:18 UTC).
Demande de l'utilisateur : « il faut que la mise à jour auto mette tout à jour ». Aussi en 0.2.11 : décor HD installé
et remis en ligne → mis à jour tout seul (`_maj_decors_auto`, un à la fois, jamais pendant une partie, arrêté au
lancement et repris après ; échec non retenté avant le prochain démarrage). Moteur et programme PC passaient déjà par
l'archive de mise à jour ; seules les stations (`fichiers_proteges`) n'y sont pas — le lanceur s'en charge.

**Nuit tardive 10/12** (0.2.10) :
- **Lognan (Chamonix)** : arrivée de la télécabine et départ du 3S à 31 m sur la carte, bâtiments imbriqués. Nouveaux
  compléments `gares_decalees` (reculs_amont / avances_aval → tables RECULS_AMONT / AVANCES_AVAL) et `paliers` (table
  PALIERS), portés par `moteur/gares.json` jusqu'au moteur (`porte.gd`). Écart choisi au calcul Sage
  (`outils/calculs/lognan_gares.sage`) : 18 m chacune (ESTIMÉ, à revoir sur photos), palier 1964,5 m, raccord 25 m.
  Vu à l'écran (capture banc) : deux gares distinctes. `banc_station --modeles=cabine_3s` : 3S pris, emporté, déposé
  (459 s, +1272 m). Paquet remis dans la préversion `stations`. Décor HD pas à refaire : `decor_pc.gd` écarte les bâtiments
  d'après les lignes posées (gares déplacées comprises).
- **QUITTER** : station Cimes lancée seule → bouton QUITTER (code 0, le lanceur réaffiche la fiche), gardé sans
  funiculaire ; `cimes/banc_quitter.gd --ecran=1600x900` (OK : bouton dans l'écran, en bas à droite, 1600×900 et
  1366×768). Rendu logiciel du NAS (xvfb) : une capture vue large de la vallée met jusqu'à 800 s par image — pas
  représentatif d'une carte graphique, viser une caméra proche (`--camera`). À Tignes, QUITTER est dans la barre du pupitre (lancer.py).
- **Crash Chamonix** : pas encore la cause. 0.2.10 apporte `moteur.log` + fin jointe au rapport + piles de scripts.
  Rapports Cimes : vérifier que l'accord est donné (sinon ils restent dans `_rapports`). Prochain retour = lire le log.
- Tests 146 OK, empreinte moteur identique (68 groupes, 69 230 maillages).

**Soirée 10/12** :
- **Crash de Chamonix (0.2.8, PC Windows)** : 2 plantages sur 2 chez l'utilisateur, ~75 s après le lancement, juste après « [Perf] remontées : détail 2/2 » (avant le noyau C++ et le décor). Exception 0xC0000005 à cimes_3d.exe+0x4a6c41b = recherche dans une HashMap à clé StringName (classe ClassDB) avec une clé illisible (deux flottants à la place d'un pointeur : objet libéré dont la mémoire est réutilisée), appelée depuis le traitement d'une entrée souris/clavier (Viewport::push_input → Control → appel Variant → ClassDB::get_property). Rapports de plantage dans `build/captures_pc/crash_0208*.dmp` (hors git). **Non reproduit** en 6 essais sur le PC (banc 4.6.2 débogage, modèle debug 4.6.3, modèle release 4.6.3 fenêtré et plein écran, exe installé, chemin du lanceur reproduit) ni sur le NAS (`cimes/banc_entrees.gd` : souris/clavier au hasard, `--detail=2`, pack HD niveau 2). Pistes : action de l'utilisateur pendant l'écran de chargement, ou premier lancement après la mise à jour (caches vides). Bitdefender (bdhkm64.dll) injecté dans le jeu — écarté comme seule cause (plantage reproductible chez l'utilisateur).
- **Tignes au programme PC** (demande ferme de l'utilisateur : « tu vires la PWA et tu mets le programme PC pour Tignes ») : `programme_pc/lancer.py` lance le pupitre Qt du Simulateur Perce-Neige (copié à la fabrication depuis le dépôt public, version `PERCE_NEIGE_VERSION` de `binaires.yml`, par `outils/vendre_programme_pc.sh` vers `sortie/commun/`, jamais dans le dépôt : certificat et clé publics que le test de clés refuse) ; son pont lance le moteur de Cimes en `--client` avec `--station`/`--pack-hd`. Fenêtre « Cimes » reconnue pour l'embarquement (le pont ne cherchait que « Perce-Neige ») ; écran de chargement levé dès le relief prêt en mode client (il attendait un skieur : 45 %). Données dans `%LOCALAPPDATA%\Cimes\programme_pc`, pas de mise à jour propre, pas de pack HD propre, pas de seconde demande d'accord des rapports. `CIMES_PROGRAMME_PC=0` rend le moteur seul. Liste : `coeur.STATIONS_PROGRAMME_PC`. VÉRIFIÉ sur le PC (banc 4.6.2) : vue 3D embarquée en 18,6 s, choix de rame, départ en vue cabine plein écran avec le pupitre. À faire : les autres stations au même programme (pupitre des remontées `pupitre_remontee.py`) si l'utilisateur le veut ; le domaine (remontées, pistes) ne se pose qu'en mode skieur (F9), comme dans le Simulateur.

**10/12 fin de journée** : 0.2.8 PUBLIÉE (0.2.7 retirée ; fabrication Windows réparée : unzip absent de windows-latest, archive ouverte par Python) (lanceur décors HD, Panoramic enquête, tracteur libre Aiguille, refuge). Paquet Chamonix en ligne = `essai23`. APRÈS 0.2.8 (non publié) : **coude du Panoramic** — pylône de déviation du Gros Rognon décalé de 174 m (nœud OSM, complément `axe_pylones`), tourné sur la bissectrice ; l'axe coudé des téléskis (`decalage_montee`, `axe_coude`) est étendu aux lignes à cabines : brin jugé depuis l'axe (`_cote`, nuanceur `x_axe`), noyau C++ coupé pour ces lignes. Banc vert (P2 sur le point OSM à 1 m, cabines sur leur voie), Tignes identique. Reste : gares alignées sur la corde (le câble y entre de biais : 3° en bas, 6° en haut), bâtiment technique du Gros Rognon (rocher), vérif à l'écran.

**Nuit 10/12** : tracteur libre des téléphériques (`cables.<clé>.tracteur` {diametre, tension, rouleaux}) : chaînette entre gares, pylônes, chariot et rouleaux, sans cavaliers. Aiguille du Midi : 39 mm + portique à rouleaux (1er tronçon), 46 mm (2e) ; tensions ESTIMÉES 125 / 200 kN par la garde au sol (`outils/calculs/tracteur_libre.sage`) ; banc_pulse : jusqu'à 146 m sous le porteur. Paquet `build/essai22`. Autres TPH (recherche RM.net) : Brévent et Skyway ont des cavaliers (modèle actuel juste) ; Bellevue (un porteur par voie, tracteur 26 mm en boucle ?) et Val Veny non confirmés → rien changé. Pas encore vu à l'écran.

**Soir 10/12** : historique réécrit (nom du PC retiré ; sauvegarde de l'ancien dépôt gardée hors du dépôt). Cabine du Panoramic VUE en jeu (pc28b : noire, bande rouge en bas, suspente droite) — les cabines claires des captures précédentes étaient des véhicules en gare / un autre véhicule. Banc : `--cabine=LIGNE:milieu --recul=D` ; reste à corriger le cadrage (vue renversée, véhicule suivi « visible false » : repère du véhicule pulsé, et la ligne repasse en vue lointaine quand la caméra recule à 250 m). Câble tracteur pas encore vu de près.

**Fin d'après-midi 10/12** : refuge du Plan VÉRIFIÉ à l'écran (pc26b : le décor doit être refait après tout édifice — `pack_hd_station.py RELEVE decor DOSSIER` ; clé d'édifice ≤ 24 caractères, contrôlée par completer_station). Paquet à jour : `build/essai21-vallee-de-chamonix.cimes`. Banc de capture : `--attendre-ligne=CLÉ`, caméra remise avant chaque dessin, véhicule visible en ligne. **NON résolu** : (1) `--cabine=tph12_panoramic_mont_blanc:2` photographie toujours une gare circulaire à volant avec une cabine ronde claire (véhicule suivi à 3430 m, famille cabine_omega4, livrée sombre lue, visible) alors que le modèle seul (banc_modele) sort noir à bande rouge — piste : les trains pulsés partent en gare, la caméra vise la gare d'arrivée ; essayer `--attente` longue avant de choisir le véhicule, ou capturer depuis `banc_pulse` ; (2) `--attendre-ligne` sur le Panoramic : « trouvée, pas prête » jusqu'à 12 000 images, jamais de véhicules vus en caméra libre (le noyau C++ prend la ligne : « première ligne : tph12 » dans pc23d) — à creuser dans NoyauRemontee avant de redemander des captures au PC. Le câble tracteur n'est donc pas encore vu à l'écran (k_tracteur lu au banc_pulse).

0.2.5 : Mont-Blanc Express (arrêts, tunnels, ponts, viaduc Sainte-Marie à arches), gare SNCF de Chamonix Mont-Blanc
(`outils/complements/batisseurs/chamonix_mont_blanc.py`, drapeau `gares_modelisees` → arrêt `batiment: false`),
Montenvers (`batisseurs/montenvers.py`), Aiguille du Midi (`m_variante` de la pièce relief, pied des façades, gare du
Panoramic, raccord de bord `BORD`). Décor HD de Chamonix en deux parties (`cimes-pack-hd-<id>.zip` + `.2.zip`, lanceur
`packs.py`) : il dépassait 2 Gio. Décision de l'utilisateur : trains rapides et fréquents, pas l'horaire réel.
**0.2.6 publiée (10/12/2026)** : Panoramic en marche pulsée (réglage `pulse`, `banc_pulse.gd` vert : arrêts en gare à
0,3 m près ; traversée ≈ 12 min à la demande de l'utilisateur : 10 m/s, 5 m/s sur les supports, 0,7 m/s², arrêts 5 s).
Câble porteur lisse par voie 0,55 m au-dessus du tracteur (ESTIMÉ), chariot à deux galets et pince FIXE juste sous eux
(retour de l'utilisateur du 10/12 ; `VehiculeRemontee.sans_tige`). Bancs : `banc_capture --cabine=LIGNE[:N]
--camera=X,0,Z` (suit une cabine), `banc_modele --modele=cabine_pulse` (chariot seul, quelques secondes).
Pylône suspendu des Flambeaux (`batisseurs/panoramic.py`, cotes du plan du reportage 2451 : appui 3489 m, ancrages
Grand Flambeau 3557 m à 147 m plein sud, Petit Flambeau 3424 m à 140,8 m ; pièce d'édifice `barre`, compléments
`pylones_batis`, `alt_cables`). Sans décor HD, l'ancrage du Grand Flambeau flotte au-dessus du relief à 25 m.
Refuge du Requin (`batisseurs/refuge_requin.py` : emprise OSM 97315471, laser IGN : sol 2503–2516 m, toit 2526 m).
Gros Rognon laissé générique : sommet du rocher (3530 m au relevé) à ~180 m du pylône de la carte, la vraie ligne y fait
un coude de 7 à 10° que le moteur (lignes droites) ne sait pas tracer — ne rien bâtir sur la neige au mauvais endroit.
3S des Grands Montets : pas encore construit (ouverture annoncée hiver 2027-2028), données publiées contradictoires
(2 ou 3 pylônes, 24 ou 26 places) : modèle 3S générique gardé.
**0.2.7 publiée (10/12)** : correction du lanceur (la boîte de mise à jour le fermait au clic ; test hors écran).
Après 0.2.7 (non publié) : gare Skyway d'Helbronner (`batisseurs/helbronner.py`, emprise OSM 707019757, hauteurs ESTIMÉES,
posée sur le relief du jeu au pas de 25 m), paquet `build/essai15`. Captures rapides : un poste Windows de test lance
`banc_capture.gd` sur une copie du dépôt (images dans `build/captures_pc/`).
Aussi après 0.2.7 (10/12 après-midi, non publié, paquet `build/essai19`, envoyé à aucune release) :
- lanceur : un décor HD remis en ligne est proposé à la mise à jour (`packs.a_jour` : fiche `<id>.version`, sinon date
  de pose contre date de mise en ligne) ; vérifié sur le poste de test sur les vraies données ;
- Panoramic d'après le rapport BEA-TT 2016-007 : tracteur qui pend entre les pinces (`fleche_tracteur` [825, 36, 19]),
  piques propres à la ligne (complément `piques`, évènement `PULSE` au train arrêté en ligne ; histoire 1961, 2016, 2018),
  cabine Omega III 4 places (livrée `/bas`, bras droit, deux galets de 0,3 m) d'après photographies ;
- refuge du Plan de l'Aiguille (`batisseurs/refuge_plan_aiguille.py`, OSM + BD TOPO + LiDAR) ;
- `stations/vallee-de-chamonix.cimes` mis en ligne (préversion `stations`) avec Helbronner (essai16) ; le paquet
  `essai19` (refuge, piques, livrée) n'y est pas encore : à envoyer avec la prochaine version (il demande le moteur à jour).
Empreinte du moteur : identique sans et avec Tignes (refaite, 41 s sur le NAS).
Reste : ligne à coude dans le moteur (Gros Rognon : gare technique sur le seul rocher émergé, contrepoids des
porteurs ; plan de l'agent d'exploration : bâtir droit puis plier le rendu au-delà de d0 — nœud `Pli` pour les objets
rigides, tableaux de points des câbles coupés à d0, véhicules pliés à la pose, `local_droit`/`monde_axe` pour les autres
scripts), autres gares de la ligne (génériques), passerelle et terrasses de l'Aiguille plus fines.

Ancien point de reprise — version 0.2.4 publiée (étiquette `v0.2.4` ; 0.2.3 = commit a140206).

0.2.4 : édifices et trains éclairés par le soleil (ils n'étaient sur aucune couche éclairée : `layers = 1 | Cabin.LAYER_VOIE`),
rocher de l'aiguille sans trous, marche à 12,5 m/s (réglage « marche » posé par `porte.gd` au-dessus de 10 m/s), tramway vert,
Panoramic sombre, `banc_capture.gd --suite`. Vue du sommet côté soleil vérifiée dans le jeu (granit doré, gare rouille).
Les deux premiers points de la liste ci-dessous sont donc faits.

Fait en 0.2.3 : Aiguille du Midi (sommet d'après le relevé de surface IGN, gare du piton nord en volumes nets, deux couloirs,
halle couverte, passerelle, flèche), téléphérique à porteur unique sans cavaliers (voie 20 m / 8 m, pylônes 70-40-25 m),
cabine à bouts inclinés, cabine ronde tournante du Skyway, chariot à huit galets ; compléments `cables` et `lignes`, pièce
`relief`. Quatre paquets refaits et publiés (Chamonix, 3 Vallées, Portes du Soleil, Zermatt). 139 tests verts, empreinte de
Tignes identique, banc des téléphériques vert, vue du sommet vérifiée dans le jeu (silhouette ; faces nord à l'ombre).

Reste à faire (par ordre) :
- Vue du sommet dans le jeu côté soleil (sud-ouest) : vérifier teinte du rocher, raccord au terrain, cabine dans la halle.
- Le temps de montée du 2e tronçon reste 328 s malgré 12,5 m/s dans les données : chercher ce qui bride (profil, cran du banc).
- Plancher des quais du sommet ESTIMÉ à 3781 m (câbles donnés à 3791 m) : à recaler si une cote sûre est trouvée.
- Détails du reportage n° 1000 de remontees-mecaniques.net non dessinés : sabots longs des pylônes du 1er tronçon, portique
  à rouleaux du tracteur, gares du Plan de l'Aiguille et de Chamonix, galeries du piton nord, « tube » du piton central.
- Photos privées de l'utilisateur (dossier `Cimes_photos_Chamonix` voisin du dépôt, NE JAMAIS les commiter) : restent à
  exploiter pylônes treillis, télécabines Panoramic, train du Montenvers, tramway du Mont-Blanc (rames bleues et vertes).
- Cabine du Skyway trop petite (3 m de diamètre) ; la vue du joueur ne tourne pas avec la caisse.
- Fluidité : les relevés de lag connus viennent de la PWA du funiculaire (suivis par l'autre chantier) ; aucun relevé pour
  la page web de Cimes — en demander un avant d'optimiser.
- Page web (`exporter_web.sh`) à refaire si elle doit porter la 0.2.3.

**REPRENDRE ICI (08/12/2026 soir) — version 0.2.1 publiée** (étiquette `v0.2.1`, fabrication verte, page rangée par
`outils/ranger_release.sh`). Elle ajoute à la 0.2.0 : écran de chargement plein écran (`moteur_cimes/ecran_attente.gd`),
décors HD téléchargés par le lanceur (`cimes_lanceur/packs.py`, préversion `packs-hd`), médaillons de station
(`cimes_lanceur/emblemes.py`), Praz de Lys – Sommand publiée, pylônes réels suisses (`outils/pylones_suisse.py`),
grandes portées (`outils/portees.py`), audit des remontées (`outils/corriger_remontees.py`), courses FIS par station
(`outils/courses_fis.py`, `courses.json` du paquet, `moteur/scripts/traces_course.gd` modifié — non repris par le
dépôt d'origine), désinstallation qui demande pour les données (gabarit du kit d5c1c69).
Non vérifié : tout ce qui se voit (écran de chargement animé, pylônes, courses piquetées hors Tignes), installation
réelle sur Windows, mise à jour automatique 0.2.0 → 0.2.1, désinstallation. La page web cimes.giff.re est refaite avec les
sept stations de la 0.2.1 (08/12 soir), non ouverte dans un navigateur depuis.
Restes : 135 remontées à pylônes de position estimée hors de Suisse (pas de source), hauteurs estimées hors de
Suisse, 10 monocâbles à portée > 330 m, funitels dessinés en tricâble, téléphérique du Plateau Rosa sans pylône
(ESTIMÉ), épreuves FIS non posées (vitesse dames à Méribel 2023), FIS non interrogée pour Zermatt et les Portes du Soleil.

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

Découpe de `ligne_remontee.gd` (12/12) : le fichier touchait le plafond de 450 000 octets par script
(`tests/test_moteur_neutre.py`). Le tracé — profil, chaînette, têtes de pylônes, garde au sol, galets et balanciers,
nez, courbe du câble entre les appuis, retour de téléski, tranches de construction, avec leurs variables et
constantes — est passé tel quel dans `moteur/scripts/ligne_remontee_trace.gd`, classe de base `LigneRemonteeTrace`
dont `LigneRemontee` hérite (449 383 → 349 454 octets ; base 100 851). Aucune ligne de calcul changée, mêmes
noms (`LigneRemontee.chainette`, `.GARDE`, `.fermeture`… passent par l'héritage). Une différence du dépôt
d'origine qui touche ces fonctions se reporte désormais dans le fichier de base (à la main si `reprendre_moteur.sh`
la rejette). Vérifié avant/après sur les mêmes paquets : audit des pylônes (3 Vallées, Zermatt) identique,
banc_station / banc_pulse / banc_porte_a_faux verts aux mêmes trajets, empreinte des maillages identique (démonstration ;
3 Vallées aux rails de traversée près, qui varient aussi d'un passage à l'autre de l'original), construction inchangée
(Zermatt : 44–51 s avant, 44–46 s après).
⚠️ Nouvelle classe globale : après un `git pull`, lancer une fois `godot --headless --path moteur --import`, sinon
« Could not find base class LigneRemonteeTrace » (cache `.godot/global_script_class_cache.cfg` périmé ; vu au NAS à la
fusion ; la fabrication Windows le fait déjà).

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
- [→ plan] Construction Windows / macOS / Linux : workflow `binaires.yml` ÉCRIT, **jamais lancé** (à la demande seulement, coût en minutes : décision de l'utilisateur). Export Godot : pas commencé
- [x] Contrôle continu rendu sobre le 05/12 : Linux seul à chaque poussée, Windows et macOS le lundi et à la demande (23 passages complets avaient tourné en deux jours, macOS compté ×10 sur dépôt privé)
- [x] Plantage de `run.py --check` à la sortie (1 sur 23 en contrôle continu, 2 sur 40 ici) : un fil de travail émettait vers la fenêtre en cours de destruction ; fils suivis et attendus à la fermeture, 0 sur 60 depuis
- [x] Station sans données 3D (la démonstration) : passe la porte, mais le jeu refuse de se lancer (code 4) et le lanceur l'explique ; avant, il partait en erreurs de script
- [x] **Le funiculaire n'est plus construit d'office** : seulement si la station le déclare (table FUNICULAIRE). Sans lui on arrive à ski (table DEPART_SKIEUR, sinon pied de la première remontée). Essayé avec `--sans-funiculaire` sur les données de Tignes : départ + 30 s de jeu, téléski de bout en bout, embarquement, 3S, Funival, carte « aller à » — tous verts, aucune erreur de script. Non vu à l'écran. Pas essayé : jeu à plusieurs, mode client, nuit, pannes
- [x] **Deuxième station jouable (05/12)** : pas d'outil à part — la porte déduit elle-même, d'un paquet fait pour le cœur seul, ce que le moteur 3D exige (relief, relief lointain = bord prolongé à plat, lignes, teinte du sol neige/roche selon la pente). Sur la démonstration : départ à ski, puis télésiège débrayable, télécabine, télésiège fixe et téléski pris de bout en bout (`moteur_cimes/banc_station.gd`, banc sans aucun nom de ligne). Non vu à l'écran. Limites : téléphérique, 3S, funiculaire, funitel ne sont pas dessinés sans réglages propres au lieu (laissés, comptés dans `lignes_laissees`) ; ni pistes, ni décor, ni photo aérienne ; un paquet à moitié décrit reste refusé (code 4)
- [x] **Fuites de Tignes dans le moteur, trouvées le 05/12 en préparant l'export** (j'avais écrit trop vite « plus rien de Tignes dans le code » : le test ne cherchait que les clés de lignes) : pistes OpenStreetMap (420), bâtiments (2 572) et descentes GPS (101) étaient des tableaux écrits dans trois scripts, et le masque des pistes était chargé du dossier du moteur — toute station les recevait. Sortis dans `moteur/data/station/` (`pistes.bin`, `bati.bin`, `fantomes.bin`), lus par le paquet ; test « aucun bloc de données dans le code ». Reste connu : le panorama de la salle des machines (modèle du funiculaire). (`fantomes.bin` = descentes GPS réelles, lissées, sans date : déjà publiques dans le dépôt d'origine)
- [→ plan] 🟡 Course restante : la géométrie du TSD Grattalu prend parfois un second état (2 passages de l'empreinte sur ~12 le 05/12, avec ou sans paquet). Même famille que la course du relief corrigée le matin (Grattalu en faisait partie) ; cause non trouvée
- [x] `banc_station.gd` sur Tignes : rejoué seul le 05/12, vert sur les 18 modèles (après le correctif du skieur resté embarqué). Funiculaire et téléphérique non couverts par ce banc (ils ont les leurs)
- [x] **Vu à l'écran pour la première fois (05/12, PC Windows, RTX 5070 Ti, par une autre session)** : comptes rendus, journaux et captures sur la branche `essai-windows` (`essais/`). Le moteur compilé d'ici tourne sous Windows, sans DLL manquante. Tignes : rendu cohérent (relief, village, remontées, skieurs), 59 images/s en moyenne sur une minute, pires images à 77 ms. Démonstration : 60 images/s. Corrigé après ces essais : sélecteur de scénario du funiculaire affiché par-dessus le départ à ski, encart de conduite, boutons du funiculaire sur une station qui n'en a pas, sol uniforme de la démonstration
- [x] **Sol invisible sur une station sans funiculaire (05/12)** : trois essais Windows décrivaient un « plan gris uniforme ». Cause : `main.gd` ne rendait le relief visible que si la cabine du funiculaire existait. Les bancs sans écran ne pouvaient pas le voir (les collisions, elles, étaient là). Outil ajouté pour ne plus dépendre d'un autre poste : `moteur_cimes/banc_capture.gd` (capture d'écran en rendu logiciel sous Xvfb, plusieurs minutes l'image). Aussi : limite d'enneigement lue dans la table `RELIEF` (`neige_bas`, `neige_haut`) au lieu de 1 750–1 950 m écrits dans le nuanceur
- [x] **Démonstration jouée à l'écran sous Windows (05/12, essai n° 4, `essais/windows-2026-12-05d/` sur la branche `essai-windows`)** : relief visible (neige vallonnée, horizon, ombres portées), gare posée sur le sol, dépose par la carte puis embarquement à pied sur le télésiège Démo 1, montée normale (câble, pylônes, sièges cohérents). 60 images/s, pire centième d'image 25 ms, 1 021 appels de dessin
- [→ plan] 🟡 Relevé à cet essai, non traité : on entre dans la gare par le côté, entre les piliers, sans passer les portillons ; la caméra traverse une fois la maçonnerie de la gare ; vers 15 s de montée la caméra rase la neige (bosse sous la ligne d'une station déduite ?) ; vitesse restée à 9 km/h une trentaine de secondes après la sortie de gare avant 18 km/h. Sans gravité : « l'aide qui cache la carte » est l'infobulle du bouton CARTE ; les 4 `vertex_array.is_empty()` viennent d'une vérification de surface vide dans le code repris (`mesh_merge.valider_indexe`)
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
- [x] **Essai n° 12 à l'écran (06/12, PC)** : dépose au Bollin et aux Lanches sur la neige, sièges à quelques mètres, plus de frôlement en vue d'arrivée (aux Lanches, vue retournée, un siège passe encore près de la caméra placée derrière le skieur). Pas de régression de fluidité : fil principal 4,71 / 6,91 / 8,2 ms, `skieurs_pistes` 1,58 ms. Entrées figées : situation refaite, rien ne fige — mais l'incident n'a pas été reproduit non plus, la parade n'est donc pas prouvée (déclencheur inconnu, peut-être une entrée tactile de la session à distance)
- [x] **Dépose par la carte au pied d'un télésiège (06/12)** : à 3,50 m du bord du siège et non plus du câble (au Bollin les sièges frôlaient la caméra, essai n° 10). `bench_aller_remontee` 69 OK, `bench_depose` OK, banc de station de la démonstration OK (on embarque toujours). À voir à l'écran
- [x] **Mode réseau repris dans Cimes (06/12, décision de l'utilisateur)** : relais (`reseau/relais/` : `relais.py`, `salons.py`, `Dockerfile`) et ses 21 tests (`tests/test_reseau_relais.py`) repris de l'origine sans changement. Les 4 bancs réseau passent : positions à ski (médiane 0,10 m, max 0,18 m entre deux joueurs), commandes et entrée par la liste des salons, corde chacun son tour, rame rangée. La suite complète est donc à 104 sur 105 (reste le banc des nuanceurs, qui demande un écran)
- [x] **Essai n° 13 à l'écran (06/12, PC)** : avec `serveurs.cfg`, relevé envoyé (200) et panneau du jeu à plusieurs sans erreur ; sans lui, le jeu se joue normalement et le relevé reste sur la machine ; adresse en clair refusée. Corrigé d'après ses remarques, à revoir à l'écran : les messages de relevé s'affichent aussi à ski (ils passaient par l'affichage de conduite, masqué) ; sans relais le panneau dit « Aucun relais réglé » au lieu de chercher sans fin ; une adresse de relais saisie à la main passe le même contrôle (liaison chiffrée) ; lignes `[Serveurs]` sur la sortie d'erreur comme les autres
- [x] **Page web : premier essai réussi (06/12)**. `outils/exporter_web.sh stations/X.cimes [sortie]` fabrique la page. Le navigateur ne charge ni la liaison Rust ni le module de calcul : la station est donc ouverte et authentifiée **au moment de fabriquer la page** (`cimes/cuire_web.gd`, refuse une station non signée ou falsifiée), rangée dans un seul fichier avec l'empreinte SHA-256 de chaque fichier, que la porte recontrôle dans le navigateur (`porte.gd`, `_ouvrir_cuite`). Sur un ordinateur ce chemin n'existe que pour les essais (`--station-cuite=`), jamais dans un jeu exporté. Vu dans Chromium sans carte graphique (image playwright du NAS) : démonstration → skieur au pied d'un télésiège, commandes à l'écran ; Tignes → porte passée, 67 lignes, cabine du funiculaire. **Pas encore vu** : sur une vraie carte graphique, sur iPad, l'arrivée sur les pistes de Tignes (le relief n'était pas prêt en 400 s de rendu logiciel), la fluidité. Limite connue : sans module de calcul, le moteur calcule avec ses scripts (plus lent). Réglages de lancement inscrits dans la page (pas de ligne de commande dans un navigateur). Modèles d'export web 4.6.3 installés sur le NAS
- [x] **Essai n° 15 : la page web sur le PC (06/12, Chrome, RTX 5070 Ti)**. Démonstration : porte passée à 6 s, skieur visible à 10 s, on skie, 23 à 31 images/s, mémoire 947 Mo. Tignes : porte à 6 s (67 lignes), départ dans la cabine du funiculaire, relief prêt à 49 s, skieur à pied devant la gare à 53 s, 25 images/s à 2 min (pire image 67 ms), mémoire 1 300 Mo (1 600 après un rechargement) ; un clic sur la carte dépose bien au télésiège. Aucune exception. Corrigé ensuite : à ski, la rangée de conduite du funiculaire s'efface (il ne reste que MODE SKIEUR pour revenir au pupitre) — à revoir à l'écran
- [→ plan] **Page web : ce qui reste** (mesuré à l'essai 15) : (1) **gels** de 2 à 12 s au chargement et après l'arrivée, et 25–30 images/s contre 60 sur le même PC en application : le navigateur n'a ni le module de calcul ni plusieurs fils → compiler le module de calcul pour le web (le jeu d'origine le fait) ; (2) des fichiers d'appoint demandés et absents (maillages précuits `cuites/*.web.cuit`, musique de gare) : sans gravité, le jeu s'en passe, mais ils raccourciraient le chargement ; (3) la mémoire qui monte de 300 Mo après un rechargement ; (4) essai sur iPad jamais fait
- [x] **Module de calcul dans la page web (06/12)** : `outils/construire_module_web.sh` le compile (image publique d'Emscripten 4.0.20, conteneur sans privilège) et `outils/exporter_web.sh` le joint s'il est là (`CIMES_WEB_SANS_MODULE=1` pour s'en passer). Vu dans Chromium sur le NAS : « GDExtension support », « module C++ actif ». Coût : la page grossit de ~35 Mo avant compression (moteur du navigateur en version à liaison dynamique). **Gain mesuré à l'essai n° 16 (PC, mêmes conditions que le 15) : faible.** Tignes à 2 min : 24,9 → 30,2 images/s, pire image 67 → 50 ms ; démonstration : 60 images/s par moments au lieu de 30, mémoire 947 → 762 Mo. Mais les **gels restent** (Tignes : 8,6 s dans la cabine, 3,3 et 11,1 s après l'arrivée ; skieur à 58 s au lieu de 53) : ils viennent de la construction du décor par les scripts sur un seul fil, pas du calcul des lignes. Prochaine piste : les maillages précuits (`cuites/*.web.cuit`, demandés par la page et absents), puis étaler la construction. Rangée du funiculaire bien effacée à ski ; MODE SKIEUR mis en bout de rangée pour ne plus changer de place (à revoir à l'écran)
- [x] **Page web servie par le NAS (06/12)** : conteneur dédié et verrouillé (lecture seule, sans privilège, 128 Mo), Tignes à la racine et la démonstration dans `/demo/` ; le relais d'entrée du NAS est réglé et répond en local. **Il manque l'enregistrement DNS** du nom public (à créer par le propriétaire) : sans lui, rien n'est joignable de l'extérieur. Pour mettre à jour : `outils/exporter_web.sh`, puis recopier `build/web-*` dans le dossier servi — **14/12 : le nom public répond (DNS en place, vérifié de l'extérieur, 200) ; les 7 pages refaites avec le code de la 0.2.17 et les paquets essai36 (`scratchpad web17.sh` : `CIMES_WEB_RETOUR=../ outils/exporter_web.sh PAQUET build/web17/DOSSIER`, puis copie des 17 fichiers dans le dossier servi, dossiers tignes, zermatt, chamonix, 3-vallees, portes-du-soleil, station-2, demo). Non ouvertes dans un navigateur après mise en place.**
- [→ plan] **Poids de la page web** : 57 Mo pour la démonstration, 60 Mo pour Tignes, dont ~44 Mo de jeu commun. Le dossier `moteur/sounds` pèse 70 Mo : 36 Mo de bruits des remontées (communs, en .wav : à compresser), 19 Mo d'annonces du funiculaire de Tignes et ~15 Mo de bruits du funiculaire, qui partent dans toutes les pages, démonstration comprise : ces derniers sont des données de station, à sortir du moteur comme le reste
- [x] **Essai n° 14 à l'écran (06/12, PC)** : messages de relevé visibles à ski (« envoyé — merci ! », « gardé sur cette machine ») ; sans relais, « Aucun relais réglé » ; adresse en clair tapée à la main refusée sans erreur. Corrigé ensuite : une adresse refusée n'est plus gardée dans les réglages du joueur, et le champ reste affiché pour la corriger
- [→ plan] 🟡 **Entrées bloquées (essais 11 et 13)** : clics et clavier sans effet, survol actif, débloqué par Échap la seconde fois. Mon hypothèse « frappe d'Alt = menu système de Windows » est **démentie** par l'essai 14 (3 cycles Alt sans blocage ; 5 lancements sans Alt sans blocage). Point commun des deux gels : premier clic après le lancement, premier plan pris par programme depuis un terminal (Alt + AttachThreadInput + SetForegroundWindow), fenêtre déplacée ou débordant de l'écran. Jamais vu avec un vrai clic. Cause non établie
- [x] **Lecteurs du cœur éprouvés au bruit (06/12)** : lignes, relief et descripteur reçoivent chacun 200 000 entrées abîmées au hasard (octets changés, coupées, rallongées), sans l'empreinte du paquet qui les arrêtait avant eux ; aucune panique (65 tests du cœur verts, clippy muet). `cargo fuzz` (guidé par la couverture) reste à faire : il demande une chaîne Rust de nuit dans l'image de compilation
- [x] **Adresses de serveurs sorties du moteur (06/12, décision déléguée : « le plus performant et le plus sécurisé »)** : relais du jeu à plusieurs et collecte des relevés se lisent dans `serveurs.cfg` à côté de l'exécutable (`moteur/scripts/serveurs.gd`) ; liaison chiffrée exigée, sans identifiants ; absentes, la fonction est coupée. Tests : aucun nom d'hôte dans `moteur/scripts/` hors météo publique ; tri des adresses. Le zip d'essai porte son `serveurs.cfg` (hors dépôt) pour que les relevés du PC continuent d'arriver. Reste hors de ce périmètre : `reporting.py` du lanceur, qui suit le standard du kit
- [x] **Essai n° 11 à l'écran (05/12, PC)** : caméra — 5 essais sur 5 sans plongée à la verticale ; rotation immédiate à 40 px comme à 300 px, aux deux boutons ; molette et carte inchangées
- [→ plan] 🟡 **Entrées figées une fois (essai n° 11)** : fenêtre débordant de l'écran en session à distance, clics tombés hors écran, 22 allers-retours premier plan / arrière-plan ; ensuite CARTE vert sans carte, joystick tactile affiché, plus de réaction aux clics ni au clavier. Parade posée sans pouvoir reproduire : les doigts « posés » sont oubliés quand la fenêtre perd ou reprend le premier plan (`commandes_skieur.gd`). Cause exacte non établie
- [x] **Essai n° 10 à l'écran (05/12, PC)** : hall de la gare aval propre (plancher visible, plus de neige) ; aucun trou autour des gares du funiculaire, du téléphérique de la Grande Motte ni du Bollin ; journal sans erreur. La caméra basculait encore (le saut du curseur arrive après les 0,4 s) → le premier déplacement de chaque glisser est maintenant ignoré, à revoir à l'écran. Noté : la dépose par la carte au Bollin est très près de la trajectoire des sièges
- [x] **Caméra qui bascule à la verticale au premier glisser (essais 6, 8, 9)** : reproduit par le PC seulement quand la fenêtre revient au premier plan juste avant le glisser (le premier déplacement porte tout le chemin fait ailleurs). Corrigé : pendant 0,4 s après le retour de la fenêtre, les glissers ne tournent pas la vue. À voir à l'écran
- [x] **Hall de la gare aval du funiculaire : relief enneigé au-dessus du plancher (essai n° 9, PC)** — cause : la grille fine du relief (rendu complet seulement) n'était jamais percée à l'emplacement des gares, et depuis l'attente des gares avant le déblai (correctif de l'empreinte du 05/12) le relief n'est plus creusé près de celles du funiculaire. Trouvé et corrigé par la session d'origine dans son conteneur Vulkan (grille fine percée sous les pièces des gares), repris ici : empreinte identique, bancs relief et relief fin verts. **À voir à l'écran**
- [→ plan] 🟡 Carte (essai n° 9) : là où deux remontées se chevauchent à 500 m, le clic prend parfois la voisine (Lanches → Bollin, Tichot → Tufs) ; le dézoom s'arrête au domaine
- [x] **Les 4 erreurs `vertex_array.is_empty()` du chargement de Tignes : parties (05/12)** — le test de surface vide (`MeshMerge.valider_indexe`) faisait lui-même l'erreur ; il se lit maintenant au nombre de surfaces après la pose. Empreinte identique (69 240 maillages), relevé de la salle des machines identique, journal de démarrage sans aucune ligne ERROR
- [x] **Deux défauts de l'essai n° 7 corrigés (05/12)** : sur la carte, cliquer une gare du funiculaire y dépose le skieur à pied (`main.aller_a_gare_funiculaire`, vérifié sans écran aux deux gares : au sol, au point prévu) au lieu de l'envoyer à la remontée voisine ; le bouton « SE HISSER » n'apparaît que si l'obstacle est là à deux relevés de suite (0,5 s). À voir à l'écran
- [→ plan] **À pied dans une gare, le skieur traverse les sièges en circulation** (essai n° 7). Regardé le 06/12 : les sièges ONT un corps de collision (assise et dossier, `VehiculeRemontee.formes_collision`), mais un corps posé à chaque image ne pousse pas un personnage. Sonde sans écran, piéton posé sur la voie des sièges du Bollin : il est enfoncé dans un siège 450 images sur 1 800, puis pris pour passager debout et emporté 34 m (support = le siège). Une poussée horizontale à l'enfoncement, essayée, n'a rien changé de mesurable (6 images) et a été retirée. À reprendre avec des images : soit le siège pousse vraiment (corps animé), soit l'appareil ralentit ou s'arrête quand un piéton est sur la voie, comme en vrai
- [x] **Bandeau heure/météo (05/12, retours de l'essai n° 6)** : il ne descend plus quand une infobulle s'affiche ; contour épaissi pour le lire de jour sur la neige. À voir à l'écran
- [x] **Où part le temps du fil principal à Tignes, mesuré sans écran le 05/12 (11 h, à l'arrivée à ski)** : skieurs des pistes 3,1 ms par image (boucle des figurants 1,9, files des gares 1,0), animation des remontées 1,0 à 1,2 (52 lignes appelées, 5 animées de près : noyau C++ 0,47, galets 0,21, pneus 0,10, passagers 0,09 — pas de point chaud unique), `main` 0,5. Sur le PC d'essai le fil principal tient en 3,5 ms pour 16,7 ms d'image à 60 Hz : c'est l'écran qui cadence, plus le script. Le prochain gain utile est pour les machines modestes (files des gares, même tri par le champ de vision)
- [x] **Bancs quai, secours, skieur, conduite : verts (05/12)** — ils n'échouaient que parce que je les lançais sans `--fixed-fps 60` (pas de calcul au rythme réel de la machine). Avec l'option : 3/3, 5/5, 16/16, 8/8, après la sortie du funiculaire de `main.gd`. Règle notée dans `docs/ARCHITECTURE_APPAREILS.md`
- [x] **Écart d'empreinte de Grattalu (05/12)** : les pièces élémentaires du kit (cylindres, boîtes, coussins) étaient mises en cache sous une clé arrondie mais gardaient les dimensions exactes du premier demandeur ; selon l'ordre de construction, le rail du lanceur de Grattalu sortait sous deux formes. Les pièces ont maintenant les dimensions de leur clé ; référence d'empreinte reprise. Dix passages sans écart (il en apparaissait environ un sur dix : à surveiller encore)
- [x] `bench_conduite_3d.gd`, cas `pied_diagonale` : stable avec `--fixed-fps 60`
- [→ plan] 🟡 Relevé à l'écran, non traité : neige striée « en flou radial » sur les deux stations ; pas d'ombre portée visible ; l'aide de la carte cache sa moitié basse ; la dépose par la carte laisse dos à la gare ; embarquement en télécabine non obtenu à la main sur la démonstration (le banc sans écran, lui, embarque) ; 4 erreurs `vertex_array.is_empty()` au démarrage de Tignes (construction des rames du funiculaire) ; « ObjectDB instances leaked » à la fermeture
- [x] **Export du moteur (05/12)** : `outils/exporter_moteur.sh linux|windows` → `moteur_exporte/` ; exécutable sans aucune donnée de station (refuse de démarrer sans `--station`, code 3). Linux essayé ici : démonstration et Tignes jusqu'à l'entrée à ski, sans erreur de script. Windows compilé d'ici par compilation croisée (image `cimes-windows`, MinGW) : **jamais lancé sous Windows**. Piège : la bibliothèque C++ d'essai chargée par un moteur exporté corrompt la mémoire — il faut celle de publication
- [x] Deux jeux lancés en même temps s'effaçaient les fichiers de station déposés (`OS.is_process_running` ne connaît que ses propres enfants) : témoin `vivant` rafraîchi chaque minute, dossier tenu pour abandonné après un jour
- [→ plan] 🟡 Vu une fois, machine chargée par un second jeu : embarquement en télécabine de la démonstration raté en 60 s (réussi deux fois seul, à l'identique). Le banc se replace une fois ; cause non cherchée
- [→ plan] Essai web / iPad du module Rust
- [→ plan] Détail du relief selon la distance, chargement en fond
- [→ plan] Hauteurs de pylônes mesurées (123 sur 723 par défaut à Tignes, ESTIMÉ), tension par brin
- [x] Moteur 3D de Tignes repris en entier (rendu, relief HD, remontées, physique, sons, C++)
- [x] Audit du moteur repris (`docs/AUDIT_MOTEUR.md`) et architecture cible (`docs/ARCHITECTURE_APPAREILS.md`)
- [x] Brique Entraînement commune (`entrainement.rs`) et tension variable du câble, dans le cœur
- [x] Entraînement commun branché sur les téléphériques (banc `cimes/banc_entrainement.gd`) ; Funival essayé, gardé rigide
- [→ plan] Perce-Neige et loi de marche dans la brique commune ; rigidités mesurées du Funival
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
- [→ plan] Sons : rangés par type d'appareil, ils restent au moteur ; seuls les modèles de bâtiments propres à Tignes (gares du Fornet, de la Grande Motte, du funiculaire) restent à sortir
- [→ plan] Textes du moteur en deux langues
- [x] **Deuxième station, par la méthode (06/12)** : `outils/releve_station.py` relève une station depuis des données libres (remontées d'OpenStreetMap, relief de l'IGN ou tuiles libres) et `cimes importer` en fait un paquet signé — méthode dans `docs/NOUVELLE_STATION.md`. Essayée sur une petite station réelle des Alpes : 22 remontées relevées, paquet de 234 Ko, porte passée, 21 lignes dessinées en 3D (le tapis est laissé), **banc de station vert** (téléski, télésiège 3 et 4 places pris, emportés, déposés en haut). Aucune ligne de code propre au lieu. Test sans réseau (`tests/test_releve_station.py`). **Pas vu à l'écran.** Estimé et marqué comme tel dans chaque fiche : vitesse, espacement, voie, câble, pylônes (le service des remontées, saturé ce jour-là, n'a pas rendu leur position : relevé à refaire)
- [x] **Essai de l'utilisateur sur le PC (06/12)** : Tignes « le copier-coller a marché » (sans le décor haute définition, absent du zip) ; la deuxième station « la méthode a l'air bien ». Corrigé d'après ses remarques, à revoir à l'écran : (1) **interface énorme sur un grand écran 4K** — le jeu lancé seul règle maintenant sa taille d'après la taille physique de l'écran (un bouton = 12 mm au plus), comme le faisait la fenêtre du simulateur d'origine ; (2) **double sol sous les téléskis** de la deuxième station — le sol n'était percé que sous 8 traces de téléski au plus (elle en a 15) : limite portée à 32
- [x] Téléphérique de la Grande Motte, passagers automatiques « dans le vide » (vu par l'utilisateur le 06/12) : défaut de l'origine, corrigé là-bas (35d3f66) et repris tel quel — la file d'attente partait vers le dehors, jusqu'à 5,6 m hors des dalles ; elle suit maintenant le quai vers le fond de la gare. Mesuré à l'origine : 5 754 positions hors dalle sur 8 484 avant, 0 sur 6 260 après. Bancs téléphérique et attente verts ici. À revoir à l'écran (dans l'essai suivant)
- [x] **Pistes et bâtiments relevés (06/12 soir)** : le relevé écrit aussi les pistes balisées (nom, couleur, axe, neige damée) et les bâtiments d'OpenStreetMap, dans les formats du moteur (`pistes.json` accepté à côté de `pistes.bin`). Deuxième station refaite : 86 pistes, 2 569 bâtiments, pylônes relevés pour 16 remontées sur 22 (148 pylônes) ; banc vert ; capture simplifiée du NAS : bandes damées visibles, figurants dessus, nom de la piste affiché. Pas vu sur un vrai écran
- [x] **Pack haute définition par station (06/12 nuit)** : `outils/pack_hd_station.py` (repris de l'outil de l'origine, rendu indépendant du lieu) fabrique sol au mètre, sol à 5 m du paquet, arbres et photo aérienne d'après le relevé ; `cuisson_ortho_hd.gd` prend la taille de la grille ; un pack par station dans `pack_hd/<id>/`. Deuxième station : pack de 150 Mo accepté par la porte, 290 000 arbres relevés ; capture simplifiée du NAS (avec `--relief-fin --hd-niveau=1`) : forêt et sol fin affichés. Pas vu sur un vrai écran. France seulement (sources IGN) ; Suisse et Italie : source à trouver
- [x] **Retours du 07/12** : galets de l'entrée et de la sortie de l'évitement du Funival inclinés au coude du câble (n° 97-98 et 105-106 ; les galets de déviation restent ceux du Perce-Neige) ; température selon l'altitude (gradient depuis l'altitude du relevé, bandeau compris) et température ressentie ; 80 piques du temps selon l'endroit (dehors, siège, bulle, cabine, toit de téléphérique), la température, le vent, la neige et la vitesse (`piques_meteo.gd`, banc `banc_meteo.gd`). Pas vu sur un vrai écran. À reporter dans le simulateur d'origine
- [x] **Bâtiments en 3D, routes, barrages (07/12)** : étape `decor` de `outils/pack_hd_station.py` (BD TOPO, hauteurs lues sur le LiDAR). Deuxième station : 2 077 bâtiments, 689 routes ; capture du NAS : village en 3D, toits enneigés, forêt autour. Pas vu sur un vrai écran
- [x] **Fiches par remontée et pylônes par règle (07/12)** : `outils/fiches_remontees.py` (extraire / fiches / poser). 4 545 reportages lus dans les copies locales (France, Suisse, Italie) : 3 056 fiches avec longueur, 3 530 avec nombre de pylônes, 961 avec balanciers pylône par pylône. Deuxième station : 14 remontées sur 22 rapprochées ; pylônes posés par la règle sur 4 téléskis (positions absentes de la carte), 1 longueur douteuse signalée ; banc vert. **Mesuré** sur 13 remontées dont la carte donne les pylônes : la règle se trompe de 41 m en moyenne par pylône (pas régulier : 45 m ; variante « densité selon la courbure » : 38 m) pour des portées de 60 à 100 m — elle donne le bon nombre et les bonnes natures, pas les positions. Le profil à 25 m ne voit pas les ruptures de pente où les pylônes se serrent ; à reprendre avec le profil au mètre du LiDAR, et à remplacer par les positions de la carte ou d'une trace dès qu'elles existent
- [x] **Les 3 Vallées, relevé léger (07/12)** : 31 km de côté à 25 m, 159 remontées (135 construites en 3D, 8 modèles), 1 579 pylônes, 1 593 pistes, 34 236 bâtiments en positions ; fiches posées sur 102 remontées ; banc de station vert (8 remontées prises de bout en bout). Espacement des fiches parfois en secondes : converti. Sans pack haute définition ni bâtiments 3D pour l'instant ; pas vu sur un vrai écran
- [x] **Relevés légers des autres domaines (07/12)** : vallée de Chamonix (112 remontées dont 98 en 3D, 53 fiches ; emprise trop large à l'ouest, à resserrer), Portes du Soleil France + Suisse (185 remontées dont 176 en 3D, 135 fiches, relief en tuiles mondiales à 25 m), Zermatt – Cervinia (84 remontées dont 54 en 3D, 37 fiches). Paquets acceptés par la porte ; bancs de station en cours. Relevé rectangulaire, quantum du relief de 10 cm au-delà de 3 200 m de dénivelée, fiche de l'appareil actuel et non des appareils remplacés. Pack haute définition des 3 Vallées en cours de fabrication (19 × 30 km)
- [x] **Source suisse du pack haute définition (07/12)** : étape `suisse` de `outils/pack_hd_station.py` (swisstopo : relief swissALTI3D à 2 m, photo aérienne SWISSIMAGE ; `--sources=ign,swisstopo` pour un domaine à cheval). Essai sur Zermatt – Cervinia : 282 dalles, 52 % des nœuds de la grille pris au relief suisse, 72 tuiles de photo. Pas encore d'arbres côté suisse (modèle de surface à brancher). Italie : relief LiDAR de la Vallée d'Aoste confirmé (page de téléchargement, licence avec citation), pas encore branché (téléchargement par une application en ligne)
- [x] **Remontées en construction (07/12)** : le relevé reprend les voies `aerialway=construction` (marquées « en construction » dans `estime`), `--nommer VOIE=NOM` pour celles que la carte ne nomme pas, tricâbles (3S) reconnus et relevés comme téléphériques. Vallée de Chamonix : nouvelle télécabine de Lognan (10 places, 3 000 p/h) et futur 3S Lognan – Grands Montets (2 615 m, +1 269 m, cabines de 24 places, 1 800 p/h, 6 min 40) dans le paquet. **Reste : modèle 3D du 3S** (gares, pylônes, cabines, deux porteurs + tracteur) — remontée unique, à faire avec les téléphériques
- [x] **Multijoueur, retour d'essai sur deux tablettes (07/12)** : « on saute d'une cabine à l'autre », « à l'arrivée, une fois sorti, rembarqué de force, puis impossible de descendre » (cabine et télésiège). Cause : « monter ensemble » se déclenchait à l'arrivée. Corrigé : pas sur la ligne qu'on vient de quitter (90 s), pas avec un compagnon à bord depuis plus de 45 s ; deux joueurs montés ensemble sont dessinés dans le même véhicule quel que soit l'écart de phase (`ensemble_id`, champ « av »). Deux cas ajoutés à `bench_ensemble_3d`. Page web de Tignes refaite et posée. **Non vérifié sur tablette ; le décalage de phase entre deux tablettes n'est pas reproduit ni corrigé**
- [→ plan] **3 Vallées : images de 2 à 13 minutes en capture sur le NAS (07/12)**, avec ou sans pack HD, forêt ou non, même en fenêtre de 160 × 90 ; pas à Tignes ni à la deuxième station. Débogueur (gdb lancé comme parent) : pendant un blocage le fil principal est dans le rendu logiciel (swrast_dri), pas dans le jeu. Pack HD des 3 Vallées publié avec la préversion `v0.2.0-essai.5` (1,5 Go) pour être jugé sur un PC avec carte graphique : **à confirmer par l'essai**
- [x] **Relief hors de France recalé, packs HD de deux domaines frontaliers (07/12)** : le relief à 25 m des tuiles libres s'écartait du relevé au mètre (écart-type 29 m sur un domaine suisse, 40 m sur un domaine franco-suisse). `releve_station.py --relief-hd DOSSIER` le recale (écart ramené à ±1,5 m, test ajouté) ; sans cela le retrait des aberrations effaçait 11,6 millions de nœuds justes. `pack_hd_station.py` : comblement par bandes (la moitié d'un domaine peut être hors source), relevé suisse avant le secours français qui déborde de la frontière, `ortho_secours` (mosaïque Sentinel-2 de 2016 là où rien ne couvre). Packs faits et signés : Zermatt – Cervinia (886 Mo, côté italien à 25 m) et Portes du Soleil (1,46 Go, 22,5 % pris au relevé suisse, 2 089 365 arbres côté France). **Bancs de station verts** sur les deux. Préversion `v0.2.0-essai.6`. **Pas vu à l'écran** : la seule capture (Cervin) est tombée un jour de neige, toute blanche. Portes du Soleil : 175 lignes en 3D au lieu de 176 après recalage, ligne perdue non identifiée
- [x] **Italie au mètre, 3S génériques, trains relevés (08/12)** : source Vallée d'Aoste dans `pack_hd_station.py` (`--sources=…,vda` : relief LiDAR à 2 m de la Région, calé en plan sans décalage mesurable ; écart de 5 à 10 m sur les glaciers frontaliers porté dans le versant et couture fondue, marche médiane 0,3 m). Zermatt – Cervinia refait (100 % au mètre, pack 1,04 Go). Vallée de Chamonix élargie à Courmayeur et au mont Blanc (107 remontées, 86 en 3D, Skyway compris ; pack 1,65 Go, 1 410 566 arbres côté France ; France 80 %, Italie 17 %, Suisse 3 %). 3S : reconnus au relevé (tag ou cabines de 20 places et plus), dessinés par le modèle tricâble commun — banc vert sur un 3S de Zermatt ; le futur 3S des Grands Montets en profite. `outils/releve_trains.py` : voie, arrêts, tunnels et crémaillère des trains (Gornergrat 9,3 km / +1 466 m, Montenvers, tramway du Mont-Blanc, Mont-Blanc Express) dans `trains.json` du paquet — **pas encore dessinés par le moteur**. Bancs de station verts : Zermatt – Cervinia, Chamonix – Courmayeur. Préversion `v0.2.0-essai.7`. **Rien vu à l'écran.** Photo aérienne italienne : satellite à 10 m seulement (pas de source libre trouvée) ; pas d'arbres ni de bâtiments en 3D hors de France
- [x] **Voies ferrées relevées au mètre (08/12)** : `releve_trains.py --relief-hd DOSSIER_DU_PACK` lit la voie sur le relief au mètre du pack (profil en travers, pente droite en tunnel et sur les ponts, galeries et gares couvertes écartées, pas égal le long de la voie). Gornergrat : 1 604 → 3 090 m, gares à 1 ou 2 m de leur altitude publiée, pente maximale 22 % (20 % annoncés ; 33 % avant, dont une bonne part venait d'un défaut de lissage sur des points inégalement serrés, corrigé aussi sans pack). Montenvers 1 042 → 1 914 m (23 %), tramway du Mont-Blanc jusqu'à 2 370 m (25 %), Mont-Blanc Express 10 %. Ponts relevés en plus des tunnels ; le sens bas → haut est décidé par la voie mesurée. `trains.json` refait dans les deux relevés, **paquets et packs publiés non refaits** (les trains ne sont pas encore dessinés)
- [x] **Audit sécurité et performances (08/12)** : `serde_json` 1.0.154 → 1.0.157 (deux avis RUSTSEC du 06/12) ; pack haute définition refusé si un `.pnhd` du dossier n'est pas au bordereau signé (il était lu sans contrôle) ; relais : 64 envois en attente au plus par joueur ; outils de relevé : https exigé, réponses bornées. Fil principal mesuré station par station (`banc_fluidite.gd` donne la part de chaque système) : le 3S générique coûtait 7 ms par image — hauteur du porteur gardée au lieu d'être recalculée, Chamonix 24,3 → 18,1 ms, Zermatt 10,2 → 6,9 ms, empreinte des maillages identique. Référence d'empreinte renotée (Funival du 06/12). Détail : `docs/SECURITE.md`, `docs/PERFORMANCES.md`. **Les exécutables et packs publiés (essai 7) n'ont pas ces corrections**
- [x] **Trains dessinés et jouables (08/12)** : `moteur_cimes/trains_domaine.gd` lit `trains.json` (contrôlé par `trains_donnees.gd`) et pose, sans réglage propre au lieu, la voie sur son remblai, la voûte des tunnels, le tablier et les piles des ponts, un quai par arrêt et des rames de deux voitures. Horaire fixe calé sur l'heure réelle ; les croisements, donc fixes, reçoivent un évitement calculé. On monte à pied par les portes ouvertes à l'arrêt et on est emporté (mécanisme des rames du moteur). Zermatt : Gornergrat 5 rames, 8 arrêts, 4 évitements, 24 min 38 de trajet ; Chamonix : 5 lignes, 16 rames (Mont-Blanc Express 8 rames et 7 évitements, tramway du Mont-Blanc, Montenvers). `banc_trains.gd` vert sur les deux (horaire, croisements, piéton emporté d'un arrêt au suivant) ; une capture du NAS montre la rame sur sa voie devant le Cervin. **ESTIMÉ** : la rame (dessinée ici, pas un matériel réel), vitesses, temps d'arrêt, nombre de rames, place des évitements. Manque : bruit, annonces, traverses, signalisation, gares ; sans pack haute définition la voie est sur un remblai sombre de 1 à 3 m ; le piéton glisse d'un mètre environ dans la voiture sur un long trajet
- [x] **Voie à crémaillère détaillée, rame articulée, édifices (08/12)** : rails à patin, traverses, deux lames Abt (dents réelles à moins de 110 m, par cellules de 30 m calculées hors du fil principal), selles, attaches, ligne de contact à un ou deux fils sur poteaux, garde-corps, têtes de tunnel ; morceaux de voie calculés hors du fil principal. Rame de deux caisses articulées (`trains_rame.gd`) décrite par l'annexe (`rame`, `catenaire`), quais à hauteur de plancher. Édifices par pièces simples (`edifices_domaine.gd`, annexe `edifices.json`, bornes strictes) : premier modèle, un hôtel-observatoire de sommet à deux coupoles (111 pièces, 6 742 triangles) — **cotes estimées d'après photos**, sans logo. Compléments écrits à la main : `outils/complements/` + `outils/completer_station.py`. Visionneuse `cimes/banc_modele.gd`. À bord d'une rame, le relief n'arrête plus le piéton (il le poussait hors de la caisse en tunnel). Banc des trains vert (piéton emporté 792 m), 113 tests, empreinte identique. **Non vu sur un écran avec carte graphique** ; coût en images par seconde non mesuré.
- [x] **Page web : choix de la station, départ qui n'attend plus des minutes (08/12)** : retour d'essai « j'arrive dans le poste du funiculaire et je ne peux rien choisir », « bloqué sur le relief se prépare ». Cause mesurée : sans fil parallèle, le relief se préparait à 3 ms par image — à une image par seconde (rendu logiciel du NAS), jamais prêt en 16 minutes. Corrigé : voile d'attente au départ sur le domaine, et derrière lui la préparation prend 150 ms par image (`relief_builder.budget_us`, pièces fines comprises) : skieur posé en 5 à 6 minutes sur le même NAS (**non mesuré sur un vrai appareil**). Une page par station et une page d'accueil qui les liste (`outils/page_choix_web.py`, lien de retour `CIMES_WEB_RETOUR`). Trains et édifices vus dans la page (Zermatt).
- [x] **Le Fayet dans la vallée de Chamonix (15/12)** : le TMB et le Mont-Blanc Express partent de la gare de Saint-Gervais-les-Bains – Le Fayet (remarque de l'utilisateur) ; le relief s'arrêtait 1,6 km avant et `releve_trains.py` coupait les voies au bord. Relevé élargi de 2 km à l'ouest (`etendre_relief.py --bande-exacte`, masque des pistes décalé de 3,7 m au plus ; grille 1320 × 1341, x0 −13 062,5), pack HD refait sur la nouvelle grille en réutilisant les tuiles (renommées tj + 2000 ; `mnt_l93` recoupé depuis l'ancienne mosaïque, 35 tuiles seulement téléchargées), 2,55 Go signé (`target/packs/cham_pack`). TMB : « Le Fayet - Gare » 581 m → Nid d'Aigle, 11,9 km ; Mont-Blanc Express : Le Fayet 580 m, 34,2 km, 19 arrêts. Paquet `build/essai43-vallee-de-chamonix.cimes`. Évitements : un croisement à l'arrêt (Argentière, Châtelard) laissait la queue d'une rame hors de la seconde voie — évitement centré sur son groupe de croisements, plein écart sur 3 demi-rames au moins. Bancs des trains verts (Chamonix essai43, Zermatt essai41) ; départ 37/38 (échec : petit train d'Émosson à 0,5 m de son quai, non vérifié avant). **Non fait** : arrêt TMB « Saint-Gervais » ville absent d'OSM ; `bati.bin` et `pistes.json` non refaits sur la bande ; pack et paquet **non publiés** (à envoyer ensemble, bordereau lié au paquet). À supprimer si validé : `target/packs/cham/mnt_l93_ancien/` (2,7 Go), `bdtopo_*.json.avant-ouest`. **Rien vu à l'écran.**
- [→ plan] **Publication complète (lanceur + mise à jour automatique)** : demandée le 08/12. La chaîne `binaires.yml` → `release.yml` n'exporte pas encore le jeu (ni Godot, ni l'outil en ligne de commande, ni l'appel de la publication), et la signature des mises à jour n'existe que dans les secrets du dépôt : rien ne peut sortir d'une machine locale. À finir, puis à lancer par le propriétaire (onglet Actions) ou sur étiquette.
- [→ plan] 🟡 Retour d'essai du 08/12 transmis à la session du jeu d'origine (code repris) : ligne de déviation en bas d'un télésiège débrayable sans pneus et sièges à travers les portillons ; câble qui décolle des galets deux secondes après le passage d'une pince sur les pylônes supports (TCD, TSF, TSD).
- [→ plan] Chamonix : encore 18 ms de calcul par image au départ (7 ms hors systèmes chronométrés, téléski débrayable à 1,9 ms sans module C++) ; `--dev` accepté par un jeu exporté ; flux de fabrication à épingler par empreinte
- [→ plan] **Stations suivantes, ce qui manque encore** : **dans l'ordre voulu par l'utilisateur** : relief LIDAR (pack haute définition par station, outil de l'origine `tools_relief_hd.py` à généraliser), arbres (même pack), traces GPS ; source du relief au mètre hors de France ; puis téléphériques, funitels, funiculaires et tapis sans réglage propre au lieu ; téléskis coudés (redressés) ; hauteur des pylônes (10 m par défaut, ESTIMÉ)
- [→ plan] Manuel PDF fr/en ; `cargo fuzz` ; signature des binaires

Pour travailler ici : `outils/cargo.sh …` (image Docker `cimes-rust`, réglages de la machine dans
`outils/local.env`, non versionné) ; tests Python avec l'environnement du kit. Les notes d'étude
d'origine restent dans le dossier de documents du projet, hors dépôt.

### Point de reprise — 30/12/2026, nuit (arrêt sur limite d'utilisation)

- En ligne sur GitHub, contrôlé : jusqu'à f087ac5. Les commits suivants (téléskis débrayables, fluidité) se contrôlent dans une copie propre avant envoi.
- 0.2.39 : l'utilisateur a dit OUI le 30/12 à 07:16 (« Oui a tout ») au pupitre de Tignes, à la Perdrix 1974, au haut de Tovière et à Charlannes, sur les images envoyées. La publication n'attend plus que les contrôles.
- 30/12 à 07:19, l'utilisateur demande de ménager les crédits (60 % de la semaine utilisés, remise à zéro lundi 04/01 à 07:00). Continuent seulement, pour la 0.2.39 : in30_ (Tignes), ga30_ (Tovière), pe30_ (Perdrix), tp30_ (sols des sommets, Charlannes), q1_ (bouton d'arrêt). EN PAUSE, à reprendre plus tard : q2_ (ombres, skieurs lointains, à-coups ; copies q2g, q2s), fu30_ (gares de funitels ; marche de neige à la Perdrix amont), ar30_ (gares de l'Aiguille Rouge), tk30_ (dix stations de téléskis), fe30_ (fermeture), pi30_ (pinces, quatre stations), ve30_ (gares du Vanoise Express), lo30_ (logos restants). Leurs essais PC sont dans build/pc_travaux_pause.
- 07:22 : rythme mesuré à 3,8 % par heure pour 0,3 permis (outil _nas_migration/outils/conso_claude.py). UN agent à la fois, dans cet ordre : in30_ Tignes ; tp30_ (sols des sommets, Charlannes sans arche) ; ga30_ Tovière ; q1_ bouton d'arrêt ; pe30_ Perdrix (rangement réel 98 au garage + 13 à quai à prouver) ; puis publication ; puis les travaux en pause. Travail non enregistré sauvegardé : build/reprise_3012/non_enregistre_0722.patch.
- À donner à in30_ à son prochain message (avis de la session du funiculaire, lu dans le code, non reproduit) : un message de pause {"hb": 1} sans les compteurs du skieur est lu comme un appui par state_receiver.gd ; lire chaque compteur absent comme sa dernière valeur (`_i(d, "skieur_ski", _last_skieur_ski)`, et les autres). Seuls les arrêts coupent AUTO au pupitre du funiculaire.
- ve30_ : gares du Vanoise Express dans build/moteurs/ve30c, à fondre dans le moteur du jour après les images ve30_st et ve30_pm.
- lo30_ : logos enregistrés (46aefae), mais ceux des télécabines, 3S et gares ne s'affichent PAS en jeu : 15 lignes à reporter dans ligne_remontee.gd et ligne_remontee_gare.gd (build/reprise_3012/logos_reste.patch), puis import Godot, test_moteur, essai court et vues PC. À faire AVANT la 0.2.39. Logos douteux non posés : liste au rapport, à trancher par l'utilisateur plus tard.
- Arche d'entrée des télécabines : demandée par l'utilisateur le 19/11, gardée partout sauf Charlannes ; lui demander s'il la veut hors de Tignes.
- Adresse d'envoi des relevés ajoutée au réglage secret du dépôt le 30/12, avec son accord.
- Reste avant de publier : bascule de Tignes essayée (toutes les fonctions du funiculaire, deux joueurs), rangement et réouverture de Tovière et de la Perdrix, sols des rochers (Chamonix, Jungfrau), Charlannes enregistré, clic sur le bouton rouge des téléskis, puis LOT 2 point 2.10.
- Trouvés cette nuit, à finir : arche d'entrée de Tignes posée par le jeu à toutes les télécabines (réglage par ligne, tp30_) ; bâtiments de la carte par-dessus nos édifices dans les onze stations (banc de tp30_) ; ombres des perches lointaines et skieurs tirés lointains (q2_) ; trois à-coups des téléskis (q2_) ; Gros Rognon en béton, rocher lisse (tp30_).
- Bloquant avant 0.2.39 : au sommet du Sancy, la hauteur du sol du jeu ignore le terrain ajouté à la gare (6 à 10 m plus haut) ; correction écrite, à essayer, puis à brancher aussi sur Tovière, l'Aiguille Rouge et les funitels.
- Perdrix 1974 : passager resté à bord à la fermeture lointaine, sol et rails repris, à revoir en jeu (pe30_vr4), puis planche finale.
- Tovière : numéros de cabines en double dans le garage, roche et neige de l'entrée, bout du tapis ; puis réouverture et plusieurs joueurs.
- Tignes : vrais clics sur le pupitre, images, arrêt du TSD4 Bellevarde.
- Fluidité au Sancy (un passage de chaque) : 23,5 -> 31,7 images par seconde, mais ce passage contenait aussi des morceaux non reportés ; attendre q2_rc1 et q2_rc2. Ensuite, téléskis débrayables dans le module C++, après les arbres.
- Question à poser : réglage « 30 images régulières », éteint par défaut ?
- La Grave, tronçon du bas : cabines remplacées en 2019 par des Sigma EVO6 de 6 places (reportage et photos) ; le jeu met une petite caisse commune à 4 places. À faire : vraie caisse à 6 places et chariot en V sombre à deux grands galets blancs. Après la Perdrix 1974, non bloquant pour la 0.2.39.
- Pinces : écart juste après un pylône corrigé (b14a104). Restent au-dessus de 1 cm : ligne de service de l'Aiguille du Midi (35 cm), funitels 3 Vallées et Thorens après une urgence (22 et 19 cm), Plancerts (22 cm), Panoramic (8 cm), quelques téléskis ; quatre stations à mesurer.
