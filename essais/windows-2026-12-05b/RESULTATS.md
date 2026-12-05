# Essai Windows n° 2 du 05/12/2026 — zip corrigé, avec écran

Archive `Cimes-essai-windows.zip` remplacée dans le brouillon `essai-windows-2026-12-05`, SHA-256 `f1d5fde29cc7d7196e4e339673e201f5f63fa5adfda09bacecbc21ba8f73f972` (conforme).
Même machine : Windows 11 Pro, Ryzen 9 5900X, RTX 5070 Ti, écran 3840x2160 à 60 Hz, Vulkan / forward_plus, fenêtre de 1600x900.
Lancement avec les mêmes arguments que les .bat. Commandes envoyées à la fenêtre : clics, Z, clic droit maintenu + souris.

## a) Arrivée à ski à ~40 s : corrigé
- **Démo :** plus de menu Perce-Neige ni d'encart, plus de SERVICE AUTO ni de MODE CONDUITE. Boutons restants : CARTE, CHAUSSER, COURIR, PUPITRE, MESURE, HEURE DU JEU, MULTIJOUEUR, CAMÉRA (`demo_1`).
- **Tignes :** plus de menu ni d'encart ; le skieur est devant la gare « DESTINATION GLACIER » du funiculaire. SERVICE AUTO et MODE CONDUITE sont encore présents (attendu : la correction ne visait que la démo) (`tignes_1`).

## b) Carte puis remontée (démo)
- **Carte :** CARTE ouvre la carte en haut à droite (`demo_2`). Seules Démo 1 et Démo 2 sont visibles à l'échelle de départ (500 m). L'aide « Carte des pistes autour de soi… » s'affiche **par-dessus** la carte et cache sa moitié basse.
- **Dépose :** un clic sur le tracé de Démo 2 dépose bien le skieur, avec le message « Au pied de : Démo 2 » (`demo_3`). Il est déposé sur le quai de la gare, **dos à la gare** : la caméra regarde la ligne d'un télésiège qui part au loin.
- **Embarquement :** rien après 16 s d'attente. Après un demi-tour (clic droit + souris), on voit la gare « DÉMO 2 » : télécabine à cabines rouges, poulies, quai (`demo_4`). Z pendant 2,5 s vers les cabines : le skieur **sort du quai** et se retrouve sur un sol gris uniforme. L'altitude reste à 1792 m et il **n'embarque pas** (`demo_5`). Je n'ai pas insisté davantage.

## c) Ce qui cloche visuellement
**Démo :**
- **Sol :** en dehors des quais et des abords des gares, le sol n'a **aucune texture**. C'est un plan gris-blanc uniforme, de la même teinte que le ciel brumeux, donc sans horizon visible. Les quais texturés « flottent » sur ce fond, avec un bord droit net (`demo_1`, `demo_3`, `demo_5`).
- **Pylône :** sur `demo_5`, un pylône du télésiège est **nettement incliné** (environ 15°) et son pied semble ne toucher aucun sol.
- **Remontées :** les câbles, sièges, cabines et gares sont bien dessinés. Le télésiège de `demo_1` a l'air correct.

**Tignes :**
- **Ensemble :** rendu cohérent. Relief, montagnes au loin, immeubles du village, télésièges avec câbles et pylônes, skieurs sur les pistes, piquets bleus. Les étiquettes « Aiguille Percée » et « Val… » flottent en semi-transparence dans le ciel (`tignes_2`).
- **Neige :** la texture de neige a un aspect **strié, comme un flou de bougé radial**, très visible de près et vue d'en haut (`tignes_3`, aussi sur les quais de la démo). On dirait une texture étirée ou un mauvais filtrage anisotrope plutôt que du grain.
- **Ombres :** aucune ombre portée nette visible, que ce soit le skieur, les bâtiments ou les pylônes (ciel « beau » mais lumière plate).

## d) Images/s (bouton MESURE = relevé d'une minute, à lire dans les journaux)
F3 n'affiche aucun compteur.

| | images en 60 s | image moy / p99 | fil principal moy / p99 | GPU moy |
|---|---|---|---|---|
| Démo | 3600 (60 i/s, limité par la synchro écran) | 16,67 / 25,6 ms | 2,08 / 10,9 ms | — |
| Tignes | 3539 (~59 i/s) | 16,95 / **76,9 ms** | 6,41 / **65,9 ms** | 1,70 ms |

Tignes : des à-coups ponctuels de 65 à 84 ms sur le fil principal (le système le plus lourd est `skieurs_pistes`, 2,74 ms par image). Le journal contient toujours 4 × `vertex_array.is_empty()` → `AABB()`. Les deux journaux finissent par `ObjectDB instances leaked at exit` à la fermeture. Les relevés ont été envoyés au NAS (réponse 200).

## Fichiers
- `journal_ecran_demo.txt`, `journal_ecran_tignes.txt` : stdout + stderr, chemins personnels remplacés par `<dossier>`.
- `demo_1..5_*.png`, `tignes_1..3_*.png` : fenêtre seule, réduite à 1000-1200 px.
