## Vues du vent (27/12/2026) : neige soufflée, manche à air, banderole, panaches, télésiège, par vents croissants, en une séance.
## Le banc choisit ses lieux : haut de la plus haute piste, tronçon de crête, première manche à air, première banderole
## haute. Le vent est imposé (Meteo.vent_force) en travers de la vue, de gauche à droite. À chaque vue : une capture, puis les
## appels de dessin et le temps d'image avec et sans la neige soufflée (NeigeSoufflee cachée), sur 40 images chacun.
##   godot --path moteur -s cimes/banc_vent_vues.gd -- --mode=normal --meteo=beau --heure-jeu=2026-02-15T11:00 \
##       --station=X.cimes --sorties=DOSSIER [--ligne=CLÉ] [--vues=piste,crete,manche,banderole,panaches,siege]
## Rendu de la page web : godot_args --rendering-driver opengl3.
## Échec : station pas chargée, ou neige soufflée calculée par vent faible.
extends SceneTree

const T_POSE: float = 6.0                # s réelles avant la capture
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _depart: int = 0
var _sorties: String = "../build/vent_vues"
var _cle: String = ""
var _seules: PackedStringArray = PackedStringArray()
var _cam: Camera3D = null
var _suite: Array = []                   # [nom, lieu, vent, rafales, mode]
var _k: int = -1
var _t: float = 0.0
var _pose: bool = false
var _mes: Array = []
var _ok: bool = true
var _lg: LigneRemontee = null
var _ns: Node3D = null
var _prec: String = ""


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sorties="):
			_sorties = a.get_slice("=", 1)
		elif a.begins_with("--ligne="):
			_cle = a.get_slice("=", 1)
		elif a.begins_with("--vues="):
			_seules = a.get_slice("=", 1).split(",", false)
	for e in [["piste_00", "piste", 0.0, 0.0, "beau"], ["piste_10", "piste", 10.0, 13.0, "beau"], ["piste_14", "piste", 14.0, 18.0, "beau"],
			["piste_20", "piste", 20.0, 26.0, "beau"], ["piste_30", "piste", 30.0, 38.0, "beau"],
			["piste_n00", "piste", 0.0, 0.0, "neige"], ["piste_n10", "piste", 10.0, 14.0, "neige"], ["piste_n20", "piste", 20.0, 26.0, "neige"],
			["piste_n30", "piste", 30.0, 38.0, "neige"],
			["crete_14", "crete", 14.0, 18.0, "beau"], ["crete_20", "crete", 20.0, 26.0, "beau"],
			["manche_02", "manche", 2.0, 2.5, "beau"], ["manche_05", "manche", 5.0, 6.0, "beau"], ["manche_15", "manche", 15.0, 20.0, "beau"],
			["banderole_00", "banderole", 0.0, 0.0, "beau"], ["banderole_18", "banderole", 18.0, 22.0, "beau"],
			["panaches_00", "panaches", 0.0, 0.0, "beau"], ["panaches_22", "panaches", 22.0, 28.0, "beau"],
			["siege_14", "siege", 14.0, 18.0, "beau"], ["siege_n20", "siege", 20.0, 26.0, "neige"]]:
		if _seules.is_empty() or String(e[1]) in _seules:
			_suite.append(e)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _fin() -> void:
	print("BANC_VENT_VUES %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _sol(x: float, z: float) -> float:
	return _main.relief.hauteur_sol(x, z)


## [œil, point visé, pied du skieur]
func _lieu(nom: String) -> Array:
	var am = _main.domaine.ambiance
	match nom:
		"piste":
			var haut: float = -INF
			var r: Array = []
			for ax in _main.domaine._axes:
				var a: PackedVector2Array = ax
				var i: int = 0
				while i + 1 < a.size():
					var h: float = _sol(a[i].x, a[i].y)
					var d: Vector2 = (a[i + 1] - a[i]).normalized() * 40.0
					var p: float = (h - _sol(a[i].x + d.x, a[i].y + d.y)) / 40.0
					if is_finite(h) and p > 0.12 and p < 0.30 and h > haut and _main.relief.dans_le_bloc(a[i].x, a[i].y, 200.0):
						haut = h
						r = [Vector3(a[i].x, h + 1.7, a[i].y), Vector3(a[i].x + d.x * 0.5, _sol(a[i].x + d.x * 0.5, a[i].y + d.y * 0.5) + 0.8, a[i].y + d.y * 0.5)]
					i += 3
			return r
		"crete":
			var best: Array = []
			for c in am.cretes:
				if (c as Array).size() >= 3 and (best.is_empty() or (c[0][0] as Vector3).y > (best[0][0] as Vector3).y):
					best = c
			if best.is_empty():
				return []
			var m: Vector3 = best[best.size() / 2][0]
			var n: Vector2 = best[best.size() / 2][1]
			var q: Vector3 = m - Vector3(n.x, 0, n.y) * 14.0 + Vector3(-n.y, 0, n.x) * 9.0
			return [Vector3(q.x, _sol(q.x, q.z) + 1.7, q.z), m + Vector3(0, 0.5, 0)]
		"manche":
			if am.manches.is_empty():
				return []
			var b: Vector3 = am.manches[0]
			for a in range(8):
				var e: Vector3 = b + Vector3(cos(a * PI / 4.0), 0, sin(a * PI / 4.0)) * 11.0
				e.y = _sol(e.x, e.z) + 2.0
				if absf(e.y - 2.0 - b.y) < 3.0 and not am.dir.dans_bati(Vector2(e.x, e.z), 2.0):
					return [e, b + Vector3(0, 4.6, 0)]
			return [b + Vector3(9, 3, 6), b + Vector3(0, 4.6, 0)]
		"banderole":
			if am.ralentis.is_empty():
				return []
			var p2: Vector3 = am.ralentis[0][0]
			var t: Vector2 = am.ralentis[0][1]
			return [p2 - Vector3(t.x, 0, t.y) * 3.2 + Vector3(-t.y, 0, t.x) * 1.2 + Vector3(0, 1.9, 0), p2 + Vector3(0, 1.4, 0)]
		"panaches":
			var o: Array = _lieu("manche") if not am.manches.is_empty() else _lieu("piste")
			var e3: Vector3 = (o[0] as Vector3) + Vector3(0, 60, 0)
			# vers le plus haut sommet à moins de 5 km
			var v3: Vector3 = e3 + Vector3(0, 0, -1000)
			var hm: float = -INF
			for a in range(36):
				for k in range(4, 26):
					var g: Vector2 = Vector2(e3.x, e3.z) + Vector2.from_angle(a * PI / 18.0) * 200.0 * k
					if _main.relief.dans_le_bloc(g.x, g.y):
						var hh: float = _sol(g.x, g.y)
						if hh > hm:
							hm = hh
							v3 = Vector3(g.x, hh, g.y)
			return [e3, v3]
		"siege":
			if _lg == null or not _lg.pret:
				return []
			var iv: int = -1
			var ec: float = INF
			for i in range(_lg._vehicules.size()):
				var p4: Vector3 = _lg._point_cable(float(_lg._vehicules[i][1]))[0]
				var d4: float = absf(-p4.z - _lg.longueur_h() * 0.6)
				if signf(p4.x) == signf(_lg._x_brin(true)) and d4 < ec:
					ec = d4
					iv = i
			var vh: Node3D = _lg._vehicules[iv][0]
			var tg: Vector3 = _lg.global_basis * Vector3(0, 0, -1)
			return [vh.global_position + Vector3(0, -1.7, 0) + tg * 1.0, vh.global_position + tg * 20.0 + Vector3(0, -3.0, 0)]
	return []


func _regler(e: Array, l: Array) -> void:
	var d: Vector3 = ((l[1] as Vector3) - (l[0] as Vector3)) * Vector3(1, 0, 1)
	var w: Vector3 = d.normalized().cross(Vector3.UP)          # vers la droite de l'image
	Meteo.vent_force = [e[2], fposmod(rad_to_deg(atan2(w.x, -w.z)) - 180.0, 360.0), e[3]]
	Meteo.mode = e[4]
	Meteo._calculer()


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 240000:
			print("[ECHEC] station chargée")
			_ok = false
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _t0 < 40000 or _main.domaine == null or _main.domaine.ambiance == null or _main.remontees == null or not _main.remontees.pret:
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 20000.0
		get_root().add_child(_cam)
		_ns = _main.get_node_or_null("NeigeSoufflee")
		DirAccess.make_dir_recursive_absolute(_sorties)
		print("VENT manches à air : %d ; banderoles : %d ; crêtes : %d" % [_main.domaine.ambiance.manches.size(), _main.domaine.ambiance.ralentis.size(), _main.domaine.ambiance.cretes.size()])
		RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	_cam.make_current()
	var dt: float = get_root().get_process_delta_time()
	_t += dt
	if _k < 0:
		_suivante()
		return
	var e: Array = _suite[_k]
	if String(e[1]) == "siege":
		var l: Array = _lieu("siege")
		if l.is_empty():
			if _t > 200.0:
				print("VENT %s : ligne pas prête" % e[0])
				_suivante()
			elif _t > T_POSE:
				_pose = false
			return
		if not _pose:
			_pose = true
			_t = 0.0
			_regler(e, l)
		_cam.look_at_from_position(l[0], l[1], Vector3.UP)
	if _t < (25.0 if String(e[0]) == "panaches_22" else T_POSE):
		return
	if _mes.is_empty():
		get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, e[0]])
	# mesure : 40 images avec, 40 sans
	var vp: RID = get_root().get_viewport_rid()
	_mes.append([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp)])
	if _ns != null and _mes.size() >= 40:
		_ns.set_process(false)
		_ns.visible = false
	if _mes.size() >= 80:
		var a: Array = [0.0, 0.0, 0.0]
		var b: Array = [0.0, 0.0, 0.0]
		for i in range(30):
			for j in range(3):
				a[j] += float(_mes[i + 8][j]) / 30.0
				b[j] += float(_mes[i + 48][j]) / 30.0
		print("VENT %s : u %.1f m/s, flux possible %.3f, visibilité %.0f m | avec : %.0f appels, GPU %.2f ms, rendu CPU %.2f ms | sans : %.0f, %.2f, %.2f" % [e[0],
			Meteo.vent_monde(Time.get_ticks_msec() / 1000.0, _cam.global_position.y).length(), _ns.get("q_max") if _ns != null else 0.0,
			Meteo.DENSITE_VIS / maxf(Meteo.densite_voile(), 1e-6), a[0], a[1], a[2], b[0], b[1], b[2]])
		_ns.set_process(true)
		if _main.sons_ski != null:
			var ssk: SonsSki = _main.sons_ski
			var bord: String = ""
			for cle in SonsSki.ABRIS:
				bord += " %s %.0f/%.0f" % ["dehors" if cle == "" else cle, SonsSki.ABRIS[cle][0], SonsSki.ABRIS[cle][1]]
			print("VENT   son : vent %.1f m/s, air %.1f m/s, abri %.0f/%.0f dB → grave %.1f, aigu %.1f dB ; (abris :%s)" % [ssk.u_meteo, ssk.u_air, ssk.abri[0], ssk.abri[1],
				SonsSkieur.rafales_db[0], SonsSkieur.rafales_db[1], bord])
		if _ns.get("_pan") != null:
			print("VENT   panaches : %d sur %d arêtes" % [_ns.get("_pan").multimesh.instance_count, _ns.get("_cretes").size()])
		_ns.set("_t", 0.0)
		_suivante()


