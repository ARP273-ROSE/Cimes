## Banc du tapis roulant d'embarquement d'un télésiège fixe (demande d'utilisateur du 21/12/2026).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_tapis_tsf.gd -- --mode=normal --station=X --ligne=CLÉ [--cycles=20]
## Ligne à tapis : 1. pas de temps tirés au hasard (5 à 120 ms), arrêt, reprise et ralenti compris : un témoin posé sur la
## bande à l'ouverture, porté par elle seule, doit être sous l'assise quand son siège arrive ; aucun siège ne traverse un
## rang de la file, aucun bras ne touche quelqu'un ; 2. `cycles` embarquements du joueur posé au portillon, qui n'avance que
## quand il s'ouvre : assis dans le siège annoncé, à sa place, sans être traversé ; 3. sons : instants et hauteurs.
## Ligne sans tapis : portillons, tapis peint et ouverture tels qu'avant. Dans les deux cas, triangles et nœuds.
extends SceneTree

const DEMI_CORPS: float = 0.20
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _cycles: int = 20
var _f: int = 0
var _f0: int = 0
var _etape: int = 0
var _t: float = 0.0
var _ok: bool = true
var _n: int = 0
var _phase: int = 0
var _attendu: int = -1
var _place: int = 0
var _ecarts: Array = []
var _bras_min: float = INF
var _duree: float = 0.0
var _rates: int = 0
var _notes: float = 0.0
var _vus: int = 0
var _dits: int = 0
var _suivi: float = 0.0
var _accumules: int = 0
var _p_avant: Vector3 = Vector3.ZERO
var _places_vues: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		if a.begins_with("--cycles="):
			_cycles = int(a.trim_prefix("--cycles="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK]    " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _fin() -> void:
	_etape = 99
	print("BANC_TAPIS_TSF " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _compter(n: Node) -> Array:
	var out: Array = [0, 0, 0]                 # nœuds, maillages, triangles
	for c in [n] + n.find_children("*", "", true, false):
		out[0] += 1
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var m: Mesh = (c as MeshInstance3D).mesh
			out[1] += m.get_surface_count()
			out[2] += m.get_faces().size() / 3
	return out


func _tick() -> void:
	_f += 1
	if _etape == 99:
		return
	if Time.get_ticks_msec() > 25 * 60 * 1000:
		_verif("banc fini dans le temps", false, "étape %d, cycle %d" % [_etape, _n])
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _etape == 0:
		if not _main.mode_skieur:
			_main.basculer_skieur()
		_etape = 1
		_f0 = _f
		return
	if _f < _f0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var rd: RemonteesDomaine = _main.remontees
	if _etape == 1:
		for e in rd.lignes:
			if String(e[0].name) == _cle:
				_lg = e[0]
		_verif("ligne trouvée", _lg != null, _cle)
		if _lg == null:
			_fin()
			return
		_main.aller_a_remontee(_lg)
		_etape = 2
		return
	_t += 1.0 / 60.0
	if _etape == 2:
		if not _lg.pret or _t < 12.0:
			return
		_t = 0.0
		_presenter()
		_etape = 10 if _lg.tapis != null else 20
		return
	if _etape == 10:
		# joueur qui arrive : les mouvements accumulés sans que les sons suivent la ligne ne partent pas d'un coup
		rd.sons._tapis_tsf.couper()
		_essai_pas_variable()
		_accumules = _lg.tapis.evenements.size()
		SonsTapisTsf.journal.clear()
		SonsRemontees.journaliser = true
		_t = 0.0
		_etape = 105
		return
	if _etape == 105:
		if _t < 0.5:
			return
		_verif("prise en charge par les sons : aucune rafale", _accumules > 2 and SonsTapisTsf.journal.size() <= 1, "%d mouvements en attente, %d son(s) en 0,5 s" % [_accumules, SonsTapisTsf.journal.size()])
		_lg.tapis.evenements.clear()
		TapisTsf.journal.clear()
		TapisTsf.journaliser = true
		SonsTapisTsf.journal.clear()
		_etape = 11
		_t = 0.0
		return
	if _etape == 11:
		_embarquer(rd)
		return
	if _etape == 12:
		_sons(rd)
		return
	if _etape == 20:
		_sans_tapis()


func _presenter() -> void:
	print("  %s : %d places, %.2f m/s, un siège tous les %.1f m (%.2f s)" % [_cle, _lg.places_vehicule(), _lg.vitesse, _lg.longueur_boucle / _lg.nombre_vehicules(), _lg.longueur_boucle / _lg.nombre_vehicules() / _lg.vitesse])
	var g: Node = _lg.find_child("PortillonsAval", true, false)
	if g != null:
		print("  portillons et portique : nœuds %d, surfaces %d, triangles %d" % _compter(g))
		var po: Node = g.get_node_or_null("Portique")
		if po != null:
			print("    dont portique : nœuds %d, surfaces %d, triangles %d" % _compter(po))
	if _lg.tapis != null:
		print("  bande et abords : nœuds %d, surfaces %d, triangles %d" % _compter(_lg.tapis))
		var t: TapisTsf = _lg.tapis
		print("  bande de %.2f m sur %.2f m à %.2f m/s (câble %.2f) ; portillon ouvert à %.1f m du siège, refermé à %.1f m ; siège précédent à %.2f m du rang au plus près (calcul)" % [t.z_debut - t.z_fin, t.larg, t.v_bande(), _lg.vitesse * _lg.regime(), t.d_ouverture(), t.d_fermeture(), t.degagement])


# --- 1. pas de temps au hasard, ralenti, arrêt ---------------------------------------------------------------------------

func _essai_pas_variable() -> void:
	var t: TapisTsf = _lg.tapis
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_lg.set_process(false)
	var temoins: Dictionary = {}          # siège → z du témoin
	var ecarts: Array = []
	var traverse: int = 0
	var bras: int = 0
	var bras_d: float = INF
	var ouvertures: int = 0
	var bande_bougee: bool = false
	var clos_arret: bool = true
	var tt: float = 0.0
	var t_arret: float = 0.0
	var avant: float = t.ouv
	var chocs_max: float = 0.0
	var ecart_t: float = _lg.longueur_boucle / _lg.nombre_vehicules() / _lg.vitesse
	var duree: float = ecart_t * 24.0
	while tt < duree or not temoins.is_empty():
		if tt > duree * 3.0:
			break
		var dt: float = rng.randf_range(0.005, 0.12)
		# ralenti au 6e siège, arrêt normal au 10e, urgence au 15e
		if tt > ecart_t * 6.0 and tt < ecart_t * 9.0:
			_lg.cran = 1
		else:
			_lg.cran = LigneRemontee.CRANS.size() - 1
		for k in [10.0, 15.0]:
			if tt < ecart_t * k and tt + dt >= ecart_t * k:
				if k == 10.0:
					_lg.arreter()
				else:
					_lg.arret_urgence()
				t_arret = 0.0
		if _lg.etat != "marche":
			t_arret += dt
			if _lg.regime() <= 0.0:
				var uv: float = t._mat.uv1_offset.y
				_lg._process_corps(dt)
				bande_bougee = bande_bougee or t._mat.uv1_offset.y != uv
				if t_arret > 12.0:
					var dessous: bool = false
					for i in range(_lg.nombre_vehicules()):
						dessous = dessous or t.rang_dessous(t.distance_siege(i))
					print("  arrêt : portillons à %.2f, un rang sous les bras : %s" % [t.ouv, "oui" if dessous else "non"])
					clos_arret = clos_arret and (t.ouv < 0.01 or (dessous and t.ouv > 0.95))
					_lg.rearmer()
					_lg.demarrer()
				tt += dt
				continue
		var d0: Dictionary = {}
		for i in range(_lg.nombre_vehicules()):
			d0[i] = t.distance_siege(i)
		_lg._process_corps(dt)
		tt += dt
		# témoins : portés par la vitesse de bande intégrée, départ au bord de la bande
		for i in d0:
			var d1: float = t.distance_siege(i)
			var pas: float = float(d0[i]) - d1
			if absf(pas) > 5.0 and temoins.has(i):
				# arrivé : place de la bande à l'instant exact du passage
				ecarts.append(float(temoins[i]) - TapisTsf.RAPPORT * float(d0[i]) - t.z_assise())
				temoins.erase(i)
			elif temoins.has(i):
				temoins[i] = float(temoins[i]) - t.v_bande() * dt
			elif float(d0[i]) > t.d_bande() and d1 <= t.d_bande():
				temoins[i] = t.z_debut - TapisTsf.RAPPORT * (t.d_bande() - d1)
		if avant < 0.05 and t.ouv >= 0.05:
			ouvertures += 1
		avant = t.ouv
		var r: Array = _heurts([])
		traverse += int(r[0])
		bras_d = minf(bras_d, float(r[1]))
		if float(r[1]) < DEMI_CORPS:
			bras += 1
	_lg.cran = LigneRemontee.CRANS.size() - 1
	_lg.set_process(true)
	var pire: float = 0.0
	for e in ecarts:
		pire = maxf(pire, absf(float(e)))
	_verif("pas de 5 à 120 ms, ralenti, arrêt normal, arrêt d'urgence : le témoin porté par la bande arrive sous l'assise", ecarts.size() >= 20 and pire < 0.15, "%d sièges, écart au plus %.3f m" % [ecarts.size(), pire])
	_verif("une ouverture par siège", absi(ouvertures - ecarts.size()) <= 3, "%d ouvertures, %d sièges" % [ouvertures, ecarts.size()])
	_verif("ligne arrêtée : bande immobile, portillons fermés (ouverts si un rang est dessous)", not bande_bougee and clos_arret)
	_verif("aucun siège ne traverse un rang de la file", traverse == 0, "%d images" % traverse)
	_verif("aucun bras de portillon sur quelqu'un", bras == 0, "au plus près %.2f m de l'axe d'un corps" % bras_d)


## [heurts siège / skieur, plus courte distance d'un bras en mouvement à l'axe d'un corps]. `joueur` : [] (la file
## dessinée, rangs pleins) ou [position dans le repère de la ligne, siège visé].
func _heurts(joueur: Array) -> Array:
	var t: TapisTsf = _lg.tapis
	var corps: Array = []                    # [x, z, siège à lui]
	if joueur.is_empty():
		var ordre: Array = []
		for i in range(_lg.nombre_vehicules()):
			var d: float = t.distance_siege(i)
			if d < _lg.longueur_boucle * 0.4:
				ordre.append([d, i])
		ordre.sort()
		for e in t.rangs(ordre, 4):
			for k in range(t.places):
				corps.append([t.x + (k - 0.5 * (t.places - 1)) * 0.50, float(e[1]), int(ordre[int(e[0])][1])])
	else:
		corps.append([(joueur[0] as Vector3).x, (joueur[0] as Vector3).z, int(joueur[1])])
	var n: int = 0
	for i in range(_lg.nombre_vehicules()):
		var d: float = t.distance_siege(i)
		if minf(d, _lg.longueur_boucle - d) > 30.0:
			continue
		var v: VehiculeRemontee = _lg.vehicule(i)
		var inv: Transform3D = v.transform.affine_inverse()
		var z0: float = v.place_assise(0).z
		for c in corps:
			var l: Vector3 = inv * Vector3(float(c[0]), v.position.y, float(c[1]))
			# (assise de 0,5 m et dossier, derrière le bord avant ; le sien : seulement passé au travers)
			var marge: float = 0.15 if int(c[2]) != i else -0.10
			if absf(l.x) < t.larg * 0.5 + 0.10 and l.z > z0 - TapisTsf.JAMBES + 0.05 - marge and l.z < z0 + 0.45:
				n += 1
				_dits += 1
				if joueur.size() > 0 or _dits < 12:
					print("    siège %d (le sien : %d) à %+.2f m de la ligne, corps à (%+.2f, %+.2f) dans son repère, assise z %+.2f" % [i, int(c[2]), -_signe(d), l.x, l.z, z0])
	var bd: float = INF
	if t.ouv > 0.02 and t.ouv < 0.98 or t.ouv >= 0.98:
		for b0 in t._bras:
			var b: Node3D = b0
			var g: Node3D = b.get_parent()
			var a: Vector3 = g.transform * b.position
			var bout: Vector3 = g.transform * (b.transform * Vector3(0.43 * float(b.get_meta("sens")), 0, 0))
			for c in corps:
				var q: Vector2 = Vector2(float(c[0]), float(c[1]))
				bd = minf(bd, q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(bout.x, bout.z))))
	return [n, bd]


