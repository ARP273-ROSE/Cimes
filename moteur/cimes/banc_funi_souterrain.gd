## Funiculaire tout souterrain (FuniSouterrain, Zermatt – Sunnegga) : tracé, gares, galeries et rame, contrôlés et vus.
## Contrôles : roche au-dessus de la voie (≥ COUV_MINI), pente au plus 63 % ; plancher de chaque compartiment de la rame à
## quai au niveau de son palier d'escalier (à 6 cm près) ; sol sous les pieds (rayon vers le bas, couche du souterrain)
## le long du chemin du piéton : dehors devant la bouche aval, galerie, palier, paliers d'escalier, palier amont, galerie
## amont, dehors ; souterrain() vrai dedans, faux dehors ; rame éclairée dedans à toute heure (lumière du véhicule).
## Avec un DOSSIER, des captures : gare aval, rame en gare (dehors), dedans, tunnel, évitement, gare amont, bouches.
##   godot --path moteur -s cimes/banc_funi_souterrain.gd -- [DOSSIER] --mode=normal --depart=domaine \
##       --station=X.cimes --heure-jeu=2026-02-15T11:00 --meteo=beau [--images=N]
## Puis le joueur fait le trajet À PIED, sans jamais être reposé : de dehors devant la bouche aval à la galerie, au palier,
## à l'escalier, dans la rame à quai ; emporté en haut ; sorti sur l'escalier, palier amont, galerie amont, dehors
## (points atteints, jamais repêché, jamais bloqué) — captures par la caméra du jeu. Salle des machines : poulies comptées,
## roche au-dessus, rotation mesurée contre le défilement du câble le long des rails, son de la machinerie au palier amont.
## --sans-marche, --sans-vues : une partie seulement.
## Sortie : « FUNI_SOUT … » par contrôle, puis BANC_FUNI_SOUTERRAIN OK / ECHEC.
extends SceneTree

