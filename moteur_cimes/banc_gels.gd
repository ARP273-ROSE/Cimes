## Images longues du chargement : où passe le temps ? (28/12/2026)
##   godot --path moteur -s cimes/banc_gels.gd -- --mode=normal --depart=domaine --station=X.cimes [--seuil=250] [--apres=12]
##       [--capture=dossier]
## Chaque image est découpée par des repères posés dans la boucle du moteur : physique (du premier pas aux scripts),
## scripts (_process de tous les nœuds), arbre (appels différés, transformations), dessin (de frame_pre_draw à
## frame_post_draw), hors (de la fin du dessin à l'image suivante). Pour une image de plus de --seuil ms : ce découpage,
## le temps de chaque système (Prof), les nœuds ajoutés, la mémoire prise, les pipelines compilés, l'étape du chargement.
## Un fil de garde note, pendant l'image, l'étape où se trouve le fil principal et la mémoire du moteur.
## --apres=S : secondes suivies après la fin de l'écran de chargement (entrée en jeu).
## Le moniteur TIME_PROCESS ne convient pas : il est publié une fois par seconde, et l'image longue n'y est pas encore.
extends SceneTree

class Repere extends Node:
	var banc: Object
	func _process(_d: float) -> void:
		banc.marquer(3)

var _seuil: float = 250.0
var _apres: float = 12.0
var _capture: String = ""
var _t0: int = 0
var _m: PackedInt64Array = PackedInt64Array([0, 0, 0, 0, 0, 0])      # 1 physique, 2 scripts, 3 fin scripts, 4 dessin, 5 fin dessin
var _ou: int = 0
var _debut: int = 0
var _ajoutes: Dictionary = {}
var _n_ajoutes: int = 0
var _mem: int = 0
var _vid: Array = [0.0, 0.0]
var _vid_max: float = 0.0
var _pip: Array = [0, 0, 0, 0]
var _f: int = 0
var _vu: bool = false
var _fin_ecran: int = 0
var _durees: Array = [PackedFloat64Array(), PackedFloat64Array()]
var _garde: Thread = null
var _stop: bool = false
var _notes: PackedStringArray = PackedStringArray()
var _verrou: Mutex = Mutex.new()
var _main: Node = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seuil="):
			_seuil = float(a.get_slice("=", 1))
		elif a.begins_with("--apres="):
			_apres = float(a.get_slice("=", 1))
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_t0 = Time.get_ticks_usec()
	_debut = _t0
	Prof.actif = true
	node_added.connect(_ajoute)
	physics_frame.connect(func() -> void:
		if _m[1] == 0:
			_image()
			marquer(1))
	process_frame.connect(func() -> void:
		if _m[1] == 0:
			_image()
		marquer(2))
	RenderingServer.frame_pre_draw.connect(func() -> void: marquer(4))
	RenderingServer.frame_post_draw.connect(func() -> void:
		marquer(5)
		_m[1] = 0)
	var r: Repere = Repere.new()
	r.banc = self
	r.process_priority = 2000000
	get_root().add_child(r)
	_garde = Thread.new()
	_garde.start(_garder)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(_main)
	print("BANC_GELS scène montée en %.0f ms" % ((Time.get_ticks_usec() - _t0) / 1e3))


func marquer(k: int) -> void:
	_m[k] = Time.get_ticks_usec()
	_ou = k


func _garder() -> void:
	var dit: int = 0
	while not _stop:
		OS.delay_msec(50)
		var t: int = Time.get_ticks_usec()
		if t - _debut > int(_seuil * 1000.0) and t - dit > 400000:
			dit = t
			_verrou.lock()
			_notes.append("+%.1f s %s %.0f Mo" % [(t - _debut) / 1e6, ["?", "physique", "scripts", "arbre", "dessin", "hors"][_ou], OS.get_static_memory_usage() / 1048576.0])
			_verrou.unlock()


func _ajoute(n: Node) -> void:
	_n_ajoutes += 1
	var p: Node = n
	var chemin: String = ""
	for k in range(12):                   # (rangé sous l'enfant de la scène principale dont il dépend)
		if p == null or p == _main or p == get_root():
			break
		chemin = String(p.name)
		p = p.get_parent()
	_ajoutes[chemin] = int(_ajoutes.get(chemin, 0)) + 1


func _etat() -> String:
	var o: PackedStringArray = PackedStringArray()
	var r: Variant = _main.get("relief")
	if r != null and r.get("pret") != true:
		o.append("relief %d.%d (tuile %d)" % [int(r.get("_etape")), int(r.get("_pas_fin")), int(r.get("_k"))])
	for q in ["collisions", "remontees", "domaine", "decor"]:
		var x: Variant = _main.get(q)
		o.append("%s %s" % [q, "—" if x == null else "prêt" if x.get("pret") == true else "en cours"])
	var d: Variant = _main.get("decor")
	if d != null:
		o.append("carrés à faire %d, en tâche %d, routes à poser %d, surfaces %d" % [(d.get("_bati_a_faire") as Dictionary).size(),
			(d.get("_bati_taches") as Array).size(), (d.get("_routes_a_poser") as Array).size(), int(d.get("_n_surf"))])
	o.append("skieur %s" % ("actif" if _main.get("mode_skieur") == true else "non"))
	return ", ".join(o)


