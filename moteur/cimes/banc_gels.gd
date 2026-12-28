## Images longues du chargement : où passe le temps ? (28/12/2026)
##   godot --path moteur -s cimes/banc_gels.gd -- --mode=normal --depart=domaine --station=X.cimes [--seuil=250] [--apres=12]
##       [--capture=dossier] [--points=x,z,hauteur,cap;…]
##       [--dessin=ms]             chaque image attend en plus ce temps, comme une carte graphique lente (ESTIMATION)
##       [--tranches]              sans écran : pose par étapes comme en jeu (y lancer avec --max-fps 60)
##       [--quitter=secondes]      ferme le jeu en plein chargement (sortie propre attendue, code 0)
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
var _quitter: float = 0.0
var _dessin: int = 0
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
var _durees: Array = [[], []]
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
		elif a.begins_with("--dessin="):
			_dessin = int(a.get_slice("=", 1))
		elif a == "--tranches":
			ReliefBuilder.tranches_forcees = true
		elif a.begins_with("--quitter="):
			_quitter = float(a.get_slice("=", 1))
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_t0 = Time.get_ticks_usec()
	_debut = _t0
	Prof.actif = true
	node_added.connect(_ajoute)
	physics_frame.connect(func() -> void:
		if _m[1] == 0 and DisplayServer.get_name() != "headless":
			_image()
			marquer(1))
	process_frame.connect(func() -> void:
		if DisplayServer.get_name() == "headless":
			# (sans écran, aucun signal de dessin : l'image va d'un process_frame au suivant)
			if _dessin > 0:
				OS.delay_msec(_dessin)
			_m[4] = Time.get_ticks_usec()
			_m[5] = _m[4]
			_m[1] = 0
		if _m[1] == 0:
			_image()
		marquer(2))
	RenderingServer.frame_pre_draw.connect(func() -> void:
		marquer(4)
		if _dessin > 0:
			OS.delay_msec(_dessin))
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


## Verrous partagés entre le fil principal et les fils de construction.
const VERROUS: Array = [
	["cabine_1974", "_verrou"], ["cabine_moderne", "_verrou"], ["chariot_3s", "_verrou"],
	["chariot_midi", "_verrou"], ["eclairages_nuit", "_verrou_inscr"], ["extrusion_voie", "_verrou"],
	["gare_tcd_moderne", "_verrou"], ["ligne_cuite", "_verrou"], ["ligne_remontee", "_tires_verrou"],
	["ligne_remontee", "_alleges_verrou"], ["ligne_remontee", "_fondus_verrou"],
	["ligne_remontee_gare", "_caches_verrou"], ["ligne_remontee_trace", "_etape_verrou"],
	["livree_midi", "_verrou"], ["mesh_merge", "verrou"], ["mesh_merge", "_verrou_partages"],
	["modeles_3d", "_verrou"], ["panneaux_atlas", "_verrou"], ["pince", "_mod_verrou"],
	["pylone_remontee", "_tsd_verrou"], ["remontee_kit", "verrou"], ["tapis_tsf", "_verrou"],
	["vehicule_remontee", "_caches_verrou"], ["vehicule_remontee", "_aigle_verrou"],
	["vehicule_remontee", "_pax_verrou"]]


