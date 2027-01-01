## Lignes pulsées : galets des chariots et galets des pylônes tournent quand le câble avance, à la bonne vitesse.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_galets_chariot.gd -- --mode=normal --station=X.cimes --ligne=clé
extends SceneTree

var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _f: int = 0
var _t: float = 0.0
var _avant: Array = []
var _n: int = 0
var _perdus: Dictionary = {}               # galets supprimés par la fusion des pièces


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _noeuds() -> Array:
	var r: Array = []
	for py in _lg._pyl_treillis:
		for g in py._galets:
			if is_instance_valid(g[0]):
				r.append(["pylône %s" % py.name, g[0], g[2]])
			else:
				_perdus[py.name] = int(_perdus.get(py.name, 0)) + 1
	for e in _lg._vehicules:
		if e[0].has_meta("galets_chariot"):
			for g in e[0].get_meta("galets_chariot"):
				if is_instance_valid(g):
					r.append(["chariot", g, 0.095])
				else:
					_perdus["chariot"] = int(_perdus.get("chariot", 0)) + 1
	return r


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees.call("_ligne_nommee", _cle)
		_main.aller_a_remontee(_lg)
	_t += 1.0 / 30.0
	if not _lg.pret or _t < 12.0 or _lg.vitesse_reelle < 0.3 and _t < 200.0:
		return
	if _avant.is_empty():
		for q in _noeuds():
			_avant.append((q[1] as Node3D).transform.basis.x.normalized())
		return
	var bilan: Dictionary = {}
	var ns: Array = _noeuds()
	for i in ns.size():
		var k: String = ns[i][0]
		var a: float = _avant[i].angle_to((ns[i][1] as Node3D).transform.basis.x.normalized()) * float(ns[i][2])
		if not bilan.has(k):
			bilan[k] = [0, 0, 0.0]
		bilan[k][0] += 1
		bilan[k][1] += int(a > 1e-4)
		bilan[k][2] = maxf(bilan[k][2], a)
	var ok: bool = not bilan.is_empty() and _perdus.is_empty()
	print("galets perdus : ", _perdus)
	for k in bilan:
		ok = ok and int(bilan[k][1]) > 0
		print("%s : %d galets, %d tournent, %.3f m déroulés (câble %.3f m)" % [k, bilan[k][0], bilan[k][1], bilan[k][2], _lg.vitesse_reelle / 30.0])
	print("BANC_GALETS_CHARIOT ", "OK" if ok else "ECHEC")
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if ok else 1)
