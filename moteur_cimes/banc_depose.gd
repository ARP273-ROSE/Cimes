## Banc de la dépose au pied d'une remontée (clic sur la carte) : 12 s après la dépose, le skieur tient debout, au
## niveau du sol ou au-dessus, et ni plancher ni toit de gare ne le couvre (rayon vers le ciel).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depose.gd -- --mode=normal --station=X.cimes --lignes=clé,clé
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _lg: Node = null
var _t: float = 0.0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false
var _fin: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_DEPOSE " + ("OK" if _ok else "ECHEC"))
		_fin = true
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		return
	_lg = _a_faire.pop_front()
	_t = 0.0
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _fin or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		_suivante()
		return
	if _lg == null:
		return
	_t += 1.0 / 60.0
	if not bool(_lg.get("pret")) or _t < 12.0:
		return
	var sk: Node3D = _main.skieur
	var p: Vector3 = sk.global_position
	var sol: float = relief.hauteur_sol(p.x, p.z)
	var espace: PhysicsDirectSpaceState3D = sk.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.2, 0), p + Vector3(0, 40.0, 0))
	q.exclude = [sk.get_rid()] if sk is CollisionObject3D else []
	var toit: Dictionary = espace.intersect_ray(q)
	var debout: bool = sk is CharacterBody3D and (sk as CharacterBody3D).is_on_floor()
	var bon: bool = p.y > sol - 0.3 and toit.is_empty()
	print("%s %s : skieur à %.1f m du sol (%.1f), au sol %s, couvert %s, à %.1f m de l'origine de la ligne" % [
		"[OK]  " if bon else "[ECHEC]", _lg.name, p.y - sol, p.y, debout,
		("oui (%s à %.1f m)" % [String((toit["collider"] as Node).name), (toit["position"] as Vector3).y - p.y]) if not toit.is_empty() else "non",
		Vector2(p.x - _lg.global_position.x, p.z - _lg.global_position.z).length()])
	_ok = _ok and bon
	_lg = null
	_suivante()
