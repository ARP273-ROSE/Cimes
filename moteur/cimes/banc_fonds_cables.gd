## Câbles des téléphériques dans leurs gares : trace, de chaque porteur et de chaque tracteur derrière la cabine à quai, le
## recul, la hauteur sur le quai et le coude en chaque point du tracé ; donne aussi la droite sur laquelle le câble arrive
## (pour caler une poulie ou une selle à sa tangente). Un coude de plus de --coude degrés (8 par défaut) est signalé.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_fonds_cables.gd -- --mode=normal --station=X.cimes [--ligne=CLÉ]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _ligne: String = ""
var _coude: float = 8.0
var _file: Array = []
var _lg: Node = null
var _t0: int = 0
var _signales: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_ligne = a.trim_prefix("--ligne=")
		elif a.begins_with("--coude="):
			_coude = a.trim_prefix("--coude=").to_float()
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
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
		for e in _main.remontees.lignes:
			var l: Node = e[0]
			if l.vaetvient() and (_ligne == "" or String(l.name) == _ligne):
				_file.append(l)
	if _lg == null:
		if _file.is_empty():
			print("BANC_FONDS_CABLES FINI : %d coudes signalés" % _signales)
			quit(0)
			return
		_lg = _file.pop_front()
		_main.aller_a_remontee(_lg)
		_t0 = Time.get_ticks_msec()
	if not _lg.pret:
		if Time.get_ticks_msec() - _t0 > 120000:
			print("%s : pas prête" % _lg.name)
			_lg = null
		return
	_mesurer()
	_lg = null


func _mesurer() -> void:
	var l: float = _lg.longueur_h()
	for aval in [true, false]:
		var y0: float = _lg.terrain(0.0 if aval else l)
		for montee in [true, false]:
			var h := func(r: float) -> float: return float(_lg._y_porteur_gare(-r if aval else l + r, montee)) - y0
			print("%s %s %s : porteur à 0/2/4/6/8/10/12 m de recul : %s" % [_lg.name, "aval" if aval else "amont", "montée" if montee else "descente",
				" ".join([0, 2, 4, 6, 8, 10, 12].map(func(r): return "%.2f" % h.call(float(r))))])
			for cable in ["porteur", "tracteur"]:
				var dy: float = 0.0 if cable == "porteur" else float(_lg.Y_TRACTEUR_TPH)
				var pts: PackedVector3Array = _lg._points_fond(cable, aval, montee, dy)
				if pts.size() < 2:
					continue
				var r0: float = absf(-pts[0].z - (0.0 if aval else l))
				var prec: Vector2 = Vector2(0.5, h.call(r0) - h.call(r0 - 0.5)).normalized()
				for k in range(pts.size() - 1):
					var d: Vector2 = Vector2((pts[k + 1].z - pts[k].z) * (1.0 if aval else -1.0) * (1.0 if aval else 1.0), pts[k + 1].y - pts[k].y)
					var a: float = rad_to_deg(prec.angle_to(d.normalized()))
					if absf(a) > _coude:
						_signales += 1
						print("   %s, point %d : recul %.2f, hauteur %.2f, coude de %+.1f°" % [cable, k, absf(-pts[k].z - (0.0 if aval else l)), pts[k].y - y0, a])
					prec = d.normalized()
