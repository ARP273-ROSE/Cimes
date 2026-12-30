## Banc du pupitre des remontées : de VRAIS clics (événements de souris envoyés à la fenêtre) sur chaque bouton, une
## remontée de chaque type de la station, à pied à la gare puis à bord.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pupitre.gd -- --mode=normal --depart=domaine --station=X.cimes
##       --meteo=beau [--lignes=cle1,cle2] [--groupes=tsd,tcd]
## Sortie : BANC_PUPITRE OK / ECHEC.
extends SceneTree

var _main: Node = null
var _ok: bool = true
var _lignes: PackedStringArray = []
var _groupes: PackedStringArray = []
var _poste: Control = null
var _rate: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--groupes="):
			_groupes = a.trim_prefix("--groupes=").split(",", false)
	get_root().size = Vector2i(1600, 900)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_jouer.call_deferred()


func _verif(quoi: String, bon: bool, detail: String = "") -> bool:
	_ok = _ok and bon
	if not bon:
		_rate.append(quoi)
	print("  %s : %s%s" % ["OK" if bon else "ÉCHEC", quoi, "" if detail == "" else " (" + detail + ")"])
	return bon


func _images(n: int) -> void:
	for i in range(n):
		await process_frame


## Clic de souris au milieu du bouton, par la fenêtre, comme le joueur. Faux si le bouton est caché ou hors de l'écran.
func _clic(b: Control) -> bool:
	if b == null or not b.is_visible_in_tree():
		return false
	var c: Vector2 = b.get_global_transform_with_canvas() * (b.size * 0.5)
	if not get_root().get_visible_rect().has_point(c):
		return false
	for bas in [true, false]:
		var m: InputEventMouseMotion = InputEventMouseMotion.new()
		m.position = c
		m.global_position = c
		get_root().push_input(m, true)
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = bas
		e.position = c
		e.global_position = c
		get_root().push_input(e, true)
		await _images(2)
	return true


func _bouton(n: Node, textes: Array) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and String((b as Button).text).replace("\n", " ") in textes:
			return b
	return null


func _presser(textes: Array) -> bool:
	return await _clic(_bouton(_poste, textes))


func _attendre(quoi: Callable, s: float) -> bool:
	for i in range(int(s * 60.0)):
		if quoi.call():
			return true
		await process_frame
	return false


func _jouer() -> void:
	var t0: int = Time.get_ticks_msec()
	while not (_main.mode_skieur and _main.skieur != null and _main.skieur.actif and _main.remontees != null and _main.remontees.pret):
		if Time.get_ticks_msec() - t0 > 900000:
			_verif("station chargée", false)
			_fin()
			return
		await process_frame
	while get_root().get_node_or_null("CimesPorte") != null and get_root().get_node("CimesPorte").get("_voile") != null:
		await process_frame
	_main.commandes_skieur.pique_coupee = true
	var vus: Dictionary = {}
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		var g: String = ExploitationRemontee.groupe_de(lg)
		if not _lignes.is_empty() and not String(lg.name) in _lignes:
			continue
		if _lignes.is_empty() and (vus.has(g) or lg.jumelee != null or (not _groupes.is_empty() and not g in _groupes)):
			continue
		vus[g] = true
		await _essayer(lg, g)
	_verif("au moins une remontée essayée", not vus.is_empty())
	_fin()


