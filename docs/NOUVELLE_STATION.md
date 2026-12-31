# Fabriquer une nouvelle station

Une station est un paquet signé (`.cimes`). Le jeu n'en connaît aucune d'avance : il ouvre celle qu'on lui donne.
Voici la méthode, de la carte au jeu, sans rien écrire dans le moteur.

## 1. Relever

```
python outils/releve_station.py --id ma-station --nom "Ma station" --pays FR \
       --emprise SUD,OUEST,NORD,EST  releves/ma-station
```

`--emprise` est le rectangle (en degrés) qui contient les remontées. Le script écrit un dossier :

| Fichier | Contenu | Source |
|---|---|---|
| `station.json` | nom, pays, origine du repère, fuseau, crédits | la ligne de commande |
| `relief.f32` | altitudes sur une grille de 25 m, avec 600 m de marge | RGE ALTI de l'IGN en France, tuiles de relief libres ailleurs (`--relief`) |
| `<clé>.json` | une remontée : genre, places, tracé, profil du sol, pylônes | OpenStreetMap |
| `moteur/pistes.json`, `moteur/pistes_masque.png` | pistes balisées et itinéraires (nom, couleur, axe) et neige damée | OpenStreetMap ; itinéraires (4) : voies freeride à numéro ou en relation de piste, plus `itineraires_inclus` du complément ; haute montagne (5) : `haute_montagne` du complément |
| `moteur/bati.bin` | bâtiments (position, taille) | OpenStreetMap |

C'est le seul outil du projet qui parle au réseau. `--garder-osm` enregistre la réponse du service des
remontées et `--osm` la rejoue : un relevé peut être refait à l'identique, sans réseau.

**Ce qui est relevé et ce qui est estimé.** Le tracé, le genre, le nom viennent de la carte ; les places, le
débit, la durée et les pylônes aussi quand la carte les donne. Le reste est posé par défaut selon le genre
et **listé dans le champ `estime` de chaque fichier** : vitesse, espacement des véhicules, voie, diamètre du
câble, position et hauteur des pylônes, balanciers. Ces fichiers se corrigent à la main : c'est là qu'on
entre une mesure quand on l'a.

Limites connues : une remontée est une droite entre ses deux gares (un téléski coudé est redressé) ; une
piste est une bande de 30 m autour de son axe ; les bâtiments ne servent encore qu'aux lumières des
villages ; la photo aérienne, les arbres et le relief au mètre ne sont pas encore relevés ; les tapis, téléphériques,
funitels et funiculaires sont dans le paquet mais le moteur 3D ne les dessine pas encore sans réglage
propre au lieu.

## 2. Empaqueter et signer

```
cimes importer releves/ma-station stations/ma-station.cimes \
      --relief releves/ma-station/relief.f32,N,N,X0,Z0,25 --moteur releves/ma-station/moteur --cle MA_CLE
```

La ligne exacte est affichée à la fin du relevé. Sans `--cle` le paquet n'est pas signé et ne s'ouvre
qu'avec `--dev`. La clé privée ne va jamais dans le dépôt.

## 3. Jouer et contrôler

```
godot --path moteur -- --station=stations/ma-station.cimes --depart=domaine
godot --headless --fixed-fps 60 --path moteur -s cimes/banc_station.gd -- --mode=normal --station=…
```

Le banc prend de bout en bout la première remontée de chaque modèle que la station porte. Pour la page
web : `outils/exporter_web.sh stations/ma-station.cimes`.

## Ce que le moteur déduit seul

Une station qui ne porte que son relief et ses lignes est jouable : le moteur en déduit le sol, sa teinte
(neige, roche selon la pente), le relief lointain et les remontées, avec les modèles communs. Rien n'est
inventé sur le lieu. Une station peut ensuite porter ses propres données (photo aérienne, pistes, décor,
exceptions) dans le même paquet, comme le fait celle de Tignes – Val d'Isère.

## Toute la chaîne, et le contrôle

`outils/fabriquer_station.py` enchaîne les outils décrits ici, sur une copie du relevé, avec un journal par étape ; relancé, il
reprend à l'étape interrompue. Le plan d'une station est dans `outils/plans_stations/`.

    python outils/fabriquer_station.py etapes outils/plans_stations/STATION.json      ce qui est fait, à faire, à écrire
    python outils/fabriquer_station.py station outils/plans_stations/STATION.json --cle CLE
    python outils/fabriquer_station.py paquet STATION … --prefixe P --reference pub38 --cle CLE     paquets seuls, comparés
    python outils/controler_station.py PAQUET.cimes --pack-hd DOSSIER                 manques ; code 1 s'il en reste
    python outils/controler_station.py PAQUET.cimes --travaux DOSSIER --prefixe P     essais du moteur, puis --essais JOURNAUX
    python outils/fabriquer_station.py sceller STATION …                              à la publication : sommes du relevé

La copie du relevé porte **obligatoirement le nom de la station** : garages, tapis d'embarquement, crêtes et vitesses planchers
sont cherchés sous ce nom, et une copie nommée autrement les perd sans erreur.

## Haute définition (ordinateurs, France)

Le relief à 25 m suffit à la page web. Pour les ordinateurs, `outils/pack_hd_station.py` fabrique d'après le
même relevé le sol au mètre (LiDAR HD de l'IGN), les arbres (hauteur de végétation) et la photo aérienne :

    python outils/pack_hd_station.py releves/ma-station tout packs/ma-station
    godot --headless --path moteur -s cuisson_ortho_hd.gd -- --ortho=packs/ma-station/ortho \
          --sortie=packs/ma-station/ortho.pnhd --ni=NI --nj=NJ          # NI, NJ : affichés par l'étape d'avant
    cimes importer …  --moteur releves/ma-station/moteur …             # de nouveau : le sol à 5 m y est entré
    cimes pack signer DOSSIER DOSSIER/pack_hd.cimes --station ma-station.cimes --cle MA_CLE --cle-publique …

`DOSSIER` ne contient que `relief.pnhd`, `arbres.pnhd`, `ortho.pnhd` ; il se pose dans
`pack_hd/<identifiant de la station>/` à côté du jeu (un pack par station ; un pack posé directement dans
`pack_hd/` reste lu). Le pack d'une autre station est refusé par la porte, et le jeu tourne sans lui.

L'étape `decor` écrit aussi `moteur/decor.bin` : bâtiments en 3D (emprises de la BD TOPO, hauteurs de l'égout et
du faîtage lues sur le relevé LiDAR), routes et barrages. `outils` : `banc_capture.gd --vers=x,z` pose la vue sur un
point du monde.

