## Coût des téléskis débrayables à l'endroit de la station où il y en a le plus à la fois : le skieur y est posé, et le
## temps de ligne_remontee par image y est relevé (Prof), une fois les lignes construites.
##   godot --path moteur -s cimes/banc_teleskis_cout.gd -- --mode=normal --depart=domaine --station=X.cimes [--duree=10]
extends SceneTree

const PORTEE: float = 110.0

var _main: Node = null
var _ou: Vector2 = Vector2.INF
var _t: float = 0.0
var _calme: float = 0.0
var _duree: float = 10.0
var _ms: PackedFloat32Array = PackedFloat32Array()
var _im: PackedFloat32Array = PackedFloat32Array()
var _sol: float = 0.0
var _avant: int = 0
var _tu: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(_main)


func _longueur_proche(a: Vector2, b: Vector2, q: Vector2) -> float:
	var n: int = 0
	for k in range(101):
		if a.lerp(b, k / 100.0).distance_to(q) < PORTEE:
			n += 1
	return a.distance_to(b) * n / 101.0


func _choisir() -> void:
	var tk: Array = []
	for e in _main.get("remontees").lignes:
		var lg: LigneRemontee = e[0]
		if lg.famille == "perche_debrayable":
			var b: Vector3 = lg.global_transform * Vector3(0.0, 0.0, -lg.longueur_h())
			tk.append([lg.name, Vector2(lg.global_position.x, lg.global_position.z), Vector2(b.x, b.z)])
	var mieux: float = 0.0
	for l in tk:
		for k in range(11):
			var q: Vector2 = (l[1] as Vector2).lerp(l[2], k / 10.0)
			var s: float = 0.0
			for m in tk:
				s += _longueur_proche(m[1], m[2], q)
			if s > mieux:
				mieux = s
				_ou = q + (l[2] - l[1]).normalized().orthogonal() * 12.0
	var noms: Array = tk.filter(func(m: Array) -> bool: return _longueur_proche(m[1], m[2], _ou) > 0.0).map(func(m: Array) -> String: return String(m[0]))
	print("BANC_TK %d téléskis débrayables ; pire endroit (%.0f, %.0f), %.0f m de ligne à moins de %.0f m : %s" % [tk.size(), _ou.x, _ou.y, mieux, PORTEE, ", ".join(noms)])


func _process(delta: float) -> bool:
	var sk: SkieurJoueur = _main.get("skieur") as SkieurJoueur
	if sk == null or not sk.actif:
		return false
	for n in ["decor", "domaine", "remontees"]:
		var o: Object = _main.get(n)
		if o != null and not bool(o.get("pret")):
			return false
	if _ou == Vector2.INF:
		_choisir()
		if _ou == Vector2.INF:
			quit()
			return true
		var h: float = (_main.get("relief") as ReliefBuilder).hauteur_sol(_ou.x, _ou.y)
		(_main.get("collisions") as Object).call("assurer_autour", Vector3(_ou.x, h, _ou.y))
		sk.activer(Vector3(_ou.x, h + 0.1, _ou.y), 0.0)
		return false
	_calme = _calme + delta if _main.get("remontees").get("_en_cours") == null else 0.0
	if _calme < 12.0:
		return false
	if not Prof.actif:
		Prof.actif = true
		Prof.t.clear()
		_avant = 0
		_tu = Time.get_ticks_usec()
		var relief: ReliefBuilder = _main.get("relief")
		var t0: int = Time.get_ticks_usec()
		for k in range(400):
			relief.hauteur_sol(_ou.x + k * 0.05, _ou.y)
		_sol = (Time.get_ticks_usec() - t0) / 400.0
		return false
	var u: int = Time.get_ticks_usec()
	var c: int = int(Prof.t.get("ligne_remontee", 0))
	_ms.append((c - _avant) / 1000.0)
	_im.append((u - _tu) / 1000.0)
	_avant = c
	_tu = u
	_t += delta
	if _t < _duree:
		return false
	_ms.sort()
	_im.sort()
	print("BANC_TK_RES ligne_remontee médiane %.2f p95 %.2f max %.2f ms ; image médiane %.2f p95 %.2f ms ; sol sous la trace %.1f us ; %d images" % [
		_ms[_ms.size() / 2], _ms[int(_ms.size() * 0.95)], _ms[_ms.size() - 1], _im[_im.size() / 2], _im[int(_im.size() * 0.95)], _sol, _ms.size()])
	quit()
	return true
