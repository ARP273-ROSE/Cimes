## Funiculaire à l'air libre (FuniAirLibre) : tracé, voie, évitement, gares, arrêts, rame, contrôlés et vus.
## Contrôles : rails au-dessus du relief partout, pente bornée, longueur et dénivelé de la fiche, rayons en plan ; voie
## du Perce-Neige (galets, câble) ; quatre gares, paliers au plancher des compartiments (rayon vers le bas) ; le piéton
## monte à pied en gare aval (escalier, palier, baie de porte), est porté pendant toute la montée, descend et remonte à
## un arrêt intermédiaire, descend à pied en gare amont jusqu'au sol ; croisement dans l'évitement sans contact ; aux
## arrêts, la rame à quai ouvre ses portes du côté du quai, l'autre reste fermée en ligne ; 12 m/s atteints.
## Avec un DOSSIER, des captures (rames posées à la main, sans trajet) : --vues=nom,nom… pour n'en prendre que certaines.
##   godot --path moteur -s cimes/banc_funi_air_libre.gd -- [DOSSIER] --mode=normal --depart=domaine \
##       --station=X.cimes --heure-jeu=2026-02-15T11:00 --meteo=beau [--images=N] [--vues=…] [--sans-trajet]
##   --bouge : le passager marche sans cesse contre les parois et les angles et se hisse (Espace) ; il doit rester à bord
##   (un passager perdu en route, à travers le plancher, retour d'utilisateur du 02/01/2027)
## Sortie : « FUNI_AIR … » par contrôle, puis BANC_FUNI_AIR_LIBRE OK / ECHEC.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _dossier: String = ""
var _images: int = 40
var _lg: FuniAirLibre = null
var _cam: Camera3D = null
var _etape: String = "attente"
var _vues: Array = []
var _choix: PackedStringArray = PackedStringArray()
var _vue: String = ""
var _f_vue: int = 0
var _debut: int = 0
var _sans_trajet: bool = false
var _t: float = 0.0
var _sous: String = ""
var _t_sous: float = 0.0
var _arrets_vus: Array = []
var _phase_prec: String = "quai"
var _v_max: float = 0.0
var _ecart_lat_min: float = INF
var _sans_support: int = 0
var _hors_caisse: int = 0
var _images_route: int = 0
var _t_depart: float = -1.0
var _i_rame: int = 0
var _halte_faite: bool = false
var _y_chute: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dossier = a
		elif a.begins_with("--images="):
			_images = maxi(8, int(a.trim_prefix("--images=")))
		elif a.begins_with("--vues="):
			_choix = a.trim_prefix("--vues=").split(",")
		elif a == "--sans-trajet":
			_sans_trajet = true
	if _dossier != "":
		DirAccess.make_dir_recursive_absolute(_dossier)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam != null and is_instance_valid(_cam) and _vue != "":
			_poser()
			if not _cam.current:
				_cam.make_current())
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("FUNI_AIR %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_FUNI_AIR_LIBRE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


## Point (x à droite, y au-dessus des rails, z vers l'aval) du repère de la voie en s → monde.
func _r(s: float, x: float, y: float, z: float = 0.0) -> Vector3:
	return _lg.global_transform * (_lg.xf_rail(s) * Vector3(x, y, z))


## Rames posées à la main : la rame 0 en s (le long des rails), l'autre en face ; à quai, portes ouvertes ou non.
func _poser_rames(s: float, arret: Array = [], ouvertes: bool = true) -> void:
	var lg: FuniAirLibre = _lg
	lg._s = lg.d_de_s(s)
	lg._s_cab1 = NAN
	lg._v = 0.0
	lg._phase = "quai"
	lg._arret = arret
	lg._t_arret = FuniAirLibre.T_HALTE if not arret.is_empty() else Telepherique.T_QUAI
	lg._t_quai = lg._t_arret * 0.5 if ouvertes else 0.5
	lg.etat = "arret"
	lg._maj_positions()


func _poser() -> void:
	var lg: FuniAirLibre = _lg
	var p: Vector3
	var c: Vector3
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	var s_m: float = (s_a + s_b) * 0.5
	var fov: float = 60.0
	match _vue:
		"gare_aval":
			p = _r(s_a - 16.0, 6.5, 5.5)
			c = _r(s_a + 4.0, 0.0, 2.0)
		"rame":
			p = _r(s_a + 2.0, 13.0, 3.5)
			c = _r(s_a, 0.0, 2.0)
		"quai":
			p = _r(s_a - 9.0, 3.6, 3.4)
			c = _r(s_a + 6.0, 1.6, 2.6)
		"dedans":
			var v: Node3D = (lg._vehicules[0][0] as RameFuniVitree).voitures[0]
			p = v.to_global(Vector3(0.6, RameFuniVitree.y_plancher(2.2) + 1.65, 2.2))
			c = v.to_global(Vector3(-0.4, RameFuniVitree.y_plancher(-1.0) + 1.3, -4.0))
			fov = 80.0
		"voie":
			var s1: float = lg.s_de_u(880.0)
			p = _r(s1, 0.3, 2.6)
			c = _r(s1 + 40.0, 0.0, 0.4)
		"galets":
			var s2: float = lg.s_de_u(1110.0)
			p = _r(s2, 1.4, 1.5)
			c = _r(s2 + 7.0, -0.2, 0.0)
			fov = 55.0
		"evitement":
			p = _r(s_m - 75.0, 0.0, 9.0)
			c = _r(s_m + 10.0, 0.0, 1.5)
		"aiguille":
			var s3: float = lg.s_de_u(lg.evit.x) + 2.0
			p = _r(s3, 0.2, 3.0)
			c = _r(s3 + 35.0, 0.0, 0.2)
		"croisement":
			p = _r(s_m - 4.0, 16.0, 6.0)
			c = _r(s_m, 0.0, 2.0)
		"viaduc":
			var s4: float = lg.s_de_u(lg.u_hauteur_maxi)
			p = _r(s4 - 30.0, 45.0, -2.0)
			c = _r(s4, 0.0, -3.0)
		"halte":
			var s5: float = float(lg.gares[1]["s"])
			p = _r(s5 - 20.0, 8.0, 5.0)
			c = _r(s5, 1.0, 2.5)
		"halte_ligne":
			var s6: float = lg.s_de_d(float(lg._vehicules[1][1]))
			p = _r(s6 + 6.0, -14.0, 5.0)
			c = _r(s6, 0.0, 2.0)
		"gare_amont":
			p = _r(s_b - 24.0, -7.0, 7.0)
			c = _r(s_b + 12.0, 0.0, 3.0)
		"machinerie":
			p = _r(s_b + 14.0, 3.5, 2.6)
			c = _r(s_b + 21.0, 0.0, 0.6)
		"ensemble":
			var s7: float = lg.s_de_u(1000.0)
			p = _r(s7, 260.0, 160.0)
			c = _r(s7 + 150.0, 0.0, 0.0)
	_cam.fov = fov
	_cam.look_at_from_position(p, c, Vector3.UP)


func _preparer_vue() -> void:
	var lg: FuniAirLibre = _lg
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	match _vue:
		"evitement", "croisement", "aiguille":
			_poser_rames((s_a + s_b) * 0.5, [], false)
		"halte", "halte_ligne":
			_poser_rames(float(lg.gares[1]["s"]), [1, 0])
		"gare_amont", "machinerie":
			_poser_rames(s_b)
		"voie", "galets":
			_poser_rames(lg.s_de_u(1300.0), [], false)
		_:
			_poser_rames(s_a)
	_main.collisions.assurer_autour(_cam.global_position if _cam != null else lg.global_transform.origin)


func _capture(nom: String) -> void:
	if _dossier == "":
		return
	var fichier: String = "%s/%s.png" % [_dossier, nom]
	var err: int = get_root().get_texture().get_image().save_png(fichier)
	print("FUNI_AIR image %s (erreur %d)" % [fichier, err])


func _sol_sous(p: Vector3, masque: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -6.0, 0), masque)
	var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return float((r["position"] as Vector3).y) if not r.is_empty() else NAN


