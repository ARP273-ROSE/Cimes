## Banc de la dameuse pilotée (DameusePilote, 16/12/2026) : la nuit, une dameuse posée sur une piste peu pentue près
## du skieur ; à pied à côté, AGIR (E) fait monter au poste ; elle avance de 100 m, braque, baisse la fraise (trace
## damée), lame, gyrophare, phares ; AGIR fait descendre et elle reste arrêtée. Vérifie la position, l'absence de chute,
## la tenue au sol (aucun point de contact enfoncé, aucun flottement), la vitesse (≤ DameusePilote.V_JOUEUR_AV).
## Avant, le jour : une dameuse garée, montée, conduite, laissée ; la nuit chacune est au travail ou à sa place. Ensuite : un mur posé
## devant (couche du décor) l'arrête sans qu'elle le traverse ; deux leviers en sens contraires la font pivoter sur
## place ; un autre joueur simulé qui pilote une dameuse : elle est dessinée chez nous, on y monte passager.
## --obstacles : de vrais objets de la station, abordés de face à mi-vitesse — un arbre de la forêt (pack HD, rendu
##   requis : --pack-hd=…), un bâtiment du décor, un pylône et une gare d'une remontée ; chacun doit l'arrêter net.
## --capture=BASE : parcours court (rendu), fraise baissée : captures du poste en marche et de l'orbite.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dameuse_pilote.gd [-- --station=X.cimes]
##   capture du poste de conduite et de l'orbite (rendu requis) :
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 60 --path moteur -s cimes/banc_dameuse_pilote.gd -- --capture=/chemin/base
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t: int = 0
var _ok: bool = true
var _etape: int = 0
var _pil: DameusePilote = null
var _dam: Dictionary = {}
var _p0: Vector3 = Vector3.ZERO
var _yaw0: float = 0.0
var _pen: float = -INF
var _ecart: float = -INF
var _v_max: float = 0.0
var _chute: bool = false
var _capture: String = ""
var _p_arret: Vector3 = Vector3.ZERO
var _mur: StaticBody3D = null
var _garee: Dictionary = {}
var _obstacles: bool = false
var _cibles: Array = []                     # [nom, centre (Vector3), rayon, sorte attendue]
var _ci: int = 0
var _dmin: float = INF
var _vu_bloque: bool = false
var _quoi: String = ""
var _av0: Array = [0.0, 0.0]                # (articulée) écart initial crampons / avance cumulée du pilote


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
		if a == "--obstacles":
			_obstacles = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	HeureJeu.revenir_reelle(false)
	print("BANC_DAMEUSE_PILOTE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(n: int) -> void:
	_etape = n
	_t = _f


func _cap(nom: String) -> void:
	if _capture == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture).get_base_dir())
	var img: Image = get_root().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(_capture) + "_" + nom + ".png")
	print("CAPTURE " + _capture + "_" + nom + ".png")


## Suivi pendant la conduite : tenue au sol, chute, vitesse.
func _suivre() -> void:
	_pen = maxf(_pen, _pil.penetration_max)
	_ecart = maxf(_ecart, _pil.ecart_min)
	_v_max = maxf(_v_max, absf(_pil.vitesse))
	var sk: SkieurJoueur = _main.skieur
	var r: Node3D = _dam["noeud"]
	if sk.a_terre() or not sk.embarque or not r.global_position.is_finite():
		_chute = true


