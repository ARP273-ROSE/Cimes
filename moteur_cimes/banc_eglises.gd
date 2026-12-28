## Églises de la station (eglises.json) : lecture, refus des fichiers abîmés, triangles, temps de calcul, sans écran.
##   godot --headless --path moteur -s cimes/banc_eglises.gd -- [--station=paquet.cimes --eglises | --fichier=eglises.json]
## Vitrine (avec écran) : chaque édifice seul sur un sol plat enneigé, de jour (deux vues) et de nuit.
##   godot --path moteur -s cimes/banc_eglises.gd -- SORTIE --fichier=eglises.json --vitrine[=N,N,…]
extends SceneTree

const EG = preload("res://scripts/eglises.gd")
# valeurs de main.gd (jour, dehors, sur la neige)
const K_STRUCTURES_WEB: float = 0.65
const AMBIANCE_WEB: Color = Color(0.485, 0.54, 0.64)
const AMBIANCE_PC: Color = Color(0.45, 0.50, 0.60)
const AMBIANCE_DEHORS: float = 1.0
var _echecs: int = 0
var _f: int = 0
var _fichier: String = ""
var _sortie: String = ""
var _vitrine: bool = false
var _choix: PackedInt32Array = PackedInt32Array()
var _g: Node3D = null
var _cam: Camera3D = null
var _soleil: DirectionalLight3D = null
var _env: Environment = null
var _vues: Array = []
var _attente: int = 0
var _pose: Node3D = null
var _repli: bool = false
var _revers: float = 1.0
var _compat: bool = false


func _verif(nom: String, ok: bool, detail: String = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "ÉCHEC", nom, "  (" + detail + ")" if detail != "" else ""])
	if not ok:
		_echecs += 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fichier="):
			_fichier = a.trim_prefix("--fichier=")
		elif a == "--revers":                 # vue de l'autre côté
			_revers = -1.0
		elif a == "--repli":
			_repli = true
		elif a.begins_with("--vitrine"):
			_vitrine = true
			if "=" in a:
				for n in a.get_slice("=", 1).split(","):
					_choix.append(int(n))
		elif not a.begins_with("--"):
			_sortie = a
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	if _repli:
		var brut: PackedByteArray = DonneesStation.octets("eglises.json", EG.FICHIER)
		if not brut.is_empty() or _f >= 3600:
			process_frame.disconnect(_attendre)
			_essayer_repli(brut)
		return
	var b: PackedByteArray = FileAccess.get_file_as_bytes(_fichier) if _fichier != "" else EG.octets()
	if b.is_empty() and _f < 3600:
		return
	process_frame.disconnect(_attendre)
	if _vitrine:
		_ouvrir_vitrine(b)
	else:
		_essayer(b)


## --station=paquet.cimes --repli, avec puis sans --eglises : option coupée, ce module ne couvre aucune place, donc le décor garde
## l'église de la carte ou du relevé ; allumée, il couvre chacune des siennes, et le décor retire l'autre (jamais deux, jamais zéro).
func _essayer_repli(brut: PackedByteArray) -> void:
	_verif("la station a ses églises", not brut.is_empty(), "%d octets" % brut.size())
	var toutes = EG.new()
	toutes.lire(brut)
	var jeu = EG.new()                    # comme decor_pc.gd
	jeu.lire(EG.octets())
	var prises: int = 0
	for e in toutes.eglises:
		prises += 1 if jeu.couvre(e["c"]) else 0
	var allume: bool = EG.allumees()
	_verif("option %s" % ("allumée : chaque place est à ce module" if allume else "coupée : l'ancienne église reste partout"),
		prises == (toutes.eglises.size() if allume else 0) and EG.disponible() == allume and not toutes.eglises.is_empty(),
		"%d places prises sur %d" % [prises, toutes.eglises.size()])
	toutes.free()
	jeu.free()
	print("BANC_EGLISES %s" % ("OK" if _echecs == 0 else "ÉCHEC (%d)" % _echecs))
	quit(0 if _echecs == 0 else 1)


