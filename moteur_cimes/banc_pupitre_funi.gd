## Banc du pupitre du funiculaire Perce-Neige dans Cimes seul (sans programme PC) : arrivée à ski, pupitre à la gare, à
## bord, en MODE CONDUITE, par de VRAIS clics ; puis le pupitre d'une remontée voisine. Avec --sortie= : images (écran requis).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pupitre_funi.gd -- --mode=normal --meteo=beau --depart=domaine --station=X.cimes
## Sortie : BANC_PUPITRE_FUNI OK / ECHEC.
extends "res://cimes/banc_pupitre.gd"

const TAILLES: Array = [[1920, 1080], [2560, 1440], [3840, 2160], [1180, 820]]
var _sortie: String = ""


func _t(s: String) -> bool:
	return await _presser([s])


func _image(nom: String) -> void:
	if _sortie == "":
		return
	for t in (TAILLES.slice(0, 1) if "--decor" in OS.get_cmdline_user_args() else TAILLES):
		get_root().size = Vector2i(t[0], t[1])
		# (la souris hors des boutons : son info-bulle, à côté du curseur, restait en travers de l'image)
		var sm: InputEventMouseMotion = InputEventMouseMotion.new()
		sm.position = get_root().get_visible_rect().size * Vector2(0.5, 0.92)
		sm.global_position = sm.position
		get_root().push_input(sm, true)
		await _images(12)
		GlisserPanneau.borner(_poste)
		await _images(3)
		_textes("%s %d × %d" % [nom, t[0], t[1]])
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png("%s_%s_%d.png" % [_sortie, nom, t[0]])
	get_root().size = Vector2i(1600, 900)
	await _images(6)


func _textes(quoi: String) -> void:
	var trop: Array = []
	for n in _poste.find_children("*", "Control", true, false):
		var c: Control = n
		if (c is Button or c is Label) and c.is_visible_in_tree():
			var m: Vector2 = c.get_minimum_size()
			if m.x > c.size.x + 0.5 or m.y > c.size.y + 0.5:
				trop.append(c.get("text"))
	var r: Rect2 = _poste.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _poste.size)
	_verif(quoi + " : textes entiers, pupitre dans l'écran", trop.is_empty() and get_root().get_visible_rect().grow(1.0).encloses(r), "%s %s" % [r, ", ".join(trop)])