## Début d'une image : bilan de la précédente.
func _image() -> void:
	var t: int = Time.get_ticks_usec()
	var ms: float = (t - _debut) / 1e3
	_f += 1
	(_durees[0 if _fin_ecran == 0 else 1] as PackedFloat64Array).append(ms)
	var p: Array = []
	for k in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		p.append(int(Performance.get_monitor(k)))
	var mem: int = OS.get_static_memory_usage()
	var vid: Array = [Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0]
	_vid_max = maxf(_vid_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	if ms >= _seuil and _f > 1:
		var m1: int = _m[1] if _m[1] != 0 and _m[1] >= _debut else _debut
		var s: String = "physique %.0f, scripts %.0f, arbre %.0f, dessin %.0f, hors %.0f" % [maxf(_m[2] - _debut, 0) / 1e3, (_m[3] - _m[2]) / 1e3,
			(_m[4] - _m[3]) / 1e3, (_m[5] - _m[4]) / 1e3, (t - _m[5]) / 1e3]
		print("GEL %.0f ms à %.1f s (image %d) : %s" % [ms, (_debut - _t0) / 1e6, _f, s])
		var noms: Array = Prof.image.keys()
		noms.sort_custom(func(a, b) -> bool: return int(Prof.image[a]) > int(Prof.image[b]))
		var parts: PackedStringArray = PackedStringArray()
		for n in noms.slice(0, 6):
			parts.append("%s %.0f" % [n, int(Prof.image[n]) / 1e3])
		print("   systèmes (ms) : %s" % ", ".join(parts))
		var cles: Array = _ajoutes.keys()
		cles.sort_custom(func(a, b) -> bool: return int(_ajoutes[a]) > int(_ajoutes[b]))
		parts = PackedStringArray()
		for n in cles.slice(0, 8):
			parts.append("%s %d" % [n, _ajoutes[n]])
		print("   nœuds ajoutés %d : %s" % [_n_ajoutes, ", ".join(parts)])
		print("   pipelines +%d/%d/%d/%d, mémoire %+.0f Mo, tampons %+.0f Mo, textures %+.0f Mo ; rendu : préparation %.0f ms, processeur %.0f ms, carte %.0f ms" % [p[0] - _pip[0], p[1] - _pip[1], p[2] - _pip[2], p[3] - _pip[3],
			(mem - _mem) / 1048576.0, vid[0] - _vid[0], vid[1] - _vid[1], RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_cpu(get_root().get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_gpu(get_root().get_viewport_rid())])
		print("   état : %s" % _etat())
		_verrou.lock()
		print("   fil de garde : %s" % " | ".join(_notes))
		_verrou.unlock()
	_verrou.lock()
	_notes.clear()
	_verrou.unlock()
	Prof.image.clear()
	_ajoutes.clear()
	_n_ajoutes = 0
	_mem = mem
	_vid = vid
	_pip = p
	_debut = Time.get_ticks_usec()
	_suivre()


func _suivre() -> void:
	# (essai : une petite vue 3D du même monde dessinée tôt — part des nuanceurs dans la première image 3D)
	if _f == 20 and "--chauffe" in OS.get_cmdline_user_args():
		var sv: SubViewport = SubViewport.new()
		sv.size = Vector2i(64, 64)
		sv.msaa_3d = get_root().msaa_3d
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		sv.add_child(Camera3D.new())
		get_root().add_child(sv)
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	var e: Variant = porte.get("_ecran") if porte != null else null
	var t: int = Time.get_ticks_usec()
	if e != null:
		_vu = true
	elif _vu and _fin_ecran == 0:
		_fin_ecran = t
		print("FIN_ECRAN à %.1f s" % ((t - _t0) / 1e6))
	if (_fin_ecran != 0 and t - _fin_ecran > int(_apres * 1e6)) or t - _t0 > 900000000:
		_finir()


func _finir() -> void:
	if _stop:
		return
	_stop = true
	_garde.wait_to_finish()
	for k in range(2):
		var d: PackedFloat64Array = _durees[k]
		if d.is_empty():
			continue
		d.sort()
		var n: Array = [0, 0, 0]
		for x in d:
			for q in range(3):
				n[q] += 1 if x > [100.0, 400.0, 1000.0][q] else 0
		print("BILAN %s : %d images, médiane %.0f ms, 95 %% %.0f ms, pire %.0f ms ; plus de 100 ms : %d, de 400 ms : %d, de 1 s : %d" % [["chargement", "en jeu"][k], d.size(),
			d[d.size() / 2], d[int(d.size() * 0.95)], d[d.size() - 1], n[0], n[1], n[2]])
	print("BILAN mémoire vive du moteur au pire %d Mo, vidéo au pire %.0f Mo" % [OS.get_static_memory_peak_usage() / 1048576, _vid_max])
	if _capture != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_capture)
		get_root().get_texture().get_image().save_png(_capture.path_join("fin.png"))
	print("BANC_GELS_%s" % ("OK" if _fin_ecran != 0 else "ECHEC"))
	quit(0 if _fin_ecran != 0 else 1)
