# Essai Windows 10 — 2026-12-05 (lanceur « 3 - Tignes de jour »)

Zip vérifié : SHA-256 commence par 0b894f3d61843c39. Fenêtre 1600x900. Journal : 0 ligne ERROR, une seule [Gel3D] (image de 1,4 s, au démarrage).

## A) Gares du funiculaire
- **Hall de la gare aval** (même endroit que B1 de l'essai 9) : **corrigé**. Le plancher sombre est visible, sans neige. Le skieur et tous les piétons sont debout dessus, assis sur les bancs ou en file aux portillons (A1, A2).
- **Extérieur de la gare aval** (A3, A4) : pas de trou dans la neige autour du bâtiment, pas de ciel au pied des murs. La neige remonte en congère contre les flancs de l'escalier et du bâtiment, sans fente visible.
- **Gare amont, terrasse** : tour de 4 vues (A5). Plancher continu jusqu'aux garde-corps et au pied des murs, pas de trou ni de ciel.

## B) Gares de remontées ordinaires
- **Téléphérique de la Grande Motte**, au pied : tour de 4 vues (B1). Pas de trou autour des pieds de la gare ni sous l'escalier.
- **TSD6 du Bollin**, au pied : tour de 4 vues (B2). Pas de trou.
  - On voit une aire plate un peu plus sombre aux arêtes nettes autour du départ (le terrain aplani, je suppose). Elle est raccord avec la neige, sans ciel visible.
  - L'endroit d'arrivée du téléport est très près de la trajectoire des sièges : en 3b, un siège passe à hauteur de caméra juste à côté du skieur.

## C) Caméra
- **Cocktail complet refait 3 fois** juste après carte ouverte/fermée (C1) : la vue **bascule encore**.
  - Séquence : frappe Alt, AttachThreadInput + SetForegroundWindow, 300 ms, saut SetCursorPos au centre, puis glisser droit de 400 px horizontal (20 pas de 20 px toutes les 25 ms, dy = 0).
  - Essai 1 : rotation normale.
  - Essai 2 : la vue plonge presque à la verticale vers le bas, le skieur vu de dessus.
  - Essai 3 : la vue reste plongeante.
  - Le tangage change alors que le glisser n'a aucune composante verticale.
- **Chronologie** : le glisser commence environ 300 ms après SetForegroundWindow et dure environ 500 ms. Avec une fenêtre d'ignorance de 0,4 s, il est en partie masqué : les ~100 premiers ms sont ignorés, la suite passe.
  - Le saut du curseur (~ -690 / +153 depuis le bouton CARTE) arrive au même moment.
  - Si c'est lui qui est appliqué au tangage, la fenêtre de 0,4 s ne le couvre pas, ou ne s'applique pas à ce chemin. Peut-être est-il pris comme un mouvement au premier événement du clic droit.
- **Glisser normal, fenêtre déjà active, sans carte** (C2) :
  - 40 px : petite rotation visible tout de suite ;
  - 300 px : environ un quart de tour, sans bascule.

  Le premier pixel n'est pas mangé.
