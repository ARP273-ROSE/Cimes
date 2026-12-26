## Vues choisies autour d'une gare aval, câble relevé et passerelle à pied (toute station).
## Repère des points : gare aval de --ligne, x en travers (montée : côté de la ligne), y au-dessus du quai, d vers l'amont.
##   --vues=nom:x,y,d,x,y,d,champ;…   œil, point visé, champ (degrés) : une capture nom.png par vue dans --sorties=DOSSIER
##   --a-pied=lat,lon,lat,lon          tablier à suivre à pied d'un bout à l'autre (3 m de plus à chaque bout) : sol tous
##                                     les 0,5 m sans marche de plus de 0,45 m, passage d'un skieur debout libre
##   --chemin=x,d;x,d;…                chemin à pied depuis le quai (mêmes contrôles), repère de la gare
##   --etages                          le chemin change d'étage (escalier) : chaque tronçon repart de la hauteur où le
##                                     précédent finit, le skieur debout est testé 0,3 m plus haut (nez de marche), et la
##                                     hauteur d'arrivée de chaque tronçon est écrite
##   --amont                          repère des --vues à la gare AMONT : d compté depuis son nez, vers l'amont (derrière elle)
##   --cable=N                         hauteur du câble (montée, descente) tous les 5 m sur les N premiers mètres
##   --sols=x0,x1,d0,d1,pas            plan du sol sous le quai + 2,2 m : ce qui porte (décor, gare) et le relief affiché
##   godot --path moteur -s cimes/banc_vues.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--vues=…] [--a-pied=…]
extends SceneTree

const IMAGES_PAR_VUE: int = 150
const MARCHE_MAX: float = 0.45
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _attente: int = 0
var _ok: bool = true
var _cle: String = ""
var _amont: bool = false
var _sorties: String = ""
var _vues: Array = []
var _pied: PackedFloat64Array = PackedFloat64Array()
var _chemin: Array = []
var _etages: bool = false
var _y_suite: float = NAN
var _sols: PackedFloat64Array = PackedFloat64Array()
var _n_cable: float = 0.0
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _vue: int = -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a == "--etages":
			_etages = true
		elif a == "--amont":
			_amont = true
		elif a.begins_with("--ligne="):
			_cle = v
		elif a.begins_with("--sorties="):
			_sorties = v
		elif a.begins_with("--cable="):
			_n_cable = float(v)
		elif a.begins_with("--chemin="):
			for t in v.split(";", false):
				var c: PackedFloat64Array = t.split_floats(",")
				_chemin.append(Vector2(c[0], c[1]))
		elif a.begins_with("--sols="):
			_sols = v.split_floats(",")
		elif a.begins_with("--a-pied="):
			_pied = v.split_floats(",")
		elif a.begins_with("--vues="):
			for t in v.split(";", false):
				var n: PackedFloat64Array = t.get_slice(":", 1).split_floats(",")
				if n.size() == 7:
					_vues.append([t.get_slice(":", 0), n])
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _monde(x: float, y: float, d: float) -> Vector3:
	var l0: float = _lg.longueur_h() if _amont else 0.0
	var p: Vector3 = _lg.global_transform * Vector3(x, 0.0, -d - l0)
	p.y = (_lg.global_transform * Vector3(0.0, _lg.terrain(l0), 0.0)).y + y
	return p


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
		_cam = Camera3D.new()
		_cam.far = 12000.0
		get_root().add_child(_cam)
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)          # (la ligne et le détail se construisent autour du skieur)
	if not _lg.pret:
		# (une ligne se construit à l'approche du skieur, par tranches de temps réel ; pas prête : échec, aucune mesure —
		# sans ses têtes de pylônes, y_cable sort de son tableau)
		if Time.get_ticks_msec() - _attente > 300000:
			_verif("ligne « %s » construite" % _cle, false, "pas prête après 300 s réelles")
			_finir()
		return
	if _lg._tetes.size() != _lg.pylones.size() or (_lg.pylones.is_empty() and not _lg.famille.begins_with("cabine_tph")):
		_verif("tracé de la ligne calculé", false, "%d têtes pour %d pylônes" % [_lg._tetes.size(), _lg.pylones.size()])
		_finir()
		return
	if _debut < 0:
		_debut = _f
	if _f < _debut + 900:            # (bâtiments, relief fin et édifices finissent de se poser)
		_cam.make_current()
		_cam.global_position = _monde(20.0, 10.0, 40.0)
		return
	if _f == _debut + 900:
		_relever_cable()
		_plan_sols()
		_a_pied()
		_a_pied_quai()
		_main.commandes_skieur.visible = false
	var k: int = (_f - _debut - 900) / IMAGES_PAR_VUE
	if k >= _vues.size() or _sorties == "":
		_finir()
		return
	if k != _vue:
		_vue = k
		var n: PackedFloat64Array = _vues[k][1]
		_cam.fov = n[6]
		_cam.look_at_from_position(_monde(n[0], n[1], n[2]), _monde(n[3], n[4], n[5]), Vector3.UP)
	_cam.make_current()
	if (_f - _debut - 900) % IMAGES_PAR_VUE == IMAGES_PAR_VUE - 2:
		DirAccess.make_dir_recursive_absolute(_sorties)
		get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, _vues[k][0]])
		print("capture : %s" % _vues[k][0])


