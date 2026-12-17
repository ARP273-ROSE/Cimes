## Banc d'une traversée par plusieurs remontées d'une station quelconque, comme un joueur : le skieur, à pied, est déposé
## au pied de la première ligne (comme un clic sur la carte), marche jusqu'à son quai, monte dans la cabine arrêtée, fait
## le trajet, sort, marche jusqu'au quai de la ligne suivante, et ainsi de suite jusqu'au quai d'arrivée de la dernière.
##   --etapes=CLÉ:m,CLÉ:d,…   lignes dans l'ordre ; m : de la gare aval à la gare amont, d : de l'amont à l'aval
##   --via=K:x;z;x;z,K:…      points de passage (monde, m) de la marche qui précède l'étape K (0 = la première) : le
##                            chemin que le joueur connaît (galerie, escalier) ; sans eux, tout droit vers le quai
##   --via-fin=x;z;x;z        points de passage après la dernière arrivée (sortie de la dernière gare)
##   --pose=x;y;z             départ à pied de ce point du monde (un quai d'arrivée, par exemple) au lieu du pied de la
##                            première ligne : pour rejouer une seule correspondance
##   --sans-trajet            s'arrête dès le premier embarquement (correspondance seule)
## Une ligne de résultat par geste : marche (durée, longueur, ou l'endroit où il est arrêté, ce qu'il heurte et ce qu'il
## reste à faire), embarquement (attente), trajet (durée, gare d'arrivée). Après une marche manquée, le skieur est reposé
## sur le quai visé pour que la suite soit essayée quand même (tous les blocages en un seul passage) ; de même, s'il
## n'a pas pu monter en T_ATTENTE s, il est posé dans une cabine à quai.
## Téléphérique va-et-vient : il attend au milieu du quai, entre par la porte quand elles sont ouvertes, et le jeu
## l'assoit. Autres lignes à cabines (marche pulsée comprise) : il attend à côté du point d'arrêt et entre dans la cabine
## arrêtée la plus proche. Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_traversee.gd -- --mode=normal --station=X.cimes --etapes=…
extends SceneTree

