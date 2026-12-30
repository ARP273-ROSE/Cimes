## Passage des cabines devant les pylônes anciens et l'ouvrage de compression d'une ligne pulsée (Charlannes) : les pièces
## dessinées d'une cabine du train sont promenées tous les 20 cm le long de la ligne, sur les deux brins ; pour chaque
## point d'un ouvrage à sa hauteur, l'écart en travers doit rester positif. Sous le chariot, la cabine peut en plus
## pencher de --angle degrés (4 par défaut). Les galets et ce qui les touche (pince, chariot) sont comptés à part.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_passage_ouvrages.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
extends SceneTree

const Gabarit := preload("res://cimes/gabarit_pylones.gd")
const PAS: float = 0.06
const TR: float = 0.05
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ligne: String = "tph6_charlannes"
var _angle: float = 4.0
var _lg: Node = null
var _debut: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_ligne = a.trim_prefix("--ligne=")
		elif a.begins_with("--angle="):
			_angle = a.trim_prefix("--angle=").to_float()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		for e in _main.remontees.lignes:
			if String(e[0].name) == _ligne:
				_lg = e[0]
		if _lg == null:
			_finir(false, "ligne « %s » absente" % _ligne)
			return
		_debut = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 400000:
			_finir(false, "ligne pas prête après 400 s")
		return
	process_frame.disconnect(_tick)
	_finir(_mesurer(), "")


func _finir(ok: bool, texte: String) -> void:
	if texte != "":
		print("[ECHEC] " + texte)
	print("BANC_PASSAGE_OUVRAGES " + ("OK" if ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _mesurer() -> bool:
	var ok: bool = true
	var v: Node3D = _lg.get("_vehicules")[0][0]
	# tranche de hauteur → [x min, x max, |z| max] de la cabine
	var tr: Dictionary = {}
	for p in Gabarit.points(v, Transform3D.IDENTITY, PAS):
		var h: int = floori(p.y / TR)
		var e: Array = tr.get(h, [INF, -INF, 0.0])
		tr[h] = [minf(e[0], p.x), maxf(e[1], p.x), maxf(e[2], absf(p.z))]
	print("cabine : de %.2f à %.2f m sous le câble ; pylônes de la ligne : %s" % [-float(tr.keys().max()) * TR, -float(tr.keys().min()) * TR,
		str((_lg.get("pylones") as Array).map(func(p): return snappedf(float(p["d"]), 0.1)))])
	var ouvrages: Array = _lg.get("_pyl_treillis")
	if ouvrages.is_empty():
		print("[ECHEC] aucun ouvrage ancien sur la ligne")
		return false
	for py in ouvrages:
		var pts: PackedVector3Array = Gabarit.points(py, (py as Node3D).transform, PAS)
		for montee in [true, false]:
			var xt: float = _lg.call("_x_brin", montee)
			var s: float = 1.0 if montee else -1.0
			var cases: Dictionary = {}
			for p in pts:
				if absf(p.x - xt) < 2.2:
					cases[Vector3i(roundi(p.x / 0.02), roundi(p.y / 0.03), roundi(p.z / 0.06))] = p
			var bas: float = INF
			var haut: float = INF
			var ou_b: String = "rien"
			var ou_h: String = "rien"
			for p in cases.values():
				var d: float = -p.z
				# (la cabine reste d'aplomb : devant un point donné, son câble est celui de sa propre abscisse)
				var dc: float = d - 1.6
				while dc <= d + 1.6:
					if dc > 0.0:
						var y: float = p.y - float(_lg.call("y_cable", dc, montee))
						var e: Array = tr.get(floori(y / TR), [])
						if not e.is_empty() and absf(d - dc) <= float(e[2]) + 0.05:
							var x: float = (p.x - xt) * s
							var j: float = maxf(x - float(e[1]), float(e[0]) - x)
							if y < -0.45:
								j -= absf(y) * tan(deg_to_rad(_angle))
								if j < bas:
									bas = j
									ou_b = "d %.1f, x %+.2f, %.2f m sous le câble" % [d, x, -y]
							elif j < haut:
								haut = j
								ou_h = "d %.1f, x %+.2f, %+.2f m du câble" % [d, x, y]
					dc += 0.2
			var bon: bool = bas > 0.0
			ok = ok and bon
			print("%s %s, brin %s : caisse et suspente à %.2f m au plus près, penchées de %.0f° (%s) ; pince et galets : %.2f m (%s)" % ["[OK]  " if bon else "[ECHEC]",
				(py as Node).name, "montée" if montee else "descente", bas, _angle, ou_b, haut, ou_h])
	return ok