func _relever_cable() -> void:
	if _n_cable <= 0.0:
		return
	var y0: float = _lg.terrain(0.0)
	var d: float = 0.0
	while d <= _n_cable:
		print("  câble à %3.0f m : montée %+.2f, descente %+.2f, sol %+.2f (au-dessus du quai)" % [d, _lg.y_cable(d, true) - y0,
			_lg.y_cable(d, false) - y0, _lg._sol(0.0, -d) - y0])
		d += 5.0
	for i in range(_lg.pylones.size()):
		var dp: float = float(_lg.pylones[i]["d"])
		print("  pylône %2d à %6.1f m : câble à %.1f m du sol, déviation %.1f°, galets %s / %s" % [i, dp,
			_lg.y_cable(dp) - _lg.terrain(dp), rad_to_deg(_lg.deviation_pylone(i, true)), str(_lg.pylones[i].get("montee")), str(_lg.pylones[i].get("descente"))])


func _plan_sols() -> void:
	if _sols.size() != 5:
		return
	var etat: PhysicsDirectSpaceState3D = _lg.get_world_3d().direct_space_state
	var y0: float = _monde(0.0, 0.0, 0.0).y
	var d: float = _sols[2]
	while d <= _sols[3]:
		var t: String = "  d %+4.0f :" % d
		var x: float = _sols[0]
		while x <= _sols[1]:
			var p: Vector3 = _monde(x, 2.2, d)
			var r: Dictionary = etat.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 60.0))
			t += " %+5.1f/%+5.1f" % [NAN if r.is_empty() else (r["position"] as Vector3).y - y0, _main.relief.hauteur_sol(p.x, p.z) - y0]
			x += _sols[4]
		print(t)
		d += _sols[4]


func _a_pied() -> void:
	if _pied.size() != 4:
		return
	var a2: Vector2 = RemonteesDomaine.monde(_pied[0], _pied[1])
	var b2: Vector2 = RemonteesDomaine.monde(_pied[2], _pied[3])
	var a: Vector3 = Vector3(a2.x, 0.0, a2.y)
	var b: Vector3 = Vector3(b2.x, 0.0, b2.y)
	_suivre("passerelle", a, b, 3.0)


func _a_pied_quai() -> void:
	for k in range(1, _chemin.size()):
		var a: Vector2 = _chemin[k - 1]
		var b: Vector2 = _chemin[k]
		_suivre("chemin %d" % k, _monde(a.x, 0.0, a.y), _monde(b.x, 0.0, b.y), 0.0)


func _suivre(nom: String, a: Vector3, b: Vector3, bout: float) -> void:
	var l: float = Vector2(b.x - a.x, b.z - a.z).length()
	var u: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z) / l
	var etat: PhysicsDirectSpaceState3D = _lg.get_world_3d().direct_space_state
	var y0: float = _monde(0.0, 0.0, 0.0).y
	var corps: CapsuleShape3D = CapsuleShape3D.new()
	corps.radius = 0.3
	corps.height = 1.7
	var avant: float = _y_suite if _etages else NAN
	var pire: float = 0.0
	var ou: float = 0.0
	var pris: int = 0
	var vides: int = 0
	var t: float = -bout
	while t <= l + bout:
		var p: Vector3 = a + u * t
		# (partir d'un peu au-dessus du dernier sol trouvé : ni les câbles ni le portique ne comptent)
		var ys: float = (y0 + (3.5 if bout > 0.0 else 1.2)) if is_nan(avant) else avant + 1.2
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(p.x, ys, p.z), Vector3(p.x, ys - 12.0, p.z))
		var r: Dictionary = etat.intersect_ray(q)
		var y: float = _main.relief.hauteur_sol(p.x, p.z)
		if not r.is_empty():
			y = maxf(y, (r["position"] as Vector3).y) if y < ys else (r["position"] as Vector3).y
		elif t > 0.0 and t < l:
			vides += 1
		if not is_nan(avant) and absf(y - avant) > pire:
			pire = absf(y - avant)
			ou = t
		avant = y
		if t >= minf(bout, 0.5) and t < l - bout * 1.4:
			var s: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			s.shape = corps
			s.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 1.05 + (0.3 if _etages else 0.0), p.z))
			pris += 0 if etat.intersect_shape(s, 1).is_empty() else 1
		t += 0.5
	_verif(nom + " : tablier continu", vides == 0, "%d points sans sol sur %.0f m" % [vides, l])
	_verif(nom + " : pas de marche", pire <= MARCHE_MAX, "%.2f m au plus, à %.0f m" % [pire, ou])
	_verif(nom + " : passage libre debout", pris == 0, "%d points pris" % pris)
	if _etages:
		_y_suite = avant
		print("CHEMIN %s : arrivée à %+.2f m du quai" % [nom, avant - y0])


func _finir() -> void:
	print("BANC_VUES " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)