const COUV_MINI: float = 4.0

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _dossier: String = ""
var _images: int = 40
var _lg: FuniSouterrain = null
var _cam: Camera3D = null
var _etape: String = "attente"
var _vues: Array = []
var _vue: Array = []
var _f_vue: int = 0
var _debut: int = 0
var _attente_veh: int = 0
var _pts: Array = []                # marche : [nom, point (monde), attente]
var _k: int = 0
var _t: float = 0.0
var _d_min: float = INF
var _repeches: int = 0
var _i_veh: int = -1
var _rot: float = 0.0               # machinerie : rotation cumulée de la poulie motrice (rad) et câble défilé (m)
var _cable: float = 0.0
var _x_prec: Vector3 = Vector3.ZERO
var _s_prec: float = NAN
var _hors_caisse: int = 0
var _v_max: float = 0.0
var _f_photo: int = -1
var _nom_photo: String = ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dossier = a
		elif a.begins_with("--images="):
			_images = maxi(8, int(a.trim_prefix("--images=")))
	if _dossier != "":
		DirAccess.make_dir_recursive_absolute(_dossier)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam != null and is_instance_valid(_cam) and not _vue.is_empty():
			_poser()
			if not _cam.current:
				_cam.make_current())
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("FUNI_SOUT %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_FUNI_SOUTERRAIN " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


## Point du repère de la ligne → monde.
func _m(x: float, y: float, d: float) -> Vector3:
	return _lg.global_transform * Vector3(x, y, -d)


func _poser() -> void:
	var lg: FuniSouterrain = _lg
	var p: Vector3
	var c: Vector3
	match String(_vue[0]):
		"gare_aval":
			p = _m(-2.6, lg._y_pal[0] + 1.7, -5.0)
			c = _m(0.0, lg.y_voie(14.0) + 2.0, 14.0)
		"rame_aval":
			p = _m(2.6, VehiculeFunival.y_plancher_monde(lg, 20.0) + 1.6, 22.0)
			c = _m(0.0, lg.y_voie(6.0) + 1.6, 6.0)
		"dedans":
			var v: Node3D = lg._vehicules[int(_vue[1])][0]
			p = v.to_global(Vector3(0.3, VehiculeFunival.y_plancher(4.0) + 1.6, 4.0))
			c = v.to_global(Vector3(-0.2, VehiculeFunival.y_plancher(-6.0) + 1.3, -8.0))
		"tunnel":
			var dv: float = float(lg._vehicules[0][1])
			var d0: float = clampf(dv + 45.0, 60.0, lg.longueur_h() - 60.0)
			p = _m(-0.9, lg.y_voie(d0) + 2.2, d0)
			c = _m(0.0, lg.y_voie(dv) + 1.8, dv)
		"evitement":
			# (du haut de l'évitement, au-dessus de l'entrevoie : les deux voies qui s'écartent puis se rejoignent vers l'aval)
			var ce: float = lg.centre_evitement()
			p = _m(0.0, lg.y_voie(ce + 30.0) + 3.4, ce + 30.0)
			c = _m(0.0, lg.y_voie(ce - 30.0) + 0.3, ce - 30.0)
		"gare_amont":
			var L: float = lg.longueur_h()
			p = _m(-2.6, lg._y_pal[1] + 1.7, L + 4.0)
			c = _m(0.0, lg.y_voie(L - 22.0) + 1.0, L - 22.0)
		"palier_amont":
			var L2: float = lg.longueur_h()
			p = _m(-2.7, lg._y_pal[1] + 1.7, L2 - 4.0)
			c = _m(0.6, lg._y_pal[1] + 0.5, L2 + 4.0)
		"machines_fosse":
			var L3: float = lg.longueur_h()
			p = _m(-1.9, lg._y_pal[1] + 1.75, L3 + 2.0)
			c = _m(0.4, lg.y_voie(L3) - 2.5, L3 + 3.9)
		"machines_baie":
			var L4: float = lg.longueur_h()
			p = _m(1.2, lg._y_pal[1] + 1.7, L4 + 5.6)
			c = _m(-1.2, lg.y_voie(L4) - 6.5, L4 + 9.8)
		"machines_salle":
			var L5: float = lg.longueur_h()
			var et: Array = lg.etendue_machinerie()
			p = _m(-float(et[0]) + 0.8, lg.y_voie(L5) - 7.2 + 3.2, float(et[2]) - 0.8)
			c = _m(1.0, lg.y_voie(L5) - 7.2 + 2.0, L5 + 4.0)
		"bouche_aval", "bouche_amont":
			var gl: Array = lg._gal[0 if String(_vue[0]) == "bouche_aval" else 1]
			var xg: Transform3D = lg._xf_galerie(gl)
			var l: float = gl[2]
			var lb: float = gl[4]
			p = lg.global_transform * (xg * Vector3(5.0, 4.5, -(l + 10.0)))
			c = lg.global_transform * (xg * Vector3(0.0, 1.8, -lb))
	_cam.fov = 60.0 if not (String(_vue[0]) in ["dedans", "machines_fosse", "machines_baie", "machines_salle"]) else 75.0
	_cam.look_at_from_position(p, c, Vector3.UP)


func _capture(nom: String) -> void:
	if _dossier == "":
		return
	var fichier: String = "%s/%s.png" % [_dossier, nom]
	var err: int = get_root().get_texture().get_image().save_png(fichier)
	print("FUNI_SOUT image %s (erreur %d)" % [fichier, err])


## Sol sous le point (monde) : rayon vers le bas sur les collisions du souterrain et du décor ; NAN sans rien.
func _sol_sous(p: Vector3, masque: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -6.0, 0), masque)
	var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return float((r["position"] as Vector3).y) if not r.is_empty() else NAN


