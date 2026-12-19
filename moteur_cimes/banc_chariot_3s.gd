extends SceneTree
## Banc du chariot du 3S (chantier « mécanismes réels », étape 5) : une ligne courte de 3S (600 m à 25 %, trois
## pylônes) en marche, arrêt normal, reprise, arrêt d'urgence, reprise. À chaque image, pour chaque véhicule posé :
##   galets − porteur : axe de chaque galet au-dessus de l'axe du porteur dessiné (ou du rail de gare), moins (rayon de
##     roulement du galet + rayon du porteur) ; relevé en ligne, à moins de 10 m d'un pylône et en gare ;
##   balanciers : angle de chaque demi-chariot par rapport au corps du chariot (en ligne, au pylône, en gare) ;
##   galets d'ouverture des pinces (modèle) : le dessus du galet contre le dessous du rail d'ouverture ;
##   mors : rien sous la génératrice basse du tracteur au droit du câble.
## Captures en gros plan (avec --captures=DOSSIER, sous xvfb, opengl3) : chariot sur les porteurs en ligne, galets sur
## le porteur (de côté, à hauteur d'axe), pince,
## passage d'un pylône, demi-tour en gare aval, flanc des portes à quai.
##   godot [--headless] --fixed-fps 60 --path moteur -s cimes/banc_chariot_3s.gd -- [--captures=DOSSIER] [--sans-modeles]
##   contact galet ↔ porteur DESSINÉ (critère des bancs bench_galets_3s du simulateur jumeau) : en ligne (pylônes
##     compris), perpendiculairement au porteur dessiné (y_porteur_dessine : sommets creusés par le nuanceur), axe
##     du galet à R_GALET_CHARIOT + 0,0285 m ; à vide (occupation nulle, 0 à 100 s) puis sous charge (heure de
##     pointe, de 135 s — régime revenu à 1 après la reprise d'urgence — à 170 s) ; seuil 2 cm.
## Rotation des galets : angle tourné d'un galet contre l'avance du véhicule (ds / R), à 5 % près.
## Code de sortie 1 si le contact au porteur dessiné dépasse 2 cm, si un galet quitte son porteur de plus de 8 cm (ou s'y enfonce : le porteur dessiné, sommets tous
## les 4 m creusés sous les cabines, s'écarte de ±5 cm du chariot, relevé du 17/12/2026), ou si un galet d'ouverture
## s'écarte du rail de plus de 5 mm.

