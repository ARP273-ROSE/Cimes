# Audit du moteur repris (04/12/2026)

Moteur de Tignes – Val d'Isère au commit noté dans `moteur/ORIGINE` : 131 scripts (91 000
lignes), module C++ (6 100 lignes hors bibliothèque tierce), 8 nuanceurs. Audit en lecture, appuyé
sur les audits du 14/11 (physique, performance) et du 16/11 (moteur), revérifiés sur le code
d'aujourd'hui. 🔴 à corriger · 🟠 moyen · 🟢 sain.

## 1. Structure : le vrai défaut

Le jeu est né comme simulateur du funiculaire Perce-Neige ; le reste a été monté dessus.

| Constat | Mesure |
|---|---|
| 🔴 La scène principale **est** le funiculaire | `main.gd` (4 160 lignes) crée toujours physique de la rame, voie, tunnel, cabine, salle des machines, pupitre ; skieur et domaine s'y ajoutent. Le pupitre du funiculaire reste à l'écran en vue du domaine |
| 🔴 Deux mondes pour la physique | Perce-Neige : vrai modèle de **forces** (gravité, câble élastique k = EA/L, rebond, affaissement à l'embarquement). Funival : **cinématique** (vitesses imposées), ni pente, ni charge, ni élasticité. Téléphériques : cinématique, plus un rebond élastique ajouté le 14/11 (correction du 05/12 : la première version de cet audit les disait sans élasticité) |
| 🔴 Trois piles de code pour « un appareil » | funiculaire (`train_physics`, `cabin`, `track_builder`, `tunnel_builder`…), remontées (`ligne_remontee` : 9 330 lignes, 372 fonctions, un seul fichier), va-et-vient (`telepherique`, `funival` qui en hérite) |
| 🟠 Tignes écrit dans le code | 1 179 mentions au 04/12, commentaires compris ; dans le code même, une trentaine de tableaux et une quinzaine de tests sur un nom. **05/12 : 31 tables sorties** vers `data/station/domaine.json` (lues contre un schéma, portées par le paquet signé), plus aucun test sur un nom de téléphérique. Restent : trois ouvrages propres au lieu (tunnel de piste et arrivée du téléski voisin, gare amont partagée téléphérique-funiculaire), les 181 clés de sons, les textes  **05/12 soir : plus aucune clé de ligne dans le code** (test `test_moteur_neutre.py`) ; restent les modèles de bâtiments propres au lieu et les commentaires. |
| 🟠 Données lues dans le dossier du jeu | `data/` (21 Mo) : lignes, relief fin, décor, horizon — aucune notion de station |

Conséquence : une deuxième station est impossible sans dupliquer le dépôt, et le niveau de
détail dépend de l'appareil (le Perce-Neige est très au-dessus du reste).

## 2. Physique (reste à faire après l'audit du 14/11)

Correction du 05/12 : la première version de ce chapitre reprenait la liste de l'audit du 14/11 sans la
revérifier ligne à ligne. Quatre de ses écarts (1, 2, 3, 6) étaient déjà corrigés dans le code repris.

| # | Écart | État au 04/12 |
|---|---|---|
| 1 | Tension du câble constante sur toute la ligne | 🟢 corrigé à l'origine (`_a_portee` : T = T0 + w·y, H = T·cos θ par portée, moyenne de la ligne gardée) ; je l'avais cru ouvert jusqu'à lire le code le 05/12. Reste 🟠 : le côté de la tension (aval ou amont), connu des fiches pour 35 lignes, n'est pas utilisé — le calage se fait sur la moyenne. Écart de tension bas/haut mesuré sur les données : 39 % en médiane, 91 % au plus (Manchet) |
| 2 | Monocâbles : charges réparties, pas ponctuelles | 🟢 corrigé à l'origine le 24/11 (charges ponctuelles près du point de vue, `zone_locale`) ; la première version de cet audit le disait encore ouvert |
| 3 | Temps perdu par les lignes lointaines quand l'image ralentit | 🟢 corrigé à l'origine : le reste du pas est rendu aux images suivantes, jusqu'à 2 s (`_tic_lod`) ; même erreur de ma part |
| 4 | Élasticité du câble tracteur | 🟢 05/12 : les téléphériques passent par la brique commune du cœur (`CimesEntrainement`, intégration exacte). Funival : essayé avec des rigidités ESTIMÉES, 11 cm de rebond à quai sur le banc, contraire à l'observation à bord → câble tenu pour rigide, à rouvrir avec des valeurs mesurées |
| 5 | Pendule : C++ et GDScript divergent quand le pas de temps est nul | 🟠 à revérifier par banc |
| 6 | Taux d'occupation et masses | 🟢 géométrie à 70 % comme le pendule et la puissance ; 80 kg le skieur équipé, 75 kg le passager du funiculaire (sans skis), documenté |
| 7 | Téléskis : tension corrigée (30 kN) | 🟢 fait depuis |

### Constat nouveau du 05/12 : le sol de quatre lignes dépendait de la vitesse de la machine 🟢 corrigé

Trouvé en sortant l'emprise du relief vers les données : à valeurs strictement identiques, ralentir
le décodage du relief changeait la géométrie de quatre lignes autour de la gare du glacier —
Vanoise, Panoramic, Grattalu, téléphérique de la Grande Motte.

Cause, prouvée par mesure : le relief se prépare sur un fil parallèle, lancé avant que le fil
principal ait annoncé les gares du funiculaire (`relief.amenagements`). Or le déblai des gares
(`_creuser_gare`) est sauté à moins de 30 m de ces gares. Fil du relief en avance : la liste est
encore vide, le déblai est fait quand même, le sol de l'arrivée de la Vanoise descend de 2,3 m
(3025,3 m au lieu de 3027,6 m) et la ligne perd 4 m à sa gare amont, avec une batterie de galets
en plus. Fil en retard : comportement voulu. Le moteur repris tombait presque toujours du mauvais
côté sur cette machine, et l'empreinte de référence avec lui.

Correction : le fil du relief attend l'annonce (`amenagements_poses`, déjà attendue par le relief
fin) avant de creuser. Même résultat à vitesse normale et ralentie ; référence d'empreinte renotée
pour ces quatre lignes, les 64 autres groupes inchangés. **Non vu à l'écran** : la hauteur retenue
est celle que le code visait, pas une hauteur contrôlée sur photo.

