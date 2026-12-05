## Banc du départ de Cimes : lancé comme par le lanceur (--depart=domaine), le jeu s'ouvre à ski sur le domaine
## et non dans la cabine du funiculaire.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_depart.gd -- --mode=normal --depart=domaine
extends SceneTree
var _main: Node
var _f: int = 0
var _t0: int = Time.get_ticks_msec()
func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
var _entre: int = 0


func _tick() -> void:
	_f += 1
	if _entre > 0:
		# trente secondes de jeu après l'entrée : le skieur tient debout sur la neige, et la boucle de jeu tourne sans
		# le funiculaire quand la station n'en a pas (les erreurs de script, s'il y en a, sont dans la sortie)
		if _f - _entre >= 1800:
			var sk: Node3D = _main.skieur
			var sol: float = _main.relief.hauteur_sol(sk.global_position.x, sk.global_position.z)
			var pose: bool = absf(sk.global_position.y - sol) < 1.5
			print("DEPART_DOMAINE %s image %d, skieur à %s, %.2f m du sol, funiculaire %s" % ["OK" if pose else "ECHEC", _f,
					sk.global_position, sk.global_position.y - sol, "construit" if _main.tunnel != null else "absent"])
			quit(0 if pose else 1)
	elif _main.mode_skieur and _main.skieur != null and _main.skieur.actif:
		_entre = _f
	elif Time.get_ticks_msec() - _t0 > 120000:      # (en temps réel : sans rien à dessiner, 6 000 images passent en quelques secondes)
		print("DEPART_DOMAINE ECHEC")
		quit(1)