const T_ATTENTE: float = 900.0           # s de jeu à attendre de monter dans une cabine à quai, puis on y est posé
const T_TRAJET: float = 3600.0
const R_ARRIVE: float = 1.5              # m du point visé, à plat
const H_ARRIVE: float = 1.2              # m d'écart de niveau toléré à l'arrivée d'une marche

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _etapes: Array = []                  # [clé, monte]
var _vias: Dictionary = {}               # rang → [Vector2]
var _lignes: Array = []
var _k: int = -1
var _lg: LigneRemontee = null
var _monte: bool = true
var _etape: String = "init"
var _t: float = 0.0
var _debut: int = 0
var _but: Vector3 = Vector3.ZERO
var _p0: Vector3 = Vector3.ZERO
var _marche: float = 0.0
var _dernier: Vector3 = Vector3.ZERO
var _heurts: Dictionary = {}
var _p_fige: Vector3 = Vector3.ZERO
var _t_fige: float = 0.0
var _cab: int = -1
var _sortie: Array = []
var _bilan: PackedStringArray = PackedStringArray()
var _echecs: int = 0
var _haut: float = -INF
var _bas: float = INF
var _pose: Vector3 = Vector3.INF
var _pts: Array = []                     # points de passage restants de la marche en cours (monde)
var _sans_trajet: bool = false
var _force: bool = false
var _att: Vector3 = Vector3.INF


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--etapes="):
			for e in a.trim_prefix("--etapes=").split(",", false):
				var q: PackedStringArray = e.split(":")
				_etapes.append([q[0], q.size() < 2 or q[1] != "d"])
		elif a.begins_with("--via="):
			for e in a.trim_prefix("--via=").split(",", false):
				var q: PackedStringArray = e.split(":")
				if q.size() == 2:
					_vias[int(q[0])] = _points(q[1])
		elif a.begins_with("--pose="):
			var v: PackedStringArray = a.trim_prefix("--pose=").split(";", false)
			if v.size() == 3:
				_pose = Vector3(float(v[0]), float(v[1]), float(v[2]))
		elif a == "--sans-trajet":
			_sans_trajet = true
		elif a.begins_with("--via-fin="):
			_vias[-1] = _points(a.trim_prefix("--via-fin="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


static func _points(s: String) -> Array:
	var v: PackedStringArray = s.split(";", false)
	var pts: Array = []
	for k in range(0, v.size() - 1, 2):
		pts.append(Vector2(float(v[k]), float(v[k + 1])))
	return pts


func _note(ok: bool, texte: String) -> void:
	var l: String = "%s étape %d %s" % ["[OK]  " if ok else "[ECHEC]", _k + 1, texte]
	print(l)
	_bilan.append(l)
	_ok = _ok and ok
	_echecs += int(not ok)


func _aller(e: String) -> void:
	_etape = e
	_t = 0.0


func _aval_depart() -> bool:
	return _monte


func _tph() -> bool:
	return _lg is Telepherique and _lg.vaetvient()


## Point d'attente sur le quai de départ (aval : vrai) ou d'arrivée, monde. Va-et-vient : au fond du quai, dans l'axe,
## derrière les baies des deux cabines (on ne sait pas d'avance laquelle sera là) ; `x` : à cet écart de l'axe.
func _quai(lg: LigneRemontee, aval: bool, x: float = 0.0) -> Vector3:
	var L: float = lg.longueur_h()
	if lg is Telepherique and lg.vaetvient():
		var zf: float = Telepherique.D_QUAI + (lg as Telepherique)._demi_caisse().y + 2.4
		if String(lg.reglage("arrivee_pente", "")) in ["les_deux", "aval" if aval else "amont"]:
			zf -= Telepherique.D_QUAI           # (gare en porte-à-faux : la cabine s'arrête au nez)
		return lg.global_transform * (Vector3(x, lg.terrain(0.0) + 0.05, zf) if aval else Vector3(x, lg.terrain(L) + 0.05, -(L + zf)))
	var p: Vector3 = lg.point_embarquement(aval)
	return lg.global_transform * (p + Vector3(signf(p.x) * 1.8 if absf(p.x) > 0.05 else 1.8, 0.0, 0.0))


## Dernier point avant le quai d'un va-et-vient : au fond du quai, à l'écart de l'axe où le skieur se trouve déjà (les
## baies des cabines coupent le quai dans sa longueur). Vide pour les autres lignes, ou si l'on est loin — à plus de
## 40 m en long, ou en travers au-delà des quais extérieurs (voie / 2 + caisse + 3 m) : le point « au fond du quai, à
## son écart » tombait alors hors de la gare, derrière un mur (traversée retour du Midi, 17/12/2026 : sorti de la cabine
## du premier tronçon à 20 m de l'axe du second, envoyé contre le mur ouest de la gare du Plan de l'Aiguille).
func _approche(lg: LigneRemontee, aval: bool) -> Array:
	if not (lg is Telepherique and lg.vaetvient()):
		return []
	var loc: Vector3 = lg.global_transform.affine_inverse() * (_main.skieur as Node3D).global_position
	var q: Vector3 = lg.global_transform.affine_inverse() * _quai(lg, aval)
	var x_max: float = minf(40.0, absf(lg._x_brin(true)) + (lg as Telepherique)._demi_caisse().x + 3.0)
	if absf(loc.x) < 2.0 or absf(loc.x) > x_max or absf(loc.z - q.z) > 40.0:
		return []
	var p: Vector3 = _quai(lg, aval, loc.x)
	return [Vector2(p.x, p.z)]


## Abscisse (repère de la ligne) du quai extérieur devant la porte du véhicule `i` d'un va-et-vient.
func _x_dehors(i: int) -> float:
	var x: float = _lg._x_brin(i == 0)
	return x + signf(x) * ((_lg as Telepherique)._demi_caisse().x + 1.0)


## Sol sous un point (x, z) du monde, au plus près du niveau `y` : rayon vers le bas depuis 2,5 m au-dessus.
func _au_sol(x: float, z: float, y: float) -> Vector3:
	var sk: SkieurJoueur = _main.skieur
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, y + 2.5, z), Vector3(x, y - 60.0, z), sk.collision_mask, [sk.get_rid()])
	var hit: Dictionary = sk.get_world_3d().direct_space_state.intersect_ray(rq)
	return Vector3(x, (hit["position"] as Vector3).y if not hit.is_empty() else y, z)


