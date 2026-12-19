## Capture de la carte des pistes dézoomée au maximum, centrée vers un arrêt de train ou un édifice (nom contenant
## --vers, sans casse ; --vers=ouest : l'arrêt de train le plus à l'ouest), une fois les trains posés et l'écran de
## chargement parti : contrôle que ce point est dans l'emprise de la carte et dans la vue.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 --path moteur \
##       -s cimes/banc_carte.gd -- --mode=normal --station=X.cimes --vers=Fayet --capture=SORTIE.png
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _vers: String = ""
var _sortie: String = ""
var _pose: int = -1
var _attente: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vers="):
			_vers = a.trim_prefix("--vers=").to_lower()
		elif a.begins_with("--capture="):
			_sortie = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30 or _f < 0:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var trains: Node = _main.get_node_or_null("Trains")
	if (trains == null or not bool(trains.get("pret"))) and _f < _t0 + 60 * 600:
		return          # (trains posés par la porte, après le relief : jusqu'à 600 s)
	if _f % 30 == 0:
		_attente = false
		for n in get_root().find_children("*", "Control", true, false):
			var sc: Script = n.get_script()
			if sc != null and sc.resource_path.ends_with("ecran_attente.gd") and (n as Control).is_visible_in_tree():
				_attente = true
	if _attente and _f < _t0 + 60 * 900:
		return          # (écran de chargement encore là : la capture le montrerait, essai du 19/12/2026)
	var c: CartePistes = _main.commandes_skieur.carte
	if _pose < 0:
		var cible: Array = []
		for dep in c._departs_trains() + c._departs():
			if _vers != "" and String(dep[2]).to_lower().contains(_vers):
				cible = dep
				break
		var noms: PackedStringArray = PackedStringArray()
		var ouest: Array = []
		for dep in c._departs_trains():
			noms.append(String(dep[2]))
			if ouest.is_empty() or (dep[0] as Vector3).x < (ouest[0] as Vector3).x:
				ouest = dep
		print("CARTE %d arrêts de train : %s" % [noms.size(), ", ".join(noms)])
		if cible.is_empty() and _vers == "ouest":
			cible = ouest
		_verif("point « %s » trouvé" % _vers, not cible.is_empty(), String(cible[2]) if not cible.is_empty() else "")
		c._emprise = Rect2()
		var e: Rect2 = c.emprise()
		for k in range(60):
			c.zoomer(1.0 / 1.4)
		var vue: Vector2 = CartePistes.TAILLE / c.echelle
		print("CARTE emprise %s (%.1f × %.1f km), vue au dézoom maximal %.1f × %.1f km" % [str(e), e.size.x / 1000.0,
			e.size.y / 1000.0, vue.x / 1000.0, vue.y / 1000.0])
		if not cible.is_empty():
			var q: Vector2 = Vector2((cible[0] as Vector3).x, (cible[0] as Vector3).z)
			c.decalage += q - c._centre()
			c._borner()
			var demi: Vector2 = CartePistes.TAILLE * 0.5 / c.echelle
			var vr: Rect2 = Rect2(c._centre() - demi, demi * 2.0)
			_verif("« %s » dans l'emprise" % cible[2], e.has_point(q), "%s dans %s" % [str(q), str(e)])
			_verif("« %s » dans la vue dézoomée" % cible[2], vr.has_point(q), "vue %s" % str(vr))
		c.visible = true
		c.queue_redraw()
		_pose = _f
		return
	c.visible = true
	if _f < _pose + 90:
		return
	if _sortie != "":
		DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
		get_root().get_texture().get_image().save_png(_sortie)
		print("capture : " + _sortie)
	print("BANC_CARTE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_f = -1000000