func _controles() -> void:
	var lg: FuniSouterrain = _lg
	var L: float = lg.longueur_h()
	# même exploitation que le Funival : pupitre et commandes du groupe « funival », ses pannes, ses prises de son
	var grp: String = ExploitationRemontee.groupe_de(lg)
	_verif("groupe d'exploitation du Funival", grp == "funival", grp)
	_verif("pannes du Funival", PannesRemontees.du_groupe(grp).size() == PannesRemontees.du_groupe("funival").size()
			and PannesRemontees.du_groupe(grp).size() > 0, "%d pannes" % PannesRemontees.du_groupe(grp).size())
	_verif("prises de son du funiculaire", lg.famille == "cabine_funi", lg.famille)
	_verif("rails raccordés à la gare amont", absf(lg.y_voie(lg.longueur_h()) - (lg._y_amont - lg.prof_amont)) < 0.5,
		"%.1f m pour %.1f m" % [lg.y_voie(lg.longueur_h()), lg._y_amont - lg.prof_amont])
	_verif("roche au-dessus de la voie", lg.couverture_min >= COUV_MINI, "%.1f m au plus juste, à %.0f m" % [lg.couverture_min, lg.d_couverture_min])
	_verif("pente au plus 63 %", lg.pente_maxi_voie <= FuniSouterrain.PENTE_MAXI + 0.001, "%.1f %%" % (lg.pente_maxi_voie * 100.0))
	print("FUNI_SOUT voie : rails %.1f → %.1f m, longueur le long des rails %.0f m, évitement à %.0f m (plan), galeries %.0f et %.0f m" % [
		lg.y_voie(0.0), lg.y_voie(L), lg.s_de_d(L), lg.centre_evitement(), lg._gal[0][2], lg._gal[1][2]])
	# chemin du piéton : rayons vers le bas (couches du souterrain), au sol attendu à 0,15 m près
	var msq: int = Funival.COUCHE_SOUTERRAIN | CollisionsJeu.COUCHE_DECOR
	var pts: Array = []
	for k in range(2):
		var gl: Array = lg._gal[k]
		var xg: Transform3D = lg._xf_galerie(gl)
		var l: float = gl[2]
		var lb: float = gl[4]
		for e in [1.0, lb * 0.5, lb - 1.0, (lb + l) * 0.5, l - 1.0]:
			pts.append(["galerie %d à %.0f m" % [k, e], lg.global_transform * (xg * Vector3(0.0, 0.0, -e)), lg.y_sol_galerie(gl, e)])
	pts.append(["palier aval", _m(-2.0, 0.0, -3.0), lg._y_pal[0]])
	pts.append(["palier amont", _m(2.0, 0.0, L + 3.0), lg._y_pal[1]])
	for aval in [true, false]:
		for sx in [-1.0, 1.0]:
			for b in lg._gradins_s(sx, aval, false):
				var t: Vector3 = b[0]
				var c: Vector3 = b[1]
				if t.z > 1.0:          # paliers
					pts.append(["palier d'escalier %s %s d=%.0f" % ["aval" if aval else "amont", "gauche" if sx < 0.0 else "droite", -c.z],
						lg.global_transform * Vector3(c.x, 0.0, c.z), c.y + t.y * 0.5])
	var mauvais: Array = []
	for e2 in pts:
		var pm: Vector3 = e2[1]
		var y_att: float = (lg.global_transform * Vector3(0, float(e2[2]), 0)).y
		var y: float = _sol_sous(Vector3(pm.x, y_att, pm.z), msq)
		if is_nan(y) or absf(y - y_att) > 0.15:
			mauvais.append("%s : %s (attendu %.2f)" % [e2[0], "rien" if is_nan(y) else "%.2f" % y, y_att])
	_verif("sol sous le chemin du piéton (%d points)" % pts.size(), mauvais.is_empty(), "; ".join(mauvais.slice(0, 6)))
	# souterrain dedans, pas dehors
	var dedans: Array = [_m(0.0, lg.y_voie(L * 0.5) + 1.5, L * 0.5), _m(-2.5, lg._y_pal[0] + 1.0, -3.0), _m(2.0, lg._y_pal[1] + 1.0, L + 3.0)]
	var dehors: Array = [lg.depose_a_pied() + Vector3(0, 1.0, 0)]
	var ok_s: bool = true
	for q in dedans:
		ok_s = ok_s and lg.souterrain(q) and lg.souterrain_corps(q)
	for q2 in dehors:
		ok_s = ok_s and not lg.souterrain_corps(q2)
	_verif("souterrain() dedans, pas dehors devant la bouche", ok_s)


