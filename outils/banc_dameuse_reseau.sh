#!/bin/bash
# Banc de la dameuse pilotée à deux, sur un relais réel (moteur/cimes/banc_dameuse_reseau.gd) :
#   outils/banc_dameuse_reseau.sh DOSSIER_DE_SORTIE                      relais LOCAL (défaut, hors ligne)
#   outils/banc_dameuse_reseau.sh DOSSIER_DE_SORTIE --relais-public=wss://hote/reseau   relais public, choix explicite
# Par défaut, un relais local (reseau/relais/relais.py, python3 + websockets) est lancé sur 127.0.0.1 et arrêté à la
# fin : jamais le relais public sans --relais-public. A crée un salon de test (station « banc-dameuse »), B le rejoint
# avec son code. Les deux jeux s'arrêtent d'eux-mêmes en quittant le salon ; au délai, ils sont tués (la connexion
# tombe avec eux) : aucun client ne reste connecté. GODOT : exécutable de Godot (défaut : godot).
set -u
SORTIE="$(realpath -m "$1")"
URL=""
PUBLIC=""
for a in "${@:2}"; do
	case "$a" in
		--relais-public=*) URL="${a#--relais-public=}"; PUBLIC="--relais-public" ;;
		*) echo "argument inconnu : $a (relais public : --relais-public=wss://…)"; exit 2 ;;
	esac
done
cd "$(dirname "$0")/../moteur"
rm -rf "$SORTIE" && mkdir -p "$SORTIE"
PR=""
if [ -z "$URL" ]; then
	PORT=$((19300 + RANDOM % 300))
	python3 ../reseau/relais/relais.py --hote 127.0.0.1 --port "$PORT" > "$SORTIE/relais.log" 2>&1 &
	PR=$!
	URL="ws://127.0.0.1:$PORT"
	sleep 2
	echo "relais local : $URL"
fi
arreter_relais() { [ -n "$PR" ] && kill "$PR" 2>/dev/null; }
G="timeout 900 ${GODOT:-godot} --headless --fixed-fps 60 --path . -s cimes/banc_dameuse_reseau.gd --"
$G --role=A --url="$URL" $PUBLIC --sortie="$SORTIE" > "$SORTIE/A.log" 2>&1 &
PA=$!
for _ in $(seq 1 600); do
	[ -s "$SORTIE/code.txt" ] && break
	kill -0 $PA 2>/dev/null || break
	sleep 1
done
if [ ! -s "$SORTIE/code.txt" ]; then
	echo "pas de code de salon"; kill $PA 2>/dev/null; wait $PA; arreter_relais; exit 1
fi
$G --role=B --url="$URL" $PUBLIC --sortie="$SORTIE" --code="$(cat "$SORTIE/code.txt")" > "$SORTIE/B.log" 2>&1 &
PB=$!
wait $PA; RA=$?
wait $PB; RB=$?
arreter_relais
grep -h -E "^\[(OK|ECHEC)|^BANC_DAMEUSE_RESEAU" "$SORTIE/A.log" "$SORTIE/B.log"
echo "A=$RA B=$RB"
[ $RA -eq 0 ] && [ $RB -eq 0 ]
