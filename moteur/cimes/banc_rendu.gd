## Coût du rendu à l'écran, couche par couche : le jeu s'ouvre à ski (comme banc_fluidite), attend la construction des
## remontées proches, puis mesure N images pour chaque état — tout affiché, puis une couche cachée à la fois (remontées,
## ombres du soleil, skieurs des pistes, décor, domaine skiable), chaque couche remise avant la suivante. Par état :
## image (ms), rendu côté processeur et côté carte graphique (mesures de Godot sur la fenêtre), appels de dessin,
## primitives, objets. L'écart à « tout » donne la part de la couche. Cran de qualité imposé (--cran=N) pour que le
## jeu ne change pas de réglages pendant la mesure.
##   godot --path moteur [--rendering-driver opengl3] --resolution 1920x1080 --fixed-fps 60 -s cimes/banc_rendu.gd -- \
##       --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 --cran=1 --station=X.cimes [--images=300]
## Sortie : une ligne « CIMES_RENDU {…} » par état. Sans écran : refus (rien à mesurer).
extends SceneTree
var _main: Node
var _f: int = 0
var _e: int = 0
var _n: int = 300
var _etats: Array = ["tout", "sans_remontees", "sans_ombres", "sans_skieurs_pistes", "sans_decor", "sans_domaine", "tout"]
var _k: int = -1
var _f_etat: int = 0
var _t: int = 0
var _mes: Dictionary = {}
var _cache: Array = []                   # [nœud, visible d'avant] de l'état en cours
var _ombre: DirectionalLight3D = null


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("CIMES_RENDU {\"ok\": false, \"raison\": \"sans écran\"}")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			_n = maxi(30, int(a.trim_prefix("--images=")))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var t: int = Time.get_ticks_usec()
	if _e == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_e = _f
		_t = t
		return
	if _f < _e + 1800:           # (30 s de jeu laissées à la construction, comme banc_fluidite)
		_t = t
		return
	if _k < 0 or _f - _f_etat >= 60 + _n:
		if _k >= 0:
			_rendre()
		_k += 1
		if _k >= _etats.size():
			quit(0)
			return
		_appliquer(String(_etats[_k]))
		_f_etat = _f
		_mes = {"image": 0.0, "cpu": 0.0, "gpu": 0.0, "appels": 0.0, "primitives": 0.0, "objets": 0.0, "pire": 0.0}
		_t = t
		return
	if _f - _f_etat > 60:        # (60 images laissées au changement d'état)
		var vp: RID = get_root().get_viewport_rid()
		var d: float = (t - _t) / 1000.0
		_mes["image"] += d
		_mes["pire"] = maxf(float(_mes["pire"]), d)
		_mes["cpu"] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		_mes["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_mes["appels"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_mes["primitives"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		_mes["objets"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	_t = t


func _rendre() -> void:
	var out: Dictionary = {"etat": _etats[_k], "pilote": RenderingServer.get_current_rendering_driver_name(),
		"methode": RenderingServer.get_current_rendering_method(), "images": _n}
	for c in _mes:
		out[c] = snappedf(float(_mes[c]) / (1.0 if c == "pire" else float(_n)), 0.01)
	print("CIMES_RENDU ", JSON.stringify(out))
	for e in _cache:
		if is_instance_valid(e[0]):
			if e[0] is DirectionalLight3D:
				(e[0] as DirectionalLight3D).shadow_enabled = e[1]
			else:
				(e[0] as Node3D).visible = e[1]
	_cache.clear()


func _appliquer(etat: String) -> void:
	var noeuds: Array = []
	match etat:
		"sans_remontees":
			noeuds = [_main.get("remontees")]
		"sans_skieurs_pistes":
			noeuds = _main.find_children("*", "SkieursPistes", true, false)
		"sans_decor":
			noeuds = [_main.get("decor")]
		"sans_domaine":
			noeuds = [_main.find_child("DomaineSkiable", true, false)]
		"sans_ombres":
			for l in _main.find_children("*", "DirectionalLight3D", true, false):
				_cache.append([l, (l as DirectionalLight3D).shadow_enabled])
				(l as DirectionalLight3D).shadow_enabled = false
	for nd in noeuds:
		if nd is Node3D:
			_cache.append([nd, (nd as Node3D).visible])
			(nd as Node3D).visible = false
