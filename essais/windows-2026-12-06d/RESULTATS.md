# Essai Windows 15 — 2026-12-06d : page web (demo/ et tignes/)

## Conditions
- Zip vérifié : SHA-256 commence par 72a459783a8aaa6e.
- Serveur : `python -m http.server`, lié à 127.0.0.1 seulement. Port 8765 pour demo, 8766 pour tignes : deux origines différentes, pour que les service workers ne se mélangent pas.
- Navigateur : Chrome 158, profil vierge et séparé pour chaque dossier, fenêtre 1600x1000, écran logique 2560x1440 à 150 %.
- Pilotage par le protocole de débogage de Chrome (événements souris/clavier injectés dans la page, pas la vraie souris).
- Console relevée en continu ; temps en secondes depuis le branchement de la veille (navigation à ~2,2 s).
- **Clavier** : le jeu lit la position physique des touches. Sur ce PC en AZERTY, la touche Z correspond au code `KeyW`. Un `KeyZ` (Z d'un clavier QWERTY) ne fait rien. Q/D tournent.

## A) demo/ : OK
- **Temps jusqu'au skieur** : Godot démarre à 2,5 s, `CIMES_PORTE` arrive à 6,1 s :
  `CIMES_PORTE {"cuite":true,"lignes":12,"moteur_3d":true,"ok":true,"signe":true,"station":"demo"}`
  - `[Relief] prêt` à 10,2 s, `[Skieur] décor prêt` à 11,4 s.
  - Le skieur est visible au pied du télésiège à ≤ 10 s après la navigation (capture t10). Deux gels suivent, de 4,5 s et 2,4 s (`[Gel3D]`, scripts 4,7 s pour le second), jusqu'à ~18 s. Ensuite c'est fluide.
- **Lignes rouges de la console** :
  - `warning: unsupported syscall: __syscall_prlimit64` (Emscripten) ;
  - les `[Perf]` et `[Gel3D]`, qui sortent sur stderr donc en rouge ;
  - deux 404 : `cuites/tsd6_demo_000.web.cuit`, `cuites/tcd10_demo_001.web.cuit`.
  - Aucune exception.
- **Crans de rendu** (`[Perf] cran`) :
  - 4/6 au départ, 5/6 à 20 s (23 i/s, à-coups 89 %), 6/6 à 27 s (31 i/s) ;
  - passage par 5/6 « marge » à 106 s (30 i/s, à-coups 0 %), puis retour au 6/6 à 111 s (33 i/s). Le jeu oscille entre 5 et 6.
  - Mesure rAF : 30,2-30,5 i/s, pire image 33-50 ms. Le jeu voit « 2 cœurs, écran 3840x2160, WebKit WebGL (inconnu) ».
- **CHAUSSER puis Z** : on skie, 10 km/h au bout de 5 s. **À noter** : le clic sur CHAUSSER ouvre aussi la carte (CARTE passe au vert). Même chose sur tignes.
- **CARTE** : un clic ferme ou ouvre la petite carte (« Démo 1 », « Démo 2 »).
- **Rangée PANNE / INVERSER / PHARES : absente** sur demo.
- Mémoire après ~3 min : rendu 947 Mo privés, GPU 633 Mo, tas JS 161 Mo.

## B) tignes/ : départ dans la cabine du funiculaire, puis skieur au Glacier
- `CIMES_PORTE {"cuite":true,"lignes":67,"moteur_3d":true,"ok":true,"signe":true,"station":"tignes-val-disere"}` à 6,1 s.
- **On démarre dans la cabine du funiculaire** (pupitre, salle des machines), puis on passe seul en skieur :
  - gel de 9,3 s dès le départ (scripts 9,3 s), fini à 19,7 s ;
  - `[Relief] prêt` à **48,7 s** ;
  - `[Skieur] décor prêt` puis `[View] skieur` à **52,6 s**.
  - Le skieur apparaît, de jour, à pied devant la gare « Destination Glacier » (2108 m), soit la gare amont du funiculaire, pas en pleine piste. Je n'ai rien touché pendant ces ~50 s.
- **Rangée du funiculaire TOUJOURS LÀ sur tignes**, même en mode skieur : PANNE, INVERSER, SERVICE AUTO, PHARES, ÉCLAIRAGE, TUNNEL, CAMÉRA, LOUPE, MODE SKIEUR, ANNONCES, plus le bouton « PARTIE NORMALE » à gauche. Visible sur B1-B4 et C1.
- **Gels après l'arrivée du skieur** : 2,9 s à 55,5 s, **12,0 s à 67,5 s** (scripts 12 s), 1,0 s à 82,6 s, 4,1 s à 155,5 s (pendant que je skiais).
- **404** :
  - `cuites/` : tsd4_lanches, tsd6_bollin, tsd6_tichot, tsd6_tufs, tsd6_fresse, ainsi que les `.pyl1.web.cuit` des mêmes lignes ;
  - `musique/gare_basse.mp3`.
  - Aucune exception.
- **Images par seconde à 2 min** : 24,9 i/s, pire image 67 ms. Pendant le ski, une mesure de 5 s est tombée à 4,8 i/s (gel de 4,1 s). Cran 6/6 (« saccades, carte graphique »).
- **Mémoire de l'onglet** (mémoire privée des processus Chrome) :
  - à 2 min : rendu 1300 Mo, GPU 1301 Mo, tas JS 178 Mo ;
  - à ~3,5 min : rendu 1330 Mo, GPU 1391 Mo.
- **CHAUSSER puis Z** : on skie à 10 km/h mais on entre dans le bâtiment de la gare, droit devant. La carte s'ouvre en même temps que CHAUSSER.
- **Télésiège** :
  - un clic sur une gare de la carte téléporte bien au pied du **TSD6 du Bollin** (« Au pied de : TSD6 du Bollin », skieur déchaussé, sièges et skieurs autour) ;
  - **pas réussi à embarquer** : 7 s de Z tout droit m'ont éloigné de la gare (« piste bleue », vers Val Claret).
  - Je n'ai pas insisté. Il faudrait sans doute chausser et se placer dans la zone d'embarquement.

## C) F5 sur tignes : redémarre proprement
- Navigation et chargement à 213 s, `CIMES_PORTE` 3,3 s plus tard, `Ready` à +6,3 s.
- Même déroulé que le 1er démarrage : cabine du funiculaire, gel de 7,9 s, `[Relief] prêt` à +43,6 s, `[View] skieur` à +47,4 s, puis un gel de 9,7 s à +60 s.
- Mêmes 404, aucune exception, 23,7 i/s ensuite.
- **Mémoire après F5** : le rendu monte à **1600 Mo** (contre 1300-1330 avant), GPU 1271 Mo. Une partie de la mémoire du premier chargement n'a pas été rendue.