func _controles() -> void:
	var lg: FuniAirLibre = _lg
	var L: float = lg.longueur_h()
	var grp: String = ExploitationRemontee.groupe_de(lg)
	_verif("groupe d'exploitation du Funival", grp == "funival", grp)
	_verif("pannes du Funival", PannesRemontees.du_groupe(grp).size() > 0, "%d pannes" % PannesRemontees.du_groupe(grp).size())
	_verif("prises de son du funiculaire", lg.famille == "cabine_funi", lg.famille)
	# arrêts à la demande : sans demande la rame vise la gare du bout, avec une demande l'arrêt ; puis le banc
	# repasse en arrêts systématiques pour le parcours complet du piéton (qui descend et remonte au premier arrêt)
	if lg.arrets.size() > 0:
		var demande: bool = lg.arrets_a_la_demande
		lg.arrets_a_la_demande = true
		lg._demandes.clear()
		lg._but_tenu = NAN
		var sans: float = lg._but_marche()
		lg.demander_arret(int(lg._arrets_s[0][1]) if lg._sens > 0.0 else int(lg._arrets_s[lg._arrets_s.size() - 1][1]))
		lg._but_tenu = NAN
		var avec: float = lg._but_marche()
		lg._demandes.clear()
		lg._but_tenu = NAN
		var bout: float = lg._x_quai(false) if lg._sens > 0.0 else lg._x_quai(true)
		_verif("arrêts à la demande : sans demande, la rame vise la gare du bout", absf(sans - bout) < 0.01, "%.0f m pour %.0f m (réglage de la ligne : %s)" % [sans, bout, demande])
		_verif("arrêts à la demande : une demande fait viser l'arrêt", absf(avec - bout) > 50.0, "%.0f m" % avec)
		lg.arrets_a_la_demande = false
	_verif("deux rames à deux voitures", lg.nombre_vehicules() == 2 and (lg._vehicules[0][0] as RameFuniVitree).voitures.size() == 2)
	# profil : au-dessus du relief, pente bornée
	var garde_min: float = INF
	var u_pire: float = 0.0
	var u: float = 0.0
	while u < lg._lc:
		var g: float = lg.y_u(u) - lg.sol_u(u)
		if g < garde_min:
			garde_min = g
			u_pire = u
		u += 2.0
	_verif("rails au-dessus du relief partout (≥ 0,5 m)", garde_min >= 0.5, "%.2f m au plus juste, à %.0f m" % [garde_min, u_pire])
	_verif("pente au plus celle de la fiche (+ 2 points)", lg.pente_maxi_voie <= lg.pente_max + 0.02, "%.1f %% pour %.0f %%" % [lg.pente_maxi_voie * 100.0, lg.pente_max * 100.0])
	var s_tot: float = lg.s_de_d(L)
	var dh: float = lg.y_voie(L) - lg.y_voie(0.0)
	_verif("longueur le long des rails à 3 % de la fiche (2 885 m)", absf(s_tot - 2885.0) < 0.03 * 2885.0, "%.0f m" % s_tot)
	_verif("dénivelé à 6 % de la fiche (818 m)", absf(dh - 818.0) < 0.06 * 818.0, "%.0f m" % dh)
	# rayon en plan (sur ±10 m) le long du tracé lissé
	var r_min: float = INF
	var u_r: float = 0.0
	u = 20.0
	while u < lg._lc - 20.0:
		var t0: Vector2 = lg.tangente(u - 10.0)
		var t1: Vector2 = lg.tangente(u + 10.0)
		var da: float = absf(t0.angle_to(t1))
		if da > 1e-5 and 20.0 / da < r_min:
			r_min = 20.0 / da
			u_r = u
		u += 2.0
	_verif("rayon en plan d'au moins 120 m", r_min >= 120.0, "%.0f m à %.0f m" % [r_min, u_r])
	var vp: TrackBuilder = lg.voie_pn
	_verif("voie du Perce-Neige (câble toronné, galets)", vp != null and vp.cable_left_segments.size() > 10 and vp.galets_count() > 100,
		"%d tronçons de câble, %d galets" % [vp.cable_left_segments.size() if vp != null else 0, vp.galets_count() if vp != null else 0])
	# galets inclinés dans les courbes (ils dévient le câble)
	var tilt_max: float = 0.0
	for e in vp.strand_vertices(-1):
		tilt_max = maxf(tilt_max, absf(float((e as Dictionary).get("tilt", 0.0))))
	_verif("galets inclinés dans les courbes", tilt_max > 0.05, "jusqu'à %.0f°" % rad_to_deg(tilt_max))
	# évitement : entraxe, croisement au milieu des rails
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	var u_c: float = lg.u_de_s((s_a + s_b) * 0.5)
	var e_c: float = absf(lg.x_voie(u_c / lg._kd, 0) - lg.x_voie(u_c / lg._kd, 1))
	_verif("croisement sur les voies parallèles de l'évitement", absf(e_c - lg.entraxe) < 0.01 and lg._t_evit_u(u_c - 20.0) > 0.999 and lg._t_evit_u(u_c + 20.0) > 0.999,
		"croisement à %.0f m, évitement %.0f–%.0f m, entraxe %.2f m" % [u_c, lg.evit.x, lg.evit.y, e_c])
	_verif("quatre gares et arrêts", lg.gares.size() == 4, "%d" % lg.gares.size())
	# paliers : sol sous les pieds au niveau du palier ; pied de l'escalier de sortie au sol
	var pire: float = 0.0
	var n_pal: int = 0
	for g2 in lg.gares:
		for c in g2["cotes"]:
			for e2 in g2["paliers"][c]:
				var w: Vector3 = lg.global_transform * ((e2["p"] as Vector3))
				var ys: float = _sol_sous(w, CollisionsJeu.COUCHE_DECOR)
				pire = maxf(pire, absf(ys - w.y) if not is_nan(ys) else 9.0)
				n_pal += 1
	_verif("paliers des quais : sol sous les pieds", pire < 0.06, "%d paliers, écart maxi %.2f m" % [n_pal, pire])
	# planchers des compartiments au niveau des paliers, rame posée à chaque gare
	var pire_pl: float = 0.0
	for k in range(lg.gares.size()):
		var g3: Dictionary = lg.gares[k]
		_poser_rames(float(g3["s"]), [k, 0] if String(g3["genre"]) == "halte" else [])
		var c0: int = int((g3["cotes"] as Array)[0])
		var v: RameFuniVitree = lg._vehicules[0][0]
		var l: Array = g3["paliers"][c0]
		for j in range(2):
			for kc in range(RameFuniVitree.N_COMP):
				var zc: float = RameFuniVitree.z_comp(kc)
				var pl: Vector3 = (v.voitures[j] as Node3D).to_global(Vector3(float(c0) * RameFuniVitree.DEMI_LARGEUR, RameFuniVitree.H_PLANCHER, zc))
				var pal: Vector3 = lg.global_transform * (l[j * RameFuniVitree.N_COMP + kc]["p"] as Vector3)
				pire_pl = maxf(pire_pl, absf(pl.y - pal.y))
	_verif("planchers des compartiments au niveau des paliers (≤ 6 cm) aux quatre gares", pire_pl <= 0.06, "écart maxi %.3f m" % pire_pl)
	_poser_rames(s_a)
	lg.etat = "marche"
	print("FUNI_AIR voie : %.0f m en plan, %.0f m le long des rails, rails %.1f → %.1f m, au plus %.1f m au-dessus du relief (à %.0f m), rayon mini %.0f m" % [
		lg._lc, s_tot, lg.y_voie(0.0), lg.y_voie(L), lg.hauteur_maxi_voie, lg.u_hauteur_maxi, r_min])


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
	_t += 1.0 / 60.0
	match _etape:
		"attente":
			for e in _main.remontees.lignes:
				if e[0] is FuniAirLibre:
					_lg = e[0]
			if _lg == null:
				_verif("funiculaire à l'air libre dans la station", false, "aucune ligne FuniAirLibre")
				_fin()
				return
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_etape = "construction"
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule:
				_controles()
				if _sans_trajet or _dossier != "":
					_commencer_vues()
				else:
					_etape = "trajet"
					_sous = "depose"
					_t_sous = _t
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("ligne construite", false, "pas prête après 900 s réelles (étape %s)" % _lg.derniere_etape)
				_fin()
		"trajet":
			_trajet()
		"vues":
			if _f - _f_vue == 2:
				_main.collisions.assurer_autour(_cam.global_position)
			if _f - _f_vue >= _images:
				_capture(_vue)
				_suivante()


