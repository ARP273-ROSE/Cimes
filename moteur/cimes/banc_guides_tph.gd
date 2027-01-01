## Téléphériques : une cabine qui balance fort entre en gare ; écart de la caisse au-delà du jeu laissé par les guides. Sans écran :
## godot --headless --script res://cimes/banc_guides_tph.gd -- --station=… [--ligne=a,b] (toutes sans --ligne)
extends SceneTree
var _main: Node
var _f: int = 0
var _part: Vector2i = Vector2i(0, 1)        # --part=i/n : une remontée sur n
var _noms: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			_part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)) - 1, int(a.get_slice("/", 1)))
		if a.begins_with("--ligne="):
			_noms = Array(a.trim_prefix("--ligne=").split(","))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


var _l: Array = []
var _t: float = 0.0
func _tick() -> void:
	_f += 1
	if _main.relief == null or not _main.relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _l.is_empty():
		for e in _main.remontees.lignes:
			if e[0] is Telepherique and not (e[0] is Funival) and (_noms.is_empty() or String(e[0].name) in _noms):
				_l.append(e[0])
		_l = _l.filter(func(x: Node) -> bool: return _l.find(x) % _part.y == _part.x)
		if _l.is_empty():
			print("GT aucune ligne")
			quit()
			return
		_main.aller_a_remontee(_l[0])
		return
	var lg: Telepherique = _l[0]
	if not lg.pret or lg._vehicules.is_empty():
		return
	var v: VehiculeRemontee = lg._vehicules[0][0]
	var dt: float = 1.0 / 60.0
	for aval in [true, false]:
		for signe in [1.0, -1.0]:
			v.pendule_repos()
			v.psi = 0.30 * signe
			v.phi = 0.25
			v.limite_psi = INF
			v.limite_phi = 0.6
			var q: float = lg._x_quai(aval)
			var d: float = 9.0
			var pire: float = 0.0
			var saut: float = 0.0
			while d > -2.0:
				var ab: float = d if aval else lg.longueur_h() - d
				var p0: float = v.psi
				GuidesGare.retenir(lg, v, ab, dt)
				v.balancer(dt, d < 0.0)
				saut = maxf(saut, absf(v.psi - p0) / dt)
				var c: Array = GuidesGare.cotes(lg, aval)
				var u: float = d - v.demi_debout().y - 0.25 - float(c[0])
				if u < 0.0:
					pire = maxf(pire, absf(sin(v.psi)) * (v.h_susp_tph() + 2.78) - (lg.demi_baie() - lg._demi_largeur_caisse()) - 0.03)
				d -= (0.4 + 0.12 * maxf(d, 0.0)) * dt
				if d < 0.05 and absf((d if aval else lg.longueur_h() - d) - q) < 0.1:
					break
			print("GT %s %s %s : dépasse la baie de %.0f mm au pire, à quai travers %.1f° long %.1f°, rotation au plus %.2f rad/s" % [
				"OK" if pire < 0.02 and saut < 1.2 else "ECHEC", lg.name, "aval" if aval else "amont", pire * 1000.0, rad_to_deg(v.psi), rad_to_deg(v.phi), saut])
	_l.pop_front()
	if _l.is_empty():
		quit()
	else:
		_main.aller_a_remontee(_l[0])
