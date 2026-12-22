## Banc de l'aide en jeu et des touches qu'elle annonce (22/12/2026). Le jeu s'ouvre à ski, puis :
##   1. bouton AIDE : le panneau s'ouvre une seule fois, chaque rubrique a un texte en français et en anglais, FERMER le
##      ferme ; aucun texte ne dépasse la largeur de l'écran ;
##   2. touches, envoyées comme un clavier : V change de caméra UNE fois, à pied et au poste d'une dameuse ; P (REJOINDRE)
##      ne fige pas le jeu ; M montre la carte.
## Avec --dossier=D (rendu requis) : captures du panneau (chaque rubrique), de la carte, et d'une descente sur piste.
##   godot --path moteur -s cimes/banc_aide.gd -- --mode=normal --depart=domaine --station=X.cimes \
##       --heure-jeu=2026-02-15T11:00 --meteo=beau [--dossier=D] [--descente] [--piste=NOM]
## Sortie : BANC_AIDE OK / ECHEC.
extends SceneTree

const Aide: GDScript = preload("res://scripts/panneau_aide.gd")
var _main: Node = null
var _ok: bool = true
var _dossier: String = ""
var _descente: bool = false
var _piste: String = ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="):
			_dossier = a.trim_prefix("--dossier=")
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://").path_join(_dossier))
		elif a == "--descente":
			_descente = true
		elif a.begins_with("--piste="):
			_piste = a.trim_prefix("--piste=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_jouer.call_deferred()


func _verif(quoi: String, bon: bool, detail: String = "") -> void:
	_ok = _ok and bon
	print("  %s : %s%s" % ["OK" if bon else "ÉCHEC", quoi, "" if detail == "" else " (" + detail + ")"])


func _images(n: int) -> void:
	for i in range(n):
		await process_frame


func _cap(nom: String) -> void:
	if _dossier == "" or DisplayServer.get_name() == "headless":
		return
	await _images(3)
	get_root().get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("CAPTURE ", nom)


func _touche(k: Key) -> void:
	for bas in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = bas
		Input.parse_input_event(e)
		await _images(4)


func _jouer() -> void:
	var t0: int = Time.get_ticks_msec()
	while not (_main.mode_skieur and _main.skieur != null and _main.skieur.actif and _main.remontees != null and _main.remontees.pret):
		if Time.get_ticks_msec() - t0 > 240000:
			_verif("station chargée", false)
			_fin()
			return
		await process_frame
	while get_root().get_node_or_null("CimesPorte") != null and get_root().get_node("CimesPorte").get("_voile") != null \
			and Time.get_ticks_msec() - t0 < 600000:
		await process_frame
	await _images(60)
	_main.commandes_skieur.pique_coupee = true
	if _descente:
		await _descendre()
	else:
		await _panneau()
		await _touches()
	_fin()


func _fin() -> void:
	print("BANC_AIDE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _panneau() -> void:
	var cs: CommandesSkieur = _main.commandes_skieur
	var b: Button = null
	for x in cs._boutons:
		if (x as Button).get_meta("base", "") == "AIDE":
			b = x
	_verif("bouton AIDE", b != null and b.visible)
	if b == null:
		return
	b.pressed.emit()
	b.pressed.emit()
	await _images(3)
	var n: int = 0
	for c in cs.get_children():
		n += 1 if String(c.name).begins_with(Aide.NOM) else 0
	_verif("un seul panneau", n == 1, str(n))
	for l in ["fr", "en"]:
		var p: Node = cs.get_node_or_null(Aide.NOM)
		if p != null:
			p.free()
		p = Aide.ouvrir(cs, l, true)
		await _images(3)
		var t: Label = p.find_child("Texte", true, false)
		var o: Node = p.find_child("Onglets", true, false)
		_verif("rubriques " + l, o.get_child_count() == Aide.RUBRIQUES.size())
		for k in range(o.get_child_count()):
			(o.get_child(k) as Button).pressed.emit()
			await _images(2)
			_verif("%s : %s" % [l, (o.get_child(k) as Button).text], t.text.length() > 60 and t.get_global_rect().end.x <= t.get_viewport_rect().size.x,
				"%d signes, %d px de haut" % [t.text.length(), roundi(t.size.y)])
			await _cap("aide_%s_%d" % [l, k])
		(p.find_child("Fermer", true, false) as Button).pressed.emit()
		await _images(3)
		_verif("FERMER " + l, cs.get_node_or_null(Aide.NOM) == null)


func _touches() -> void:
	var sk: SkieurJoueur = _main.skieur
	var cs: CommandesSkieur = _main.commandes_skieur
	var pp: bool = sk.premiere_personne
	await _touche(KEY_V)
	_verif("V à pied : caméra changée", sk.premiere_personne != pp)
	await _touche(KEY_V)
	_verif("V à pied : caméra revenue", sk.premiere_personne == pp)
	var carte: bool = cs.carte.visible
	await _touche(KEY_M)
	_verif("M : carte", cs.carte.visible != carte)
	await _images(30)
	await _cap("carte")
	await _touche(KEY_M)
	await _touche(KEY_P)
	_verif("P : le jeu n'est pas en pause", not bool(_main.get("_paused")))
	_main.set("_paused", false)
	if bool(_main.get("avec_funiculaire")):
		# au poste du funiculaire : P met en pause, P encore en sort
		_main.basculer_skieur()
		await _images(30)
		await _touche(KEY_P)
		_verif("P en conduite : pause", bool(_main.get("_paused")))
		await _touche(KEY_P)
		_verif("P en conduite : reprise", not bool(_main.get("_paused")))
		_main.set("_paused", false)
		_main.basculer_skieur()
		await _images(120)
	# au poste d'une dameuse garée
	var pil: DameusePilote = _main.dameuse_pilote
	if pil == null or pil.n_places() == 0:
		_verif("dameuse garée", false, "aucune place dans cette station")
		return
	var kb: int = 0
	for k in range(pil.n_places()):
		if pil.place(k).distance_to(sk.global_position) < pil.place(kb).distance_to(sk.global_position):
			kb = k
	sk.global_position = pil.place(kb) + Vector3(0.0, 1.0, 12.0)
	await _images(200)
	if _main.dameuses.garees.is_empty():
		_verif("dameuse garée", false)
		return
	var racine: Node3D = _main.dameuses.garees[0]["noeud"]
	var p: Vector3 = racine.global_transform * Vector3(-3.4, 0.0, -1.0)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.05
	sk.global_position = p
	await _images(8)
	await _touche(KEY_E)
	_verif("E : au poste de la dameuse", pil.a_bord)
	await _images(60)
	var v0: bool = sk.premiere_personne
	await _touche(KEY_V)
	_verif("V au poste : caméra changée", sk.premiere_personne != v0)
	await _images(60)
	await _cap("dameuse")
	await _touche(KEY_E)
	_verif("E : descendu", not pil.a_bord)


## Descente sur une piste assez raide (15 à 24°), virages enchaînés dans l'axe : une capture par seconde.
func _descendre() -> void:
	var r: ReliefBuilder = _main.relief
	var sk: SkieurJoueur = _main.skieur
	var mieux: Array = []
	for i in range(PistesDonnees.PISTES.size()):
		if _piste != "" and not String(PistesDonnees.PISTES[i][0]).contains(_piste):
			continue
		var ax: PackedVector2Array = PistesDonnees.axe(i)
		for k in range(1, ax.size() - 6):
			var a: Vector2 = ax[k]
			var c: Vector2 = ax[k + 5]
			var d: float = a.distance_to(c)
			if d < 120.0 or not r.dans_le_bloc(a.x, a.y, 600.0):
				continue
			var pente: float = rad_to_deg(atan((r.hauteur_sol(a.x, a.y) - r.hauteur_sol(c.x, c.y)) / d))
			var note: float = absf(pente - 17.0) - minf(r.hauteur_sol(a.x, a.y) / 400.0, 6.0)
			if mieux.is_empty() or note < float(mieux[0]):
				mieux = [note, i, k, pente]
	if mieux.is_empty():
		_verif("piste trouvée", false)
		return
	var axe: PackedVector2Array = PistesDonnees.axe(mieux[1])
	var q: Vector2 = axe[mieux[2]]
	var dir: Vector2 = (axe[int(mieux[2]) + 1] - q).normalized()
	print("  piste « %s », pente %.0f°" % [PistesDonnees.PISTES[mieux[1]][0], mieux[3]])
	sk.activer(Vector3(q.x, r.hauteur_sol(q.x, q.y) + 0.2, q.y), atan2(-dir.x, -dir.y))
	# (le décor et les skieurs se posent autour ; l'arrivée du jeu le ramène au départ tant que sa gare n'est pas prête)
	for essai in range(20):
		await _images(200)
		if Vector2(sk.global_position.x, sk.global_position.z).distance_to(q) < 5.0 and essai >= 2:
			break
		sk.activer(Vector3(q.x, r.hauteur_sol(q.x, q.y) + 0.2, q.y), atan2(-dir.x, -dir.y))
	_verif("posé sur la piste", Vector2(sk.global_position.x, sk.global_position.z).distance_to(q) < 5.0)
	if not sk.chausse:
		sk.basculer_ski(true)
	_main.commandes_skieur.set_chausse(true)
	sk._cap_ski = atan2(-dir.x, -dir.y)
	sk._v_ski = Vector3(dir.x, 0.0, dir.y) * 8.0
	var t: float = 0.0
	var n: int = 0
	var but: int = int(mieux[2]) + 1
	while t < 9.0 and but < axe.size():
		var p: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
		if p.distance_to(axe[but]) < 25.0:
			but += 1
			continue
		var e: Vector2 = axe[but] - p
		var ecart: float = angle_difference(sk._cap_ski, atan2(-e.x, -e.y) + 0.55 * sin(TAU * t / 3.6))
		sk.entree = Vector2(clampf(-ecart * 2.0, -0.9, 0.9), 0.0)
		await process_frame
		t += minf(root.get_process_delta_time(), 0.05)
		if t >= 1.5 + n * 0.8:
			n += 1
			await _cap("descente_%d" % n)
	sk.entree = Vector2.ZERO
	_verif("descente", n >= 6 and sk.chausse, "%d captures" % n)
