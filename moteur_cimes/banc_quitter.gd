## Banc du bouton QUITTER d'une station Cimes lancée seule : il est là, visible, et ferme le jeu (code 0, le lanceur
## reprend la main).
##   godot --headless --path moteur -s cimes/banc_quitter.gd -- --mode=normal --depart=domaine --station=X.cimes [--ecran=1600x900]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _ecran: Vector2i = Vector2i.ZERO


func _initialize() -> void:
	# (--ecran=LxH : taille de la fenêtre, 1600 × 900 par défaut — le headless ouvre un carré de 1600)
	var ecran: Vector2i = Vector2i(1600, 900)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ecran="):
			var t: PackedStringArray = a.trim_prefix("--ecran=").split("x")
			ecran = Vector2i(int(t[0]), int(t[1]))
	_ecran = ecran
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if get_root().size != _ecran:          # (le jeu retaille sa fenêtre au démarrage : on la remet à chaque image)
		get_root().size = _ecran
	if _f > 36000:
		print("BANC_QUITTER ECHEC : pas de commandes du skieur en 36 000 images")
		quit(1)
		return
	var cs: Node = _main.get("commandes_skieur")
	if cs == null or _f % 30 != 0:
		return
	var b: Button = cs.get("_b_quitter")
	if b == null or not is_instance_valid(b) or b.is_queued_for_deletion():
		if _f > 600:
			print("BANC_QUITTER ECHEC : pas de bouton QUITTER")
			quit(1)
		return
	if String(b.get_meta("base", "")) != "QUITTER" or not b.is_visible_in_tree():
		return
	# (dans l'écran : une colonne trop pleine le poussait sous le bord)
	var ecran: Rect2 = Rect2(Vector2.ZERO, get_root().get_visible_rect().size)
	if not ecran.encloses(b.get_global_rect()):
		print("BANC_QUITTER ECHEC : bouton hors de l'écran %s : %s" % [ecran.size, b.get_global_rect()])
		quit(1)
		return
	print("BANC_QUITTER bouton visible (image %d, %s dans %s), appui" % [_f, b.get_global_rect(), ecran.size])
	b.pressed.emit()