func _commencer_vues() -> void:
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 250000.0
	get_root().add_child(_cam)
	_vues = ["gare_aval", "rame", "quai", "dedans", "voie", "galets", "aiguille", "evitement", "croisement", "viaduc", "halte", "halte_ligne", "gare_amont", "machinerie", "ensemble"]
	if _dossier == "":
		_vues = []
	_etape = "vues"
	_suivante()


func _suivante() -> void:
	while not _vues.is_empty() and not _choix.is_empty() and not (String(_vues[0]) in _choix):
		_vues.pop_front()
	if _vues.is_empty():
		_fin()
		return
	_vue = _vues.pop_front()
	_preparer_vue()
	_f_vue = _f


# --- trajet à pied et à bord -------------------------------------------------------------------------------------------

func _m(p: Vector3) -> Vector3:
	return _lg.global_transform * p


## Point au milieu du compartiment kc de la voiture j de la rame i (monde), sur son plancher.
func _dans(i: int, j: int, kc: int, x: float = 0.3) -> Vector3:
	var v: RameFuniVitree = _lg._vehicules[i][0]
	var zc: float = RameFuniVitree.z_comp(kc)
	return (v.voitures[j] as Node3D).to_global(Vector3(x, RameFuniVitree.y_plancher(zc) + 0.05, zc))