## Marche comme à la manette : la vue tournée vers le prochain point de passage, le manche poussé à fond ; un point
## est atteint à 0,4 m (à plat).
func _suivre() -> void:
	var sk: SkieurJoueur = _main.skieur
	while not _pts.is_empty():
		var d: Vector3 = (_pts[0] as Vector3) - sk.global_position
		d.y = 0.0
		if d.length() < 0.4:
			_pts.pop_front()
			continue
		sk.cam_yaw = atan2(-d.x, -d.z)
		sk.entree = Vector2(0, 1)
		return
	sk.entree = Vector2.ZERO


func _heurt(sk: CharacterBody3D) -> void:
	for k in range(sk.get_slide_collision_count()):
		var c: KinematicCollision3D = sk.get_slide_collision(k)
		if c.get_normal().y > 0.7:
			continue
		var n: Node = c.get_collider() as Node
		var nom: String = "?" if n == null else "%s/%s" % [n.get_parent().name if n.get_parent() != null else "", n.name]
		nom += " (normale %s)" % str(c.get_normal().snappedf(0.1))
		_heurts[nom] = int(_heurts.get(nom, 0)) + 1


func _heurts_txt() -> String:
	var hs: Array = _heurts.keys()
	hs.sort_custom(func(a, b): return int(_heurts[a]) > int(_heurts[b]))
	var txt: PackedStringArray = PackedStringArray()
	for h in hs.slice(0, 3):
		txt.append("%s × %d" % [h, _heurts[h]])
	return ", ".join(txt) if not txt.is_empty() else "rien"


## Véhicule où monter : à quai dans la gare de départ, portes ouvertes (va-et-vient) ou train arrêté ; -1 sinon.
func _candidat(partout: bool = false) -> int:
	var sk: SkieurJoueur = _main.skieur
	var zone: String = "gare_aval" if _aval_depart() else "gare_amont"
	var best: int = -1
	var dm: float = INF
	if _tph():
		var tp: Telepherique = _lg
		if tp._phase != "quai" or not tp.portes_ouvertes():
			return -1
	elif _lg.pulsee() and _lg.vitesse_reelle > 0.0:
		# (arrêt prolongé par quarts de seconde tant qu'il est sur le quai : pulse_reprise reste sous 1 s, on ne s'y fie
		# pas — il n'allait vers la cabine qu'aux premières secondes de l'arrêt)
		return -1
	for i in range(_lg.nombre_vehicules()):
		if _lg.zone_vehicule(i) != zone:
			continue
		var d: float = (_lg.vehicule(i) as Node3D).global_position.distance_to(sk.global_position)
		if d < dm:
			dm = d
			best = i
	return best if dm < 30.0 or partout else -1


func _lancer_marche(vers: Vector3, vias: Array, depuis: Array) -> void:
	var sk: SkieurJoueur = _main.skieur
	_but = vers
	var ch: Array = depuis.duplicate()
	var y: float = sk.global_position.y
	for v in vias:
		ch.append(Vector3((v as Vector2).x, y, (v as Vector2).y))
	ch.append(vers)
	_pts = ch
	_p0 = sk.global_position
	_dernier = _p0
	_marche = 0.0
	_heurts = {}
	_p_fige = _p0
	_t_fige = 0.0
	_haut = _p0.y
	_bas = _p0.y
	_aller("marche")


func _suivante() -> void:
	_k += 1
	if _k >= _etapes.size():
		_fin()
		return
	_lg = _lignes[_k]
	_monte = bool(_etapes[_k][1])
	_cab = -1
	_force = false
	_att = Vector3.INF
	_debut = Time.get_ticks_msec()
	_aller("construction")


