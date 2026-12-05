#!/bin/sh
# Compile la liaison Rust (mode optimisé) et la pose dans le projet Godot, sous le nom que
# banc_coeur/cimes.gdextension attend pour ce système.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
"$ici/outils/cargo.sh" build --release -p cimes-godot -p cimes-outils
mkdir -p "$ici/banc_coeur/bin"
cp "$ici/target/release/libcimes_godot.so" "$ici/banc_coeur/bin/libcimes_godot.linux.$(uname -m | sed 's/aarch64/arm64/').so"
if [ -d "$ici/moteur/bin" ]; then
    cp "$ici/banc_coeur/bin/"libcimes_godot.linux.*.so "$ici/moteur/bin/"
fi
echo "posé : banc_coeur/bin/ et moteur/bin/"