## Fil de garde, fil principal bloqué : demandes de matières en attente, bassin de fils encore libre ou non.
func _dire_blocage() -> void:
	printerr("BLOCAGE image %d ; matières demandées et pas servies : %d" % [_f, FilPrincipal._file.size()])
	for prioritaire in [true, false]:
		var fait: Array = [0]
		WorkerThreadPool.add_task(func() -> void: fait[0] = 1, prioritaire, "banc : bassin libre ?")
		OS.delay_msec(1500)
		printerr("BLOCAGE tâche %s : %s" % ["prioritaire" if prioritaire else "ordinaire", "exécutée" if fait[0] == 1 else "PAS EXÉCUTÉE en 1,5 s"])
	var dec: Variant = _main.get("decor")
	printerr("BLOCAGE décor %s" % ("absent" if dec == null else "commencé, tri %s" % dec.get("_tache_tri")))
	FilPrincipal._verrou.lock()
	for d in FilPrincipal._file:
		printerr("BLOCAGE matière attendue : %s %s" % [d[0], str((d[0] as Callable).get_bound_arguments()).left(200)])
	FilPrincipal._verrou.unlock()
	for v in VERROUS:
		var m: Mutex = (load("res://scripts/%s.gd" % v[0]) as GDScript).get(v[1])
		if m == null:
			printerr("BLOCAGE verrou %s.%s illisible" % v)
		elif m.try_lock():
			m.unlock()
		else:
			printerr("BLOCAGE verrou TENU : %s.%s" % v)
	var sk: Variant = _main.get("skieur")
	if sk != null:
		printerr("BLOCAGE skieur : vitesse %s, dernier sol %s" % [(sk as CharacterBody3D).velocity, sk.get("dernier_sol")])


