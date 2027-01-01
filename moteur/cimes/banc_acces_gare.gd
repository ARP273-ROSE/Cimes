## Banc de l'accès à une gare de départ à l'étage (GareSocle) : la rampe doit se monter et se descendre, à pied et à ski,
## sans blocage, sans chute ni repêchage. Quatre parcours, comme un joueur (direction et avance seules) :
##   montée à pied, descente à pied, montée à ski (jusque dans la halle, en patinant), descente à ski (sans s'arrêter au pied).
## Puis, au quai, il déchausse et entre à pied dans la cabine qui passe portes ouvertes. Écrit aussi la hauteur du quai, du
## câble au premier pylône. Gare au sol : approche à ski jusqu'au quai, puis la cabine.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_acces_gare.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
extends SceneTree

const TOL: float = 0.7
const PATIENCE: float = 12.0
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _e: int = -1
var _k: int = 0
var _t: float = 0.0
var _d_min: float = INF
var _repeches: int = 0
var _y_min: float = INF
var _pts: Array = []
var _cab: int = -1
var _bas0: int = 0
## Gare au sol : une seule approche, à ski, de 10 m jusqu'au quai, puis la cabine.
const AU_SOL: Array = [["approche à ski", true, true]]
var _essais: Array = ESSAIS
const ESSAIS: Array = [["montée à pied", false, true], ["descente à pied", false, false], ["descente à ski", true, false], ["montée à ski", true, true]]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		elif a.begins_with("--sorties="):
			RenderingServer.render_loop_enabled = false         # (rien de dessiné avant les images : sans carte graphique, des minutes)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	_e = 99
	print("BANC_ACCES_GARE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## Points du chemin, du bas de la piste au quai (repère de la ligne, y au-dessus du quai pour information).
func _chemin(s: Dictionary) -> Array:
	if s.is_empty():
		var a: Vector3 = _attente()
		var o: Vector3 = _dehors_quai()
		return [a + o * 10.0, a + o * 5.0, a]
	var pied: Vector3 = GareSocle.acces(_lg)
	var zh: float = s["rampe"][2]
	var zp: float = (float(s["porche"][0]) + float(s["porche"][1])) * 0.5
	var y: float = _lg.terrain(0.0)
	return [Vector3(pied.x, pied.y, pied.z - 6.0), Vector3(pied.x, pied.y, pied.z + 1.0), Vector3(pied.x, y, zh), Vector3(pied.x, y, zp),
		Vector3(_lg.voie * 0.5 + 3.3, y, zp)]


func _suivant() -> void:
	_e += 1
	_k = 1
	_t = 0.0
	_d_min = INF
	_y_min = INF
	var sk: Node = _main.skieur
	if _e >= _essais.size():
		# (la montée à ski finit dans la halle : il déchausse là, et attend une cabine)
		if sk.chausse:
			sk.basculer_ski()
		return
	var s: Dictionary = GareSocle.fiche(_lg, true)
	_pts = _chemin(s)
	if not bool(_essais[_e][2]):
		_pts.reverse()
	_pts = _pts.map(func(q: Vector3) -> Vector3: return _lg.global_transform * q)
	var p: Vector3 = _pts[0]
	p.y = maxf(p.y, _main.relief.hauteur_sol(p.x, p.z)) + 0.1
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	var v: Vector3 = _pts[1] - p
	sk.activer(p, atan2(-v.x, -v.z))
	sk.support = null
	sk.refuge = p
	sk.dernier_sol = p
	if sk.chausse != bool(_essais[_e][1]):
		sk.basculer_ski(true)
	if sk.chausse:
		sk._cap_ski = atan2(-v.x, -v.z)


func _heurte() -> String:
	var l: PackedStringArray = PackedStringArray()
	var sk: CharacterBody3D = _main.skieur
	for i in range(sk.get_slide_collision_count()):
		var c: KinematicCollision3D = sk.get_slide_collision(i)
		l.append("%s n=%s" % [(c.get_collider() as Node).name if c.get_collider() is Node else "?", str(c.get_normal().snappedf(0.1))])
	return ", ".join(l)


func _tick() -> void:
	_f += 1
	if _e == 99 or _main.get("relief") == null or not _main.relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var sk: CharacterBody3D = _main.skieur
	if _lg == null:
		for l in _main.remontees.lignes:
			if String(l[0].name) == _cle:
				_lg = l[0]
		if _lg == null:
			_verif("%s : ligne présente" % _cle, false)
			_finir()
			return
		_main.aller_a_remontee(_lg)
		return
	_t += 1.0 / 60.0
	if _e == -1:
		if not _lg.pret or _lg.find_child("CollisionsLigne", true, false) == null or _t < 4.0:
			if _t > 240.0:
				_verif("gare construite", false)
				_finir()
			return
		if GareSocle.fiche(_lg, true).is_empty():
			_essais = AU_SOL
			sk.repeche.connect(func() -> void: _repeches += 1)
			_suivant()
			return
		var loc: Vector3 = _lg.global_transform.affine_inverse() * sk.global_position
		var y0: float = _lg.terrain(0.0)
		var pr: Vector3 = GareSocle.acces(_lg)
		_verif("%s : « Aller à » le pose au pied de la rampe" % _cle, not sk.enferme() and Vector2(loc.x - pr.x, loc.z - pr.z).length() < 4.0,
			"en %s, pied en %s, %.2f m sous le quai" % [str(loc.snappedf(0.1)), str(pr.snappedf(0.1)), y0 - loc.y])
		var s: Dictionary = GareSocle.fiche(_lg, true)
		var d1: float = float(_lg.pylones[0]["d"])
		print("       quai à %.2f m, neige devant la gare %.2f, à gauche %.2f ; pied de rampe à z = %.1f ; câble au premier pylône à %.2f m, %.2f m au-dessus de son sol" % [
			_lg.global_position.y + y0, _lg.global_position.y + _lg._sol(0.0, -1.0), _lg.global_position.y + _lg._sol(-10.0, 12.0), GareSocle.z_pied(_lg, s),
			_lg.global_position.y + _lg.y_cable(d1), _lg.y_cable(d1) - _lg._sol(0.0, -d1)])
		sk.repeche.connect(func() -> void: _repeches += 1)
		_suivant()
		return
	if _e >= _essais.size():
		_embarquer(sk)
		return
	var nom: String = _essais[_e][0]
	var p: Vector3 = sk.global_position
	var but: Vector3 = _pts[_k]
	var plan: Vector2 = Vector2(but.x - p.x, but.z - p.z)
	_y_min = minf(_y_min, p.y)
	if _repeches > 0:
		_verif(nom, false, "repêché vers le point %d, en %s" % [_k, str((_lg.global_transform.affine_inverse() * p).snappedf(0.1))])
		_repeches = 0
		_suivant()
		return
	if plan.length() < (TOL if not sk.chausse else 1.1):
		_k += 1
		_t = 0.0
		_d_min = INF
		if _k >= _pts.size():
			sk.entree = Vector2.ZERO
			var h: float = p.y - _lg.global_position.y - _lg.terrain(0.0) \
				- (LigneRemontee.GareTcdModerne.haut_monde(_lg, true, p) if LigneRemontee.GareTcdModerne.quai_releve(_lg) else 0.0)
			var haut: bool = bool(_essais[_e][2])
			_verif("%s : %s" % [nom, "jusqu'au quai" if _essais == AU_SOL else "rampe parcourue de bout en bout"], (absf(h) < 0.25) if haut else (h < -1.5),
				"arrivée %.2f m %s quai, toujours %s" % [absf(h), "sous le" if h < 0.0 else "au-dessus du", "à ski" if sk.chausse else "à pied"])
			if bool(_essais[_e][1]):
				_verif("%s : skis gardés aux pieds" % nom, sk.chausse)
			_suivant()
		return
	if sk.chausse:
		var a: float = angle_difference(sk._cap_ski, atan2(-plan.x, -plan.y))
		sk.entree = Vector2(clampf(-a * 2.5, -1.0, 1.0), -0.6 if sk.vitesse_ski() > 3.5 else (1.0 if absf(a) < 0.6 else 0.0))
	else:
		sk.cam_yaw = atan2(-plan.x, -plan.y)
		sk.entree = Vector2(0, 1)
	if plan.length() < _d_min - 0.05:
		_d_min = plan.length()
		_t = 0.0
	elif _t > PATIENCE:
		_verif(nom, false, "bloqué à %.2f m du point %d, en %s ; touche %s" % [plan.length(), _k, str((_lg.global_transform.affine_inverse() * p).snappedf(0.1)), _heurte()])
		sk.entree = Vector2.ZERO
		_suivant()


## Point du quai où l'on attend, à 2,3 m du câble (repère de la ligne), et le côté du quai.
func _s_quai() -> float:
	var m: Vector2 = _lg.x_montee_cabine(_lg.longueur_zone(true), "gare_aval")
	return _lg.s_gare(true, lerpf(m.x, m.y, 0.35))


func _dehors_quai() -> Vector3:
	return _lg._dehors(_s_quai())


func _attente() -> Vector3:
	var q: Vector3 = (_lg._point_cable(_s_quai())[0] as Vector3) + _dehors_quai() * 2.3
	return Vector3(q.x, _lg.terrain(0.0), q.z)


## Au quai, à pied : il marche vers la cabine qui passe portes ouvertes devant lui.
func _embarquer(sk: CharacterBody3D) -> void:
	var rm: RemonteesDomaine = _main.remontees
	sk.entree = Vector2.ZERO
	if not rm.a_bord.is_empty():
		_verif("arrivé à ski, déchaussé au quai : monté dans une cabine", rm.a_bord[0] == _lg, "après %.1f s, cabine %d" % [_t, int(rm.a_bord[1])])
		_finir()
		return
	if _t > (240.0 if _lg.pulsee() else 90.0):
		_verif("arrivé à ski, déchaussé au quai : monté dans une cabine", false, "rien en 90 s, en %s" % str((_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.1)))
		_finir()
		return
	if fmod(_t, 3.0) < 1.0 / 60.0:
		var lv: Vector3 = _lg.vehicule(_cab).global_transform.affine_inverse() * sk.global_position if _cab >= 0 else Vector3.INF
		print("       %.0f s : en %s, cabine visée %d (skieur en %s dans son repère, siège à %.2f), sur %s, assis %s" % [_t,
			str((_lg.global_transform.affine_inverse() * sk.global_position).snappedf(0.1)), _cab, str(lv.snappedf(0.1)),
			_lg.vehicule(0).place_assise(0).y, sk.support, sk.embarque])
	var m: Vector2 = _lg.x_montee_cabine(_lg.longueur_zone(true), "gare_aval")
	var att: Vector3 = _lg.global_transform * _attente()
	if _lg.pulsee() and not _lg.navette():          # (marche pulsée : on monte dans le train arrêté, à la porte la plus proche)
		_cab = _cabine_arretee(sk, "gare_aval")
	elif _cab < 0:
		for i in range(_lg._vehicules.size()):
			var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
			if String(z[0]) == "gare_aval" and float(z[1]) > m.x and float(z[1]) < lerpf(m.x, m.y, 0.6) \
					and absf((_lg.vehicule(i).global_transform.affine_inverse() * sk.global_position).z) < 0.5:      # (porte en face)
				_cab = i
	else:
		var z2: Array = _lg.zone(float(_lg._vehicules[_cab][1]))
		if String(z2[0]) != "gare_aval" or float(z2[1]) > m.y:
			_cab = -1
	var but: Vector3 = _lg.vehicule(_cab).global_position if _cab >= 0 else att
	if _cab >= 0 and _lg.pulsee():
		but = _vers_porte(sk)
	var plan: Vector2 = Vector2(but.x - sk.global_position.x, but.z - sk.global_position.z)
	_photo(sk, plan.length())
	if plan.length() > 0.25:
		sk.cam_yaw = atan2(-plan.x, -plan.y)
		sk.entree = Vector2(0, 1)


## Train arrêté (marche pulsée en boucle) : la cabine dont la porte est la plus proche du skieur, −1 si le train roule.
func _cabine_arretee(sk: CharacterBody3D, gare: String) -> int:
	var ic: int = -1
	var pres: float = 5.0
	for i in range(_lg._vehicules.size() if _lg.vitesse_reelle <= 0.001 else 0):
		var lp: Vector3 = _lg.vehicule(i).global_transform.affine_inverse() * sk.global_position
		if String(_lg.zone(float(_lg._vehicules[i][1]))[0]) == gare and absf(lp.x) < 4.0 and absf(lp.z) < pres:
			pres = absf(lp.z)
			ic = i
	return ic


## Il longe le quai jusqu'à la porte, puis entre droit.
func _vers_porte(sk: CharacterBody3D) -> Vector3:
	var v: Node3D = _lg.vehicule(_cab)
	var lp: Vector3 = v.global_transform.affine_inverse() * sk.global_position
	var lim: Vector2 = _lg.demi_interieur()
	if absf(lp.z) < 0.3 or absf(lp.x) < lim.x - 0.1 and absf(lp.z) < lim.y - 0.1:
		return v.global_position
	# (collé au flanc à côté de la porte : il recule d'un pas avant de longer)
	return v.global_transform * (Vector3(signf(lp.x) * 1.8, lp.y, lp.z) if absf(lp.x) < 1.3 else Vector3(lp.x, lp.y, 0.0))


var _prises: int = 0
var _attend: int = 0
var _cam: Camera3D = null


## --sorties=DOSSIER : trois images de l'embarquement (il approche, il franchit la porte, il est dedans), prises du bout du quai.
func _photo(sk: CharacterBody3D, dist: float) -> void:
	var dossier: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sorties="):
			dossier = a.trim_prefix("--sorties=")
	if dossier == "" or _prises >= 3:
		return
	if _attend == 0:
		RenderingServer.render_loop_enabled = false
		if _cab < 0 or dist > [2.7, 1.9, 1.2][_prises]:
			return
		RenderingServer.render_loop_enabled = true
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 62.0
		get_root().add_child(_cam)
	var sx: float = signf((_lg.global_transform.affine_inverse() * sk.global_position).x)
	var g: Vector3 = _lg.global_transform.affine_inverse() * _lg.vehicule(_cab).global_position
	var p: Vector3 = _lg.global_transform.affine_inverse() * sk.global_position
	_cam.look_at_from_position(_lg.global_transform * Vector3(p.x + sx * 1.6, p.y + 2.0, p.z - 5.0), _lg.global_transform * Vector3((g.x + p.x) * 0.5, p.y + 1.1, p.z), Vector3.UP)
	_cam.make_current()
	for c in get_root().find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	_attend += 1
	if _attend == 4:
		get_root().get_texture().get_image().save_png("%s/monte%d.png" % [dossier, _prises])
		_prises += 1
		_attend = 0