func _jouer() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
	while not (_main.mode_skieur and _main.skieur != null and _main.skieur.actif and _main.remontees != null and _main.remontees.pret):
		await process_frame
	while get_root().get_node_or_null("CimesPorte") != null and get_root().get_node("CimesPorte").get("_voile") != null:
		await process_frame
	_main.commandes_skieur.pique_coupee = true
	var pf: Node = _main.pupitre_funi
	if not _verif("pupitre du funiculaire présent", pf != null):
		_fin()
		return
	var ph: TrainPhysics = _main.physics
	var ao: AutoOperator = _main.auto_operator
	var cs: CommandesSkieur = _main.commandes_skieur
	_poste = pf.panneau
	_verif("arrivée à ski, le pupitre du funiculaire est fermé et sa barre cachée", not _poste.visible and not pf._barre.visible)
	await _images(5)
	_verif("service automatique du funiculaire en marche", ao.enabled)
	# à la gare du bas
	var d: Array = _main.funi.depart_en_gare()
	_main.skieur.activer(d[0], d[1])
	_verif("près du funiculaire, le bouton PUPITRE paraît", await _attendre(func() -> bool: return cs._b_poste.visible and cs._au_funiculaire, 20.0),
		"en gare %s, place %s, pour %s, ligne %s, funival %s" % [_main.skieur_au_perce_neige(), _main.skieur.global_position, d[0], cs.poste.ligne, _main.remontees.funival_ou(_main.skieur.global_position)])
	await _clic(cs._b_poste)
	if not _verif("PUPITRE ouvre celui du funiculaire", _poste.visible):
		_fin()
		return
	await _images(20)
	_textes("à la gare")
	await _image("gare")
	if _sortie != "":
		await _planche(pf, cs)
		_fin()
		return
	# service auto : la rame part, puis ARRÊT reprend la main
	_verif("la rame part en AUTO", await _attendre(func() -> bool: return absf(ph.v) > 3.0, 240.0), "v %.1f" % ph.v)
	_verif("ARRÊT en AUTO", await _t("ARRÊT") and not ao.enabled and ph.speed_cmd == 0.0)
	_verif("ARRÊT immobilise la rame", await _attendre(func() -> bool: return absf(ph.v) < 0.05, 90.0), "v %.2f" % ph.v)
	await _tenir_clic("+", 180)
	_verif("+ remonte la consigne", ph.speed_cmd > 0.9, "%.2f" % ph.speed_cmd)
	_verif("la rame repart", await _attendre(func() -> bool: return absf(ph.v) > 2.0, 60.0), "v %.1f" % ph.v)
	await _tenir_clic("−", 60)
	_verif("− baisse la consigne", ph.speed_cmd < 0.8, "%.2f" % ph.speed_cmd)
	var v0: float = absf(ph.v)
	await _tenir_clic("FREIN (MAINTENIR)", 120)
	_verif("FREIN ralentit", absf(ph.v) < v0, "%.1f vers %.1f" % [v0, absf(ph.v)])
	_verif("FREIN relâché", not ph.manual_brake_held)
	_verif("ARRÊT ÉLECTRIQUE", await _t("ARRÊT ÉLECTRIQUE") and ph.arret_elec)
	_verif("ARRÊT ÉLECTRIQUE relâché", await _t("ARRÊT ÉLECTRIQUE") and not ph.arret_elec)
	_verif("ARRÊT D'URGENCE", await _t("ARRÊT D'URGENCE") and ph.emergency)
	_verif("urgence : immobile", await _attendre(func() -> bool: return absf(ph.v) < 0.05, 40.0))
	await _images(4)
	_verif("PORTES en ligne : dit pourquoi", await _t("OUVRIR PORTES") and not ph.doors_open and pf._info.visible, pf._info.text)
	_verif("URGENCE relâchée", await _t("RELÂCHER L'URGENCE") and not ph.emergency)
	var sens: int = ph.direction
	_verif("INVERSER", await _t("INVERSER") and ph.direction == -sens)
	_verif("PRÊT / DÉPART repart", await _t("PRÊT / DÉPART") and await _attendre(func() -> bool: return absf(ph.v) > 1.0, 60.0), pf._info.text)
	for x in [["PHARES", func() -> bool: return ph.lights_head], ["ÉCL. CABINE", func() -> bool: return ph.lights_cabin], ["ÉCL. TUNNEL", func() -> bool: return _main.tunnel_lights_on],
			["VEILLE", func() -> bool: return pf.veille]]:
		var av: bool = x[1].call()
		_verif(x[0], await _t(x[0]) and x[1].call() != av)
	_verif("la veille arrête la rame sans action", await _attendre(func() -> bool: return ph.arret_elec, 30.0), pf._info.text)
	await _t("ARRÊT ÉLECTRIQUE")
	await _t("VEILLE")
	for o in ["ANNONCES", "PANNES", "PARTIE", "GARE ET RAME", "JOURNAL", "FICHE", "VUE 2D", "MANUEL"]:
		_verif(o + " s'ouvre", await _t(o) and pf._annexe.visible)
		await _images(8)
		_textes(o)
		await _image(o.to_lower().replace(" ", "_"))
		if o == "ANNONCES":
			_verif("langue des annonces", await _t("ENGLISH") and _main.announcements.lang == "en")
			await _images(4)
			await _t("FRANÇAIS")
		elif o == "PANNES":
			var fm: FaultManager = _main.fault_manager
			_verif("panne au hasard", await _t("AU HASARD") and fm.is_active())
			await _images(6)
			_textes("panne en cours")
			await _image("panne")
			fm.clear_active(true)
			_verif("réparer sans panne : dit pourquoi", await _t("RÉPARER") and pf._info.visible, pf._info.text)
		elif o == "PARTIE":
			_verif("défi", await _t("DÉFI") and _main.run_mode == "challenge")
			await _images(4)
			_verif("partie normale", await _t("NORMALE") and _main.run_mode == "normal")
			await _images(4)
	# nouveau départ d'en haut, puis pilote auto d'un voyage
	ph.speed_cmd = 0.0
	ph.release_emergency()
	await _attendre(func() -> bool: return absf(ph.v) < 0.05, 90.0)
	await _t("GARE ET RAME")
	await _images(6)
	await _t("GRANDE MOTTE")
	await _images(6)
	_verif("COMMENCER ICI", await _t("COMMENCER ICI") and ph.s > 3000.0 and ph.doors_open, pf._info.text)
	await _t("GARE ET RAME")
	_verif("PILOTE AUTO", await _t("PILOTE AUTO") and pf.pilote_auto, pf._info.text)
	_verif("le pilote auto fait le voyage", await _attendre(func() -> bool: return ph.finished or not pf.pilote_auto, 700.0) and ph.finished, "s %.0f" % ph.s)
	_verif("il ouvre les portes et rend la main", await _attendre(func() -> bool: return not pf.pilote_auto, 60.0) and ph.doors_open)
	_verif("AUTO remis", await _t("MANUEL") and ao.enabled)
	# son : bouton, moins fort, silence, puis comme avant
	var son: GDScript = load("res://scripts/panneau_son.gd")
	var n0: float = son.niveau
	_verif("SON s'ouvre", await _clic(_bouton(cs, ["SON"])) and _main._panneau_son.visible)
	son.regler(0.8)
	_verif("volume moins fort", await _clic(_bouton(_main._panneau_son, ["−"])) and absf(son.niveau - 0.7) < 0.001 and AudioServer.get_bus_volume_db(0) < -5.0)
	_verif("son coupé", await _clic(_bouton(_main._panneau_son, ["COUPER LE SON"])) and AudioServer.is_bus_mute(0))
	await _images(3)
	_verif("son rendu", await _clic(_bouton(_main._panneau_son, ["RENDRE LE SON"])) and not AudioServer.is_bus_mute(0))
	await _clic(_bouton(_main._panneau_son, ["FERMER"]))
	son.regler(n0)
	# mode conduite
	_verif("MODE CONDUITE offert", await _clic(_bouton(cs, ["MODE CONDUITE"])))
	await _images(30)
	_verif("au poste : pupitre ouvert, barre visible", not _main.mode_skieur and _poste.visible and pf._barre.visible)
	await _image("conduite")
	_verif("au poste, ARRÊT D'URGENCE en AUTO", await _t("ARRÊT D'URGENCE") and ph.emergency and not ao.enabled)
	await _images(60 * 20)
	_verif("l'urgence tient (20 s)", ph.emergency)
	await _t("RELÂCHER L'URGENCE")
	_verif("retour au skieur", await _clic(_bouton(pf._barre, ["MODE SKIEUR (F9)"])) and _main.mode_skieur and not pf._barre.visible)
	_fin()


