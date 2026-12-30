extends "res://cimes/banc_capture.gd"
## Logos vus DANS LE JEU : un véhicule d'une ligne suivi en ligne, de près (devant, derrière, côté) puis à 30 m.
##   godot --path moteur -s cimes/banc_logos_jeu.gd -- SORTIE.png --mode=normal --depart=domaine --cabine=LIGNE:milieu
##   (stations du paquet : ajouter --camera=X,0,Z, un point près de la ligne)
## Images : SORTIE_1_devant.png, _2_derriere, _3_30m_devant, _4_30m_derriere. Code 1 si le véhicule n'a pas de logo.

const VUES: Array = [["1_devant", Vector3(1.8, 0.5, -4.2)], ["2_derriere", Vector3(-1.8, 0.5, 4.2)],
	["3_30m_devant", Vector3(9.0, 2.0, -28.5)], ["4_30m_derriere", Vector3(-9.0, 2.0, 28.5)]]
var _k_logo: int = -1
var _f_logo: int = 0
var _manque: bool = false


func _suivre_cabine() -> void:
	if not _camera.is_finite():
		# (milieu de la ligne : le skieur y attend que le jeu la construise)
		var f: String = FileAccess.get_file_as_string("res://data/remontees/%s.json" % _cabine)
		var j: Variant = JSON.parse_string(f)
		if j is Dictionary:
			var a: Vector2 = RemonteesDomaine.monde(j["aval"][0], j["aval"][1]).lerp(RemonteesDomaine.monde(j["amont"][0], j["amont"][1]), 0.5)
			_camera = Vector3(a.x, 0.0, a.y)
	if _pose <= 1 or _f < _pose:
		super()
		return
	var v: Node3D = _ligne_cabine._vehicules[_cabine_n][0]
	if _k_logo < 0:
		_k_logo = 0
		_f_logo = _f
		var l: Array = v.find_children("*", "MeshInstance3D", true, false).filter(func(g: Node) -> bool: return g.has_meta("logos"))
		_manque = l.is_empty()
		print("%s %s : %d pièce(s) de logo, relevé %s" % ["RATÉ  " if _manque else "bon   ", _cabine, l.size(), str(v.get("logos"))])
	var s: Node3D = v.find_child("Caisse", true, false)
	if s == null:
		s = v.find_child("Siege", true, false)
	var m: Vector3 = (s if s != null else v).global_position + Vector3(0, -1.2 if v.get("cabine") else -0.6, 0)
	var b: Basis = v.global_basis.orthonormalized()
	var d: Vector3 = VUES[_k_logo][1]
	_cam_cabine.fov = 45.0
	_cam_cabine.make_current()
	_cam_cabine.look_at_from_position(m + b.x * d.x + Vector3.UP * d.y + b.z * d.z, m)
	if _f - _f_logo < 25:
		return
	get_root().get_texture().get_image().save_png(_sortie.get_basename() + "_" + String(VUES[_k_logo][0]) + ".png")
	print("CAPTURE ", VUES[_k_logo][0])
	_f_logo = _f
	_k_logo += 1
	if _k_logo >= VUES.size():
		print("RESULTAT %s" % ("RATÉ" if _manque else "BON"))
		quit(1 if _manque else 0)