func _fin() -> void:
	print("—— bilan de la traversée ——")
	for l in _bilan:
		print(l)
	print("BANC_TRAVERSEE %s (%d geste(s) manqué(s))" % ["OK" if _ok else "ECHEC", _echecs])
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_etape = "fin"


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _etape == "fin" or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	match _etape:
		"init":
			for e in _etapes:
				var l: LigneRemontee = null
				for q in rm.lignes:
					if String(q[0].name) == String(e[0]):
						l = q[0]
				if l == null:
					print("[ECHEC] ligne absente de la station : %s" % e[0])
					_ok = false
					_fin()
					return
				_lignes.append(l)
			if _lignes.is_empty():
				print("[ECHEC] --etapes vide")
				_ok = false
				_fin()
				return
			_main.aller_a_remontee(_lignes[0])
			if _pose != Vector3.INF:
				_main.aller_a_point(_pose, 0.0, "banc")
			_suivante()
		"construction":
			_main.collisions.assurer_autour(sk.global_position)
			if _lg.pret and _t > 2.0:
				if sk.chausse:
					sk.basculer_ski()
				var q: Vector3 = _quai(_lg, _aval_depart())
				_main.collisions.assurer_autour(q)
				print("       étape %d : %s (%s), skieur en %s, quai de départ en %s" % [_k + 1, _lg.name, "montée" if _monte else "descente",
					str(sk.global_position.snappedf(0.1)), str(q.snappedf(0.1))])
				_lancer_marche(q, (_vias.get(_k, []) as Array) + _approche(_lg, _aval_depart()), _sortie)
				_sortie = []
			elif Time.get_ticks_msec() - _debut > 300000:
				_note(false, "%s : ligne pas construite après 300 s réelles, skieur en %s à %.0f m de la ligne" % [_lg.name,
					str(sk.global_position.snappedf(0.1)), sk.global_position.distance_to(_lg.global_position)])
				_fin()
		"marche":
			var p: Vector3 = sk.global_position
			_main.collisions.assurer_autour(_but)
			_suivre()
			_heurt(sk)
			_haut = maxf(_haut, p.y)
			_bas = minf(_bas, p.y)
			var pas: float = Vector2(p.x - _dernier.x, p.z - _dernier.z).length()
			if pas >= 0.5:
				_marche += pas
				_dernier = p
			if p.distance_to(_p_fige) > 1.0:
				_p_fige = p
				_t_fige = _t
			var reste: float = Vector2(p.x - _but.x, p.z - _but.z).length()
			var arrive: bool = reste < R_ARRIVE and absf(p.y - _but.y) < H_ARRIVE and sk.is_on_floor()
			if int(round(_t * 60.0)) % 600 == 0:
				print("       marche %3.0f s : %s, reste %.1f m, %d point(s) de passage" % [_t, str(p.snappedf(0.1)), reste, _pts.size()])
			if arrive or _pts.is_empty() or _t - _t_fige > 15.0 or _t > 600.0:
				var quoi: String = "à pied jusqu'au quai %s de %s" % ["aval" if _aval_depart() else "amont", _lg.name]
				if _k >= _etapes.size():
					quoi = "à pied hors de la dernière gare"
				if arrive or (_pts.is_empty() and reste < R_ARRIVE and absf(p.y - _but.y) < H_ARRIVE):
					_note(true, "%s : %.0f s, %.0f m de marche, de %.1f à %.1f m d'altitude" % [quoi, _t, _marche, _bas, _haut])
				else:
					_note(false, "%s : ARRÊTÉ en %s après %.0f s et %.0f m, à %.1f m du but (%+.1f m de son niveau), sol dessous %s, heurte %s" % [
						quoi, str(p.snappedf(0.1)), _t, _marche, reste, p.y - _but.y, "oui" if sk.is_on_floor() else "non", _heurts_txt()])
					_pts = []
					sk.entree = Vector2.ZERO
					sk.activer(_but + Vector3(0, 0.1, 0), sk.cam_yaw)
					sk.dernier_sol = _but
				_pts = []
				sk.entree = Vector2.ZERO
				if _k >= _etapes.size():
					_fin()
				else:
					_aller("embarquer")
		"embarquer":
			if not rm.a_bord.is_empty():
				if rm.a_bord[0] == _lg:
					_cab = int(rm.a_bord[1])
					if _force:
						print("       étape %d : posé dans %s (véhicule %d)" % [_k + 1, _lg.name, _cab])
					else:
						_note(true, "embarqué dans %s (véhicule %d) après %.0f s sur le quai" % [_lg.name, _cab, _t])
					_pts = []
					sk.entree = Vector2.ZERO
					_aller("trajet")
					if _sans_trajet:
						_fin()
				return
			var i: int = _candidat()
			if _tph():
				if i >= 0 and _pts.is_empty():
					var v: VehiculeRemontee = _lg.vehicule(i)
					var q: Vector3 = v.vers_monde(v.place_assise(2))
					# (par la porte : au fond du quai jusqu'au côté extérieur de la voie de cette cabine, à hauteur de la cabine,
					# puis dedans)
					var loc: Vector3 = _lg.global_transform.affine_inverse() * sk.global_position
					var ql: Vector3 = _lg.global_transform.affine_inverse() * q
					var xe: float = _x_dehors(i)
					_pts = [_lg.global_transform * Vector3(xe, loc.y, loc.z), _lg.global_transform * Vector3(xe, loc.y, ql.z), Vector3(q.x, sk.global_position.y, q.z)]
				elif i < 0 and not _pts.is_empty():
					_pts = []
			elif i >= 0:
				# (train pulsé arrêté autour de la poulie : on attend dehors, en face de la cabine la plus proche, à 2,8 m
				# d'elle, et l'on y entre par le côté pendant l'arrêt ; trop loin à cet arrêt, on va l'attendre au suivant)
				var v2: VehiculeRemontee = _lg.vehicule(i)
				# (dans l'axe de la porte : le milieu de la caisse, et le point d'attente à 2,8 m de lui du côté extérieur de la
				# boucle — visé de biais, vers une place assise, on butait une fois sur deux contre le montant de la porte)
				var ya: float = v2.place_assise(0).y
				var q2: Vector3 = v2.vers_monde(Vector3(0.0, ya, 0.0))
				var ctr: Vector3 = _lg.global_transform * Vector3(0.0, 0.0, _lg.l_gare if _aval_depart() else -(_lg.longueur_h() + _lg.l_gare))
				var e1: Vector3 = v2.vers_monde(Vector3(2.3, ya, 0.0))
				var e2: Vector3 = v2.vers_monde(Vector3(-2.3, ya, 0.0))
				var dehors: Vector3 = e1 if Vector2(e1.x - ctr.x, e1.z - ctr.z).length() > Vector2(e2.x - ctr.x, e2.z - ctr.z).length() else e2
				var r: Vector3 = Vector3(dehors.x - q2.x, 0.0, dehors.z - q2.z).normalized()
				if _att == Vector3.INF:
					_att = Vector3(q2.x, sk.global_position.y, q2.z) + r * 2.8
					var mi: Vector3 = (sk.global_position + _att) * 0.5 - ctr
					mi.y = 0.0
					_pts = [ctr + mi.normalized() * maxf(mi.length(), 7.5), _att]
					print("       étape %d : attente du train en %s (cabine %d arrêtée en %s)" % [_k + 1, str(_att.snappedf(0.1)), i, str(q2.snappedf(0.1))])
				elif _pts.is_empty() and Vector2(sk.global_position.x - q2.x, sk.global_position.z - q2.z).length() < 4.2:
					_pts = [Vector3(q2.x, sk.global_position.y, q2.z)]
			elif _att != Vector3.INF and ((_pts.size() == 1 and (_pts[0] as Vector3).distance_to(_att) > 0.1) \
					or (_pts.is_empty() and Vector2(sk.global_position.x - _att.x, sk.global_position.z - _att.z).length() > 0.6)):
				# (le train repart sans lui, ou une cabine qui se balance en sortant l'a poussé : retour au point d'attente)
				_pts = [_att]
			if _t > T_ATTENTE and not _force:
				_force = true
				_note(false, "pas embarqué dans %s après %.0f s : skieur en %s, heurte %s (posé dans une cabine pour essayer la suite)" % [_lg.name, _t,
					str(sk.global_position.snappedf(0.1)), _heurts_txt()])
			if _force:
				var j: int = _candidat(true)
				var zn: String = "gare_aval" if _aval_depart() else "gare_amont"
				if j >= 0 and _tph():
					var vj: VehiculeRemontee = _lg.vehicule(j)
					sk.activer(vj.vers_monde(vj.place_assise(2)) + Vector3(0, 0.05, 0), 0.0)
					sk.support = null
				elif j >= 0:
					rm._asseoir_cabine(_lg, j, 0, zn, not _lg.monte_en_gare(j, zn))
				if _t > 2.0 * T_ATTENTE:
					_note(false, "aucune cabine de %s à quai en %.0f s" % [_lg.name, _t])
					_fin()
				return
			_suivre()
			_heurt(sk)
		"trajet":
			if rm.a_bord.is_empty():
				var zn: String = _lg.zone_vehicule(_cab)
				var att: String = "gare_amont" if _monte else "gare_aval"
				_note(zn == att, "trajet de %s : %.0f s, descendu en %s (attendu %s), skieur en %s" % [_lg.name, _t, zn, att, str(sk.global_position.snappedf(0.1))])
				if zn != att:
					_fin()
					return
				var arr: Vector3 = _quai(_lg, not _monte)
				_sortie = []
				var vias: Array = _vias.get(_k + 1 if _k + 1 < _etapes.size() else -1, [])
				if _tph():
					# (par la porte, côté extérieur de sa voie, puis le fond du quai, derrière les baies)
					var loc: Vector3 = _lg.global_transform.affine_inverse() * sk.global_position
					var f: Vector3 = _lg.global_transform.affine_inverse() * arr
					var xe: float = _x_dehors(_cab)
					_sortie = [_lg.global_transform * Vector3(xe, loc.y, loc.z), _lg.global_transform * Vector3(xe, loc.y, f.z)]
				elif _lg.pulsee():
					# (debout dans la cabine arrêtée — le train attend tant qu'il est sur le quai : il sort par la porte, côté
					# extérieur de la boucle, avant de suivre son chemin ; vers ce chemin d'abord, il butait sur la paroi pleine)
					var vc: VehiculeRemontee = _lg.vehicule(_cab)
					var ya: float = vc.place_assise(0).y
					var qc: Vector3 = vc.vers_monde(Vector3(0.0, ya, 0.0))
					var ca: Vector3 = _lg.global_transform * Vector3(0.0, 0.0, -(_lg.longueur_h() + _lg.l_gare) if _monte else _lg.l_gare)
					var e1: Vector3 = vc.vers_monde(Vector3(2.3, ya, 0.0))
					var e2: Vector3 = vc.vers_monde(Vector3(-2.3, ya, 0.0))
					var e: Vector3 = e1 if Vector2(e1.x - ca.x, e1.z - ca.z).length() > Vector2(e2.x - ca.x, e2.z - ca.z).length() else e2
					var r: Vector3 = Vector3(e.x - qc.x, 0.0, e.z - qc.z).normalized()
					_sortie = [Vector3(qc.x, sk.global_position.y, qc.z) + r * 2.5]
				_k += 1
				if _k >= _etapes.size():
					_lancer_marche(arr if vias.is_empty() else _au_sol((vias[-1] as Vector2).x, (vias[-1] as Vector2).y, arr.y), vias.slice(0, maxi(vias.size() - 1, 0)), _sortie)
				else:
					_k -= 1
					_suivante()
			elif _t > T_TRAJET:
				_note(false, "trajet de %s : encore à bord après %.0f s, véhicule en %s" % [_lg.name, _t, _lg.zone_vehicule(_cab)])
				_fin()