func _suivante() -> void:
	if _k >= 0 and float(_suite[_k][2]) < 1.0 and _ns != null and _ns.get("_nappe") != null and bool(_ns.get("_souffle")):
		_ok = false
		print("[ECHEC] neige soufflée calculée par vent nul")
	_k += 1
	_mes.clear()
	_pose = false
	_t = 0.0
	if _k >= _suite.size():
		_fin()
		return
	var e: Array = _suite[_k]
	if String(e[1]) == "siege":
		if _lg == null:
			_lg = _main.remontees._ligne_nommee(_cle)
			if _lg != null:
				_main.aller_a_remontee(_lg)
		if _lg == null:
			print("VENT pas de ligne « %s »" % _cle)
			_suivante()
		return
	var l: Array = _lieu(e[1])
	if l.is_empty():
		print("VENT %s : lieu introuvable" % e[0])
		_suivante()
		return
	if _prec != String(e[1]):
		# (le skieur derrière la caméra : le détail du sol et le décor se posent autour de lui)
		_prec = e[1]
		var der: Vector3 = (l[0] as Vector3) - ((l[1] as Vector3) - (l[0] as Vector3)).normalized() * 5.0
		_main.skieur.activer(Vector3(der.x, _sol(der.x, der.z) + 0.3, der.z), 0.0)
		_t = -8.0            # (s de plus : le détail se pose)
	_cam.look_at_from_position(l[0], l[1], Vector3.UP)
	_regler(e, l)
