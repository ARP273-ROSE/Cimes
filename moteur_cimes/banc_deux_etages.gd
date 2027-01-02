## Banc des téléphériques à voie unique et cabine à deux niveaux (réglages de ligne « voie_unique », « cabine » :
## "deux_etages" ; CabineDeuxEtages, GareDeuxEtages). Par ligne (--lignes, sinon toutes celles de la station) :
##  - voie unique : une seule cabine dessinée, le second véhicule sans maillage, sans masse, jamais à quai ;
##  - à quai aval : les deux planchers au niveau des deux quais (± 3 cm) ; places debout partagées entre les deux
##    niveaux, toutes dans la caisse ; le skieur posé sur le quai haut y tient (collision de la dalle) ;
##  - posé dans la cabine au niveau haut, il est pris à bord À CE NIVEAU et y reste pendant le trajet ;
##  - trajet : vitesse de pointe de la fiche (jamais au-dessus), accélération, balancement, durée ; flèche du porteur
##    sous la cabine à mi-portée comparée à la statique (w·d·(L−d)/2H + P·d·(L−d)/(L·H)) ; hauteur au-dessus du sol ;
##  - retour à la gare aval : cabine immobile à quai, portes ouvertes (rebond du câble tracteur élastique) ;
##  - brin de retour : flèche à mi-portée comparée à w·L²/8H, garde au sol.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_deux_etages.gd -- --mode=normal --station=X.cimes
##       [--lignes=clé1,clé2]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _t: float = 0.0
var _phase: int = 0
var _a_faire: Array = []
var _lg: Telepherique = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _v_max: float = 0.0
var _a_max: float = 0.0
var _phi_max: float = 0.0
var _v_avant: float = 0.0
var _t_route: float = 0.0
var _milieu: bool = false
var _haut_sol: float = 0.0
var _niveau_min: float = INF
var _niveau_max: float = -INF
var _perdu: bool = false
var _u_quai: float = 0.0
var _t_aval: float = -1.0
var _phi_quai: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	# (debout dans la cabine d'arrivée, il la suit tant qu'il ne bouge pas : le banc, qui le pose à la ligne suivante —
	# sa voisine, la première reste construite —, le libère)
	if _main.remontees != null:
		_main.remontees._lacher_reste_cabine()
		_main.remontees._sortie_cabine = []
	if _main.skieur != null:
		_main.skieur.chemin = []
		_main.skieur.entree = Vector2.ZERO
	if _a_faire.is_empty():
		print("BANC_DEUX_ETAGES " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_phase = 9
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_v_max = 0.0
	_a_max = 0.0
	_phi_max = 0.0
	_t_route = 0.0
	_milieu = false
	_haut_sol = 0.0
	_niveau_min = INF
	_niveau_max = -INF
	_perdu = false
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _phase == 9 or relief == null or not relief.pret or _f < 30:
		if _phase != 9 and Time.get_ticks_msec() > 240000 and (relief == null or not relief.pret):
			_verif("station chargée", false, "pas de relief après 240 s réelles")
			_a_faire.clear()
			_suivante()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var dt: float = 1.0 / 60.0
	_t += dt
	var sk: Node3D = _main.skieur
	match _phase:
		0:
			for e in _main.remontees.lignes:
				if e[0] is Telepherique and (e[0] as Telepherique).deux_etages() and (_seules.is_empty() or String(e[0].name) in _seules):
					_a_faire.append(e[0])
			_verif("lignes à deux niveaux trouvées", not _a_faire.is_empty(), "%d" % _a_faire.size())
			_suivante()
		1:
			if not _lg.pret:
				if Time.get_ticks_msec() - _debut > 300000:
					_verif("%s : construit" % _lg.name, false, "pas prêt après 300 s réelles")
					_suivante()
				return
			# (cabine à quai depuis peu, portes grandes ouvertes, et collisions de la ligne actives : elles ne le sont
			# qu'à moins de 120 m du skieur, un instant après son arrivée)
			if _lg.zone_vehicule(0) != "gare_aval" or _lg.ouverture_portes() < 0.99 or _lg._t_quai < 25.0 or not _lg.collisions_actives or _t < 3.0:
				if _t > 900.0:
					_verif("%s : cabine à quai aval" % _lg.name, false, "pas de portes ouvertes à l'aval en 900 s")
					_suivante()
				return
			# sur le quai haut, à 1 m du bord de la baie, du côté de l'escalier — quand sa dalle porte (les collisions
			# d'une ligne tout juste rejointe arrivent un instant après le drapeau : le skieur passait au travers, posé
			# trop tôt sur la seconde ligne, banc du 24/12/2026)
			var q: Vector3 = Vector3(_lg.cote_unique() * (_lg.demi_baie() + 1.0), _lg.terrain(0.0) + CabineDeuxEtages.H_ETAGE + 0.1, Telepherique.D_QUAI + 2.5)
			var qm: Vector3 = _lg.global_transform * q
			var sol: Dictionary = sk.get_world_3d().direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(qm + Vector3(0, 0.8, 0), qm - Vector3(0, 0.6, 0), 0xFFFFFFFF, [sk.get_rid()]))
			if sol.is_empty():
				if _t > 120.0:
					_verif("%s : dalle du quai haut" % _lg.name, false, "rien ne porte à 1 m de la baie, 120 s après l'arrivée du skieur")
					_suivante()
				return
			_a_quai()
			# (arrivé par aller_a_remontee devant une cabine à quai, il a pu y entrer et y rester debout : il la suit
			# alors tant qu'il ne bouge pas, et revenait au niveau bas sitôt posé en haut — seconde ligne, 25/12/2026)
			_main.remontees._lacher_reste_cabine()
			_main.remontees._sortie_cabine = []
			sk.activer(qm, 0.0)
			_phase = 2
			_t = 0.0
		2:
			if _t < 1.5:
				return
			var loc: Vector3 = _lg.global_transform.affine_inverse() * sk.global_position
			var dy: float = loc.y - (_lg.terrain(0.0) + CabineDeuxEtages.H_ETAGE)
			_verif("%s : le skieur tient sur le quai haut" % _lg.name, absf(dy) < 0.25, "à %.2f m du dessus de la dalle" % dy)
			if _lg.zone_vehicule(0) != "gare_aval" or not _lg.portes_ouvertes():
				_verif("%s : cabine encore à quai pour y monter" % _lg.name, false, "partie pendant l'essai du quai")
				_suivante()
				return
			var v: VehiculeRemontee = _lg.vehicule(0)
			sk.activer(v.global_transform * Vector3(0.6, CabineDeuxEtages.y_plancher(1) + 0.05, 0.0), 0.0)
			_phase = 3
			_t = 0.0
		3:
			var ab: Array = _main.remontees.a_bord
			if ab.is_empty() or ab[0] != _lg:
				if _t > 8.0:
					_verif("%s : pris à bord au niveau haut" % _lg.name, false, "pas à bord 8 s après avoir été posé sur le plancher haut")
					_suivante()
				return
			_verif("%s : pris à bord au niveau haut" % _lg.name, _lg.vehicule(0).niveau_joueur == 1, "niveau %d, après %.1f s" % [_lg.vehicule(0).niveau_joueur, _t])
			_note("à bord")
			_phase = 4
			_t = 0.0
			_v_avant = 0.0
		4:
			if _main.remontees.a_bord.is_empty() and not _perdu:
				_perdu = true
				_note("plus à bord après %.1f s" % _t)
			_en_route(dt, sk)
			if _lg.zone_vehicule(0) == "gare_amont" and _lg._phase == "quai":
				_bilan_trajet()
				_phase = 5
				_t = 0.0
				_u_quai = 0.0
				_phi_quai = 0.0
				_t_aval = -1.0
			elif _t > 1500.0:
				_verif("%s : arrivée en gare amont" % _lg.name, false, "pas arrivée en 1500 s (d = %.0f m)" % float(_lg._vehicules[0][1]))
				_suivante()
		5:
			_retour_aval(dt)


