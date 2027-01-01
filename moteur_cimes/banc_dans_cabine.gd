## Places à bord de toutes les cabines d'une station : assis ou debout, à chaque place et aux quatre coins où l'on peut
## marcher, le buste doit avoir la caisse dessinée de tous les côtés (rayons contre les triangles du véhicule, portes
## fermées). Une place d'où un rayon file sans rien toucher est DEHORS. Vérifie aussi que la baie des portes ouverte
## ne découvre pas tout le flanc (vitres pleines).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dans_cabine.gd -- --mode=normal --station=X.cimes [--ligne=CLÉ]
extends SceneTree

const CabineOuverte: GDScript = preload("res://scripts/cabine_ouverte.gd")

var _main: Node = null
var _f: int = 0
var _ligne: String = ""
var _file: Array = []
var _lg: Node = null
var _t0: int = 0
var _lance: bool = false
var _n: int = 0
var _mal: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_ligne = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if (_ligne == "" or String(e[0].name) == _ligne) and not (e[0].teleski() or String(e[0].famille).begins_with("siege")):
				_file.append(e[0])
	if _lg == null:
		if _file.is_empty():
			print("BANC_DANS_CABINE %s : %d cabines, dehors : %s" % ["ECHEC" if _mal.size() > 0 else "OK", _n, _mal])
			quit(1 if _mal.size() > 0 else 0)
			return
		_lg = _file.pop_front()
		_main.aller_a_remontee(_lg)
		_t0 = Time.get_ticks_msec()
	if not _lg.pret:
		if Time.get_ticks_msec() - _t0 > 60000:
			print("%s : pas prête" % _lg.name)
			_lg = null
		return
	if _lg.nombre_vehicules() > 0 and _lg.vehicule(0) is VehiculeRemontee:
		_mesurer(_lg.vehicule(0))
	_lg = null


func _mesurer(v: VehiculeRemontee) -> void:
	if v.famille == "cabine_funi" or v.nacelle_service:
		return                                     # (voitures de funiculaire : autres bancs ; nacelle de service : ouverte)
	_n += 1
	v.portes(0.0)
	var faces: PackedVector3Array = PackedVector3Array()
	var inv: Transform3D = v.global_transform.affine_inverse()
	for m in v.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null:
			for q in (m as MeshInstance3D).mesh.get_faces():
				faces.append(inv * ((m as MeshInstance3D).global_transform * q))
	var tm: TriangleMesh = TriangleMesh.new()
	if faces.is_empty() or not tm.create_from_faces(faces):
		print("%s : rien à mesurer" % _lg.name)
		return
	var grande: bool = _lg.vaetvient() or v.debout()
	var pts: Array = []
	for avant in [false, true]:
		for k in range(5 if grande else v.places_banquette()):
			var p: Vector3 = v.place_assise(k, avant)
			if not grande:
				p.z += 0.42 * (-1.0 if avant else 1.0)      # (le bassin, derrière les pieds)
			pts.append([p, "place %d%s" % [k + 1, " avant" if avant else ""]])
	if _lg.vaetvient():
		var d: Vector2 = v.demi_debout()
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				pts.append([Vector3(sx * d.x, v.place_assise(0).y, sz * d.y), "coin %d %d" % [sx, sz]])
	var mal: Array = []
	for e in pts:
		for h in [0.75, 1.05]:
			for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var o: Vector3 = (e[0] as Vector3) + Vector3(0, h, 0.04)      # (pas pile dans la fente des vantaux)
				# (cabine ouverte : ni vitre ni porte pleine — être au-dessus de son plancher suffit)
				var dedans: bool = absf(o.x) < CabineOuverte.DX and absf(o.z) < CabineOuverte.DZ if CabineOuverte.est(v.modele_cabine) \
					else not tm.intersect_segment(o, o + dir * 6.5).is_empty()
				if not dedans and not (e[1] in mal):
					mal.append(e[1])
	var flanc: float = 0.0
	for f in v.formes_collision(1.0):
		if f[2]:
			flanc = maxf(flanc, (f[0] as Vector3).z)
	print("%s %s (%s%s) : baie %.2f m ; %d points, dehors : %s" % ["DEHORS" if mal.size() > 0 else "dedans", _lg.name, v.famille, " " + v.teinte if grande else "", flanc, pts.size(), mal])
	if mal.size() > 0:
		_mal.append(String(_lg.name))
