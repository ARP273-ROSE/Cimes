# Essai Windows 14 — 2026-12-06c (lanceur « 3 - Tignes de jour »)

Zip vérifié : SHA-256 commence par 2646cd368313915b. Journaux expurgés (chemins, adresses de serveurs.cfg) ; 0 ligne ERROR ou erreur de script. serveurs.cfg remis en place à la fin.

## Méthode, nouvelle pour cet essai
Nouvel outil **sans aucun Alt** :
- premier plan pris par un vrai clic dans la fenêtre, après l'avoir mise « toujours au-dessus » par SetWindowPos ;
- touches par keybd_event, clics par SetCursorPos + mouse_event.

Remarque : la fenêtre du jeu était recouverte par mon terminal. Sans « toujours au-dessus », le clic d'activation tombait sur le terminal.

## A) Hypothèse Alt / menu système : **non confirmée**
- Référence sans Alt (A0) : Z fait avancer (12 km/h), le 1er clic CARTE ouvre la carte, le 2e la ferme.
- 3 cycles avec **une frappe d'Alt seule** (appui 60 ms puis relâché, jeu actif au premier plan), suivie de S, clic CARTE, clic CARTE (A1-A3) :
  - S est pris tout de suite (4 puis 16 km/h) ;
  - **le 1er clic après Alt n'est pas avalé** : la carte s'ouvre ou se ferme à chaque clic ;
  - le 2e Alt (cycles 1-2) ou Échap (cycle 3) ne change rien, tout continue de répondre.
- **5 lancements sans jamais envoyer Alt** (A4) : 5/5 sans blocage. S fait reculer (16 km/h), le 1er clic CARTE ouvre la carte.
- Je n'ai donc reproduit le blocage ni avec Alt seul, ni sans Alt.
- Différences avec les deux gels observés (essai 11 session 1, essai 13 lancement A) :
  - ils survenaient au **premier** clic après le lancement, avec mon ancien outil (Alt frappé alors que **le terminal** avait le premier plan, puis AttachThreadInput + SetForegroundWindow) ;
  - la fenêtre venait d'être déplacée ou débordait de l'écran.
  - Échap avait débloqué la seconde fois.
  - Je n'ai pas refait cette séquence exacte ici. Si tu veux la tester, c'est ce chemin qu'il faut viser, pas Alt seul sur un jeu déjà actif.

## B) Messages de relevé à l'écran
- Avec serveurs.cfg (B1, B2) : « **Relevé de fluidité envoyé — merci !** » visible de 62,8 s à 65,6 s après le clic MESURE, soit environ 3 s, au-dessus du skieur. Journal : `envoi au point de collecte : fait (200)`.
- Fichier renommé (B3, B4) : « **Relevé de fluidité gardé sur cette machine** » visible à 65,6-67 s (cette mesure a démarré ~2 s plus tard). Journal : `pas de point de collecte réglé : relevé gardé sur la machine`.

## C) MULTIJOUEUR sans serveurs.cfg
- Le panneau dit « **Aucun relais réglé : pas de salons à montrer** » (C1), avec le titre « Adresse du relais à régler ».
- `ws://exemple.org/reseau` tapé dans le champ Relais (C2), puis CRÉER UN SALON : le statut devient « **Adresse du relais refusée : liaison chiffrée exigée (wss://)** » (C3).
  - Aucun salon créé, aucune erreur de script, et le journal reste muet sur ce refus.
- Panneau fermé avec FERMER.
- Je ne sais pas si l'adresse tapée est mémorisée dans les réglages du joueur.
