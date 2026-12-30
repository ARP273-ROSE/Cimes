## La neige n'entre pas dans les bâtiments fermés (retour d'essai du 30/12/2026) : tempête imposée, caméra dans la gare de
## chaque ligne demandée puis dehors ; part des points à l'abri dedans et dehors, coût du relevé, image avec et sans l'abri.
##   godot --path moteur -s cimes/banc_neige_abri.gd -- DOSSIER --station=X.cimes --mode=normal --depart=domaine \
##       --meteo=neige --heure-jeu=2026-02-15T11:00 --lignes=clé,clé   (« clé:amont » : gare du haut)
## Seulement des gares FERMÉES à --lignes (tph56_sancy) : dans une gare ouverte, la neige entre, et le banc échoue à raison.
extends SceneTree

var _main: Node = null
var _cam: Camera3D = null
var _lignes: PackedStringArray = PackedStringArray()
var _dossier: String = ""
var _k: int = 0
var _phase: int = 0
var _t: int = 0
var _pret: int = 0
var _ok: bool = true
var _lg: LigneRemontee = null
var _aval: bool = true
var _n0: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif not a.begins_with("--") and _dossier == "":
			_dossier = a
	DirAccess.make_dir_recursive_absolute(_dossier)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("ABRI %s %s — %s" % ["[OK]  " if cond else "[ECHEC]", nom, detail])
	_ok = _ok and cond


func _fin() -> void:
	process_frame.disconnect(_tick)
	print("BANC_NEIGE_ABRI %s (%d relevés, %.1f ms chacun)" % ["OK" if _ok else "ECHEC", AbriNeige.n_releves, AbriNeige.us_total / 1000.0 / maxi(AbriNeige.n_releves, 1)])
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## Part des points à l'abri autour de `c`, entre 0,5 et 2,5 m.
func _part(c: Vector3) -> float:
	var n: int = 0
	for i in range(-3, 4):
		for j in range(-3, 4):
			for h in [-1.2, 0.0, 0.8]:
				n += 1 if AbriNeige.a_l_abri(c + Vector3(i, h, j)) else 0
	return n / 147.0


func _tick() -> void:
	var relief = _main.get("relief")
	if relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 12000.0
		_cam.fov = 70.0
		get_root().add_child(_cam)
	_t += 1
	if _phase == 0:
		if _k >= _lignes.size():
			_fin()
			return
		var c: PackedStringArray = _lignes[_k].split(":")
		_lg = _main.remontees._ligne_nommee(c[0])
		_aval = c.size() < 2
		if _lg == null:
			_verif("ligne " + c[0], false)
			_k += 1
			return
		Meteo.vent_force = [16.0, 300.0, 24.0]
		_main.aller_a_remontee(_lg)
		_phase = 1
		_t = 0
		return
	if _phase == 1:
		if _t > 20000:
			_verif("%s construite" % _lg.name, false)
			_phase = 0
			_k += 1
		elif _lg.pret and _t > 400:
			_phase = 2
			_t = 0
		return
	var nom: String = "%s_%s" % [_lg.name, "aval" if _aval else "amont"]
	var z: float = _lg.l_gare * 0.5 if _aval else -_lg.longueur_h() - _lg.l_gare * 0.5
	var g: Vector3 = _lg.global_transform * Vector3(0, 0, z)
	if _phase == 2:
		if _t == 1:
			var e: Vector3 = _lg.global_transform * Vector3(1.0 if _lg.voie > 4.0 else 0.5, 1.7, z)
			var q := PhysicsRayQueryParameters3D.create(e + Vector3.UP * 0.8, e + Vector3.DOWN * 8.0, CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
			var r: Dictionary = (_main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty():
				e.y = (r["position"] as Vector3).y + 1.7
			_main.skieur.call("activer", e - Vector3(0, 1.6, 0), 0.0)
			_main.commandes_skieur.visible = false
			_main.skieur.visible = false
			_cam.look_at_from_position(e, e + _lg.global_transform.basis * Vector3(0.4, -0.15, -1.0 if _aval else 1.0), Vector3.UP)
			_cam.make_current()
			_n0 = AbriNeige.n_releves
		if AbriNeige.n_releves < _n0 + 1 and _t < 1500 or _t < 200:
			return
		var p: float = _part(_cam.global_position)
		_verif("%s : dedans, la neige n'entre pas" % nom, p > 0.6, "%.0f %% des points à l'abri ; dehors du jeu : %s" % [100.0 * p, _main.meteo_dehors])
		get_root().get_texture().get_image().save_png("%s/%s_apres.png" % [_dossier, nom])
		_phase = 3
		_t = 0
		return
	if _phase == 3:
		AbriNeige.actif = false                    # (comme avant le correctif)
		AbriNeige._t_fin = Time.get_ticks_msec()
		if _t < 20:
			return
		get_root().get_texture().get_image().save_png("%s/%s_avant.png" % [_dossier, nom])
		var d: Vector3 = _lg.global_transform.basis * Vector3(0, 0, 1.0 if _aval else -1.0)
		var o: Vector3 = g + d * (_lg.l_gare + 35.0)
		o.y = _main.relief.hauteur_sol(o.x, o.z) + 1.7
		_cam.look_at_from_position(o, g + Vector3(0, 2, 0), Vector3.UP)
		_n0 = AbriNeige.n_releves
		_phase = 4
		_t = 0
		return
	if AbriNeige.n_releves < _n0 + 1 and _t < 1500 or _t < 120:
		return
	var p2: float = _part(_cam.global_position)
	_verif("%s : dehors, il neige" % nom, p2 < 0.1, "%.0f %% à l'abri" % (100.0 * p2))
	get_root().get_texture().get_image().save_png("%s/%s_dehors.png" % [_dossier, nom])
	_phase = 0
	_k += 1
