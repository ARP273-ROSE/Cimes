#!/bin/sh
# Compile la liaison Rust (mode optimisé) et la pose dans le projet Godot, sous le nom que
# moteur/cimes.gdextension attend pour ce système.
set -eu
ici=$(cd "$(dirname "$0")/.." && pwd)
"$ici/outils/cargo.sh" build --release -p cimes-godot -p cimes-outils
mkdir -p "$ici/moteur/bin"
cp "$ici/target/release/libcimes_godot.so" "$ici/moteur/bin/libcimes_godot.linux.$(uname -m | sed 's/aarch64/arm64/').so"
echo "posé : moteur/bin/"
