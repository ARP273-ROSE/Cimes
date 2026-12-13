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
## Les arrêts de train (main.departs_trains) en sont : on doit arriver SUR LE QUAI (à moins de QUAI_ECART m à plat et
## QUAI_NIVEAU m en hauteur du point visé, ESTIMÉ). --trains : eux seulement. --gagner : de chaque arrêt de train à
## moins de GARE_PRES m d'une gare de remontée, le piéton descend par le bout du quai, rejoint l'axe arrêt → gare au bord
## de la terrasse de l'arrêt, marche en ligne droite jusque devant le bâtiment de cette gare, puis revient au quai par
## le même chemin (« ACCES » : arrivé à moins de 3 m, en moins de T_ACCES s de jeu ; un obstacle sur la ligne droite, qu'un
## joueur contournerait, sort en échec — ce n'est pas une preuve qu'on ne passe pas).
## --lignes=clé,clé : ces remontées seulement. --tranche=k/n : la k-ième des n parts de la liste (pour partager une station entre plusieurs bancs).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depart.gd -- --mode=normal --depart=domaine --station=X.cimes --tous
extends SceneTree
const LIBRE_MIN: float = 0.3
const SOL_DESSUS: float = 6.0
const MARCHE_MIN: float = 6.0
const T_MARCHE: float = 4.0
const QUAI_ECART: float = 1.5
const QUAI_NIVEAU: float = 0.4
const GARE_PRES: float = 200.0
const GARE_DEVANT: float = 5.0           # m devant le bâtiment de la gare (sa longueur : LigneRemontee.l_gare_pour)
const BORD_TERRASSE: float = 16.0        # m de la voie : là part la rampe du relief vers la gare (ReliefBuilder.TERRASSE_LARGE / 2)
const T_ACCES: float = 150.0
var _tous: bool = "--tous" in OS.get_cmdline_user_args() or "--trains" in OS.get_cmdline_user_args()
var _gagner: bool = "--gagner" in OS.get_cmdline_user_args()
var _attendus: Dictionary = {}          # rang du point → position visée (arrêts de train)
var _cible: Vector3 = Vector3.INF
var _bout: Vector3 = Vector3.ZERO
var _axe: Vector3 = Vector3.ZERO
var _coin: Vector3 = Vector3.ZERO
var _nom_cible: String = ""
var _acces: String = ""
var _acces_faits: int = 0
var _acces_echecs: int = 0
var _marche_max: float = 0.0
var _dernier: Vector3 = Vector3.ZERO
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
			# (les arrêts de train ne sont connus qu'une fois les voies posées)
			var tr: Node = _main.get_node_or_null("Trains")
			if _tous and tr != null and not bool(tr.get("pret")) and Time.get_ticks_msec() - _t0 < 600000:
				return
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
	if _main.has_method("departs_trains"):
		for d in _main.departs_trains():
			_points.append(["arrêt de train : " + String(d[2]), _main.aller_a_point.bind(d[0], d[1], d[2]), null, [d[0], d[3]]])
	if "--trains" in OS.get_cmdline_user_args():
		_points = _points.filter(func(q: Array) -> bool: return String(q[0]).begins_with("arrêt de train"))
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
	for i in range(_points.size()):
		if (_points[i] as Array).size() > 3:
			_attendus[i] = (_points[i] as Array).pop_back()
	print("DEPARTS %d points d'arrivée à essayer, dont %d arrêts de train" % [_points.size(), _attendus.size()])


## Devant la gare de remontée la plus proche du point `p` (à GARE_DEVANT m d'elle, côté p), à moins de GARE_PRES ;
## Vector3.INF s'il n'y en a pas. Nom dans _nom_cible.
func _gare_voisine(p: Vector3) -> Vector3:
	var mieux: Vector3 = Vector3.INF
	var d_min: float = GARE_PRES
	for D in RemonteesDonnees.LIGNES:
		for bout in ["aval", "amont"]:
			var g: Vector2 = RemonteesDomaine.monde(float(D[bout][0]), float(D[bout][1]))
			var d: float = g.distance_to(Vector2(p.x, p.z))
			var devant: float = LigneRemontee.l_gare_pour(String(D["famille"])) + GARE_DEVANT
			if d < d_min and d > devant + 6.0:
				d_min = d
				var q: Vector2 = g + (Vector2(p.x, p.z) - g) / d * devant
				mieux = Vector3(q.x, _main.relief.hauteur_sol(q.x, q.y), q.y)
				_nom_cible = "%s (%s), à %.0f m" % [String(D["cle"]), bout, d]
	return mieux


