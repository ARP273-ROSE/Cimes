## Banc du câble de retour des téléskis débrayables (01/01/2027 : droit comme une règle au Redon) : sur chaque TKD de la
## station (ou ceux de --lignes, construits un par un), la portée de la poulie de renvoi au premier pylône du retour — flèche
## au milieu, garde au sol, raccord aux deux bouts.
##   godot --headless --path moteur -s cimes/banc_retour_tkd.gd -- --mode=normal --station=X.cimes [--lignes=a,b]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _ok: bool = true
var _n: int = 0
var _a_faire: Array = []
var _lance: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		_f = 30
		return
	if _f < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if e[0].famille == "perche_debrayable" and (_seules.is_empty() or String(e[0].name) in _seules):
				_a_faire.append(e[0])
		if not _a_faire.is_empty():
			_main.aller_a_remontee(_a_faire[0])
		return
	if _a_faire.is_empty():
		print("BANC_RETOUR_TKD %s (%d téléskis)" % ["OK" if _ok and _n > 0 else "ECHEC", _n])
		_f = -1000000
		FinBanc.quitter(self, _main, 0 if _ok and _n > 0 else 1)
		return
	var lg: LigneRemontee = _a_faire[0]
	if not lg.pret or not is_instance_valid(lg):
		return
	_a_faire.pop_front()
	if not _a_faire.is_empty():
		_main.aller_a_remontee(_a_faire[0])
	var i1: int = lg.premier_retour()
	if i1 < 0:
		return
	_n += 1
	var d1: float = lg.d_appui(i1, false)
	var ya: float = lg.y_cable(0.01, false)
	var yb: float = lg.y_cable(d1 - 0.01, false)
	var saut: float = absf(lg.y_cable(d1 + 0.01, false) - yb)
	var fl: float = (ya + yb) * 0.5 - lg.y_cable(d1 * 0.5, false)
	var garde: float = INF
	for j in range(1, 20):
		garde = minf(garde, lg.y_cable(d1 * j / 20.0, false) - lg.terrain(d1 * j / 20.0))
	var bon: bool = saut < 0.05 and fl >= 0.0 and garde > 2.0 and (d1 < 60.0 or fl > d1 * 0.002)
	_ok = _ok and bon
	print("%s %s : portée %.0f m, flèche %.2f m, garde au sol %.1f m, raccord %.3f m" % ["[OK]  " if bon else "[ECHEC]", lg.name, d1, fl, garde, saut])
