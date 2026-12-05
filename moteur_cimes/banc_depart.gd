## Banc du départ de Cimes : lancé comme par le lanceur (--depart=domaine), le jeu s'ouvre à ski sur le domaine
## et non dans la cabine du funiculaire.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depart.gd -- --mode=normal --depart=domaine
extends SceneTree
var _main: Node
var _f: int = 0
func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
func _tick() -> void:
	_f += 1
	if _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
		print("DEPART_DOMAINE OK image %d, skieur à %s" % [_f, _main.skieur.global_position])
		quit(0)
	elif _f > 6000:
		print("DEPART_DOMAINE ECHEC")
		quit(1)
