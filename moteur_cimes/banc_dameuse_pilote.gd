## Banc de la dameuse pilotée (DameusePilote, 16/12/2026) : la nuit, une dameuse posée sur une piste peu pentue près
## du skieur ; à pied à côté, AGIR (E) fait monter au poste ; elle avance de 100 m, braque, baisse la fraise (trace
## damée), lame, gyrophare, phares ; AGIR fait descendre et elle reste arrêtée. Vérifie la position, l'absence de chute,
## la tenue au sol (aucun point de contact enfoncé, aucun flottement), la vitesse (≤ 20 km/h).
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
	var img: Image = get_root().get_texture().get_image()
	img.save_png(_capture + "_" + nom + ".png")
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
			HeureJeu.regler(2026, 2, 15, 22, 0, 1.0, false)
			_main.basculer_skieur()
			_aller(1)
		1:
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _f - _t < 60:
				return
			_main._t_jour = 0.0
			_aller(2)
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
			_cap("poste_arret")
			_p0 = r2.global_position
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
			_fin()
