## À bord, du quai au troisième pylône : chaque train de galets (sortie de gare comprise) déclenche sa prise, au bon endroit.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_son_depart.gd -- --mode=normal --station=X.cimes --ligne=clé
extends SceneTree

var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _f: int = 0
var _t: float = 0.0
var _i: int = -1
var _vus: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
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
	var rd: Node = _main.remontees
	if _lg == null:
		_lg = rd.call("_ligne_nommee", _cle)
		_main.aller_a_remontee(_lg)
	_t += 1.0 / 30.0
	if not _lg.pret or _t < 10.0:
		return
	var sons: Node = rd.sons
	if _i < 0:
		for i in _lg._vehicules.size():
			var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
			if z[0] == "gare_aval" and float(z[1]) > float(z[2]) * 0.5:
				_i = i
				rd._rasseoir_reste(_lg, i, true, Vector3.ZERO)
				break
		return
	var d: float = -_lg.point(float(_lg._vehicules[_i][1]))[0].z
	for k in sons._pyl3s:
		if not _vus.has(k):
			_vus[k] = d
			print("  prise %s à d = %.1f m (%.1f s)" % [k, d, _t])
	var bouts: Array = [["nez", float(_lg._h_nez[0])]]
	for q in _lg.pylones:
		bouts.append([String.num(float(q["d"]), 0), float(q["d"])])
	if d < float(bouts[mini(3, bouts.size() - 1)][1]) + 5.0 and _t < 250.0:
		return
	var n: int = _vus.size()
	var attendu: int = mini(3, bouts.size() - 1) + int(float(_lg._h_nez[0]) > 0.0)
	print("nez à %.1f m, pylônes %s" % [float(_lg._h_nez[0]), str(bouts.slice(1, 4))])
	print("BANC_SON_DEPART %s %d prises sur %d %s" % [_cle, n, attendu, "OK" if n >= attendu else "ECHEC"])
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if n >= attendu else 1)
