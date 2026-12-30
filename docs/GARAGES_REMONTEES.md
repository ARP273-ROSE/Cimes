# Garages de véhicules : conception et emprises

Garages dessinés : haut de Tovière (Tignes, § 9) et Perdrix de 1974 (aile de gare). Ailleurs, un véhicule qui prend
l'aiguillage du garage disparaît encore. Ce document dit comment le montrer ; la liste donne le bâtiment réel de chaque gare.
Calcul du rangement : [FERMETURE_STATION.md](FERMETURE_STATION.md).

## 1. Ce qui existe

- `rangement_calcul.gd` dit, à chaque instant, quels véhicules sont au garage et par quel aiguillage ils y sont entrés.
- `gare_garage.gd` dessine déjà un garage dans une aile de gare (Perdrix de 1974). Dans le repère de l'aile : `voies(a)` rend les
  voies ([bout ouvert, buttoir], à la hauteur du rail), `places(a)` les places (Transform3D sur l'axe de la pince, z le long de la
  voie, tous les 2,15 m), `liaisons(a)` les rails de liaison et les aiguillages. C'est le modèle à reprendre, pas un second à écrire.
- Les cabines qu'il montre aujourd'hui (9 en bas, 7 en haut, clé « cabines » de la fiche) sont du décor : la clé passe à 0 quand le
  rangement pose les siennes, en un MultiMesh. La cabine d'essai de l'atelier occupe le fond de la quatrième voie du bas, côté
  halle : rien à ranger là.

## 2. Trois formes

| Forme | Dessin | Entrée |
|---|---|---|
| Accolé | emprise réelle du bâtiment, creuse, voies parallèles au grand côté | aiguillage dans la zone lente, à 6 m du freinage |
| Souterrain | seulement la trappe ou la rampe, et la salle dessous si un joueur y descend | le rail plonge dans la gare |
| Mixte | garage accolé pour la part connue, le reste dans le demi-tour | comme l'accolé |

## 3. Du câble à la place

1. À l'aiguillage, le véhicule quitte la boucle et suit une courbe (rayon 4 m au moins, ESTIMÉ) jusqu'à sa voie.
2. Il avance à la vitesse d'embarquement de la ligne, puis se pose tampon contre tampon : 2,15 m par cabine de 1974, sinon
   l'encombrement de la table `CABINES` de `rangement_ligne.gd`.
3. Les voies se remplissent l'une après l'autre ; à la remise en ligne, le dernier entré sort le premier, comme aujourd'hui.
4. Le trajet est du dessin seul : la dent du câble est libérée à l'aiguillage. Un retard d'affichage ne change donc ni le compte
   ni le réseau.

## 4. Places

Places d'une emprise = voies possibles × longueur utile ÷ encombrement, avec 0,5 m entre deux files et 4 m perdus aux bouts
(`capacite` dans `outils/rangement_vehicules.py`). Si l'emprise est trop petite, le surplus reste hors de vue (porte
fermée) : jamais de bâtiment inventé ni agrandi.

## 5. Joueur au garage

Tant qu'il n'est pas dessiné, la cabine du joueur reste à quai, portes ouvertes. Ensuite : elle entre 20 s après l'arrivée ;
« descendre » pose le joueur dans l'allée ; une porte de service, jamais verrouillée, donne sur le quai ; un véhicule s'arrête à
1,5 m d'un joueur à pied (20 s et 1,5 m : ESTIMÉ).

## 6. Coût

Véhicules rangés en un seul lot, dessinés à moins de 170 m et seulement si la porte ou les vitres sont en vue. Aucune lumière
ajoutée la nuit sur tablette. À mesurer avant et après, gare en vue.

## 7. Ordre conseillé

1. Perdrix (Sancy) : le garage et ses voies existent, il reste à y mener les cabines.
2. Un garage accolé à emprise sûre : la Flégère (Chamonix), gare du bas, aile de 30 × 10 m. Pas la Falaise (Sancy) : son
   garage est la gare prolongée sur poteaux, et l'emprise de 45 × 18 m retenue d'abord est un autre bâtiment.
3. Un souterrain, puis une gare intermédiaire (Pas du Lac).
4. Les autres, par la fabrique des gares, une fois celle-ci stable.

## 8. Emprises réelles