# --- 2. le joueur ---------------------------------------------------------------------------------------------------------

func _poser(rd: RemonteesDomaine) -> void:
	var t: TapisTsf = _lg.tapis
	_place = _n % t.places
	var p: Vector3 = _lg.global_transform * Vector3(t.x + (_place - 0.5 * (t.places - 1)) * 0.50, t.y + 0.05, t.z_portes + TapisTsf.ATTENTE)
	var f: Vector3 = _lg.global_transform.basis * Vector3(0, 0, -1)
	var sk: SkieurJoueur = _main.skieur
	sk.entree = Vector2.ZERO
	sk.activer(p, atan2(-f.x, -f.z))
	if not sk.chausse:
		sk.basculer_ski(true)
	sk._cap_ski = atan2(-f.x, -f.z)
	sk._v_ski = Vector3.ZERO
	rd._repos = 0.0
	_phase = 0
	_suivi = 0.0
	_t = 0.0


func _embarquer(rd: RemonteesDomaine) -> void:
	var t: TapisTsf = _lg.tapis
	var sk: SkieurJoueur = _main.skieur
	if _n == 0 and _phase == 0 and _t < 0.05:
		_poser(rd)
	var pl: Vector3 = _lg.to_local(sk.global_position)
	if _phase < 2 and _t >= _suivi:
		_suivi = _t + 0.5
		if absf(pl.z - (t.z_portes + TapisTsf.ATTENTE)) > 0.05:
			print("    attente, %.1f s : z %+.2f derrière les portillons, %.2f m/s, portillons à %.2f" % [_t, pl.z - t.z_portes, sk._v_ski.length(), t.ouv])
	if not sk.embarque:
		_p_avant = sk.global_position
	if _phase == 0:
		# attend un portillon fermé, puis son ouverture
		if t.ouv < 0.02:
			_phase = 1
	elif _phase == 1 and t.ouv > 0.6:
		_attendu = -1
		var dm: float = INF
		for i in range(_lg.nombre_vehicules()):
			var d: float = t.distance_siege(i)
			if d < dm and d > t.d_fermeture():
				dm = d
				_attendu = i
		sk.entree = Vector2(0, 0.8)
		_phase = 2
		_duree = _t
	elif _phase == 2:
		# (il se pousse à l'allure des autres jusqu'à la bande)
		sk.entree = Vector2(0, 0.8) if pl.z > t.z_debut - 0.10 and sk._v_ski.length() < TapisTsf.V_POUSSEE * 1.2 else Vector2.ZERO
	if _phase == 2 and not sk.embarque:
		var r: Array = _heurts([pl, _attendu])
		_vus += int(r[0])
		_bras_min = minf(_bras_min, float(r[1]))
	if sk.embarque and not rd.a_bord.is_empty():
		var i: int = int(rd.a_bord[1])
		# place attendue : celle dont l'assise était devant lui (les places se comptent dans le repère du siège)
		var vh: VehiculeRemontee = _lg.vehicule(i)
		var lx: float = (vh.global_transform.affine_inverse() * _p_avant).x
		_place = 0
		for k in range(vh.places):
			if absf(vh.place_assise(k).x - lx) < absf(vh.place_assise(_place).x - lx):
				_place = k
		_places_vues[_place] = true
		var bon: bool = i == _attendu and int(rd.a_bord[2]) == _place and rd.a_bord[0] == _lg
		_ecarts.append(t.dernier_z - t.z_assise())
		if not bon:
			_rates += 1
		print("  cycle %2d : place %d (voulue %d), siège %d (annoncé %d), %.1f s, contact à %+.2f m du point prévu, siège à %+.2f m de la ligne, vitesse relative %.2f m/s, siège freiné de %.2f m/s, %.0f J" % [_n + 1, int(rd.a_bord[2]), _place, i, _attendu, _t - _duree, t.dernier_z - t.z_assise(), -_signe(t.distance_siege(i)), t.dernier_choc[0] if not t.dernier_choc.is_empty() else -1.0, t.dernier_choc[1] if not t.dernier_choc.is_empty() else -1.0, t.dernier_choc[2] if not t.dernier_choc.is_empty() else -1.0])
		_suivant(rd)
	elif _t > 60.0:
		_rates += 1
		print("  cycle %2d : pas assis en 60 s, skieur à z %.2f (portillons %.2f, bande %.2f à %.2f), phase %d" % [_n + 1, pl.z, t.z_portes, t.z_debut, t.z_fin, _phase])
		_suivant(rd)


