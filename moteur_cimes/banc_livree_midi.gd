## Captures de la livrée des cabines de l'Aiguille du Midi (LivreeMidi), par ligne : cabine à quai (portes ouvertes,
## vue du flanc), puis en ligne, de côté et de face. Contrôle aussi que des morceaux d'inscription sont posés dans les
## vantaux (ils glissent avec eux) quand la caisse a des vantaux.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 --path moteur \
##       -s cimes/banc_livree_midi.gd -- --mode=normal --station=X.cimes --lignes=clé1,clé2 --capture=dossier
##       [--sans-modeles]   (caisse dessinée, à vantaux, même si le modèle 3D est là)
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: Node = null
var _lance: bool = false
var _phase: String = ""
var _tp: int = 0
var _capture: String = ""
var _occupe: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--sans-modeles":
			Modeles3D.sans_modeles = true
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_LIVREE_MIDI " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_f = -1000000
		_lg = null
		return
	_lg = _a_faire.pop_front()
	_phase = "attente"
	_tp = 0
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30 or _occupe:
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
	if _lg == null or not bool(_lg.get("pret")):
		return
	_tp += 1
	var vs: Array = _lg.get("_vehicules")
	var v: VehiculeRemontee = vs[0][0]
	match _phase:
		"attente":
			if _tp == 1:
				_controler(v)
			# (portes reposées par la ligne à chaque image : vues telles qu'elle les tient à quai)
			if _tp == 120 or _tp == 600:
				var t_p: float = float(v._etat_anim[3])
				print("  à quai, image %d : ouverture des portes %.2f" % [_tp, t_p])
				var nq: String = "quai_portes_%d_%d" % [int(round(t_p * 100.0)), _tp]
				_serie(v, [[nq, Vector3(1, 0.5, 0.15), 7.0], [nq + "_x-", Vector3(-1, 0.1, -0.15), 7.5]])
			if _tp == 660:
				_lg.set("etat", "marche")
				_phase = "marche"
				_tp = 0
				Engine.time_scale = 12.0       # (trajet accéléré jusqu'en ligne : le rendu logiciel est lent)
		"marche":
			var L: float = float(_lg.call("longueur_h"))
			var d: float = -v.position.z
			if d > 250.0 and d < L - 250.0:
				Engine.time_scale = 1.0
				_phase = "fini"
				_serie(v, [["ligne_cote", Vector3(1, 0.15, 0.25), 11.0], ["ligne_cote_x-", Vector3(-1, 0.15, -0.25), 11.0],
					["ligne_face", Vector3(0.2, 0.1, 1), 11.0], ["ligne_dessous", Vector3(0.6, -1, 0.3), 9.0]])
			elif _tp > 60 * 60:
				print("[ECHEC] %s : cabine jamais en ligne" % _lg.name)
				_ok = false
				_phase = "fini"
		"fini":
			if not _occupe:
				_suivante()


func _controler(v: VehiculeRemontee) -> void:
	var dans_vantaux: int = 0
	var textes: int = 0
	for p in v._portes:
		for c in (p[0] as Node).get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh and c.has_meta("detail"):
				dans_vantaux += 1
	for c in v.find_children("*", "MeshInstance3D", true, false):
		if c.has_meta("detail"):
			textes += 1
	# (décor fixe fusionné avec la caisse : compté à son matériau)
	var decor: bool = false
	for c2 in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c2
		if mi.material_override == LivreeMidi._mat_roche and LivreeMidi._mat_roche != null:
			decor = true
		elif mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var ma: Material = mi.get_active_material(s)
				if ma != null and ma == LivreeMidi._mat_roche:
					decor = true
	print("%s : altitudes %s, %d vantaux, %d inscriptions dont %d dans les vantaux, décor %s" % [_lg.name,
		str(v.midi_altitudes), v._portes.size(), textes, dans_vantaux, str(decor)])
	if v.midi_altitudes.size() != 2 or not decor or textes < 6 or (not v._portes.is_empty() and dans_vantaux == 0):
		print("[ECHEC] %s : livrée incomplète" % _lg.name)
		_ok = false


## Plusieurs vues l'une après l'autre (une caméra à la fois).
func _serie(v: VehiculeRemontee, vues: Array) -> void:
	_occupe = true
	for e in vues:
		await _capturer(v, String(e[0]), e[1], float(e[2]), 0.0)
	_occupe = false


## Vue de la cabine depuis `dir` (repère du véhicule) à `dist` m, visée au milieu de la caisse.
func _capturer(v: VehiculeRemontee, nom: String, dir: Vector3, dist: float, _h: float) -> void:
	if _capture == "":
		return
	var cam: Camera3D = Camera3D.new()
	get_root().add_child(cam)
	var c: Vector3 = v.global_transform * Vector3(0, -VehiculeRemontee.H_SUSP_TPH - 1.4, 0)
	var dw: Vector3 = (v.global_transform.basis * dir.normalized()).normalized()
	cam.global_position = c + dw * dist + Vector3(0, 0.8, 0)
	cam.look_at(c, Vector3.UP if absf(dw.y) < 0.95 else Vector3.FORWARD)
	cam.fov = 50.0
	cam.make_current()
	for k in range(5):
		await process_frame
	DirAccess.make_dir_recursive_absolute(_capture)
	var img: Image = get_root().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s_%s.png" % [_capture, _lg.name, nom])
		print("  capture %s/%s_%s.png" % [_capture, _lg.name, nom])
	cam.queue_free()