BD TOPO de l'IGN en France (licence ouverte Etalab 2.0), OpenStreetMap ailleurs (ODbL). « Places » : ce que l'emprise peut contenir.
« À loger » : véhicules du jeu pour cette gare ; « part » : une partie seulement, nombre inconnu. Un type ou un lieu non lu dans un
reportage est marqué ESTIMÉ. « Tronçon voisin » : le garage est sur un autre tronçon de la même ligne.

154 gares ont une emprise suffisante ou partagée, 43 une emprise trop petite, 19 n'en ont aucune dans les données ; 11 tronçons
vont au garage du voisin.

### jungfrau

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_eiger_express` | accole | aval | 137 × 45 |  | 41 | bâtiment partagé |
| `tcd10_fiesch_fiescheralp` | accole | amont | 71 × 22 | 208 | 53 | ESTIMÉ |
| `tcd10_mannlichenbahn` | accole | aval | 137 × 45 |  | 28 | bâtiment partagé |
| `tcd10_mannlichenbahn` | accole | amont | 66 × 27 | 240 | 28 |  |
| `tcd10_mannlichenbahn_2` | accole | aval | 66 × 27 | 240 | 27 |  |
| `tcd10_mannlichenbahn_2` | accole | amont | 38 × 20 | 91 | 27 |  |
| `tcd6_firstbahn` | accole | aval | 51 × 17 | 168 | 28 |  |
| `tcd6_firstbahn` | accole | amont | 34 × 10 | 60 | 28 |  |
| `tcd6_firstbahn_2` | accole | aval | 46 × 18 | 147 | 13 |  |
| `tcd6_firstbahn_2` | accole | amont | 79 × 20 | 312 | 13 |  |
| `tcd6_firstbahn_3` | accole | aval | 34 × 10 | 60 | 20 |  |
| `tcd6_firstbahn_3` | accole | amont | 46 × 18 | 147 | 20 |  |
| `tcd6_morel_ried_morel` | accole | amont | 58 × 14 | 168 | 16 | ESTIMÉ |
| `tcd6_ried_morel_riederalp` | accole | aval | 58 × 14 | 168 | 27 | ESTIMÉ |
| `tcd8_bettmeralp_bettmerhorn` | accole | aval | 30 × 18 | 84 | 39 |  |
| `tcd8_bettmeralp_bettmerhorn` | accole | amont | 81 × 15 | 175 | 39 |  |
| `tcd8_gondelbahn_blatten_chiematte` | accole | amont | 50 × 11 | 80 | 42 |  |
| `tsd4_blausee` | souterrain | intermediaire | aucune |  | 67 | à trouver |
| `tsd4_gummi` | accole | amont | 28 × 9 | 63 | 28 |  |
| `tsd4_hohfluh` | accole | aval | 26 × 13 | 64 | 61 |  |
| `tsd4_riggli` | souterrain | amont | 43 × 9 | 84 | 39 |  |
| `tsd4_schilt` | accole | aval | 22 × 10 | 39 | 118 | trop petit |
| `tsd4_winteregg` | accole | aval | 38 × 7 | 60 | 69 | trop petit ; ESTIMÉ |
| `tsd4_wurzenbord` | souterrain | aval | 35 × 8 | 44 | 64 | trop petit |
| `tsd6_bettmeralp_schonbiel` | souterrain | amont | 30 × 5 | 18 | 93 | trop petit |
| `tsd6_eigernordwand` | accole | aval | aucune |  | 64 | à trouver |
| `tsd6_gletscherbahn_moosfluh` | accole | aval | 40 × 9 | 64 | 70 | trop petit |
| `tsd6_honegg` | souterrain | aval | aucune |  | 68 | à trouver |
| `tsd6_sparrhorn` | accole | aval | 48 × 18 | 124 | 108 |  |
| `tsd6_talegga` | accole | aval | 71 × 25 | 282 | 55 |  |
| `tsd6_wixi` | accole | aval | 49 × 14 | 96 | 79 |  |
| `tsf4_arven` | accole | aval | 35 × 12 | 112 | 57 |  |
| `tsf4_flesch` | souterrain | aval | 71 × 26 | 480 | 102 |  |
| `tsf4_heimatt` | accole | aval | 26 × 11 | 60 | 48 |  |
| `tsf4_kelchbach` | accole | aval | aucune |  | 75 | à trouver |
| `tsf4_lauberhorn` | accole | aval | 57 × 13 | 188 | 60 |  |

### le-lioran

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `tsf4_plomb_du_cantal` | souterrain | amont | 23 × 4 | 17 | 72 | trop petit |

### les-3-vallees

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_funitel_peclet` | accole | aval | 76 × 18 | 90 | 34 |  |
| `3s_grand_fond` | mixte | aval | 44 × 9 | 14 | part |  |
| `tcd10_bruyeres_1` | accole | amont | 85 × 11 | 148 | 39 |  |
| `tcd10_bruyeres_2` | accole | aval | 85 × 11 | 148 | 51 |  |
| `tcd10_chenus` | accole | aval | aucune |  | 60 | à trouver |
| `tcd10_cote_brune` | accole | aval | 37 × 13 | 65 | 51 | ESTIMÉ |
| `tcd10_deux_lacs` | accole | aval | 43 × 9 | 45 | 60 | trop petit ; ESTIMÉ |
| `tcd10_face_nord` | accole | aval | aucune |  | 23 | à trouver |
| `tcd10_grangettes` | mixte | aval | 27 × 8 | 18 | 33 | trop petit |
| `tcd10_moraine` | accole | aval | 42 × 26 | 150 | 76 |  |
| `tcd10_plattieres` | accole | amont | 73 × 14 | 135 | 93 |  |
| `tcd10_pointe_de_la_masse` | souterrain | aval | 41 × 26 | 126 | 76 |  |
| `tcd10_praz` | accole | aval | aucune |  | 57 | à trouver |
| `tcd10_rhodos_1` | accole | tronçon voisin |  |  |  |  |
| `tcd10_rhodos_2` | accole | amont | 40 × 17 | 72 | 23 |  |
| `tcd10_telecabine_d_orelle` | accole | aval | 50 × 23 | 144 | 87 |  |
| `tcd10_telecabine_d_orelle_caron` | accole | aval | 53 × 16 | 114 | 16 |  |
| `tcd10_telecabine_d_orelle_caron` | accole | amont | 37 × 8 | 39 | 16 |  |
| `tcd12_la_tania` | accole | amont | 43 × 17 | 78 | 51 |  |
| `tcd6_ariondaz` | accole | amont | 57 × 18 | 161 | 100 |  |
| `tcd6_chalets` | accole | amont | 71 × 30 | 420 | 9 | ESTIMÉ |
| `tcd6_jardin_alpin_1` | accole | tronçon voisin |  |  |  |  |
| `tcd6_jardin_alpin_2` | accole | tronçon voisin |  |  |  |  |
| `tcd6_jardin_alpin_3` | accole | amont | 34 × 10 | 64 | 40 |  |
| `tcd6_olympe_1` | accole | tronçon voisin |  |  |  |  |
| `tcd6_olympe_2` | accole | amont | 50 × 28 | 276 | 45 |  |
| `tcd6_olympe_3` | accole | aval | 50 × 28 | 276 | 33 |  |
| `tcd8_cairn` | accole | aval | 61 × 34 | 338 | 44 |  |
| `tcd8_caron` | accole | aval | 61 × 34 | 338 | 45 |  |
| `tcd8_champagny` | accole | aval | 106 × 23 | 414 | 69 |  |
| `tcd8_mont_vallon` | accole | aval | 53 × 20 | 154 | 70 |  |
| `tcd8_pas_du_lac_1` | souterrain | amont | 70 × 20 | 232 | 63 |  |
| `tcd8_pas_du_lac_2` | souterrain | aval | 70 × 20 | 232 | 45 |  |
| `tcd8_roc_1` | accole | amont | 43 × 18 | 119 | 75 |  |
| `tcd8_saint_martin_1` | accole | amont | 36 × 20 | 98 | 50 |  |
| `tcd8_saulire_express_1` | souterrain | amont | 39 × 25 | 150 | 68 |  |
| `tcd8_saulire_express_2` | souterrain | aval | 39 × 25 | 150 | 68 |  |
| `tcd8_tougnete_1` | accole | amont | 82 × 14 | 246 | 56 |  |
| `tcd8_verdons` | souterrain | amont | 67 × 34 | 364 | 76 |  |
| `tcd8_vizelle` | souterrain | aval | 67 × 38 | 420 | 51 |  |
| `tsd6_foret` | accole | amont | 35 × 21 | 105 | 70 |  |
| `tsd6_legends` | souterrain | amont | 23 × 9 | 26 | 102 | trop petit |
| `tsd6_mont_de_la_chambre` | accole | amont | 34 × 6 | 21 | 110 | trop petit |
| `tsd6_moutiere` | accole | aval | 10 × 7 | 5 | 60 | trop petit |
| `tsd6_moutiere` | accole | amont | 24 × 5 | 18 | 60 | trop petit |
| `tsd6_roc_de_tougne` | accole | aval | aucune |  | 43 | à trouver |
| `tsd6_saint_martin_express` | accole | aval | 47 × 17 | 120 | 129 | trop petit |
| `tsd6_tougnete_2` | accole | aval | 82 × 16 | 220 | 81 |  |

