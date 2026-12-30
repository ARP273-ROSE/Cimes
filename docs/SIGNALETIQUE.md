# Signalétique des remontées et des pistes

Plaques dessinées par le moteur (`moteur/scripts/panneaux_atlas.gd`), posées par le calcul : remontées
(`panneaux_remontees.gd`), mâts de directions (`panneaux_directions.gd`), sécurité des pistes (`panneaux_securite.gd`).
Pictogrammes redessinés, sans marque ni logo.

## Sources

- **[RM1]** STRMTG, *Guide technique exploitation, modification et maintenance des téléphériques*, version 5 du
  12/07/2023, A.4.1.1 (télésièges) et A.4.1.2 (télécabines), articles 29 à 31 de l'arrêté du 7 août 2009 :
  <https://www.gart.org/wp-content/uploads/2023/07/Guide-RM1_v5.pdf>
- **[REX]** Règlement d'exploitation d'un téléski (modèle SNTF 2007-2), articles 6 à 8, avec les codes de la NF X05-100 :
  <https://sgs.col-dornon.com/sgs/v3/doc/Ch3_Art3_1_REX_Clos_de_la_Mure_v2_02.pdf>
- **[NI]** STRMTG, note d'information du 18/02/2019 sur les téléskis à câble bas (guide RM3) :
  <https://sgs.col-dornon.com/sgs/v3/recomm/20190218_Note_Info_18fev2019_cable_bas_signee.pdf>
- **[MPH]** *Mémento prévention hiver*, services de l'État (signalisation des pistes ; consignes des remontées) :
  <https://www.pyrenees-atlantiques.gouv.fr/index.php/contenu/telechargement/46894/348023/file/Mémento%20Prévention%20Hiver.pdf>
- **[AM]** Arrêté municipal de sécurité des pistes, articles 4 et 5 (triangles jaunes à dessin noir, jalons jaunes et
  noirs) : <https://skipass.montgenevre.com/media/download/montgenevreb2c/cms/media/refont-2022/pdf/2.%20ARRETE%20GENERAL%20PRATIQUE%20DU%20SKI%20ALPIN%20MTG.pdf>
