#!/bin/bash
# Banc de la dameuse pilotée à deux, sur un relais réel (moteur/cimes/banc_dameuse_reseau.gd) :
#   outils/banc_dameuse_reseau.sh wss://hote/reseau DOSSIER_DE_SORTIE
# A crée un salon de test (station « banc-dameuse »), B le rejoint avec son code. Les deux jeux s'arrêtent d'eux-mêmes
# en quittant le salon ; au délai, ils sont tués (la connexion tombe avec eux) : aucun client ne reste connecté.
set -u
URL="$1"
SORTIE="$(realpath -m "$2")"
cd "$(dirname "$0")/../moteur"
rm -rf "$SORTIE" && mkdir -p "$SORTIE"
G="timeout 900 godot --headless --fixed-fps 60 --path . -s cimes/banc_dameuse_reseau.gd --"
$G --role=A --url="$URL" --sortie="$SORTIE" > "$SORTIE/A.log" 2>&1 &
PA=$!
for _ in $(seq 1 600); do
	[ -s "$SORTIE/code.txt" ] && break
	kill -0 $PA 2>/dev/null || break
	sleep 1
done
if [ ! -s "$SORTIE/code.txt" ]; then
	echo "pas de code de salon"; kill $PA 2>/dev/null; wait $PA; exit 1
fi
$G --role=B --url="$URL" --sortie="$SORTIE" --code="$(cat "$SORTIE/code.txt")" > "$SORTIE/B.log" 2>&1 &
PB=$!
wait $PA; RA=$?
wait $PB; RB=$?
grep -h -E "^\[(OK|ECHEC)|^BANC_DAMEUSE_RESEAU" "$SORTIE/A.log" "$SORTIE/B.log"
echo "A=$RA B=$RB"
[ $RA -eq 0 ] && [ $RB -eq 0 ]
