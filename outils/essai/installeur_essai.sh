#!/bin/sh
# Installeur Windows d'une version d'essai : outils/essai/installeur_essai.sh VERSION
# Prend le jeu exporté (moteur_exporte/ : outils/exporter_moteur.sh windows) et les stations de stations/,
# rend dist/Cimes-Setup-VERSION.exe. Inno Setup tourne dans un conteneur sans privilège.
set -eu
ici=$(cd "$(dirname "$0")/../.." && pwd)
version=${1:?version, par exemple 0.2.0-essai.2}
[ -f "$ici/outils/local.env" ] && . "$ici/outils/local.env"
hote=${CIMES_RACINE_HOTE:-$ici}
t=$ici/target/installeur
rm -rf "$ici/target/installeur"
mkdir -p "$t/jeu/stations" "$t/sortie"
cp "$ici/moteur_exporte/cimes_3d.exe" "$ici"/moteur_exporte/*.dll "$t/jeu/"
cp "$ici"/stations/*.cimes "$t/jeu/stations/"
cp "$ici/logo.ico" "$ici/outils/essai/installeur_essai.iss" "$t/"
chmod -R a+rwX "$t"
docker run --rm --cap-drop ALL --security-opt no-new-privileges -v "$hote/target/installeur":/work amake/innosetup \
    "/DVersionEssai=$version" installeur_essai.iss | tail -3
cp "$t/sortie/Cimes-Setup-$version.exe" "$ici/dist/"
ls -la "$ici/dist/Cimes-Setup-$version.exe"
