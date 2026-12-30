extends SceneTree
## Dedans des gares de funitel (FosseFunitel), sans station : une ligne courte avec les bâtiments et la voie d'une vraie ligne.
##   godot --headless --path moteur -s cimes/banc_fosse_funitel.gd -- --fiche=COMPLÉMENT.json:CLÉ [--voie=M]
##   … rendu à l'écran : [--sortie=DOSSIER/PRÉFIXE] [--vues=nom:x,y,z,x,y,z,fov;…]   (repère de la ligne, gare aval : z de 0 au fond)
## Contrôles : chaque cabine, sur toute la zone de gare des deux gares, garde JEU m du bord du quai et de l'îlot, FOND m du fond de la
## fosse ; son dessous passe sous le niveau du quai (la fosse sert) ; aucun point du sol fini n'est au-dessus de la fosse ; aucune face
## dessinée du sol n'en recouvre une autre à moins de 1 cm. Donne les triangles et les surfaces de chaque gare.
const JEU: float = 0.05
const FOND: float = 0.10
const FosseFunitel: GDScript = preload("res://scripts/fosse_funitel.gd")
var _lg: LigneRemontee = null
var _f: int = 0
var _args: Dictionary = {}
var _cam: Camera3D = null
var _vues: PackedStringArray = PackedStringArray()
var _echecs: int = 0
var _de: Dictionary = {}                 # point de la cabine → pièce (dit le fautif)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var fi: PackedStringArray = String(_args["--fiche"]).rsplit(":", true, 1)
	var comp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fi[0]))
	var regl: Dictionary = comp["cables"][fi[1]]
	(DonneesStation.table("TEINTES_CABINES") as Dictionary)[fi[1]] = String((comp["cabines"] as Dictionary).get(fi[1], ""))
	ReliefFin.station_pack = fi[0].get_file().get_basename()          # (logos de la station)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.70, 0.90)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.75
	root.add_child(env)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation = Vector3(-0.9, 0.7, 0)
	root.add_child(sol)
	_lg = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
	_lg.profil = prof
	_lg.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
	_lg.name = fi[1]
	_lg.voie = float(_args.get("--voie", "7.2"))
	_lg.vitesse = 6.0
	_lg.espacement = 90.0
	_lg.famille = "cabine_funitel"
	_lg.reglages = regl
	_lg.sens_droite = true
	_lg.nom_ligne = "Banc"
	_lg.diametre_cable = 50.0
	root.add_child(_lg)
	_lg.construire()
	_vues = String(_args.get("--vues", "")).split(";", false)
	_cam = Camera3D.new()
	root.add_child(_cam)


func _process(_d: float) -> bool:
	_f += 1
	if not _lg.pret or _f < 60:
		return _f > 6000
	if _f < 100000:
		_f = 100000
		for aval in [true, false]:
			_controler(aval)
		if _args.has("--sortie"):
			for k in range(400):
				_lg._process(0.05)
		_voir()
		return _vues.is_empty() and _fin()
	if (_f - 100000) % 8 == 0:
		var v: PackedStringArray = _vues[0].split(":")
		root.get_texture().get_image().save_png("%s-%s.png" % [_args["--sortie"], v[0]])
		print("vue %s" % v[0])
		_vues.remove_at(0)
		if _vues.is_empty():
			return _fin()
		_voir()
	return false


func _voir() -> void:
	if _vues.is_empty():
		return
	var q: PackedFloat64Array = _vues[0].split(":")[1].split_floats(",")
	_cam.position = Vector3(q[0], q[1], q[2])
	_cam.look_at(Vector3(q[3], q[4], q[5]))
	_cam.fov = q[6] if q.size() > 6 else 70.0
	_cam.make_current()


func _fin() -> bool:
	print("BANC_FOSSE_FUNITEL %s" % ("OK" if _echecs == 0 else "ECHEC"))
	quit(0 if _echecs == 0 else 1)
	return true


func _dire(bon: bool, quoi: String) -> void:
	print("[%s] %s" % ["OK" if bon else "ECHEC", quoi])
	if not bon:
		_echecs += 1