func _tick() -> void:
	_f += 1
	if _f > 60 * (1500 if _obstacles else 900):
		_verif("délai", false)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	var dm: Dameuses = _main.dameuses
	match _etape:
		0:
			HeureJeu.regler(2026, 2, 15, 11, 0, 1.0, false)
			_main.basculer_skieur()
			_aller(20)
		20:
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _f - _t < 120:
				return
			# (réglés tous les 0,25 s du jeu : avec un rendu rapide, 120 images passent avant ; 1 800 images au plus)
			if (_main.dameuse_pilote == null or _main.dameuse_pilote.n_places() == 0) and _f - _t < 1800:
				return
			_pil = _main.dameuse_pilote
			_verif("le jour : dameuses et pilote créés", dm != null and _pil != null and not dm.actives)
			if _pil == null:
				_fin()
				return
			_verif("le jour : aires de dameuses garées (ESTIMÉ)", _pil.n_places() >= 2, "%d places" % _pil.n_places())
			if _capture != "" or _pil.n_places() == 0:
				HeureJeu.regler(2026, 2, 15, 22, 0, 1.0, false)
				_main._t_jour = 0.0
				_aller(2)
				return
			var c0: Vector3 = _main.skieur.global_position
			var kb: int = 0
			for k in range(_pil.n_places()):
				if _pil.place(k).distance_to(c0) < _pil.place(kb).distance_to(c0):
					kb = k
			var pk: Vector3 = _pil.place(kb)
			# (sans balayage, et sol sûr noté là : sinon le jeu le ramène d'où il vient)
			_main.skieur._poser_sans_balayage(pk + Vector3(0.0, 1.0, 12.0))
			_main.skieur.dernier_sol = pk + Vector3(0.0, 1.0, 12.0)
			_aller(21)
		21:
			if _f - _t < 150:
				return
			# (engins complets de près, formes légères ailleurs : une par place, jamais les deux)
			var loin: int = _pil._silhouettes.filter(func(x: Node3D) -> bool: return x.visible).size()
			_verif("le jour : dameuses garées autour du skieur", dm.garees.size() >= 1 and dm.garees.size() + loin == _pil.n_places() and dm.engins.is_empty(),
				"%d garées, %d formes légères, %d places, %d au travail" % [dm.garees.size(), loin, _pil.n_places(), dm.engins.size()])
			if dm.garees.is_empty():
				_aller(23)
				return
			_garee = dm.garees[0]
			var gr: Node3D = _garee["noeud"]
			var pg: Vector3 = gr.global_transform * Vector3(-3.6, 0.0, -1.0)
			pg.y = relief.hauteur_sol(pg.x, pg.z) + 0.05
			_main.skieur.global_position = pg
			_aller(22)
		22:
			if _f - _t == 5:
				_main.agir()
				_verif("le jour : à bord d'une dameuse garée", _pil.a_bord and _pil.e == _garee)
				_p0 = (_garee["noeud"] as Node3D).global_position
				_pil.commande_banc = Vector2(0.0, 1.0)
			if _f - _t < 245:
				return
			_pil.commande_banc = Vector2(0.0, 0.0)
			var dg: float = (_garee["noeud"] as Node3D).global_position.distance_to(_p0)
			_verif("le jour : elle roule", dg > 10.0, "%.1f m en 4 s" % dg)
			_main.agir()
			_verif("le jour : descendu", not _pil.a_bord)
			HeureJeu.regler(2026, 2, 15, 22, 0, 1.0, false)
			_main._t_jour = 0.0
			_aller(23)
		23:
			if _f - _t < 240:
				return
			# (demande du 30/12/2026 : les garées restent à leur place la nuit, celles du voisinage partent travailler et reviennent)
			var vues: Dictionary = {}
			for g in dm.garees:
				vues["g%d" % int(g["garee"])] = true
			for en in dm.engins:
				vues["g%d" % int(en["origine"]) if en.has("origine") else "e%d" % vues.size()] = true
			_verif("la nuit : au travail ou à sa place, jamais les deux", dm.actives and vues.size() == dm.garees.size() + dm.engins.size(),
				"%d garées, %d au travail" % [dm.garees.size(), dm.engins.size()])
			_aller(2)
		1:
			pass
		2:
			if _f - _t < 90:
				return
			_verif("la nuit : dameuses et pilote prêts", dm != null and _main.dameuse_pilote != null)
			if dm == null or _main.dameuse_pilote == null:
				_fin()
				return
			_pil = _main.dameuse_pilote
			# piste peu pentue, la plus proche du skieur
			var c: Vector3 = _main.skieur.global_position
			var best: Array = []
			var dmin: float = INF
			for x in dm._echantillons(Vector2(c.x, c.z), 0.0, 3000.0):
				var pe: float = absf(dm.pente(int(x[0]), float(x[1])))
				var d: float = (x[2] as Vector2).distance_to(Vector2(c.x, c.z))
				if pe < 0.12 and dm._long(int(x[0])) > 300.0 and d < dmin:
					dmin = d
					best = x
			_verif("piste peu pentue trouvée", not best.is_empty(), str(best))
			if best.is_empty():
				_fin()
				return
			var sens: float = -1.0 if dm.pente(int(best[0]), float(best[1])) > 0.0 else 1.0
			_dam = dm.forcer(int(best[0]), float(best[1]), sens)
			_aller(3)
		3:
			if _f - _t < 60:
				return
			# le skieur à pied, à côté de la cabine (la dameuse roule encore)
			var r: Node3D = _dam["noeud"]
			var p: Vector3 = r.global_transform * Vector3(-3.6, 0.0, -1.0)
			p.y = relief.hauteur_sol(p.x, p.z) + 0.05
			if _main.skieur.chausse:
				_main.basculer_ski()
			_main.skieur.global_position = p
			_main.skieur.velocity = Vector3.ZERO
			_aller(4)
		4:
			# (elle s'arrête pour le piéton, Dameuses._retenir : on monte une fois arrêtée)
			var en0: Dictionary = _pil.dameuse_proche()
			if _f - _t < 5 or (_f - _t < 600 and not en0.is_empty() and en0 in dm.engins and not Dameuses.arretee(en0)):
				return
			_verif("à côté de la dameuse : on peut monter", _pil.peut_monter())
			var en: Dictionary = _pil.dameuse_proche()
			if not en.is_empty():
				_dam = en                       # (une autre a pu passer plus près)
			_main.agir()                          # E
			_verif("E : à bord, au poste de conduite", _pil.a_bord and _main.skieur.embarque and not _main.skieur.visible)
			if _dam.has("art"):
				_av0 = [float(_dam["art"]["vis"][0]) - _pil._av_g, float(_dam["art"]["vis"][1]) - _pil._av_d]
			_aller(5)
		5:
			if _f - _t < 20:
				return
			_verif("caméra du poste de conduite", _main.get_viewport().get_camera_3d() == _pil._cam and _main.skieur.premiere_personne)
			var r2: Node3D = _dam["noeud"]
			_verif("arrêtée sous la main (leviers au neutre)", absf(_pil.vitesse) < 0.05, "%.2f m/s" % _pil.vitesse)
			_p0 = r2.global_position
			if _obstacles:
				_aller(50)
				return
			if _capture != "":
				_pil.commande("fraise")
				_pil.commande_banc = Vector2(0.0, 0.7)
				_aller(30)
				return
			_yaw0 = _pil._yaw
			_pil.commande_banc = Vector2(0.0, 1.0)
			_pen = -INF
			_ecart = -INF
			_aller(6)
		6:
			_suivre()
			var r3: Node3D = _dam["noeud"]
			var d: float = Vector2(r3.global_position.x - _p0.x, r3.global_position.z - _p0.z).length()
			if _f - _t == 600:
				_cap("poste_marche")
			if d < 100.0 and _f - _t < 60 * 40:
				return
			_verif("avancé de 100 m", d >= 100.0, "%.1f m en %.1f s, pente %.0f°" % [d, (_f - _t) / 60.0, _pil.pente_long])
			_verif("cap tenu en ligne droite", absf(wrapf(_pil._yaw - _yaw0, -PI, PI)) < deg_to_rad(1.0),
				"%.2f°" % rad_to_deg(wrapf(_pil._yaw - _yaw0, -PI, PI)))
			var lu: String = String((_main.commandes_skieur as CommandesSkieur)._info.text)
			var alt: float = (_dam["noeud"] as Node3D).global_position.y
			var morceaux: PackedStringArray = lu.split(" · ")
			_verif("altitude affichée en haut de l'écran", morceaux.size() > 2 and morceaux[1].ends_with(" m")
				and absf(float(morceaux[1].trim_suffix(" m")) - alt) <= 1.0, "« %s », dameuse à %.1f m" % [lu, alt])
			_verif("vitesse ≤ %.0f km/h" % (DameusePilote.V_JOUEUR_AV * 3.6), _v_max <= DameusePilote.V_JOUEUR_AV + 0.01 and _v_max * 3.6 > 18.0, "%.1f km/h" % (_v_max * 3.6))
			_pil.commande_banc = Vector2(1.0, 0.5)       # braquer à droite en avançant
			_yaw0 = _pil._yaw
			_aller(7)
		7:
			_suivre()
			if _f - _t < 180:
				return
			var dy: float = wrapf(_pil._yaw - _yaw0, -PI, PI)
			_verif("braquage à droite par différentiel", dy < -deg_to_rad(30.0), "%.0f° en 3 s" % rad_to_deg(dy))
			_pil.commande_banc = Vector2(0.0, 0.0)
			_pil.commande("fraise")
			_pil.commande("lame")
			_aller(8)
		8:
			_suivre()
			if _f - _t < 150:
				return
			_verif("fraise et lame baissées à l'arrêt", _pil._fraise_h < 0.01 and _pil._lame_h < 0.01,
				"fraise %.2f lame %.2f" % [_pil._fraise_h, _pil._lame_h])
			if _dam.has("art"):
				# modèle articulé : outils posés sur la neige, chenilles et roues à l'avance vraie de chaque chenille
				var art: Dictionary = _dam["art"]
				_verif("articulée : lame et fraise baissées posées sur la neige (bas de lame à ±0,15 m, de fraise à ±0,25 m du relief, points ESTIMÉS)",
					absf(_pil.ecart_lame) < 0.15 and absf(_pil.ecart_fraise) < 0.25,
					"lame %.3f m, fraise %.3f m" % [_pil.ecart_lame, _pil.ecart_fraise])
				var ag: float = float(art["vis"][0]) - float(_av0[0])
				var ad: float = float(art["vis"][1]) - float(_av0[1])
				# (au-delà d'un pas apparent par image — 40 km/h, choix de jeu —, DameuseArticulee plafonne le défilement
				# visible et fond les crampons en bande : avance vue ≤ vraie, au moins la moitié)
				_verif("articulée : crampons à l'avance vraie des chenilles (plafonnée à grande vitesse)",
					ag <= _pil._av_g + 0.01 and ad <= _pil._av_d + 0.01 and ag >= 0.5 * _pil._av_g and ad >= 0.5 * _pil._av_d, "gauche %.2f / %.2f m, droite %.2f / %.2f m" % [ag, _pil._av_g, ad, _pil._av_d])
				print("       articulée : %d pièces, %d triangles (crampons comptés), flou %.2f" % [(art["n"] as Dictionary).size(),
					DameuseArticulee.triangles(art), float(art["flou"])])
			_pil.commande_banc = Vector2(0.0, 0.6)
			_aller(9)
		9:
			_suivre()
			if _f - _t < 360:
				return
			_verif("trace damée derrière la fraise", _pil.n_trace() > 5, "%d segments" % _pil.n_trace())
			_pil.commande_banc = Vector2(0.0, 0.0)
			_pil.commande("fraise")
			_pil.commande("lame")
			# un mur du décor à 14 m devant
			var rm: Node3D = _dam["noeud"]
			_mur = StaticBody3D.new()
			_mur.collision_layer = CollisionsJeu.COUCHE_DECOR
			_mur.collision_mask = 0
			var cs_m := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(14.0, 6.0, 1.0)
			cs_m.shape = bx
			_mur.add_child(cs_m)
			_main.add_child(_mur)
			var fw: Vector3 = Vector3(-sin(_pil._yaw), 0.0, -cos(_pil._yaw))
			_mur.global_transform = Transform3D(Basis(Vector3.UP, _pil._yaw), rm.global_position + fw * 14.0 + Vector3(0.0, 2.0, 0.0))
			_pil.commande_banc = Vector2(0.0, 1.0)
			_aller(40)
		40:
			_suivre()
			if _f - _t < 300:
				return
			var rm2: Node3D = _dam["noeud"]
			var l: Vector3 = _mur.global_transform.affine_inverse() * rm2.global_position
			_verif("mur du décor : arrêtée devant, sans le traverser", _pil.bloque and l.z > 0.5 + Dameuses.DEMI_LONG - 0.3,
				"à %.2f m du mur (centre), bloquée %s" % [l.z, str(_pil.bloque)])
			_pil.commande_banc = Vector2(0.0, -0.5)
			_p_arret = Vector3(0.0, 0.0, l.z)
			_aller(41)
		41:
			if _f - _t < 60:
				return
			var rm3: Node3D = _dam["noeud"]
			var l2: Vector3 = _mur.global_transform.affine_inverse() * rm3.global_position
			_verif("on s'en dégage en reculant", not _pil.bloque and l2.z > _p_arret.z + 0.6, "%.2f → %.2f m" % [_p_arret.z, l2.z])
			_mur.queue_free()
			# deux leviers en sens contraires : pivot sur place
			_pil.commande_banc = Vector2.INF
			_pil.commande("leviers")
			_pil._lev = [1.0, -1.0]
			_pil.vg = 0.0
			_pil.vd = 0.0
			_yaw0 = _pil._yaw
			_p0 = rm3.global_position
			_aller(42)
		42:
			if _f - _t < 120:
				return
			var rm4: Node3D = _dam["noeud"]
			var dy2: float = wrapf(_pil._yaw - _yaw0, -PI, PI)
			_verif("deux leviers opposés : pivot sur place", dy2 < -deg_to_rad(40.0) and Vector2(rm4.global_position.x - _p0.x,
				rm4.global_position.z - _p0.z).length() < 0.5, "%.0f° en 2 s, %.2f m" % [rad_to_deg(dy2),
				Vector2(rm4.global_position.x - _p0.x, rm4.global_position.z - _p0.z).length()])
			_pil._lev = [0.0, 0.0]
			_pil.commande("leviers")
			_pil.commande_banc = Vector2(0.0, 0.0)
			_aller(43)
		43:
			_pil.commande_banc = Vector2(0.0, 0.0)
			_pil.commande("gyro")
			_pil.commande("phares")
			_verif("gyrophare et phares éteints", not _pil.gyro and bool(_dam.get("phares_off", false)))
			_pil.commande("gyro")
			_pil.commande("phares")
			var t: String = _pil.commande("treuil")
			print("       treuil : " + t)
			if bool(_dam["treuil"]):
				_verif("treuil : ancrage en amont", (_dam["ancre"] as Vector3).y > (_dam["noeud"] as Node3D).global_position.y)
				_pil.commande("treuil")
			# vue en orbite
			_main.commandes_skieur.basculer_vue()
			_aller(10)
		10:
			_suivre()
			if _f - _t < 60:
				return
			_verif("vue en orbite", not _main.skieur.premiere_personne
				and _pil._cam.global_position.distance_to((_dam["noeud"] as Node3D).global_position) > 7.0)
			_cap("orbite")
			_verif("tenue au sol : aucun point de contact enfoncé", _pen <= 0.02, "%.3f m" % _pen)
			_verif("tenue au sol : pas de flottement", _ecart <= 0.15, "point le plus proche du sol au pire %.3f m" % _ecart)
			_verif("aucune chute", not _chute)
			_main.commandes_skieur.basculer_vue()
			_main.agir()                          # E : descendre
			var sk: SkieurJoueur = _main.skieur
			_verif("E : descendu, à pied", not _pil.a_bord and not sk.embarque and sk.visible
				and _main.get_viewport().get_camera_3d() == sk.camera)
			_p_arret = (_dam["noeud"] as Node3D).global_position
			_aller(11)
		30:
			if _f - _t < 420:
				return
			_cap("poste_marche")
			_pil.commande_banc = Vector2(0.0, 0.0)
			_main.commandes_skieur.basculer_vue()
			_aller(31)
		31:
			if _f - _t == 5:
				# orbite de trois quarts arrière, en surplomb : la trace damée derrière la fraise
				_main.skieur.cam_yaw = _pil._yaw + 0.6
				_main.skieur.cam_pitch = -0.55
			if _f - _t < 60:
				return
			print("       trace : %d segments" % _pil.n_trace())
			_cap("orbite")
			_fin()
		50:
			# le décor du PC lu (jusqu'à 90 s)
			var dc: Node = _main.get("decor")
			if not (dc != null and bool(dc.get("_lus"))) and _f - _t < 60 * 90:
				return
			_cibles = _chercher_cibles(_main.skieur.global_position)
			for c in _cibles:
				print("       cible %s à (%.0f, %.0f), rayon %.1f m" % [c[0], (c[1] as Vector3).x, (c[1] as Vector3).z, c[2]])
			_verif("obstacles réels trouvés (arbre, bâtiment, pylône, gare ; cabine du conducteur si bâtie)", _cibles.size() >= 4
				and _cibles.any(func(c: Array) -> bool: return String(c[3]) == "arbre"),
				", ".join(_cibles.map(func(c: Array) -> String: return String(c[0]))))
			_ci = 0
			_aller(51)
		51:
			if _ci >= _cibles.size():
				_fin()
				return
			var cb: Array = _cibles[_ci]
			var st: Vector3 = cb[4]
			_pil._pos = Vector3(st.x, relief.hauteur_sol(st.x, st.z), st.z)
			_pil._yaw = float(cb[5])
			_pil.vg = 0.0
			_pil.vd = 0.0
			_pil._poser(0.0)
			_pil.commande_banc = Vector2(0.0, 0.0)
			_dmin = INF
			_vu_bloque = false
			_quoi = ""
			_aller(52)
		52:
			if _f - _t < 30:
				return
			var cb2: Array = _cibles[_ci]
			var ct: Vector3 = cb2[1]
			var rn: Node3D = _pil.e["noeud"]
			_pil.commande_banc = Vector2(0.0, 0.5)
			_dmin = minf(_dmin, Vector2(rn.global_position.x - ct.x, rn.global_position.z - ct.z).length())
			if _pil.bloque:
				_vu_bloque = true
				_quoi = _pil.heurt_quoi
			if _f - _t < 30 + 60 * 14:
				return
			_pil.commande_banc = Vector2(0.0, 0.0)
			_verif("%s : arrêtée net, sans le traverser" % cb2[0], _vu_bloque and _quoi == String(cb2[3]) and _dmin > float(cb2[6]),
				"heurt « %s », au plus près %.2f m du centre (rayon %.1f, plancher %.2f), départ à %.1f m, pente %.0f°" % [_quoi,
				_dmin, cb2[2], cb2[6], Vector2(ct.x - (cb2[4] as Vector3).x, ct.z - (cb2[4] as Vector3).z).length(), _pil.pente_long])
			_cap("obstacle_%d" % _ci)
			_ci += 1
			_aller(51)
		11:
			if _f - _t < 90:
				return
			var sk2: SkieurJoueur = _main.skieur
			var h: float = relief.hauteur_sol(sk2.global_position.x, sk2.global_position.z)
			_verif("skieur posé au sol à côté", absf(sk2.global_position.y - h) < 0.5
				and sk2.global_position.distance_to(_p_arret) < 6.0, "%.2f m du sol" % (sk2.global_position.y - h))
			_verif("dameuse restée arrêtée", (_dam["noeud"] as Node3D).global_position.distance_to(_p_arret) < 0.3,
				"%.2f m" % (_dam["noeud"] as Node3D).global_position.distance_to(_p_arret))
			_verif("on peut y remonter", _pil.peut_monter())
			# treuil : une dameuse sur la piste la plus raide près du skieur, prise en main, treuil accroché
			var pr: Array = dm.piste_raide_pres(_main.skieur.global_position, 3000.0)
			if pr.is_empty():
				print("       (pas de piste raide près du skieur : treuil non essayé)")
				_fin()
				return
			var en2: Dictionary = dm.forcer(int(pr[0]), float(pr[1]), 1.0)
			_main.skieur.global_position = (en2["noeud"] as Node3D).global_transform * Vector3(-3.6, 0.0, 0.0)
			en2["frein"] = 0.0                       # (arrêtée pour le piéton : Dameuses._retenir, banc des règles)
			_verif("monter dans une autre dameuse", _pil.monter(en2))
			_dam = en2
			if bool(en2["treuil"]):
				_pil.commande("treuil")              # (treuillée par l'IA : on décroche d'abord)
			var t2: String = _pil.commande("treuil")
			_verif("treuil accroché à l'ancrage le plus proche, en amont", bool(en2["treuil"])
				and (en2["ancre"] as Vector3).y > (en2["noeud"] as Node3D).global_position.y + 5.0, t2)
			_pil.commande_banc = Vector2(0.0, 0.0)
			_aller(12)
		12:
			if _f - _t < 60:
				return
			_verif("câble tendu de la flèche à l'ancrage", (_dam["pts"] as PackedVector3Array).size() > 2)
			_cap("treuil")
			_main.agir()
			_verif("descendu", not _pil.a_bord)
			# un autre joueur (simulé) pilote une dameuse à 30 m : dessinée ici, pas pour nous
			var rc: ReseauClient = _main.reseau_client()
			var pd: Vector3 = _main.skieur.global_position + Vector3(30.0, 0.0, 0.0)
			pd.y = relief.hauteur_sol(pd.x, pd.z)
			rc.pairs[987] = {"nom": "Essai", "c": Color(1, 1, 1), "snaps": [{"tc": 0.0, "p": [pd.x, pd.y, pd.z],
				"dam": [pd.x, pd.y, pd.z, 0.5, 0.0, 1.0, 1, -1, 1]}], "rendu": {}, "choix": ""}
			_p0 = pd
			_aller(13)
		13:
			if _f - _t < 30:
				return
			var rc2: ReseauClient = _main.reseau_client()
			var dd: Dictionary = _pil._distantes.get(987, {})
			_verif("réseau : la dameuse pilotée par l'autre est dessinée chez nous", not dd.is_empty()
				and (dd["noeud"] as Node3D).global_position.distance_to(_p0) < 0.5)
			_main.skieur.global_position = (dd["noeud"] as Node3D).global_transform * Vector3(-3.6, 0.0, 0.0) if not dd.is_empty() else _p0
			# (22/12/2026) à côté de la dameuse d'un autre : on monte à une place passager, sans les commandes
			_verif("réseau : à côté de la dameuse d'un autre, place passager", _pil.peut_monter() and _pil.monter(dd)
				and _pil.passager and not _pil.a_bord)
			_pil.descendre_passager("")
			_verif("réseau : passager redescendu à pied", not _pil.passager and not _main.skieur.embarque)
			var et: Array = _pil.etat_reseau()
			_verif("réseau : état envoyé (position, cap, lame, fraise, gyrophare)", et.size() == 9)
			rc2.pairs.erase(987)
			_aller(14)
		14:
			if _f - _t < 10:
				return
			_verif("réseau : l'autre parti, sa dameuse retirée", _pil.n_distantes() == 0)
			_fin()