## Marche vers `but` en cours : relève la plus grande marche franchie tous les 2 m ; vrai quand elle est finie.
func _marcher(sk: SkieurJoueur, but: Vector3, pres: float = 0.0) -> bool:
	var p: Vector3 = sk.global_position
	if Vector2(p.x - _dernier.x, p.z - _dernier.z).length() >= 2.0:
		_marche_max = maxf(_marche_max, absf(p.y - _dernier.y))
		_dernier = p
		if "--trace" in OS.get_cmdline_user_args():
			# (le long du quai, en travers — côté opposé à la voie positif —, hauteur au-dessus du quai, support)
			var u: Vector3 = ((_attendus[_k][1][1] as Vector3) - (_attendus[_k][1][0] as Vector3)).normalized()
			var w: Vector3 = p - _p0
			_acces += "[%.0f %.0f %+.1f%s] " % [w.dot(u), w.dot(Vector3(-u.z, 0.0, u.x)), w.y, "" if sk.support == null else " PORTÉ"]
	# (arrivé à 2 m du but : on s'arrête là — devant une gare, un pas de plus et une cabine l'embarque)
	if not sk.chemin.is_empty() and _t < T_ACCES and Vector2(p.x - but.x, p.z - but.z).length() > pres:
		return false
	sk.chemin = []
	_acces += "%.0f s, arrivé à %.1f m à plat et %+.1f m en hauteur, plus grande marche %.2f m sur 2 m" % [_t,
		Vector2(p.x - but.x, p.z - but.z).length(), p.y - but.y, _marche_max]
	return true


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
				if _gagner:
					print("ACCES : %d arrêts de train près d'une gare de remontée, %d en échec (ligne droite, aller et retour)" % [_acces_faits, _acces_echecs])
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
				var sur_quai: bool = true
				if _attendus.has(_k):
					var vise: Vector3 = _attendus[_k][0]
					var ecart: float = Vector2(_p0.x - vise.x, _p0.z - vise.z).length()
					sur_quai = ecart <= QUAI_ECART and absf(_p0.y - vise.y) <= QUAI_NIVEAU and sk.is_on_floor()
					_detail += ", %s (à %.2f m à plat et %+.2f m du point visé sur le quai)" % ["sur le quai" if sur_quai else "PAS SUR LE QUAI", ecart, _p0.y - vise.y]
				_points[_k].append(regle and libre and sur_quai and not sk.enferme() and _p0.y > sol - 0.3)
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
				_cible = _gare_voisine(_p0) if _gagner and _attendus.has(_k) else Vector3.INF
				if _cible != Vector3.INF:
					sk.global_position = _p0
					sk.velocity = Vector3.ZERO
					# (par le bout du quai le plus proche de la gare visée : en ligne droite depuis le milieu du quai, on bute sur
					# le bâtiment de la gare du train ou sur le bord du quai)
					var bouts: Array = _attendus[_k][1]
					_bout = bouts[0] if (bouts[0] as Vector3).distance_to(_cible) < (bouts[1] as Vector3).distance_to(_cible) else bouts[1]
					# (puis par l'axe de la rampe que le relief trace de l'arrêt à la gare)
					var axe0: Vector3 = bouts[2]
					var vers: Vector3 = Vector3(_cible.x - axe0.x, 0.0, _cible.z - axe0.z)
					_axe = axe0 + vers.normalized() * minf(BORD_TERRASSE, vers.length() * 0.5)
					# (entre les deux : le tour du bâtiment de la gare du train, derrière le quai — ou, la gare visée de l'autre
					# côté de la voie, la traversée des voies au bout du quai)
					var u: Vector3 = ((bouts[1] as Vector3) - (bouts[0] as Vector3)).normalized()
					var n: Vector3 = Vector3(_p0.x - axe0.x, 0.0, _p0.z - axe0.z).normalized()
					var le_long: float = (_bout - axe0).dot(u)
					if vers.dot(n) > 0.0:
						_coin = axe0 + u * signf(le_long) * minf(absf(le_long), 17.0) + n * 17.0
					else:
						_coin = axe0 + u * le_long - n * 10.0
					_coin.y = _bout.y
					sk.chemin = [_bout, _coin, _axe, _cible]
					_dernier = _p0
					_marche_max = 0.0
					_acces = "aller "
					_t = 0.0
					_etape = 3
		3:
			if _marcher(sk, _cible, 2.0):
				var p3: Vector3 = sk.global_position
				_points[_k][3] = Vector2(p3.x - _cible.x, p3.z - _cible.z).length() < 3.0
				sk.chemin = [_axe, _coin, _bout, _p0]
				_dernier = p3
				_marche_max = 0.0
				_acces += " ; retour "
				_t = 0.0
				_etape = 4
		4:
			if _marcher(sk, _p0):
				var p4: Vector3 = sk.global_position
				var bon4: bool = bool(_points[_k][3]) and Vector2(p4.x - _p0.x, p4.z - _p0.z).length() < 3.0 and absf(p4.y - _p0.y) < 0.5
				_acces_faits += 1
				_acces_echecs += int(not bon4)
				print("%s ACCES %s ↔ %s : %s" % ["[OK]  " if bon4 else "[ECHEC]", _points[_k][0], _nom_cible, _acces])
				_etape = 0