func _signe(d: float) -> float:
	return d if d < _lg.longueur_boucle * 0.5 else d - _lg.longueur_boucle


func _suivant(rd: RemonteesDomaine) -> void:
	_n += 1
	if _n < _cycles:
		rd.quitter()
		_poser(rd)
		return
	var pire: float = 0.0
	for e in _ecarts:
		pire = maxf(pire, absf(float(e)))
	_verif("%d embarquements du joueur : siège annoncé, bonne place" % _cycles, _rates == 0 and _ecarts.size() == _cycles and _places_vues.size() == _lg.tapis.places, "%d manqués, %d places essayées" % [_rates, _places_vues.size()])
	_verif("joueur : contact près du point prévu", pire < 0.6, "écart au plus %.2f m" % pire)
	_verif("joueur : aucun siège ne le traverse", _vus == 0, "%d images" % _vus)
	_verif("joueur : aucun bras ne le touche", _bras_min >= DEMI_CORPS, "au plus près %.2f m" % _bras_min)
	_etape = 12
	_t = 0.0


# --- 3. sons ----------------------------------------------------------------------------------------------------------------

func _sons(rd: RemonteesDomaine) -> void:
	# (resté à bord du dernier siège : les galets de sortie doivent partir)
	var galets: Array = SonsTapisTsf.journal.filter(func(e: Array) -> bool: return e[1] == "tsft_galets")
	if galets.is_empty() and _t < 40.0:
		return
	var so: SonsRemontees = rd.sons
	_verif("à bord : galets joués à la sortie de la gare", galets.size() == 1, "%.1f s après l'assise" % _t)
	var ouvre: int = TapisTsf.journal.filter(func(e: Array) -> bool: return e[1] == "ouvre").size()
	var ferme: int = TapisTsf.journal.filter(func(e: Array) -> bool: return e[1] == "ferme").size()
	var s_o: int = SonsTapisTsf.journal.filter(func(e: Array) -> bool: return e[1] == "tsft_portillon_ouvre").size()
	var s_f: int = SonsTapisTsf.journal.filter(func(e: Array) -> bool: return e[1] == "tsft_portillon_ferme").size()
	_verif("un son par ouverture et par fermeture réelles", ouvre > 5 and absi(ouvre - s_o) <= 1 and absi(ferme - s_f) <= 1, "%d ouvertures, %d sons ; %d fermetures, %d sons" % [ouvre, s_o, ferme, s_f])
	for e in so._gares:
		if e[1] == _lg:
			print("  gare : prise %s, %.1f dB, hauteur %.2f à %.2f du régime" % ["tsft_gare" if e[0].stream == so._sons["tsft_gare"] else "autre", e[0].volume_db, e[0].pitch_scale, _lg.regime()])
			_verif("ambiance du pied : prise du tapis, hauteur proportionnelle à la vitesse", e[0].stream == so._sons["tsft_gare"] and absf(e[0].pitch_scale - clampf(_lg.regime(), 0.15, 1.1)) < 0.02)
	_fin()


