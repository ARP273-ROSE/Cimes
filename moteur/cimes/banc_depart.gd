## Banc du départ de Cimes : lancé comme par le lanceur (--depart=domaine), le jeu s'ouvre à ski sur le domaine
## et non dans la cabine du funiculaire.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depart.gd -- --mode=normal --depart=domaine
##
## Avec --tous : après ce contrôle, TOUS les points d'arrivée de la station sont essayés l'un après l'autre comme depuis
## la carte — le départ de la station, les gares du funiculaire s'il y en a, le pied de chaque remontée
## (aller_a_remontee), les points de départ des édifices. Une fois la dépose réglée par le jeu (gare construite, contrôles
## des dix secondes passés), on mesure
##   - le skieur debout, pas dans un mur (enferme), au-dessus du relief ;
##   - la hauteur libre au-dessus de sa tête (LIBRE_MIN m sans rien toucher, ESTIMÉ : de quoi marcher sans se cogner) ;
##   - qu'il n'est pas arrivé entre deux sols : aucun sol où l'on tient debout à moins de SOL_DESSUS m au-dessus de sa tête
##     (ESTIMÉ ; un quai ou un plancher juste au-dessus de lui : c'est là qu'il devait arriver) ;
##   - qu'il peut marcher : entrée poussée, dans huit directions tour à tour, il s'éloigne de MARCHE_MIN m (ESTIMÉ) en
##     T_MARCHE s dans l'une d'elles au moins (remis au point d'arrivée entre deux).
## --lignes=clé,clé : ces remontées seulement. --tranche=k/n : la k-ième des n parts de la liste (pour partager une station entre plusieurs bancs).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depart.gd -- --mode=normal --depart=domaine --station=X.cimes --tous
extends SceneTree
const LIBRE_MIN: float = 0.3
const SOL_DESSUS: float = 6.0
const MARCHE_MIN: float = 6.0
const T_MARCHE: float = 4.0
var _tous: bool = "--tous" in OS.get_cmdline_user_args()
var _points: Array = []                 # [nom, Callable de dépose, ligne ou null]
var _k: int = -1
var _etape: int = 0
var _t: float = 0.0
var _p0: Vector3 = Vector3.ZERO
var _dir: int = 0
var _mieux: float = 0.0
var _echecs: int = 0
var _faits: int = 0
var _detail: String = ""
var _base_ok: bool = true
var _main: Node
var _f: int = 0
var _t0: int = Time.get_ticks_msec()
func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
var _entre: int = 0


func _tick() -> void:
	_f += 1
	if _entre > 0:
		# trente secondes de jeu après l'entrée : le skieur tient debout sur la neige, et la boucle de jeu tourne sans
		# le funiculaire quand la station n'en a pas (les erreurs de script, s'il y en a, sont dans la sortie)
		if _f - _entre >= 1800:
			var sk: Node3D = _main.skieur
			var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
			var pose: bool = absf(sk.global_position.y - sol) < 1.5
			print("DEPART_DOMAINE %s image %d, skieur à %s, %.2f m du sol, funiculaire %s" % ["OK" if pose else "ECHEC", _f,
					sk.global_position, sk.global_position.y - sol, "construit" if _main.tunnel != null else "absent"])
			if _tous:
				_base_ok = pose
				_entre = -1
				_lister()
				return
			quit(0 if pose else 1)
	elif _entre < 0:
		_essayer()
	elif _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
		_entre = _f
	elif Time.get_ticks_msec() - _t0 > 120000:      # (en temps réel : sans rien à dessiner, 6 000 images passent en quelques secondes)
		print("DEPART_DOMAINE ECHEC")
		quit(1)


func _lister() -> void:
	_points.append(["départ de la station", Callable(), null])
	if _main.station_halls != null and _main.station_halls.gare_aval != null:
		_points.append(["funiculaire, gare aval", _main.aller_a_gare_funiculaire.bind(false), null])
		_points.append(["funiculaire, gare amont", _main.aller_a_gare_funiculaire.bind(true), null])
	var vues: Dictionary = {}
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		while lg.lien(true) != null and lg.lien(true) != lg:
			lg = lg.lien(true)
		if not vues.has(lg):
			vues[lg] = true
			_points.append([String(lg.name), _main.aller_a_remontee.bind(lg), lg])
	if _main.has_method("departs_edifices"):
		for d in _main.departs_edifices():
			_points.append(["édifice : " + String(d[2]), _main.aller_a_point.bind(d[0], d[1], d[2]), null])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			var noms: PackedStringArray = a.trim_prefix("--lignes=").split(",", false)
			_points = _points.filter(func(q: Array) -> bool: return String(q[0]) in noms)
		if a.begins_with("--tranche="):
			var kn: PackedStringArray = a.trim_prefix("--tranche=").split("/")
			var part: Array = []
			for i in range(_points.size()):
				if i % int(kn[1]) == int(kn[0]) - 1:
					part.append(_points[i])
			_points = part
	print("DEPARTS %d points d'arrivée à essayer" % _points.size())