- **[PH]** Photos prises sur place en décembre 2026 (référence privée, jamais dans le dépôt).
- Normes citées, textes payants **non consultés** : NF X05-100 (octobre 2003, symboles pour l'usage des remontées),
  NF S52-102 (balisage et signalisation des pistes), NF S52-112 (mai 2020, risque d'avalanche).

Code des formes : rond rouge barré = interdit ; rond bleu = obligation ; triangle jaune = danger ; rectangle = information.

## Téléskis (à perches ou à enrouleurs)

| Panneau | Forme | Où, selon la source | Dans le jeu |
|---|---|---|---|
| Bâtons dans la même main | rond bleu | départ, C 2.1 [REX], de part et d'autre de l'accès [PH] | deux poteaux à l'entrée de la file |
| Un par un ; « téléski difficile » (si la trace a un passage raide) ; bâtons ; mode d'emploi de la perche au feu vert | plaque bleue, triangle jaune, rond bleu, plaque dessinée | perches débrayables : sur le tube de guidage, le long du magasin, face à la file [PH] | `_panneaux_magasin` ; places le long du tube ESTIMÉES |
| Ne pas lâcher ou prendre un agrès en route | rouge barré | départ, B.1.2 [REX] ; pylônes [PH] | poteau du départ, puis un pylône sur deux |
| Ne pas quitter la piste de montée | rouge barré | départ, B.1.1 [REX] | premier pylône |
| Ne pas slalomer | rouge barré | pylônes [PH] ; consigne [MPH] | un pylône sur deux |
| Skis parallèles | rond bleu | ESTIMÉ (usage courant) | poteau du départ, côté extérieur |
| Virage de la ligne | triangle jaune, flèche coudée | juste au-dessus du matelas [PH] | seulement si la ligne tourne de plus de 3° |
| Arrivée à X m | disque bleu sur piquet jaune | près du dernier pylône [PH] | idem, distance ronde jusqu'au point de lâcher |
| Lâchez ici | rond bleu | arrivée, B.2.x [REX] ; [PH] | au point où le jeu lâche la perche |
| Dégagement, passage interdit | disques bleus | arrivée [NI], [PH] | 2,6 m après le lâcher, à côté du fût, flèche du côté de la sortie |
| Forte pente « >50% » et longueur du passage | plaque jaune d'un seul tenant : triangle à liseré noir (coin de pente, skieur à la perche) prolongé par une bande | jalon jaune et noir planté contre le pylône, côté aval, à l'opposé de la trace [PH] | téléskis à perches débrayables : dernier pylône avant un passage de plus de 50 % (valeur écrite sur la plaque) sur 30 m ou plus (ESTIMÉ) ; sans pylône dans les 120 m avant, jalon seul au bord de la trace ; longueur calculée sur la trace, à 10 m près |
| Arrêt d'urgence (bouton, consignes en cinq langues) | rectangle vert et blanc | arrivée, B 4.1 [REX], [PH] ; en haut des téléskis à perches et à enrouleurs seulement, confirmé sur place | un en haut, sur son propre poteau (profilé en H, matelas rouge sombre), à hauteur du lâcher, du côté opposé à la sortie, tourné de 25° vers le skieur, dégagé de la gare (place précise ESTIMÉE) |
| Sens interdit (dos de « lâchez ici ») | disque rouge | ESTIMÉ | pour qui descendrait dans la trace |
| Banderole bleue à chevrons | — | file d'attente [PH] | dans le prolongement de la file |

### Forte pente : nombre de panneaux

Comptés sur les lignes construites par `banc_panneaux_remontees --teleskis --parmi=99` (plus de 50 % sur 30 m).

| Domaine | Téléskis à perches débrayables | dont avec panneau | Panneaux |
|---|---|---|---|
| 3 Vallées | 39 | 5 | 10 |
| Vallée de Chamonix | 41 | 5 | 7 |
| Portes du Soleil | 85 | 15 | 17 |
| Praz de Lys Sommand | 15 | 4 | 4 |
| Tignes | 7 | 4 | 6 |
| Zermatt-Cervinia | 2 | 0 | 0 |

Un seul de ces panneaux est au bord de la trace, sans pylône : le passage commence à plus de 120 m du dernier pylône, ou ce pylône
en annonce déjà un autre. Aucun passage de plus de 50 % ne commence avant le premier pylône.

## Télésièges (pinces fixes et débrayables)

| Panneau | Forme | Où, selon la source | Dans le jeu |
|---|---|---|---|
| Présentez-vous N par N | rectangle bleu | avant les portillons [RM1] | poteau 3,2 m avant les portillons |
| Bâtons dans une main ; enfants de moins de 1,25 m accompagnés | ronds bleus | avant les portillons [RM1] | même poteau |
| Attendez ici | rond bleu | ESTIMÉ | aux portillons |
| Asseyez-vous ici | rond bleu | au droit de l'embarquement [RM1] | suspendue sous le capot (débrayables) ou à une potence à platine (pinces fixes) |
| Abaissez le garde-corps | rond bleu | entre embarquement et fin de zone [RM1] | potence au nez de la gare |
| Ne pas se balancer | rouge barré | 1er ou 2e pylône [RM1] | premier pylône |
| Ne pas se lever du siège | rouge barré | au cas par cas [RM1] | pylône où le câble est le plus haut (au moins 9 m) |
| Arrivée à X m, puis relevez le garde-corps, puis levez les spatules | plaque bleue et deux ronds bleus | trois plaques empilées sur le dernier pylône [PH] ; juste avant l'aire de débarquement [RM1] | idem ; à plus de 70 m de la gare, le pylône ne porte que la distance (à plus de 150 m, plus rien : la distance passe aussi sur le poteau) et les deux consignes vont sur un poteau avant l'endroit où le jeu relève le garde-corps |
| Débarquez ici | rond bleu | au droit du débarquement [RM1], plaque suspendue [PH] | suspendue sous le capot ou à une potence, au point où le jeu fait descendre |

## Télécabines et autres

[RM1] demande dans chaque cabine : ne pas la faire balancer, ne rien jeter, ne pas fumer, ne pas pousser sur les vitres, ne
pas s'appuyer sur les portes ; en gare : flèches de circulation et sens interdits. **Pas posés** (caisses et gares
dessinées ailleurs) : seuls les numéros de pylône le sont. Rien d'ajouté aux 3S, téléphériques, funitels et funiculaires.

Numéro de pylône : blanc sur bleu, en tête de fût [PH] ; téléskis à perches débrayables : chiffre noir peint sur le fût [PH],
sous la passerelle, ou en tête de fût quand elle est trop basse. Matelas de ces téléskis : panneau plat rouge derrière le
fût, côté amont, tenu par un cordon noir lacé en zigzag [PH].

## Pistes et abords

| Panneau | Source | Dans le jeu |
|---|---|---|
| Croisement (triangle jaune, croix) | [MPH], [AM] | 38 m avant l'intersection de deux axes de pistes, hors jonctions |
| Croisement d'un téléski | [MPH] | 38 m avant une ligne de téléski qui traverse la piste |
| Ralentir (banderole rouge) | [MPH] | 70 m avant le bas d'une piste qui finit à une gare de départ |
| Zone débutants | forme ESTIMÉE | haut des vertes de moins de 700 m desservies par un téléski |
| Hors-piste non sécurisé et risque d'avalanche | principe [AM] ; forme ESTIMÉE | tête des itinéraires de haute montagne |
| Flèches de direction, languette et pointe de la couleur de la piste, chapeau de secteur, mât de bois clair à matelas rouge | [PH], flèche au départ de chaque piste [AM] | départs, croisements, arrivées de remontées |
| Piste fermée : filet orange sur piquets rouges, banderole « fermé » en quatre langues, plaque rouge sur poteau à chaîne | principe [MPH] ; formes ESTIMÉES (photos du 25/12/2026) | 14 m sous le haut de chaque piste FERMÉE dans le jeu (`DomaineSkiable.fermer_piste`, `--pistes-fermees=Nom;Nom`, pistes des tracés de course du jour) ; retirée à la réouverture |
| Piste fermée, compléments : banderole orange « avalanches » à triangle jaune ; ruban orange à chevrons noirs sur piquets rouges | [PH] ; longueur et angle du ruban ESTIMÉS | banderole sur le filet des pistes rouges et noires fermées ; ruban de 15 m qui part du bout gauche du filet et remonte en s'écartant |
| Bord de crête : jalons jaune fluo et noir tous les 9 m, deux cordes, potelets noirs tous les 3 m, triangle « avalanche » et plaque « hors piste », banderole orange « passage interdit » à disque de sens interdit | formes ESTIMÉES (photos du 25/12/2026) | bord d'une piste dont le dehors plonge à plus de 0,40 (≈ 22°) sur 10 m et de 0,20 de plus que le dévers, sur 4 jalons de suite au moins ; banderole sur les tronçons de 8 jalons et plus |
| Limite du damé : manchon orange en tête des jalons du bord droit en descendant | usage courant, source non vérifiée (ESTIMÉ) | jalons de piste existants (un tous les 40 m de chaque côté, à la couleur de la piste), manchon de 30 cm à droite. Le bourrelet de neige au bord du damé [PH] est un essai non concluant, hors service (`--bourrelet` pour le voir) |
| Ralentir, banderole haute orange (triangle de croisement, quatre langues) sur deux piquets rouges | [PH] ; 0,96 × 1,28 m ESTIMÉ | 18 m en amont de chaque triangle de croisement, au même bord ; et au bord gauche, en face de la banderole large, avant une gare |
| Botte de jalons de rechange, noirs à tête orange, appuyée au matelas d'un mât de directions | [PH] | un mât sur trois |

| Remontée fermée : banderole FERMÉ (CLOSED) blanche entre deux piquets, un sens interdit à chaque bout | dessin et cotes ESTIMÉS (photos) | en travers de l'entrée de la file ou devant la porte de la gare, dès l'ordre de fermeture ; ôtée à la réouverture (`banderole_fermee.gd`) |

Fermer ou rouvrir une piste en jeu : appui long (0,6 s) sur son tracé dans la carte du jeu ; un disque rouge barré marque
les pistes fermées.

Réglage des seuils de crête : `banc_ambiance --mesure-bords` donne la distribution des pentes au bord des pistes.

Connus mais **non posés**, faute de raison dans les données : engins de damage,
faible enneigement, piétons, enneigeur, crevasses, falaises [MPH] ; poste de secours et limite de domaine (position inconnue).

## ESTIMÉ

Dimensions des plaques (0,42 × 0,56 m aux téléskis, 0,56 × 0,75 m ailleurs, disques de 0,48 m, triangles de 0,46 et
0,80 m, forte pente 0,46 × 0,57 m sur un jalon de 1,95 m, bas de plaque à 1,10 m), hauteurs de pose, longueur des flèches, distances d'annonce des panneaux de piste, teintes. Les textes courts sous
les pictogrammes sont une rédaction maison.
