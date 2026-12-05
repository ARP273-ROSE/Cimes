# Essai Windows 9 — 2026-12-05 (lanceur « 3 - Tignes de jour »)

Zip vérifié : SHA-256 commence par 52fc6f5f68b9b6e2. Fenêtre 1600x900. Journal : 0 ligne ERROR, une seule [Gel3D] (image de 1,5 s au premier téléport, pipelines compilés).

## A) Carte / téléports
- **Gare amont du funiculaire** : OK. Le skieur arrive debout entre deux tables, plus dans une table (A1). Marche libre non testée systématiquement ; les rotations de caméra sur place n'ont rien bloqué.
- **Téléphérique de la Grande Motte** (clic sur son point, collé au carré jaune 2) : OK, « Au pied de : Téléphérique de la Grande Motte » (A2), pas le funiculaire.
- **Près de la gare aval** : OK, ne renvoie jamais au funiculaire.
  - Un clic visé sur le point des Lanches a donné « Au pied de : TSD6 du Bollin » (A3). Les étiquettes Lanches/Bollin/Tichot se chevauchent et leurs points sont très proches à l'échelle 500 m : le clic est ambigu, ce n'est peut-être pas un bug.
  - Un clic visé sur le Tichot a donné « TSD6 des Tufs » (A4), même remarque.
- **Carte, à noter** :
  - la molette zoome autour du curseur et décentre la carte ;
  - un glisser gauche déplace la carte (le sens m'a semblé inversé) ;
  - le bouton ◎ de recentrage, apparu ensuite, fonctionne.

## B) SE HISSER
- Rafale de 20 s (B2), avec Z maintenu et des rotations de 100 px : plus de 4 s le long de la paroi vitrée/bois du hall, puis le quai.
  - **Aucun SE HISSER face au vitrage.**
  - Il apparaît de 9,85 s à 11,07 s, face au quai et au véhicule du funiculaire (bord de quai : légitime).
  - Il s'affiche **à gauche de MODE CONDUITE, en bas** : CAMÉRA ne bouge pas. Pas de clignotement.
- Pas pu tester une table, la terrasse amont n'ayant pas été revisitée après la rafale.
- **Nouveau défaut (B1)** : en montant l'escalier de la gare aval, le hall a un sol de neige qui affleure. Le skieur y est enfoncé jusqu'au torse et un piéton aussi (on ne voit que buste et tête). On dirait que le relief traverse le plancher du hall.
- Dans le hall, PUPITRE disparaît de la colonne, donc CAMÉRA remonte d'un cran. Normal ?
- Fin de rafale (B3) : le skieur marche dans un couloir étroit entre le véhicule et la paroi, le long de la ligne jaune.

## C) Piétons au téléphérique de la Grande Motte
Fait au pied du TPH (arrivée du téléport), pas sur le quai haut. Il y avait peu de monde : surtout des skieurs et snowboardeurs passant au pied, et les télésièges voisins chargés.
- 6 rotations de 250 px, capture immédiate puis +0,4 s (C1, C2).
- Aucun piéton ni passager ne manque ou ne surgit entre a et b. Les écarts observés sont des déplacements normaux (snowboardeur en 3a/3b, skieur sous l'escalier en 5a/5b).

## D) Caméra après la carte — réponses
- **Oui, mon outil déplace le curseur par programme d'un saut** (SetCursorPos) avant le glisser.
  - Le saut part du bouton CARTE (client 1490,297) vers le centre (800,450) : **dx = -690, dy = +153 px client**, sans bouton enfoncé.
  - Ensuite : bouton droit enfoncé, 20 déplacements relatifs (mouse_event) de dx/20 toutes les 25 ms, puis relâché.
- **Le saut seul ne suffit pas.** Ces cas n'ont jamais basculé, même juste après fermeture de la carte :
  - saut + 300 ms, saut + 1,5 s, curseur amené progressivement (40 pas de 20 ms) (D2) ;
  - saut immédiatement suivi du clic droit (D6) ;
  - glisser de 400 px sans Alt (D4) ;
  - saut avec Alt (D5).
- **Seul déclencheur reproduit : l'ancien appel de mon outil** (D1), juste après carte ouverte/fermée. Il combine :
  - frappe Alt + AttachThreadInput + SetForegroundWindow ;
  - 300 ms ;
  - saut au centre ;
  - glisser de 400 px en pas de 20 px.

  La vue est passée quasi verticale, et le glisser suivant a gardé la bascule. Avec Alt seul (D5, 300 px en pas de 15) : pas de bascule. Le cocktail Alt + premier plan forcé + saut semble nécessaire. Je ne peux pas l'isoler plus finement : la bascule ne se reproduit pas à chaque fois.
- **Hypothèse** : un événement souris relatif reçu au moment du retour au premier plan ou de la capture porte tout le saut (-690, +153), voire une position absolue, au lieu du delta du glisser. Un dy de +153 interprété comme tangage donnerait cette vue verticale. Borner le delta de la première image après un changement de focus ou de visibilité de la carte, ou ignorer les mouvements reçus sans bouton droit enfoncé, devrait suffire.
- **Test complémentaire (D3)** : relâcher le clic droit dans la fenêtre ou hors fenêtre (curseur à x=2719), puis faire un saut de curseur sans bouton (dy=+200 et retour). Aucune rotation parasite.
