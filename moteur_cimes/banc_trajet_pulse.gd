## Banc du trajet complet d'un joueur sur une ligne pulsée à gares bâties (pièces « chemin » de ses deux édifices), sans
## écran : à pied de l'entrée du bas jusqu'au quai, monté dans une cabine du train arrêté, rendu au quai du haut, sorti à
## pied dehors ; puis l'inverse, du haut jusqu'à l'entrée du bas. Marche seule (direction et avance), jamais reposé.
## Contrôles : chemins finis, entré par la porte, même cabine pendant tout le trajet, pieds au niveau du quai, aucun repêchage.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_trajet_pulse.gd -- --mode=normal --station=X.cimes \
##       --ligne=CLÉ --bas="nom du chemin d'entrée du bas" --haut="nom du chemin d'entrée du haut"
## Chaque chemin va du dehors au quai d'embarquement ; il est repris à l'envers pour sortir.
extends "res://cimes/banc_chemin_pied.gd"

const ATTENTE_MAX: float = 420.0
var _lg: LigneRemontee = null
var _args: Dictionary = {}
var _phase: int = -1                       # 0 entrée bas, 1 attente, 2 trajet, 3 sortie haut ; 4 à 7 : retour
var _pts: Array = []
var _bord: Vector3 = Vector3.ZERO
var _i: int = -1
var _avant: Vector3 = Vector3.INF
var _ecart: float = 0.0
var _place: Vector3 = Vector3.ZERO
var _pire: String = ""
var _dehors: bool = false


