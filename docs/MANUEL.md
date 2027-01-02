# Manuel de Cimes

*[English version](MANUAL.en.md)*

Cimes est un simulateur de domaines skiables : on skie sur le vrai relief, on prend les remontées, on conduit la
dameuse, seul ou à plusieurs. Ce manuel suppose que vous n'y avez jamais joué.

- [Installer](#installer)
- [Première partie](#première-partie)
- [Marcher et skier](#marcher-et-skier)
- [Prendre les remontées](#prendre-les-remontées)
- [Conduire le funiculaire de Tignes](#conduire-le-funiculaire-de-tignes)
- [Conduire la dameuse](#conduire-la-dameuse)
- [La carte](#la-carte)
- [Heure, nuit et météo](#heure-nuit-et-météo)
- [Jouer à plusieurs](#jouer-à-plusieurs)
- [Réglages et fluidité](#réglages-et-fluidité)
- [En cas de problème](#en-cas-de-problème)

## Installer

### Windows

1. Ouvrez la [page des versions](https://github.com/ARP273-ROSE/Cimes/releases/latest).
2. Téléchargez **`Cimes-Setup.exe`** et lancez-le. Aucun mot de passe d'administrateur n'est demandé.
3. Si Windows affiche « Windows a protégé votre ordinateur », choisissez *Informations complémentaires*, puis
   *Exécuter quand même*.

### Linux (x86_64)

1. Sur la même page, téléchargez le fichier `Cimes-…-linux-x86_64.tar.gz` et décompressez-le.
2. Dans le dossier obtenu, lancez `./Cimes.sh`. Pour avoir Cimes dans le menu des applications, lancez une fois
   `./installer.sh`.

### Sans rien installer

Ouvrez <https://cimes.giff.re> dans un navigateur, sur ordinateur ou tablette, et choisissez une station. Le premier
chargement prend une à deux minutes. L'image y est plus simple que dans l'application, et les grandes stations sont
lourdes pour un navigateur : commencez par Praz de Lys – Sommand.

## Première partie

![Le lanceur : les stations par pays et massif, la fiche de celle qu'on a choisie](captures/lanceur.jpg)

1. Dans le lanceur, choisissez une station dans la liste de gauche. Au tout premier lancement, elles arrivent par
   internet : chacune est jouable dès qu'elle est là. À la réouverture, la dernière choisie est déjà prête.
2. Cliquez sur **Jouer**. Le jeu s'ouvre en plein écran ; **F11** le met en fenêtre.
3. Facultatif, pour une montagne bien plus belle : dans le cadre **Décor haute définition**, cliquez sur
   **Télécharger**. C'est un relief précis au mètre et une photo aérienne, de 0,2 à 2,6 Go selon la station. Prévoyez
   deux fois cette taille libre sur le disque. Avec ce décor, la station met plus de temps à s'ouvrir : l'écran d'attente
   avance pendant le chargement.

### Trouver une station

- Elles sont rangées par **pays**, puis par **massif**. Les boutons *France*, *Suisse*, *Italie* n'en montrent qu'une
  partie ; un domaine à cheval sur la frontière apparaît sous ses deux pays.
- La **recherche** (Ctrl+F) accepte un nom de station, de village ou de massif, avec ou sans accents : *avoriaz*, *meije*.
- L'**étoile** à côté du nom met une station dans vos favoris ; le bouton étoile de la liste ne montre plus qu'eux.
- Au clavier : flèches pour choisir, **Entrée** pour jouer.

À droite de chaque station, la liste dit où en est son décor : pastille **HD** (installé), flèche vers le bas (à
télécharger), pourcentage (en cours ou en pause), flèche tournante (nouvelle version).

### Gérer les décors haute définition

- **Mettre en pause**, puis **Reprendre** : ce qui est reçu est gardé, même si vous fermez Cimes ou si la connexion tombe.
- **Abandonner** efface un téléchargement en pause ; **Supprimer** enlève un décor installé. La station reste jouable.
- **Tout télécharger**, sous la liste, les prend tous, l'un après l'autre (environ 15 Go) : vous pouvez jouer, mettre en
  pause ou fermer Cimes, la suite reprend à la réouverture. **Télécharger en premier** fait passer une station devant.

**Tignes – Val d'Isère** s'ouvre avec un pupitre de conduite autour de la vue 3D, pour mener aussi le funiculaire.

Les commandes sont toujours à portée de main : les boutons à droite de l'écran, et le bouton **AIDE**, qui les résume
par rubriques.

![Le panneau d'aide du jeu](captures/aide.jpg)

Les touches de déplacement gardent leur **place** sur le clavier : là où ce manuel écrit Z Q S D, un
clavier anglais ou américain a W A S D.

## Marcher et skier

On commence à pied, skis à la main. Dehors, sur la neige, **CHAUSSER** (E) met les skis.

![Descente à ski](captures/ski.jpg)

| Action | Clavier et souris | Tablette |
|---|---|---|
| Marcher (à pied) | Z Q S D ou flèches | joystick, en bas à gauche |
| Courir ou marcher | on court ; Maj tenue : marcher | bouton COURIR |
| Tourner (à ski) | Q / D ou gauche / droite | pointer le joystick où aller |
| Pousser sur les bâtons | Z ou haut | joystick vers l'avant |
| Freiner en chasse-neige | S ou bas | joystick vers vous |
| Schuss (plus vite) | Maj tenue | bouton SCHUSS, ou joystick à fond |
| Chausser, déchausser | E | CHAUSSER / DÉCHAUSSER |
| Regarder autour de soi | glisser, bouton de souris enfoncé | glisser un doigt |
| Rapprocher, éloigner la vue | molette | deux doigts |
| Vue à la première personne, ou de derrière | V | CAMÉRA |
| Se hisser sur un quai ou un rebord (2,20 m au plus) | Espace | SE HISSER, quand c'est possible |
| Monter à l'échelle d'un pylône, skis déchaussés | G | GRIMPER |

Après une chute, **E** pour rechausser. Dans une gare, déchaussez pour marcher et prendre les escaliers. Un ascenseur
part tout seul dès qu'on est dedans.

## Prendre les remontées

La règle est la même partout : on s'avance jusqu'à l'endroit où l'on monterait en vrai, et le jeu fait le reste.

| Remontée | Monter | En route | Descendre |
|---|---|---|---|
| **Télésiège** | avancer à l'embarquement ; à pied, les skis sont chaussés d'office | rien à faire | automatique, en haut |
| **Télécabine, 3S** | entrer dans la cabine à quai | rien à faire | automatique ; sortir avant que la cabine reparte |
| **Téléphérique** | entrer dans la cabine à quai | on peut marcher dedans | à pied, portes ouvertes |
| **Téléski** | entrer dans le couloir de départ, attendre la perche | rester sur la trace | automatique, en haut ; **E** pour lâcher avant |
| **Funiculaire, train** | entrer à pied, portes ouvertes | on peut marcher dedans | à pied, portes ouvertes |

![Télésiège à grand arceau](captures/telesiege.jpg)

- **Monté par erreur dans une cabine ?** Tant qu'elle est à quai portes ouvertes, **SORTIR** (E) vous en fait
  redescendre. Quand les portes se ferment, c'est trop tard.
- **S'asseoir ou rester debout** : là où il y a des sièges, **S'ASSEOIR** / **SE LEVER** (touche Y).
- **Descendre à une gare intermédiaire** : quand le bouton **DESCENDRE ICI** (N) paraît, il demande l'arrêt à la
  prochaine gare. Sans lui, on traverse la gare et on reste à bord. N de nouveau : on change d'avis.
- **Arrêt d'urgence des téléskis** : en haut, arrêtez-vous devant le panneau vert et appuyez sur **STOP** (E). La ligne
  s'arrête une minute ; un nouvel appui prolonge.
- **Autres vues** : **VUE LIGNE** (T), à bord, passe d'une caméra à l'autre (orbite, pylône, gare, travelling, drone).
- **Remontée arrêtée loin d'une gare** : **CORDE** vous fait évacuer jusqu'au sol, quand votre tour arrive. Sur un
  téléski, on lâche la perche et on redescend à ski.
- **Téléphérique** : en route, **PILOTER** (E) vous donne les commandes ; **TOIT** (G) vous fait monter sur le toit.

![Téléphérique de l'Aiguille du Midi](captures/telepherique.jpg)

![Téléski](captures/teleski.jpg)

Le bouton **PUPITRE** ouvre le poste de commande de la remontée où l'on est, ou de la plus proche : marche, arrêt,
arrêt d'urgence, vitesse, portes, éclairage, pannes, et la fiche de l'appareil. Dans un train ou sur son quai, c'est le
pupitre du train. À bord, **H** commande les phares, **C** l'éclairage et **K** le klaxon des véhicules qui en ont.

Par **vent fort**, une remontée ralentit d'elle-même. Au pupitre, **TOUT RÉPARER ET REPARTIR** lui rend sa vitesse
normale pendant dix minutes ; le vent fort reprend ensuite ses droits. En tempête, la ligne s'arrête et ne repart pas
tant que le vent ne faiblit pas.

### Fermer la station, skier la nuit

Rien ne ferme sans que vous le demandiez. Le bouton **FERMETURE** ouvre un panneau :

- **FERMER LA STATION** ou **FERMER CETTE REMONTÉE** : une banderole FERMÉ barre l'entrée, plus personne ne monte. Un
  téléski tourne jusqu'à sa dernière perche rentrée. La ligne se vide, range ses véhicules au garage
  si la vraie en a un, puis s'arrête. Il reste une cabine ou un siège à quai en haut et en bas. À vitesse réelle, comptez
  de dix minutes à une heure près de vous ; loin de vous, c'est immédiat. Si vous êtes à bord, la ligne attend que vous
  soyez arrivé.
- **TOUT RALLUMER**, **RALLUMER CETTE REMONTÉE** : elle tourne aussitôt, les véhicules ressortent un à un.
- **SORTIR UNE CABINE** (ou un siège) : la remontée tourne pour vous seul, les autres restent au garage.
- **FERMER CHAQUE SOIR À 16 H 45** : fermeture automatique, éteinte au départ. **−** et **+** changent l'heure. Tout rouvre
  le matin ; ce que vous rallumez le soir reste allumé.

Le **PUPITRE** d'une remontée porte les mêmes commandes, pour elle seule. À plusieurs, celui qui a créé le salon peut
fermer ; tout le monde peut rallumer. Si vous revenez de loin près d'une longue remontée fermée, elle finit d'abord de se
construire : rallumée tout de suite, elle tourne à vide un moment avant que les cabines sortent.

Dans les gares de train, chaque quai porte son **numéro de voie**.

![Télécabine moderne](captures/telecabine.jpg)

![Funiculaire souterrain de Zermatt](captures/funiculaire.jpg)

## Conduire le funiculaire de Tignes

Au poste de conduite, **PILOTER** (E) donne les commandes ; **F9** aussi, de n'importe où. **MODE SKIEUR** (F9) ramène à
pied. Sur ordinateur, le pupitre autour de la vue 3D porte toutes les commandes. Dans un navigateur :

| Action | Clavier | Bouton |
|---|---|---|
| Prêt, puis départ ; relâcher l'arrêt d'urgence | Entrée | PRÊT / DÉPART |
| Consigne de vitesse | Z / S ou haut / bas | ± VITESSE |
| Frein | Espace ou B, tenu | FREIN |
| Arrêt d'urgence | Maj | URGENCE |
| Portes | D | PORTES |
| Inverser le sens, à l'arrêt | I | INVERSER |
| Service automatique | F3 | SERVICE AUTO |
| Phares, cabine, tunnel | H, C, J | PHARES, ÉCLAIRAGE, TUNNEL |
| Caméra | V ou O | CAMÉRA |
| Partie normale, défi ou pannes | M | PARTIE NORMALE |
| Panne au hasard, la lever (dans tous les modes) | F1, F2 | PANNE : deux touchers, puis un |
| Choisir une panne, en mode pannes | F | PANNE |
| Repartir après une panne grave | R | NOUVEAU VOYAGE |
| Pause, reprise | P | clavier seulement |

Rame arrêtée en tunnel, à pied : **ÉVACUER** (U), puis l'escalier de service mène à une gare ou à la sortie de secours.

## Conduire la dameuse

Le jour, des dameuses sont garées en bas des pistes. La nuit, elles travaillent. Approchez à pied à moins de 6 m :
**DAMEUSE** (E) fait monter, et redescendre.

![Dameuse au travail, la nuit](captures/dameuse.jpg)

| Action | Clavier | Bouton |
|---|---|---|
| Avancer, reculer, braquer | Z S Q D ou flèches | joystick |
| Lame avant | L | LAME |
| Fraise arrière | F | FRAISE |
| Treuil | T | TREUIL |
| Gyrophare, phares | G, H | GYROPHARE, PHARES |
| Deux leviers, un par chenille | B, puis Z S à gauche et flèches haut / bas à droite | 2 LEVIERS, puis les deux curseurs |
| Vue du poste ou de l'extérieur | V | CAMÉRA |
| Atteler ou poser un canon à neige | K | clavier seulement |
| Descendre | E | DESCENDRE |

- **Damer** : fraise baissée, en marche avant. En marche arrière, la fraise se relève d'elle-même.
- **Forte pente** : au-delà de 33°, les chenilles patinent. Le treuil s'accroche à l'ancrage le plus proche en amont et
  permet d'aller jusqu'à 45°.
- **Canon à neige** : arrêtez-vous, lame à moins de 3 m du canon, puis K. K de nouveau le repose.
- **Passagers** : si quelqu'un conduit déjà, E vous assoit à côté ; il y a deux places. Une dameuse de nuit en marche
  vous emmène aussi, sauf si elle travaille au treuil.
- **Changer de conducteur sans descendre** : le passager demande le volant avec **C** (VOLANT). Le conducteur accepte
  avec **C** (CÉDER) ou refuse avec **X** (REFUSER). La dameuse s'arrête, puis les places s'échangent. Le conducteur
  peut aussi céder le volant sans qu'on le lui demande. Le dameur d'une dameuse de nuit vous le laisse toujours.

## La carte

**CARTE** (M) montre les pistes autour de vous, le nord en haut. À ski, elle est affichée d'office.

- Molette, touches **+** et **−** ou boutons de la carte : zoom.
- Glisser : déplacer la carte. Clic droit ou bouton ◎ : revenir sur vous.
- **Toucher une remontée : vous êtes déposé à son départ.** C'est le moyen le plus rapide de changer de secteur.
- Bouton **▲** : itinéraires de **haute montagne** (les principaux, tous, ou aucun). Ils ne sont ni damés ni surveillés : un
  panneau le rappelle au départ, un autre prévient au-dessus des barres.

Sur le domaine, des **panneaux lumineux** montrent le plan des pistes du secteur, avec un médaillon de l'ensemble du
domaine ; leurs voyants disent quelles pistes et quelles remontées sont ouvertes.

Dans certaines stations, à ski, le bouton **REMONTÉES D'ÉPOQUE** fait choisir entre une remontée d'autrefois et celle qui l'a
remplacée : une ligne par remontée, **ANCIENNE** à gauche, **ACTUELLE** à droite, en vert ce qui est en place. **VALIDER ET
RECHARGER LA STATION** applique le choix ; **REVENIR AU JEU** ne change rien.

## Heure, nuit et météo

Le bouton **HEURE DU JEU** règle la date, l'heure, l'accélération du temps (jusqu'à 360 fois) et la météo : réelle, grand
beau, jour de neige, ou réglée à la main (**RÉGLÉE…**). **Page haut** et **Page bas** avancent ou reculent d'une heure.

- **Météo réelle** : prévisions d'Open-Meteo en seize points du domaine, corrigées en Suisse par les mesures des stations de
  MétéoSuisse. Il pleut, neige ou grésille selon le froid.
- **Météo réglée à la main** : des glissières règlent température, vent, rafales, nuages, précipitations, visibilité et orage.
  Dans un salon, chacun peut la changer et tous la reçoivent.

La nuit, les pistes sont fermées, les dameuses sortent, votre lampe frontale s'allume et l'intérieur des cabines est
éclairé. Les canons à neige soufflent la nuit ou par grand froid.

![Télécabine, la nuit](captures/cabine_nuit.jpg)

## Jouer à plusieurs

1. Tous les joueurs lancent la **même station**, dans l'application ou dans un navigateur.
2. L'un d'eux ouvre **MULTIJOUEUR** et touche **CRÉER UN SALON**.
3. Les autres ouvrent **MULTIJOUEUR** et touchent son salon dans la liste, ou tapent son code.

Un salon accueille huit joueurs. Le nom et la couleur se choisissent dans le même panneau. **REJOINDRE** (P) vous pose à
côté d'un autre joueur, où qu'il soit : sur la piste, dans son siège, sa cabine, son train ou sa dameuse.

## Réglages et fluidité

- Le détail de l'image **s'adapte tout seul** à la machine : après le chargement, laissez-lui quelques instants.
- Si le jeu reste saccadé : fermez les autres programmes, essayez une station plus petite, ou supprimez le décor HD de la
  station dans le lanceur.
- **MESURE** (F10) relève la fluidité pendant une minute, pour aider à régler le jeu sur votre appareil.
- La **langue** et l'**apparence** du lanceur (claire, sombre ou comme le système) se changent dans le menu *Réglages*.
  Dans le jeu, l'aide suit cette langue ; les boutons sont en
  français.
- Les **mises à jour** s'annoncent en haut du lanceur et se cherchent dans le menu *Aide*. Les stations et les décors déjà installés sont mis à jour par le
  lanceur.
- **Aucune mise à jour proposée** alors qu'une version plus récente existe (lanceur 0.2.33 ou plus ancien, sur certains
  Windows) : installez une fois la dernière version à la main depuis la page de téléchargement.

## En cas de problème

| Ce qui se passe | Que faire |
|---|---|
| Windows bloque l'installeur | *Informations complémentaires*, puis *Exécuter quand même* |
| Une station « ne s'ouvre pas » | le fichier est incomplet ou modifié : téléchargez-le de nouveau |
| Le décor HD ne s'installe pas | vérifiez la place libre : il en faut deux fois sa taille |
| Le jeu s'est arrêté tout seul | relancez la station ; si cela recommence, **Signaler…** dans le message du lanceur |
| La touche E ne chausse pas | on ne chausse que dehors, sur la neige ; près d'une dameuse ou d'une échelle, E s'en sert d'abord |
| La perche du téléski n'arrive pas | la ligne est peut-être arrêtée : regardez son PUPITRE |
| « Remontée en préparation » | la gare finit de se construire : attendez quelques secondes |
| Perdu, ou coincé quelque part | ouvrez la carte et touchez une remontée |
| Aucun salon dans la liste | les salons d'une autre station n'y sont pas : choisissez la même |
| La page web se ferme ou se recharge | la station est trop lourde pour l'appareil : prenez Praz de Lys – Sommand, ou l'application |

Autre chose ? Dans le lanceur, menu *Aide*, **Signaler un problème…** Le rapport contient la version, le système, la
liste des stations et votre texte, aucun fichier personnel.
