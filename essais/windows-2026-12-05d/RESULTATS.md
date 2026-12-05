# Essai Windows n° 4 du 05/12/2026 — démo : relief visible, embarquement, relevé

Archive SHA-256 `e735889e9bae4153826d48c4719555357fd9647f413ce0f2550ba5b49905d033` (conforme). Même machine et même fenêtre de 1600x900 que les essais précédents.

## 1) Sol : corrigé, une vraie neige vallonnée
- **Relief :** dès l'arrivée (`demo_01`), le sol est une neige texturée avec des pentes, des bosses et des creux. Au loin (`demo_03`), on voit des croupes enneigées, une ligne d'horizon nette, le soleil et un ciel nuageux.
- **Ancrage :** la gare de Démo 1, sa cabane, la file, les portillons et le tapis rouge sont posés sur le relief (`demo_02`). Je n'ai vu ni trou, ni couture, ni zone sans sol sur le trajet parcouru (gare de Démo 1 et montée du télésiège).
- **Ombres :** les ombres portées sont maintenant visibles, notamment celle de la gare sur la neige.
- **Pas revus :** le pylône penché de Démo 2 et les bâches de Démo 4 (hors du trajet de l'essai).
- **Caméra :** en tournant la vue dans la gare, la caméra est passée une fois **dans la maçonnerie** de la gare (image grise pleine).

## 2) Embarquement Démo 1 : ça marche, mais sans passer par les portillons
- **Dépose :** carte puis Démo 1 donne « Au pied de : Démo 1 ». Le skieur est à côté de la gare, skis à l'épaule (`demo_04`).
- **Marche :** avec Z vers la file (`demo_05` : file de skieurs, portillons, tapis rouge, à droite), le skieur **passe sous la gare par le côté**, entre les piliers. Il se retrouve directement dans la zone des sièges, à côté du tapis, **sans être passé par les portillons**. Rien ne l'a empêché de contourner la file.
- **Dans la gare :** il est debout dans le passage des sièges, qui le traversent (`demo_06`). Un bouton **SE HISSER** apparaît.
- **Prise par un siège :** sans rien toucher, en moins de 15 s, le siège n° 21 le prend. Il est assis, skis chaussés (DÉCHAUSSER / SCHUSS / VUE LIGNE), « 9 km/h · 1699 m · Démo 1 » (`demo_07`).
- **Trajet :** il paraît normal. On passe de 1699 m à 1738 m en 30 s à 9 km/h, puis 18 km/h et 1800 m au passage du pylône 03 (`demo_09`, `demo_10`). Câble, balanciers, pylônes et sièges sont cohérents, et le siège est à quelques mètres au-dessus de la neige. La ligne Démo 2 (télécabine rouge) croise au loin.
- **Caméra au ras de la neige :** vers 15 s de montée (`demo_08`), la caméra se retrouve **au ras de la neige** : le siège n'est plus visible et la neige floute toute l'image du bas. Le passage d'une bosse sous la ligne, sans doute.
- **Vitesse :** elle reste à 9 km/h pendant au moins 30 s après le départ de la gare avant de passer à 18 km/h.

## 3) Images/s (MESURE, pendant la montée, relief dessiné)
`3600 images en 60.0 s` (60 i/s, synchro écran) ; image moyenne 16,67 / p99 25,2 ms ; fil principal moyenne 1,97 / p99 10,5 ms ; rendu 0,99 ms ; GPU 0,97 ms ; 1021 appels de dessin (médiane), 3380 objets. Relevé envoyé au NAS (200).
Journal propre : seulement `ObjectDB instances leaked at exit` à la fermeture.