Reste 🟢 sans gravité : `tsd6_fresse` varie parfois d'un passage à l'autre. Regardé : mêmes
maillages, seule la distance d'affichage de six rails de traversée diffère (250 m ou 0) selon
l'instant où le banc les relève — un état d'affichage, pas la géométrie. L'outil re-mesure.

🟢 Expliqué le 05/12 : les passages qui différaient sur une trentaine de télésièges avaient la même
géométrie ; seule la distance d'affichage des détails (portillons, numéros, tapis) valait 90 m au
lieu de 250 m — le réglage de qualité automatique, qui baisse quand la machine est chargée.
L'outil d'empreinte compare désormais la géométrie strictement et signale l'état d'affichage sans
échouer. Fresse : sept maillages de rails de traversée présents ou non selon l'instant, re-mesurés.

## 3. Sécurité

| Surface | Constat | Verdict |
|---|---|---|
| Exécution de programme, script chargé à chaud, `eval` | aucun (`OS.execute`, `GDScript.new`, `Expression`, `load_resource_pack` absents) | 🟢 |
| Arrêt forcé | `OS.kill` de son propre processus si un fil de construction ne répond plus à la fermeture | 🟢 |
| Pack haute définition (C++) | en-tête, index, tailles, couverture et décompression contrôlés avant écriture ; indices non signés | 🟢 pour la lecture. 05/12 : pack **signé** par un bordereau détaché (`cimes pack signer`), vérifié fichier par fichier à l'entrée (0,4 s pour 820 Mo ici) ; refusé, le jeu tourne sans lui 🟢 |
| Fichiers cuits | `bytes_to_var` sans objets ; classe instanciée d'après un fichier du jeu sans liste blanche | 🟢 05/12 : liste blanche (matières simples seulement) |
| Jeu à plusieurs (WebSocket) | messages JSON ; champs lus par accès direct (`mb["id"]`) : un message mal formé lève une erreur de script (pas de corruption mémoire) | 🟢 05/12 : taille bornée et forme exigée par type avant tout traitement (`ReseauClient.forme_ok`, banc `cimes/banc_formes_reseau.gd`). 06/12 : relais repris (`reseau/relais/`, schéma strict et limites côté serveur, 21 tests) ; deux jeux réels reliés par lui dans les 4 bancs réseau, verts |
| Serveurs | adresses du relais, de la collecte des rapports et de la météo **en dur** ; la météo vise les coordonnées de Tignes | 🟠 météo : 05/12, point et fuseau lus dans les données de la station 🟢 ; 06/12 : relais et collecte sortis du code, lus dans `serveurs.cfg` à côté du jeu, liaison chiffrée exigée (`Serveurs`, `tests/test_serveurs.py`) 🟢 |
| UDP local (pupitre) | lié à 127.0.0.1, jeton de séance en place | 🟢 |
| Web | `JavaScriptBridge.eval` avec des chaînes fixes ou des nombres formatés, jamais de texte reçu | 🟢 |
| Données de station | lues sans vérification dans le dossier du jeu | 🟠 05/12 : les exceptions de station (31 tables) passent par le paquet signé et un schéma strict ; les lignes, le relief fin, le décor et l'horizon aussi (déposés à chaque lancement depuis le paquet vérifié). Restent dans le dossier du jeu : relief principal, orthophotos, sons |

Non audité ligne à ligne : les 264 scripts de banc et de sonde (outils de développement, pas
livrés), et la bibliothèque tierce `polypartition`.

## 4. Performance

Les mesures du 14 et du 16/11 restent la référence (le frein est le GPU des puces intégrées :
triangles et ombres ; le processeur ne limite pas en jeu). Points ouverts :

- 🟠 47 scripts ont une boucle par image ; `ligne_remontee` porte à lui seul câbles, véhicules,
  gares, sons, niveaux de détail — impossible à mettre en parallèle tel quel.
- 🟠 Construction du domaine sur peu de fils (pool Godot bridé) : c'est là que le cœur Rust
  parallèle rapporte (×3 à ×9 mesurés sur relief, pose et fusion).
- 🟢 Niveaux de détail cuits, MultiMesh des véhicules lointains, relief en tuiles : en place.

Aucune mesure nouvelle n'a été faite sur le moteur repris ce jour (le NAS n'a que le rendu
logiciel sous Xvfb : 4 minutes par image, non représentatif).

## 5. Verdict

Le moteur est **bon à reprendre pour son rendu et son savoir-faire**, pas pour sa structure.
On ne le réécrit pas : on le **retourne**, pièce par pièce, autour d'un modèle commun
d'appareil (`ARCHITECTURE_APPAREILS.md`), chaque étape contrôlée par les bancs existants et
les empreintes de maillage.
