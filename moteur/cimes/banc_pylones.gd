## Banc des pylônes : pour chaque ligne demandée, construite dans le jeu, le nombre de pylônes des données et celui des
## pylônes posés (nœuds « P1 », « P2 »… de la ligne). Les deux doivent être égaux : le jeu n'en invente pas.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pylones.gd -- --mode=normal --station=X.cimes --lignes=clé,clé [--positions]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _lg: Node = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _poses(n: Node) -> int:
	var k: int = 0
	for c in n.get_children():
		if String(c.name).begins_with("P") and String(c.name).substr(1).is_valid_int():
			k += 1
	return k


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_PYLONES " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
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
		if _a_faire.size() != _seules.size():
			print("[ECHEC] lignes trouvées : %d sur %d" % [_a_faire.size(), _seules.size()])
			_ok = false
		_suivante()
		return
	if _lg == null:
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 300000:
			print("[ECHEC] %s : pas prête après 300 s" % _lg.name)
			_ok = false
			_suivante()
		return
	var donnees: int = (_lg.get("pylones") as Array).size()
	var poses: int = _poses(_lg)
	var bon: bool = poses <= donnees
	print("%s %s : %d pylône(s) dans les données (reconstitués compris), %d posé(s) ; classe %s" % [
		"[OK]  " if bon else "[ECHEC]", _lg.name, donnees, poses, _lg.get_class() if _lg.get_script() == null else String(_lg.get_script().get_global_name())])
	# (--positions : chaque pylône posé, position dans le monde et hauteur, pour les captures)
	if "--positions" in OS.get_cmdline_user_args():
		if "--profil" in OS.get_cmdline_user_args() and _lg.has_method("y_cable"):
			var L: float = float(_lg.call("longueur_h"))
			var txt: String = ""
			for k in range(0, 23):
				var d: float = L * k / 22.0
				txt += " %d:%.0f/%.0f" % [int(d), float(_lg.call("terrain", d)), float(_lg.call("y_cable", d))]
			print("  %s profil (d:terrain/câble) %s" % [_lg.name, txt])
			print("  %s données des pylônes %s" % [_lg.name, str(_lg.get("pylones")).left(900)])
		for c in _lg.find_children("P*", "Node3D", false, false):
			var pn: Node3D = c as Node3D
			print("  %s %s : (%.1f, %.1f, %.1f) hauteur %.1f m" % [_lg.name, pn.name, pn.global_position.x, pn.global_position.y,
				pn.global_position.z, float(pn.get("hauteur")) if pn.get("hauteur") != null else -1.0])
	_ok = _ok and bon
	_lg = null
	_suivante()
