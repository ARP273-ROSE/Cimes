## Banc du bouton QUITTER d'une station Cimes lancée seule : il est là, visible, et ferme le jeu (code 0, le lanceur
## reprend la main).
##   godot --headless --path moteur -s cimes/banc_quitter.gd -- --mode=normal --station=X.cimes
extends SceneTree

var _main: Node = null
var _f: int = 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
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
	print("BANC_QUITTER bouton visible (image %d), appui" % _f)
	b.pressed.emit()