### les-arcs-la-plagne

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_funiplagne_grande_rochette` | mixte | aval | 60 × 28 | 88 | 11 |  |
| `3s_funiplagne_grande_rochette` | mixte | amont | 36 × 13 | 18 | 11 |  |
| `tcd10_glaciers_1` | accole | amont | 61 × 6 | 44 | 36 |  |
| `tcd10_glaciers_2` | accole | aval | 61 × 6 | 44 | 36 |  |
| `tcd10_montalbert` | accole | amont | 50 × 22 | 144 | 71 |  |
| `tcd10_roche_de_mio_1` | accole | amont | 82 × 24 | 279 | 66 | ESTIMÉ |
| `tcd10_roche_de_mio_2` | accole | aval | 82 × 24 | 279 | 85 | ESTIMÉ |
| `tcd10_televillage` | accole | amont | 27 × 18 | 54 | 10 | ESTIMÉ |
| `tcd10_transarc_i` | accole | amont | 93 × 32 | 420 | 59 |  |
| `tcd10_transarc_ii` | accole | aval | 93 × 32 | 420 | 65 |  |
| `tcd10_vallandry` | souterrain | amont | 52 × 24 | 171 | 68 |  |
| `tcd10_villaroger` | mixte | amont | 18 × 10 | 15 | 39 | trop petit |
| `tcd12_lac_noir` | accole | aval | 36 × 2 | 0 | 43 | trop petit |
| `tcd6_belle_plagne` | accole | aval | 126 × 18 | 448 | 31 | ESTIMÉ |
| `tcd8_champagny` | accole | aval | 106 × 23 | 414 | 58 |  |
| `tcd8_varet` | souterrain | amont | 62 × 13 | 130 | 72 |  |
| `tcd8_villards` | mixte | amont | 29 × 12 | 44 | 26 |  |
| `tsd6_pre_saint_esprit` | accole | aval | 49 × 31 | 224 | 111 |  |

### oisans

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_jandri_i` | accole | amont | 87 × 46 | 224 | 29 |  |
| `3s_jandri_ii` | accole | aval | 87 × 46 | 224 | 20 |  |
| `3s_pic_blanc_1` | accole | amont | 73 × 27 | 104 | 22 |  |
| `3s_pic_blanc_2` | accole | aval | 73 × 27 | 104 | 29 |  |
| `tcd10_alpe_express` | accole | tronçon voisin |  |  |  |  |
| `tcd10_alpe_express_2` | accole | aval | 53 × 15 | 95 | 15 |  |
| `tcd10_eau_d_olle_express` | mixte | aval | 92 × 17 | 210 | 17 |  |
| `tcd10_eau_d_olle_express` | mixte | amont | 10 × 8 | 6 | 17 | trop petit |
| `tcd10_huez_express` | accole | amont | 53 × 18 | 114 | 14 |  |
| `tcd10_huez_express_2` | accole | tronçon voisin |  |  |  |  |
| `tcd10_poutran_2` | accole | aval | 51 × 13 | 72 | 44 |  |
| `tcd10_rif_nel_1` | accole | tronçon voisin |  |  |  |  |
| `tcd10_rif_nel_2` | accole | amont | aucune |  | 25 | à trouver |
| `tcd10_super_venosc` | mixte | aval | 90 × 23 | 272 | 14 |  |
| `tcd10_super_venosc` | mixte | amont | 18 × 12 | 20 | 14 |  |
| `tcd12_poutran_1` | accole | amont | 51 × 13 | 72 | 31 |  |
| `tcd12_tc_alpette` | accole | aval | 32 × 11 | 36 | 35 |  |
| `tcd6_marmottes_2` | accole | aval | 59 × 20 | 224 | 57 |  |
| `tcd6_vaujany_villette` | accole | amont | 36 × 14 | 102 | 37 |  |
| `tcd6_venosc` | accole | aval | 22 × 12 | 45 | 40 |  |
| `tcd6_villette_montfrais` | accole | aval | 36 × 14 | 102 | 34 |  |
| `tcd8_pierre_grosse` | accole | amont | 50 × 22 | 168 | 87 |  |
| `tsd6_belle_etoile` | souterrain | amont | 41 × 8 | 66 | 65 |  |
| `tsd6_clos_giraud` | accole | amont | 11 × 8 | 12 | 48 | trop petit |
| `tsd6_diable` | accole | aval | 49 × 18 | 164 | 84 |  |
| `tsd6_fee` | mixte | aval | 31 × 5 | 24 | part |  |
| `tsd6_jeux` | accole | amont | 37 × 15 | 60 | 73 | trop petit |
| `tsd6_marmottes_1` | accole | amont | 59 × 25 | 234 | 130 |  |
| `tsd6_vallee_blanche` | mixte | aval | 36 × 16 | 116 | 36 |  |
| `tsd6_vallee_blanche` | mixte | amont | 20 × 14 | 42 | 36 |  |
| `tsd8_signal` | accole | amont | 28 × 16 | 66 | 39 |  |
| `tsf4_signal` | accole | amont | 27 × 11 | 60 | 84 | trop petit |
| `tsf4_village_1800` | mixte | amont | 23 × 8 | 34 | part |  |

