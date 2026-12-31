extends SceneTree
## Logos posés sur les gares (lignes de la station ouverte, bâties sur leur profil de données, sans relief ni décor) :
## combien sont voulus, combien ont trouvé une place, coût ; une image devant chaque logo, une de flanc et une de face par gare.
##   godot --path moteur -s cimes/banc_logos_gares.gd -- DOSSIER --mode=normal --lignes=clé,clé [--station=X.cimes]
const LOGOS: GDScript = preload("res://scripts/logos_remontees.gd")
var _f: int = 0


func _initialize() -> void:
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	if (" ".join(OS.get_cmdline_user_args()).contains("--station=") and DonneesStation.fichiers == null and _f < 20000) or _f < 5:
		return
	process_frame.disconnect(_attendre)
	_tout()


func _tout() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var voulues: PackedStringArray = PackedStringArray()
	for x in a:
		if x.begins_with("--lignes="):
			voulues = x.trim_prefix("--lignes=").split(",")
	for n in root.get_children():
		if n is CanvasLayer or n is Control:
			n.visible = false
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
	sol.rotation_degrees = Vector3(-35, 30, 0)
	root.add_child(sol)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 45.0
	cam.far = 800.0
	root.add_child(cam)
	cam.make_current()
	var rates: int = 0
	for D in RemonteesDonnees.LIGNES:
		if not String(D["cle"]) in voulues:
			continue
		var lg: LigneRemontee = Telepherique.new() if String(D["famille"]) == "cabine_tph" else LigneRemontee.new()
		var prof: PackedVector2Array = PackedVector2Array()
		var y0: float = float(D["profil"][0][1])
		for e in D["profil"]:
			prof.append(Vector2(float(e[0]), float(e[1]) - y0))
		lg.profil = prof
		lg.pylones = (D["pylones"] as Array).duplicate(true)
		lg.name = String(D["cle"])
		lg.famille = String(D["famille"])
		lg.prendre_reglages(D)
		lg.constructeur = String(D.get("constructeur", ""))
		lg.annee = int(str(D.get("annee", "0")))
		lg.quartier = String(D.get("quartier", ""))
		lg.station = String(D.get("station", ""))
		lg.axe_coude = bool(D.get("axe_coude", false))
		lg.voie = float(D["voie"])
		lg.vitesse = float(D["vitesse"])
		lg.espacement = float(D["espacement"])
		lg.sens_droite = bool(D["sens_droite"])
		lg.nom_ligne = String(D["nom"])
		root.add_child(lg)
		lg.construire()
		for _i in range(4): await process_frame
		var l: Array = LOGOS.liste("gare", lg.name, lg.quartier, lg.station)
		for nom in ["GareAval", "GareAmont"]:
			var g: Node3D = lg.find_child(nom, true, false)
			if g == null:
				continue
			var tri: int = 0
			var pieces: int = 0
			var ou: Array = []
			for m in g.find_children("*", "MeshInstance3D", true, false):
				if m.has_meta("logos"):
					pieces += 1
					tri += (m as MeshInstance3D).mesh.get_faces().size() / 3
					var b: AABB = m.global_transform * (m as MeshInstance3D).mesh.get_aabb()
					ou.append("%.1f %.1f %.1f / %.1f %.1f %.1f" % [b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z])
			print("%s %s %s (%s %s %d) : voulus %s, %d pièces, %d triangles, boîte %s" % ["bon   " if pieces > 0 else "RATÉ  ", lg.name, nom, lg.famille, lg.constructeur, lg.annee, l, pieces, tri, ou])
			if pieces == 0: rates += 1
			var aval: bool = nom == "GareAval"
			var c: Vector3 = Vector3(0, (0.0 if aval else lg.terrain(lg.longueur_h())) + lg.H_CABLE_GARE + 0.6, 0.0 if aval else -lg.longueur_h())
			var s: float = 1.0 if aval else -1.0
			c.z += s * lg.l_gare * 0.4
			var vues: Array = []
			for m in g.find_children("Logos*", "MeshInstance3D", true, false):
				var am: Array = (m as MeshInstance3D).mesh.surface_get_arrays(0)
				var de: Vector3 = (m as MeshInstance3D).global_transform * ((m as MeshInstance3D).mesh.get_aabb().get_center())
				var vers: Vector3 = (m as MeshInstance3D).global_transform.basis * (am[Mesh.ARRAY_NORMAL] as PackedVector3Array)[0]
				vues.append(["logo%d" % vues.size(), de + vers * 11.0 + Vector3(2.0, -1.0, 0) - c, de])
			for v in vues + [["flanc", Vector3(17, -1.5, s * 6)], ["face", Vector3(5, -1.5, s * 19)], ["ligne", Vector3(-6, -1.0, -s * 19)]]:
				cam.position = c + v[1]
				cam.look_at(v[2] if v.size() > 2 else c)
				for _i in range(3): await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(a[0].path_join("%s_%s_%s.png" % [lg.name, nom, v[0]]))
		lg.queue_free()
		await process_frame
	print("RESULTAT %s" % ("BON" if rates == 0 else "%d RATÉ" % rates))
	quit(0)