# --- obstacles réels (--obstacles) ---------------------------------------------------------------------------------

## Sol peu pentu entre deux points (la dameuse grimpe 33°, mais on veut un heurt, pas une glissade).
func _plat(a: Vector3, b: Vector3) -> bool:
	var rel = _main.relief
	var ha: float = rel.hauteur_sol(a.x, a.z)
	var hb: float = rel.hauteur_sol(b.x, b.z)
	return absf(ha - hb) < Vector2(a.x - b.x, a.z - b.z).length() * 0.25


## Une approche dégagée vers `c` (rayon r) : départ à r + 16 m, rien ne doit la heurter avant r + marge.
## [départ, cap] ou [].
func _approche(c: Vector3, r: float, marge: float, dirs: Array = []) -> Array:
	if dirs.is_empty():
		for k in range(16):
			dirs.append(Vector2(cos(TAU * k / 16.0), sin(TAU * k / 16.0)))
	for d in dirs:
		var dv: Vector2 = (d as Vector2).normalized()
		var s: Vector3 = c + Vector3(dv.x, 0.0, dv.y) * (r + 16.0)
		if not _plat(s, c):
			continue
		var yaw: float = atan2(dv.x, dv.y)
		var libre: bool = true
		var dist: float = r + 16.0
		while dist > r + marge and libre:
			var p: Vector3 = c + Vector3(dv.x, 0.0, dv.y) * dist
			p.y = _main.relief.hauteur_sol(p.x, p.z)
			if _pil._heurte(p, yaw):
				libre = false
			dist -= 1.0
		if libre:
			return [s, yaw]
	return []