### portes-du-soleil

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `t3s_prodains_express_3s` | accole | aval | 64 × 25 | 84 | 15 |  |
| `tcd10_morgins_foilleuse` | accole | amont | 44 × 20 | 112 | 38 |  |
| `tcd10_pleney` | accole | amont | 31 × 25 | 90 | 52 |  |
| `tcd10_super_chatel` | accole | aval | 81 × 23 | 240 | 37 | ESTIMÉ |
| `tcd6_chavannes` | accole | amont | 24 × 7 | 30 | 36 | trop petit |
| `tcd6_essert` | accole | amont | 29 × 17 | 91 | 35 |  |
| `tcd6_grande_terche` | accole | aval | 37 × 11 | 68 | 43 |  |
| `tcd6_mont_chery` | accole | amont | 62 × 19 | 240 | 32 |  |
| `tcd6_panthiaz` | accole | amont | 34 × 11 | 60 | 66 | trop petit ; ESTIMÉ |
| `tcd6_super_morzine` | accole | aval | 15 × 12 | 25 | 61 | trop petit ; ESTIMÉ |
| `tcd9_ardent` | accole | aval | 38 × 8 | 39 | 42 | trop petit |
| `tsd4_mossettes` | accole | amont | 43 × 9 | 70 | 129 | trop petit |
| `tsd6_cases` | mixte | aval | 26 × 16 | 60 | 102 | trop petit |
| `tsd6_grand_paradis_1` | accole | aval | 34 × 14 | 81 | 40 |  |
| `tsd6_grand_paradis_2` | accole | tronçon voisin |  |  |  |  |
| `tsd6_pre_la_joux` | mixte | aval | 11 × 9 | 12 | part |  |
| `tsd6_ranfoilly_express` | mixte | aval | 32 × 10 | 48 | 98 | trop petit |

