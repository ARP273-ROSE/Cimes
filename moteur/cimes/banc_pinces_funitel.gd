## Pinces des funitels sur leurs deux câbles, de près.
##   godot --path moteur -s cimes/banc_pinces_funitel.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--sorties=DOSSIER]
## 1. Mesure, une image sur dix pendant 60 s : pour chaque cabine en ligne à moins de 90 m du skieur, écart (vertical, en
##    travers) entre le centre de chacune des quatre pinces, tel que posé, et le câble TEL QUE DESSINÉ (sommets du tube
##    creusés et accrochés comme par le nuanceur, segment droit entre deux) ; tolérance TOL.
## 2. Captures (--sorties) : pince en pleine portée, au passage d'un pylône, au lâcher, sur le rail, au quai, à la prise.
extends SceneTree

const TOL: float = 0.012              # m (le mors dépasse le câble de 2 cm)
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _sorties: String = ""
var _cam: Camera3D = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _ok: bool = true
var _n: int = 0
var _dy: float = 0.0
var _dx: float = 0.0
var _ou: String = ""
var _dy_abs: float = 0.0
var _k: int = 0
var _depuis: int = 0
var _pris: int = 0
## [nom, zone, abscisse (x dans la zone de gare, ou d en ligne : −1 portée, −2 pylône), œil : travers, haut, long, champ]
var _vues: Array = [["portee", "ligne", -1.0, 3.4, 0.9, -2.2, 42.0], ["portee_loin", "ligne", -1.0, 9.0, 0.6, -3.0, 42.0], ["pylone", "ligne", -2.0, 5.5, 1.6, -4.5, 46.0],
	["pince", "ligne", -1.0, 1.9, 0.35, -2.1, 40.0], ["lacher", "gare_amont_ou_aval", 1.6, 2.9, 0.75, -3.4, 60.0], ["rail", "gare_amont_ou_aval", 5.5, 2.4, 0.35, -3.2, 66.0], ["prise", "gare_amont_ou_aval", -1.6, 2.9, 0.75, 3.4, 60.0]]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		elif a.begins_with("--sorties="):
			_sorties = a.trim_prefix("--sorties=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	_debut = -9
	for l in _orphelines():
		print("BANC orpheline : ", l)
	print("BANC_PINCES_FUNITEL %s %s" % [_cle, "OK" if _ok else "ECHEC"])
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## Hauteur du câble dessiné en d (brin `m`), une charge en `dc` : le sommet le plus proche de la charge est sous elle.
func _y_dessine(d: float, dc: float, m: bool) -> float:
	_lg._fleche_affichee(dc, m)                  # (table des sommets)
	var zc: float = _demi
	# recopie du nuanceur (accrocher, puis fleche_points), avec les charges qu'on lui a données
	var ch: Array = []
	var nb: int = int(_lg._mat_cable.get_shader_parameter("n_charges_m" if m else "n_charges_d"))
	var q: PackedVector4Array = _lg._mat_cable.get_shader_parameter("charges_m" if m else "charges_d")
	for k in range(nb):
		var c4: Vector4 = q[k / 2]
		ch.append(Vector2(c4.x, c4.y) if k % 2 == 0 else Vector2(c4.z, c4.w))
	var ap: PackedFloat32Array = _lg._appuis
	var e: Array = _lg._d_sommets[0 if m else 1]
	var t: PackedFloat32Array = e[0]
	var pts: Array = []
	var j: int = t.bsearch(dc)
	for i in range(maxi(j - 9, 0), mini(j + 9, t.size())):
		var x: float = t[i]
		zc = _demi / sqrt(1.0 + float(e[2][i]) * float(e[2][i]))
		var but: float = x
		var x1: float = 0.0
		var x2: float = 0.0
		var mieux: float = maxf(float(e[3][i]), 2.0 * float(e[3][i]) - zc)
		for k in range(ap.size() - 1):
			if x >= ap[k] and x <= ap[k + 1]:
				x1 = ap[k]
				x2 = ap[k + 1]
		for c in ch:
			var a: float = (c as Vector2).x
			if a <= x1 or a >= x2:
				continue
			a += -zc if x < a else zc
			if a > x1 and a < x2 and absf(a - x) < mieux:
				mieux = absf(a - x)
				but = a
		var y: float = float(e[1][i]) + float(e[2][i]) * (but - x)
		x = but
		for k in range(ap.size() - 1):
			if x >= ap[k] and x <= ap[k + 1]:
				x1 = ap[k]
				x2 = ap[k + 1]
		y -= _lg._fleche(x, m)
		for c in ch:
			var b: float = (c as Vector2).x
			if b > x1 and b < x2:
				y += (c as Vector2).y * 0.5 * maxf(minf(zc, minf(b - x1, x2 - b)) - absf(x - b), 0.0)
		pts.append(Vector2(x, y))
	for i in range(pts.size() - 1):
		if d >= pts[i].x and d <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, (d - pts[i].x) / (pts[i + 1].x - pts[i].x))
	return NAN


