## Arrivée au pied de chaque remontée (bouton « aller à ») : depuis le point de dépose, le skieur doit pouvoir s'éloigner
## d'au moins --loin mètres (15 par défaut) à pied, sans traverser de mur. Le voisinage est exploré de mètre en mètre avec
## un corps debout (capsule), marches de 45 cm permises : « COINCÉ » quand tout est fermé autour.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_arrivees.gd -- --mode=normal --station=X.cimes [--ligne=CLÉ] [--part=i/n]
extends SceneTree

const MAX_CASES: int = 900
var _main: Node = null
var _f: int = 0
var _ligne: String = ""
var _part: Array = [0, 1]
var _loin: float = 15.0
var _file: Array = []
var _lg: Node = null
var _t0: int = 0
var _attente: int = 0
var _n: int = 0
var _coinces: Array = []
var _lance: bool = false
var _carte: Dictionary = {}
var _corps: CapsuleShape3D = CapsuleShape3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_ligne = a.trim_prefix("--ligne=")
		elif a.begins_with("--part="):
			_part = [a.trim_prefix("--part=").get_slice("/", 0).to_int(), maxi(a.get_slice("/", 1).to_int(), 1)]
		elif a.begins_with("--loin="):
			_loin = a.trim_prefix("--loin=").to_float()
	_corps.radius = 0.25
	_corps.height = 1.30
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	physics_frame.connect(_tick)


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
		var k: int = 0
		for e in _main.remontees.lignes:
			if _ligne == "" or String(e[0].name) == _ligne:
				if k % int(_part[1]) == int(_part[0]):
					_file.append(e[0])
				k += 1
	if _lg == null:
		if _file.is_empty():
			print("BANC_ARRIVEES %s : %d remontées, %d coincées %s" % ["ECHEC" if _coinces.size() > 0 else "OK", _n, _coinces.size(), _coinces])
			quit(1 if _coinces.size() > 0 else 0)
			return
		_lg = _file.pop_front()
		_main.aller_a_remontee(_lg)
		_t0 = Time.get_ticks_msec()
		_attente = 0
	if not _lg.pret:
		if Time.get_ticks_msec() - _t0 > 60000:
			print("%s : pas prête" % _lg.name)
			_lg = null
		return
	_attente += 1
	if _attente == 20:
		_main.aller_a_remontee(_lg)            # (ses murs sont là : le vrai choix de la dépose)
	if _attente < 50:
		return
	_n += 1
	var r: Array = _explorer(_main.skieur.global_position)
	if not r[0]:
		_coinces.append(String(_lg.name))
	if not r[0] or _ligne != "":
		print("%s %s : %d cases libres, %.1f m au plus loin" % ["COINCÉ" if not r[0] else "libre", _lg.name, r[1], r[2]])
	if not r[0]:                                   # plan vu de dessus, x vers la droite, z vers le bas (# mur, v vide, ^ marche)
		print("   skieur en %s" % _main.skieur.global_position)
		for z in range(-14, 15):
			var l: String = ""
			for x in range(-14, 15):
				l += String(_carte.get(Vector2i(x, z), " "))
			if l.strip_edges() != "":
				print("   |" + l)
	_lg = null


func _sol(p: Vector3) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 3.0, 0))
	q.exclude = [_main.skieur.get_rid()]
	var t: Dictionary = _main.get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = _main.relief.hauteur(p.x, p.z) if _main.relief.has_method("hauteur") else -INF
	return maxf(float(t["position"].y), y if absf(y - p.y) < 3.0 else -INF) if not t.is_empty() else y


func _libre(a: Vector3, b: Vector3) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _corps
	q.exclude = [_main.skieur.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3(0, 0.45 + 0.68, 0))
	q.motion = b - a
	var m: PackedFloat32Array = _main.get_world_3d().direct_space_state.cast_motion(q)
	return m.is_empty() or m[0] > 0.98


func _explorer(p0: Vector3) -> Array:
	var vus: Dictionary = {Vector2i.ZERO: true}
	_carte = {Vector2i.ZERO: "O"}
	var file: Array = [[Vector2i.ZERO, p0]]
	var loin: float = 0.0
	while not file.is_empty() and vus.size() < MAX_CASES:
		var e: Array = file.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c: Vector2i = e[0] + d
			if vus.has(c):
				continue
			var b: Vector3 = Vector3(p0.x + c.x, e[1].y, p0.z + c.y)
			b.y = _sol(b)
			if not is_finite(b.y) or absf(b.y - e[1].y) > 1.2:
				_carte[c] = "v" if b.y < e[1].y else "^"
				continue
			if not _libre(e[1], b):
				_carte[c] = "#"
				continue
			_carte[c] = "."
			vus[c] = true
			file.append([c, b])
			loin = maxf(loin, Vector2(c).length())
			if loin >= _loin:
				return [true, vus.size(), loin]
	return [false, vus.size(), loin]
