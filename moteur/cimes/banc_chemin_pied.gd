## Banc d'un chemin à pied d'une station quelconque, comme un joueur : le skieur, à pied, est posé au premier point puis
## MARCHE (entrée poussée) de point en point, sans jamais être reposé ; si un point est au centre d'un ascenseur à cabine,
## il y attend d'être monté. Le chemin est lu dans l'annexe des édifices : pièces « chemin » {"nom", "pts": [[x, y, z], …]}
## dans le repère de l'édifice (rien n'en est dessiné). Contrôles : chaque point atteint à moins de TOL m, à sa hauteur, sans
## repêchage (chute sous le sol) ; un chemin nommé « mur … » finit derrière un mur visible, qui DOIT arrêter le skieur ; ascenseur : portes, trajet, arrivée debout.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_chemin_pied.gd -- --mode=normal --station=X.cimes [--nom=N]
extends SceneTree

const TOL: float = 0.45
const PATIENCE: float = 14.0                # s sans progrès : bloqué
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _ed: Node = null
var _chemins: Array = []
var _c: int = -1
var _k: int = 0
var _t: float = 0.0
var _d_min: float = INF
var _repeches: int = 0
var _asc: bool = false
var _y_asc: float = 0.0
var _n_asc: int = 0
var _nom: String = ""
var _fini: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nom="):
			_nom = a.trim_prefix("--nom=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	_fini = true
	print("BANC_CHEMIN_PIED " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _suivant() -> void:
	_c += 1
	_k = 1
	_t = 0.0
	_d_min = INF
	_asc = false
	if _c >= _chemins.size():
		_finir()
		return
	var sk: Node = _main.skieur
	var p: Vector3 = _chemins[_c][1][0]
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	sk.activer(p + Vector3(0.0, 0.15, 0.0), 0.0)
	if sk.chausse:
		sk.basculer_ski()
	sk.support = null
	sk.refuge = p
	sk.dernier_sol = p
	print("chemin « %s » : %d points, départ %s" % [_chemins[_c][0], (_chemins[_c][1] as Array).size(), str(p.round())])


func _heurte() -> String:
	var l: PackedStringArray = PackedStringArray()
	var sk: CharacterBody3D = _main.skieur
	for i in range(sk.get_slide_collision_count()):
		var c: KinematicCollision3D = sk.get_slide_collision(i)
		var o: Object = c.get_collider()
		l.append("%s n=%s" % [str((o as Node).name) if o is Node else "?", str(c.get_normal().snapped(Vector3.ONE * 0.1))])
	return ", ".join(l)


func _cabine_a(p: Vector3) -> Node3D:
	for a in _ed.cabines:
		var q: Vector3 = (a as Node3D).global_transform.affine_inverse() * p
		if absf(q.x) < 1.0 and absf(q.z) < 1.0 and q.y > -1.0 and q.y < float(a.course) + 1.0:
			return a
	return null


func _tick() -> void:
	_f += 1
	if _fini:
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	var sk: CharacterBody3D = _main.skieur
	if _ed == null:
		_ed = get_root().find_child("Edifices", true, false)
		if _ed == null or not _ed.get("pret"):
			_ed = null
			if _f > _t0 + 6000:
				_verif("édifices posés", false)
				_finir()
			return
		for c in _ed.chemins:
			if _nom == "" or String(c[0]) == _nom:
				_chemins.append(c)
		_verif("la station porte des chemins à pied", not _chemins.is_empty(), "%d" % _chemins.size())
		sk.repeche.connect(func() -> void: _repeches += 1)
		_suivant()
		return
	var pts: Array = _chemins[_c][1]
	var but: Vector3 = pts[_k]
	var p: Vector3 = sk.global_position
	var plan: Vector2 = Vector2(but.x - p.x, but.z - p.z)
	_t += 1.0 / 60.0
	var cab: Node3D = _cabine_a(but)
	var fin: bool = false
	if cab != null and (_asc or plan.length() < TOL):
		sk.entree = Vector2.ZERO
		if not _asc:
			_asc = true
			_t = 0.0
			_y_asc = p.y
			_n_asc = int(cab.trajets)
			print("  dans l'ascenseur, y = %.2f" % p.y)
		if _t > 60.0 or (int(cab.trajets) > _n_asc and String(cab.etat) == "ouverte" and absf(p.y - _y_asc) > 3.0):
			_verif("%s : ascenseur pris, debout à l'arrivée" % _chemins[_c][0], _t <= 60.0 and absf(p.y - _y_asc) > 3.0,
				"de %.2f à %.2f m en %.0f s" % [_y_asc, p.y, _t])
			fin = true
			_asc = false
	elif plan.length() < TOL and absf(p.y - but.y) < 1.2:
		fin = true
	else:
		sk.cam_yaw = atan2(-plan.x, -plan.y)
		sk.entree = Vector2(0, 1)
		if plan.length() < _d_min - 0.05:
			_d_min = plan.length()
			_t = 0.0
		elif _t > PATIENCE and String(_chemins[_c][0]).begins_with("mur ") and _k == pts.size() - 1:
			sk.entree = Vector2.ZERO
			_verif("%s : le mur arrête" % _chemins[_c][0], true, "à %.2f m du point visé derrière lui ; touche %s" % [plan.length(), _heurte()])
			_suivant()
			return
		elif _t > PATIENCE:
			_verif("%s : point %d atteint" % [_chemins[_c][0], _k], false, "bloqué à %.2f m, en %s (visé %s) ; touche %s" % [plan.length(), str(p - _ed.origine_chemins), str(but - _ed.origine_chemins), _heurte()])
			sk.entree = Vector2.ZERO
			_suivant()
			return
	if _repeches > 0:
		_verif("%s : jamais repêché" % _chemins[_c][0], false, "vers le point %d, en %s" % [_k, str(p)])
		_repeches = 0
		_suivant()
		return
	if fin:
		_k += 1
		_t = 0.0
		_d_min = INF
		if _k >= pts.size():
			sk.entree = Vector2.ZERO
			_verif("%s : %s" % [_chemins[_c][0], "MUR TRAVERSÉ" if String(_chemins[_c][0]).begins_with("mur ") else "parcouru à pied de bout en bout"], not String(_chemins[_c][0]).begins_with("mur "), "%d points, arrivée %s" % [pts.size(), str(p.snapped(Vector3.ONE * 0.1))])
			_suivant()