var _demi: float = 0.0


func _mesurer() -> void:
	var dem: Variant = _lg._mat_cable.get_shader_parameter("demi_cadre")
	var demi0: float = 0.0 if dem == null else float(dem)
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	var xm: float = signf(_lg._x_brin(true))
	for i in range(_lg._vehicules.size()):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		if not v.visible or v._pince == null or _lg.zone_vehicule(i) != "ligne" or v.global_position.distance_to(_main.skieur.global_position) > 90.0:
			continue
		var lv: Vector3 = inv * v.global_position
		if -lv.z < 6.0 or -lv.z > _lg.longueur_h() - 6.0:
			continue                 # (nez : le câble s'y raccorde aux galets de la gare)
		var m: bool = _lg._cote(lv) == xm
		_demi = demi0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p: Vector3 = inv * (v._pince.global_transform * Vector3(sx * v.ecart_funitel * 0.5, 0.0, sz * CadreFunitel.DEMI))
				var ex: float = absf(absf(p.x) - (_lg.voie * 0.5 + (1.0 if absf(p.x) > absf(lv.x) else -1.0) * _lg.e_funitel() * 0.5))
				var y: float = _y_dessine(-p.z, -lv.z, m)
				if is_nan(y):
					continue
				_n += 1
				_dy_abs += absf(p.y - y)
				_dx = maxf(_dx, ex)
				if absf(p.y - y) > _dy:
					_dy = absf(p.y - y)
					_ou = "cabine %d à d = %.1f m, %s, pince %+.0f : %+.3f m" % [i, -lv.z, "montée" if m else "descente", sz, p.y - y]


## Pièces de pince dessinées au pied de la gare aval, sans cabine (relevé à Péclet le 28/12/2026).
func _orphelines() -> Array:
	var out: Array = []
	var o: Vector3 = _lg.global_transform * Vector3(0, _lg.terrain(0.0), 0)
	for q in _lg.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = q
		if g.is_visible_in_tree() and not (g is MultiMeshInstance3D):
			var b: AABB = g.global_transform * g.get_aabb()
			var c: Vector3 = b.get_center() - o
			if c.length() < 5.0 and c.y < 1.6 and b.size.length() < 9.0:
				out.append("%s %s %s" % [_lg.get_path_to(g), c, b.size])
		elif g is MultiMeshInstance3D and g.is_visible_in_tree():
			var mu: MultiMesh = (g as MultiMeshInstance3D).multimesh
			var n: int = mu.instance_count if mu.visible_instance_count < 0 else mu.visible_instance_count
			for i in range(n):
				if (g.global_transform * mu.get_instance_transform(i)).origin.distance_to(o) < 3.0 and not "Passagers" in String(_lg.get_path_to(g)):
					out.append("%s[%d/%d] %s, véhicule %s" % [_lg.get_path_to(g), i, n, g.global_transform * mu.get_instance_transform(i), (_lg._vehicules[i][0] as Node3D).global_position if i < _lg._vehicules.size() else "aucun"])
					break
	return out


func _cible(vue: Array) -> int:
	var n: int = _lg._vehicules.size()
	for i in range(n):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		var z: Array = _lg.zone(_lg.s_pose(i))
		var lv: Vector3 = _lg.global_transform.affine_inverse() * v.global_position
		var d: float = -lv.z
		if String(vue[1]) == "ligne":
			if String(z[0]) != "ligne" or not v.visible:
				continue
			if float(vue[2]) == -2.0:
				if absf(d - float(_lg.pylones[_i_pyl()]["d"])) < 1.2:
					return i
			elif absf(d - _d_portee()) < 4.0:
				return i
		elif String(z[0]) == "gare_aval":
			var x: float = float(vue[2]) if float(vue[2]) > 0.0 else float(z[2]) + float(vue[2])
			if absf(float(z[1]) - x) < 0.25:
				return i
	return -1


