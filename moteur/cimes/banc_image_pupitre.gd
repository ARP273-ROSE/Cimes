## Images du pupitre des remontées, sur fond de neige et de nuit, aux définitions 1080p, 1440p, 4K et tablette ; contrôle
## qu'aucun texte ne déborde et que tout tient dans l'écran. Sans 3D (seule l'interface est dessinée).
##   godot --path moteur -s cimes/banc_image_pupitre.gd -- --mode=normal --depart=domaine --station=X.cimes --sans-chargement
##       --lignes=cle1,cle2 --sortie=DOSSIER
## --noms=nom1|nom2 : ces noms à la place des vrais, un par ligne essayée et pour toutes ses voisines (les plus longs de
## toutes les stations) ; --petites : aussi dans de petites fenêtres.
extends SceneTree

const TAILLES: Array = [[1920, 1080], [2560, 1440], [3840, 2160], [1180, 820]]
const PETITES: Array = [[1280, 720], [1024, 600]]
var _noms: PackedStringArray = []
var _main: Node = null
var _ok: bool = true
var _sortie: String = ""
var _lignes: PackedStringArray = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
		elif a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--noms="):
			_noms = a.trim_prefix("--noms=").split("|", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_jouer.call_deferred()


func _images(n: int) -> void:
	for i in range(n):
		await process_frame


func _controle(quoi: String, p: Control) -> void:
	var trop: Array = []
	for n in p.find_children("*", "Control", true, false):
		var c: Control = n
		if (c is Button or c is Label) and c.is_visible_in_tree():
			var m: Vector2 = c.get_minimum_size()
			if m.x > c.size.x + 0.5 or m.y > c.size.y + 0.5:
				trop.append(c.get("text"))
	var r: Rect2 = p.get_global_transform() * Rect2(Vector2.ZERO, p.size)
	var dedans: bool = (p.get_parent() as Control).get_global_rect().grow(1.0).encloses(r)
	var bon: bool = trop.is_empty() and dedans
	_ok = _ok and bon
	print("  %s : %s (%d × %d, échelle %.2f) %s" % ["OK" if bon else "ÉCHEC", quoi, p.size.x, p.size.y, p.scale.x, ", ".join(trop)])


func _jouer() -> void:
	while not (_main.mode_skieur and _main.skieur != null and _main.skieur.actif and _main.remontees != null and _main.remontees.pret):
		await process_frame
	var decor: bool = "--decor" in OS.get_cmdline_user_args()      # (avec la station derrière, en 1080p seulement)
	get_root().disable_3d = not decor
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = -10
	var fond: ColorRect = ColorRect.new()
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(fond)
	if not decor:
		get_root().add_child(cl)
	var cs: CommandesSkieur = _main.commandes_skieur
	cs.pique_coupee = true
	var tailles: Array = TAILLES.slice(0, 1) if decor else TAILLES
	if "--petites" in OS.get_cmdline_user_args():
		tailles = TAILLES + PETITES
	for i_l in range(_lignes.size()):
		var nom: String = _lignes[i_l]
		var lg: LigneRemontee = _main.remontees.ligne_par_id(nom)
		if lg == null:
			print("  ÉCHEC : ligne ", nom)
			_ok = false
			continue
		_main.aller_a_remontee(lg)
		if i_l < _noms.size():
			for e in _main.remontees.lignes:
				if is_instance_valid(e[0]):
					(e[0] as LigneRemontee).nom_ligne = _noms[i_l]
			cs.poste.ligne = null          # (le titre s'écrit quand la ligne change)
		var ex: ExploitationRemontee = lg.exploitation()
		ex.hasard = false
		for i in range(3000):
			if lg.pret and lg.roule and cs.poste.ligne == lg and lg.vitesse_reelle > 0.5:
				break
			await process_frame
		cs.poste.visible = true
		for etat in ["marche", "panne"]:
			if etat == "panne":
				ex.commande("urgence")
				for id in PannesRemontees.du_groupe(ex.groupe):
					if PannesRemontees.P[id].get("secours", false):
						ex.declarer(id)
						break
				ex.commande("demarrer")
				cs.poste._cmd("demarrer")
			await _images(60)
			for t in tailles:
				get_root().size = Vector2i(t[0], t[1])
				fond.color = Color(0.93, 0.95, 0.98) if t[0] != 2560 else Color(0.01, 0.015, 0.03)
				await _images(4)
				GlisserPanneau.borner(cs.poste)
				await _images(3)
				_controle("%s, %s, %d × %d" % [lg.nom_ligne, etat, t[0], t[1]], cs.poste)
				if _sortie != "":
					await RenderingServer.frame_post_draw
					get_root().get_texture().get_image().save_png("%s_%s_%s_%d.png" % [_sortie, nom, etat, t[0]])
		ex.depanner()
		cs.poste.visible = false
	print("BANC_IMAGE_PUPITRE " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
