extends SceneTree
## Banc des logos (logos_remontees.gd) : lisibles, à l'endroit (véhicule en miroir compris), sans clignotement contre la tôle
## même à écart nul, solidaires du vantail, retirés de loin ; coût compté. Sans station : quelques caisses simples.
##   godot --path moteur -s cimes/banc_logos.gd -- DOSSIER_DES_IMAGES [station]
## Contrôles chiffrés (code de sortie 1 si l'un échoue), puis images : jour, nuit, loin, planche de tous les logos.

const Logos: GDScript = preload("res://scripts/logos_remontees.gd")
var rates: int = 0


func _initialize() -> void:
	_tout()


func _dire(ok: bool, t: String) -> void:
	print(("bon   " if ok else "RATÉ  ") + t)
	if not ok:
		rates += 1


func _caisse(x: float, miroir: bool, logo: String, coul: Color) -> Node3D:
	var n: Node3D = Node3D.new()
	root.add_child(n)
	n.position = Vector3(x, 0, 0)
	if miroir:
		n.scale = Vector3(-1, 1, 1)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(2, 2, 2)
	mi.mesh = b
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = coul
	mi.material_override = m
	n.add_child(mi)
	# écart NUL avec la tôle : c'est le cas le plus dur
	Logos.poser_groupe(n, [[logo, Vector3(0, 0, 1), Vector3(0, 0, 1), 1.6], [logo, Vector3(0, 0, -1), Vector3(0, 0, -1), 1.6],
		[logo, Vector3(1, 0, 0), Vector3(1, 0, 0), 1.6]])
	return n


func _photo(dossier: String, nom: String) -> Image:
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var im: Image = root.get_texture().get_image()
	im.save_png(dossier.path_join(nom + ".png"))
	return im


## Part des points clairs (le logo est blanc sur caisse sombre) dans la moitié gauche et la moitié droite d'une zone.
func _clairs(im: Image, r: Rect2i) -> Vector2:
	var c: Vector2 = Vector2.ZERO
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if im.get_pixel(x, y).get_luminance() > 0.75:
				if x < r.position.x + r.size.x / 2: c.x += 1.0
				else: c.y += 1.0
	return c