func _i_pyl() -> int:
	for i in range(_lg.pylones.size()):
		if float(_lg.pylones[i]["d"]) > 40.0:
			return i
	return 0


func _d_portee() -> float:
	var p: float = float(_lg.pylones[_i_pyl()]["d"])
	return p - minf(35.0, p * 0.5)


func _tick() -> void:
	_f += 1
	if _debut == -9 or _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var sk: Node = _main.skieur
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne « %s »" % _cle, false)
			_finir()
			return
		_main.aller_a_remontee(_lg)
		_cam = Camera3D.new()
		_cam.far = 9000.0
		_cam.near = 0.05
		get_root().add_child(_cam)
		return
	if not _lg.pret or _lg._vehicules.is_empty():
		return
	if _debut < 0:
		_debut = _f
	var g: int = _f - _debut
	if g < 600:
		return
	if g == 600:
		# sous le premier pylône loin de la gare
		var p: Vector3 = _lg.global_transform * Vector3(0.0, 0.0, -_d_portee())
		p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.1
		sk.activer(p, 0.0)
		sk.support = null
		sk.dernier_sol = p
		sk.refuge = p
		_main.commandes_skieur.visible = false
		print("       %s : %s, écart des câbles %.2f m, tension %.0f kN, cabine %.0f kg à vide" % [_cle, "va-et-vient" if _lg.navette() else "débrayable", _lg.e_funitel(), _lg._tension * 0.001, _lg.masse_vehicule()])
		return
	if g < 900:
		return
	if g < 900 + 3600:
		if g % 10 == 0:
			_mesurer()
		if not (_lg.navette() and _n < 40 and g > 4400):
			return
		_debut += 3000                # (va-et-vient : le train n'est pas encore passé)
		if _f > 60000:
			_debut = -99999
		return
	if g == 900 + 3600:
		_verif("pinces sur le câble dessiné", _n > 0 and _dy < TOL and _dx < TOL, "%d mesures, au pire %.1f cm de haut, %.1f cm de côté, moyenne %.1f cm (%s)" % [_n, _dy * 100.0, _dx * 100.0, _dy_abs / maxf(_n, 1) * 100.0, _ou])
	if _sorties == "" or _k >= _vues.size():
		_finir()
		return
	_cam.make_current()
	var vue: Array = _vues[_k]
	_depuis += 1
	if String(vue[1]) != "ligne" and _depuis == 1:
		_main.aller_a_remontee(_lg)
	var i: int = _cible(vue) if _depuis > 240 else -1
	if _pris == 0 and i < 0:
		if _depuis > 18000:
			print("       vue %s : pas de cabine" % vue[0])
			_k += 1
			_depuis = 0
		return
	if _pris == 0:
		_pris = _f
		_i_vue = i
	# (la caméra suit la cabine quelques images : rendu temporel stable)
	var v: VehiculeRemontee = _lg._vehicules[_i_vue][0]
	var b: Basis = v.global_transform.basis.orthonormalized()
	var c: Vector3 = v.global_position + b * Vector3(v.ecart_funitel * 0.5, 0.0, 0.0)
	if vue[1] != "ligne":               # (en gare, depuis l'intérieur de la boucle : murs)
		c = v.global_position + b * Vector3(-v.ecart_funitel * 0.5, 0.0, 0.0)
	elif vue[0] == "pince":
		c += b * (v._pince.basis * Vector3(0, 0, -CadreFunitel.DEMI))
	_cam.fov = vue[6]
	_cam.look_at_from_position(c + b * Vector3(float(vue[3]) * (1.0 if vue[1] == "ligne" else -1.0), vue[4], vue[5]), c + Vector3(0, -0.15, 0), Vector3.UP)
	if _f == _pris + 12:
		DirAccess.make_dir_recursive_absolute(_sorties)
		get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, vue[0]])
		print("capture : %s" % vue[0])
		_pris = 0
		_depuis = 0
		_k += 1


var _i_vue: int = 0
