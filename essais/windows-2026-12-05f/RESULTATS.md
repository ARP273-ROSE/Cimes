# Essai Windows n° 6 — 2026-12-05f : skieurs des pistes hors du champ

Zip SHA-256 5ad12c9257de3bede858a5e9b9a91a1467a75c38e705a59f19dac680a44d749f (conforme).
Machine : Ryzen 9 5900X, RTX 5070 Ti, écran 4K à 60 Hz, fenêtre 1600x900, cran 0/7.
Scène : Tignes le 15/02 à 11 h, au point d'arrivée (2108 m), skieur immobile pendant les mesures.

## A) Lanceur 3 : tour de vue

- **Méthode :** clic droit maintenu et souris glissée.
  - Tour lent : pas de 360 px en 0,5 s, environ 2 tours au total.
  - Tours rapides : 900 à 1500 px en 0,5 s, 4 fois.
  - Une capture juste après chaque pas (a), une autre environ 0,6 s plus tard (b). Planches l3_03 à l3_05.
  - Les pas de 180 px ne font pas tourner la vue : la vue reste bloquée après le premier pas.
- **Apparitions brusques au bord :** pas vues. Entre a et b, les skieurs présents se sont simplement déplacés de façon continue (zooms l3_06 et l3_07). Aucun skieur n'est absent sur a puis présent sur b au même endroit.
- **Skieurs figés puis qui sautent :** pas vus sur les paires a/b.
- **Ombres sans skieur :** aucune vue.
- **Limite :** une capture toutes les 0,6 s environ ne détecte pas un défaut qui durerait une ou deux images.
- **Seul point à vérifier :** sur la paire lente n° 6 (l3_06), un skieur en veste blanche à skis (a) semble remplacé par un surfeur en veste blanche presque au même endroit (b). Ce sont peut-être deux personnes différentes.
- **Du monde :** oui, des skieurs sur toutes les pentes visibles, jusqu'au loin, et des sièges chargés (l3_02, l3_08).

## Mesures : MESURE d'une minute, skieur immobile

Les mesures 3 et 4 « face à la gare » sont prises dans la même vue (vue d'arrivée, souris non touchée). Ce sont elles qu'il faut comparer.

| | L3 face à la piste (l3_08) | **L3 face à la gare** (l3_11) | **L4 face à la gare** (l4_01) |
|---|---|---|---|
| images | 3600 en 60,0 s | 3600 en 60,0 s | 3600 en 60,0 s |
| image moy / p99 / max (ms) | 16,67 / 19,21 / 20,3 | 16,67 / 19,22 / 20,6 | 16,67 / 18,98 / 22,1 |
| principal moy / p99 / max (ms) | 6,04 / 8,03 / 9,3 | 5,85 / 7,93 / 10,7 | 6,69 / 8,69 / 11,4 |
| rendu p99 / gpu p99 (ms) | 2,03 / 1,56 | 1,57 / 1,48 | 1,73 / 1,53 |
| appels de dessin (médiane) | 1986 | 1736 | 1962 |
| objets (médiane) | 2856 | 2067 | 2289 |
| **skieurs_pistes** (ms par image) | 2,96 | **2,81** | **3,71** |

- Aucune ligne « [Pic] » dans les trois journaux.
- Les 4 erreurs `vertex_array.is_empty()` habituelles apparaissent au chargement.
- **Écart dans la même vue :** sur le fil principal, skieurs_pistes passe de 3,71 à 2,81 ms (−0,9 ms, environ −24 %), la moyenne de 6,69 à 5,85 ms et le p99 de 8,69 à 7,93 ms. On compte aussi 226 appels de dessin de moins.
- L'image reste à 60 i/s dans les trois cas : la synchronisation verticale masque l'écart.

## C) Gare avec file, vue de près
Je me suis déplacé par la carte au TSD6 du Bollin, puis je suis entré à pied sous la gare (piste « Henri (bleue) »).
- l3_09 : sièges qui partent chargés, avec un skieur qui passe tout près.
- l3_10 : des skieurs attendent sur la ligne d'embarquement pendant qu'un siège arrive, et d'autres sont assis sur un siège à l'intérieur de la gare.
- Je n'ai pas trouvé de file d'attente au sens d'un couloir avec des portillons.

## Divers
- **Bandeau heure/météo :** il descend d'environ 30 px quand l'infobulle d'un bouton est affichée (souris sur MESURE) et remonte ensuite. Comparer l3_01 ou l3_11 (avec l'infobulle) et l3_02 (sans).
- **Lisibilité de jour :** le bandeau en texte blanc fin est peu lisible sur la neige et le ciel clairs.

Les relevés ont été envoyés au NAS (réponse 200). Les chemins personnels des journaux sont remplacés par <dossier>.