## Funiculaire ancien (FuniHistorique, VoitureFuniGradins) : contrôlé et vu.
## Contrôles : classe de la ligne et des voitures, longueur, dénivelé et pente de la fiche, voie métrique, traverses
## tous les 0,90 m, câble de 33 mm, sans câble inférieur ; évitement (croisement sur les voies parallèles, jeu entre
## les caisses) ; paliers des quais au plancher des compartiments, sol sous les pieds sur les paliers et le long des
## deux chemins de sortie (hall, perron ; galerie, porte) ; machinerie : chaque organe tourne de (rapport / rayon)
## radians par mètre de câble — jante de la poulie motrice à la vitesse du câble, moteur à 490 tr/min pour 1 m/s.
## --trajet : une montée complète, chronométrée (départ → arrêt en gare haute), vitesse maxi, angle total de la poulie
## motrice comparé à la longueur de câble passée, écart latéral des voitures au croisement.
## Avec un DOSSIER, des captures (voitures posées à la main) ; --vues=nom,nom… pour n'en prendre que certaines.
## --pieton : parcours à pied de bout en bout (perron de la gare basse → voiture → gare haute → dehors).
##   godot --path moteur -s cimes/banc_funi_historique.gd -- [DOSSIER] --station=X.cimes --mode=normal \
##       --depart=domaine --heure-jeu=2026-02-15T11:00 --meteo=beau [--vues=…] [--trajet] [--images=N]
## Sortie : « FUNI_HIST … » par contrôle, puis BANC_FUNI_HISTORIQUE OK / ECHEC.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _dossier: String = ""
var _images: int = 40
var _lg: FuniHistorique = null
var _cam: Camera3D = null
var _etape: String = "attente"
var _vues: Array = []
var _choix: PackedStringArray = PackedStringArray()
var _vue: String = ""
var _f_vue: int = 0
var _debut: int = 0
var _trajet_voulu: bool = false
var _t: float = 0.0
var _t_depart: float = -1.0
var _s_depart: float = 0.0
var _v_max: float = 0.0
var _ecart_lat_min: float = INF
var _angle_motrice: float = 0.0
var _base_prec: Basis = Basis.IDENTITY
var _phase_prec: String = "quai"
var _pieton: bool = false
var _haut_seul: bool = false            # --pieton-haut : la sortie de la gare haute seule (voiture posée à quai en haut)
var _phases_cable: Dictionary = {}
var _sous: String = "depose"
var _t_sous: float = 0.0
var _i_rame: int = 0
var _j_pal: int = 0
var _images_route: int = 0
var _sans_support: int = 0
var _hors_caisse: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dossier = a
		elif a.begins_with("--images="):
			_images = maxi(8, int(a.trim_prefix("--images=")))
		elif a.begins_with("--vues="):
			_choix = a.trim_prefix("--vues=").split(",")
		elif a == "--trajet":
			_trajet_voulu = true
		elif a == "--pieton":
			_pieton = true
		elif a == "--pieton-haut":
			_pieton = true
			_haut_seul = true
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
	print("FUNI_HIST %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_FUNI_HISTORIQUE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


## Point (x à droite, y au-dessus des rails, z vers l'aval) du repère de la voie en s → monde.
func _r(s: float, x: float, y: float, z: float = 0.0) -> Vector3:
	return _lg.global_transform * (_lg.xf_rail(s) * Vector3(x, y, z))


## Point d'un bâtiment de bout (x à droite, y au-dessus des rails du bout, t vers l'extérieur) → monde.
func _b(amont: bool, x: float, y: float, t: float) -> Vector3:
	return _lg.global_transform * FuniHistorique._p(_lg._repere_bout(amont), amont, x, y, t)


func _voiture(i: int) -> Node3D:
	return (_lg._vehicules[i][0] as VoitureFuniGradins).voitures[0]


func _poser_voitures(s: float, ouvertes: bool = true) -> void:
	var lg: FuniHistorique = _lg
	lg._s = lg.d_de_s(s)
	lg._s_cab1 = NAN
	lg._v = 0.0
	lg._phase = "quai"
	lg._arret = []
	lg._t_arret = Telepherique.T_QUAI
	lg._t_quai = lg._t_arret * 0.5 if ouvertes else 0.5
	lg.etat = "arret"
	lg._maj_positions()
	lg._tourner_machinerie()


func _poser() -> void:
	var lg: FuniHistorique = _lg
	var p: Vector3
	var c: Vector3
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	var s_m: float = (s_a + s_b) * 0.5
	var s_l: float = lg.s_de_u(120.0)
	var yh_a: float = float(lg._y_h.get("aval", 0.0)) - lg._repere_bout(false).origin.y
	var yh_b: float = float(lg._y_h.get("amont", 0.0)) - lg._repere_bout(true).origin.y
	var fov: float = 60.0
	match _vue.trim_prefix("nuit_"):
		"voiture":
			p = _r(s_l - 1.0, 7.5, 2.6)
			c = _r(s_l, 0.0, 1.6)
		"voiture_bas":
			p = _r(s_l - 7.5, -4.2, 1.2)
			c = _r(s_l, 0.0, 1.5)
			fov = 50.0
		"voiture_haut":
			p = _r(s_l + 8.0, 3.6, 2.2)
			c = _r(s_l, 0.0, 1.6)
			fov = 50.0
		"chassis":
			# au ras du ballast, du côté du rail-guide : essieu aval, mâchoires des freins de voie sur le champignon
			var vc: Node3D = _voiture(0)
			var cg: float = -1.0 if (lg._vehicules[0][0] as VoitureFuniGradins).numero != 2 else 1.0
			p = vc.to_global(Vector3(cg * 2.3, 0.42, VoitureFuniGradins.Z_BOGIE + 1.5))
			c = vc.to_global(Vector3(cg * 0.5, 0.20, VoitureFuniGradins.Z_BOGIE - 0.2))
			fov = 42.0
		"frein":
			var vf: Node3D = _voiture(0)
			var cf: float = -1.0 if (lg._vehicules[0][0] as VoitureFuniGradins).numero != 2 else 1.0
			p = vf.to_global(Vector3(cf * 1.35, 0.30, VoitureFuniGradins.Z_BOGIE + 1.25))
			c = vf.to_global(Vector3(cf * 0.5, 0.10, VoitureFuniGradins.Z_BOGIE + 0.45))
			fov = 38.0
		"attache":
			# bout amont : culot du câble dans l'axe, barre de traction jusqu'à la traverse de l'essieu amont
			var va: Node3D = _voiture(0)
			p = va.to_global(Vector3(1.9, 0.75, -VoitureFuniGradins.DEMI_L - 1.7))
			c = va.to_global(Vector3(0.0, 0.30, -VoitureFuniGradins.DEMI_L + 0.9))
			fov = 42.0
		"viaduc":
			# plate-forme maçonnée à la sortie de la gare basse, vue du terrain
			p = _r(s_a + 27.0, 6.5, 0.6, 0.0)
			c = _r(s_a + 15.0, 0.0, -1.6, 0.0)
			fov = 60.0
		"cable_salle":
			# câble à son entrée dans la salle des machines, sur la poulie de guidage
			p = _b(true, 0.75, 0.55, 1.2)
			c = _b(true, -0.14, -0.05, 2.2)
			fov = 50.0
		"pont_pres":
			var s4: float = lg.s_de_u(129.3)
			p = _r(s4 - 9.0, 7.5, 3.0)
			c = _r(s4, 0.5, 3.4)
			fov = 55.0
		"interieur":
			var v: Node3D = _voiture(0)
			p = v.to_global(Vector3(0.45, VoitureFuniGradins.y_plancher(2.4) + 1.45, 2.9))
			c = v.to_global(Vector3(-0.2, VoitureFuniGradins.y_plancher(-0.8) + 1.2, -2.4))
			fov = 80.0
		"compartiment":
			var v2: Node3D = _voiture(0)
			p = v2.to_global(Vector3(2.6, VoitureFuniGradins.y_plancher(0.8) + 1.3, 1.4))
			c = v2.to_global(Vector3(0.0, VoitureFuniGradins.y_plancher(0.8) + 0.7, 0.4))
			fov = 55.0
		"plateforme":
			var v3: Node3D = _voiture(0)
			p = v3.to_global(Vector3(1.9, 2.3, 6.6))
			c = v3.to_global(Vector3(0.0, 1.5, 3.6))
			fov = 55.0
		"gare_basse":
			p = _b(false, 7.5, yh_a - 0.2, 19.0)
			c = _b(false, 0.0, yh_a + 2.2, 6.0)
		"gare_basse_cote":
			p = _b(false, 16.0, yh_a + 3.5, -2.0)
			c = _b(false, 0.0, yh_a + 2.5, -2.0)
		"hall":
			p = _b(false, 1.9, yh_a + 1.65, 8.3)
			c = _b(false, -0.6, yh_a + 1.6, 0.0)
			fov = 75.0
		"quai_bas":
			p = _b(false, 2.1, yh_a + 1.7, 1.2)
			c = _r(s_a + 3.0, -0.3, 2.0)
			fov = 75.0
		"quai_bas_haut":
			p = _r(s_a + 7.0, -2.0, 3.4)
			c = _r(s_a - 2.0, 0.4, 1.4)
			fov = 75.0
		"gare_haute":
			p = _b(true, 15.0, 4.0, -9.0)
			c = _b(true, -1.0, 2.0, 4.0)
		"gare_haute_aval":
			p = _r(s_b - 22.0, -6.0, 5.0)
			c = _r(s_b, 0.0, 2.5)
		"quai_haut":
			p = _r(s_b - 6.5, 2.0, 3.2)
			c = _b(true, -0.3, 1.6, 0.6)
			fov = 75.0
		"machines":
			p = _b(true, 1.9, yh_b + 1.65, 1.6)
			c = _b(true, -1.6, -1.2, 7.6)
			fov = 80.0
		"machines_fond":
			p = _b(true, 2.0, yh_b + 1.65, 11.4)
			c = _b(true, -2.0, -1.3, 4.6)
			fov = 80.0
		"machines_sol":
			p = _b(true, -4.6, -FuniHistorique.H_MACH + 1.6, 10.6)
			c = _b(true, -1.0, -1.0, 5.6)
			fov = 75.0
		"moteur":
			p = _b(true, -4.4, -FuniHistorique.H_MACH + 1.5, 4.6)
			c = _b(true, -2.6, -1.3, 4.6)
			fov = 80.0
		"evitement":
			p = _r(s_m - 42.0, 0.0, 9.0)
			c = _r(s_m + 6.0, 0.0, 1.0)
		"croisement":
			p = _r(s_m - 3.0, 12.0, 4.5)
			c = _r(s_m, 0.0, 1.6)
		"voie":
			var s1: float = lg.s_de_u(100.0)
			p = _r(s1, 0.5, 1.5)
			c = _r(s1 + 9.0, 0.0, 0.0)
		"galets":
			var s2: float = lg.s_de_u(100.0)
			p = _r(s2, 0.9, 0.7)
			c = _r(s2 + 2.6, 0.0, 0.0)
			fov = 55.0
		"pont":
			var s3: float = lg.s_de_u(129.3)
			p = _r(s3 - 22.0, 5.0, 3.5)
			c = _r(s3, 0.0, 3.0)
		"ensemble":
			p = _r(s_m, 190.0, 110.0)
			c = _r(s_m, 0.0, 0.0)
	_cam.fov = fov
	_cam.look_at_from_position(p, c, Vector3.UP)


func _preparer_vue() -> void:
	var lg: FuniHistorique = _lg
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	match _vue.trim_prefix("nuit_"):
		"evitement", "croisement":
			_poser_voitures((s_a + s_b) * 0.5, false)
		"gare_haute", "gare_haute_aval", "quai_haut", "cable_salle", "machines", "machines_fond", "machines_sol", "moteur":
			_poser_voitures(s_b)
		"voiture", "voiture_bas", "voiture_haut", "chassis", "frein", "attache", "interieur", "compartiment", "plateforme":
			_poser_voitures(lg.s_de_u(120.0), false)
		"voie", "galets", "pont", "pont_pres", "ensemble":
			_poser_voitures(lg.s_de_u(300.0), false)
		_:
			_poser_voitures(s_a)
	_main.collisions.assurer_autour(_cam.global_position if _cam != null else lg.global_transform.origin)


func _capture(nom: String) -> void:
	if _dossier == "":
		return
	var fichier: String = "%s/%s.png" % [_dossier, nom]
	var err: int = get_root().get_texture().get_image().save_png(fichier)
	print("FUNI_HIST image %s (erreur %d)" % [fichier, err])


func _sol_sous(p: Vector3, masque: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p + Vector3(0, -4.0, 0), masque)
	var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return float((r["position"] as Vector3).y) if not r.is_empty() else NAN


func _controles() -> void:
	var lg: FuniHistorique = _lg
	var L: float = lg.longueur_h()
	var grp: String = ExploitationRemontee.groupe_de(lg)
	_verif("groupe d'exploitation et pannes des funiculaires", grp == "funival" and PannesRemontees.du_groupe(grp).size() > 0, "%s, %d pannes" % [grp, PannesRemontees.du_groupe(grp).size()])
	_verif("deux voitures anciennes, une caisse chacune", lg.nombre_vehicules() == 2 and lg._vehicules[0][0] is VoitureFuniGradins
		and (lg._vehicules[0][0] as VoitureFuniGradins).voitures.size() == 1)
	_verif("38 places, 5 035 kg à vide", lg.places_cabine() == 38 and absf(lg.masse_vehicule() - 5035.0) < 1.0, "%d places, %.0f kg" % [lg.places_cabine(), lg.masse_vehicule()])
	_verif("vitesse de la fiche : 1 m/s", absf(lg.vitesse - 1.0) < 0.001, "%.2f m/s" % lg.vitesse)
	var s_tot: float = lg.s_de_d(L)
	var dh: float = lg.y_voie(L) - lg.y_voie(0.0)
	_verif("longueur le long des rails à 3 % de la source (488,5 m)", absf(s_tot - 488.5) < 0.03 * 488.5, "%.1f m" % s_tot)
	_verif("dénivelé à 4 % de la source (174,85 m)", absf(dh - 174.85) < 0.04 * 174.85, "%.1f m" % dh)
	_verif("pente au plus 54,5 % (+ 2 points)", lg.pente_maxi_voie <= 0.565, "%.1f %%" % (lg.pente_maxi_voie * 100.0))
	var vp: TrackBuilder = lg.voie_pn
	_verif("voie métrique, traverses tous les 0,90 m, câble de 33 mm", vp != null and absf(vp.gauge_m - 1.0) < 0.001 and absf(vp.sleeper_spacing - 0.9) < 0.001
		and absf(vp.cable_radius - 0.0165) < 0.0001, "écartement %.3f m, pas %.2f m, câble %.1f mm, %d galets" % [vp.gauge_m, vp.sleeper_spacing, vp.cable_radius * 2000.0, vp.galets_count()])
	_verif("pas de câble inférieur", lg._cable_bas.is_empty())
	# évitement
	var s_a: float = float(lg.gares[0]["s"])
	var s_b: float = float(lg.gares[lg.gares.size() - 1]["s"])
	var u_c: float = lg.u_de_s((s_a + s_b) * 0.5)
	var e_c: float = absf(lg.x_voie(u_c / lg._kd, 0) - lg.x_voie(u_c / lg._kd, 1))
	var demi: float = VoitureFuniGradins.DEMI_L + 1.0
	_verif("croisement sur les voies parallèles (voitures entières)", absf(e_c - lg.entraxe) < 0.01 and lg._t_evit_u(u_c - demi) > 0.999 and lg._t_evit_u(u_c + demi) > 0.999,
		"croisement à %.0f m en plan, évitement %.0f–%.0f m, entraxe %.2f m, jeu entre caisses %.2f m" % [u_c, lg.evit.x, lg.evit.y, e_c, e_c - 2.0 * VoitureFuniGradins.DEMI_LARGEUR])
	var u1: float = lg.evit.x + lg.l_raccord
	var u2: float = lg.evit.y - lg.l_raccord
	_verif("voies parallèles sur 38 m (source)", absf((u2 - u1) - 38.0) < 0.6, "%.1f m" % (u2 - u1))
	# quais : planchers des compartiments au niveau des paliers ; sol sous les pieds
	var pire_pl: float = 0.0
	var pire: float = 0.0
	var n_pal: int = 0
	for k in [0, lg.gares.size() - 1]:
		var g: Dictionary = lg.gares[k]
		_poser_voitures(float(g["s"]))
		var v: Node3D = _voiture(0)
		for c in g["cotes"]:
			var l: Array = g["paliers"][c]
			for kc in range(VoitureFuniGradins.N_COMP):
				var pl: Vector3 = v.to_global(Vector3(float(c) * VoitureFuniGradins.DEMI_LARGEUR, VoitureFuniGradins.H_PLANCHER, VoitureFuniGradins.z_comp(kc)))
				var pal: Vector3 = lg.global_transform * (l[kc]["p"] as Vector3)
				pire_pl = maxf(pire_pl, absf(pl.y - pal.y))
				var ys: float = _sol_sous(pal, CollisionsJeu.COUCHE_DECOR)
				pire = maxf(pire, absf(ys - pal.y) if not is_nan(ys) else 9.0)
				n_pal += 1
	_verif("planchers des compartiments au niveau des paliers (≤ 6 cm)", pire_pl <= 0.06, "écart maxi %.3f m" % pire_pl)
	_verif("paliers des quais : sol sous les pieds", pire < 0.08, "%d paliers, écart maxi %.2f m" % [n_pal, pire])
	# chemins de sortie : un sol tous les 0,5 m, sans marche de plus de 0,25 m
	for k2 in [0, lg.gares.size() - 1]:
		var g2: Dictionary = lg.gares[k2]
		var pts: Array = g2["sortie"][1]
		var trou: int = 0
		var saut: float = 0.0
		var y_prec: float = NAN
		var lg_ch: float = 0.0
		for i in range(1, pts.size()):
			var a: Vector3 = lg.global_transform * (pts[i - 1] as Vector3)
			var b: Vector3 = lg.global_transform * (pts[i] as Vector3)
			var n: int = maxi(1, int(a.distance_to(b) / 0.5))
			lg_ch += a.distance_to(b)
			for j in range(n + 1):
				var q: Vector3 = a.lerp(b, float(j) / float(n))
				var ys2: float = _sol_sous(q, CollisionsJeu.COUCHE_DECOR)
				if is_nan(ys2) or absf(ys2 - q.y) > 0.45:
					trou += 1
				elif not is_nan(y_prec):
					saut = maxf(saut, absf(ys2 - y_prec))
				if not is_nan(ys2):
					y_prec = ys2
		var fin: Vector3 = lg.global_transform * (pts[pts.size() - 1] as Vector3)
		var terrain: float = _main.relief.hauteur_sol(fin.x, fin.z)
		_verif("chemin de sortie de la gare %s : sol continu jusqu'au terrain" % String(g2["genre"]), trou == 0 and saut <= 0.25 and absf(fin.y - terrain) < 0.3,
			"%.1f m, %d points sans sol, plus haute marche %.2f m, bout à %.2f m du terrain" % [lg_ch, trou, saut, fin.y - terrain])
	# machinerie : vitesses des organes par mètre de câble
	var noms: Dictionary = {}
	for e in lg._roues_mach:
		noms[String((e[0] as Node).name)] = e
	var w: float = 1.0 / FuniHistorique.R_MOTRICE
	var r_ok: bool = noms.size() >= 6
	var detail: String = ""
	for e2 in lg._roues_mach:
		var nd: Node3D = e2[0]
		var avant: Basis = nd.transform.basis
		lg._s_mach = lg._s_cable_machinerie() - 0.25           # (un quart de mètre de câble passe)
		lg._tourner_machinerie()
		var ang: float = avant.get_rotation_quaternion().angle_to(nd.transform.basis.get_rotation_quaternion())
		var attendu: float = absf(float(e2[1])) * 0.25
		attendu = absf(wrapf(attendu, -PI, PI))
		r_ok = r_ok and absf(ang - attendu) < 0.01
		detail += "%s %.3f rad/m ; " % [String(nd.name).substr(0, 14), float(e2[1])]
	_verif("organes de la machinerie : angle tourné = rapport × câble passé", r_ok, detail)
	var moteur: float = 0.0
	for e3 in lg._roues_mach:
		moteur = maxf(moteur, absf(float(e3[1])))
	_verif("moteur à 490 tr/min pour 1 m/s de câble (source)", absf(moteur * 60.0 / TAU - 490.0) < 1.0, "%.1f tr/min ; jante de la poulie motrice %.3f m par mètre de câble" % [moteur * 60.0 / TAU, w * FuniHistorique.R_MOTRICE])
	_controle_roues(s_a, s_b)
	_poser_voitures(s_a)
	lg.etat = "marche"
	print("FUNI_HIST voie : %.1f m en plan, %.1f m le long des rails, dénivelé %.1f m, pente maxi %.1f %%, au plus %.1f m au-dessus du relief" % [
		lg._lc, s_tot, dh, lg.pente_maxi_voie * 100.0, lg.hauteur_maxi_voie])


## Roues sur les rails, d'un bout à l'autre (pente variable, évitement) : la table de roulement de chaque roue doit
## toucher le dessus du champignon (écart le long de la normale à la voie) et rester d'aplomb sur lui (écart en
## travers). Le rail est pris là où TrackBuilder le dessine (ses cotes), pas dans le repère où la voiture est posée.
## Roue à double boudin : à 5 mm de l'axe du rail-guide, qui est le rail extérieur dans l'évitement ; roue à tambour :
## le champignon entier sous la table.
func _controle_roues(s_a: float, s_b: float) -> void:
	var lg: FuniHistorique = _lg
	var vp: TrackBuilder = lg.voie_pn
	var y_haut: float = vp.floor_y_local + vp.slab_thickness + vp.sleeper_height - 0.01 + vp.rail_height
	var hg: float = vp.gauge_m * 0.5
	var pire_v: float = 0.0
	var pire_g: float = 0.0
	var pire_t: float = 0.0
	var ou_v: float = 0.0
	var dehors: int = 0
	var n: int = 0
	var s: float = s_a
	while s <= s_b + 0.001:
		_poser_voitures(s, false)
		for i in range(2):
			var rame: VoitureFuniGradins = lg._vehicules[i][0]
			var s_i: float = lg.s_de_d(float(lg._vehicules[i][1]))
			var cote: float = -1.0 if i == 0 else 1.0
			var x_guide: float = (-1.0 if rame.numero != 2 else 1.0)
			for piv in rame._roues:
				if absf((piv as Node3D).position.x) < 0.1:
					continue                     # (l'essieu, qui tourne avec ses roues)
				var c: Vector3 = (piv as Node3D).global_position
				var s_w: float = s_i - (piv as Node3D).position.z
				var t: Transform3D
				for _k in range(3):
					t = vp.global_transform * lg.tunnel_pn.transform_at(s_w)
					s_w += (c - t.origin).dot(-t.basis.z)
				t = vp.global_transform * lg.tunnel_pn.transform_at(s_w)
				var xc: float = vp._track_center_x(s_w, cote)
				var rel: Vector3 = c - t.origin
				var x: float = rel.dot(t.basis.x) - xc
				var ev: float = rel.dot(t.basis.y) - y_haut - VoitureFuniGradins.R_ROUE
				var et: float = absf(x) - hg * vp.k_ecartement(s_w, cote)
				if absf(ev) > absf(pire_v):
					pire_v = ev
					ou_v = s
				if signf(x) == x_guide:
					pire_g = maxf(pire_g, absf(et))
					if absf(xc) > 0.3 and signf(xc) != x_guide:
						dehors += 1
				else:
					pire_t = maxf(pire_t, absf(et))
				n += 1
		s += 3.0
	_verif("roues sur les rails : table de roulement au contact du champignon (≤ 5 mm), de bout en bout", absf(pire_v) <= 0.005,
		"%d poses de roue, écart vertical maxi %+.3f m (à %.0f m)" % [n, pire_v, ou_v])
	_verif("roue à double boudin dans l'axe du rail-guide (≤ 5 mm), rail extérieur de l'évitement", pire_g <= 0.005 and dehors == 0,
		"écart en travers maxi %.3f m, %d poses du mauvais côté" % [pire_g, dehors])
	_verif("roue à tambour : champignon entier sous la table", pire_t + vp.rail_head_width * 0.5 <= VoitureFuniGradins.L_TAMBOUR * 0.5,
		"écart en travers maxi %.3f m, table de %.2f m, champignon de %.3f m" % [pire_t, VoitureFuniGradins.L_TAMBOUR, vp.rail_head_width])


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
				if e[0] is FuniHistorique:
					_lg = e[0]
			if _lg == null:
				_verif("funiculaire ancien dans la station", false, "aucune ligne FuniHistorique")
				_fin()
				return
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_etape = "construction"
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule:
				_controles()
				if _pieton:
					_etape = "pieton"
					_phase_prec = _lg._phase
				elif _trajet_voulu:
					_etape = "trajet"
					_phase_prec = _lg._phase
				else:
					_commencer_vues()
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("ligne construite", false, "pas prête après 900 s réelles (étape %s)" % _lg.derniere_etape)
				_fin()
		"trajet":
			_trajet()
		"pieton":
			_parcours_pieton()
		"vues":
			if _f - _f_vue == 2 or (_f - _f_vue) % 30 == 0:
				_main.collisions.assurer_autour(_cam.global_position)
			if _f - _f_vue >= _images:
				_capture(_vue)
				_suivante()


func _commencer_vues() -> void:
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 250000.0
	get_root().add_child(_cam)
	_vues = ["voiture", "voiture_bas", "voiture_haut", "chassis", "interieur", "compartiment", "plateforme", "gare_basse", "gare_basse_cote",
		"hall", "quai_bas", "quai_bas_haut", "gare_haute", "gare_haute_aval", "quai_haut", "machines", "machines_fond", "machines_sol", "moteur",
		"evitement", "croisement", "voie", "galets", "pont", "ensemble"]
	if not _choix.is_empty():
		_vues = Array(_choix)
	if _dossier == "":
		_vues = []
	_etape = "vues"
	_suivante()
	_f_vue = _f + 420            # (la première image attend la fin de l'écran de chargement)


func _suivante() -> void:
	if _vues.is_empty():
		_fin()
		return
	_vue = _vues.pop_front()
	_preparer_vue()
	_f_vue = _f


## Une montée : du départ de la gare basse à l'arrêt en gare haute.
func _trajet() -> void:
	var lg: FuniHistorique = _lg
	_main.collisions.assurer_autour(lg.global_transform.origin)
	var s0: float = lg.s_de_d(float(lg._vehicules[0][1]))
	var s1: float = lg.s_de_d(float(lg._vehicules[1][1]))
	_v_max = maxf(_v_max, absf(lg._v))
	if lg._mat_cable_salle != null and _phases_cable.size() < 400:
		_phases_cable[snappedf(float(lg._mat_cable_salle.get_shader_parameter("cable_phase")), 0.001)] = true
	var pm: Node3D = null
	for e in lg._roues_mach:
		if String((e[0] as Node).name).begins_with("PoulieMotrice") or pm == null:
			pm = e[0]
			if String((e[0] as Node).name).begins_with("PoulieMotrice"):
				break
	if _t_depart >= 0.0 and pm != null:
		_angle_motrice += _base_prec.get_rotation_quaternion().angle_to(pm.transform.basis.get_rotation_quaternion())
	if pm != null:
		_base_prec = pm.transform.basis
	if absf(s0 - s1) < 2.0 * VoitureFuniGradins.DEMI_L:
		var p0: Vector3 = (lg.vehicule(0) as Node3D).position
		var p1: Vector3 = (lg.vehicule(1) as Node3D).position
		_ecart_lat_min = minf(_ecart_lat_min, absf(lg.xf_rail((s0 + s1) * 0.5).basis.x.dot(p1 - p0)))
	if lg._phase != _phase_prec:
		print("FUNI_HIST phase %s → %s à %.1f s (voiture 1 à %.1f m, voiture 2 à %.1f m)" % [_phase_prec, lg._phase, _t, s0, s1])
		if _phase_prec == "quai" and _t_depart < 0.0:
			_t_depart = _t
			_s_depart = s0
		elif lg._phase == "quai" and _t_depart >= 0.0:
			var duree: float = _t - _t_depart
			var course: float = absf(s0 - _s_depart)
			_verif("trajet complet", course > 400.0, "%.1f m en %.0f s (%d min %02d s ; source : 8 min 45 à 1 m/s)" % [course, duree, int(duree) / 60, int(duree) % 60])
			_verif("durée du trajet entre 8 min et 9 min 15", duree >= 480.0 and duree <= 555.0, "%.0f s" % duree)
			_verif("1 m/s atteint, jamais dépassé", _v_max > 0.98 and _v_max < 1.03, "%.3f m/s" % _v_max)
			_verif("croisement sans contact (≥ largeur des caisses + 0,3 m)", _ecart_lat_min >= 2.0 * VoitureFuniGradins.DEMI_LARGEUR + 0.3, "entraxe mini %.2f m" % _ecart_lat_min)
			var attendu: float = course / FuniHistorique.R_MOTRICE
			var ph: float = float(lg._mat_cable_salle.get_shader_parameter("cable_phase")) if lg._mat_cable_salle != null else -1.0
			_verif("câbles de la salle : phase des torons = câble passé (modulo un pas)", lg._mat_cable_salle != null
				and absf(ph - fposmod(lg._s_cable_machinerie(), lg._pas_torons)) < 1e-4 and _phases_cable.size() > 20,
				"phase %.3f m, pas %.3f m, %d valeurs distinctes pendant le trajet" % [ph, lg._pas_torons, _phases_cable.size()])
			_verif("poulie motrice : angle total = câble passé / rayon (à 1 %)", absf(_angle_motrice - attendu) < 0.01 * attendu, "%.1f rad pour %.1f rad (%.1f tours)" % [_angle_motrice, attendu, _angle_motrice / TAU])
			_fin()
			return
		_phase_prec = lg._phase
	if _t > 1500.0:
		_verif("trajet complet", false, "pas arrivé en 1 500 s (phase %s, voiture 1 à %.0f m)" % [lg._phase, s0])
		_fin()


# --- parcours à pied, de bout en bout ------------------------------------------------------------------------------------

func _m(p: Vector3) -> Vector3:
	return _lg.global_transform * p


## Point du plancher du compartiment kc de la voiture i (monde), décalé de x vers la droite.
func _dans(i: int, kc: int, x: float = 0.3) -> Vector3:
	var zc: float = VoitureFuniGradins.z_comp(kc)
	return _voiture(i).to_global(Vector3(x, VoitureFuniGradins.y_plancher(zc) + 0.05, zc))


## Palier du quai de droite le plus proche du compartiment kc de la voiture i.
func _palier_proche(g: Dictionary, i: int, kc: int) -> int:
	var l: Array = g["paliers"][1]
	var cible: Vector3 = _dans(i, kc, VoitureFuniGradins.DEMI_LARGEUR + 0.6)
	var j: int = 0
	for k in range(l.size()):
		if _m(l[k]["p"] as Vector3).distance_to(cible) < _m(l[j]["p"] as Vector3).distance_to(cible):
			j = k
	return j


## Comme un voyageur : posé dehors au pied du perron de la gare basse, il traverse le hall, monte l'escalier du quai de
## droite, attend la voiture, y entre par un portillon ouvert, fait la montée porté par le plancher, descend sur le quai
## de la gare haute, suit la galerie et sort par la porte du mur latéral jusqu'au terrain. Jamais reposé en route.
func _parcours_pieton() -> void:
	var lg: FuniHistorique = _lg
	var sk = _main.skieur
	var g0: Dictionary = lg.gares[0]
	var g_h: Dictionary = lg.gares[lg.gares.size() - 1]
	_main.collisions.assurer_autour(sk.global_position)
	if lg._phase != _phase_prec:
		print("FUNI_HIST phase %s → %s à %.1f s (piéton : %s)" % [_phase_prec, lg._phase, _t, _sous])
		_phase_prec = lg._phase
	if lg._phase == "route" and _sous == "a_bord":
		_images_route += 1
		_sans_support += 0 if sk.support == lg._corps[_i_rame][0] else 1
		_hors_caisse += 0 if lg.skieur_dedans(sk.global_position) else 1
	if int(_t * 60.0) % 120 == 0 and _sous in ["sort_haut", "sortie"]:
		var loc2: Vector3 = _voiture(_i_rame).to_local(sk.global_position)
		print("FUNI_HIST suivi %.0f s (%s) : repère de la voiture (%.2f, %.2f, %.2f), au sol %s, reste %d points%s, portes %s" % [_t, _sous, loc2.x, loc2.y, loc2.z,
			str(sk.is_on_floor()), sk.chemin.size(), (" (à %.2f m du prochain)" % sk.global_position.distance_to(sk.chemin[0])) if not sk.chemin.is_empty() else "", str(lg.portes_rame(_i_rame))])
	match _sous:
		"depose":
			if _haut_seul:
				_poser_voitures(float(g_h["s"]))
				_i_rame = 0
				sk.activer(_dans(0, 1) + Vector3(0, 0.2, 0), 0.0)
				_sous = "a_bord"
				_t_sous = _t
				return
			var pts: Array = g0["sortie"][1]
			sk.activer(_m(pts[pts.size() - 1]) + Vector3(0, 0.3, 0), 0.0)
			_sous = "pose"
			_t_sous = _t
		"pose":
			if _t - _t_sous > 1.5:
				var pts2: Array = g0["sortie"][1]
				var bas: Vector3 = _m(pts2[pts2.size() - 1])
				_verif("piéton posé dehors, au pied du perron de la gare basse", sk.is_on_floor() and absf(sk.global_position.y - bas.y) < 0.6,
					"y %.2f pour %.2f" % [sk.global_position.y, bas.y])
				var ch: Array = []
				for k in range(pts2.size() - 2, -1, -3):
					ch.append(_m(pts2[k]))
				ch.append(_m(g0["paliers"][1][0]["p"] as Vector3))
				sk.chemin = ch
				_sous = "entree"
				_t_sous = _t
		"entree":
			var pal: Vector3 = _m(g0["paliers"][1][0]["p"] as Vector3)
			if sk.chemin.is_empty() or _t - _t_sous > 90.0:
				_verif("perron, hall, escalier : à pied jusqu'au premier palier du quai", sk.global_position.distance_to(pal) < 0.8,
					"à %.2f m du palier après %.0f s" % [sk.global_position.distance_to(pal), _t - _t_sous])
				sk.chemin = []
				_sous = "attend"
				_t_sous = _t
		"attend":
			for i in range(2):
				if lg.zone_vehicule(i) == "gare_aval" and lg._phase == "quai" and lg.portes_rame(i).y > 0.95 and lg._t_quai > 40.0:
					_i_rame = i
					_j_pal = _palier_proche(g0, i, 1)
					var ch2: Array = []
					for k in range(1, _j_pal + 1):
						ch2.append(_m(g0["paliers"][1][k]["p"] as Vector3))
					ch2.append(_dans(i, 1))
					sk.chemin = ch2
					print("FUNI_HIST voiture %d à quai en bas à %.0f s (reste %.0f s d'arrêt) : palier %d, compartiment 1" % [i, _t, lg._t_quai, _j_pal])
					_sous = "monte"
					_t_sous = _t
					return
			if _t - _t_sous > 1500.0:
				_verif("voiture à quai en gare basse, portillons ouverts", false, "pas en 1 500 s")
				_fin()
		"monte":
			if int(_t * 60.0) % 120 == 0:
				var loc: Vector3 = _voiture(_i_rame).to_local(sk.global_position)
				print("FUNI_HIST suivi %.0f s : dans le repère de la voiture (%.2f, %.2f, %.2f), au sol %s, reste %d points, portes %s, arrêt %.0f/%.0f s, cadence %s" % [
					_t, loc.x, loc.y, loc.z, str(sk.is_on_floor()), sk.chemin.size(), str(lg.portes_rame(_i_rame)), lg._t_quai, lg._t_arret, str(lg.reglage("cadence", -1.0))])
			if sk.chemin.is_empty() or _t - _t_sous > 30.0:
				var r: Array = lg.voiture_contenant(sk.global_position)
				_verif("entre à pied dans la voiture par le portillon", not r.is_empty() and int(r[0]) == _i_rame,
					"à %.2f m du milieu du compartiment après %.0f s" % [sk.global_position.distance_to(_dans(_i_rame, 1)), _t - _t_sous])
				sk.chemin = []
				if r.is_empty():
					_fin()
					return
				_sous = "a_bord"
				_t_sous = _t
		"a_bord":
			if lg._phase == "quai" and lg.zone_vehicule(_i_rame) == "gare_amont" and lg.portes_rame(_i_rame).y > 0.95:
				_verif("porté par la voiture pendant toute la montée", _haut_seul or _images_route > 600 and _sans_support <= 2 and _hors_caisse == 0,
					"%d images en route, %d sans support, %d hors de la caisse, %.0f s à bord" % [_images_route, _sans_support, _hors_caisse, _t - _t_sous])
				_j_pal = _palier_proche(g_h, _i_rame, 1)
				sk.chemin = [_m(g_h["paliers"][1][_j_pal]["p"] as Vector3)]
				_sous = "sort_haut"
				_t_sous = _t
			elif _t - _t_sous > 2200.0:
				_verif("montée complète", false, "pas arrivé en 2 200 s (phase %s)" % lg._phase)
				_fin()
		"sort_haut":
			if sk.chemin.is_empty() or _t - _t_sous > 20.0:
				var l3: Array = g_h["paliers"][1]
				var pal3: Vector3 = _m(l3[_j_pal]["p"] as Vector3)
				_verif("descend à pied sur le quai de la gare haute", not lg.skieur_dedans(sk.global_position) and sk.global_position.distance_to(pal3) < 0.9,
					"à %.2f m du palier" % sk.global_position.distance_to(pal3))
				var ch3: Array = []
				for k in range(_j_pal + 1, l3.size()):
					ch3.append(_m(l3[k]["p"] as Vector3))
				var pts3: Array = g_h["sortie"][1]
				for k in range(0, mini(3, pts3.size())):
					ch3.append(_m(pts3[k]))
				for k in range(5, pts3.size(), 3):
					ch3.append(_m(pts3[k]))
				ch3.append(_m(pts3[pts3.size() - 1]))
				sk.chemin = ch3
				_sous = "sortie"
				_t_sous = _t
		"sortie":
			if sk.chemin.is_empty() or _t - _t_sous > 150.0:
				var pts4: Array = g_h["sortie"][1]
				var but: Vector3 = _m(pts4[pts4.size() - 1])
				var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
				_verif("galerie, porte, escalier : sort à pied de la gare haute jusqu'au terrain", sk.global_position.distance_to(but) < 1.5 and absf(sk.global_position.y - sol) < 0.5,
					"à %.2f m du bout, %.2f m au-dessus du relief, après %.0f s" % [sk.global_position.distance_to(but), sk.global_position.y - sol, _t - _t_sous])
				_fin()
