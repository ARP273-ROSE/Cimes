#!/bin/sh
# Rapporte dans moteur/ et moteur_cpp/ ce qui a changé dans le dépôt du simulateur d'origine
# depuis le commit noté dans moteur/ORIGINE, jusqu'à un commit donné.
#
#   outils/reprendre_moteur.sh /chemin/du/depot [commit]      applique les changements
#   outils/reprendre_moteur.sh --essai /chemin/du/depot [commit]   dit seulement si ça passe
#
# Depuis le 05/12/2026 le moteur de Cimes n'est plus une copie : il est retourné pièce par
# pièce autour du modèle commun d'appareil. On ne remplace donc plus moteur/ en bloc ; on y
# applique la différence de l'origine. Ce qui ne s'applique pas (zone modifiée des deux côtés)
# est laissé dans des fichiers .rej à reprendre à la main, et le commit n'est pas noté.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
essai=non
[ "${1:-}" = "--essai" ] && { essai=oui; shift; }
depot=${1:?chemin du dépôt d\'origine}
commit=$(git -C "$depot" rev-parse "${2:-HEAD}")
base=$(sed -n 's/^commit //p' "$ici/moteur/ORIGINE")
[ -n "$base" ] || { echo "moteur/ORIGINE illisible" >&2; exit 1; }
[ "$base" != "$commit" ] || { echo "déjà au commit $commit"; exit 0; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$depot" diff --binary "$base" "$commit" -- godot_project > "$tmp/moteur.diff"
git -C "$depot" diff --binary "$base" "$commit" -- gdextension > "$tmp/cpp.diff"
appliquer() { # fichier, dossier, option
    [ -s "$1" ] || return 0
    git -C "$ici" apply -p2 --directory="$2" "$3" "$1"
}
if [ "$essai" = oui ]; then
    if appliquer "$tmp/moteur.diff" moteur --check && appliquer "$tmp/cpp.diff" moteur_cpp --check; then
        echo "la différence $base..$commit s'applique sans conflit"
        exit 0
    fi
    echo "la différence $base..$commit ne s'applique pas telle quelle" >&2
    exit 2
fi
[ -z "$(git -C "$ici" status --porcelain -- moteur moteur_cpp)" ] || { echo "moteur/ a des changements non commités" >&2; exit 1; }
reste=0
appliquer "$tmp/moteur.diff" moteur --reject || reste=1
appliquer "$tmp/cpp.diff" moteur_cpp --reject || reste=1
if [ "$reste" = 1 ]; then
    echo "conflits : voir les fichiers .rej, puis noter le commit $commit dans moteur/ORIGINE" >&2
    exit 2
fi
printf 'commit %s\ndate %s\n' "$commit" "$(git -C "$depot" log -1 --format=%cs "$commit")" > "$ici/moteur/ORIGINE"
"$ici/outils/poser_cimes_dans_moteur.py"
echo "moteur porté au commit $commit"
