# Audit des vitesses des remontées (21/12/2026)

558 remontées relevées, 59 plus rapides, 499 inchangées, **0 baisse**. Vitesses en m/s ; refait par `outils/vitesses_remontees.py`
(valeurs et planchers : `outils/remontees_actuelles.json`). L'espacement suit la vitesse, à débit gardé.

Causes corrigées : la moyenne longueur / durée de la carte prise pour la vitesse nominale ; la fiche d'un appareil remplacé posée sur
l'actuel (ses places, réécrites dans la ligne, faisaient ensuite refuser la bonne fiche).

Gardées, car leur fiche donne une vitesse nominale : débrayables de 4,0 à 4,6 (Mures Rouges, 3 Vallées, Tour, Dou des Lanches, Chanrossa,
Lindarets, Tronchey, Pionniers, Tête de Balme), Jardin Alpin (4,0), fixes à 2,0, Glacier des Bossons (1,25).

## Les 3 Vallées

| ligne | avant | après | source |
|---|---|---|---|
| tcd10_chenus | 3,75 | 6,0 | ESTIMÉ ; https://www.remontees-mecaniques.net/bdd/reportage-9453.html (appareil de 2025) donne 5,0 m/s mais 1698 m en 300 s, soit 5,66 de moyenne : 6,0 nominal, comme le Praz et les Grangettes. Cabines œuf de 4 places et débit de 1200 p/h gardés par choix (une cabine toutes les 12 s, comme avant) |
| tcd10_grangettes | 3,75 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-6960.html |
| tcd10_praz | 4,0 | 6,0 | https://poma.net/en/work/le-praz-gondola-lift |
| tcd6_ariondaz | 4,0 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-6460.html ; débit doublé d'après https://www.ski-planet.com/fr/actualites-ski/66/nouvelle-telecabine-a-courchevel-1650-moriond.html |
| tsd6_biollay | 5,0 | 5,5 | https://www.remontees-mecaniques.net/forums/index.php?showtopic=15252 |
| tsd6_boismint | 5,0 | 5,5 | https://www.remontees-mecaniques.net/bdd/reportage-6140.html |
| tsd6_combes | 4,5 | 5,5 | https://www.remontees-mecaniques.net/bdd/reportage-5742.html |
| tsd6_peyron | 2,3 | 5,25 | https://www.remontees-mecaniques.net/bdd/reportage-5607.html |
| tsd6_plantrey | 5,0 | 5,25 | https://www.remontees-mecaniques.net/bdd/reportage-6708.html |
| tsd6_saint_martin_express | 5,0 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-6303.html |

## Portes du Soleil

