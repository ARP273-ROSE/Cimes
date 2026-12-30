## Prises de vue d'un téléski en marche (poulies, pylônes, départ, douille), pour comparer au reportage et avant / après.
##   godot --fixed-fps 60 --path moteur -s cimes/banc_photos_teleski.gd -- DOSSIER --mode=normal --station=X.cimes
##       --vues=ligne:vue,ligne:vue…     [--heure-jeu=… --meteo=beau]
##   vues : poulieK_m, poulieK_r (roue du pylône K, brin montée ou retour) ; pyloneK (entier, vu de l'aval) ; coteK (de côté) ;
##   depart (de profil), file (de derrière la file), magasin ; douille (perche tirée, de côté), douille_vide (perche qui
##   redescend), douille_skieur (vue du skieur tiré)
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _occupe: bool = false
var _vues: PackedStringArray = PackedStringArray()
var _dossier: String = ""
var _cam: Camera3D = null
var _ok: bool = true
var _pauses: int = 150                  # images avant chaque prise


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vues="):
			_vues = a.trim_prefix("--vues=").split(",", false)
		elif a.begins_with("--pauses="):
			_pauses = int(a.trim_prefix("--pauses="))
		elif not a.begins_with("--") and _dossier == "":
			_dossier = a
	if not _dossier.is_absolute_path():
		_dossier = ProjectSettings.globalize_path("res://").path_join(_dossier)
	DirAccess.make_dir_recursive_absolute(_dossier)
	_debut = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _occupe or _f < 30:
		return
	var relief: Object = _main.get("relief")
	var pret: bool = relief != null and relief.pret and (_t0 == 0 or (_main.remontees != null and _main.remontees.pret))
	if not pret:
		if Time.get_ticks_msec() - _debut > 600000:
			print("[ECHEC] station pas chargée")
			_ok = false
			_finir()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	_occupe = true
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.far = 20000.0
	get_root().add_child(_cam)
	# (le jeu reprend sa caméra dans son propre _process, après nous : la nôtre est remise juste avant le dessin)
	RenderingServer.frame_pre_draw.connect(func() -> void: _cam.make_current())
	_main.commandes_skieur.visible = false
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	for e in _vues:
		var q: PackedStringArray = e.split(":")
		var lg: LigneRemontee = null
		for l in _main.remontees.lignes:
			if String((l[0] as Node).name) == q[0]:
				lg = l[0]
		if lg == null:
			print("[ECHEC] pas de ligne %s" % q[0])
			_ok = false
			continue
		_main.aller_a_remontee(lg)
		var t: int = Time.get_ticks_msec()
		while not lg.pret and Time.get_ticks_msec() - t < 180000:
			await process_frame
		await _vue(lg, q[1], "%s_%s" % [q[0], q[1]])
	_finir()


func _finir() -> void:
	print("BANC_PHOTOS_TELESKI " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _num(v: String, prefixe: String) -> int:
	return int(v.trim_prefix(prefixe).split("_")[0])


func _pose(lg: LigneRemontee, o: Vector3, c: Vector3, fov: float) -> void:
	var a: Vector3 = lg.global_transform * o
	var b: Vector3 = lg.global_transform * c
	var y: float = _main.relief.hauteur_sol(a.x, a.z) + 0.4
	a.y = maxf(a.y, y)
	_cam.look_at_from_position(a, b)
	_cam.fov = fov
	_cam.current = true


func _vue(lg: LigneRemontee, vue: String, nom: String) -> void:
	var sm: float = signf(lg._x_brin(true))
	if vue.begins_with("douille"):
		await _douille(lg, vue, nom)
		return
	var o: Vector3
	var c: Vector3
	var fov: float = 45.0
	if vue.begins_with("poulie"):
		var m: bool = vue.ends_with("_m")
		var d: float = float(lg.pylones[_num(vue, "poulie") - 1]["d"])
		c = lg._point_brin(d, m) + Vector3(0, -0.25, 0)
		o = c + Vector3((sm if m else -sm) * 2.6, 0.25, 0.6)
		fov = 40.0
	elif vue.begins_with("pylone") or vue.begins_with("cote"):
		var de_cote: bool = vue.begins_with("cote")
		var d2: float = float(lg.pylones[_num(vue, "cote" if de_cote else "pylone") - 1]["d"])
		c = lg._point_brin(d2, true).lerp(lg._point_brin(d2, false), 0.5) - Vector3(0, 1.5, 0)
		o = c + (Vector3(sm * 22.0, 1.0, 4.0) if de_cote else Vector3(sm * 5.0, -0.5, 15.0))
	else:
		var q: Vector3 = lg.point_depart_teleski()
		var ya: float = lg.terrain(0.0)
		if vue == "depart":
			c = Vector3(q.x, ya + 2.2, 3.0)
			o = Vector3(q.x + sm * 11.0, ya + 2.6, 1.0)
		elif vue == "magasin":
			c = Vector3(q.x, ya + 2.9, 3.0)
			o = Vector3(q.x + sm * 5.0, ya + 2.2, -3.5)
		elif vue == "entree":
			# (comme sur la capture du 30/12/2026 : de derrière l'entrée, en hauteur)
			c = Vector3(q.x + sm * 1.6, ya + 0.8, 7.5)
			o = Vector3(q.x + sm * 3.5, ya + 9.0, 24.0)
		else:
			c = Vector3(q.x + sm * 0.8, ya + 1.2, 2.0)
			o = Vector3(q.x + sm * 5.5, ya + 3.2, 12.0)
	for k in range(_pauses):
		_pose(lg, o, c, fov)
		await process_frame
	await _photo(nom)


func _douille(lg: LigneRemontee, vue: String, nom: String) -> void:
	var montee: bool = vue != "douille_vide"
	# une perche en pleine portée, suivie de près
	var i0: int = -1
	var d_v: float = lerpf(float(lg.pylones[1]["d"]), float(lg.pylones[2]["d"]), 0.35)
	for k in range(900):
		if i0 < 0:
			_pose(lg, lg._point_brin(d_v, montee) + Vector3(4, 0, 0), lg._point_brin(d_v, montee), 45.0)
			for i in range(lg._vehicules.size()):
				var p: Vector3 = (lg._vehicules[i][0] as Node3D).position
				if (lg._au_magasin.is_empty() or lg._au_magasin[i] < 0.0) and (lg._cote(p) == signf(lg._x_brin(true))) == montee and absf(-p.z - d_v) < 1.0:
					i0 = i
		else:
			break
		await process_frame
	if i0 < 0:
		print("[ECHEC] %s : aucune perche à montrer" % nom)
		_ok = false
		return
	var v: VehiculeRemontee = lg._vehicules[i0][0]
	for k2 in range(mini(_pauses, 60)):
		var t: Transform3D = v.global_transform
		if vue == "douille_skieur":
			_cam.look_at_from_position(t * Vector3(0.05, -1.6, 1.7), t.origin)
			_cam.fov = 35.0
		else:
			_cam.look_at_from_position(t * Vector3(1.7, -0.15, 0.25), t * Vector3(0.0, -0.40, 0.15))
			_cam.fov = 38.0
		_cam.current = true
		await process_frame
	await _photo(nom)


func _photo(nom: String) -> void:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("PHOTO %s" % nom)
