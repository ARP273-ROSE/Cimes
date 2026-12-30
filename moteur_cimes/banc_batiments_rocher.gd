## Liste les bâtiments de la carte posés sur le rocher ou le terrain d'un édifice : ceux que le décor retire (déjà bâtis par
## nos édifices) et ceux qu'il garde, posés sur le rocher.
##   godot --headless --path moteur -s cimes/banc_batiments_rocher.gd -- --mode=normal --station=X.cimes
extends SceneTree

var _main: Node = null
var _t0: int = Time.get_ticks_msec()
var _fini: bool = false


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	if _fini:
		return
	var d: Variant = _main.get("decor")
	if d != null and d.pret:
		_fini = true
		for e in d.sur_edifices:
			print("BATIMENT x %.1f z %.1f, %.0f m2, haut %.1f m, relief %.1f, sol posé %.1f, déjà bâti %.0f %% : %s" % [
				e[0].x, e[0].y, e[1], e[2], e[3], e[4], 100.0 * e[5], "RETIRÉ" if e[6] else "gardé"])
		print("BANC_BATIMENTS_ROCHER OK : %d sur un édifice, %d retirés" % [d.sur_edifices.size(), d.sur_edifices.filter(func(e: Array) -> bool: return e[6]).size()])
		FinBanc.quitter(self, _main, 0)
	elif Time.get_ticks_msec() - _t0 > 280000:
		_fini = true
		print("BANC_BATIMENTS_ROCHER ECHEC : décor non posé (edifices %s)" % (d != null))
		FinBanc.quitter(self, _main, 1)