var _ll: LigneRemontee = null
var _f: int = 0
var _pret: int = -1
var _cap: String = ""
var _cam: Camera3D = null
var _faites: Dictionary = {}
var _vise: Array = []              # [nom, véhicule, décalage caméra (repère Pince), point visé (repère Pince), image de prise]
var _ecarts: Dictionary = {"ligne": [1e9, -1e9], "pylone": [1e9, -1e9], "gare": [1e9, -1e9]}
var _angles: Dictionary = {"ligne": 0.0, "pylone": 0.0, "gare": 0.0}
var _rail: Array = [0.0, 0]
var _phase: String = "marche"
var _pyl: Array = []
var _contact: Dictionary = {"vide": [0.0, 0, 0.0], "charge": [0.0, 0, 0.0]}   # [pire, relevés, pire au pylône]
var _c3: GDScript = null           # Chariot3S (absent d'une copie antérieure à l'étape 5)
var _rot: Array = [0.0, 0.0, null, Basis(), 0.0, 0]   # rotation des galets : [Σ|dθ|, Σ ds/R, véhicule, base, s, relevés]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="):
			_cap = a.trim_prefix("--captures=")
			DirAccess.make_dir_recursive_absolute(_cap)
	Modeles3D.sans_modeles = "--sans-modeles" in OS.get_cmdline_user_args()
	OccupationRemontees.heure_forcee = 5.0          # (à vide : remontées fermées, occupation nulle)
	if ResourceLoader.exists("res://scripts/chariot_3s.gd"):
		_c3 = load("res://scripts/chariot_3s.gd")
	var racine: Node3D = Node3D.new()
	get_root().add_child(racine)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.70, 0.90)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.environment.ambient_light_energy = 0.7
	racine.add_child(env)
	var soleil: DirectionalLight3D = DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-42.0, 55.0, 0.0)
	soleil.light_energy = 1.3
	racine.add_child(soleil)
	var ll: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
	ll.profil = prof
	ll.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
	ll.famille = "cabine_3s"
	ll.voie = 10.0
	ll.vitesse = 7.0
	ll.espacement = 45.0
	ll.sens_droite = true
	ll.nom_ligne = "Banc"
	ll.diametre_cable = 52.0
	racine.add_child(ll)
	ll.construire()
	_ll = ll
	_pyl = [150.0, 300.0, 450.0]
	_cam = Camera3D.new()
	racine.add_child(_cam)
	_cam.far = 2000.0
	_cam.fov = 40.0
	_cam.near = 0.03
	_cam.make_current()
	# (rendu seulement autour des prises de vue : en rendu logiciel, chaque image coûte)
	RenderingServer.render_loop_enabled = false
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _pret < 0:
		if _ll._vehicules.size() > 0 and _f > 60 and _ll.vitesse_reelle > 0.5 * _ll.vitesse:
			_pret = _f
			print("BANC chariot 3S : %d véhicules, modèle du chariot %s" % [_ll._vehicules.size(), "oui" if Modeles3D.existe("chariot_3s") else "non (dessin)"])
		return
	var t: int = _f - _pret
	# marche, arrêt normal, reprise, arrêt d'urgence, reprise (même enchaînement que banc_pinces)
	if t == 60 * 40:
		_phase = "arret"
		_ll.arreter()
	elif t == 60 * 52:
		_phase = "reprise"
		_ll.demarrer()
	elif t == 60 * 67:
		_phase = "urgence"
		print("  ARRÊT D'URGENCE à %.2f m/s" % _ll.vitesse_reelle)
		_ll.arret_urgence()
	elif t == 60 * 77:
		_phase = "reprise2"
		_ll.rearmer()
		_ll.demarrer()
	elif t % (60 * 10) == 0:
		print("  t %d s : état %s, régime %.2f, %.2f m/s, phase %s" % [t / 60, _ll.etat, _ll.regime(), _ll.vitesse_reelle, _phase])
	if t == 60 * 135:
		_phase = "charge"
		OccupationRemontees.heure_forcee = 10.25    # (pointe du matin : cabines montantes presque pleines)
		_ll._occ_t = 1e6
		_ll._pax_veh.clear()
	_mesurer()
	if _cap != "":
		_captures(t)
	if t >= 60 * 170 and (_cap == "" or _faites.size() >= 9 or t > 60 * 200):
		_bilan()


## s du câble le plus proche d'un point (deux pas de Newton depuis s0).
func _s_de(p: Vector3, s0: float) -> float:
	var s: float = s0
	for _k in range(3):
		var a: Vector3 = _ll.point(s)[0]
		var b: Vector3 = _ll.point(s + 0.25)[0]
		var tg: Vector3 = (b - a) / 0.25
		var d: Vector3 = p - a
		d.y = 0.0
		tg.y = 0.0
		if tg.length_squared() < 1e-6:
			break
		s += d.dot(tg) / tg.length_squared()
	return s


func _cle(s: float) -> String:
	var z: Array = _ll.zone(s)
	if z[0] != "ligne":
		return "gare"
	var d: float = -(_ll.point(s)[0] as Vector3).z
	for dp in _pyl:
		if absf(d - float(dp)) < 10.0:
			return "pylone"
	return "ligne"


