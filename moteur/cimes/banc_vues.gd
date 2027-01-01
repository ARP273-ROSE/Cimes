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
##                                     nom « x@CLÉ/amont » ou « x@CLÉ » : la vue se prend à cette gare-là d'une autre ligne
##                                     (le skieur y va, 900 images d'attente) ; plusieurs gares en un seul lancement
##   --a-quai                          téléphériques va-et-vient tenus à quai, une cabine dans chaque gare, portes ouvertes
##   --train-a-quai                    lignes pulsées : chaque vue attend qu'un train soit dans la gare photographiée
##   --sobre                           rendu logiciel lent : caméra vers le ciel pendant l'attente, 14 images par vue
##   --pylones=1,5,…                  une vue de la tête de chacun de ces pylônes (rang depuis 0), prise du brin montant
##   --vehicule=nom:x,y,z,vise,champ;…  un véhicule suivi de près, le plus proche de la gare : œil dans son repère (x en travers,
##                                     y au-dessus du câble, z vers l'arrière), visé « vise » m sous le câble
##   --cable=N                         hauteur du câble (montée, descente) tous les 5 m sur les N premiers mètres
##   --sols=x0,x1,d0,d1,pas            plan du sol sous le quai + 2,2 m : ce qui porte (décor, gare) et le relief affiché
##   --autour=x,y,d,r                 objets dessinés à moins de r m de ce point (nœud, maillage, taille, matière) : pour
##                                     trouver ce qu'une image montre sans qu'on sache qui l'a posé
##   --delai=S                         secondes réelles laissées à la ligne pour se construire (300) ; davantage pour un
##                                     rendu logiciel sans carte graphique (xvfb-run, --rendering-driver opengl3)
##   godot --path moteur -s cimes/banc_vues.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--vues=…] [--a-pied=…]
extends SceneTree