func _planchers() -> void:
	var lg: FuniSouterrain = _lg
	var ecarts: Array = []
	var pire: float = 0.0
	for i in range(2):
		var zone: String = lg.zone_vehicule(i)
		if zone == "ligne":
			continue
		var aval: bool = zone == "gare_aval"
		var v: Node3D = lg._vehicules[i][0]
		for sx in [-1.0, 1.0]:
			var pal: Array = []
			for b in lg._gradins_s(sx, aval, false):
				if (b[0] as Vector3).z > 1.0:
					pal.append(b)
			for k in range(mini(pal.size(), VehiculeFunival.N_COMP)):
				var zc: float = VehiculeFunival.z_comp(k)
				var pv: Vector3 = lg.global_transform.affine_inverse() * v.to_global(Vector3(0, VehiculeFunival.y_plancher(zc), zc))
				var c: Vector3 = pal[k][1]
				var y_p: float = c.y + (pal[k][0] as Vector3).y * 0.5
				var e: float = pv.y - y_p
				pire = maxf(pire, absf(e))
				if absf(e) > 0.06:
					ecarts.append("%s %d %+.2f" % [zone, k, e])
	_verif("planchers de la rame à quai au niveau des paliers", ecarts.is_empty(), "écart maxi %.3f m %s" % [pire, ", ".join(ecarts.slice(0, 6))])


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() > 900000:
			_verif("station chargée", false, "relief pas prêt")
			_fin()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 3600 and (_main.remontees == null or not _main.remontees.pret):
			_verif("remontées posées", false, "rien après une minute de jeu")
			_fin()
		return
	match _etape:
		"attente":
			for e in _main.remontees.lignes:
				if e[0] is FuniSouterrain:
					_lg = e[0]
			if _lg == null:
				_verif("funiculaire souterrain dans la station", false, "aucune ligne FuniSouterrain")
				_fin()
				return
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_etape = "construction"
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule:
				_controles()
				_cam = Camera3D.new()
				_cam.near = 0.05
				_cam.far = 250000.0
				get_root().add_child(_cam)
				_machinerie()
				_vues = [["gare_aval"], ["rame_aval"], ["dedans", 0], ["gare_amont"], ["bouche_aval"], ["bouche_amont"], ["evitement"], ["tunnel"]]
				if _lg._machinerie_en_haut():
					_vues.append_array([["palier_amont"], ["machines_fosse"], ["machines_baie"], ["machines_salle"]])
				if "--sans-vues" in OS.get_cmdline_user_args():
					_vues = []
				_etape = "quai"
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("ligne construite", false, "pas prête après 900 s réelles")
				_fin()
		"quai":
			# une rame à quai en bas (portes ouvertes) : planchers, puis les vues
			var i0: int = -1
			for i in range(2):
				if _lg.zone_vehicule(i) == "gare_aval" and _lg._phase == "quai":
					i0 = i
			_attente_veh += 1
			if i0 >= 0 or _attente_veh > 60 * 300:
				if i0 >= 0:
					_planchers()
					for v in _vues:
						if String(v[0]) == "dedans":
							v[1] = i0
				else:
					_verif("rame à quai en gare aval", false, "pas en 300 s")
				_etape = "vues"
				_suivante()
		"vues":
			if _f - _f_vue >= _images:
				var nom: String = String(_vue[0])
				if nom == "dedans":
					var v2: Node3D = _lg._vehicules[int(_vue[1])][0]
					var lum: Array = []
					for o in v2.find_children("*", "Light3D", true, false):
						if (o as Light3D).visible and (o as Light3D).light_energy > 0.05 and not String(o.name).begins_with("Phare"):
							lum.append(o.name)
					print("FUNI_SOUT dedans : éclairage du jour %.2f, lieu %d, ambiante %.2f, lumières %s" % [float(_main.etat_jour.get("eclairage", 0.0)),
						int(_main.lieu_lumiere), _main._env.ambient_light_energy, lum])
					_verif("rame éclairée dedans (sous terre, à toute heure)", EclairagesNuit.lumieres_max() == 0 or not lum.is_empty(), str(lum))
				print("FUNI_SOUT vue %s : caméra sous la roche %s, souterrain %s" % [nom, _lg.sous_la_roche(_cam.global_position),
					_lg.souterrain(_cam.global_position)])
				_capture(nom)
				_suivante()
		"marche":
			_marche()
		"fin_marche":
			(_main.skieur as Node).set("entree", Vector2.ZERO)
			if _f_photo >= 0 and _f >= _f_photo:
				_capture(_nom_photo)
				_f_photo = -1
				_fin()


