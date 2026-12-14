#!/bin/sh
# Banc des fils de construction (moteur_cimes/banc_fils.gd) répété : N chargements d'une station sous écran virtuel,
# chacun dans un processus neuf. Compte les chargements réussis et ceux où la sortie montre une erreur de script, une
# erreur du moteur ou un plantage ; garde la sortie de chacun dans DOSSIER.
#   outils/banc_fils.sh STATION.cimes N DOSSIER [--lignes=K] [--attente=S]
set -u
station=$(realpath "$1"); n=$2; dos=$3; shift 3
mkdir -p "$dos"
racine=$(cd "$(dirname "$0")/.." && pwd)
ok=0; err=0
i=1
while [ "$i" -le "$n" ]; do
	j="$dos/chargement_$i.log"
	t0=$(date +%s)
	timeout 3600 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 320x240 --fixed-fps 60 \
		--path "$racine/moteur" -s cimes/banc_fils.gd -- --mode=normal --depart=domaine --station="$station" "$@" >"$j" 2>&1
	code=$?
	t1=$(date +%s)
	if grep -qE "SCRIPT ERROR|^ERROR:|handle_crash|Program crashed|double free|Segmentation|Aborted|free\(\): " "$j"; then
		etat=ERREUR; err=$((err + 1))
	elif [ "$code" -eq 0 ] && grep -q "BANC_FILS OK" "$j"; then
		etat=OK; ok=$((ok + 1))
	else
		etat="ECHEC(code $code)"; err=$((err + 1))
	fi
	echo "chargement $i : $etat en $((t1 - t0)) s — $(grep -h '^BANC_FILS' "$j" | tail -1)"
	i=$((i + 1))
done
echo "BANC_FILS_SERIE $ok/$n sans erreur"
[ "$err" -eq 0 ]
