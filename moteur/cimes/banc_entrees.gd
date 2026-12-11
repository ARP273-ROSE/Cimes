## Banc des entrées : le jeu se lance comme depuis le lanceur, puis reçoit `--duree` s (90 par défaut) de souris et de
## clavier au hasard (glisser, molette, clics, quelques touches de jeu). En version de débogage, toute erreur de script
## (objet libéré, etc.) s'affiche ; en version exportée la même faute peut planter le jeu.
##   godot --headless --path moteur -s cimes/banc_entrees.gd -- --station=X.cimes --depart=domaine --duree=90 [--tactile]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = -1
var _duree: int = 90
var _graine: int = 1
var _n: int = 0
var _tactile: bool = false      # --tactile : des doigts seulement (InputEventScreenTouch/Drag)
var _detail: int = -1          # --detail=N : niveau de détail des remontées forcé (le PC passe à 2 dans les saccades)
const TOUCHES: Array = [KEY_M, KEY_M, KEY_G, KEY_H, KEY_C, KEY_E, KEY_TAB, KEY_F10, KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE,
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--duree="):
			_duree = int(a.trim_prefix("--duree="))
		elif a.begins_with("--detail="):
			_detail = int(a.trim_prefix("--detail="))
		elif a == "--tactile":
			_tactile = true
		elif a.begins_with("--graine="):
			_graine = int(a.trim_prefix("--graine="))
	seed(_graine)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret:
		return
	if _t0 < 0:
		_t0 = Time.get_ticks_msec()
		print("BANC_ENTREES début (image %d)" % _f)
	var t: float = (Time.get_ticks_msec() - _t0) / 1000.0
	var rm = _main.get("remontees")
	if _detail >= 0 and rm != null:
		# en alternance avec le niveau 0 toutes les 7 s : chaque changement repasse toutes les lignes
		var cible: int = _detail if int(t / 7.0) % 2 == 0 else 0
		if int(rm.niveau_detail) != cible:
			rm.set_niveau_detail(cible)
			print("BANC_ENTREES détail %d à %.0f s" % [cible, t])
	if t > _duree:
		print("BANC_ENTREES fin : %d évènements" % _n)
		quit(0)
		return
	for _k in range(3):
		_evenement()


func _evenement() -> void:
	var taille: Vector2 = Vector2(get_root().size)
	if taille.x < 2.0:
		taille = Vector2(1920, 1080)
	var pos: Vector2 = Vector2(randf() * taille.x, randf() * taille.y)
	var r: float = randf()
	_n += 1
	if r < 0.55 and not _tactile:
		var ev := InputEventMouseMotion.new()
		ev.position = pos
		ev.relative = Vector2(randf_range(-40, 40), randf_range(-40, 40))
		ev.button_mask = [0, MOUSE_BUTTON_MASK_LEFT, MOUSE_BUTTON_MASK_RIGHT][randi() % 3]
		Input.parse_input_event(ev)
	elif r < 0.75 and not _tactile:
		var b := InputEventMouseButton.new()
		b.position = pos
		b.button_index = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN][randi() % 4]
		b.pressed = true
		Input.parse_input_event(b)
		var b2: InputEventMouseButton = b.duplicate()
		b2.pressed = false
		Input.parse_input_event(b2)
	elif r < 0.72 or _tactile:
		# doigt posé, glissé, levé (écran tactile ou prise en main à distance : plantage du 11/12/2026, boutons libérés)
		var t0 := InputEventScreenTouch.new()
		t0.index = 0
		t0.position = pos
		t0.pressed = true
		Input.parse_input_event(t0)
		var dr := InputEventScreenDrag.new()
		dr.index = 0
		dr.position = pos + Vector2(30, 5)
		dr.relative = Vector2(30, 5)
		Input.parse_input_event(dr)
		var t1: InputEventScreenTouch = t0.duplicate()
		t1.pressed = false
		Input.parse_input_event(t1)
	elif r < 0.80:
		var k := InputEventKey.new()
		k.keycode = TOUCHES[randi() % TOUCHES.size()]
		k.physical_keycode = k.keycode
		k.pressed = true
		Input.parse_input_event(k)
		var k2: InputEventKey = k.duplicate()
		k2.pressed = false
		Input.parse_input_event(k2)