func _trajet() -> void:
	var lg: FuniAirLibre = _lg
	var sk = _main.skieur
	var rm = _main.remontees
	var g0: Dictionary = lg.gares[0]
	var g_h: Dictionary = lg.gares[lg.gares.size() - 1]
	_main.collisions.assurer_autour(sk.global_position)
	# suivi de la marche
	var s0: float = lg.s_de_d(float(lg._vehicules[0][1]))
	var s1: float = lg.s_de_d(float(lg._vehicules[1][1]))
	_v_max = maxf(_v_max, absf(lg._v))
	if absf(s0 - s1) < 2.0 * RameFuniVitree.DEMI_L:
		var p0: Vector3 = (lg.vehicule(0) as Node3D).position
		var p1: Vector3 = (lg.vehicule(1) as Node3D).position
		_ecart_lat_min = minf(_ecart_lat_min, absf(lg.xf_rail((s0 + s1) * 0.5).basis.x.dot(p1 - p0)))
	if lg._phase != _phase_prec:
		_phase_prec = lg._phase
		if lg._phase == "quai":
			_arrets_vus.append([_t - _t_depart if _t_depart >= 0.0 else 0.0, s0, s1, lg._arret.duplicate()])
			print("FUNI_AIR arrêt à %.0f s : rame 0 à %.0f m, rame 1 à %.0f m, %s" % [_t - maxf(_t_depart, 0.0), s0, s1,
				"gare de bout" if lg._arret.is_empty() else "arrêt « %s », rame %d à quai" % [String(lg.gares[int(lg._arret[0])]["nom"]), int(lg._arret[1])]])
		elif _t_depart < 0.0 and _sous in ["a_bord", "monte"]:
			_t_depart = _t
	if lg._phase == "route" and _sous == "a_bord" and "--bouge" in OS.get_cmdline_user_args():
		_bouger(sk)
	if lg._phase == "route" and _sous == "a_bord":
		_images_route += 1
		_sans_support += 0 if sk.support == lg._corps[_i_rame][0] else 1
		_hors_caisse += 0 if lg.skieur_dedans(sk.global_position) else 1
	match _sous:
		"depose":
			# au pied de l'escalier du quai de droite de la gare aval
			var pts: Array = g0["sortie"][1]
			var bas: Vector3 = _m(pts[pts.size() - 1])
			sk.activer(bas + Vector3(0, 0.3, 0), 0.0)
			_sous = "pose"
			_t_sous = _t
		"pose":
			if _t - _t_sous > 1.5:
				var pts2: Array = g0["sortie"][1]
				_verif("piéton posé au sol au pied de l'escalier de la gare aval", sk.is_on_floor() and absf(sk.global_position.y - _m(pts2[pts2.size() - 1]).y) < 0.6,
					"y %.2f pour %.2f" % [sk.global_position.y, _m(pts2[pts2.size() - 1]).y])
				var ch: Array = []
				for k in range(pts2.size() - 2, -1, -3):
					ch.append(_m(pts2[k]))
				ch.append(_m((g0["paliers"][1][0]["p"] as Vector3)))
				sk.chemin = ch
				_sous = "escalier"
				_t_sous = _t
		"escalier":
			var pal: Vector3 = _m(g0["paliers"][1][0]["p"] as Vector3)
			if sk.chemin.is_empty() or _t - _t_sous > 60.0:
				_verif("monte l'escalier jusqu'au premier palier du quai", sk.global_position.distance_to(pal) < 0.8,
					"à %.2f m du palier après %.0f s" % [sk.global_position.distance_to(pal), _t - _t_sous])
				sk.chemin = []
				_sous = "attend_rame"
				_t_sous = _t
		"attend_rame":
			# une rame à quai en bas, portes ouvertes du côté droit : on entre dans le compartiment du bas
			for i in range(2):
				if lg.zone_vehicule(i) == "gare_aval" and lg._phase == "quai" and lg.portes_rame(i).y > 0.95 and lg._t_quai > 14.0:
					_i_rame = i
					sk.chemin = [_dans(i, 0, 0)]
					_sous = "monte"
					_t_sous = _t
					return
			if _t - _t_sous > 900.0:
				_verif("rame à quai en gare aval, portes ouvertes", false, "pas en 900 s")
				_fin()
		"monte":
			if sk.chemin.is_empty() or _t - _t_sous > 12.0:
				var r: Array = lg.voiture_contenant(sk.global_position)
				_verif("entre à pied dans la rame par la baie de porte", not r.is_empty() and int(r[0]) == _i_rame,
					"à %.2f m du milieu du compartiment" % sk.global_position.distance_to(_dans(_i_rame, 0, 0)))
				sk.chemin = []
				if r.is_empty():
					sk.activer(_dans(_i_rame, 0, 0), 0.0)
				_sous = "a_bord"
				_t_sous = _t
		"a_bord":
			# arrêt intermédiaire où NOTRE rame est à quai : on descend sur le palier, puis on remonte
			if not _halte_faite and lg._phase == "quai" and not lg._arret.is_empty() and int(lg._arret[1]) == _i_rame \
					and maxf(lg.portes_rame(_i_rame).x, lg.portes_rame(_i_rame).y) > 0.95:
				_halte_faite = true
				var gh: Dictionary = lg.gares[int(lg._arret[0])]
				var ch: int = int((gh["cotes"] as Array)[0])
				var autre: Vector2 = lg.portes_rame(1 - _i_rame)
				_verif("à l'arrêt, l'autre rame est en ligne, portes fermées", lg.zone_vehicule(1 - _i_rame) == "ligne" and autre == Vector2.ZERO,
					"rame %d à %.0f m" % [1 - _i_rame, lg.s_de_d(float(lg._vehicules[1 - _i_rame][1]))])
				sk.chemin = [_m(gh["paliers"][ch][0]["p"] as Vector3)]
				_sous = "halte_sort"
				_t_sous = _t
			elif lg._phase == "quai" and lg._arret.is_empty() and lg.zone_vehicule(_i_rame) == "gare_amont" and lg.portes_rame(_i_rame).y > 0.95:
				var duree: float = _t - _t_depart
				_bilan_marche(duree)
				sk.chemin = [_m(g_h["paliers"][1][0]["p"] as Vector3)]
				_sous = "sort_haut"
				_t_sous = _t
			elif _t - _t_sous > 1500.0:
				_verif("montée complète", false, "pas arrivé en 1 500 s (phase %s, rame à %.0f m)" % [lg._phase, s0])
				_fin()
		"halte_sort":
			if sk.chemin.is_empty() or _t - _t_sous > 8.0:
				var gh2: Dictionary = lg.gares[int(lg._arret[0])] if not lg._arret.is_empty() else lg.gares[1]
				var ch2: int = int((gh2["cotes"] as Array)[0])
				var pal2: Vector3 = _m(gh2["paliers"][ch2][0]["p"] as Vector3)
				_verif("descend à pied sur le quai de l'arrêt « %s »" % String(gh2["nom"]), not lg.skieur_dedans(sk.global_position)
					and sk.global_position.distance_to(pal2) < 0.9, "à %.2f m du palier" % sk.global_position.distance_to(pal2))
				sk.chemin = [_dans(_i_rame, 0, 0)]
				_sous = "halte_rentre"
				_t_sous = _t
		"halte_rentre":
			if sk.chemin.is_empty() or _t - _t_sous > 8.0:
				_verif("remonte à bord avant le départ", lg.skieur_dedans(sk.global_position), "phase %s" % lg._phase)
				if not lg.skieur_dedans(sk.global_position):
					sk.activer(_dans(_i_rame, 0, 0), 0.0)
				sk.chemin = []
				_sous = "a_bord"
		"sort_haut":
			if sk.chemin.is_empty() or _t - _t_sous > 10.0:
				var pal3: Vector3 = _m(g_h["paliers"][1][0]["p"] as Vector3)
				_verif("descend à pied sur le quai de la gare amont", not lg.skieur_dedans(sk.global_position) and sk.global_position.distance_to(pal3) < 0.9,
					"à %.2f m du palier" % sk.global_position.distance_to(pal3))
				# le long du quai jusqu'en haut, puis l'escalier de sortie jusqu'au sol
				var ch3: Array = []
				for e in g_h["paliers"][1]:
					ch3.append(_m(e["p"] as Vector3))
				var pts3: Array = g_h["sortie"][1]
				for k in range(2, pts3.size(), 3):
					ch3.append(_m(pts3[k]))
				ch3.append(_m(pts3[pts3.size() - 1]))
				sk.chemin = ch3
				_y_chute = sk.global_position.y
				_sous = "sortie"
				_t_sous = _t
		"sortie":
			if sk.chemin.is_empty() or _t - _t_sous > 120.0:
				var pts4: Array = g_h["sortie"][1]
				var but: Vector3 = _m(pts4[pts4.size() - 1])
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("sort à pied de la gare amont jusqu'au sol", sk.global_position.distance_to(but) < 1.5 and absf(sk.global_position.y - sol) < 0.5,
					"à %.2f m du pied de l'escalier, %.2f m au-dessus du relief, après %.0f s" % [sk.global_position.distance_to(but), sk.global_position.y - sol, _t - _t_sous])
				_fin()


