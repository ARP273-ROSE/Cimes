## Téléski à virages (--ligne=CLÉ) : le câble passe par le coude, la carte des pistes dessine l'axe coudé et le toucher
## suit cet axe (au coude : la ligne ; au milieu de la droite des gares : pas elle). Captures : la carte centrée sur le
## coude (--carte=SORTIE.png), puis le pylône de virage (--image=SORTIE.png).
##   godot --path moteur -s cimes/banc_virage.gd -- --mode=normal --station=X.cimes --ligne=tk_stade [--carte=…] [--image=…]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _pose: int = -1
var _attente: int = 0
var _ok: bool = true
var _cle: String = ""
var _sorties: Array = ["", ""]
var _lg: LigneRemontee = null
var _p: Dictionary = {}
var _cam: Camera3D = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		elif a.begins_with("--carte="):
			_sorties[0] = a.trim_prefix("--carte=")
		elif a.begins_with("--image="):
			_sorties[1] = a.trim_prefix("--image=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _capture(k: int) -> void:
	if String(_sorties[k]) == "":
		return
	DirAccess.make_dir_recursive_absolute(String(_sorties[k]).get_base_dir())
	get_root().get_texture().get_image().save_png(_sorties[k])
	print("capture : " + String(_sorties[k]))


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne « %s » trouvée" % _cle, false)
			_finir()
			return
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
	if not _lg.pret:
		# (une ligne se construit à l'approche du skieur, par tranches de temps réel ; pas prête : échec, aucune mesure —
		# sans ses têtes de pylônes, y_cable sort de son tableau)
		if Time.get_ticks_msec() - _attente > 300000:
			_verif("ligne « %s » construite" % _cle, false, "pas prête après 300 s réelles")
			_finir()
		return
	if _lg._tetes.size() != _lg.pylones.size() or _lg.pylones.is_empty():
		_verif("tracé de la ligne calculé", false, "%d têtes pour %d pylônes" % [_lg._tetes.size(), _lg.pylones.size()])
		_finir()
		return
	if _pose < 0:
		_mesurer()
		return
	if _f == _pose + 60:
		_capture(0)
		_main.commandes_skieur.carte.visible = false
		_main.commandes_skieur.visible = false
		var d: float = float(_p["d"])
		var cote: float = signf(float(_p["x"]))
		var pied: Vector3 = _lg.global_transform * Vector3(float(_p["x"]), _lg.y_cable(d), -d)
		var ici: Vector3 = _lg.global_transform * Vector3(float(_p["x"]) + cote * 14.0, _lg.y_cable(d), -(d - 26.0))
		ici.y = maxf(ici.y, relief.hauteur_sol(ici.x, ici.z) + 3.0) + 3.0
		_cam = Camera3D.new()
		_cam.far = 8000.0
		get_root().add_child(_cam)
		_cam.look_at_from_position(ici, pied, Vector3.UP)
	if _cam != null:
		_cam.make_current()
	if _f >= _pose + 240:
		_capture(1)
		_finir()


func _mesurer() -> void:
	for q in _lg.pylones:
		if absf(float((q as Dictionary).get("x", 0.0))) > absf(float(_p.get("x", 0.0))):
			_p = q
	_verif("ligne coudée", _lg.axe_coude and not _p.is_empty(), "" if _p.is_empty() else "%.0f m hors de la droite" % float(_p["x"]))
	if _p.is_empty():
		_finir()
		return
	var d: float = float(_p["d"])
	var pire: float = 0.0
	for q in _lg.pylones:
		pire = maxf(pire, absf(_lg._point_brin(float(q["d"]), true).x - _lg._x_brin(true) - float(q["x"])))
	_verif("brin montée au droit de chaque pylône", pire < 0.05, "%.2f m au pire" % pire)
	var perdus: float = 0.0
	for q in _lg.pylones:
		var h: float = _lg.y_cable(float(q["d"])) - _lg._sol(float(q["x"]), -float(q["d"]))
		perdus = maxf(perdus, maxf(2.5 - h, h - 25.0))
	_verif("câble de 2,5 à 25 m du sol aux pylônes", perdus <= 0.0, "%.1f m hors bornes" % maxf(perdus, 0.0))
	var c: CartePistes = _main.commandes_skieur.carte
	var w: Vector3 = _lg.global_transform * Vector3(float(_p["x"]), 0.0, -d)
	var droite: Vector3 = _lg.global_transform * Vector3(0.0, 0.0, -d)
	c.echelle = clampf(CartePistes.TAILLE.y * 0.6 / _lg.longueur_h(), 0.05, 2.0)
	c.decalage += Vector2(w.x, w.z) - c._centre()
	var o: Vector2 = CartePistes.TAILLE * 0.5
	var pris: LigneRemontee = null
	for _k in range(4):                 # (lignes voisines sous le doigt : chaque toucher passe à la suivante)
		pris = c.remontee_sous(o)
		if pris == _lg:
			break
	_verif("carte : la ligne se touche à son coude", pris == _lg)
	var q2: Vector2 = c._carte(Vector2(droite.x, droite.z), c._centre(), o)
	if q2.distance_to(o) > 40.0:
		_verif("carte : pas sur la droite des gares", c.remontee_sous(q2) != _lg)
	c.visible = true
	c.queue_redraw()
	_pose = _f


func _finir() -> void:
	print("BANC_VIRAGE " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)