func _garder() -> void:
	var dit: int = 0
	while not _stop:
		OS.delay_msec(50)
		var t: int = Time.get_ticks_usec()
		if t - _debut > 60000000:             # (fil principal bloqué : l'essai s'arrête en le disant)
			printerr("BANC_GELS_ECHEC image bloquée depuis 60 s (%s), à %.1f s ; systèmes : %s" % [["?", "physique", "scripts", "arbre", "dessin", "hors"][_ou],
				(_debut - _t0) / 1e6, str(Prof.image).left(400)])
			_dire_blocage()
			OS.kill(OS.get_process_id())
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
	(_durees[0 if _fin_ecran == 0 else 1] as Array).append(ms)
	var p: Array = []
	for k in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		p.append(int(Performance.get_monitor(k)))
	var mem: int = OS.get_static_memory_usage()
	var vid: Array = [Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0]
	_vid_max = maxf(_vid_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	_cumuler(t)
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


## Où passe le temps pendant que le décor se construit : total par phase de l'image et par système (ms).
var _cumul: Dictionary = {}
var _cumul_images: int = 0


func _cumuler(t: int) -> void:
	var dec: Variant = _main.get("decor") if _main != null else null
	if dec == null:
		return
	if dec.get("pret") == true:
		if _cumul_images > 0:
			var noms: Array = _cumul.keys()
			noms.sort_custom(func(a, b) -> bool: return float(_cumul[a]) > float(_cumul[b]))
			var parts: PackedStringArray = PackedStringArray()
			for n in noms.slice(0, 16):
				parts.append("%s %.0f" % [n, _cumul[n]])
			print("DECOR en %d images, total en ms : %s" % [_cumul_images, ", ".join(parts)])
			_cumul_images = -1
		return
	_cumul_images += 1
	for e in [["= physique", _m[2] - _debut], ["= scripts", _m[3] - _m[2]], ["= arbre", _m[4] - _m[3]], ["= dessin", _m[5] - _m[4]], ["= hors", t - _m[5]]]:
		_cumul[e[0]] = float(_cumul.get(e[0], 0.0)) + float(e[1]) / 1e3
	for n in Prof.image:
		_cumul[n] = float(_cumul.get(n, 0.0)) + float(Prof.image[n]) / 1e3


## Réglages du rendu dont le changement recrée des textures ou des nuanceurs.
var _reglages: String = ""


func _dire_reglages() -> void:
	var v: Viewport = get_root()
	var env: Environment = _main.get("_env")
	var sol: Variant = _main.get("_soleil_relief")
	var cam: Camera3D = v.get_camera_3d()
	var r: String = "éclairage indirect %s, brouillard en volume %s, lueur %s, ombres %s, MSAA %d, échelle %.2f, fenêtre %s, caméra %s, dehors %s" % [
		env != null and env.sdfgi_enabled, env != null and env.volumetric_fog_enabled, env != null and env.glow_enabled,
		sol != null and (sol as Light3D).visible and (sol as Light3D).shadow_enabled, v.msaa_3d, v.scaling_3d_scale, v.size,
		cam.get_path() if cam != null else "aucune", _main.get("_soleil_skieur")]
	if r != _reglages:
		_reglages = r
		print("RENDU à %.2f s (image %d) : %s" % [(Time.get_ticks_usec() - _t0) / 1e6, _f, r])


func _suivre() -> void:
	_dire_reglages()
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	var e: Variant = porte.get("_ecran") if porte != null else null
	var t: int = Time.get_ticks_usec()
	if e != null:
		_vu = true
	elif _vu and _fin_ecran == 0:
		_fin_ecran = t
		print("FIN_ECRAN à %.1f s" % ((t - _t0) / 1e6))
	if _quitter > 0.0 and t - _t0 > int(_quitter * 1e6) and not _fermeture:
		_fermeture = true
		_stop = true
		_garde.wait_to_finish()
		print("BANC_GELS quitte en plein chargement, à %.1f s : %s" % [(t - _t0) / 1e6, _etat()])
		_main.queue_free()
		quit(0)
		return
	if (_fin_ecran != 0 and t - _fin_ecran > int(_apres * 1e6)) or t - _t0 > 900000000:
		_finir()


var _fermeture: bool = false


func _finir() -> void:
	if _fermeture:
		return
	_fermeture = true
	if _stop:
		return
	_stop = true
	_garde.wait_to_finish()
	for k in range(2):
		var d: Array = _durees[k]
		if d.is_empty():
			continue
		d.sort()
		var n: Array = [0, 0, 0]
		for x in d:
			for q in range(3):
				n[q] += 1 if x > [100.0, 400.0, 1000.0][q] else 0
		print("BILAN %s : %d images, médiane %.0f ms, 95 %% %.0f ms, pire %.0f ms ; plus de 100 ms : %d, de 400 ms : %d, de 1 s : %d" % ["chargement" if k == 0 else "en jeu", d.size(),
			d[d.size() / 2], d[int(d.size() * 0.95)], d[d.size() - 1], n[0], n[1], n[2]])
	print("BILAN mémoire vive du moteur au pire %d Mo, vidéo au pire %.0f Mo" % [OS.get_static_memory_peak_usage() / 1048576, _vid_max])
	if _capture != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_capture)
		get_root().get_texture().get_image().save_png(_capture.path_join("fin.png"))
		await _vues()
	print("BANC_GELS_%s" % ("OK" if _fin_ecran != 0 else "ECHEC"))
	quit(0 if _fin_ecran != 0 else 1)


## Mêmes points de vue d'un essai à l'autre (avant et après un changement du chargement) : quatre caps au-dessus du
## départ, puis les points demandés.
func _vues() -> void:
	var relief: ReliefBuilder = _main.get("relief")
	var sk: Node3D = _main.get("skieur")
	var l: Array = []
	for k in range(4):
		l.append([sk.global_position.x, sk.global_position.z, 30.0, 90.0 * k])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--points="):
			for p in a.trim_prefix("--points=").split(";", false):
				var q: PackedFloat64Array = p.split_floats(",")
				l.append([q[0], q[1], q[2], q[3]])
	var cam: Camera3D = Camera3D.new()
	cam.far = 40000.0
	cam.fov = 70.0
	get_root().add_child(cam)
	cam.make_current()
	for k in range(l.size()):
		var v: Array = l[k]
		cam.global_position = Vector3(v[0], relief.hauteur_sol(v[0], v[1]) + float(v[2]), v[1])
		cam.rotation = Vector3(deg_to_rad(-12.0), deg_to_rad(-float(v[3])), 0.0)
		for i in range(90):
			await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(_capture.path_join("vue%d.png" % k))
	print("VUES %d enregistrées" % l.size())