## État du skieur et de la cabine (suivi des échecs).
func _note(quoi: String) -> void:
	var v: VehiculeRemontee = _lg.vehicule(0)
	var sk: Node3D = _main.skieur
	print("       %s : %s — skieur à %s de la cabine, %s de la ligne ; cabine d = %.2f m (rebond %.2f m), phase %s, zone %s, portes %.2f, t_quai %.1f s, balancement %.1f° ; à bord : %s" % [
		_lg.name, quoi, (v.global_transform.affine_inverse() * sk.global_position).snappedf(0.01),
		(_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.01), float(_lg._vehicules[0][1]), float(_lg._u[0]), _lg._phase,
		_lg.zone_vehicule(0), _lg.ouverture_portes(), _lg._t_quai, rad_to_deg(v.phi), str(_main.remontees.a_bord.slice(1))])


## Retour à la gare aval (le brin de tracteur jusqu'à la poulie motrice y est le plus long, donc le plus souple) : la
## cabine, arrêtée à quai portes ouvertes, ne doit pas aller et venir le long du quai de plus de U_QUAI_MAX.
const U_QUAI_MAX: float = 0.20
## Balancement à l'ouverture des portes (degrés) : la cabine, penchée de a/g par le dernier freinage (0,3 m/s² : 1,75°),
## se redresse dans les guides de la gare.
const PHI_QUAI_MAX: float = 2.5