func _essayer(b: PackedByteArray) -> void:
	var g = EG.new()
	var t0: int = Time.get_ticks_usec()
	var n: int = g.lire(b)
	_verif("fichier lu", n > 0, "%d octets, %d édifices, %.1f ms" % [b.size(), n, float(Time.get_ticks_usec() - t0) * 0.001])
	if n == 0:
		quit(1)
		return
	var j: Dictionary = JSON.parse_string(b.get_string_from_utf8())
	_verif("aucun édifice écarté", (j["eglises"] as Array).size() == n, "%d / %d" % [n, (j["eglises"] as Array).size()])
	var ecartees: int = 0
	for k in range(n):
		ecartees += (j["eglises"][k]["e"] as Array).size() - (g.eglises[k]["e"] as Array).size()
	_verif("aucune pièce écartée", ecartees == 0, "%d" % ecartees)
	# fichiers abîmés : refusés ou réduits, jamais d'erreur
	var q = EG.new()
	for t in ["", "{", "[]", "{\"version\":1}", "{\"version\":2,\"eglises\":[]}", "{\"version\":1,\"eglises\":[3,{},{\"c\":[0]},{\"c\":[0,\"x\"],\"a\":0,\"r\":[0,0,0,0],\"e\":[]}]}",
			"{\"version\":1,\"teintes\":[\"#ffffff\"],\"eglises\":[{\"c\":[0,0],\"a\":0,\"r\":[0,1,0,1],\"e\":[[\"V\",1],[\"R\",0,0,0,99,3,0,0,1,1,1,1],[\"B\",0,1,0,1,0,1,99,0,0],[\"P\",0,0,0,0,3,7,1,1,0],[7]]}]}"]:
		_verif("abîmé refusé : %s" % t.left(40), q.lire(t.to_utf8_buffer()) == 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 28
	for k in range(40):
		var c: PackedByteArray = b.slice(0, 20000)
		for i in range(20):
			c[rng.randi_range(0, c.size() - 1)] = rng.randi_range(32, 126)
		q.lire(c)
	var tri: Vector2i = Vector2i.ZERO
	var pire: Array = [0, ""]
	var fini: bool = true
	var us: int = 0
	for e in g.eglises:
		EG._asseoir(e, func(_p: Vector2) -> float: return 0.0)
		for k in range(2):
			t0 = Time.get_ticks_usec()
			var arr: Array = EG.tableaux(e, k == 1)
			us += Time.get_ticks_usec() - t0
			var nt: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			tri[k] += nt
			if k == 0 and nt > int(pire[0]):
				pire = [nt, e["n"]]
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				fini = fini and v.is_finite()
			for v in (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array):
				fini = fini and v.is_finite() and absf(v.length() - 1.0) < 0.02
	_verif("dessin fini, normales unitaires", fini)
	_verif("triangles de près sous 4 000 par édifice", int(pire[0]) < 4000, "pire %d : %s" % pire)
	print("EGLISES %d : %d triangles de près (%d en moyenne), %d de loin (%d) ; %.1f ms de calcul en tout sur un fil ; 1 matière, 1 appel de dessin chacune" % [
		n, tri.x, tri.x / n, tri.y, tri.y / n, float(us) * 0.001])
	for e in g.eglises:
		_echecs += 0 if g.couvre(e["c"]) else 1
	_verif("chaque édifice écarte le bâtiment de la carte à sa place", _echecs == 0)
	g.free()
	q.free()
	print("BANC_EGLISES %s" % ("OK" if _echecs == 0 else "ÉCHEC (%d)" % _echecs))
	quit(0 if _echecs == 0 else 1)


func _ouvrir_vitrine(b: PackedByteArray) -> void:
	_g = EG.new()
	if _g.lire(b) == 0:
		print("BANC_EGLISES ÉCHEC (fichier)")
		quit(1)
		return
	get_root().size = Vector2i(760, 760)
	_compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.05
	_env.adjustment_saturation = 1.05
	we.environment = _env
	get_root().add_child(we)
	_soleil = DirectionalLight3D.new()
	_soleil.shadow_enabled = true
	get_root().add_child(_soleil)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	sol.mesh = pm
	# la neige du relief : non éclairée, même loi (0,36 + 0,74 × cosinus) et même courbe de sortie
	var ms := ShaderMaterial.new()
	ms.shader = Shader.new()
	ms.shader.code = "shader_type spatial;\nrender_mode unshaded;\nglobal uniform vec3 pn_jour;\nglobal uniform vec3 pn_soleil;\nuniform float g = 1.0;\nvoid fragment() { ALBEDO = pow(vec3(0.80, 0.84, 0.90) * pn_jour * (0.36 + 0.74 * max(pn_soleil.y, 0.0)), vec3(g)); }"
	ms.set_shader_parameter("g", 0.625 if _compat else 1.0)
	sol.material_override = ms
	get_root().add_child(sol)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	get_root().add_child(_cam)
	_pose = Node3D.new()
	get_root().add_child(_pose)
	for k in (range(_g.eglises.size()) if _choix.is_empty() else _choix):
		if k < _g.eglises.size():
			for v in ["j", "c", "n"]:
				_vues.append([k, v])
	process_frame.connect(_image)


func _image() -> void:
	if _attente > 0:
		_attente -= 1
		if _attente == 0:
			var v: Array = _vues.pop_front()
			DirAccess.make_dir_recursive_absolute(_sortie)
			get_root().get_texture().get_image().save_jpg("%s/e%03d_%s.jpg" % [_sortie, v[0], v[1]], 0.9)
		return
	if _vues.is_empty():
		process_frame.disconnect(_image)
		print("BANC_EGLISES OK")
		quit(0)
		return
	var k: int = _vues[0][0]
	var nuit: bool = _vues[0][1] == "n"
	for c in _pose.get_children():
		c.queue_free()
	var e: Dictionary = _g.eglises[k]
	EG._asseoir(e, func(_p: Vector2) -> float: return 0.0)
	var arr: Array = EG.tableaux(e, false)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, EG.matiere())
	var mi := MeshInstance3D.new()
	mi.mesh = am
	_pose.add_child(mi)
	var ha: Array = EG.halo(e, func(_p: Vector2) -> float: return 0.0)
	if not (ha[0] as PackedVector3Array).is_empty():
		var tb: Array = []
		tb.resize(Mesh.ARRAY_MAX)
		tb[Mesh.ARRAY_VERTEX] = ha[0]
		tb[Mesh.ARRAY_COLOR] = ha[1]
		var mh := ArrayMesh.new()
		mh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tb)
		mh.surface_set_material(0, EG.matiere_halo())
		var ml := MeshInstance3D.new()
		ml.mesh = mh
		ml.transform = Transform3D(Basis(Vector3((e["axe"] as Vector2).x, 0, -(e["axe"] as Vector2).y), Vector3.UP, Vector3((e["axe"] as Vector2).y, 0, (e["axe"] as Vector2).x)), Vector3.ZERO)
		_pose.add_child(ml)
	var bo: AABB = am.get_aabb()
	var h: float = bo.end.y
	var d: float = maxf(maxf(h, bo.size.z * 1.1), bo.size.x * 0.75) * 1.75 + 6.0
	var az: float = deg_to_rad(8.0 if _vues[0][1] == "c" else 40.0)
	var c0: Vector3 = Vector3(bo.get_center().x, h * 0.42, bo.get_center().z)
	_cam.position = c0 + Vector3(-cos(az) * d, d * 0.10, sin(az) * d * _revers)
	_cam.look_at(c0)
	# lumière du jeu (main.gd, _maj_jour et _regler_ambiance ; CycleJour), refaite ici sans la station : Soleil à 35 degrés, ou
	# nuit sans Lune à 21 h 36
	var so: Vector3 = Vector3(-0.60, 0.57, 0.56).normalized() if not nuit else Vector3(0.30, 0.90, 0.32).normalized()
	var etat: Dictionary = CycleJour.etat_depuis(so if not nuit else Vector3(-0.8, -0.6, 0.0).normalized(), Vector3(0, -1, 0), 0.0)
	var gam: float = 0.78 if _compat else 1.0
	var dc: Color = etat["decor"]
	var pj: Vector3 = Vector3(pow(dc.r, gam), pow(dc.g, gam), pow(dc.b, gam))
	var ks: float = K_STRUCTURES_WEB if _compat else 1.0
	_soleil.look_at_from_position(so * 50.0, Vector3.ZERO)
	_env.background_color = (etat["ciel_horizon"] as Color).lerp(etat["ciel_haut"], 0.5).linear_to_srgb()
	if nuit:
		var cs: Array = CycleJour.couleur_energie(Color(pj.x, pj.y, pj.z) * (CycleJour.DIRECTE_RELIEF * ks))
		var ca: Array = CycleJour.couleur_energie(Color(pj.x, pj.y, pj.z) * (CycleJour.AMBIANTE_RELIEF * ks))
		_soleil.light_color = cs[0]
		_soleil.light_energy = cs[1]
		_env.ambient_light_color = ca[0]
		_env.ambient_light_energy = ca[1]
	else:
		_soleil.light_color = etat["couleur_soleil"]
		_soleil.light_energy = 1.2
		_env.ambient_light_color = AMBIANCE_WEB if _compat else AMBIANCE_PC
		_env.ambient_light_energy = AMBIANCE_DEHORS
	RenderingServer.global_shader_parameter_set("pn_jour", pj)
	RenderingServer.global_shader_parameter_set("pn_soleil", etat["dir_lumiere"])
	EG.matiere().set_shader_parameter("heure", 10.2 if not nuit else 21.6)
	print("vue %d %s : %s" % [k, _vues[0][1], e["n"]])
	_attente = 5