func _suivante() -> void:
	if _vues.is_empty():
		_vue = []
		if "--sans-marche" in OS.get_cmdline_user_args():
			_fin()
		else:
			_depart_marche()
		return
	_vue = _vues.pop_front()
	if String(_vue[0]) in ["bouche_aval", "bouche_amont", "tunnel", "evitement"]:
		_main.collisions.assurer_autour(_lg.global_transform.origin)
	_f_vue = _f


# --- salle des machines -----------------------------------------------------------------------------

func _machinerie() -> void:
	var lg: FuniSouterrain = _lg
	if not lg._machinerie_en_haut():
		print("FUNI_SOUT machinerie : aucune (réglage « machinerie » absent)")
		return
	var L: float = lg.longueur_h()
	_verif("salle des machines : six poulies (deux de déviation, quatre motrices)", lg._roues_mach.size() == 6, "%d" % lg._roues_mach.size())
	var et: Array = lg.etendue_machinerie()
	var haut: float = lg.y_voie(L) + FuniSouterrain.H_MUR + 0.65
	var couv: float = INF
	var x: float = -float(et[0])
	while x <= float(et[0]) + 0.01:
		var d: float = float(et[1])
		while d <= float(et[2]) + 0.01:
			couv = minf(couv, lg._sol(x, -d) - haut)
			d += 1.0
		x += 1.0
	_verif("salle des machines sous la roche", couv > 1.0, "%.1f m de roche au-dessus du plafond, au plus juste" % couv)
	# garde-corps de la fosse : un rayon horizontal à 0,6 m du palier, du couloir vers la fosse, doit s'y arrêter
	var y: float = lg._y_pal[1] + 0.6
	var touche: int = 0
	for sx in [-1.0, 1.0]:
		var a: Vector3 = _m(sx * (FuniSouterrain.FOSSE_MX + 1.0), y, L + 2.5)
		var b: Vector3 = _m(0.0, y, L + 2.5)
		var q := PhysicsRayQueryParameters3D.create(a, b, Funival.COUCHE_SOUTERRAIN | CollisionsJeu.COUCHE_DECOR)
		var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() and absf((r["position"] as Vector3).distance_to(a) - 1.0) < 0.2:
			touche += 1
	_verif("garde-corps de la fosse (collision des deux côtés)", touche == 2, "%d sur 2" % touche)