func _tout() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var dossier: String = a[0] if a.size() > 0 else "user://"
	DirAccess.make_dir_recursive_absolute(dossier)
	var table: Dictionary = Logos._lire()
	_dire((table["logos"] as Dictionary).size() > 60, "%d logos dans la table" % (table["logos"] as Dictionary).size())
	var manquants: Array = []
	var n_l: int = 0
	for s in table["stations"]:
		for bloc in (table["stations"][s]["lignes"] as Dictionary).values() + (table["stations"][s]["secteurs"] as Dictionary).values():
			for g in bloc:
				for p in bloc[g]:
					n_l += 1
					if not Logos.existe(p[0]): manquants.append(p[0])
	_dire(manquants.is_empty(), "%d poses relevées, toutes dessinées %s" % [n_l, manquants])
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.35, 0.60)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35, 25, 0)
	root.add_child(sol)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	cam.far = 1000.0
	root.add_child(cam)
	cam.position = Vector3(0, 0, 9)
	cam.make_current()
	var g: Node3D = _caisse(-1.6, false, "poma_blanc", Color(0.10, 0.11, 0.13))
	var d: Node3D = _caisse(1.6, true, "poma_blanc", Color(0.10, 0.11, 0.13))
	var im: Image = await _photo(dossier, "1_droit_et_miroir")
	var w: int = im.get_width()
	var h: int = im.get_height()
	var cg: Vector2 = _clairs(im, Rect2i(int(w * 0.2492), int(h * 0.33), int(w * 0.192), int(h * 0.34)))
	var cd: Vector2 = _clairs(im, Rect2i(int(w * 0.5586), int(h * 0.33), int(w * 0.192), int(h * 0.34)))
	_dire(cg.x + cg.y > 300.0, "logo visible à écart nul (%d points clairs)" % int(cg.x + cg.y))
	_dire(absf(cg.x - cd.x) < 0.05 * cg.x + 20 and absf(cg.y - cd.y) < 0.05 * cg.y + 20, "miroir à l'endroit : gauche/droite %s, en miroir %s" % [cg, cd])
	# clignotement : la caméra recule, la part de logo visible doit suivre 1/d² sans trou
	var pire: float = 1.0
	d.visible = false
	for i in range(14):
		var dist: float = 4.0 + 4.0 * i
		cam.position = Vector3(-1.6 + dist * 0.35, dist * 0.12, 1.0 + dist)
		cam.look_at(Vector3(-1.6, 0, 1))
		for _k in range(2):
			await process_frame
		await RenderingServer.frame_post_draw
		var q: Image = root.get_texture().get_image()
		var c: Vector2 = _clairs(q, Rect2i(0, 0, w, h))
		var attendu: float = (cg.x + cg.y) * pow(8.0 / (cam.position - Vector3(-1.6, 0, 1)).length(), 2.0)
		if i < 8:
			pire = minf(pire, (c.x + c.y) / attendu)
	_dire(pire > 0.55, "aucun trou contre la tôle de 4 à 32 m (pire part visible %.2f)" % pire)
	cam.position = Vector3(-1.6, 0, Logos.PORTEE + 15.0)
	cam.look_at(Vector3(-1.6, 0, 1))
	var loin: Image = await _photo(dossier, "2_retire_de_loin")
	var cl: Vector2 = _clairs(loin, Rect2i(w / 2 - 20, h / 2 - 20, 40, 40))
	_dire(cl.x + cl.y == 0.0, "retiré au-delà de %d m (points clairs restants %d)" % [int(Logos.PORTEE), int(cl.x + cl.y)])
	var am: Mesh = (g.get_node("Logos") as MeshInstance3D).mesh
	_dire(am == (d.get_node("Logos") as MeshInstance3D).mesh, "maillage partagé entre véhicules : %d triangles, %d surface" % [am.get_faces().size() / 3, am.get_surface_count()])
	# porte : le logo est enfant du vantail, il part avec lui
	var vantail: Node3D = Node3D.new()
	g.add_child(vantail)
	var lp: MeshInstance3D = Logos.poser(vantail, "poma_blanc", Vector3(0, 0, 1.0), Vector3(0, 0, 1), 0.5)
	var avant: Vector3 = lp.global_position
	vantail.position.x = 0.6
	_dire((lp.global_position - avant).is_equal_approx(Vector3(0.6, 0, 0)), "logo de porte solidaire du vantail")
	var t0: int = Time.get_ticks_usec()
	var hote: Node3D = Node3D.new()
	root.add_child(hote)
	for _i in range(500):
		Logos.poser_groupe(hote, [["poma_blanc", Vector3(0, 0, 1), Vector3(0, 0, 1), 1.6], ["poma_blanc", Vector3(0, 0, -1), Vector3(0, 0, -1), 1.6],
			["poma_blanc", Vector3(1, 0, 0), Vector3(1, 0, 0), 1.6]])
	print("coût  %.3f ms par véhicule à la construction ; à l'image : 1 appel et 6 triangles par véhicule à moins de %d m" % [(Time.get_ticks_usec() - t0) / 500000.0, int(Logos.PORTEE)])
	hote.queue_free()
	for s in table["images"]:
		print("coût  %s : %.1f Mo sur la carte" % [s, table["images"][s][0] * table["images"][s][1] * 4 * 1.333 / 1048576.0])
	g.queue_free()
	d.queue_free()
	# planche : tous les logos sur panneaux, jour puis nuit
	var k: int = 0
	var cles: Array = (table["logos"] as Dictionary).keys()
	cles.sort()
	for c in cles:
		var t: Vector2 = Logos.taille(c, 1.0)
		var l: float = Logos.largeur_dans(c, 1.0, 1.0, 0.42)
		var p: MeshInstance3D = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(1.08, 0.5)
		p.mesh = qm
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.35, 0.38, 0.42)
		p.material_override = m
		root.add_child(p)
		p.position = Vector3(-6.05 + 1.1 * (k % 12), 2.9 - 0.52 * int(k / 12.0), 0)
		Logos.poser(p, c, Vector3.ZERO, Vector3(0, 0, 1), l)
		k += 1
		if t.y <= 0.0: _dire(false, c)
	cam.position = Vector3(0, 0.1, 9.6)
	cam.rotation = Vector3.ZERO
	await _photo(dossier, "3_planche_jour")
	sol.light_energy = 0.0
	env.ambient_light_energy = 0.12
	env.background_color = Color(0.01, 0.015, 0.03)
	var lampe: OmniLight3D = OmniLight3D.new()
	lampe.position = Vector3(-3, 1.5, 2.0)
	lampe.omni_range = 7.0
	lampe.light_energy = 1.5
	root.add_child(lampe)
	await _photo(dossier, "4_planche_nuit")
	print("RESULTAT %s" % ("BON" if rates == 0 else "%d RATÉ" % rates))
	quit(1 if rates > 0 else 0)