func _tenir_clic(texte: String, n: int) -> void:
	var b: Button = _bouton(_poste, [texte])
	if not _verif("bouton " + texte, b != null):
		return
	var c: Vector2 = b.get_global_transform_with_canvas() * (b.size * 0.5)
	for bas in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = bas
		e.position = c
		e.global_position = c
		get_root().push_input(e, true)
		await _images(n if bas else 2)


## Images seules (écran requis) : à la gare, chaque volet, une panne, puis au poste de conduite et ses commandes.
func _planche(pf: Node, cs: CommandesSkieur) -> void:
	if "--decor" in OS.get_cmdline_user_args():       # (la station derrière, en 1080p : à quai, puis la vue 2D et la conduite)
		await _images(30)
		await _image("gare")
		pf._ouvrir("vue")
		await _images(20)
		await _image("vue")
		pf._ouvrir("")
		await _clic(_bouton(cs, ["MODE CONDUITE"]))
		await _images(40)
		await _image("conduite")
		return
	get_root().disable_3d = true
	for o in ["annonces", "pannes", "partie", "depart", "journal", "fiche", "vue", "manuel"]:
		pf._ouvrir(o)
		await _images(8)
		await _image(o)
		if o == "vue":
			var v: Control = pf._annexe_corps.get_child(pf._annexe_corps.get_child_count() - 1)
			v.grossir(9.0)
			await _images(10)
			await _image("vue_pres")
			v.zoom = 1.0
			v.en_plan = true
			await _images(10)
			await _image("vue_plan")
	pf._ouvrir("")
	_main.fault_manager.trigger("tension")
	await _images(8)
	await _image("panne")
	_main.fault_manager.clear_active(true)
	get_root().disable_3d = false
	await _clic(_bouton(cs, ["MODE CONDUITE"]))
	await _images(40)
	await _image("conduite")