## Rotation de la poulie motrice (n° 1 : à 45°, brin entrant) contre le câble défilé le long des rails.
func _mesurer_machinerie() -> void:
	var lg: FuniSouterrain = _lg
	_v_max = maxf(_v_max, absf(lg._v))       # (aussi sans machinerie dessinée)
	if lg._roues_mach.size() < 2:
		return
	var nd: Node3D = lg._roues_mach[1][0]
	var xb: Vector3 = nd.transform.basis.x.normalized()
	var s: float = lg.s_de_d(lg._s)
	if not is_nan(_s_prec):
		_rot += xb.angle_to(_x_prec)
		_cable += absf(s - _s_prec)
	_x_prec = xb
	_s_prec = s


# --- le trajet à pied ---------------------------------------------------------------------------------

func _depart_marche() -> void:
	var lg: FuniSouterrain = _lg
	var L: float = lg.longueur_h()
	var sk: Node = _main.skieur
	var xs: float = -(VehiculeFunival.DEMI_LARGEUR + 0.05 + FuniSouterrain.LARG_ESC * 0.5)
	var kc: int = 4
	var ga: Array = lg._gal[0]
	var xa: Transform3D = lg.global_transform * lg._xf_galerie(ga)
	var dep: Vector3 = lg.depose_a_pied()
	_pts = [["dehors, devant la bouche aval", dep, ""]]
	_pts.append(["entrée de la tranchée aval", xa * Vector3(0, lg.y_sol_galerie(ga, float(ga[2]) - 1.0) - float((ga[0] as Vector3).y), -(float(ga[2]) - 1.0)), ""])
	_pts.append(["portail de la galerie aval", xa * Vector3(0, 0, -float(ga[4])), "photo"])
	_pts.append(["milieu de la galerie aval", xa * Vector3(0, 0, -float(ga[4]) * 0.5), "photo"])
	_pts.append(["palier aval", _m(0.0, lg._y_pal[0], -3.0), "photo"])
	_pts.append(["pied de l'escalier aval", _m(xs, lg._y_pal[0], -1.5), ""])
	for k in range(kc + 1):
		var pq: Vector2 = lg._plancher_quai(true, k)
		_pts.append(["palier d'escalier %d" % k, _m(xs, pq.y, pq.x), "photo" if k == kc else ""])
	var pk: Vector2 = lg._plancher_quai(true, kc)
	_pts.append(["dans la rame", _m(0.0, pk.y, pk.x), "rame_aval"])
	_pts.append(["en haut, dans la rame", Vector3.ZERO, "trajet"])
	# (la suite est posée à l'arrivée : _suite_amont)
	if _main.collisions != null:
		_main.collisions.assurer_autour(dep)
	sk.activer(dep + Vector3(0.0, 0.15, 0.0), 0.0)
	if sk.chausse:
		sk.basculer_ski()
	sk.support = null
	sk.refuge = dep
	sk.dernier_sol = dep
	sk.repeche.connect(func() -> void: _repeches += 1)
	sk.camera.make_current()
	_k = 1
	_t = 0.0
	_d_min = INF
	_etape = "marche"
	print("FUNI_SOUT marche : départ %s, %d points jusqu'à la rame ; galerie aval de %.0f m, amont de %.0f m, dénivelé des rails %.0f m" % [
		str(dep.round()), _pts.size(), float(ga[2]), float(lg._gal[1][2]), lg.y_voie(L) - lg.y_voie(0.0)])