### sancy

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_perdrix` | accole | aval | 43 × 21 | 54 | 26 |  |
| `tcd6_perdrix` | accole | aval | 43 × 17 | 140 | 50 |  |
| `tcd6_perdrix` | accole | amont | 47 × 8 | 66 | 50 |  |
| `tsd4_falaise` | accole | aval |  |  | 57 | gare prolongée sur poteaux, pas de bâtiment |

### tignes-val-disere

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `olympique` | accole | aval | 51 × 28 | 72 | 9 |  |
| `olympique` | accole | amont | 46 × 17 | 40 | 9 |  |
| `tcd10_daille` | accole | amont | 44 × 31 | 176 | 51 |  |
| `tcd10_solaise` | souterrain | amont | 38 × 14 | 65 | 91 | trop petit |
| `tcd10_toviere` | souterrain | amont | 18 × 11 | 20 | 70 | trop petit |
| `tcd10_vallon_iseran` | souterrain | aval | 77 × 9 | 87 | 61 |  |
| `tcd8_brevieres` | accole | aval | 38 × 23 | 135 | 38 |  |
| `tsd4_lanches` | souterrain | aval | 86 × 45 | 1125 | 157 |  |
| `tsd4_vanoise` | accole | aval | aucune |  | 89 | à trouver |
| `tsd6_bollin` | mixte | amont | 43 × 8 | 70 | part |  |
| `tsd6_fresse` | mixte | aval | 43 × 8 | 70 | part |  |

### vallee-de-chamonix

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_3s_des_grands_montets` | accole | aval | 75 × 13 | 68 | 18 | ESTIMÉ |
| `tcd10_charamillon` | accole | amont | 54 × 14 | 100 | 38 |  |
| `tcd10_checrouit` | souterrain | aval | 50 × 8 | 72 | part |  |
| `tcd10_checrouit` | souterrain | amont | 95 × 17 | 329 | part |  |
| `tcd10_flegere` | accole | aval | 55 × 16 | 120 | 50 |  |
| `tcd10_maison_vieille` | accole | aval | 50 × 12 | 72 | 23 | ESTIMÉ |
| `tcd10_plan_joran` | accole | aval | 55 × 26 | 200 | 83 |  |
| `tcd10_planpraz` | souterrain | amont | 38 × 18 | 105 | 66 |  |
| `tcd10_tc_mer_de_glace` | accole | aval | 25 × 11 | 32 | 16 | ESTIMÉ |
| `tcd10_telecabine_de_lognan` | accole | amont | 75 × 13 | 140 | 41 | ESTIMÉ |
| `tcd16_bochard` | souterrain | aval | 43 × 6 | 24 | 49 | trop petit |
| `tcd8_dolonne` | souterrain | amont | 53 × 15 | 110 | 61 |  |
| `tcd8_prarion` | souterrain | amont | 52 × 15 | 126 | 61 |  |
| `tcd8_vallorcine` | accole | aval | 26 × 16 | 54 | 43 |  |
| `tsd4_aretu` | accole | aval | 29 × 17 | 115 | 104 |  |
| `tsd4_zerotta` | souterrain | aval | 20 × 14 | 56 | 94 | trop petit |
| `tsd6_col_cornu` | accole | aval | 42 × 7 | 34 | 79 | trop petit |
| `tsd6_index` | accole | aval | 41 × 8 | 33 | 78 | trop petit |
| `tsd6_la_herse` | souterrain | aval | 36 × 20 | 140 | 74 |  |
| `tsd6_pra_neyron` | souterrain | aval | aucune |  | 55 | à trouver |
| `tsf4_plan_de_la_gabba` | accole | amont | 21 × 9 | 45 | 60 | trop petit |
| `tsf4_tsd_tete_de_balme` | accole | aval | 12 × 5 | 7 | 115 | trop petit |