func _retour_aval(dt: float) -> void:
	# (resté immobile dans la cabine en gare amont, il est rassis au départ et redescend avec elle, au niveau haut)
	var sk: Node3D = _main.skieur
	var v: VehiculeRemontee = _lg.vehicule(0)
	if _lg.zone_vehicule(0) == "gare_aval" and _lg._phase == "quai":
		if _t_aval < 0.0:
			_t_aval = 0.0
			_note("revenue à quai aval")
		_t_aval += dt
		if _lg.ouverture_portes() > 0.5:
			_u_quai = maxf(_u_quai, absf(float(_lg._vehicules[0][1]) - _lg._x_quai(true)))
			_phi_quai = maxf(_phi_quai, absf(v.phi))
		if _t_aval > 15.0:
			_note("15 s après l'arrêt")
			_verif("%s : cabine immobile à quai aval, portes ouvertes" % _lg.name, _u_quai < U_QUAI_MAX and _phi_quai < deg_to_rad(PHI_QUAI_MAX),
				"à %.2f m au plus de sa place et %.1f° de balancement au plus, portes ouvertes (rebond du tracteur : %.2f m à quai sur tout l'essai)" % [_u_quai, rad_to_deg(_phi_quai), _lg.ecart_max_quai])
			var loc: Vector3 = v.global_transform.affine_inverse() * sk.global_position
			var lim: Vector2 = _lg.demi_interieur()
			var dy: float = loc.y - v.place_assise(0).y
			_verif("%s : redescendu au niveau haut, debout sur son plancher à l'arrivée" % _lg.name,
				v.niveau_joueur == 1 and absf(dy) < 0.25 and absf(loc.x) < lim.x and absf(loc.z) < lim.y and _main.remontees.a_bord.is_empty(),
				"niveau %d, à %.2f m du plancher haut, (%.1f, %.1f) dans la cabine" % [v.niveau_joueur, dy, loc.x, loc.z])
			_suivante()
	elif _t > 1500.0:
		_verif("%s : retour en gare aval" % _lg.name, false, "pas revenue en 1500 s")
		_suivante()