Mesuré sur la deuxième station (8,3 km de côté) : 75 tuiles téléchargées, pack de 150 Mo, 290 000 arbres.
Le relief à 25 m (RGE ALTI) s'écarte du relevé LiDAR de 5 m en moyenne quadratique (forêt, falaises) : le sol
affiché et skié est celui du LiDAR, les ouvrages gardent un couloir raccordé en pente douce.

### Bâtiments relevés d'un village (France, pilote : Val Thorens)

`decor.bin` donne à chaque emprise une hauteur et un toit supposé. Pour un village, `outils/batiments_releves.py RELEVE CACHE`
écrit `moteur/batiments.bin` (environ 100 Ko pour 370 bâtiments), qui remplace ces bâtiments dans les cercles demandés et sert
aussi sans décor haute définition et dans la page web :

1. `outils/complements/batiments/STATION.json` : `zones` (latitude, longitude, rayon, nom), `types` de façade, `defauts` par
   allure (chalet, immeuble, équipement, léger, église) et `batiments` (identifiant de la BD TOPO → type ou fiche). Une fiche
   donne murs, bas et haut (`matière#teinte/niveaux`), balcons, côtés, fenêtres, étages, toit ; elle peut supprimer un bâtiment ;
2. l'outil coupe chaque emprise en corps selon le LiDAR (`outils/volumes_batiments.py`), rattache les bords de gradin au toit
   voisin et cale les étages. Ce qui n'est ni lu ni donné est ESTIMÉ, et marqué dans la donnée (volumes, étages, façade) ;
3. `outils/mesurer_batiments.py RELEVE CACHE` compare avant et après au LiDAR ; `cimes/banc_batiments.gd` contrôle la lecture
   du fichier et compte les triangles ; puis regarder de près, de loin et la nuit.

Les façades se lisent à l'œil sur des photos libres (Panoramax, Wikimedia Commons) : la photo n'est ni jointe ni recopiée, ni
personne, ni plaque, ni enseigne, ni nom d'établissement. Sources : BD TOPO, LiDAR HD et BD ORTHO de l'IGN (Licence Ouverte
Etalab 2.0). Pour la Suisse, swissBUILDINGS3D donnerait les toits, et le géoportail de la Vallée d'Aoste est à étudier : pas fait.

### Suisse

