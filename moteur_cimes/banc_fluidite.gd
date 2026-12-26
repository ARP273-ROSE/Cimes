## Fluidité du script principal à l'arrivée à ski : durée de 600 images (10 s de jeu) après 30 s laissées à la construction
## des remontées proches. Sans écran, donc sans rendu : mesure le fil principal (scripts, physique), pas la carte graphique.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_fluidite.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 [--station=X.cimes]
## Sortie : « IMAGES moy … médiane … p99 … max … ms », les images de plus de 8 ms (rang:durée), puis « SYSTEMES » :
## le temps moyen par image de chaque système chronométré (Prof), les plus lourds d'abord ; « CHARGEMENT » et « SCENE » :
## temps d'entrée, nombre de nœuds, pire image de la construction, triangles et appels de dessin (avec écran seulement).
extends SceneTree
var _main: Node
var _f: int = 0
var _e: int = 0
var _t: int = 0
var _d: PackedFloat32Array = PackedFloat32Array()
var _t0: int = 0
var _pire: float = 0.0     # pire image des 30 s de construction (ms)
var _n0: int = 0
func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
func _tick() -> void:
	_f += 1
	var t: int = Time.get_ticks_usec()
	if _e == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
			_e = _f
			_n0 = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			print("CHARGEMENT %d ms jusqu'au skieur actif (image %d), %d nœuds" % [Time.get_ticks_msec() - _t0, _f, _n0])
		_t = t
		return
	if _f > _e + 1800:      # (30 s de jeu laissées à la construction des remontées proches)
		if not Prof.actif:
			Prof.t.clear()
			Prof.actif = true
		_d.append((t - _t) / 1000.0)
	elif _f > _e + 1:
		_pire = maxf(_pire, (t - _t) / 1000.0)
	_t = t
	if _d.size() >= 600:
		var s: Array = Array(_d)
		var gros: Array = []
		for i in range(s.size()):
			if s[i] > 8.0:
				gros.append("%d:%.0f" % [i, s[i]])
		s.sort()
		print("IMAGES moy %.2f médiane %.2f p99 %.1f max %.1f ms ; > 8 ms : %s" % [
			s.reduce(func(a, b): return a + b) / s.size(), s[300], s[594], s[599], " ".join(gros)])
		# (part de chaque système dans l'image moyenne, les plus lourds d'abord)
		var noms: Array = Prof.t.keys()
		noms.sort_custom(func(a, b) -> bool: return int(Prof.t[a]) > int(Prof.t[b]))
		var parts: PackedStringArray = PackedStringArray()
		for nom in noms.slice(0, 12):
			parts.append("%s %.2f" % [nom, int(Prof.t[nom]) / 1000.0 / _d.size()])
		print("SYSTEMES (ms par image) ", " · ".join(parts))
		# (taille de la scène ; triangles et appels de dessin : 0 sans écran)
		print("SCENE %d nœuds (%d à l'entrée), %d objets, pire image de la construction %.0f ms, %d ms depuis le lancement ; rendu : %d triangles, %d appels de dessin, %d objets dessinés" % [
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _n0, int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			_pire, Time.get_ticks_msec() - _t0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
		Prof.actif = false
		quit()