| ligne | avant | après | source |
|---|---|---|---|
| tcd10_pleney | 4,0 | 6,0 | https://www.lift-world.info/en/lifts/17163/datas.htm |
| tcd6_chavannes | 3,82 | 6,0 | ESTIMÉ (usage du type) |
| tcd6_mont_chery | 3,7 | 5,0 | ESTIMÉ (usage du type) |
| tk_cubore | 2,11 | 2,5 | ESTIMÉ (usage du type) |
| tk_hameau | 1,71 | 2,5 | ESTIMÉ (usage du type) |
| tk_marcheuson | 1,68 | 2,5 | ESTIMÉ (usage du type) |
| tk_vieux_chene | 1,78 | 2,5 | ESTIMÉ (usage du type) |
| tsd4_gabelou | 4,6 | 5,0 | ESTIMÉ ; https://www.remontees-mecaniques.net/bdd/reportage-5404.html donne 4,6 m/s mais 992 m en 180 s, soit 5,5 de moyenne |
| tsd4_mossettes | 4,1 | 5,0 | ESTIMÉ (usage du type) |
| tsd6_belvedere | 4,81 | 5,0 | ESTIMÉ (usage du type) |
| tsd6_bochasses | 4,39 | 5,0 | ESTIMÉ (usage du type) |
| tsd6_brochaux | 2,5 | 5,5 | https://www.remontees-mecaniques.net/bdd/reportage-5785.html |
| tsd6_charniaz_express | 4,74 | 5,0 | https://www.remontees-mecaniques.net/bdd/reportage-76.html |
| tsd6_conches | 5,0 | 5,5 | https://www.lift-world.info/fr/lifts/22104/datas.htm |
| tsd6_grand_conche | 4,25 | 5,0 | ESTIMÉ (usage du type) |
| tsd6_grand_paradis_1 | 4,39 | 5,0 | https://www.remontees-mecaniques.net/forums/index.php?showtopic=1335 |
| tsd6_grand_paradis_2 | 4,39 | 5,0 | https://www.remontees-mecaniques.net/forums/index.php?showtopic=1335 |
| tsd6_lac_intrets | 5,01 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-8570.html |
| tsd6_pierre_longue | 5,0 | 5,5 | https://www.remontees-mecaniques.net/bdd/reportage-6801.html |
| tsd6_proclou | 4,6 | 5,5 | https://www.remontees-mecaniques.net/bdd/reportage-5410.html ; débit de la carte |
| tsd6_ranfoilly_express | 5,0 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-6946.html |
| tsd8_crosets | 4,56 | 5,0 | https://www.remontees-mecaniques.net/bdd/reportage-2672.html ; débit de la carte |
| tsd8_rosta | 4,32 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-9344.html |
| tsf2_planeys | 2,04 | 2,3 | ESTIMÉ (usage du type) |
| tsf3_cubore | 2,09 | 2,3 | ESTIMÉ (usage du type) |
| tsf3_cubore_2 | 2,08 | 2,3 | ESTIMÉ (usage du type) |
| tsf3_fys | 1,8 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_chargeau | 1,64 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_chaux | 1,71 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_chavanette | 1,95 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_chery_nord | 2,17 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_croix | 2,09 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_crusaz | 2,02 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_la_pointe | 2,21 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_pauvre_conche | 1,96 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_pointe_de_l_au | 2,33 | 2,6 | https://www.remontees-mecaniques.net/bdd/reportage-9378.html |
| tsf4_pre_favre | 1,88 | 2,3 | ESTIMÉ (usage du type) |
| tsf4_tetes | 1,98 | 2,3 | ESTIMÉ (usage du type) |

## Praz-de-Lys Sommand

| ligne | avant | après | source |
|---|---|---|---|
| tsf4_col_de_sommand | 2,06 | 2,3 | ESTIMÉ (usage du type) |

## Zermatt-Cervinia

| ligne | avant | après | source |
|---|---|---|---|
| 3s_trockener_steg_klein_matterhorn_glacier_ | 6,92 | 7,5 | ESTIMÉ (usage du type) |
| tcd12_cime_bianche_laghi | 3,75 | 5,0 | ESTIMÉ ; appareil de 1988 d'après https://www.lift-world.info/fr/lifts/5014/datas.htm, de 2009 d'après https://www.remontees-mecaniques.net/bdd/reportage-932.html |
| tsd6_furggsattel_gletscherbahn | 4,7 | 5,0 | https://www.lift-world.info/en/lifts/514/datas.htm |
| tsd8_gifthittli | 5,0 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-9384.html |
| tsf2_eisfluh | 2,0 | 2,3 | ESTIMÉ (usage du type) |
| tsf2_lago_ciarcerio_belvedere_2 | 1,79 | 2,3 | ESTIMÉ (usage du type) |

## Vallée de Chamonix

| ligne | avant | après | source |
|---|---|---|---|
| 3s_3s_des_grands_montets | 6,54 | 7,5 | ESTIMÉ (usage du type) |
| tcd10_charamillon | 4,5 | 6,0 | https://www.remontees-mecaniques.net/bdd/reportage-8346.html (vitesse maximale) |
| tsf4_autannes | 3,0 | 4,5 | https://www.remontees-mecaniques.net/bdd/reportage-4274.html |
| tsf4_trappe | 2,25 | 2,3 | ESTIMÉ (usage du type) |
