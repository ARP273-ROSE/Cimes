# Essai Windows n° 3 du 05/12/2026 — démo seulement (ombrage du relief, embarquement)

Archive SHA-256 `3140dfa6934be66eb479c4004541f3e640e3aa440f8573e683b460ff08f4d389` (conforme). Même machine et même fenêtre de 1600x900 que les essais 2026-12-05 et 2026-12-05b.

## 1) Sol et relief : toujours un plan gris
- **Sol :** à l'arrivée (`demo_1`) et en regardant au loin (`demo_2`), le sol hors des quais reste **uniforme, gris-blanc, plat**. On ne voit ni pente, ni creux, ni horizon : sol et ciel ont la même teinte et se fondent vers le milieu de l'image.
- **Brouillard ou sol ?** C'est **le sol lui-même** qui est gris. Juste sous les pieds du skieur, à 2-3 m (`demo_2`), il est déjà gris uni sans aucune nuance. Le brouillard n'atténue que les objets lointains : la ligne de télésiège reste lisible sur plusieurs centaines de mètres.
- **Ombrage :** aucun ombrage du relief visible à cette heure (12 h 26 à 12 h 29, « beau, +8 °C »). Les quais de gare sont texturés et posés avec un rebord net au-dessus du plan gris.
- **Journal :** `[Relief] maille 25 m, orthophoto 4096 px, 80 tuiles` puis `[Relief] prêt`. Aucune erreur.
- **Pylône penché :** je ne m'en suis pas approché cette fois (il est sur Démo 2, à l'écart du parcours de l'essai).

## 2) Embarquement télésiège Démo 1 : pas pris
- **Dépose :** carte puis clic sur Démo 1 donne « Au pied de : Démo 1 » (`demo_3`). Le skieur est posé sur une dalle texturée **à côté** de la gare : pylône de gare juste devant, sièges qui passent à gauche, hors de sa trajectoire.
- **Attente :** 40 s sans bouger, aucun siège ne le prend (`demo_4`). Les sièges (dont un occupé) défilent à quelques mètres sur la gauche.
- **CHAUSSER :** les skis sont chaussés et les boutons deviennent DÉCHAUSSER / SCHUSS (`demo_5`). Encore 20 s sans rien.
- **File d'attente :** au départ (`demo_2`, `demo_1`), la gare Démo 1 a une file de skieurs aux portillons et un tapis d'embarquement marqué en rouge. Le joueur n'est jamais déposé dans cette file ni sur ce tapis.

## 3) Téléski Démo 4 : pas pris
- **Carte :** dézoomée à 1 km (`demo_6`), elle montre Démo 1, 2, 4, 7 et 12. Le bouton « − » de la carte recouvre l'extrémité d'une ligne et son étiquette (« Dé… »).
- **Dépose :** un clic sur Démo 4 donne « Au pied de : Démo 4 » à 1559 m, avec un sous-titre d'ambiance sur les chocards (`demo_7`). Les skis sont automatiquement déchaussés.
- **Attente :** 40 s sans bouger, rien ne se passe (`demo_8`).
- **Décor :** le skieur est sur le plan gris, à quelques mètres de deux **bâches orange de délimitation**. Elles sont inclinées et semblent flotter, sans pied au sol. Un panneau « DÉPART Démo 4 » est penché. Un autre skieur est collé à la caméra en bas à droite.

## Journal
`journal_ecran_demo.txt` : stdout + stderr. Seul avertissement : `ObjectDB instances leaked at exit` à la fermeture.