func _mesurer() -> void:
	for i in range(_ll._vehicules.size()):
		var v: VehiculeRemontee = _ll._vehicules[i][0]
		if not v.visible or v._pince == null:
			continue
		var s0: float = _ll.s_pose(i)
		var cle: String = _cle(s0)
		var inv_c: Basis = v._pince.global_transform.basis.orthonormalized().inverse()
		# rotation d'un galet (repère de son demi-chariot) contre l'avance du véhicule : dθ = ds / R attendu
		if not v._galets_roul.is_empty() and (_rot[2] == null or _rot[2] == v):
			var gr: Node3D = v._galets_roul[0]
			var bg: Basis = gr.transform.basis.orthonormalized()
			if _rot[2] == v:
				var dsr: float = absf(s0 - float(_rot[4]))
				if dsr > 0.001 and dsr < 0.5 and cle == "ligne":
					var q: Basis = (_rot[3] as Basis).inverse() * bg
					_rot[0] = float(_rot[0]) + absf(atan2(q.y.z, q.y.y))
					_rot[1] = float(_rot[1]) + dsr / float(gr.get_meta("r", VehiculeRemontee.R_GALET_CHARIOT))
					_rot[5] = int(_rot[5]) + 1
			_rot[2] = v
			_rot[3] = bg
			_rot[4] = s0
		for dc in v._demi_chariots:
			var bd: Basis = inv_c * (dc as Node3D).global_transform.basis.orthonormalized()
			_angles[cle] = maxf(_angles[cle], absf(bd.get_euler().x))
		for g in v._galets_roul:
			var c: Vector3 = (g as Node3D).global_position
			var sg: float = _s_de(c, s0)
			var y_p: float = (_ll.point_porteur(sg) as Vector3).y
			var e: float = c.y - y_p - (float(g.get_meta("r", VehiculeRemontee.R_GALET_CHARIOT)) + 0.0285)
			var k: String = _cle(sg)
			_ecarts[k][0] = minf(_ecarts[k][0], e)
			_ecarts[k][1] = maxf(_ecarts[k][1], e)
		# contact au porteur dessiné (bench_galets_3s_3d du jumeau), en ligne
		if String(_ll.zone(s0)[0]) == "ligne" and _ll.regime() > 0.99 and _ll.etat == "marche":
			var ph: String = "charge" if _phase == "charge" else "vide"
			var xm: float = signf(_ll._x_brin(true))
			for g2 in v._galets_roul:
				var q: Vector3 = _ll.to_local((g2 as Node3D).global_position)
				var dq: float = -q.z
				var mt: bool = signf(q.x) == xm
				var yd: float = _ll.y_porteur_dessine(dq, mt)
				var pente: float = (_ll.y_porteur_dessine(dq - 0.05, mt) - _ll.y_porteur_dessine(dq + 0.05, mt)) / 0.1
				var ec2: float = absf((q.y - yd) * cos(atan(pente)) - (VehiculeRemontee.R_GALET_CHARIOT + 0.0285))
				_contact[ph][0] = maxf(_contact[ph][0], ec2)
				_contact[ph][1] += 1
				if cle == "pylone":
					_contact[ph][2] = maxf(_contact[ph][2], ec2)
		# galets d'ouverture : écart des galets blancs au rail de commande, à la consigne de la place en gare
		var p3: Array = v.get("_pieces_3s") if v.get("_pieces_3s") != null else []
		if p3.size() >= 4 and cle == "gare" and _c3 != null:
			var z: Array = _ll.zone(s0)
			var ouv: float = _ll.ouverture_pince(clampf(z[1], 0.0, z[2]), z[2])
			var x_bout: float = minf(z[1], z[2] - z[1])
			if x_bout > -0.8 and x_bout < LigneRemontee.L_OUVERTURE + LigneRemontee.L_REFERMETURE + 0.4:
				# (les deux galets blancs de chaque levier au contact du rail, Chariot3S.ecart_rail)
				var ec: float = 0.0
				for k3 in range(0, p3.size() - 1, 2):
					ec = maxf(ec, _c3.ecart_rail([p3[k3], p3[k3 + 1], k3 / 2], ouv))
				_rail[0] = maxf(_rail[0], ec)
				_rail[1] += 1


