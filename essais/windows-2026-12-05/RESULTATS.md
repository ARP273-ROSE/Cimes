# Essai Windows du 05/12/2026 — moteur 3D compilé depuis Linux (MinGW)

Archive `Cimes-essai-windows.zip` (version d'essai `essai-windows-2026-12-05`), SHA-256 `9cb6120fcbee20ea84358fe0e295995e5b5fe95c6b055d5a985868a406c1b8df` (conforme).
Machine : Windows 11 Pro (build 26300), Ryzen 9 5900X, 64 Go, RTX 5070 Ti, écran 3840x2160 à 60 Hz, Vulkan / forward_plus.

## Verdict : le moteur démarre et tourne sous Windows

| Essai | Résultat |
|---|---|
| sans `--station` (headless) | sort seul, **code 3**, `CIMES_PORTE {"code":"aucune_station","ok":false}` (conforme) |
| demo, headless 60 s | `CIMES_PORTE … "ok":true`, `[Relief] prêt`, `[Remontees] 12 lignes posées`, `[Skieur] entrée : 380 ms` ; arrêté au bout de 60 s |
| tignes, headless 60 s | `CIMES_PORTE … "ok":true`, `[Relief] prêt`, `[Remontees] 67 lignes posées`, `[Skieur] entrée : 707 ms` ; arrêté au bout de 60 s |
| demo, avec écran | fenêtre « Cimes », décor prêt en 1,6 s, aucune ERROR, fermeture propre (code 0) |
| tignes, avec écran | fenêtre « Cimes », décor prêt en 2,6 s, fermeture propre (code 0) |

Imports PE (analyse statique) : uniquement des DLL système, ni libgcc_s, ni libstdc++, ni libwinpthread.
- `cimes_godot.windows.x86_64.dll` : KERNEL32, msvcrt, ntdll, bcryptprimitives, api-ms-win-core-synch-l1-2-0
- `libperce_neige.windows.template_release.x86_64.dll` : KERNEL32, msvcrt

## Points à regarder

1. **On n'arrive pas directement à ski.** Après 100 à 120 s, la fenêtre affiche toujours le menu de **Perce-Neige** par-dessus la scène : « FUNICULAIRE PERCE-NEIGE — Choisissez votre scénario » (gare de départ, rame, mode de jeu, COMMENCER), l'encart « PERCE-NEIGE SIM 3D — PRÊT — Entrée pour départ » et l'indicateur funiculaire « 0 km/h · 1699 m » (demo) / « 2108 m » (tignes). Le skieur est visible derrière le menu (captures). Le journal dit pourtant `[Skieur] entrée`.
2. Tignes (headless et avec écran) : 4 × `ERROR: Condition "vertex_array.is_empty()" is true. Returning: AABB()` (`scene/resources/surface_tool.cpp:1298`), un SurfaceTool vide quelque part.
3. Avec écran : aucune mesure d'images/s n'apparaît dans le journal (seulement `[Perf] cran 0/7` et, sur Tignes, `remontées : détail 1/2 puis 2/2 (saccades, fil principal)`). En headless : demo 145 i/s ; tignes 44 à 72 i/s, à-coups 2 à 7,5 %, fil principal 17 à 29 ms.
4. Sans station, le relief tente de charger `res://textures/relief_*.png/jpg` (« No loader found ») avant de sortir avec le code 3 : sans conséquence, mais bruyant.

## Fichiers
- `journal_sans_station.txt`, `journal_demo.txt`, `journal_tignes.txt` : headless (stdout + stderr)
- `journal_ecran_demo.txt`, `journal_ecran_tignes.txt` : lancement avec écran, mêmes arguments que les .bat
- `capture_*_30s.png`, `capture_*_100s/120s.png` : fenêtre seule, réduite à 1200 px
