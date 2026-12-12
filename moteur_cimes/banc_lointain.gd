## Banc du relief lointain : coût de l'anneau d'une station (temps de chargement, mémoire, sommets, temps par image).
##   godot --headless --path moteur -s cimes/banc_lointain.gd -- --mode=normal --depart=domaine --station=PAQUET [--dev]
## Sans écran (--headless), le rendu est factice : ni la carte graphique ni la mémoire vidéo ne sont mesurées ; les
## sommets et la taille des images de l'anneau sont comptés, ce qu'ils coûteront à la carte graphique ne l'est pas.
extends SceneTree
var _main: Node
var _f: int = 0
var _t0: int = Time.get_ticks_msec()
var _pret_ms: int = -1
var _f_pret: int = 0
var _t_pret: int = 0
var _process: float = 0.0
const IMAGES: int = 600


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var r: Node = _main.relief
	if _pret_ms < 0:
		if r != null and r.pret and _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_pret_ms = Time.get_ticks_msec() - _t0
			_f_pret = _f
			_t_pret = Time.get_ticks_usec()
		elif Time.get_ticks_msec() - _t0 > 300000:
			print("BANC_LOINTAIN ECHEC relief pas prêt")
			quit(1)
		return
	_process += Performance.get_monitor(Performance.TIME_PROCESS)
	if _f - _f_pret < IMAGES:
		return
	var sommets: int = 0
	var triangles: int = 0
	var mailles: int = 0
	for c in r.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh:
			var m: ArrayMesh = (c as MeshInstance3D).mesh
			if m.get_surface_count() > 0 and m.surface_get_material(0) == r.get("_mat_loin"):
				var arr: Array = m.surface_get_arrays(0)
				sommets += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				triangles += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				mailles += 1
	var tex: Texture2D = (r.get("_mat_loin") as ShaderMaterial).get_shader_parameter("ortho")
	print("BANC_LOINTAIN ", JSON.stringify({
		"n": ReliefLointainDonnees.N, "pas": ReliefLointainDonnees.PAS,
		"cote_km": (ReliefLointainDonnees.N - 1) * ReliefLointainDonnees.PAS / 1000.0,
		"pret_ms": _pret_ms, "anneau_mailles": mailles, "anneau_sommets": sommets, "anneau_triangles": triangles,
		"photo_px": [tex.get_width(), tex.get_height()] if tex != null else [],
		"memoire_mo": OS.get_static_memory_usage() / 1048576.0, "memoire_pic_mo": OS.get_static_memory_peak_usage() / 1048576.0,
		"process_ms_moyen": 1000.0 * _process / IMAGES,
		"image_ms_reel": (Time.get_ticks_usec() - _t_pret) / 1000.0 / IMAGES}))
	quit(0)