func _a_quai() -> void:
	var n: String = String(_lg.name)
	var v0: VehiculeRemontee = _lg.vehicule(0)
	var v1: VehiculeRemontee = _lg.vehicule(1)
	_verif("%s : voie unique, une seule cabine" % n, _lg.voie_unique() and v1.find_children("*", "MeshInstance3D", true, false).is_empty() and _lg.zone_vehicule(1) == "ligne"
		and _lg.masse_cabine(1) == 0.0 and _lg.passagers_cabine(1) == 0,
		"second véhicule : %d maillages, zone %s, %.0f kg, %d passagers ; corps de collision : %d" % [v1.find_children("*", "MeshInstance3D", true, false).size(), _lg.zone_vehicule(1),
		_lg.masse_cabine(1), _lg.passagers_cabine(1), _lg._corps.size()])
	for niv in [0, 1]:
		var y_c: float = (v0.global_transform * Vector3(0.0, CabineDeuxEtages.y_plancher(niv), 0.0)).y
		var y_q: float = (_lg.global_transform * Vector3(0.0, _lg.terrain(0.0) + CabineDeuxEtages.H_ETAGE * niv, Telepherique.D_QUAI)).y
		_verif("%s : plancher %s au niveau de son quai" % [n, "haut" if niv == 1 else "bas"], absf(y_c - y_q) < 0.03, "écart %.3f m" % (y_c - y_q))
	var places: Array = v0._places_passagers()
	var lim: Vector2 = _lg.demi_interieur()
	var par_niveau: Array = [0, 0]
	var dehors: int = 0
	for e in places:
		var o: Vector3 = (e[0] as Transform3D).origin
		var niv2: int = CabineDeuxEtages.niveau_de(o.y)
		par_niveau[niv2] += 1
		var dy: float = o.y - CabineDeuxEtages.y_plancher(niv2)
		if absf(o.x) > lim.x or absf(o.z) > lim.y or dy < -0.01 or dy > 0.1:
			dehors += 1
	_verif("%s : places debout aux deux niveaux, dans la caisse" % n, par_niveau[0] > 20 and par_niveau[1] > 20 and par_niveau[0] <= CabineDeuxEtages.PLACES[0] and par_niveau[1] <= CabineDeuxEtages.PLACES[1] and dehors == 0,
		"%d en bas, %d en haut, %d hors de la caisse ou hors du plancher" % [par_niveau[0], par_niveau[1], dehors])
	# brin de retour : flèche à mi-portée, garde au sol
	var L: float = _lg.longueur_h()
	var w_r: float = (0.0039 * _lg.diametre_cable * _lg.diametre_cable + 2.0 * 0.0056 * Telepherique.D_PORTE_RETOUR * Telepherique.D_PORTE_RETOUR) * 9.81
	var f_r: float = (_lg.y_retour(0.0) + _lg.y_retour(L)) * 0.5 - _lg.y_retour(L * 0.5)
	var f_att: float = w_r * L * L / (8.0 * Telepherique.H_RETOUR)
	var garde: float = INF
	var d: float = 10.0
	while d < L:
		garde = minf(garde, _lg.y_retour(d) - _lg.terrain(d))
		d += 10.0
	_verif("%s : brin de retour en chaînette" % n, absf(f_r / f_att - 1.0) < 0.02 and garde > 2.0,
		"flèche %.1f m à mi-portée (w·L²/8H = %.1f m ; %.0f N/m, H = %.0f kN), garde au sol au plus bas %.1f m" % [f_r, f_att, w_r, Telepherique.H_RETOUR / 1000.0, garde])
	print("       %s : cabine vide %.0f kg, pleine %.0f kg ; porteurs Ø %.0f mm, tension d'une voie %.0f kN ; quais à %.2f m et %.2f m sous le porteur" % [n,
		_lg.masse_vehicule(), _lg.masse_vehicule() + OccupationRemontees.PAX_KG * _lg.places_cabine(), _lg.r_porteur() * 2000.0,
		_lg.tension_h() / 1000.0, _lg.H_CABLE_GARE, _lg.H_CABLE_GARE - CabineDeuxEtages.H_ETAGE])


