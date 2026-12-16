## Données 3D déduites par la porte (images du relief, lignes, tables) : mêmes octets sur un seul fil (chemin de la page
## web) et sur N fils, fichier par fichier, et durée de chacun ; de même pour les deux images du relief seules.
## Station ouverte par la porte (--station=X.cimes), faite pour le cœur seul (sans moteur/domaine.json).
##   godot --headless --path moteur -s cimes/banc_porte_fils.gd -- --station=X.cimes [--fils=N]
## Sortie : « CIMES_PORTE_FILS {…} » ; code 1 si les octets diffèrent ou si la station n'a pas de relief.
extends SceneTree


func _initialize() -> void:
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	var P: GDScript = load("res://cimes/porte.gd")
	if porte == null or porte.station == null:
		print("CIMES_PORTE_FILS {\"ok\": false, \"raison\": \"station non ouverte\"}")
		quit(1)
		return
	var n_fils: int = maxi(2, OS.get_processor_count() - 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fils="):
			n_fils = maxi(2, int(a.trim_prefix("--fils=")))
	var e: PackedFloat64Array = porte.station.relief()
	var nx: int = int(e[7])
	var nz: int = int(e[8])
	var h: PackedFloat32Array = porte.station.grille_hauteurs(e[0], e[1], e[6], nx, nz)
	var base: float = floorf(e[4]) - 1.0
	var ech: float = maxf(0.1, (e[5] - base) / 65000.0)
	var res: Dictionary = {"nx": nx, "nz": nz, "fils": n_fils}
	var ok: bool = true
	for sorte in ["hauteurs", "teinte"]:
		var sorties: Array = []
		for f in [1, n_fils]:
			P.fils_porte_imposes = f
			var t: int = Time.get_ticks_usec()
			var o: PackedByteArray = P._image_hauteurs(h, nx, nz, base, ech) if sorte == "hauteurs" \
				else P._image_teinte(h, nx, nz, e[6])
			res["%s_%d_fil_ms" % [sorte, f]] = (Time.get_ticks_usec() - t) / 1000
			sorties.append(o)
		var pareil: bool = not (sorties[0] as PackedByteArray).is_empty() and sorties[0] == sorties[1]
		res["%s_identiques" % sorte] = pareil
		ok = ok and pareil
	# déduction entière, deux fois
	var sorties_d: Array = []
	for f2 in [1, n_fils]:
		P.fils_porte_imposes = f2
		var t2: int = Time.get_ticks_usec()
		sorties_d.append(porte._deduire_3d(porte.station))
		res["deduction_%d_fil_ms" % f2] = (Time.get_ticks_usec() - t2) / 1000
	P.fils_porte_imposes = -1
	var d0: Dictionary = sorties_d[0]
	var d1: Dictionary = sorties_d[1]
	var differents: Array = []
	for cle in d0:
		if not d1.has(cle) or d0[cle] != d1[cle]:
			differents.append(cle)
	if d0.is_empty() or d0.size() != d1.size():
		differents.append("(nombre de fichiers)")
	res["deduction_fichiers"] = d0.size()
	res["deduction_differents"] = differents
	ok = ok and differents.is_empty()
	res["ok"] = ok
	print("CIMES_PORTE_FILS ", JSON.stringify(res))
	quit(0 if ok else 1)
