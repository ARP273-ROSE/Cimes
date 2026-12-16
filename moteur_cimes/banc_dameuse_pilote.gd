## Banc de la dameuse pilotée (DameusePilote, 16/12/2026) : la nuit, une dameuse posée sur une piste peu pentue près
## du skieur ; à pied à côté, AGIR (E) fait monter au poste ; elle avance de 100 m, braque, baisse la fraise (trace
## damée), lame, gyrophare, phares ; AGIR fait descendre et elle reste arrêtée. Vérifie la position, l'absence de chute,
## la tenue au sol (aucun point de contact enfoncé, aucun flottement), la vitesse (≤ 20 km/h).
## Avant, le jour : une dameuse garée, montée, conduite, laissée ; la nuit elles rentrent. Ensuite : un mur posé
## devant (couche du décor) l'arrête sans qu'elle le traverse ; deux leviers en sens contraires la font pivoter sur
## place ; un autre joueur simulé qui pilote une dameuse : elle est dessinée chez nous, on ne peut pas y monter.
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


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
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
	if _f > 60 * 400:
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
			_main.skieur.global_position = pk + Vector3(0.0, 1.0, 12.0)
			_aller(21)
		21:
			if _f - _t < 150:
				return
			_verif("le jour : dameuses garées autour du skieur", dm.garees.size() >= 2 and dm.engins.is_empty(),
				"%d garées, %d au travail" % [dm.garees.size(), dm.engins.size()])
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
			_verif("la nuit : les garées rentrent (rien ne change la nuit)", dm.garees.is_empty() and dm.actives,
				"%d garées" % dm.garees.size())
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
			if _f - _t < 5:
				return
			_verif("à côté de la dameuse : on peut monter", _pil.peut_monter())
			var en: Dictionary = _pil.dameuse_proche()
			if not en.is_empty():
				_dam = en                       # (une autre a pu passer plus près)
			_main.agir()                          # E
			_verif("E : à bord, au poste de conduite", _pil.a_bord and _main.skieur.embarque and not _main.skieur.visible)
			_aller(5)
		5:
			if _f - _t < 20:
				return
			_verif("caméra du poste de conduite", _main.get_viewport().get_camera_3d() == _pil._cam and _main.skieur.premiere_personne)
			var r2: Node3D = _dam["noeud"]
			_verif("arrêtée sous la main (leviers au neutre)", absf(_pil.vitesse) < 0.05, "%.2f m/s" % _pil.vitesse)
			_p0 = r2.global_position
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
			_verif("vitesse ≤ 20 km/h", _v_max * 3.6 <= 20.05 and _v_max * 3.6 > 18.0, "%.1f km/h" % (_v_max * 3.6))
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
			_verif("réseau : un seul pilote (pas de place pour nous)", not _pil.peut_monter() and not _pil.monter(dd))
			var et: Array = _pil.etat_reseau()
			_verif("réseau : état envoyé (position, cap, lame, fraise, gyrophare)", et.size() == 9)
			rc2.pairs.erase(987)
			_aller(14)
		14:
			if _f - _t < 10:
				return
			_verif("réseau : l'autre parti, sa dameuse retirée", _pil.n_distantes() == 0)
			_fin()