### zermatt-cervinia

| Remontée | Type | Gare | Emprise (m) | Places | À loger | À noter |
|---|---|---|---|---|---|---|
| `3s_matterhorn_glacier_ride_ii` | accole | aval | 23 × 8 | 6 | 5 |  |
| `3s_matterhorn_glacier_ride_ii` | accole | amont | 44 × 23 | 48 | 5 |  |
| `3s_trockener_steg_klein_matterhorn_glacier_` | accole | aval | 137 × 54 |  | 24 | bâtiment partagé |
| `tcd12_cime_bianche_laghi` | souterrain | aval | 114 × 24 | 312 | 59 |  |
| `tcd12_salette` | accole | aval | 24 × 23 | 56 | 54 |  |
| `tcd6_plan_maison` | souterrain | aval | 58 × 15 | 168 | 83 |  |
| `tcd8_kumme` | souterrain | tronçon voisin |  |  |  |  |
| `tcd8_kumme_2` | souterrain | amont | aucune |  | 32 | à trouver |
| `tcd8_matterhorn_express_1` | accole | aval | 68 × 16 | 174 | 32 |  |
| `tcd8_matterhorn_express_1` | accole | amont | 79 × 36 | 476 | 32 |  |
| `tcd8_matterhorn_express_2_1` | accole | aval | 79 × 36 | 476 | 51 |  |
| `tcd8_matterhorn_express_2_2` | accole | tronçon voisin |  |  |  |  |
| `tcd8_matterhorn_express_3` | accole | tronçon voisin |  |  |  |  |
| `tcd8_matterhorn_express_4` | accole | amont | 137 × 54 |  | 74 | bâtiment partagé |
| `tcd8_riffelberg_express_1` | accole | amont | 82 × 9 | 105 | 20 |  |
| `tcd8_riffelberg_express_2` | accole | aval | aucune |  | 64 | à trouver |
| `tsd4_alpe_mandria` | accole | aval | 17 × 8 | 22 | 108 | trop petit |
| `tsd4_bettaforca` | accole | aval | 22 × 3 | 16 | 129 | trop petit |
| `tsd4_bontadini` | accole | aval | 32 × 13 | 76 | 85 | trop petit |
| `tsd4_findelbahn_eja_breitenboden` | mixte | aval | 30 × 7 | 46 | part |  |
| `tsd4_findelbahn_eja_breitenboden` | mixte | amont | aucune |  | part | à trouver |
| `tsd4_findelbahn_eja_sunnegga` | mixte | amont | aucune |  | part | à trouver |
| `tsd4_fornet` | accole | aval | 29 × 15 | 72 | 71 |  |
| `tsd4_furgg_sandiger_boden` | accole | aval | 71 × 23 | 420 | 97 | ESTIMÉ |
| `tsd4_plan_maison` | accole | amont | 32 × 19 | 120 | 160 | trop petit |
| `tsd4_sant_anna_colle_betta` | accole | amont | 27 × 21 | 112 | 167 | trop petit |
| `tsd6_bec_carre` | accole | aval | 34 × 20 | 84 | 97 | trop petit |
| `tsd6_cretaz` | accole | amont | 51 × 20 | 165 | 87 |  |
| `tsd6_furggsattel_gletscherbahn` | accole | aval | 43 × 17 | 108 | 119 | trop petit |
| `tsd6_gran_sometta` | accole | amont | aucune |  | 58 | à trouver |
| `tsd6_hirli` | souterrain | aval | aucune |  | 71 | à trouver |
| `tsd6_hublot_express_gant_blauherd` | accole | amont | 23 × 11 | 34 | 36 | trop petit |
| `tsd6_pancheron` | souterrain | aval | aucune |  | 110 | à trouver |
| `tsd6_patrullarve` | accole | aval | 30 × 9 | 69 | 73 | trop petit |
| `tsd6_patrullarve` | accole | amont | 34 × 18 | 156 | 73 |  |
| `tsd6_sunnegga_blauherd` | souterrain | amont | 82 × 30 | 497 | 61 |  |
| `tsd8_gifthittli` | accole | amont | aucune |  | 75 | à trouver |