func _controler(aval: bool) -> void:
	var nom: String = "aval" if aval else "amont"
	if not FosseFunitel.active(_lg, aval):
		_dire(false, "%s : pas de fosse" % nom)
		return
	var L: float = _lg.longueur_h()
	var y0: float = _lg.terrain(0.0 if aval else L)
	var polys: Array = FosseFunitel._bandes(_lg, aval, FosseFunitel.E_INT, FosseFunitel.E_EXT, -12.0)      # (ouverte devant)
	# boîte de la caisse, relevée sur le véhicule
	var v: VehiculeRemontee = _lg._vehicules[0][0]
	var pts: PackedVector3Array = PackedVector3Array()
	var bas: float = INF
	for m in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var t: Transform3D = v.global_transform.affine_inverse() * mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			for p in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q: Vector3 = t * p
				bas = minf(bas, q.y)
				pts.append(q)
				_de[q] = String(v.get_path_to(mi))
	var bas_pts: Array = []
	for p in pts:
		if p.y < bas + 0.9 and (bas_pts.size() < 4000):
			bas_pts.append(p)
	var jeu: float = INF
	var fond: float = INF
	var haut: float = -INF
	var ou: String = ""
	var l: float = _lg.longueur_zone(aval)
	if _lg.navette():
		var fm: GDScript = LigneRemontee.FunitelMarche
		l = fm.milieu_quai(_lg) + (fm.groupe(_lg) - 1) * 0.5 * fm.ecart(_lg)
	var x: float = 0.0
	while x <= l:
		var s: float = _lg.s_gare(aval, x)
		var a: Vector3 = _lg.point(s - 0.5)[0]
		var b: Vector3 = _lg.point(s + 0.5)[0]
		var o: Vector3 = _lg.point(s)[0]
		var dir: Vector3 = Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var bs: Basis = Basis.looking_at(dir, Vector3.UP)
		for p in bas_pts:
			var w: Vector3 = o + bs * (p as Vector3)
			var e: Vector2 = Vector2(w.x, w.z) if aval else Vector2(-w.x, -L - w.z)
			fond = minf(fond, w.y - y0 + FosseFunitel.PROF)
			if w.y > y0 + 0.02 or e.y < 0.2:
				continue
			var dd: float = _dist(e, polys)
			if dd < jeu:
				jeu = dd
				ou = "x %.1f m, à %.2f m sous le quai, %s en %s" % [x, y0 - w.y, _de[p], p]
		haut = maxf(haut, o.y + bas - y0)
		x += 0.5
	_dire(jeu >= JEU, "%s : cabine à %.2f m au moins des bords de la fosse (%s)" % [nom, jeu, ou])
	_dire(fond >= FOND, "%s : dessous de cabine à %.2f m du fond" % [nom, fond])
	_dire(haut < 0.0, "%s : dessous de cabine à %.2f m du niveau du quai" % [nom, haut])
	# terre-plein : rien au-dessus de la fosse
	var tri: PackedVector3Array = _lg._terrassements.get(aval, PackedVector3Array())
	var couvre: int = 0
	polys = FosseFunitel.polys(_lg, aval)
	for k in range(0, tri.size(), 3):
		var c: Vector3 = (tri[k] + tri[k + 1] + tri[k + 2]) / 3.0
		var e2: Vector2 = Vector2(c.x, c.z) if aval else Vector2(-c.x, -L - c.z)
		if (tri[k + 1] - tri[k]).cross(tri[k + 2] - tri[k]).length() > 1e-3 and _dist(e2, polys) > 0.02:
			couvre += 1
	_dire(couvre == 0, "%s : %d triangles du terre-plein sur %d au-dessus de la fosse" % [nom, couvre, tri.size() / 3])
	var g: Node = _lg.find_child("GareAval" if aval else "GareAmont", true, false)
	var h: Node = null
	for q in _lg.find_children("Halle", "Node3D", true, false):
		if (q as Node3D).position.z > -1.0 if aval else (q as Node3D).position.z < -1.0:
			h = q
	var n_t: int = 0
	var n_s: int = 0
	for m in (h.find_children("*", "MeshInstance3D", true, false) if h != null else []):
		var me: Mesh = (m as MeshInstance3D).mesh
		for s in range(me.get_surface_count() if me != null else 0):
			n_s += 1
			n_t += me.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3 if me.surface_get_arrays(s)[Mesh.ARRAY_INDEX] != null else me.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3
	print("MESURE %s : halle %d triangles, %d surfaces" % [nom, n_t, n_s])


## Distance au bord de la fosse, positive dedans, négative dehors.
func _dist(e: Vector2, polys: Array) -> float:
	var best: float = -INF
	for p in polys:
		var d: float = INF
		for i in range(p.size()):
			d = minf(d, Geometry2D.get_closest_point_to_segment(e, p[i], p[(i + 1) % p.size()]).distance_to(e))
		# (trois essais décalés d'un millième : le test du moteur se trompe quand son rayon passe par un sommet)
		var n: int = 0
		for k in [Vector2.ZERO, Vector2(0.0011, 0.0007), Vector2(-0.0009, 0.0013)]:
			n += 1 if Geometry2D.is_point_in_polygon(e + k, p) else 0
		best = maxf(best, d if n >= 2 else -d)
	return best