const MARCHE_MAX: float = 0.45
var _par_vue: int = 150
var _attente_images: int = 900
var _sobre: bool = false
var _train_a_quai: bool = false
var _tenues: int = 0
var _a_quai: bool = false
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _attente: int = 0
var _rappel: int = 0
var _delai_ms: int = 300000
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
var _autour: PackedFloat64Array = PackedFloat64Array()
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _vue: int = -1
var _train_vu: Node3D = null
var _vue_f0: int = -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a == "--etages":
			_etages = true
		elif a == "--amont":
			_amont = true
		elif a == "--a-quai":
			_a_quai = true
		elif a == "--train-a-quai":
			_train_a_quai = true
		elif a == "--sobre":
			_sobre = true
			_par_vue = 14
			_attente_images = 500
		elif a.begins_with("--delai="):
			_delai_ms = int(a.trim_prefix("--delai=")) * 1000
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
		elif a.begins_with("--autour="):
			_autour = v.split_floats(",")
		elif a.begins_with("--a-pied="):
			_pied = v.split_floats(",")
		elif a.begins_with("--vehicule="):
			for t in v.split(";", false):
				var nv: PackedFloat64Array = t.get_slice(":", 1).split_floats(",")
				if nv.size() == 5:
					_vues.append([t.get_slice(":", 0), nv])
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
		_rappel = _attente
		_main.aller_a_remontee(_lg)          # (la ligne et le détail se construisent autour du skieur)
	if not _lg.pret:
		# (une ligne se construit à l'approche du skieur, par tranches de temps réel ; pas prête : échec, aucune mesure —
		# sans ses têtes de pylônes, y_cable sort de son tableau)
		var ecart: Vector3 = _main.skieur.global_position - _lg.global_position if _main.skieur != null else Vector3.ZERO
		if Time.get_ticks_msec() - _rappel > 20000 and Vector2(ecart.x, ecart.z).length() > 300.0:
			_rappel = Time.get_ticks_msec()       # (grande station : le premier transfert, avant la fin de l'arrivée, a été annulé)
			_main.aller_a_remontee(_lg)
		if Time.get_ticks_msec() - _attente > _delai_ms:
			_verif("ligne « %s » construite" % _cle, false, "pas prête après %d s réelles" % (_delai_ms / 1000))
			_finir()
		return
	# (ligne sans pylône, d'une seule portée de gare à gare — 3S du glacier, à Zermatt : son tracé est calculé dès que
	# sa boucle existe ; avant, « 0 têtes pour 0 pylônes » et aucune vue)
	if _lg._tetes.size() != _lg.pylones.size() or (_lg.pylones.is_empty() and _lg._boucle.is_empty() and not _lg.famille.begins_with("cabine_tph") and not _lg is Funival):
		_verif("tracé de la ligne calculé", false, "%d têtes pour %d pylônes" % [_lg._tetes.size(), _lg.pylones.size()])
		_finir()
		return
	if _debut < 0:
		_debut = _f
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--pylones="):
				for k in a.trim_prefix("--pylones=").split(","):
					var d: float = float(_lg.pylones[int(k)]["d"])
					var y: float = _lg.y_cable(d) - _lg.terrain(0.0)
					print("pylône %s : à %.0f m, dessin %s" % [k, d, str(PyloneFunitel.fiche(_lg.reglage("dessin_pylones", {}), d))])
					_vues.append(["p%02d" % int(k), PackedFloat64Array([4.5, y - 3.5, d - 24.0, 0.0, y - 3.0, d, 62.0])])
					# (de près : le balancier du brin montant, de côté puis d'en dessous ; repère de la gare du bas : sans --amont)
					var xb: float = _lg._x_brin(true)
					_vues.append(["p%02dg" % int(k), PackedFloat64Array([xb + signf(xb) * 4.2, y - 0.7, d - 2.6, xb, y - 0.15, d, 50.0])])
					_vues.append(["p%02dd" % int(k), PackedFloat64Array([xb + signf(xb) * 1.6, y - 2.6, d - 4.6, xb, y, d, 50.0])])
		if _amont:
			_skieur_a_l_amont()
	if _f < _debut + _attente_images:            # (bâtiments, relief fin et édifices finissent de se poser)
		_cam.make_current()
		_cam.global_position = _monde(20.0, 10.0, 40.0)
		if _sobre:
			_cam.far = 60.0
			_cam.fov = 5.0
			_cam.global_position.y += 900.0
			_cam.rotation = Vector3(PI * 0.49, 0.0, 0.0)
		return
	if _f == _debut + _attente_images:
		_relever_cable()
		_plan_sols()
		_dire_autour()
		_a_pied()
		_a_pied_quai()
		_main.commandes_skieur.visible = false
	if _a_quai and _lg.pret and _lg is Telepherique:
		var tq: Telepherique = _lg
		if tq._phase != "quai":
			tq._phase = "quai"
			tq._s = tq._x_quai(true)
			tq._s_cab1 = tq._x_quai(false)
		tq.cycler_portes(true)
	if _f < _debut + _attente_images or not _lg.pret:
		_debut = maxi(_debut, _f - _attente_images)
		_cam.make_current()
		_cam.global_position = _monde(20.0, 10.0, 40.0)
		if _sobre:
			_cam.far = 60.0
			_cam.fov = 5.0
			_cam.global_position.y += 900.0
			_cam.rotation = Vector3(PI * 0.49, 0.0, 0.0)
		return
	var k: int = _vue + 1 if _vue_f0 < 0 else _vue
	if k >= _vues.size() or _sorties == "":
		_finir()
		return
	if k != _vue:
		var lieu: PackedStringArray = String(_vues[k][0]).get_slice("@", 1).split("/") if "@" in String(_vues[k][0]) else PackedStringArray()
		if not lieu.is_empty() and (String(_lg.name) != lieu[0] or _amont != (lieu.size() > 1 and lieu[1] == "amont")):
			var autre: LigneRemontee = _main.remontees._ligne_nommee(lieu[0])
			if autre == null:
				_verif("ligne « %s » trouvée" % lieu[0], false)
				_finir()
				return
			if autre != _lg:
				_main.aller_a_remontee(autre)
			_lg = autre
			_amont = lieu.size() > 1 and lieu[1] == "amont"
			if _amont:
				_skieur_a_l_amont()
			_debut += _attente_images
			return
		_vue = k
		_vue_f0 = _f
		var n: PackedFloat64Array = _vues[k][1]
		_cam.fov = n[n.size() - 1]
		_cam.far = 12000.0
		_train_vu = null
		if n.size() == 5:
			var ici: Vector3 = _monde(0.0, 0.0, 150.0 if String(_vues[k][0]).begins_with("train") else 25.0)   # (un train : en pleine ligne)
			for e in _lg._vehicules:
				if is_instance_valid(e[0]) and e[0].is_visible_in_tree() and (_train_vu == null or e[0].global_position.distance_to(ici) < _train_vu.global_position.distance_to(ici)):
					_train_vu = e[0]
			print("véhicule suivi : %s" % ("aucun" if _train_vu == null else "à %.0f m de la gare" % _train_vu.global_position.distance_to(ici)))
		else:
			_cam.look_at_from_position(_monde(n[0], n[1], n[2]), _monde(n[3], n[4], n[5]), Vector3.UP)
	if _train_vu != null:
		var m: PackedFloat64Array = _vues[k][1]
		var o: Vector3 = _train_vu.global_position
		_cam.look_at_from_position(o + _train_vu.global_transform.basis.orthonormalized() * Vector3(m[0], m[1], m[2]), o - Vector3(0, m[3], 0), Vector3.UP)
	_cam.make_current()
	if _train_a_quai and _f - _vue_f0 == _par_vue - 3 and _tenues < 20000 and _lg.pulsee() and not _train_en_gare():
		_vue_f0 += 1
		_tenues += 1
	if _f - _vue_f0 == _par_vue - 2:
		_vue_f0 = -1
		DirAccess.make_dir_recursive_absolute(_sorties)
		get_root().get_texture().get_image().save_png("%s/%s.png" % [_sorties, String(_vues[k][0]).get_slice("@", 0)])
		print("capture : %s (%d appels de dessin, %d triangles)" % [_vues[k][0], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
		_compter_vehicules(String(_vues[k][0]))


func _train_en_gare() -> bool:
	for e in _lg._vehicules:
		if String(_lg.zone(float(e[1]))[0]) == ("gare_amont" if _amont else "gare_aval"):
			return true
	return false


## --autour : ce qui est dessiné près d'un point (instances de MultiMesh comprises), du plus proche au plus lointain.
func _dire_autour() -> void:
	if _autour.size() < 4:
		return
	var p: Vector3 = _monde(_autour[0], _autour[1], _autour[2])
	var r: float = _autour[3]
	var l: Array = []
	for g0 in get_root().find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = g0
		if not g.is_visible_in_tree():
			continue
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
		if mm != null:
			if mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			for i in range(mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count):
				var xf: Transform3D = g.global_transform * mm.get_instance_transform(i)
				var bi: AABB = xf * mm.mesh.get_aabb()
				if bi.grow(r).has_point(p) and bi.get_longest_axis_size() < 12.0:
					l.append([bi.get_center().distance_to(p), "%s [%d]" % [g.get_path(), i], bi])
			continue
		var b: AABB = g.global_transform * g.get_aabb()
		if b.grow(r).has_point(p):
			l.append([b.get_center().distance_to(p), str(g.get_path()), b])
	l.sort_custom(func(u: Array, w: Array) -> bool: return float(u[0]) < float(w[0]))
	print("AUTOUR de %s, %d objet(s)" % [str(p.snappedf(0.1)), l.size()])
	for e in l.slice(0, 60):
		var bb: AABB = e[2]
		print("AUTOUR %.1f m : %s taille %s centre %s" % [e[0], e[1], str(bb.size.snappedf(0.01)), str((bb.get_center() - p).snappedf(0.01))])


## --amont : le skieur à la gare amont, comme le joueur qui la regarde, et caché (hors des images). Resté à la gare
## aval, il tenait la gare amont au-delà de la portée des véhicules dès que le régulateur réduisait le détail des
## remontées (1 400 m, puis 980, puis 700 : la portée se compte du skieur) — gare amont de Brochaux, à 876 m,
## photographiée avec ou sans ses sièges selon l'instant où le régulateur passait au détail 2/2 (26/12/2026).
func _skieur_a_l_amont() -> void:
	var sk: Node3D = _main.skieur
	if sk == null:
		return
	var p: Vector3 = _monde(-signf(_lg._x_brin(true)) * (_lg.voie * 0.5 + 14.0), 0.0, 8.0)
	p.y = _main.relief.hauteur_sol(p.x, p.z) + 0.1
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	var amont: Vector3 = -_lg.global_transform.basis.z
	sk.call("activer", p, atan2(-amont.x, -amont.z))
	# (dernier sol sûr ici aussi : les collisions du relief se bâtissent à la demande, et le rattrapage de chute le
	# renvoyait à la gare aval — télécabine de 1 430 m)
	sk.set("support", null)
	sk.set("refuge", p)
	sk.set("dernier_sol", p)
	sk.visible = false


## Véhicules de la ligne dessinés à l'instant de la capture, et ceux à moins de 150 m de la gare du repère : les vrais
## (nœuds visibles) et les lointains (instances du MultiMesh « VehiculesLoin0 », posées par le noyau au-delà de 120 m
## du skieur). Aux heures d'exploitation, une ligne qui roule sans aucun véhicule dessiné, ou sans aucun près d'une
## gare à portée du skieur, est un défaut.
func _compter_vehicules(vue: String) -> void:
	var l0: float = _lg.longueur_h() if _amont else 0.0
	var gare: Vector3 = _monde(0.0, 0.0, 0.0)
	var vus: int = 0
	var pres: int = 0
	for e in _lg._vehicules:
		var v: Node3D = e[0]
		if is_instance_valid(v) and v.is_visible_in_tree():
			vus += 1
			if Vector2(v.global_position.x - gare.x, v.global_position.z - gare.z).length() < 150.0:
				pres += 1
	var loin: int = 0
	var mmi: MultiMeshInstance3D = _lg.get_node_or_null("VehiculesLoin0") as MultiMeshInstance3D
	if mmi != null and mmi.is_visible_in_tree() and mmi.multimesh != null:
		var buf: PackedFloat32Array = RenderingServer.multimesh_get_buffer(mmi.multimesh.get_rid())
		var n: int = buf.size() / 12
		if mmi.multimesh.visible_instance_count >= 0:
			n = mini(n, mmi.multimesh.visible_instance_count)
		for j in range(n):
			if absf(buf[j * 12]) + absf(buf[j * 12 + 1]) + absf(buf[j * 12 + 2]) > 0.001:       # (échelle nulle : pas dessinée)
				loin += 1
				if absf(buf[j * 12 + 11] + l0) < 150.0:
					pres += 1
	var sk: Node3D = _main.skieur
	var d_sk: float = Vector2(sk.global_position.x - gare.x, sk.global_position.z - gare.z).length() if sk != null else 0.0
	var h: float = OccupationRemontees.heure()
	print("  véhicules (%s) : %d sur %d dessinés (%d vrais, %d lointains), %d à moins de 150 m de la gare ; skieur à %.0f m, portée %.0f m, ligne de %.0f m, %s, occupation %.2f à %.2f h" % [
		vue, vus + loin, _lg._vehicules.size(), vus, loin, pres, d_sk, _lg._vehicules_jusqua, _lg.longueur_h(),
		"roule" if _lg.roule and _lg.is_processing() else "à l'arrêt", _lg.occupation(true), h])
	if not _lg.roule or _lg._vehicules.is_empty() or h < OccupationRemontees.OUVERTURE or h > OccupationRemontees.FERMETURE:
		return
	_verif("véhicules dessinés (%s)" % vue, vus + loin > 0)
	# (va-et-vient, ligne pulsée ou peu garnie : la gare peut être vide un moment ; gare hors de portée du skieur : normal)
	if not _lg.vaetvient() and not _lg.pulsee() and _lg._vehicules.size() >= 12 and _lg.longueur_boucle / _lg._vehicules.size() < 100.0 and d_sk < _lg._vehicules_jusqua - 180.0:
		_verif("véhicules dessinés près de la gare (%s)" % vue, pres > 0, "%d dessinés, aucun à moins de 150 m" % (vus + loin))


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
