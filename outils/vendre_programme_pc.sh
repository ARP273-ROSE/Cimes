#!/bin/sh
# Copie le programme PC du Simulateur Perce-Neige (pupitre Qt, physique, sons) dans programme_pc/, à une
# version figée de son dépôt public. Cimes le lance pour les stations à funiculaire, avec son propre moteur 3D.
# Jamais dans le dépôt (certificat racine et clé publique de l'autre programme) : la fabrication le pose dans
# sortie/commun/, d'où l'installeur le copie dans app/programme_pc/perce_neige.
#   sh outils/vendre_programme_pc.sh latest|v1.92.0 DOSSIER_PARENT
set -eu
REF="${1:?version du Simulateur Perce-Neige (étiquette git)}"
PARENT="${2:?dossier où poser perce_neige/}"
# « latest » : étiquette de la dernière Release publiée (le dépôt n'en garde qu'une, les anciennes étiquettes disparaissent)
if [ "$REF" = latest ]; then
    REF=$(curl -fsSL --retry 4 --retry-all-errors --retry-delay 15 ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} \
        https://api.github.com/repos/ARP273-ROSE/perce-neige-sim/releases/latest \
        | python3 -c "import json,sys; print(json.load(sys.stdin)['tag_name'])")
    echo "Simulateur Perce-Neige : dernière Release $REF"
fi
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git clone -q --depth 1 --branch "$REF" https://github.com/ARP273-ROSE/perce-neige-sim.git "$TMP/pn"
mkdir -p "$PARENT"
DEST="$(cd "$PARENT" && pwd)/perce_neige"
rm -rf "$DEST"
mkdir -p "$DEST"
for f in perce_neige_sim.py godot_bridge.py pupitre_remontee.py reporting.py updater.py autoupdate.py bugreport.py \
         interface_kit.py pack_hd.py profil_coupe.py piques_avis.py contexte_tls.py signature_maj.py \
         racines_isrg.pem logo.ico logo.png kit.json VERSION LICENSE; do
    [ -f "$TMP/pn/$f" ] && cp "$TMP/pn/$f" "$DEST/"
done
cp -r "$TMP/pn/polices" "$TMP/pn/sons" "$DEST/"
echo "$REF $(git -C "$TMP/pn" rev-parse HEAD)" > "$DEST/ORIGINE"
du -sh "$DEST"