func _bilan_marche(duree: float) -> void:
	var lg: FuniAirLibre = _lg
	var n_haltes: int = 0
	var rames_a_quai: Dictionary = {}
	for a in _arrets_vus:
		if not (a[3] as Array).is_empty():
			n_haltes += 1
			rames_a_quai["%d|%d" % [int(a[3][0]), int(a[3][1])]] = true
	_verif("montée complète avec les arrêts intermédiaires", n_haltes == 2 * lg.arrets.size() and rames_a_quai.size() == n_haltes,
		"%d arrêts en ligne en %.0f s (fiche : 430 s)" % [n_haltes, duree])
	_verif("12 m/s atteints, jamais dépassés", _v_max > 11.9 and _v_max <= 12.01, "%.2f m/s" % _v_max)
	_verif("croisement dans l'évitement sans contact", _ecart_lat_min >= 2.0 * RameFuniVitree.DEMI_LARGEUR + 0.3, "entraxe mini %.2f m" % _ecart_lat_min)
	_verif("porté par la rame pendant toute la montée", _images_route > 600 and _sans_support <= 2 and _hors_caisse == 0,
		"%d images en route, %d sans support, %d hors de la caisse" % [_images_route, _sans_support, _hors_caisse])
	_verif("câble élastique : écart borné en route", lg.ecart_max_route < 1.5 and lg.ecart_max_route > 0.0005, "%.3f m en route, %.3f m à quai" % [lg.ecart_max_route, lg.ecart_max_quai])
	print("FUNI_AIR marche : %.0f s de la gare aval à la gare amont, %d arrêts, %.2f m/s au plus, puissance à la poulie %.0f kW au dernier instant" % [
		duree, n_haltes, _v_max, lg.puissance_kw()])


var _n_bouge: int = 0


## 4 s dans chaque direction, puis 4 s d'arrêt sur trois ; Espace par demi-secondes.
func _bouger(sk: Variant) -> void:
	_n_bouge += 1
	var n: int = _n_bouge / 240
	var ang: float = [0.0, PI, PI * 0.5, -PI * 0.5, 0.6, PI - 0.6, PI + 0.6, -0.6][n % 8]
	var f: Vector3 = (_lg._corps[_i_rame][0] as Node3D).global_transform.basis * Vector3(sin(ang), 0.0, cos(ang))
	sk.cam_yaw = atan2(-f.x, -f.z)
	sk.entree = Vector2(0.0, 1.0) if n % 3 != 2 else Vector2.ZERO
	sk.touches_ext = 32 if (_n_bouge / 30) % 2 == 0 else 0
