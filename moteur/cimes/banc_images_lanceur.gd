## Images d'une station pour le lanceur (cimes_lanceur/images/<station>.jpg) : un véhicule d'une remontée devant la
## montagne, sous plusieurs angles, sans aucun affichage par-dessus. On choisit ensuite la plus belle à l'œil, et
## `outils/images_lanceur.py` la recadre et l'allège.
##   --ligne=CLÉ            remontée photographiée
##   --places=0.35,0.7      où sur la ligne (part de sa longueur, depuis l'aval)
##   --angles=25,-25,150    tours autour du véhicule, en degrés (0 : derrière lui, regard vers l'amont)
##   --recul=22             distance de la caméra au véhicule, m      --plus-haut=2.5   hauteur au-dessus de lui, m
##   godot --path moteur -s cimes/banc_images_lanceur.gd -- --mode=normal --station=X.cimes --pack-hd=DOSSIER \
##       --ligne=CLÉ --sorties=DOSSIER --heure-jeu=2026-02-15T14:00 --meteo=beau
extends "res://cimes/banc_vues.gd"

const IMAGES_PAR_PLACE: int = 900       # (relief fin et décor se posent autour du skieur déplacé)
const IMAGES_PAR_ANGLE: int = 50
var _places: PackedFloat64Array = PackedFloat64Array([0.35, 0.7])
var _angles: PackedFloat64Array = PackedFloat64Array([25.0, -25.0, 60.0, -60.0, 150.0, -150.0])
var _recul: float = 22.0
var _plus_haut: float = 2.5
var _place: int = -1
var _depuis: int = 0
var _suivi: Node3D = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--places="):
			_places = v.split_floats(",")
		elif a.begins_with("--angles="):
			_angles = v.split_floats(",")
		elif a.begins_with("--recul="):
			_recul = float(v)
		elif a.begins_with("--plus-haut="):
			_plus_haut = float(v)
	super()


func _tick() -> void:
	if _debut < 0 or _f < _debut + 60:
		super()
		return
	_f += 1
	if _place < 0 or _f >= _depuis + IMAGES_PAR_PLACE + IMAGES_PAR_ANGLE * _angles.size():
		_place += 1
		if _place >= _places.size():
			_finir()
			return
		_depuis = _f
		_suivi = null
		_poser_skieur(_places[_place])
	for c in get_root().find_children("*", "CanvasLayer", true, false) if _f == _depuis + 30 else []:
		(c as CanvasLayer).visible = false
	# (les noms de lieux flottent dans le décor : ils se posent en plusieurs fois)
	for c in get_root().find_children("*", "Label3D", true, false) if (_f - _depuis) % 60 == 30 else []:
		(c as Label3D).visible = false
	_main.commandes_skieur.visible = false
	var n: int = _f - _depuis - IMAGES_PAR_PLACE
	var angle: int = clampi(n / IMAGES_PAR_ANGLE, 0, _angles.size() - 1)
	# (les véhicules défilent : à chaque angle, on reprend le plus proche du skieur parmi ceux dessinés pour de bon)
	if _suivi == null or not is_instance_valid(_suivi) or (n >= 0 and n % IMAGES_PAR_ANGLE == 0):
		_suivi = _le_plus_proche()
	if _suivi == null:
		_cam.global_position = _main.skieur.global_position + Vector3(0, 30, 0)
		_cam.make_current()
		return
	var amont: Vector3 = -_lg.global_transform.basis.z
	var dir: Vector3 = Vector3(amont.x, 0.0, amont.z).normalized().rotated(Vector3.UP, deg_to_rad(_angles[angle]))
	var p: Vector3 = _suivi.global_position
	var oeil: Vector3 = p - dir * _recul + Vector3(0.0, _plus_haut, 0.0)
	oeil.y = maxf(oeil.y, _main.relief.hauteur_sol(oeil.x, oeil.z) + 2.0)
	# (véhicule au tiers de l'image, montagne dans le reste)
	var cote: float = -signf(_angles[angle]) if _angles[angle] != 0.0 else 1.0
	_cam.fov = 48.0
	_cam.look_at_from_position(oeil, p + dir.cross(Vector3.UP) * _recul * 0.24 * cote + Vector3(0.0, _recul * 0.05, 0.0), Vector3.UP)
	_cam.make_current()
	if n >= 0 and n % IMAGES_PAR_ANGLE == IMAGES_PAR_ANGLE - 4:
		DirAccess.make_dir_recursive_absolute(_sorties)
		var nom: String = "p%d_%+d" % [_place, int(_angles[angle])]
		get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, nom])
		print("capture : %s, véhicule à %.0f m du skieur" % [nom, p.distance_to(_main.skieur.global_position)])


func _le_plus_proche() -> Node3D:
	var mieux: Node3D = null
	for e in _lg._vehicules:
		var v: Node3D = e[0]
		if is_instance_valid(v) and v.is_visible_in_tree() and (mieux == null or
				v.global_position.distance_squared_to(_main.skieur.global_position) < mieux.global_position.distance_squared_to(_main.skieur.global_position)):
			mieux = v
	return mieux


func _poser_skieur(part: float) -> void:
	var p: Vector3 = _lg.global_transform * Vector3(3.0, 0.0, -_lg.longueur_h() * part)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.1
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	var amont: Vector3 = -_lg.global_transform.basis.z
	_main.skieur.call("activer", p, atan2(-amont.x, -amont.z))
	_main.skieur.set("support", null)
	_main.skieur.set("refuge", p)
	_main.skieur.set("dernier_sol", p)
	_main.skieur.visible = false
