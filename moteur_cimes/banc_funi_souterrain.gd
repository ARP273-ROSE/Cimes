## Funiculaire tout souterrain (FuniSouterrain, Zermatt – Sunnegga) : tracé, gares, galeries et rame, contrôlés et vus.
## Contrôles : roche au-dessus de la voie (≥ COUV_MINI), pente au plus 63 % ; plancher de chaque compartiment de la rame à
## quai au niveau de son palier d'escalier (à 6 cm près) ; sol sous les pieds (rayon vers le bas, couche du souterrain)
## le long du chemin du piéton : dehors devant la bouche aval, galerie, palier, paliers d'escalier, palier amont, galerie
## amont, dehors ; souterrain() vrai dedans, faux dehors ; rame éclairée dedans à toute heure (lumière du véhicule).
## Avec un DOSSIER, des captures : gare aval, rame en gare (dehors), dedans, tunnel, évitement, gare amont, bouches.
##   godot --path moteur -s cimes/banc_funi_souterrain.gd -- [DOSSIER] --mode=normal --depart=domaine \
##       --station=X.cimes --heure-jeu=2026-02-15T11:00 --meteo=beau [--images=N]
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
		"bouche_aval", "bouche_amont":
			var gl: Array = lg._gal[0 if String(_vue[0]) == "bouche_aval" else 1]
			var xg: Transform3D = lg._xf_galerie(gl)
			var l: float = gl[2]
			var lb: float = gl[4]
			p = lg.global_transform * (xg * Vector3(5.0, 4.5, -(l + 10.0)))
			c = lg.global_transform * (xg * Vector3(0.0, 1.8, -lb))
	_cam.fov = 60.0 if String(_vue[0]) != "dedans" else 75.0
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
				_vues = [["gare_aval"], ["rame_aval"], ["dedans", 0], ["gare_amont"], ["bouche_aval"], ["bouche_amont"], ["evitement"], ["tunnel"]]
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


func _suivante() -> void:
	if _vues.is_empty():
		_fin()
		return
	_vue = _vues.pop_front()
	if String(_vue[0]) in ["bouche_aval", "bouche_amont", "tunnel", "evitement"]:
		_main.collisions.assurer_autour(_lg.global_transform.origin)
	_f_vue = _f
