#!/bin/sh
# Compile le module de calcul (moteur_cpp) pour le navigateur, dans l'image publique d'Emscripten de la version
# qu'emploient les modèles d'export de Godot 4.6 (4.0.20). Sortie : moteur_cpp/bin_local/libperce_neige.web.*.wasm,
# que outils/exporter_web.sh joint à la page. Conteneur sans privilège, qui ne voit que le dépôt.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$ici/outils/local.env" ] && . "$ici/outils/local.env"
hote=${CIMES_RACINE_HOTE:-$ici}
exec docker run --rm --cap-drop ALL --security-opt no-new-privileges --user "$(stat -c %u:%g "$ici")" \
    -e HOME=/tmp -e EM_CACHE=/tmp/emcache -v "$hote":/src -w /src/moteur_cpp emscripten/emsdk:4.0.20 \
    sh -c 'pip install -q --user scons && /tmp/.local/bin/scons platform=web target=template_release threads=no -j4'