func _suite_amont() -> void:
	var lg: FuniSouterrain = _lg
	var L: float = lg.longueur_h()
	var sk: Node3D = _main.skieur
	var sg: float = signf(lg.sortie_amont) if absf(lg.sortie_amont) > 0.5 else 1.0
	var xs: float = sg * (VehiculeFunival.DEMI_LARGEUR + 0.05 + FuniSouterrain.LARG_ESC * 0.5)
	var loc: Vector3 = lg.global_transform.affine_inverse() * sk.global_position
	var d: float = -loc.z
	# palier d'escalier le plus proche du compartiment où l'on est
	var k0: int = 0
	for k in range(VehiculeFunival.N_COMP):
		if absf(lg._plancher_quai(false, k).x - d) < absf(lg._plancher_quai(false, k0).x - d):
			k0 = k
	var pq0: Vector2 = lg._plancher_quai(false, k0)
	_pts.append(["sorti sur l'escalier amont (palier %d)" % k0, _m(xs, pq0.y, pq0.x), "photo"])
	for k in range(k0 + 1, VehiculeFunival.N_COMP):
		var pq: Vector2 = lg._plancher_quai(false, k)
		_pts.append(["palier d'escalier amont %d" % k, _m(xs, pq.y, pq.x), ""])
	_pts.append(["palier amont, le long de la fosse des machines", _m(xs, lg._y_pal[1], L + 3.25), "photo_son"])
	_pts.append(["palier amont, au coin de la fosse", _m(xs, lg._y_pal[1], L + 5.4), ""])
	_pts.append(["palier amont, derrière la fosse, devant la baie", _m(0.0, lg._y_pal[1], L + 5.4), "photo"])
	_pts.append(["palier amont, de l'autre côté de la fosse", _m(-xs, lg._y_pal[1], L + 5.4), ""])
	_pts.append(["palier amont, retour au coin de la fosse", _m(xs, lg._y_pal[1], L + 5.4), ""])
	_pts.append(["palier amont, côté galerie", _m(xs, lg._y_pal[1], L + 3.25), ""])
	var gm: Array = lg._gal[1]
	var xg: Transform3D = lg.global_transform * lg._xf_galerie(gm)
	_pts.append(["entrée de la galerie amont", xg * Vector3(0, 0, -2.0), ""])
	_pts.append(["milieu de la galerie amont", xg * Vector3(0, 0, -float(gm[4]) * 0.5), "photo"])
	_pts.append(["portail de la galerie amont", xg * Vector3(0, 0, -float(gm[4])), "photo"])
	_pts.append(["dehors, au bout de la tranchée amont", xg * Vector3(0, lg.y_sol_galerie(gm, float(gm[2])) - float((gm[0] as Vector3).y), -(float(gm[2]) + 3.0)), "photo_fin"])


func _photo(nom: String) -> void:
	_nom_photo = nom
	_f_photo = _f + 12