func _captures(t: int) -> void:
	if not _vise.is_empty():
		var v: VehiculeRemontee = _vise[1]
		var x: Transform3D = v._pince.global_transform.orthonormalized()
		var cible: Vector3 = x * (_vise[3] as Vector3)
		_cam.look_at_from_position(x * (_vise[2] as Vector3), cible, x.basis.y)
		RenderingServer.render_loop_enabled = true
		if _f >= int(_vise[4]):
			var nom: String = _vise[0]
			get_root().get_texture().get_image().save_png(_cap.path_join(nom + ".png"))
			print("CAPTURE %s (%s)" % [nom, _cap.path_join(nom + ".png")])
			if nom == "portes":
				_sous_portes(_vise[1])
			_faites[nom] = true
			_vise = []
			RenderingServer.render_loop_enabled = false
		return
	if t < 60 * 8:
		return
	for i in range(_ll._vehicules.size()):
		var v2: VehiculeRemontee = _ll._vehicules[i][0]
		if not v2.visible or v2._pince == null:
			continue
		var s: float = _ll.s_pose(i)
		var z: Array = _ll.zone(s)
		var p: Vector3 = _ll.point(s)[0]
		var d: float = -p.z
		var montee: bool = signf(p.x) == signf(_ll._x_brin(true))
		var choix: Array = []
		if not _faites.has("chariot") and z[0] == "ligne" and absf(d - 225.0) < 3.0 and montee:
			choix = ["chariot", Vector3(2.4, 0.9, -2.6), Vector3(0, 0.1, 0)]
		elif not _faites.has("galets") and z[0] == "ligne" and absf(d - 262.0) < 3.0 and montee:
			choix = ["galets", Vector3(2.6, 0.12, -0.9), Vector3(0.40, 0.12, -0.80)]
		elif not _faites.has("pince") and z[0] == "ligne" and absf(d - 375.0) < 3.0 and montee:
			choix = ["pince", Vector3(-1.9, -0.35, -1.0), Vector3(-0.4, 0.0, 0)]
		elif not _faites.has("pylone") and z[0] == "ligne" and absf(d - 300.0) < 0.6 and montee:
			choix = ["pylone", Vector3(4.5, 0.6, -0.4), Vector3(0, 0.0, 0)]
		elif not _faites.has("pylone_dessous") and z[0] == "ligne" and absf(d - 150.0) < 0.6 and montee:
			choix = ["pylone_dessous", Vector3(-3.4, 0.9, -2.2), Vector3(0, -0.1, 0)]
		elif not _faites.has("cible_ligne") and z[0] == "ligne" and absf(d - 340.0) < 3.0 and montee:
			# (angle de la vue du modèle : côté des leviers, de haut)
			choix = ["cible_ligne", Vector3(-2.3, 1.1, -1.4), Vector3(-0.45, -0.15, 0)]
		elif not _faites.has("cible_gare") and z[0] == "gare_aval" and float(v2._etat_anim[0]) > 0.95:
			choix = ["cible_gare", Vector3(-2.3, 1.1, -1.4), Vector3(-0.45, -0.15, 0)]
		elif not _faites.has("demi_tour") and z[0] == "gare_aval" and absf(p.x) < 0.6:
			choix = ["demi_tour", Vector3(1.9, 0.8, 2.4), Vector3(0, 0.0, 0)]
		elif not _faites.has("portes") and z[0] == "gare_aval" and float(v2._etat_anim[3]) > 0.9:
			choix = ["portes", Vector3(3.3, -3.5, 1.9), Vector3(1.4, -4.4, 0)]
		if not choix.is_empty():
			_vise = [choix[0], v2, choix[1], choix[2], _f + 4]
			return


func _bilan() -> void:
	var code: int = 0
	for k in ["ligne", "pylone", "gare"]:
		var e: Array = _ecarts[k]
		print("GALETS %s : écart à l'axe du porteur %+.4f … %+.4f m ; demi-chariot / corps %.2f°" % [k, e[0], e[1], rad_to_deg(_angles[k])])
		if e[0] < 1e8 and (e[0] < -0.08 or e[1] > 0.08):
			code = 1
	for ph in ["vide", "charge"]:
		var c: Array = _contact[ph]
		print("CONTACT %s : galets ↔ porteur dessiné %.4f m au pire (%.4f au pylône, %d relevés, seuil 0,02)" % [ph, c[0], c[2], c[1]])
		if c[1] < 100 or c[0] > 0.02:
			code = 1
	var rapport: float = float(_rot[0]) / maxf(float(_rot[1]), 1e-6)
	print("ROTATION des galets : %.1f rad tournés pour %.1f rad attendus (ds/R, R %.4f m), rapport %.3f, %d relevés" % [_rot[0],
		_rot[1], VehiculeRemontee.R_GALET_CHARIOT, rapport, _rot[5]])
	if int(_rot[5]) < 100 or absf(rapport - 1.0) > 0.05:
		code = 1
	if _rail[1] > 0:
		print("GALETS D'OUVERTURE : écart au rail max %.4f m (%d mesures)" % [_rail[0], _rail[1]])
		if _rail[0] > 0.005:
			code = 1
	print("CAPTURES ", _faites.keys())
	print("BANC chariot 3S %s" % ("OK" if code == 0 else "ECHEC"))
	quit(code)


## Pièces sous les portes (côté x+ de la caisse, du bas des vantaux à 0,4 m plus bas) : nom, boîte (repère du véhicule).
func _sous_portes(v: VehiculeRemontee) -> void:
	var inv: Transform3D = v.global_transform.affine_inverse()
	var y_bas: float = -VehiculeRemontee.H_SUSP_3S - 0.08 - 2.30
	var zone_p: AABB = AABB(Vector3(1.05, y_bas - 0.45, -1.0), Vector3(0.8, 0.75, 2.0))
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var b: AABB = (inv * m.global_transform) * m.mesh.get_aabb()
		if b.intersects(zone_p):
			print("SOUS_PORTES %s %s tri≈%d" % [v.get_path_to(m), str(b), m.mesh.get_faces().size() / 3])
