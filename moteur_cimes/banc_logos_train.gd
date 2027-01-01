extends SceneTree
## Logos des rames de train d'une station : pièces posées, et une image de flanc par ligne (sa vraie livrée).
##   godot --path moteur -s cimes/banc_logos_train.gd -- DOSSIER STATION TRAINS.json [CLÉ,CLÉ…]


func _initialize() -> void:
	_tout()


func _tout() -> void:
	for _i in range(5): await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args()
	ReliefFin.station_pack = a[1]
	for n in root.get_children():
		if n is CanvasLayer or n is Control:
			n.visible = false
	var td: Node3D = load("res://cimes/trains_domaine.gd").new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.position = Vector3(8.5, 2.4, 3)
	cam.look_at(Vector3(0, 1.6, 0))
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(a[2]))
	var choix: PackedStringArray = a[3].split(",") if a.size() > 3 else PackedStringArray()
	for l in (lu as Dictionary)["trains"]:
		var cle: String = l["cle"]
		if not choix.is_empty() and not choix.has(cle):
			continue
		# (couleurs : des listes dans le JSON, des Color dans le jeu après la porte)
		var rame: Dictionary = (l["rame"] as Dictionary).duplicate()
		for k in rame:
			if rame[k] is Array and (rame[k] as Array).size() in [3, 4]:
				var q: Array = rame[k]
				rame[k] = Color(q[0], q[1], q[2], q[3] if q.size() > 3 else 1.0)
		var desc: Dictionary = load("res://cimes/trains_rame.gd").description(rame)
		var r: Dictionary = td._voiture({"cle": cle, "desc": desc}, 0)
		var vs: Array = r.values().filter(func(x: Variant) -> bool: return x is Node3D and x.has_meta("rame_de_train"))
		if vs.is_empty():
			print("RESULTAT RATÉ %s : pas de voiture (%s)" % [cle, r.keys()])
			continue
		var v: Node3D = vs[0]
		root.add_child(v)
		for _i in range(6): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[0].path_join("%s.png" % cle))
		var n: int = v.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.has_meta("logos")).size()
		print("RESULTAT %s %s : %d pièce" % ["BON" if n == 1 else "RATÉ", cle, n])
		v.queue_free()
	quit(0)
