#!/bin/bash
# Suite complète des bancs du moteur 3D (moteur/bench_*_3d.gd), sans écran, à pas fixe.
#   outils/suite_bancs.sh [DOSSIER_DE_SORTIE]        (défaut : _rapports/suite_bancs)
# Reprenable : un banc déjà inscrit au bilan est sauté — effacer le dossier pour tout rejouer.
# Compter 4 à 5 heures ; ne rien lancer d'autre sur la machine pendant ce temps.
# Bilan : DOSSIER/_bilan.txt, une ligne par banc (code de sortie, cas verts, échecs, erreurs de script, durée).
# Ne peut pas passer sans écran : bench_nuanceurs_3d. Les bancs du mode réseau lancent le relais local
# (reseau/relais/relais.py, python3 + websockets) et deux jeux ; coupés en route, ils peuvent laisser un jeu
# « reseau_banc_joueur » à arrêter à la main.
set -u
racine="$(cd "$(dirname "$0")/.." && pwd)"
sortie="${1:-$racine/_rapports/suite_bancs}"
mkdir -p "$sortie"
cd "$racine/moteur" || exit 1
for f in bench_*_3d.gd; do
  b="${f%.gd}"
  grep -q "^$b " "$sortie/_bilan.txt" 2>/dev/null && continue
  t0=$(date +%s)
  timeout 600 godot --headless --fixed-fps 60 --path . -s "$f" > "$sortie/$b.txt" 2>&1
  c=$?
  echo "$b code $c OK $(grep -c '^\[OK' "$sortie/$b.txt") ECHEC $(grep -c 'ECHEC\]' "$sortie/$b.txt") erreurs $(grep -c 'SCRIPT ERROR' "$sortie/$b.txt") $(( $(date +%s) - t0 )) s $(grep -E '^BENCH' "$sortie/$b.txt" | tail -1 | cut -c1-60)" >> "$sortie/_bilan.txt"
done
echo FINI >> "$sortie/_bilan.txt"