func _finir() -> void:
	_fini = true
	print("BANC_TRAJET_PULSE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	super._initialize()


func _chemin(cle: String) -> Array:
	for c in _ed.chemins:
		if String(c[0]) == String(_args.get(cle, "")):
			return (c[1] as Array).duplicate()
	return []


func _marcher(but: Vector3) -> float:
	var sk: CharacterBody3D = _main.skieur
	var plan: Vector2 = Vector2(but.x - sk.global_position.x, but.z - sk.global_position.z)
	sk.entree = Vector2.ZERO
	if plan.length() > 0.2:
		sk.cam_yaw = atan2(-plan.x, -plan.y)
		sk.entree = Vector2(0, 1)
	return plan.length()


func _passer(p: int) -> void:
	_phase = p
	_t = 0.0
	_k = 0
	_d_min = INF
	_i = -1
	_main.skieur.entree = Vector2.ZERO


func _train(aval: bool) -> int:
	var sk: Vector3 = _main.skieur.global_position
	var mieux: int = -1
	var d0: float = 12.0
	for i in range(_lg.nombre_vehicules()):
		if _lg.zone_vehicule(i) != ("gare_aval" if aval else "gare_amont") or _lg.portes_fermees(i):
			continue
		# (va-et-vient : une voie par train, un quai par voie ; on attend celui de son quai, sans traverser la fosse)
		if _lg.navette() and signf(_lg.to_local(_lg.vehicule(i).global_position).x) != signf(_lg.to_local(_bord).x):
			continue
		var d: float = _lg.vehicule(i).global_position.slide(Vector3.UP).distance_to(sk.slide(Vector3.UP))
		if d < d0:
			d0 = d
			mieux = i
	return mieux


func _tick() -> void:
	_f += 1
	if _fini:
		return
	var rm: RemonteesDomaine = _main.get("remontees")
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 60:
		return
	if not _main.mode_skieur:
		if _t0 == 0:
			_t0 = _f
			_main.basculer_skieur()
		return
	if rm == null or not rm.pret:
		return
	if _ed == null:
		_ed = get_root().find_child("Edifices", true, false)
		if _ed == null or not _ed.get("pret"):
			_ed = null
			return
	var sk: CharacterBody3D = _main.skieur
	if _phase < 0:
		if _lg == null:
			_lg = rm._ligne_nommee(String(_args.get("--ligne", "")))
			if _lg == null or _chemin("--bas").is_empty() or _chemin("--haut").is_empty():
				_verif("ligne et chemins trouvés", false)
				_finir()
				return
			sk.repeche.connect(func() -> void: _repeches += 1)
			_main.aller_a_remontee(_lg)
			_t0 = _f
			return
		if not _lg.pret or _f < _t0 + 300:
			return
		var p: Vector3 = _chemin("--bas")[0]
		_main.collisions.assurer_autour(p)
		sk.activer(p + Vector3(0.0, 0.15, 0.0), 0.0)
		if sk.chausse:
			sk.basculer_ski()
		sk.support = null
		sk.refuge = p
		sk.dernier_sol = p
		_repeches = 0
		_pts = _chemin("--bas")
		_passer(0)
		return
	_t += 1.0 / 60.0
	if sk.global_position.y < relief.hauteur_sol(sk.global_position.x, sk.global_position.z) - 3.0 and rm.a_bord.is_empty() and _phase % 4 != 2:
		_verif("jamais sous le sol", false, str(sk.global_position))
		_finir()
		return
	var monte: bool = _phase < 4
	var sens: String = "montée" if monte else "descente"
	match _phase % 4:
		0, 3:
			var sortie: bool = _phase % 4 == 3
			var d: float = _marcher(_pts[_k])
			if d < _d_min - 0.05:
				_d_min = d
				_t = 0.0
			if d < TOL:
				_verif("%s : %s, point %d sur %d" % [sens, "sortie à pied" if sortie else "entrée à pied", _k + 1, _pts.size()], absf(sk.global_position.y - (_pts[_k] as Vector3).y) < 0.6,
					"pieds %+.2f m" % (sk.global_position.y - (_pts[_k] as Vector3).y))
				_k += 1
				_d_min = INF
				_t = 0.0
				if _k >= _pts.size():
					if _phase == 7:
						_verif("aucun repêchage", _repeches == 0, "%d" % _repeches)
						_finir()
					elif _phase == 3:
						# (dehors en haut : demi-tour, il revient au quai)
						_pts.reverse()
						_passer(4)
					else:
						_bord = _pts[_pts.size() - 1]
						_passer(_phase + 1)
			elif _t > PATIENCE:
				_verif("%s : %s" % [sens, "sortie à pied" if sortie else "entrée à pied"], false, "bloqué à %.2f m du point %d, en %s ; touche %s" % [d, _k + 1, str(sk.global_position.snappedf(0.1)), _heurte()])
				_finir()
		1:
			if not rm.a_bord.is_empty():
				_i = int(rm.a_bord[1])
				var lim: Vector2 = _lg.demi_interieur()
				_verif("%s : monté à pied dans une cabine, par la porte" % sens, rm.a_bord[0] == _lg and absf(_avant.z) < lim.y, "après %.0f s, cabine %d, skieur en %s dans son repère l'image d'avant" % [_t, _i, str(_avant.snappedf(0.01))])
				var garde: int = _i
				_passer(_phase + 1)
				_i = garde
				_ecart = 0.0
				return
			var j: int = _train(monte) if _lg.vitesse_reelle <= 0.0 else -1
			if j >= 0:
				var v: Node3D = _lg.vehicule(j)
				_avant = v.global_transform.affine_inverse() * sk.global_position
				# (d'abord en face de la porte, au bord du quai, puis tout droit)
				var face: Vector3 = v.to_global(Vector3(signf((v.global_transform.affine_inverse() * _bord).x) * 1.9, _avant.y, 0.0))
				_marcher(v.global_position if absf(_avant.z) < 0.25 else face)
			else:
				_marcher(_bord)
			if _t > ATTENTE_MAX:
				_verif("%s : monté dans une cabine" % sens, false, "rien en %.0f s, en %s, cabine %d, %s" % [_t, str(sk.global_position.snappedf(0.1)), j, _heurte()])
				_finir()
		2:
			if rm.a_bord.is_empty():
				var quai: float = _lg.global_position.y + _lg.terrain(_lg.longueur_h() if monte else 0.0)
				_verif("%s : trajet dans la même cabine" % sens, _ecart < 0.75, "%.0f s, à %.2f m de sa place %s au pire, %s" % [_t, _ecart, str(_place.snappedf(0.01)), _pire])
				_verif("%s : rendu en gare" % sens, _lg.zone_vehicule(_i) == ("gare_amont" if monte else "gare_aval"), "pieds %+.2f m par rapport au quai, à %.2f m de la cabine" % [sk.global_position.y - quai,
					_lg.vehicule(_i).global_position.slide(Vector3.UP).distance_to(sk.global_position.slide(Vector3.UP))])
				_pts = _chemin("--haut" if monte else "--bas")
				# (débarqué au milieu du train : il rejoint le quai, puis le chemin à l'envers)
				_pts.reverse()
				# (cabine arrêtée dans le demi-tour d'une petite roue : il sort d'abord droit devant sa porte, côté quai)
				var cab: Node3D = _lg.vehicule(_i)
				var c_l: Vector3 = _lg.to_local(cab.global_position)
				var dedans: Vector3 = _lg.to_global(Vector3(0.0, c_l.y, 4.0 - _lg.l_gare - _lg.longueur_h() if monte else _lg.l_gare - 4.0))
				var cote: float = -signf((cab.global_transform.affine_inverse() * dedans).x) * (-1.0 if _lg.quai_central() else 1.0)
				var devant: Vector3 = cab.to_global(Vector3(cote * 1.9, (cab.global_transform.affine_inverse() * sk.global_position).y, 0.0))
				# (le chemin fait le tour du train : il le prend au sommet le plus proche de sa porte)
				var pres: int = 0
				for k_p in range(_pts.size()):
					if (_pts[k_p] as Vector3).distance_to(devant) < (_pts[pres] as Vector3).distance_to(devant):
						pres = k_p
				_pts = _pts.slice(pres)
				_pts.push_front(devant)
				_passer(_phase + 1)
				return
			# (dans le repère de la caisse, qui balance : arrêté au milieu d'une pente, le train penche de 12°)
			var caisse: VehiculeRemontee = _lg.vehicule(_i)
			var l: Vector3 = caisse.global_transform.affine_inverse() * sk.global_position
			if caisse._susp != null:
				l = caisse._susp.global_transform.affine_inverse() * sk.global_position + caisse.pivot
			if _t < 1.0:
				_place = l                 # (assis : sa place dans la cabine)
			# (0,75 m : assis 3,7 m sous le câble dans une caisse qui balance, 0,65 m à 10° ; en ligne : à l'arrivée le jeu le relève et le pose devant la porte)
			if _lg.zone_vehicule(_i) == "ligne" and l.distance_to(_place) > _ecart:
				_ecart = l.distance_to(_place)
				_pire = "à %.0f s, zone %s, en %s" % [_t, _lg.zone_vehicule(_i), str(l.snappedf(0.01))]
			if _t > 900.0:
				_verif("%s : arrivé" % sens, false, "toujours à bord après 15 min")
				_finir()