func _chercher_cibles(c0: Vector3) -> Array:
	var out: Array = []
	var bx: float = DameusePilote.BOITE.x * 0.5
	var bz: float = DameusePilote.BOITE.z * 0.5
	# 1. un arbre de la forêt, à l'orée (approche dégagée), le plus près du skieur
	var rel = _main.relief
	if rel.fin != null and rel.fin.foret != null:
		var fo: ReliefForet = rel.fin.foret
		var trouve: bool = false
		for anneau in range(0, 12):
			if trouve:
				break
			for k in range(maxi(1, anneau * 8)):
				var a: float = TAU * k / maxi(1, anneau * 8)
				var q: Vector2 = Vector2(c0.x, c0.z) + Vector2(cos(a), sin(a)) * anneau * 150.0
				var t: PackedFloat32Array = fo.troncs_pres(q, 60.0)
				for i in range(0, mini(t.size(), 400), 2):
					var ct: Vector3 = Vector3(t[i], 0.0, t[i + 1])
					ct.y = rel.hauteur_sol(ct.x, ct.z)
					var ap: Array = _approche(ct, DameusePilote.R_TRONC, bz + 0.6)
					if not ap.is_empty():
						out.append(["arbre", ct, DameusePilote.R_TRONC, "arbre", ap[0], ap[1], bx - 0.2])
						trouve = true
						break
				if trouve:
					break
	# 2. un bâtiment du décor du PC
	var dc: Node = _main.get("decor")
	if dc != null:
		var meilleur: Array = []
		var dmin: float = INF
		var cases: Dictionary = dc.get("_cases_det")
		for kc in cases:
			if ((Vector2(kc) + Vector2(0.5, 0.5)) * DecorPC.CASE_DET).distance_to(Vector2(c0.x, c0.z)) > 2500.0:
				continue
			for bt in cases[kc]:
				var pts: PackedVector2Array = bt[0]
				var cen: Vector2 = Vector2.ZERO
				for p in pts:
					cen += p
				cen /= pts.size()
				var rr: float = 0.0
				for p in pts:
					rr = maxf(rr, p.distance_to(cen))
				var dd: float = cen.distance_to(Vector2(c0.x, c0.z))
				if rr > 4.0 and rr < 25.0 and dd < dmin:
					var cb: Vector3 = Vector3(cen.x, rel.hauteur_sol(cen.x, cen.y), cen.y)
					var ap2: Array = _approche(cb, rr, bz + 0.6)
					if not ap2.is_empty():
						dmin = dd
						# plancher : le centre de la dameuse ne doit pas entrer dans le contour (ni y être près)
						meilleur = ["bâtiment", cb, rr, "bati", ap2[0], ap2[1], 1.0]
		if not meilleur.is_empty():
			out.append(meilleur)
	# 3 et 4. un pylône (au milieu d'une ligne) et la gare aval d'un télésiège ou d'une télécabine
	var py_ok: bool = false
	var ga_ok: bool = false
	var lignes: Array = (_main.remontees.lignes as Array).duplicate()
	lignes.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[1] as Vector3).distance_to(c0) < (b[1] as Vector3).distance_to(c0))
	for e in lignes:
		var lg: Node3D = e[0]
		if not (lg is LigneRemontee) or (lg as LigneRemontee).teleski():
			continue
		var lr: LigneRemontee = lg
		if not py_ok:
			for i in range(1, lr.pylones.size() - 1):
				var d: float = float(lr.pylones[i]["d"])
				var pp: Vector3 = lr.global_transform * Vector3(0.0, 0.0, -d)
				pp.y = rel.hauteur_sol(pp.x, pp.z)
				var ax: Vector3 = lr.global_basis.x
				var ap3: Array = _approche(pp, 1.3, bz + 0.6, [Vector2(ax.x, ax.z), Vector2(-ax.x, -ax.z)])
				if not ap3.is_empty():
					out.append(["pylône %s P%d" % [lr.nom_ligne, lr.numero_pylone(i)], pp, 1.3, "decor", ap3[0], ap3[1], bx - 0.2])
					py_ok = true
					break
		if not ga_ok:
			# la gare aval sous son carénage (à 3,9 m au Bollin : la boîte de heurt monte au-dessus de la flèche), abordée
			# de côté ou par l'avant ; puis la cabine du conducteur
			var pc: Vector3 = lr.global_transform * Vector3(0.0, 0.0, minf(lr.L_FREIN, lr.l_gare * 0.4))
			pc.y = rel.hauteur_sol(pc.x, pc.z)
			var bx2: Vector3 = lr.global_basis.x
			var bz2: Vector3 = lr.global_basis.z
			var ap5: Array = _approche(pc, 5.0, bz + 0.6, [Vector2(bx2.x, bx2.z), Vector2(-bx2.x, -bx2.z), Vector2(-bz2.x, -bz2.z)])
			if not ap5.is_empty():
				out.append(["gare aval %s (sous le carénage)" % lr.nom_ligne, pc, 5.0, "decor", ap5[0], ap5[1], 1.0])
			var pg: Vector3 = lr.global_transform * lr._pos_cabine_conducteur(true)
			pg.y = rel.hauteur_sol(pg.x, pg.z)
			if not _bati_en(pg + Vector3(0.0, 1.5, 0.0)):
				print("       (gare aval %s : pas de cabine du conducteur bâtie à sa place)" % lr.nom_ligne)
				pg = Vector3.INF
			var ax2: Vector3 = lr.global_basis.x
			var az2: Vector3 = lr.global_basis.z
			var ap4: Array = [] if pg == Vector3.INF else _approche(pg, 1.8, bz + 0.6, [Vector2(ax2.x, ax2.z), Vector2(-ax2.x, -ax2.z), Vector2(az2.x, az2.z),
				Vector2(-az2.x, -az2.z)])
			if not ap4.is_empty() and pg != Vector3.INF:
				out.append(["gare aval %s (cabine du conducteur)" % lr.nom_ligne, pg, 1.8, "decor", ap4[0], ap4[1], 1.0])
				ga_ok = true
		if py_ok and ga_ok:
			break
	return out


## Un corps du décor (CollisionsJeu.COUCHE_DECOR) dans un cube de 1 m autour de p ?
func _bati_en(p: Vector3) -> bool:
	var f := BoxShape3D.new()
	f.size = Vector3.ONE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = f
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = CollisionsJeu.COUCHE_DECOR
	return not (_dam["noeud"] as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
