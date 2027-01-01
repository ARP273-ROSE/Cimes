extends "res://cimes/banc_vues.gd"
## Vues d'un garage de véhicules à des moments choisis : comme banc_vues, le nom de chaque vue suivi de ~moment :
##   ~N  dès que N véhicules y sont rangés (la remontée est fermée à la première) ; ~plein  tout rangé, câble arrêté ;
##   ~rN  à la réouverture, dès qu'il n'en reste que N. Sans moment : en service.
## --coup : tout est rangé d'un coup, sans le temps du rangement.
##   godot --fixed-fps 20 --path moteur -s cimes/banc_vues_garage.gd -- --mode=normal --ligne=CLÉ --amont --sorties=D --vues=…

var _rang: RefCounted = null
var _attendu: int = 0


## --peu : rendu coupé sauf aux dernières images de chaque vue (rendu logiciel, sans carte graphique).
var _peu: bool = "--peu" in OS.get_cmdline_user_args()


func _tick() -> void:
	if _peu:
		RenderingServer.render_loop_enabled = _vue_f0 >= 0 and _f - _vue_f0 >= _par_vue - 8
	if _lg != null and _lg.pret and _debut >= 0 and _f >= _debut + _attente_images and _vue_f0 < 0 and _sorties != "":
		var k: int = _vue + 1
		if k < _vues.size() and not _moment(String(_vues[k][0]).get_slice("~", 1) if "~" in String(_vues[k][0]) else ""):
			_f += 1
			_debut += 1
			_attendu += 1
			var n: PackedFloat64Array = _vues[k][1]
			_cam.fov = n[6]
			_cam.look_at_from_position(_monde(n[0], n[1], n[2]), _monde(n[3], n[4], n[5]), Vector3.UP)
			_cam.make_current()
			if _attendu % 2000 == 0:
				print("attente de %s : %s, %d rangés" % [_vues[k][0], _rang.c.NOMS[_rang.c.etat] if _rang != null else "?", _rang.c.ranges() if _rang != null else 0])
			return
	super._tick()


func _moment(m: String) -> bool:
	if m == "":
		return true
	var st: Node = load("res://scripts/rangement_station.gd").actif
	if _rang == null:
		_rang = st.de(_lg)
		_rang.preparer()
		for l in _rang.lignes():
			l.exploitation().hasard = false
	var c: RefCounted = _rang.c
	if m.begins_with("r"):
		if c.etat == c.ARRETEE:
			st.rallumer(_lg)
		return c.etat in [c.REMET, c.OUVERTE] and c.ranges() <= int(m.substr(1))
	if c.etat == c.OUVERTE:
		st.fermer(_lg)
		if "--coup" in OS.get_cmdline_user_args():
			_rang.poser_d_un_coup(true)       # (tout rangé sans attendre)
	return c.etat == c.ARRETEE if m == "plein" else c.ranges() >= int(m)
