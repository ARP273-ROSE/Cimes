# Essai Windows n° 5 — 2026-12-05e : mesure seule

Zip SHA-256 d0097257414fbc8066763fba2fd3c67145db0e09123478c4eac5b775ff932b0f (conforme).
Machine : Ryzen 9 5900X, RTX 5070 Ti, écran 3840x2160 à 60 Hz, fenêtre 1600x900, cran 0/7 (tout).
Les deux scènes sont de nuit (heure réelle environ 20 h), et le skieur reste immobile au point d'arrivée.

## 1) Tignes (.bat 2) : MESURE lancée 60 s après l'arrivée, sans bouger

| | essai n° 2 | essai n° 5 |
|---|---|---|
| images | — | 3600 en 60,0 s |
| image moy / p99 / max (ms) | — / 76,9 / — | 16,67 / 19,37 / 39,8 |
| principal moy / p99 / max (ms) | — / 65,9 / 72,5 | 3,52 / 5,93 / 7,6 |

- Médiane d'image 16,74 ms et p95 18,73 ms.
- Rendu : p99 1,64 ms. GPU : p99 1,44 ms.
- 955 appels de dessin et 75 080 nœuds.
- Systèmes : ligne_remontee 1,68 ms, main 0,64 ms, les autres en dessous de 0,2 ms.
- Lignes « [Pic] » : **aucune** dans tout le journal.
- Le journal contient toujours les 4 erreurs `vertex_array.is_empty()` (surface_tool.cpp:1298) au chargement.
- Les conditions ne sont peut-être pas identiques à celles de l'essai n° 2 (heure, position).

## 2) Bandeau heure/météo
Le bandeau est présent et lisible : « Reel 20:01 Jeu 20:01 | beau +1 C, vent 4 km/h (raf. 6) [reelle] ».
Il ne chevauche aucun bouton : il est centré en haut, au-dessus de l'indicateur « 0 km/h · 2108 m ».
Il s'est décalé vers le bas d'environ 30 px (sur 900) entre la toute première image et la minute suivante (comparer tignes_01 et tignes_02).

## 3) Démonstration (.bat 1) : même MESURE après 60 s
- 3600 images en 60,0 s.
- Image : moy 16,67 ms, p99 17,24 ms, max 19,3 ms.
- Principal : moy 1,33 ms, p99 1,77 ms, max 2,6 ms.
- 409 appels de dessin et 15 389 nœuds.
- Aucune ligne « [Pic] » et aucune erreur.

Relevés envoyés au NAS (réponse 200) pour les deux scènes. Les chemins personnels des journaux sont remplacés par <dossier>.