# --- ligne sans tapis --------------------------------------------------------------------------------------------------------

var _ref: float = 99.0
var _ec_max: float = 0.0
var _nb_ouv: int = 0
var _pas: int = 0
var _x_prec: Dictionary = {}


func _sans_tapis() -> void:
	# règle d'avant, refaite ici : ouverture à la fin du demi-tour d'un siège, 0,3 s d'attente, 0,5 s, refermé à 3,5 s
	var pg: Array = []
	for e in _lg._portillons_gares:
		if e[0]:
			pg = e
	if _pas == 0:
		_verif("ligne sans tapis : bornes, vantaux et tapis peint d'avant", not pg.is_empty() and (pg[1] as Array).size() == _lg.places_vehicule() and _lg.find_child("Tapis", true, false) != null and _lg.find_child("TapisTsf", true, false) == null)
	_pas += 1
	var tt: float = float(pg[3])
	if tt < _ref:
		_nb_ouv += 1
	_ref = tt
	var att: float = clampf(minf((tt - 0.3) / 0.5, (3.5 - tt) / 0.5), 0.0, 1.0)
	var v: Node3D = pg[1][0]
	_ec_max = maxf(_ec_max, absf(v.rotation.y - 1.45 * att * float(v.get_meta("sens"))))
	if _pas < 3600:
		return
	_verif("ligne sans tapis : ouverture par la règle d'avant", _ec_max < 0.001 and _nb_ouv > 5, "%d ouvertures en 60 s, écart %.4f rad" % [_nb_ouv, _ec_max])
	_fin()
