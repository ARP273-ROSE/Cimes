#!/bin/sh
# Lance cargo dans l'image figée du projet (outils/Dockerfile.rust).
# Usage : outils/cargo.sh test | clippy --all-targets | run -p cimes-outils --release -- hote …
# Le conteneur ne voit que le dépôt et le cache des dépendances ; ni root, ni privilège.
#
# Réglages propres à une machine : fichier outils/local.env (non versionné), par exemple quand
# on pilote le Docker de l'hôte depuis un conteneur (les chemins montés sont alors ceux de l'hôte) :
#   CIMES_RACINE_HOTE=/chemin/sur/l/hote/Cimes
#   CIMES_CACHE_HOTE=/chemin/sur/l/hote/cache-cargo
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$ici/outils/local.env" ] && . "$ici/outils/local.env"
hote=${CIMES_RACINE_HOTE:-$ici}
cache=${CIMES_CACHE_HOTE:-$ici/target/cache-cargo}
exec docker run --rm --cap-drop ALL --security-opt no-new-privileges \
  --user "$(stat -c %u:%g "$ici")" -e HOME=/tmp -e CARGO_HOME=/cargo \
  -v "$hote":/src -v "$cache":/cargo \
  ${CIMES_MONTAGE:+-v "$CIMES_MONTAGE"} \
  -w /src -e CARGO_TERM_COLOR=never ${CIMES_ENV:+-e "$CIMES_ENV"} "${CIMES_IMAGE:-cimes-rust}" cargo "$@"
