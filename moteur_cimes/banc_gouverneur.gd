## Le régulateur de fluidité (PerfManager) accuse-t-il le bon coupable ? Le jeu s'ouvre à ski, on laisse les remontées se
## construire, puis on charge exprès le processeur (attente active de N ms dans un script, à chaque image) et l'on note
## les crans de qualité et les coupables annoncés. Un processeur trop lent ne doit pas faire baisser la qualité d'image.
##   godot [--headless] --path moteur -s cimes/banc_gouverneur.gd -- --mode=normal --depart=domaine --station=X.cimes \
##       [--charge=30] [--duree=30] [--simuler-vram=6] [--attente=40]
## Sortie : « CAS … » (le calcul du coupable, chiffres donnés), « GOUV t cran bilan » toutes les 2 s,
## puis « BANC_GOUVERNEUR OK|ECHEC ». --charge=0 : sans charge ajoutée, seulement le suivi (pas de verdict sur les crans).
extends SceneTree
var _main: Node
var _t0: int = 0
var _charge: float = 30.0
var _duree: float = 30.0
var _attente: float = 40.0
var _note: float = 0.0
var _depart: int = -1
var _pire: int = 0
var _ok: bool = true
var _fini: bool = false


class Charge extends Node:
	var ms: float = 0.0
	func _process(_d: float) -> void:
		var t: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - t < ms * 1000.0:
			pass


var _poids: Charge = Charge.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--charge="):
			_charge = float(a.trim_prefix("--charge="))
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
		elif a.begins_with("--attente="):
			_attente = float(a.trim_prefix("--attente="))
	var pm: GDScript = load("res://scripts/perf_manager.gd")
	if pm.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "coupable"):
		# [scripts et arbre, préparation du dessin, carte, budget, dessiné, attendu]
		for c in [[45.0, 0.0, 0.0, 16.7, false, "principal"], [3.0, 0.0, 0.0, 16.7, false, "attente"],
				[45.0, 2.0, 0.0, 16.7, true, "principal"], [5.0, 2.0, 0.0, 16.7, true, "gpu"],
				[9.0, 1.1, 10.8, 33.3, true, "attente"], [6.0, 1.1, 11.0, 16.7, true, "attente"],
				[5.0, 1.0, 22.0, 16.7, true, "gpu"], [18.0, 2.0, 12.0, 16.7, true, "principal"],
				[6.0, 14.0, 9.0, 16.7, true, "rendu"], [20.0, 2.0, 30.0, 16.7, true, "gpu"]]:
			var dit: String = pm.call("coupable", c[0], c[1], c[2], c[3], c[4])
			var bon: bool = dit == c[5]
			_ok = _ok and bon
			print("CAS %s scripts %.0f, dessin %.0f, carte %.0f sur %.1f ms%s : %s" % ["[OK]" if bon else "[ECHEC]", c[0], c[1], c[2], c[3],
				"" if c[4] else ", sans écran", dit])
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	get_root().add_child(_poids)
	process_frame.connect(_tick)


func _tick() -> void:
	if _fini:
		return
	var pm: Node = _main.get("perf_manager")
	if _t0 == 0:
		if pm != null:
			pm.set("banc", true)       # (fenêtre sans le focus : pas de bridage)
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_t0 = Time.get_ticks_msec()
		return
	var t: float = (Time.get_ticks_msec() - _t0) / 1000.0
	if t >= _attente and _depart < 0:
		_depart = int(pm.get("cran"))
		_pire = _depart
		_poids.ms = _charge
		print("GOUV charge de %.0f ms par image à t=%.0f, cran %d" % [_charge, t, _depart])
	if t >= _note:
		_note = t + 2.0
		print("GOUV t=%.0f cran %d détail %d ; %s" % [t, pm.get("cran"), _main.remontees.niveau_detail if _main.remontees != null else -1, pm.get("dernier_bilan")])
	if _depart >= 0:
		_pire = maxi(_pire, int(pm.get("cran")))
	if t >= _attente + _duree:
		_fini = true
		if _charge > 0.0 and _pire > _depart:
			_ok = false
			print("[ECHEC] qualité d'image baissée du cran %d au cran %d alors que le processeur limite" % [_depart, _pire])
		print("BANC_GOUVERNEUR " + ("OK" if _ok else "ECHEC"))
		_poids.ms = 0.0
		FinBanc.quitter(self, _main, 0 if _ok else 1)