Station suisse (`--pays CH`) : `tout` prend le relief (swissALTI3D, dalles à 2 m) et la photo aérienne (SWISSIMAGE)
de swisstopo. Domaine à cheval sur la frontière : `--sources=ign,swisstopo` — la France d'abord, la Suisse là où
la France n'a que son relief de secours, moins fin, qui déborde de la frontière. Arbres : `tout` (ou `mnh_suisse`
puis `arbres`) fait la hauteur de végétation de swissSURFACE3D Raster (0,5 m, ~16 Mo la dalle d'1 km²) moins le
relief, sur les seuls nœuds venus de Suisse, puis `batiments_osm` retire les arbres posés sur un toit (bâtiments
OpenStreetMap, © les contributeurs d'OpenStreetMap, ODbL). Pas encore de bâtiments en 3D côté suisse.
Crédit à porter : « © swisstopo ».

**Recaler le relief du paquet.** Hors de France, le relief à 25 m du relevé vient de tuiles libres qui s'écartent
du terrain de plusieurs dizaines de mètres en haute montagne (mesuré sur un domaine suisse : écart-type 29 m, un
nœud sur neuf à plus de 40 m). Une fois les données au mètre téléchargées (`telecharger`, `lambert`, `suisse`),
refaire le relevé avec `--relief-hd DOSSIER` : chaque nœud couvert prend le sol au mètre, et la correction s'éteint
sur 500 m au-delà (écart ramené à ±1,5 m). Puis `relief`, `relief_fin` et le paquet. Sans ce recalage, remontées
et pistes ne tombent pas sur le sol du pack.

**Vallée d'Aoste** (`--sources=…,vda --vda=FICHIER`, étape `aoste`) : relief LiDAR à 2 m de la Région (DTM
2005/2008, CC BY 4.0, « Regione Autonoma Valle d'Aosta »), un seul fichier pour toute la vallée
(`geoprodotti.regione.vda.it/download/DTM0508_002/DTM0508_002_UNICO.zip`, 2,6 Go, grille texte en UTM 32 ED50) à
convertir une fois en `u16` de décimètres avec son `.json` d'en-tête. Calé en plan sur le relevé suisse sans
décalage mesurable ; en altitude il est 5 à 10 m plus haut sur les glaciers frontaliers (quinze ans d'écart) :
l'étape porte cet écart dans le versant italien, l'éteint sur 400 m et fond la couture sur 60 m (marche médiane
restante 0,3 m). Pas de photo aérienne italienne libre : `ortho_secours` s'en charge.

**Versant sans donnée au mètre** : le sol reste celui du relevé à 25 m, et
`ortho_secours` y pose la mosaïque Sentinel-2 sans nuages de 2016 (10 m ; crédit « Sentinel-2 cloudless 2016 by
EOX IT Services GmbH, contient des données Copernicus Sentinel modifiées », CC BY 4.0).

## Trains

`python outils/releve_trains.py RELEVE [--garder-osm FICHIER | --osm FICHIER] [--relief-hd DOSSIER_DU_PACK]` relève les
lignes ferroviaires de la carte (trains de vallée, trains à crémaillère, tramways) dans `RELEVE/moteur/trains.json` :
voie en plan et en altitude, arrêts, tunnels, ponts, type de crémaillère, écartement. Annexe emportée par le paquet.

Le moteur la dessine (`moteur_cimes/trains_domaine.gd`, sans réglage propre au lieu) : voie sur son remblai, voûte dans
les tunnels, tablier et piles sur les ponts, un quai par arrêt, et des rames de deux caisses qui font la navette. On
monte à pied par les portes ouvertes à l'arrêt, et on est emporté. L'horaire est fixe (calé sur l'heure réelle, la même pour tous les joueurs d'un salon) :
les rames qui montent et celles qui descendent se croisent donc toujours aux mêmes endroits, où le moteur pose un
évitement. **Estimé, faute de données par ligne** : la rame elle-même, sa vitesse (27 km/h à crémaillère, 50 km/h
sinon), les temps d'arrêt, le nombre de rames (une toutes les cinq minutes environ par sens, seize au plus par ligne), la place des évitements. Banc :
`cimes/banc_trains.gd` (horaire, croisements, piéton emporté d'un arrêt au suivant).

Sans `--relief-hd`, l'altitude vient du relief à 25 m lissé sur 300 m (marquée estimée). Avec le dossier du pack
haute définition, la voie est relevée sur le relief au mètre : profil en travers de 7 m tous les 2 m, médiane
glissante, pente tenue droite dans les tunnels et sur les ponts (appuis pris 15 m avant l'ouvrage), points à plus de
1,5 m de la voie lissée écartés (galerie, passage supérieur, gare couverte). Mesuré sur trois lignes à crémaillère :
gares à 1 ou 2 m de leur altitude publiée, pente maximale de 22, 23 et 25 % pour 20, 22 et 24 % annoncés. Le relevé des
trains se fait donc **après** le pack, comme le recalage du relief.

### Voie, crémaillère, ligne de contact

La voie est dessinée pièce par pièce : rails à patin, traverses tous les 60 cm, remblai, garde-corps sur les ponts,
têtes de tunnel. Une ligne à crémaillère reçoit deux lames dentées côte à côte, décalées d'un demi-pas (système Abt) :
de loin, deux barres ; à moins de 110 m de la caméra, chaque dent, les selles qui tiennent les lames et les attaches des
rails (cellules de 30 m calculées hors du fil principal, rendues au-delà de 170 m). Les morceaux de voie sont eux aussi
calculés hors du fil principal, les plus proches du joueur d'abord.

### Compléments écrits à la main (rame, ligne de contact, édifices, livrées, gares)

Ce que la carte ne dit pas se décrit dans `outils/complements/STATION.json`, d'après photos et emprises relevées, puis
`python outils/completer_station.py RELEVE outils/complements/STATION.json` le range dans le relevé :

- `trains` → par clé de ligne, `rame` (longueur de caisse, largeur, hauteur, plancher, nombre de pantographes, vitesse,
  couleurs, texte de girouette) et `catenaire` (un ou deux fils, hauteur, écart, portée entre poteaux). La rame est
  toujours faite de deux caisses articulées sur trois bogies (`moteur_cimes/trains_rame.gd`) ; les quais se mettent à
  la hauteur de son plancher. Sans complément : rame par défaut, pas de ligne de contact.
- `edifices` et `matieres` → annexe `RELEVE/moteur/edifices.json` : des bâtiments remarquables décrits par pièces
  simples (boîte, cylindre, coupole à trappe, toit à pans, rangée de fenêtres, garde-corps), posés à leurs
  coordonnées et tournés de leur cap (`moteur_cimes/edifices_domaine.gd`). Le moteur ne connaît que les pièces.
  Une pièce `relief` porte un rocher levé finement (aiguille, piton) que la maille large du relief écrase : grille de
  hauteurs au pas de 0,25 à 20 m, trouée là où le relief de la station suffit. `percer` [x0, x1, z0, z1] (repère de
  l'édifice) y cache le relief de la station, pour une tranchée creusée sous lui (rendu seulement, pas la collision). `galeries` [[x0, x1, y0, y1, z0, z1(, cap)], …] : boîtes où ce rocher fin n'est ni dessiné ni solide (bouche d'une galerie, halle adossée : sol, parois et voûte sont d'autres pièces ; Aiguille du Midi, de la passerelle à la gare du Panoramic). Un édifice trop long pour être écrit à
  la main se génère : `outils/complements/batisseurs/aiguille_du_midi.py` découpe un relevé de surface au pas de 1 m
  (IGN, licence ouverte, rangé dans `outils/complements/donnees/`) en rocher, blocs bâtis à leur hauteur relevée et
  passerelle, puis écrit `edifices`, `matieres` et `lignes` dans le complément.
  `remplace` (`[[x0, z0, x1, z1], …]`) : rectangles du jeu où le bâti générique (BD TOPO) n'est pas posé. Il n'est lu
  qu'à la fabrication du décor : après tout nouvel édifice, relancer `outils/completer_station.py` PUIS
  `outils/pack_hd_station.py RELEVE decor DOSSIER` (sinon un chalet générique recouvre l'édifice, vu le 10/12 au refuge
  du Plan de l'Aiguille).
- `haute_montagne_recalages` : `[[lat, lon du tracé], [lat, lon voulus]]`, tracé écarté d'une marche du relief où il tombait à
  côté du passage. Les marches se listent avec `cimes/banc_ski_itineraire.gd --marches` ; ne recaler que si un passage doux
  existe à moins de 40 m (compté ESTIMÉ). Vraie barre rocheuse : rien à faire, le jeu pose un panneau DANGER au-dessus.
- `haute_montagne_fins` : `{nom: {"source", "points"}}`, vraie sortie d'un itinéraire quand le raccord automatique choisit mal
  (glacier qui finit dans une gorge). Skier le plus long itinéraire de chaque station avec ce même banc avant de livrer.
- `haute_montagne_exclus` : voies OpenStreetMap (identifiants) ou noms à écarter de l'étape « haute montagne » (voir
  plus bas) ; `haute_montagne` y force au contraire des voies, gardées entières. Rien d'autre à écrire : l'étape
  trouve seule.
- `itineraires_inclus` et `haute_montagne` → lus par `outils/releve_station.py` (pas par `completer_station.py`),
  `--complement STATION.json`, par défaut `outils/complements/<id>.json` : listes d'identifiants de voies
  OpenStreetMap `piste:type=downhill`. Le relevé ne garde de lui-même comme itinéraire (couleur 4, jaune à bords en
  tirets) qu'une voie `piste:difficulty=freeride` à numéro (`ref`, `piste:ref`) ou membre d'une relation
  `route=piste` ; un nom seul ne suffit pas (hors-piste). `itineraires_inclus` garde en plus les voies listées
  (itinéraire du plan officiel des pistes sans numéro sur la carte : Tronchey à Torgon). `haute_montagne` les passe
  en couleur 5 (Vallée Blanche, couloirs : ni balisées ni sécurisées ni damées) : tracé noir à bords en pointillés
  orange et légende « haute montagne : non balisé, non sécurisé » sur la carte, « NON SÉCURISÉ » sur le panneau rond,
  ni dameuse ni skieur automatique (la plupart sont trouvés sans cette liste : étape haute montagne). Chaque
  identifiant doit figurer dans `sources` avec sa justification, sinon le relevé s'arrête ; une voie dans les deux
  listes est refusée. Une voie `abandoned`, `disused`, `piste:abandoned` ou `piste:disused` reste écartée même
  listée. Ex. `"itineraires_inclus": [45815043]`.
- `cabines` → annexe `RELEVE/moteur/livrees.json` : par clé de ligne, la livrée des cabines d'un téléphérique,
  `#caisse#liseré#toit#cadre` en hexadécimal (les trois dernières facultatives), suivie de `/ronde` pour une cabine ronde
  qui fait un tour sur elle-même entre les deux quais. `/trapeze` : caisse à bouts inclinés, arêtes au liseré. `/bas` : liseré en bas de caisse (le haut prend la couleur du
  toit). Téléphérique à un seul porteur (`"porteurs": 1`), formes complètes — caisse, chariot et suspente
  (`CabineMonoporteur`) : `/lames` (caisse grise à bas incliné, suspente en deux lames cintrées), `/rivetee` (vieille
  caisse, mât riveté au flanc), `/courte` (suspente trapue accrochée des deux côtés du chariot : ligne sans pylône
  seulement ; chariot à huit galets, treillis, nacelle en cage). Funitel : `/diamant` (une couleur suffit, ex.
  `"#33373b/diamant"`) pose la cabine à pans de 20 places, portes d'aluminium des deux côtés (`CabineFunitel`) ; sans
  elle, la caisse commune des funitels. Une clé absente du relevé est refusée.
- `lignes_ajoutees` → remontée absente de la carte (démontée, hors service), située sur la photo aérienne :
  `{clé: {"aval": [lat, lon], "amont": [lat, lon], "pylones_geo": [[lat, lon]…], …champs d'une remontée}}`. Le profil
  est relevé sur le relief de la station ; un pylône à plus de 12 m de l'axe est refusé. `axe_geo` (`[[lat, lon]…]`) :
  virages d'un téléski, de l'aval vers l'amont (ses pylônes se donnent alors par distance, `lignes.<clé>.pylones_carte`).
- `pistes_anciennes` → pistes disparues, tracées d'après une photo d'époque : liste de `{"nom", "couleur" (0 à 3), "avec":
  clé de la remontée d'époque, "source", "points": [[lat, lon, "vu" ou "estime"]…]}` du haut vers le bas. Damées, sans
  arbres sur leur largeur, bords bruns en tirets sur la carte ; absentes si la remontée `avec` n'est pas posée.
- `cables` → par clé de ligne, `{"porteurs": 1, "cavaliers": false}` pour un téléphérique à un seul porteur par voie
  et sans cavaliers (par défaut : deux porteurs, des cavaliers). Aussi : `tracteurs` (2 : deux câbles tracteurs par voie), `voie` (écart des deux voies, m),
  `chariot` (`"rouge"` ou `"gris"`), `pylones` (`"sombres"` : treillis peint foncé) et `fut_pylone`
  (`[côté en tête, fruit]` : fût effilé dans le sens de la ligne, en mètres et mètres par mètre de hauteur).
  `style_gare` (3S seulement : `"beton_verre"`, `"lames_bois"`, `"solaire"`, `"voute_bois"` ou `"halle_verre"` ; sans
  réglage, chalet en bas et volume sombre en haut) : allure des deux gares, dessinée dans `Habillage3S`.
  `gare_batie` (`"amont"`, `"aval"` ou `"les_deux"`) : la gare est dessinée par un édifice de la station, le moteur
  n'y pose que le quai (pas de bâtiment générique en doublon ; sur une boucle, la poulie seule).
  `renvoi_tracteur_aval`, `renvoi_tracteur_amont` (m, depuis le quai, téléphérique va-et-vient) : hauteur où file le
  tracteur après sa poulie de renvoi derrière le quai ; plus haut que le câble, il MONTE vers une machinerie à l'étage
  (sans réglage : il plonge sous le quai). `motrice_amont` (faux : poulie motrice du tracteur en gare aval ; par défaut en gare amont). La machinerie elle-même est faite de pièces d'édifice `poulie` (roue,
  disque ou arbre : centre `c`, `axe`, rayon `r`, `r_cable`, `rapport` signé, `ligne`, `cote`) et `contrepoids`
  (`c`, `r`, `h`, `ligne`, `brin` porteur ou tracteur, `cote`, `gain`, `course`, `haut`) : elles tournent à
  ω = rapport · v / r_cable, v vitesse du câble de la ligne, et suivent la longueur de câble que la ligne appelle
  (`moteur_cimes/machinerie_gare.gd` ; exemple : `outils/complements/batisseurs/machinerie_plan_aiguille.py` ; contrôle :
  `banc_machinerie.gd`).
  Gares de téléphérique à un porteur bâties en édifices, machinerie comprise : `outils/complements/batisseurs/gares_sancy.py`
  (quatre gares, tommes d'ancrage, abri des poulies de renvoi ; il ne réécrit pas le complément, il n'y remplace que ses
  propres édifices et matières).
  Télécabine pulsée à deux gares bâties de la même façon : `batisseurs/gares_charlannes.py` (`quai_bati` et `gare_batie` :
  `"les_deux"`). Banc : `moteur/cimes/banc_trajet_pulse.gd` (à pied du dehors à la cabine, trajet, sortie, et retour).
  `arche_accueil` (faux : pas d'arche aux entrées de cette télécabine, d'après photos ; sans réglage, l'arche est là).
  `arrivee_pente` (`"amont"`, `"aval"` ou `"les_deux"`, téléphérique va-et-vient) : gare en porte-à-faux sur le vide —
  le porteur garde jusqu'à son ancrage (4 m derrière la cabine à quai) la pente qu'il a au nez, sans sabot cintré ; la
  cabine s'arrête au nez, plancher au niveau du quai ; quais de béton sur consoles de part et d'autre des baies,
  débordant de 4 m au-dessus du vide, rien sous les baies, garde-corps et portillons (cotes ESTIMÉES). Le rocher d'un
  édifice doit être creusé sous la pente de la cabine (Aiguille du Midi : `batisseurs/aiguille_du_midi.py`).
  Banc : `moteur/cimes/banc_porte_a_faux.gd` (chariot dans la pente, caisse hors du décor solide, tracteur libre).
  `quai_amont` (altitude, m) : quai de la gare amont à cette altitude, quand la gare est bâtie par un édifice hors du
  relief affiché (le moteur pose sinon la gare sur le relief au bout de la ligne : 40 m sous la gare de l'Aiguille du
  Midi avec le relief à 25 m). `lignes.<clé>.altitude_amont` ne change que le profil du relevé, pas celui du jeu.
  `version` (`{"groupe": "perdrix", "nom": "PERDRIX : FUNITEL 2008", "defaut": true}`) : plusieurs versions d'une
  remontée au même endroit (l'ancienne, déclarée dans `lignes_ajoutees`, et l'actuelle) ; une seule est posée, au
  choix du joueur (bouton REMONTÉES D'ÉPOQUE, pris en compte à la relance ; essais : `--version=<clé>`). `nom_en` : nom
  anglais. Remontée disparue sans remplaçante : seule dans son groupe, avec `sans` (et `sans_en`), le nom du choix qui ne
  la pose pas. Page web : `cuire_web.gd` y met d'avance chaque choix (16 au plus).
  `pulse` (`{"groupe": 3, "trains": 12, "ecart": 3, "arret": 10, "lent": 2}`) : marche pulsée, quelle que soit la
  famille du relevé — petites cabines à pince fixe en trains de `groupe` (écart `ecart` m) répartis sur la boucle ; le
  câble s'arrête `arret` s quand un train est en gare et roule à `lent` m/s quand une cabine passe sur un pylône.
  Un porteur lisse par voie passe 0,55 m au-dessus du tracteur (ESTIMÉ) ; chaque cabine y roule par un chariot à deux galets,
  pince fixe serrée sur le tracteur juste sous eux, bras droit jusqu'au toit, caisse réduite à 4 places.
  `fleche_tracteur` (`[écart des trains, flèche du tracteur, flèche du porteur]`, m, publiés) : le tracteur, moins tendu,
  pend entre deux pinces de 8·(f_t − f_p)/écart² en plus (Panoramic : `[825, 36, 19]`, rapport BEA-TT 2016-007).
  `piques` (`{"PULSE": [[fr, en], …], "ARRET": …, "RESTE": …, "ARRIVEE": …, "ARRIVEE_BAS": …}`) : piques propres à la ligne,
  tirées six fois sur dix avec les communes ; `PULSE` sort quand le train du joueur s'arrête en ligne (marche pulsée).
  Petite cabine : 4 places, deux banquettes de 2 dans la caisse réduite (occupants contrôlés par `banc_modele.gd
  --modele=cabine_pulse --passagers`). Le joueur voit pourquoi tout s'arrête : ligne d'état « départ dans N s »,
  « arrêt en ligne… reprise dans N s », et à pied près d'une gare « prochain train à quai dans N s » (dernier trajet mesuré).
  Banc : `moteur/cimes/banc_pulse.gd [--a-bord]` ; chariot seul : `banc_modele.gd --modele=cabine_pulse`.
- `cables.<clé>.tracteur` (téléphérique va-et-vient) : `{"diametre": mm, "tension": kN, "rouleaux": [[d, h], …]}` — tracteur
  libre, peu tendu, sans cavaliers : il pend en chaînette (a = H/w, w = 0,0039·d²·g) entre poulies des gares, galets des
  pylônes, chariot et rouleaux au sol (appui seulement s'il passerait dessous), retracé quand la cabine avance. Tension
  inconnue : la plus faible qui le garde hors du sol sur le profil (`outils/calculs/tracteur_libre.sage`), marquée ESTIMÉ.
  `pylones_batis` (`[0, …]`, rangs des pylônes) : supports dessinés par un édifice, le pylône générique ne se voit pas ;
  `alt_cables` (`[[rang, altitude], …]`) : altitude publiée du câble au pylône (prime sur la hauteur estimée).
  Appui qui n'est pas un pylône droit (câbles tendus entre deux rochers), même écriture par rang : `denivele_voies` (voie de
  gauche au-dessus de celle de droite, vues vers l'amont, m), `largeurs_voie` (écart des voies à cet appui),
  `decalages_voies` (la voie de droite porte plus loin vers l'amont), `sabots_batis` (longueur du sabot dessiné par
  l'édifice, que le câble suit). Contrôle et relevé du câble : `cimes/banc_appui_penche.gd`.
  Rangé dans la même annexe que les livrées.
- `gares_decalees` → `{"reculs_amont": {clé: m}, "avances_aval": {clé: m}}` (0 à 80 m) : la gare recule (amont) ou
  avance (aval) sur l'axe de sa ligne, quand deux gares voisines se chevauchent sur la carte (Lognan : arrivée de la
  télécabine et départ du 3S à 31 m). Rangé dans `RELEVE/moteur/gares.json`.
- `paliers` → `[[[[clé, aval?, arrière m, devant?], …], altitude, marge latérale m, raccord m], …]` : gares voisines posées
  sur un même plat, à l'altitude donnée (même fichier). Le plat suit les emprises : une gare qu'on avance ou recule ensuite
  l'emporte avec elle (Pavillon du Mont Fréty : la sortie de la gare voisine restait à 6 m du sol) — allonger d'autant son
  `arrière`, et contrôler par `banc_station.gd --lignes=` la dépose aux deux gares.
- `decoupes` → `{clé: [[lat, lon], …]}` : ligne coupée en tronçons droits à ses gares intermédiaires (clés `clé_1`, `clé_2`…).
  `troncons` → `[[clé du bas, clé du haut], …]` : tronçons d'une même ligne, les véhicules traversent la gare
  intermédiaire (on y descend à la demande) ; troisième élément `"arret"` (arrêt réel, on y monte aussi) ou `"angle"`
  (gare d'angle, ni montée ni descente). Les tronçons s'enchaînent gare amont → gare aval du suivant : un tronçon que
  la carte a dessiné dans l'autre sens (ligne qui redescend avant de remonter : Matterhorn Express de Schwarzsee à
  Furgg) se retourne par `lignes.<clé>.inverse: true`. Contrôle : `banc_station.gd --lignes=CLÉ_DU_BAS`, `banc_arret.gd
  --ligne=CLÉ`. Gares l'une sur l'autre : `python outils/chevauchement_gares.py LOG RELEVE` sur la sortie de
  `banc_altitude_gares.gd`.
- `doublons` → `{clé retirée: clé gardée}` : remontée relevée deux fois (deux voies de la carte sur le même tracé) ; la
  ligne n'est retirée du relevé que si ses deux gares sont à moins de 15 m de celles de la ligne gardée.
- `lignes` → par clé de ligne, `altitude_amont` (et `sur`, longueur de la rampe) : pose la gare d'arrivée à son altitude
  vraie quand le relief de la station l'écrase (gare taillée dans une paroi). La fin du profil est relevée en rampe.
  `pylones_carte` (`[d, …]`, m depuis la gare aval) : pylônes de la carte gardés à la place de ceux que le relevé a
  posés à pas régulier d'après le nombre d'une fiche (carte moins fournie que la fiche) — seulement si les galets sont
  ceux par défaut ; le moteur en intercale un, ESTIMÉ, là où le câble passerait sous la garde.
  `balanciers` (`[[montée, descente], …]`, un par pylône du relevé, chacun `[[nombre, "S" | "C"], …]`) : galets d'une
  fiche qui compte plus de pylônes que la carte (pylônes de gare non cartographiés), posés dans l'ordre sur ceux du relevé.

Les cotes non publiées sont **estimées** d'après photos ; le fichier de compléments cite ses sources. Cabines, sièges et
gares portent les logos qu'ils ont en vrai : relevé dans `outils/logos_remontees.json` (photo qui fait preuve, emplacement, largeur ;
`douteux` : relevé mais pas posé), dessins dans `outils/logos/dessins.py`, images par `outils/logos/fabriquer.py`. Un logo est
toujours redessiné, jamais copié d'une photo. Pour voir un modèle sans lancer le jeu (3 s par image) :
`godot --rendering-driver opengl3 --path moteur -s cimes/banc_modele.gd -- SORTIE.png --modele=rame|voie|edifice|cabine [--teinte=LIVRÉE] [--tour=DEGRÉS]
--annexe=RELEVE/moteur/trains.json [--ligne=N] [--s=ABSCISSE] --vue=AZIMUT,SITE,DISTANCE --vise=X,Y,Z`.

## Fiches des remontées

`outils/fiches_remontees.py` lit une copie locale de reportages (pages à « champ : valeur »), en tire une fiche
chiffrée par remontée, puis la rapproche des remontées du relevé par le nom et le genre :

    python outils/fiches_remontees.py extraire fiches/brut.json COPIE [COPIE …]
    python outils/fiches_remontees.py fiches fiches/brut.json fiches/fiches.json
    python outils/fiches_remontees.py poser fiches/fiches.json releves/ma-station --domaine "Nom du domaine"

`poser` remplace les valeurs estimées du relevé (vitesse, débit, espacement, année, constructeur, sens de
montée, câble) et traite les pylônes ainsi :

- positions relevées sur la carte et même nombre que la fiche : positions gardées, balanciers de la fiche
  (« 8S/6S » : 8 galets en support à la montée, 6 à la descente ; « C » compression) ;
- positions absentes ou très incomplètes (moins de 7 sur 10) : pylônes **posés par la règle** — portées
  régulières, corrigées par le terrain : un support sur une bosse, une compression dans un creux, dans l'ordre
  de la fiche. Ils restent marqués estimés : mesurée sur 13 remontées aux pylônes connus, la règle
  se trompe de 41 m en moyenne (un pas régulier : 45 m), soit une demi-portée ;
- un à trois pylônes de moins que la fiche (télésièges, télécabines) : positions relevées gardées, et au plus
  deux pylônes ajoutés **seulement là où la ligne en manque** — dans la portée où un câble tendu en ligne droite
  passe le plus sous la garde, à 40 m au moins de tout autre appui (`pylones_ajoutes` dans la ligne, ESTIMÉ) ;
  jamais pour un téléphérique ;
- nombres différents sans être très incomplets : positions relevées gardées, écart signalé.

Débit, vitesse, nombre de véhicules et espacement sont aussi cherchés dans le corps du texte quand la page ne les
donne pas en cases : unité obligatoire, bornes par genre, seule la fiche de l'appareil du titre ; au moindre doute rien
n'est pris (`doutes` de la fiche), et une valeur déjà lue n'est jamais remplacée (`desaccords`). Pour les reporter dans
un relevé **déjà complété**, sans toucher à ses pylônes ni à ses gares, et sans jamais baisser une vitesse :

    python outils/fiches_remontees.py debits fiches/fiches.json releves/ma-station --domaine "Nom du domaine" [--ecrire]

La commande liste aussi les lignes dont le nombre de véhicules s'écarte de plus de 25 % de celui du reportage.

Hauteurs et balanciers : une ligne déduite d'une carte ne connaît ni la hauteur de ses pylônes ni leurs galets.
Le jeu les calcule au chargement d'après le canevas de son type (`outils/canevas_remontees.json` : survol,
garde sous les skis, hauteurs, déviation par galet, avec leurs sources) — têtes réglées ensemble pour une ligne
lisse, sous les skis 2,5 m au moins, pylônes le plus bas possible, galets comptés d'après l'angle, support ou
compression d'après la courbure. Les balanciers donnés par une fiche pylône par pylône restent tels quels.
Contrôle, ligne par ligne :

    godot --headless --fixed-fps 60 --path moteur -s cimes/banc_audit_pylones.gd -- --mode=normal --station=X.cimes [--lignes=a,b] [--strict]

`--strict` : le banc échoue si un véhicule chargé et balancé passe sous la garde, touche un bâtiment ou une autre ligne, ou si un
pylône est à la hauteur maximale de son type sans hauteur mesurée ni raison écrite (`cables.<clé>.raison_plafond`). Arbres :
`banc_degagement`. Ligne dont les pylônes ont été relevés (photo, laser) : `cables.<clé>` = `{"pylones_bas": true, "masse_vehicule": kg,
"tension_cable": N par brin}` ; le jeu tient alors les hauteurs mesurées à 0,5 m près et pose les autres au plus bas, au lieu de
chercher la ligne la plus lisse.

Relever d'un coup les télésièges et télécabines d'une station au laser (France, Suisse) — places, hauteurs, voie, avec source,
incertitude et confiance ; sous le seuil, rien n'est proposé et la ligne est listée :

    python outils/releve_pylones_laser.py lire RELEVE_COMPLETE --fiches target/fiches/fiches.json --complement outils/complements/X.json --sortie p.json --figure DOSSIER
    python outils/releve_pylones_laser.py appliquer p.json outils/complements/X.json --sortie ESSAI/X.json
    python outils/releve_pylones_laser.py bas RELEVE_COMPLETE outils/complements/X.json --lignes a,b --sortie ESSAI/X.json   # sans mesure sûre : au plus bas, voie et masse du type (ESTIMÉ)
    (paquet d'essai, banc_audit_pylones --strict, puis `ceder p.json JOURNAL` et recommencer tant qu'il relève une hauteur)

`ceder` relève un pylône mesuré là où le relief du jeu (maille de 25 m) monte plus que le terrain ; la mesure reste dans `sources`.

Une longueur de fiche à plus de 20 % de celle du relevé est signalée « douteuse » (tracé de la carte coupé, ou
autre appareil du même nom). La copie n'est que lue ; les fichiers de fiches restent hors du dépôt.

## Pylônes réels (nombre, position, hauteur)

Dans l'ordre de confiance :

1. **Suisse** — `python outils/pylones_suisse.py RELEVE --ecrire` : registre fédéral des obstacles à la navigation
   aérienne (geo.admin.ch). Il donne les appuis de chaque installation à câble et leur hauteur ; les hauteurs vont
   dans `RELEVE/geometrie_registre.json`, que l'import lit. Un monocâble dont le registre ne connaît que les grands
   pylônes garde ses positions de la carte.
2. **Carte** (OpenStreetMap) : pylônes relevés un par un, sans hauteur.
3. **Fiche de la remontée** (`outils/fiches_remontees.py`) : nombre de pylônes, répartis sur le profil.
4. **À défaut**, estimation, marquée comme telle dans le champ `estime` : pas régulier pour les monocâbles ;
   grandes portées pour les téléphériques et tricâbles (`outils/portees.py` : un pylône seulement là où le terrain
   l'impose, aucun au-dessus d'un vallon ou d'un glacier creux).

Refaire ensuite le paquet (`cimes importer …`).

## Audit des remontées

`python outils/corriger_remontees.py RELEVE [--ecrire]` relit chaque ligne : genre (télésiège débrayable noté fixe, et
l'inverse), vitesse hors des bornes du genre, télécabine de 20 places et plus (tricâble), téléski à plusieurs places.
Il liste aussi ce qu'il ne sait pas corriger : portées de plus de 330 m sur un monocâble, pylônes de position estimée.
À lancer avant `pylones_suisse.py` (un changement de genre change la clé de la ligne), puis refaire le paquet.

## Courses de compétition

Une station porte ses courses dans `RELEVE/moteur/courses.json` : tracés (piste de la carte, altitudes de départ et
d'arrivée, discipline) et résultats réels. `python outils/courses_fis.py lister PAGES` montre les pages de résultats
enregistrées (rN.html) ; la clé « courses » de `outils/complements/STATION.json` choisit lesquelles vont sur quelle
piste ; `python outils/courses_fis.py poser PAGES outils/complements/STATION.json RELEVE` écrit le fichier. Deux tracés
sur la même piste alternent un jour sur deux (« jour » 0 ou 1). Sans ce fichier, la station n'a pas de course.
Si les pistes ne s'enchaînent pas par leur nom (tronçons sans nom, homonymes), la course donne ses « troncons » :
`[["nom", [x, z] du début], …]` de haut en bas, et l'outil pose l'axe dans le fichier. « entrainement » : vrai pour
accepter des entraînements officiels quand la course n'a jamais été disputée.

## Itinéraires de haute montagne (étape obligatoire, automatique)

`outils/releve_station.py` la fait seul à la fin du relevé (`outils/haute_montagne.py`, relançable :
`haute_montagne.py RELEVE`, ou `haute_montagne.py moteur` pour la station rangée dans le moteur). Elle cherche les
itinéraires de ski de randonnée, les descentes hors-piste et les traversées de glacier, puis écrit :

- les tracés de couleur 5 dans `RELEVE/moteur/pistes.json`, et les contours des glaciers dans `moteur/glaciers.json` ;
- `RELEVE/haute_montagne.bilan` : chaque tracé (source, longueur, mètres ESTIMÉS, lieu d'arrivée) et ce qui manque ;
- `outils/haute_montagne_bilans.json` : les nombres, dans le dépôt.

`completer_station.py` refuse un relevé sans ce bilan et `tests/test_haute_montagne.py` refuse une station sans ligne
dans `haute_montagne_bilans.json`. Zéro tracé n'est admis que si le bilan dit « cherché, rien trouvé ».

### Classiques absentes des bases ouvertes

OpenStreetMap et swisstopo n'ont pas toutes les grandes classiques. Étape à faire pour chaque station :

1. Lister les classiques connues dans l'emprise du relief et retirer celles que le bilan a déjà, par leur nom.
2. Lire des descriptions publiées pour les seuls faits (ordre des lieux de passage, altitudes, orientation). Ne recopier
   ni texte ni trace ; jamais Google, Bing, Apple, Strava, ni un site qui refuse la lecture automatique.
3. Écrire chaque classique dans `outils/complements/donnees/classiques_haute_montagne.json` : `nom`, `depart`
   (« remontée : … » ou « montée à peaux … »), `passages` (`[lieu, lat, lon, source]`, source « IGN », « OSM » ou « relief »,
   suivi de « , sommet » pour viser le point le plus haut), `raide` (pente permise, degrés), `manque` (rappel, rimaye…).
   Lieu introuvable ou descriptions contradictoires : `{"nom", "impossible": pourquoi}`, aucun tracé.
4. `outils/classiques_haute_montagne.py STATION --osm-chemins F --osm-forets F` cherche la ligne skiable entre les lieux
   sur le relief IGN à 10 m et écrit `trace` et `troncons` (pente, confiance). Regarder chaque ligne sur la carte des pentes :
   un nom de lieu peut tomber sur un homonyme ou au-dessus du passage.
5. Relancer `haute_montagne.py` : les tracés entrent avec « (tracé estimé) » dans leur nom et comptent tout entiers ESTIMÉS.
6. Skier chacun avec `cimes/banc_ski_itineraire.gd --trajet` et noter le résultat dans `essai` : « skiée de bout en bout »,
   avec l'écart vrai au tracé s'il dépasse 100 m. Le mesurer sur la trajectoire (ligne `TRAJET`), pas sur l'écart du
   banc, qui n'est pris que près de l'endroit où il croit être. Vérifier que le skieur passe à chaque lieu de `passages`,
   surtout celui qui donne son nom à la course. Un tracé qui échoue est corrigé ou retiré avec sa raison
   (`impossible`) ; « pas encore skiée » ne se publie pas, `tests/test_haute_montagne.py` le refuse.

   Ce qui a fait échouer des tracés, à regarder dès l'écriture :
   - départ sur le fil d'une arête, au bord d'une barre ou du mauvais côté d'un col : le poser 50 à 100 m plus loin, sur la
     neige (le départ à 40 m du bout du câble est automatique) ; ne pas couper le départ d'une remontée ;
   - couloir : le plus court chemin traverse la face en biais ; donner le haut, le milieu et le bas du creux, lus sur le
     relief, pour que la ligne suive le couloir ;
   - arrivée : un vrai bas (remontée, route, hameau), sans remonter de plus de 60 m après le point le plus bas ;
   - course faite surtout de montées ou de rappels : ne tracer que sa descente, sous le nom de cette descente.

   Barre réelle : panneau DANGER et note, on n'aplanit pas le relief.

**Sources permises** : OpenStreetMap (`piste:type=skitour`, descentes `freeride` sans numéro, relations `route=piste` et
`route=ski` ; ODbL) ; « Itinéraires à ski » de swisstopo (données ouvertes, « © swisstopo » ajouté aux crédits), en
Suisse et sur ses bords, **seulement** les tracés de swisstopo et du Club alpin suisse (`source = swisstopo_sac`) : la
couche en contient d'autres, de tiers, écartées par prudence. **Interdits** : Strava, Google,
Bing, Apple, traces GPS privées, topo-guides, sites protégés, SCAN 25 de l'IGN (licence fermée). Un grand classique
absent de ces sources n'est pas tracé de mémoire : étape « Classiques absentes des bases ouvertes » ci-dessous.

| Jeu de tracés | Adresse | Conditions (relues le 27/12/2026) |
|---|---|---|
| OpenStreetMap | service Overpass | ODbL 1.0 : « © les contributeurs d'OpenStreetMap », base dérivée sous la même licence |
| `ch.swisstopo-karto.skitouren` | `data.geo.admin.ch`, `skitouren_2056.gpkg.zip` | <https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices> (page donnée par la fiche de la couche, lien `ogd-conditions`) : usage, diffusion, transformation et usage commercial permis ; source obligatoire, « © swisstopo » |

**Règles** : un itinéraire nommé est gardé entier, même là où il en suit un autre ; un tracé sans nom n'est gardé que là
où il est nouveau (300 m au moins). Trous de moins de 150 m comblés entre tronçons du même nom ; parois (plus de 52° sur
30 m) contournées ou coupées ; bas prolongé jusqu'à une remontée, une piste, un refuge, une route ou un autre itinéraire
(ligne droite à moins de 400 m, sinon chemin le moins raide du relief, 3 km au plus). Tout ce qui est ajouté compte dans
« ESTIMÉ ». Un tracé qui sort du relief s'arrête au dernier endroit d'où l'on peut repartir ; le relief n'est pas agrandi.

Dans le jeu : bouton ▲ de la carte des pistes (montrer ou cacher), légende, glaciers en bleu pâle ; un panneau orange
« NON SÉCURISÉ » seulement au départ depuis une remontée.