func _essayer() -> void:
	if not _main.remontees.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	_t += 1.0 / 60.0
	match _etape:
		0:
			_k += 1
			if _k >= _points.size():
				var bon: bool = _base_ok and _echecs == 0 and _faits > 0
				print("DEPARTS %s : %d points essayés, %d en échec" % ["OK" if bon else "ECHEC", _faits, _echecs])
				_etape = 9
				FinBanc.quitter(self, _main, 0 if bon else 1)
				return
			sk.entree = Vector2.ZERO
			if (_points[_k][1] as Callable).is_valid():
				(_points[_k][1] as Callable).call()
			_t = 0.0
			_etape = 1
		1:
			# dépose réglée : gare prête, contrôles des dix secondes passés (120 s de jeu au plus)
			var lg: LigneRemontee = _points[_k][2]
			var regle: bool = _main._depose_remontee == null and _main._t_depose <= 0.0 and (lg == null or lg.pret)
			if (regle and _t > 1.0) or _t > 120.0:
				_p0 = sk.global_position
				var sol: float = _main.relief.hauteur_sol(_p0.x, _p0.z)
				var xf: Transform3D = sk.global_transform.translated(Vector3.UP * 0.08)
				var libre: bool = not sk.test_move(xf, Vector3.UP * LIBRE_MIN)
				var rq := PhysicsRayQueryParameters3D.create(_p0 + Vector3(0, 0.3, 0), _p0 + Vector3(0, 40.0, 0), sk.collision_mask, [sk.get_rid()])
				rq.hit_back_faces = true
				var toit: Dictionary = sk.get_world_3d().direct_space_state.intersect_ray(rq)
				_detail = "%.1f m du relief, au sol %s, %s, plafond %s" % [_p0.y - sol, sk.is_on_floor(), "enfermé" if sk.enferme() else "pas enfermé",
					("à %.2f m des pieds (%s)" % [(toit["position"] as Vector3).y - _p0.y, String((toit["collider"] as Node).name)]) if not toit.is_empty() else "aucun"]
				_detail += ", tête %s" % ("libre" if libre else "COINCÉE")
				var dessus: PackedFloat32Array = sk.sols_debout(_p0.x, _p0.z, _p0.y + SkieurJoueur.TAILLE + SOL_DESSUS, _p0.y + SkieurJoueur.TAILLE, LIBRE_MIN)
				if not dessus.is_empty():
					_detail += ", SOUS UN SOL praticable à %.2f m des pieds" % (dessus[dessus.size() - 1] - _p0.y)
				libre = libre and dessus.is_empty()
				_detail = ("regle" if regle else "NON RÉGLÉE en 120 s") + " ; " + _detail
				_points[_k].append(regle and libre and not sk.enferme() and _p0.y > sol - 0.3)
				_dir = 0
				_mieux = 0.0
				_t = 0.0
				_etape = 2
		2:
			var d: float = Vector2(sk.global_position.x - _p0.x, sk.global_position.z - _p0.z).length()
			_mieux = maxf(_mieux, d)
			sk.cam_yaw = _dir * TAU / 8.0
			sk.entree = Vector2(0, 1)
			if d >= MARCHE_MIN or _t > T_MARCHE:
				sk.entree = Vector2.ZERO
				if d < MARCHE_MIN and _dir < 7:
					_dir += 1
					_t = 0.0
					sk.global_position = _p0
					sk.velocity = Vector3.ZERO
					return
				var bon: bool = bool(_points[_k][3]) and d >= MARCHE_MIN
				_faits += 1
				_echecs += int(not bon)
				print("%s DEPART %s : %s ; marche %.1f m (direction %d sur 8) ; arrivée %s" % ["[OK]  " if bon else "[ECHEC]", _points[_k][0], _detail, _mieux,
					_dir + 1, str(_p0.snappedf(0.1))])
				_etape = 0