func _fin() -> void:
	for r in _rate:
		print("  RATÉ ", r)
	print("BANC_PUPITRE " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _etat(lg: LigneRemontee) -> String:
	return "%s, %.2f m/s, %s" % [lg.etat, lg.vitesse_reelle, lg.exploitation().mode]


func _essayer(lg: LigneRemontee, g: String) -> void:
	print("=== %s (%s, %s)" % [lg.nom_ligne, lg.name, g])
	var cs: CommandesSkieur = _main.commandes_skieur
	_main.aller_a_remontee(lg)
	if lg.lien(true) != null and lg.lien(true) != lg:       # (deuxième tronçon : la dépose se fait en bas du premier)
		await _images(10)
		var pg: Vector3 = lg.global_transform * Vector3(lg.voie * 0.5 + 4.0, lg.terrain(0.0) + 0.5, 6.0)
		_main.skieur.activer(pg, 0.0)
	var ex: ExploitationRemontee = lg.exploitation()
	ex.hasard = false
	# gares côte à côte : le pupitre s'ouvre sur la plus proche, le bouton passe à la voisine
	await _attendre(func() -> bool: return lg.pret and lg.roule and cs.poste.ligne != null, 90.0)
	await _images(40)
	for k in range(6):
		if cs.poste.ligne == lg:
			break
		if not cs.poste.visible:
			await _clic(cs.get("_b_poste"))
		await _images(5)
		await _clic(cs.poste.get("_b_autre"))
		await _images(40)
	if not _verif(g + " : pupitre de la bonne remontée", await _attendre(func() -> bool: return lg.pret and lg.roule and cs.poste.ligne == lg, 90.0),
			str(cs.poste.ligne.name) if cs.poste.ligne != null else "aucune"):
		return
	_poste = cs.poste
	if not _poste.visible:
		await _clic(cs.get("_b_poste"))
	if not _verif(g + " : le bouton PUPITRE l'ouvre", _poste.visible):
		return
	await _images(20)
	# tout tient dans l'écran, aucun texte coupé
	var ecran: Rect2 = get_root().get_visible_rect()
	var r: Rect2 = _poste.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _poste.size)
	_verif(g + " : pupitre entier dans l'écran", ecran.grow(1.0).encloses(r), "%s, échelle %.2f" % [r, _poste.scale.x])
	var coupes: Array = []
	for b in _poste.find_children("*", "Button", true, false):
		var bt: Button = b
		if bt.is_visible_in_tree() and bt.text != "":
			var besoin: Vector2 = bt.get_theme_font("font").get_multiline_string_size(bt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bt.get_theme_font_size("font_size"))
			if besoin.x > bt.size.x or besoin.y > bt.size.y or bt.clip_text:
				coupes.append(bt.text)
	_verif(g + " : aucun bouton au texte coupé", coupes.is_empty(), ", ".join(coupes))
	var va: bool = lg.vaetvient()
	# la ligne roule en service automatique
	await _attendre(func() -> bool: return lg.vitesse_reelle > 0.3, 120.0)
	_verif(g + " : marche en AUTO", ex.mode == "auto" and lg.vitesse_reelle > 0.3, _etat(lg))
	_verif(g + " : clic ARRÊT", await _presser(["ARRÊT"]))
	_verif(g + " : ARRÊT en AUTO arrête la remontée", await _attendre(func() -> bool: return lg.vitesse_reelle <= 0.0, 60.0) and ex.mode == "manuel", _etat(lg))
	await _images(60 * 30)
	_verif(g + " : elle reste arrêtée (30 s)", lg.vitesse_reelle <= 0.0, _etat(lg))
	_verif(g + " : clic DÉMARRER", await _presser(["DÉMARRER"]))
	_verif(g + " : DÉMARRER repart", await _attendre(func() -> bool: return lg.vitesse_reelle > 0.5, 90.0), _etat(lg))
	for k in range(LigneRemontee.CRANS.size()):
		_verif(g + " : vitesse " + LigneRemontee.NOMS_CRANS[k], await _presser([LigneRemontee.NOMS_CRANS[k]]) and lg.cran == k)
	_verif(g + " : clic ARRÊT D'URGENCE", await _presser(["ARRÊT D'URGENCE"]) and lg.etat == "urgence", _etat(lg))
	_verif(g + " : arrêt d'urgence, immobile", await _attendre(func() -> bool: return lg.vitesse_reelle <= 0.0, 30.0), _etat(lg))
	await _images(5)
	_verif(g + " : RÉARMER", await _presser(["RÉARMER"]) and lg.etat == "arret", _etat(lg))
	_verif(g + " : repart après l'urgence", await _presser(["DÉMARRER"]) and await _attendre(func() -> bool: return lg.vitesse_reelle > 0.5, 90.0), _etat(lg))
	_verif(g + " : retour en AUTO", await _presser(["MANUEL", "AUTO"]) and ex.mode == "auto", ex.mode)
	# pannes : au hasard ; coupure du réseau et moteur de secours ; tout réparer
	var n: int = ex.pannes.size() + ex.phys.causes.size()
	_verif(g + " : PANNE", await _presser(["PANNE", "PANNE AU HASARD"]) and (ex.pannes.size() + ex.phys.causes.size() > n or not ex._refus_panne.is_empty()))
	await _presser(["TOUT RÉPARER ET REPARTIR", "TOUT RÉPARER"])
	ex.depanner()
	await _images(5)
	for id in PannesRemontees.du_groupe(g):
		if PannesRemontees.P[id].get("secours", false):
			ex.declarer(id)
			await _images(5)
			_verif(g + " : SECOURS à la coupure du réseau", await _presser(["SECOURS"]) and ex.secours, id)
			break
	if ex.secours:
		_verif(g + " : TOUT RÉPARER", await _presser(["TOUT RÉPARER ET REPARTIR", "TOUT RÉPARER"]) and ex.pannes.is_empty() and ex.mode == "auto")
	if "eclairage" in ex.commandes_vehicule():
		var av: int = ex.eclairage_force
		_verif(g + " : ÉCLAIRAGE", await _presser(["ÉCL. CABINE", "ÉCLAIRAGE"]) and ex.eclairage_force != av)
	ex.depanner()
	ex.eclairage_force = -1
	await _attendre(func() -> bool: return lg.vitesse_reelle > 0.3, 90.0)
	# à bord : le même pupitre arrête la remontée où l'on est
	if not va:
		_main.aller_a_remontee(lg)
		var monte: bool = await _attendre(func() -> bool:
			if _main.remontees.a_bord.is_empty() and not lg.teleski() and not lg is Funival and not "--marche" in OS.get_cmdline_user_args():
				# (assis d'office dans le véhicule qui se présente : marcher jusqu'au quai n'est pas l'objet de ce banc)
				var c: Array = lg.vehicules_a_embarquer(true)
				if not c.is_empty():
					if lg.famille.begins_with("cabine"):
						_main.remontees._asseoir_cabine(lg, int(c[0]), 0, "gare_aval", false)
					else:
						_main.remontees._asseoir_siege(lg, int(c[0]), 0, true)
			elif _main.remontees.a_bord.is_empty():
				_main.skieur.entree = Vector2(0.0, 1.0)
			return not _main.remontees.a_bord.is_empty(), 60.0)
		_main.skieur.entree = Vector2.ZERO
		if monte:
			await _images(120)
			if not _poste.visible:
				await _clic(cs.get("_b_poste"))
				await _images(20)
			_verif(g + " : à bord, le pupitre est celui de la remontée", _poste.visible and cs.poste.ligne == lg,
				"monté dans %s, pupitre de %s, visible %s" % [_main.remontees.a_bord[0].name if not _main.remontees.a_bord.is_empty() else "rien", cs.poste.ligne.name if cs.poste.ligne != null else "rien", _poste.visible])
			_verif(g + " : à bord, ARRÊT", await _presser(["ARRÊT"]) and await _attendre(func() -> bool: return lg.vitesse_reelle <= 0.0, 60.0), _etat(lg))
			await _presser(["DÉMARRER"])
			await _attendre(func() -> bool: return lg.vitesse_reelle > 0.3, 60.0)
		else:
			print("  (à bord : pas monté en 60 s, non essayé)")
	ex.depanner()
	await _clic(cs.get("_b_poste"))
