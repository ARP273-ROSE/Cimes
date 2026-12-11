## Banc de la marche pulsée (réglage « pulse » d'une ligne) : la ligne tourne `--duree` s (600 par défaut) ; elle doit
## s'arrêter en gare au moins deux fois, chaque arrêt au bon endroit (reste ~0), et atteindre sa pleine vitesse.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pulse.gd -- --mode=normal --station=X.cimes --lignes=clé
extends SceneTree

var _t_mes: int = 0
var _vmax: float = 0.0
var _v_prec: float = 0.0
var _arrets: int = 0
var _duree: int = 600
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _lg: Node = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--duree="):
			_duree = int(a.trim_prefix("--duree="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _poses(n: Node) -> int:
	var k: int = 0
	for c in n.get_children():
		if String(c.name).begins_with("P") and String(c.name).substr(1).is_valid_int():
			k += 1
	return k


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_PULSE " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		if _a_faire.size() != _seules.size():
			print("[ECHEC] lignes trouvées : %d sur %d" % [_a_faire.size(), _seules.size()])
			_ok = false
		_suivante()
		return
	if _lg == null:
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 300000:
			print("[ECHEC] %s : pas prête après 300 s" % _lg.name)
			_ok = false
			_suivante()
		return
	if _t_mes == 0:
		_t_mes = _f
		print("%s : %d véhicules, boucle %.0f m, pas %.0f m, pulsée %s, appuis %s" % [_lg.name, (_lg.get("_vehicules") as Array).size(),
			float(_lg.get("longueur_boucle")), float(_lg.call("_pas_pulse")), str(_lg.call("pulsee")), str(_lg.get("_pulse_appuis"))])
		for p in (_lg.get("pylones") as Array):
			var d: float = float(p["d"])
			var q: Vector3 = (_lg as Node3D).global_transform * Vector3(0.0, float(_lg.call("y_cable", d)), -d)
			print("  pylône à %.0f m : câble en %s (monde), sol de la ligne %.1f" % [d, str(q), float(_lg.call("terrain", d))])
		for pn in _lg.find_children("P*", "PyloneRemontee", false, false):
			print("  %s posé en %s (monde), cap %.1f°" % [pn.name, str((pn as Node3D).global_position.round()), rad_to_deg((pn as Node3D).rotation.y)])
		var vs: Array = _lg.get("_vehicules")
		if not vs.is_empty():
			var v0: Node = vs[0][0]
			print("  véhicule 0 : teinte « %s », sans_tige %s, échelle caisse %s" % [str(v0.get("teinte")), str(v0.get("sans_tige")),
				str((v0.get_node_or_null("Caisse") as Node3D).scale if v0.get_node_or_null("Caisse") != null else "?")])
		print("  groupe de sons : « %s »" % String(_lg.call("reglage", "groupe_son", "")))
		var k: float = float(_lg.call("reglage", "k_tracteur", 0.0))
		var pq: Dictionary = _lg.call("reglage", "piques", {})
		print("  tracteur : k = %.6f /m (surplus de flèche à mi-écart de 825 m : %.1f m) ; piques : %s" % [k, k * 412.5 * 412.5 * 0.5,
			str(pq.keys().map(func(e): return "%s×%d" % [e, (pq[e] as Array).size()]))])
		if not pq.is_empty():
			print("  pique PULSE tirée : " + str(PiquesRemontees.pique_paire("PULSE", _lg)[0]))
	var v: float = float(_lg.get("vitesse_reelle"))
	_vmax = maxf(_vmax, v)
	if v <= 0.0 and _v_prec > 0.0:
		_arrets += 1
		var s0: float = float((_lg.get("_vehicules") as Array)[0][1])
		print("arrêt %d à t=%.1f s : reste %.2f m" % [_arrets, (_f - _t_mes) / 60.0,
			float(_lg.call("_pas_pulse")) - fposmod(s0 - float(_lg.get("_pulse_ref")), float(_lg.call("_pas_pulse")))])
	_v_prec = v
	if (_f - _t_mes) % 600 == 0:
		print("t=%.0f s  v=%.2f m/s" % [(_f - _t_mes) / 60.0, v])
		if bool(_lg.get("axe_coude")):
			# (ligne coudée : véhicules près du coude, écart à l'axe décalé — doit rester ±voie/2)
			for e in (_lg.get("_vehicules") as Array):
				var vq: Vector3 = (e[0] as Node3D).position
				if absf(-vq.z - 3290.0) < 400.0:
					print("    véhicule à d=%.0f : x=%.1f, axe %.1f, côté %+.0f" % [-vq.z, vq.x, float(_lg.call("decalage_axe", -vq.z)), float(_lg.call("_cote", vq))])
		if _lg.has_method("tracteur_libre") and bool(_lg.call("tracteur_libre")):
			_mesurer_tracteur()
	if _f - _t_mes > 60 * _duree:
		_ok = _ok and _arrets >= 2 and _vmax > 6.5
		print("%s %s : %d arrêts en %d s, vitesse maxi %.2f m/s" % ["[OK]  " if _ok else "[ECHEC]", _lg.name, _arrets, _duree, _vmax])
		_lg = null
		_suivante()


## Téléphérique à tracteur libre : par voie, la cabine, l'écart maxi sous le porteur et la garde au sol mini.
func _mesurer_tracteur() -> void:
	for mi in _lg.find_children("TracteurLibre", "MeshInstance3D", true, false):
		var m: ArrayMesh = (mi as MeshInstance3D).mesh
		if m.get_surface_count() == 0:
			continue
		var vs: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var ecart: float = 0.0
		var d_e: float = 0.0
		var garde: float = INF
		var d_g: float = 0.0
		for k in range(0, vs.size(), 6):
			var q: Vector3 = vs[k]
			var d: float = -q.z
			var e: float = float(_lg.call("y_cable", d, true)) - q.y
			if e > ecart:
				ecart = e
				d_e = d
			var g: float = q.y - float(_lg.call("_sol", q.x, q.z))
			if g < garde:
				garde = g
				d_g = d
		var vh: Array = _lg.get("_vehicules")
		print("  tracteur %s : cabines à %.0f / %.0f m ; jusqu'à %.1f m sous le porteur (d = %.0f m) ; garde au sol mini %.1f m (d = %.0f m)" % [
			mi.get_parent().name if mi.get_parent() != _lg else "", float(vh[0][1]), float(vh[1][1]), ecart, d_e, garde, d_g])