## 9. Haut de Tovière : ce qui sert de modèle

- `gare_enterree.gd` dessine la gare, le garage et le tracé ; `garage_rail.gd` fait rouler les véhicules sur le rail ; les données sont
  dans la table `GARAGES` de la station (`terrain`, `salle`, `garage`, `rangees`, `mur`…). Une version du jeu qui ne la connaît pas l'ignore.
- 82 places pour 74 cabines, six rangées en serpentin, une entrée et une sortie. Rangement en 16 min, réouverture en 14 min.
- Cabine du joueur : même trajet que les autres. Il peut rester assis et repartir, ou sortir à pied par la porte de service.
- Rangées, cabines en lot et chacune son numéro ; vides en sortant, on n'y monte qu'à quai.
- Quai : découpé au passage du rail, d'un seul tenant dès que la porte est fermée.
- ESTIMÉ : plan du garage, longueurs du mur de soutènement, vitesse sur le rail, trappes du quai.
- Règle des autres gares : l'emprise réelle doit loger le rail avec deux ouvertures au plus ; sinon rien n'est inventé, les véhicules
  restent visibles au contour, à quai ou sur le câble. Une source qui décrit le garage passe avant le calcul (`garage_trace.gd`).
- Banc : `cimes/banc_garages.gd` (`--cas=vide|joueur|pied|deux|ensemble`) ; images : `cimes/banc_vues_garage.gd`.