func _marche() -> void:
	var lg: FuniSouterrain = _lg
	var sk: Node3D = _main.skieur
	_t += 1.0 / 60.0
	_mesurer_machinerie()
	if _f_photo >= 0:
		# (pause de quelques images, à l'arrêt, puis la capture par la caméra du jeu)
		sk.entree = Vector2.ZERO
		if _f >= _f_photo:
			_capture(_nom_photo)
			_f_photo = -1
			_t = 0.0
		return
	if _repeches > 0:
		_verif("marche : jamais repêché", false, "vers « %s », en %s" % [_pts[_k][0], str(lg.global_transform.affine_inverse() * sk.global_position)])
		_fin()
		return
	var e: Array = _pts[_k]
	var p: Vector3 = sk.global_position
	if String(e[2]) == "trajet":
		# à bord : on attend d'être emporté en haut, portes ouvertes
		sk.entree = Vector2.ZERO
		if lg._phase == "route":
			_hors_caisse += 0 if lg.skieur_dedans(p) else 1
		if _i_veh >= 0 and lg.zone_vehicule(_i_veh) == "gare_amont" and lg._phase == "quai" and lg.portes_ouvertes():
			var loc: Vector3 = (lg._vehicules[_i_veh][0] as Node3D).global_transform.affine_inverse() * p
			_verif("marche : emporté en haut dans la rame, sur son plancher", _hors_caisse == 0 and absf(loc.y - VehiculeFunival.y_plancher(loc.z)) < 0.4,
				"%.0f s, %d images hors caisse, %.2f m du plancher, vitesse maxi %.2f m/s (fiche %.2f)" % [_t, _hors_caisse, loc.y - VehiculeFunival.y_plancher(loc.z), _v_max, lg.vitesse])
			_verif("marche : vitesse de la fiche atteinte en ligne, jamais dépassée", _v_max > lg.vitesse - 0.05 and _v_max < lg.vitesse + 0.05, "%.2f m/s" % _v_max)
			if lg._roues_mach.size() >= 2:
				var cab_rot: float = _rot * Funival.R_MOT_MACH
				_verif("salle des machines : la poulie motrice tourne à la vitesse du câble (à 1 % près)", _cable > 100.0 and absf(cab_rot / _cable - 1.0) < 0.01,
					"%.1f tours, soit %.1f m de câble à la jante pour %.1f m défilés le long des rails" % [_rot / TAU, cab_rot, _cable])
			_suite_amont()
			_k += 1
			_t = 0.0
			_d_min = INF
		elif _t > 900.0:
			_verif("marche : arrivé en haut", false, "phase %s après 900 s" % lg._phase)
			_fin()
		return
	if String(e[2]) == "rame_aval" and _i_veh < 0:
		# au palier de l'escalier : on attend une rame à quai, portes ouvertes, qui reste encore assez longtemps
		sk.entree = Vector2.ZERO
		for i in range(2):
			if lg.zone_vehicule(i) == "gare_aval" and lg._phase == "quai" and lg.portes_ouvertes() and lg._t_quai > 14.0:
				_i_veh = i
				_t = 0.0
		if _i_veh < 0:
			if _t > 900.0:
				_verif("marche : une rame à quai en bas", false, "pas en 900 s")
				_fin()
			return
	var but: Vector3 = e[1]
	var plan: Vector2 = Vector2(but.x - p.x, but.z - p.z)
	if plan.length() < 0.45 and absf(p.y - but.y) < 1.2:
		sk.entree = Vector2.ZERO
		print("FUNI_SOUT marche : « %s » atteint (à %.2f m, hauteur %+.2f m) ; souterrain %s, sous la roche (caméra) %s" % [e[0], plan.length(), p.y - but.y,
			lg.souterrain_corps(p), lg.sous_la_roche(sk.camera.global_position)])
		if String(e[2]) == "photo_son":
			var son: String = ""
			var sons: SonsRemontees = _main.remontees.sons
			for g in sons._gares:
				if g[1] == lg and (g[0] as AudioStreamPlayer3D).stream == sons._sons["funi_machines_pleine"]:
					son = "funi_machines_pleine"
			_verif("salle des machines : sa prise de son au palier amont (ventilation en plus)", son != "" and sons._repos.stream == sons._sons["funi_machines_repos"], son)
		if String(e[2]).begins_with("photo"):
			_photo("marche_%02d" % _k)
		_k += 1
		_t = 0.0
		_d_min = INF
		if _k >= _pts.size():
			var dehors: bool = not lg.souterrain_corps(p)
			_verif("marche : de dehors en bas à dehors en haut, à pied, sans être reposé", dehors and sk.is_on_floor(),
				"%d points ; arrivée %s, +%.0f m, au sol %s" % [_pts.size(), str(p.round()), p.y - (_pts[0][1] as Vector3).y, sk.is_on_floor()])
			_etape = "fin_marche"
			if _f_photo < 0:
				_fin()
		return
	sk.cam_yaw = atan2(-plan.x, -plan.y)
	sk.entree = Vector2(0, 1)
	if plan.length() < _d_min - 0.05:
		_d_min = plan.length()
		_t = 0.0
	elif _t > 14.0:
		_verif("marche : « %s » atteint" % e[0], false, "bloqué à %.2f m, en %s (visé %s)" % [plan.length(),
			str(lg.global_transform.affine_inverse() * p), str(lg.global_transform.affine_inverse() * but)])
		sk.entree = Vector2.ZERO
		_fin()
