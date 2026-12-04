#!/bin/sh
# Reprend le moteur 3D (rendu, relief, remontées, physique, sons, module C++) depuis le dépôt
# du simulateur d'origine, à un commit donné, et le pose dans moteur/ et moteur_cpp/.
#
#   outils/reprendre_moteur.sh /chemin/du/depot [commit]
#
# Rien n'est retouché à la main dans moteur/ : ce qui est propre à Cimes vit dans
# moteur_cimes/ (posé par-dessus) et se rejoue à chaque reprise. Le commit repris est noté
# dans moteur/ORIGINE.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
depot=${1:?chemin du dépôt d\'origine}
commit=$(git -C "$depot" rev-parse "${2:-HEAD}")
[ -z "$(git -C "$ici" status --porcelain -- moteur moteur_cpp)" ] || { echo "moteur/ a des changements non commités" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$depot" archive "$commit" godot_project gdextension | tar -x -C "$tmp"
# les bibliothèques compilées ne sont pas versionnées : on garde celles déjà posées
mkdir -p "$tmp/garde"
[ -d "$ici/moteur/bin" ] && find "$ici/moteur/bin" -maxdepth 1 \( -name '*.so' -o -name '*.dll' -o -name '*.dylib' -o -name '*.wasm' \) -exec cp {} "$tmp/garde/" \;
rm -rf "$ici/moteur" "$ici/moteur_cpp"
mv "$tmp/godot_project" "$ici/moteur"
mv "$tmp/gdextension" "$ici/moteur_cpp"
mkdir -p "$ici/moteur/bin"
cp "$tmp/garde/"* "$ici/moteur/bin/" 2>/dev/null || true
printf 'commit %s\ndate %s\n' "$commit" "$(git -C "$depot" log -1 --format=%cs "$commit")" > "$ici/moteur/ORIGINE"
"$ici/outils/poser_cimes_dans_moteur.py"
echo "moteur repris au commit $commit"
