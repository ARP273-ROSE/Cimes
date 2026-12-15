#!/bin/sh
# Sonnerie de passage à niveau, synthétisée (aucun enregistrement) : coups de cloche électrique à 8 par seconde,
# trois partiels inharmoniques (1 150, 2 830 et 4 520 Hz, rapports d'une cloche) amortis en 60 ms. Une seconde
# exactement, soit 8 coups : la boucle se referme sans saut. Mono 22 050 Hz, joué en son 3D (trains_domaine.gd).
#   sh outils/son_passage_a_niveau.sh   →  moteur/sounds/passage_a_niveau.wav
set -e
cd "$(dirname "$0")/.."
ffmpeg -hide_banner -loglevel error -y -f lavfi -i \
  "aevalsrc='0.5*exp(-mod(t,0.125)/0.06)*(sin(2*PI*1150*t)+0.55*sin(2*PI*2830*t)+0.3*sin(2*PI*4520*t))*min(1,mod(t,0.125)/0.002)':s=22050:d=1" \
  -ac 1 -c:a pcm_s16le moteur/sounds/passage_a_niveau.wav
