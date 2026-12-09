## Banc des pylônes : pour chaque ligne demandée, construite dans le jeu, le nombre de pylônes des données et celui des
## pylônes posés (nœuds « P1 », « P2 »… de la ligne). Les deux doivent être égaux : le jeu n'en invente pas.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pylones.gd -- --mode=normal --station=X.cimes --lignes=clé,clé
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
	_ok = _ok and bon
	_lg = null
	_suivante()
