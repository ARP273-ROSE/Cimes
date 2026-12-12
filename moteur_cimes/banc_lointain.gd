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
	var couronne_triangles: int = 0
	var raccord: float = -1.0
	for c in r.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh:
			var m: ArrayMesh = (c as MeshInstance3D).mesh
			var couronne: bool = String(c.name).begins_with("Couronne")
			if m.get_surface_count() > 0 and (m.surface_get_material(0) == r.get("_mat_loin") or couronne):
				var arr: Array = m.surface_get_arrays(0)
				sommets += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				triangles += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				mailles += 1
				if couronne:
					couronne_triangles += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					raccord = _raccord(r, arr[Mesh.ARRAY_VERTEX])
	var tex: Texture2D = (r.get("_mat_loin") as ShaderMaterial).get_shader_parameter("ortho")
	print("BANC_LOINTAIN ", JSON.stringify({
		"n": ReliefLointainDonnees.N, "pas": ReliefLointainDonnees.PAS,
		"cote_km": (ReliefLointainDonnees.N - 1) * ReliefLointainDonnees.PAS / 1000.0,
		"pret_ms": _pret_ms, "anneau_mailles": mailles, "anneau_sommets": sommets, "anneau_triangles": triangles,
		"couronne_triangles": couronne_triangles, "raccord_ecart_max_m": raccord, "rss_max_mo": _rss_max_mo(),
		"photo_px": [tex.get_width(), tex.get_height()] if tex != null else [],
		"memoire_mo": OS.get_static_memory_usage() / 1048576.0, "memoire_pic_mo": OS.get_static_memory_peak_usage() / 1048576.0,
		"relief_temps_ms": r.get("temps_ms"), "couronne_ms": r.get("couronne_ms"),
		"process_ms_moyen": 1000.0 * _process / IMAGES,
		"image_ms_reel": (Time.get_ticks_usec() - _t_pret) / 1000.0 / IMAGES}))
	quit(0)


## Pic de mémoire résidente du processus (Linux : VmHWM de /proc/self/status), -1 ailleurs.
func _rss_max_mo() -> float:
	var f: FileAccess = FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1.0
	# (fichier de /proc : taille annoncée nulle, lu ligne à ligne)
	while not f.eof_reached():
		var l: String = f.get_line()
		if l.begins_with("VmHWM:"):
			return float(l.split(":")[1].strip_edges().split(" ")[0]) / 1024.0
	return -1.0


## Anneau à deux mailles : plus grand écart vertical (m) entre le bord de l'anneau fin (hauteurs du maillage, _hl du
## relief) et le bord du trou de la couronne (ses sommets, droite entre deux nœuds) — une fente si plus que la jupe.
func _raccord(r: Node, verts: PackedVector3Array) -> float:
	var t: Dictionary = DonneesStation.table("RELIEF_COURONNE")
	var hl: PackedFloat32Array = r.get("_hl")
	var n_f: int = ReliefLointainDonnees.N
	if t.is_empty() or hl.size() != n_f * n_f:
		return -1.0
	var n_c: int = int(t["n"])
	var a: int = int(t["trou"][0])
	var m: int = int(t["trou"][1]) - a
	var k: int = (n_f - 1) / m
	var ecart: float = 0.0
	for cote in range(4):
		var fixe_f: int = 0 if cote % 2 == 0 else n_f - 1
		var fixe_c: int = a if cote % 2 == 0 else a + m
		for q in range(n_f):
			var t_c: int = mini(q / k, m - 1)
			var s: float = float(q - t_c * k) / k
			var i_f: int = fixe_f * n_f + q if cote < 2 else q * n_f + fixe_f
			var c0: int = fixe_c * n_c + a + t_c if cote < 2 else (a + t_c) * n_c + fixe_c
			var c1: int = c0 + 1 if cote < 2 else c0 + n_c
			ecart = maxf(ecart, absf(hl[i_f] - lerpf(verts[c0].y, verts[c1].y, s)))
	return ecart
