extends SceneTree
## Logos posés sur de vrais véhicules, sans station : de près, à 30 m, porte ouverte ; coût (triangles, pièces, durée).
##   godot --path moteur -s cimes/banc_logos_vehicules.gd -- DOSSIER [STATION@]FAMILLE:PLACES:LIGNE:SECTEUR[:TEINTE[:MODELE]] …

const Logos: GDScript = preload("res://scripts/logos_remontees.gd")


func _initialize() -> void:
	_tout()


func _compte(v: Node) -> Array:
	var t: int = 0
	var n: int = 0
	for g in v.find_children("*", "MeshInstance3D", true, false):
		if g.has_meta("logos") and (g as MeshInstance3D).mesh != null:
			n += 1
			t += (g as MeshInstance3D).mesh.get_faces().size() / 3
	return [n, t]


func _photo(chemin: String) -> void:
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(chemin)


## Part du logo réellement visible sur sa tôle : image du logo seul contre image du logo posé.
func _part_visible(v: Node3D) -> float:
	var logos: Array = v.find_children("*", "MeshInstance3D", true, false).filter(func(g: Node) -> bool: return g.has_meta("logos"))
	var autres: Array = v.find_children("*", "GeometryInstance3D", true, false).filter(func(g: Node) -> bool: return not g.has_meta("logos"))
	var im: Array = []
	for etat in [[true, true], [false, true], [true, false], [false, false]]:
		for g in logos: g.layers = 1 if etat[0] else 2
		for g in autres: g.layers = 1 if etat[1] else 2
		for _i in range(2): await process_frame
		await RenderingServer.frame_post_draw
		im.append(root.get_texture().get_image())
	for g in logos + autres: g.layers = 1
	var pose: int = 0
	var seul: int = 0
	for y in range(im[0].get_height()):
		for x in range(im[0].get_width()):
			var a: Color = im[2].get_pixel(x, y)
			var b: Color = im[3].get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.25:
				seul += 1
				a = im[0].get_pixel(x, y)
				b = im[2].get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.10:
					pose += 1
	return float(pose) / seul if seul > 50 else -1.0


func _tout() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.7
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sol: DirectionalLight3D = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-30, 35, 0)
	root.add_child(sol)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 45.0
	cam.far = 500.0
	root.add_child(cam)
	cam.make_current()
	VehiculeRemontee.NUMEROS_FIXES = true
	var rates: int = 0
	for x in a.slice(1):
		if x.begins_with("--"):
			continue
		var e: String = x.get_slice("@", 1) if x.contains("@") else x
		var st: String = x.get_slice("@", 0) if x.contains("@") else ""
		var q: PackedStringArray = e.split(":")
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = q[0]
		v.cabine = q[0].begins_with("cabine")
		v.places_cabine = int(q[1])
		v.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne(q[2], v.famille, v.places_cabine)
		v.teinte = q[4] if q.size() > 4 else ""
		if q.size() > 5:
			if v.cabine: v.modele_cabine = q[5]
			else: v.modele_siege = q[5]
		var genre: String = "cabine" if v.cabine else "siege"
		var voulus: Array = Logos.liste(genre, q[2], q[3], "", st)
		var t0: int = Time.get_ticks_usec()
		root.add_child(v)
		for _i in range(3): await process_frame
		var sans: int = Time.get_ticks_usec() - t0
		root.remove_child(v)
		v.free()
		v = VehiculeRemontee.new()
		v.famille = q[0]
		v.cabine = q[0].begins_with("cabine")
		v.places_cabine = int(q[1])
		v.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne(q[2], v.famille, v.places_cabine)
		v.teinte = q[4] if q.size() > 4 else ""
		if q.size() > 5:
			if v.cabine: v.modele_cabine = q[5]
			else: v.modele_siege = q[5]
		v.logos = voulus
		v.inscription_tph = false
		v.miroir = true
		root.add_child(v)
		v.scale.x = -1.0
		for _i in range(3): await process_frame
		if not v.cabine:              # (assis : garde-corps baissé, bulle fermée)
			v.garde_corps(1.0)
			v.bulle(1.0)
		var c: Array = _compte(v)
		var support: Node3D = v.find_child("Caisse", true, false) if v.cabine else v.find_child("Siege", true, false)
		var m: Vector3 = support.global_position + Vector3(0, -1.2 if v.cabine else -0.6, 0)
		print("%s %s : voulus %s, posés %d pièces, %d triangles (premier véhicule %d ms)" % ["bon   " if c[0] > 0 else "RATÉ  ", e, voulus, c[0], c[1], sans / 1000])
		if c[0] == 0: rates += 1
		var nom: String = "%s_%s" % [q[2], q[0]]
		var i: int = 0
		for vue in [[Vector3(1.6, 0.4, 4.2), "bout"], [Vector3(-3.0, 0.3, -3.6), "arriere"], [Vector3(4.0, 0.5, 2.0), "porte"], [Vector3(-9, 2, 28.5), "30m"]]:
			cam.position = m + vue[0] * (2.1 if q[0] == "cabine_tph" and i < 3 else 1.0)
			cam.look_at(m)
			if i < 2:
				cam.make_current()
				cam.cull_mask = 1
				var pv: float = await _part_visible(v)
				if pv >= 0.0:
					print("%s %s : %d %% du logo visible sur sa tôle" % ["bon   " if pv > 0.93 else "RATÉ  ", vue[1], int(pv * 100)])
					if pv <= 0.93: rates += 1
			await _photo(a[0].path_join("%s_%d_%s.png" % [nom, i, vue[1]]))
			i += 1
		root.remove_child(v)
		v.free()
	print("RESULTAT %s" % ("BON" if rates == 0 else "%d RATÉ" % rates))
	quit(1 if rates > 0 else 0)
