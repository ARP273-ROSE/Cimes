## Capture d'écran du jeu à l'arrivée à ski, pour voir le rendu sur une machine sans carte graphique (lent).
##   xvfb-run -a godot --rendering-driver opengl3 --path moteur -s cimes/banc_capture.gd -- SORTIE.png \
##       --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 [--station=X.cimes] [--cap=DEGRÉS] [--haut=M] [--images=N]
extends SceneTree

var _main: Node = null
var _entre: int = 0
var _f: int = 0
var _sortie: String = ""
var _cap: float = INF
var _haut: float = 0.0
var _vers: Vector2 = Vector2.INF
var _images: int = 40          # images attendues après l'entrée (rendu logiciel : jusqu'à plusieurs minutes l'image)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_sortie = a
		elif a.begins_with("--cap="):
			_cap = deg_to_rad(float(a.trim_prefix("--cap=")))
		elif a.begins_with("--images="):
			_images = maxi(int(a.trim_prefix("--images=")), 3)
		elif a.begins_with("--haut="):
			_haut = float(a.trim_prefix("--haut="))
		elif a.begins_with("--vers="):
			# point du monde à regarder (x,z) : le skieur y est posé avant la vue d'en haut
			var q: PackedStringArray = a.trim_prefix("--vers=").split(",")
			if q.size() == 2:
				_vers = Vector2(float(q[0]), float(q[1]))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _entre == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_entre = _f
			if _cap != INF:
				_main.skieur.cam_yaw = _cap
		return
	if _haut > 0.0 and _f == _entre + 1:
		# vue d'en haut : caméra libre au-dessus du skieur, regard vers lui
		var cam: Camera3D = Camera3D.new()
		get_root().add_child(cam)
		if _vers.is_finite() and _main.relief != null:
			_main.skieur.global_position = Vector3(_vers.x, _main.relief.hauteur_sol(_vers.x, _vers.y) + 1.0, _vers.y)
		var p: Vector3 = _main.skieur.global_position
		cam.far = 40000.0
		cam.global_position = p + Vector3(_haut * 0.8, _haut, _haut * 0.8)
		cam.look_at(p)
		cam.make_current()
	if _f == _entre + _images:
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie)
		quit(0)
