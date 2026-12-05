#!/bin/sh
# Exporte le moteur 3D (exécutable Godot autonome, sans aucune donnée de station) dans moteur_exporte/.
#
#   outils/exporter_moteur.sh linux      exécutable Linux x86_64 (bibliothèques : outils/construire_moteur.sh)
#   outils/exporter_moteur.sh windows    exécutable Windows x86_64, compilé d'ici (image cimes-windows :
#                                        docker build -t cimes-windows -f outils/Dockerfile.windows outils)
#
# Il faut les modèles d'export de Godot 4.6.3 (Éditeur → Gérer les modèles d'export, ou le dossier
# ~/.local/share/godot/export_templates/4.6.3.stable/). Le module C++ se compile avec godot-cpp
# (branche godot-4.5-stable) cloné dans moteur_cpp/godot-cpp.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$ici/outils/local.env" ] && . "$ici/outils/local.env"
hote=${CIMES_RACINE_HOTE:-$ici}
systeme=${1:?linux ou windows}
mkdir -p "$ici/moteur_exporte"
case "$systeme" in
linux)
    preset="Linux x86_64"; sortie=cimes_3d.x86_64
    [ -f "$ici/moteur/bin/libperce_neige.linux.template_release.x86_64.so" ] \
        || cp "$ici/moteur/bin/libperce_neige.linux.template_debug.x86_64.so" "$ici/moteur/bin/libperce_neige.linux.template_release.x86_64.so"
    ;;
windows)
    preset="Windows x86_64"; sortie=cimes_3d.exe
    CIMES_IMAGE=cimes-windows CIMES_ENV=CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER=x86_64-w64-mingw32-gcc \
        "$ici/outils/cargo.sh" build --release --locked -p cimes-godot -p cimes-outils --target x86_64-pc-windows-gnu
    docker run --rm --cap-drop ALL --security-opt no-new-privileges --user "$(stat -c %u:%g "$ici")" -e HOME=/tmp \
        -v "$hote":/src -w /src/moteur_cpp cimes-windows sh -c \
        'for c in template_debug template_release; do scons platform=windows arch=x86_64 use_mingw=yes target=$c -j4 || exit 1; done' >/dev/null
    cp "$ici/target/x86_64-pc-windows-gnu/release/cimes_godot.dll" "$ici/moteur/bin/cimes_godot.windows.x86_64.dll"
    cp "$ici"/moteur_cpp/bin_local/libperce_neige.windows.template_*.x86_64.dll "$ici/moteur/bin/"
    ;;
*) echo "système inconnu : $systeme" >&2; exit 2 ;;
esac
rm -f "$ici/moteur_exporte/$sortie"
godot --headless --path "$ici/moteur" --export-release "$preset" "$ici/moteur_exporte/$sortie" 2>&1 | grep -E "ERROR|WARNING: .*export|savepack" | head -20 || true
[ -s "$ici/moteur_exporte/$sortie" ] || { echo "export échoué" >&2; exit 1; }
ls -l "$ici/moteur_exporte"
