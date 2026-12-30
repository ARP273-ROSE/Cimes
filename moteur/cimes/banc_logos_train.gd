extends SceneTree
## Logo d'une rame de train : pièces posées, et une image de flanc.
##   godot --path moteur -s cimes/banc_logos_train.gd -- DOSSIER STATION CLÉ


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
	var desc: Dictionary = load("res://cimes/trains_rame.gd").description({"caisse": Color(0.8, 0.25, 0.09)})
	var r: Dictionary = td._voiture({"cle": a[2], "desc": desc}, 0)
	var v: Node3D = r.values().filter(func(x: Variant) -> bool: return x is Node3D and x.has_meta("rame_de_train"))[0]
	root.add_child(v)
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
	cam.position = Vector3(11, 2.6, 4)
	cam.look_at(Vector3(0, 1.6, 0))
	for _i in range(6): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0].path_join("train.png"))
	var n: int = v.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.has_meta("logos")).size()
	print("RESULTAT %s : %d pièce" % ["BON" if n == 1 else "RATÉ", n])
	quit(0)