func _en_route(dt: float, sk: Node3D) -> void:
	var v: float = absf(_lg._v)
	if _lg._phase != "route":
		_v_avant = v
		return
	_t_route += dt
	_v_max = maxf(_v_max, v)
	_a_max = maxf(_a_max, absf(v - _v_avant) / dt)
	_v_avant = v
	var v0: VehiculeRemontee = _lg.vehicule(0)
	_phi_max = maxf(_phi_max, absf(v0.phi))
	var d: float = _lg._vehicules[0][1]
	var L: float = _lg.longueur_h()
	if d > 0.0 and d < L:
		_haut_sol = maxf(_haut_sol, v0.global_position.y + CabineDeuxEtages.y_plancher(0) - (_lg.global_transform * Vector3(0.0, _lg.terrain(d), -d)).y)
		var rel: Vector3 = v0.global_transform.affine_inverse() * sk.global_position
		_niveau_min = minf(_niveau_min, rel.y - CabineDeuxEtages.y_plancher(1))
		_niveau_max = maxf(_niveau_max, rel.y - CabineDeuxEtages.y_plancher(1))
	if not _milieu and absf(d - L * 0.5) < 8.0:
		_milieu = true
		var corde: float = lerpf(_lg._y_porteur_gare(0.0, true), _lg._y_porteur_gare(L, true), d / L)
		var fl: float = corde - float((_lg._chariots[0] as Vector2).x)
		var dp: float = float(_lg.reglage("diametre_porteur", 50.0))
		var w: float = 2.0 * 0.0056 * dp * dp * 9.81
		# (porteurs ancrés : la tension monte avec la charge ; sous contrepoids, elle ne change pas)
		var h_t: float = Telepherique.tension_ancree(_lg.poids_cabine(0), d, L - d, w, _lg.tension_h()) if _lg.porteurs_ancres() else _lg.tension_h()
		var att: float = w * d * (L - d) / (2.0 * h_t) + _lg.poids_cabine(0) * d * (L - d) / (L * h_t)
		_verif("%s : flèche du porteur sous la cabine à mi-portée" % _lg.name, absf(fl / att - 1.0) < 0.05,
			"%.1f m à d = %.0f m (statique : %.1f m ; cabine %.0f kg, %d passagers)" % [fl, d, att, _lg.masse_cabine(0), _lg.passagers_cabine(0)])


func _bilan_trajet() -> void:
	var n: String = String(_lg.name)
	_verif("%s : vitesse de pointe de la fiche" % n, _v_max > _lg.vitesse - 0.2 and _v_max < _lg.vitesse + 0.05,
		"%.2f m/s (fiche %.1f), accélération au plus %.2f m/s², trajet %.0f s pour %.0f m" % [_v_max, _lg.vitesse, _a_max, _t_route, _lg.longueur_h()])
	_verif("%s : accélération et balancement plausibles" % n, _a_max < 1.5 and _phi_max < deg_to_rad(15.0),
		"%.2f m/s², balancement au plus %.1f°" % [_a_max, rad_to_deg(_phi_max)])
	_verif("%s : le skieur reste au niveau haut pendant le trajet" % n, _niveau_min > -0.3 and _niveau_max < 0.5,
		"pieds entre %.2f et %.2f m du plancher haut" % [_niveau_min, _niveau_max])
	_verif("%s : passage du milieu relevé" % n, _milieu)
	print("       %s : câble tracteur élastique — écart au plus %.2f m en route, %.2f m à quai (rebond %.2f m)" % [n, _lg.ecart_max_route, _lg.ecart_max_quai, _lg.rebond_max_quai])
	print("       %s : plancher bas à %.0f m au plus au-dessus du relief de la station" % [n, _haut_sol])
