# Essai Windows 11 — 2026-12-05 (lanceur « 3 - Tignes de jour »), caméra

Zip vérifié : SHA-256 commence par 0dbb145c5607f372. 0 ligne ERROR dans les deux journaux.

## Incident de la session 1 (à lire avant les résultats)
- Au premier lancement, la fenêtre du jeu débordait de l'écran à droite : écran 2560x1440, session à distance Windows en cours sur le PC. Mes clics sur CARTE tombaient hors écran (x=2610).
- Le jeu est alors resté dans un état bloqué (X2) :
  - CARTE en vert, mais aucune carte affichée ;
  - joystick tactile apparu en bas à gauche ;
  - clics sur les boutons, touche Z, glissers droit et gauche : aucun effet. Le rendu continuait.
- Le journal session 1 montre 22 alternances « fenêtre au premier plan / en arrière-plan ».
- Les 5 cocktails de cette session n'ont donc rien fait (X1) : pas de rotation, pas de bascule. Ils ne sont pas significatifs.
- Je ne sais pas si c'est l'apparition du joystick (passage en mode tactile ?) qui a figé l'entrée, ou le clic hors fenêtre. Je n'ai pas cherché à le reproduire.
- Session 2 : jeu relancé, fenêtre replacée entièrement à l'écran. Tout ce qui suit vient de la session 2.

## A) Cocktail complet, 5 fois après carte ouverte/fermée (A1, A2)
- Ordre exact de mon outil, inchangé :
  1. frappe Alt (appui/relâché) + AttachThreadInput + SetForegroundWindow ;
  2. 300 ms ;
  3. SetCursorPos au centre du client (saut sans bouton, ~ -690/+153 depuis CARTE) ;
  4. **appui droit immédiatement après le saut** (0 ms) ;
  5. 20 mouse_event relatifs de +20 px toutes les 25 ms ;
  6. relâché.
- Résultat : **5/5 sans plongée**. La vue tourne horizontalement à chaque fois (environ 1/8 à 1/4 de tour) et l'horizon reste à la même hauteur.

## B) Glisser normal, fenêtre active
- 40 px droit puis 40 px gauche (B1) : petite rotation visible tout de suite, sans à-coup.
- 300 px droit puis 300 px gauche (B2) : environ un tiers de tour, net.
- Glisser « absolu » (B3) : SetCursorPos pas à pas plutôt que mouse_event relatif, 300 px, appui immédiat ou 200 ms d'attente. Rotation correcte dans les deux cas.
- Une anomalie isolée : juste après le redémarrage, le premier glisser droit de 300 px (environ 1 s après un clic qui avait remis la fenêtre au premier plan) n'a rien tourné du tout. Tous les suivants ont marché. Peut-être le premier delta ignoré, plus autre chose ? Non reproduit.

## C) Molette et carte
- Molette sur la vue (C1) : 3 crans vers soi pour reculer la caméra, 3 crans dans l'autre sens pour revenir. Inchangé.
- Carte (C2) :
  - la molette dézoome (500 m vers 1 km) ;
  - le glisser gauche déplace la carte dans le sens du doigt, et le bouton ◎ apparaît ;
  - la vue 3D ne tourne pas pendant le glisser sur la carte.
