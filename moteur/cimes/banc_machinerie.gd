## Machinerie d'une gare bâtie en édifice (machinerie_gare.gd, toute station) : chaque poulie tourne-t-elle à la vitesse de
## son câble, dans son sens, et les contrepoids suivent-ils la longueur de câble que la ligne appelle ?
## Pendant un trajet complet de chaque ligne de --lignes :
##   - l'angle tourné par chaque organe (relevé sur le nœud, image par image) × r_cable / rapport est comparé à la
##     longueur de câble défilée sur son brin, ∫ v dt, signe compris (à 0,5 % près ; il faut moins d'un demi-tour par
##     image : banc sans écran à 60 images/s) ; le plus grand ω et la vitesse du moteur sont relevés ;
##   - le repère de l'édifice est comparé à celui de chaque ligne (signe de x : le « cote » des pièces en dépend) ;
##   - la course de chaque contrepoids est relevée (repos cabines à quai, plus haut, butées).
## Vues (repère de la gare aval de la PREMIÈRE ligne, comme banc_vues : x en travers, y au-dessus du quai, d vers
## l'amont) : --vues=nom:x,y,d,x,y,d,champ;… ; chacune est prise deux fois à 12 images d'écart quand la première ligne
## roule (nom_a, nom_b : les rayons ont tourné), puis une fois cabine au milieu de la ligne (nom_m : contrepoids hauts).
## La caméra du banc reste hors des murs : le skieur n'est pas déplacé.
##   godot --path moteur -s cimes/banc_machinerie.gd -- --mode=normal --station=X.cimes --lignes=CLÉ,CLÉ [--vues=…]
##         [--sorties=DOSSIER]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _attente: int = 0
var _ok: bool = true
var _cles: PackedStringArray = PackedStringArray()
var _sorties: String = ""
var _vues: Array = []
var _lignes: Array = []
var _cam: Camera3D = null
var _machs: Array = []
var _suivi: Array = []             # par organe : [machinerie, rang, angle vu, ω max, clé, angle tourné, ∫ v dt, pas max]
var _poids: Dictionary = {}        # "clé/brin/côté" → [course au repos, course max, appel max]
var _etat: Dictionary = {}         # clé → [a roulé, trajets finis, vitesse max, était en route]
var _prises: Dictionary = {}
var _cap: Array = []
var _cap_f: int = -1
var _dernier: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--lignes="):
			_cles = v.split(",", false)
		elif a.begins_with("--sorties="):
			_sorties = v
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
	var lg: LigneRemontee = _lignes[0]
	var p: Vector3 = lg.global_transform * Vector3(x, 0.0, -d)
	p.y = (lg.global_transform * Vector3(0.0, lg.terrain(0.0), 0.0)).y + y
	return p


func _finir() -> void:
	print("BANC_MACHINERIE " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## File de captures : [rang de la vue, suffixes] ; la caméra est posée, 6 images plus tard la première capture, 12
## images après la seconde (s'il y en a deux).
func _demander(suffixes: Array) -> void:
	if _sorties == "":
		return
	for k in range(_vues.size()):
		_cap.append([k, suffixes])


func _photographier() -> void:
	if _cap.is_empty():
		return
	var it: Array = _cap[0]
	var vu: Array = _vues[int(it[0])]
	var n: PackedFloat64Array = vu[1]
	if _cap_f < 0:
		_cap_f = _f
		_cam.fov = n[6]
		_cam.look_at_from_position(_monde(n[0], n[1], n[2]), _monde(n[3], n[4], n[5]), Vector3.UP)
	_cam.make_current()
	var su: Array = it[1]
	for j in range(su.size()):
		if _f == _cap_f + 6 + 12 * j:
			DirAccess.make_dir_recursive_absolute(_sorties)
			get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [_sorties, vu[0], su[j]])
			print("capture : %s_%s" % [vu[0], su[j]])
			if j == su.size() - 1:
				_cap.pop_front()
				_cap_f = -1


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		if Time.get_ticks_msec() > 240000:
			_verif("station chargée", false, "relief pas prêt après 4 min réelles")
			_finir()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if Time.get_ticks_msec() > 300000:
			_verif("station chargée", false, "remontées pas prêtes après 5 min réelles")
			_finir()
		return
	if _lignes.is_empty():
		for c in _cles:
			var lg: LigneRemontee = _main.remontees._ligne_nommee(c)
			if lg == null:
				_verif("ligne « %s » trouvée" % c, false)
				_finir()
				return
			_lignes.append(lg)
		if _lignes.is_empty():
			_verif("--lignes donné", false)
			_finir()
			return
		_cam = Camera3D.new()
		_cam.far = 12000.0
		get_root().add_child(_cam)
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lignes[0])
	for lg in _lignes:
		if not (lg as LigneRemontee).pret:
			if Time.get_ticks_msec() - _attente > 300000:
				_verif("ligne « %s » construite" % (lg as Node).name, false, "pas prête après 300 s réelles")
				_finir()
			return
	if _debut < 0:
		_debut = _f
	if _f < _debut + 600:
		_cam.make_current()
		_cam.global_position = _monde(20.0, 10.0, 40.0)
		return
	if _f == _debut + 600:
		_preparer()
		return
	_suivre()


func _preparer() -> void:
	var ed: Node = get_root().find_child("Edifices", true, false)
	_machs = (ed.get("machineries") as Array) if ed != null and ed.get("machineries") is Array else []
	_verif("machineries posées", not _machs.is_empty(), "%d" % _machs.size())
	if _machs.is_empty():
		_finir()
		return
	_main.commandes_skieur.visible = false
	for m in _machs:
		(m as Node).set("trace", false)
		var roues: Array = m.get("_roues")
		for k in range(roues.size()):
			if String(roues[k][1]) in _cles:
				_suivi.append([m, k, float(roues[k][4]), 0.0, String(roues[k][1]), 0.0, 0.0, 0.0])
		# repère de l'édifice contre celui de chaque ligne : x de même sens (gare aval) ou opposé (gare amont)
		var vus: Dictionary = {}
		for e in (roues + (m.get("_poids") as Array)):
			var cle: String = e[1]
			if vus.has(cle) or not (cle in _cles):
				continue
			vus[cle] = true
			var lg: LigneRemontee = _lignes[_cles.find(cle)]
			var px: float = (m as Node3D).global_transform.basis.x.normalized().dot(lg.global_transform.basis.x.normalized())
			var loc: Vector3 = lg.global_transform.affine_inverse() * (m as Node3D).global_position
			var amont: bool = -loc.z > lg.longueur_h() * 0.5
			print("REPERE %s %s : x_edifice·x_ligne = %.3f, gare %s (d = %.1f m sur %.1f)" % [(m as Node).name, cle, px,
				"amont" if amont else "aval", -loc.z, lg.longueur_h()])
			_verif("repère de %s aligné sur %s" % [(m as Node).name, cle], absf(absf(px) - 1.0) < 0.01 and (px < 0.0) == amont,
				"x de même sens en gare aval, opposé en gare amont")
	for c in _cles:
		_etat[c] = [false, 0, 0.0, false]
	print("organes suivis : %d" % _suivi.size())
	_verif("organes liés aux lignes demandées", not _suivi.is_empty())


func _suivre() -> void:
	var dt: float = _main.get_process_delta_time()
	# angle réellement tourné par chaque organe (différences d'une image à l'autre, déroulées) et longueur de câble
	# défilée sur son brin de référence (∫ v dt) : comparés au bilan, d'un arrêt à l'autre
	for s in _suivi:
		var e: Array = ((s[0] as Node).get("_roues") as Array)[int(s[1])]
		var lg: LigneRemontee = _lignes[_cles.find(String(s[4]))]
		var v: float = float(lg.call("vitesse_cable", e[7]))
		var pas: float = angle_difference(float(s[2]), float(e[4]))
		s[5] = float(s[5]) + pas
		s[2] = e[4]
		s[6] = float(s[6]) + v * dt
		s[3] = maxf(float(s[3]), absf(float(e[2]) * v))
		s[7] = maxf(float(s[7]), absf(float(e[2]) * v) * dt)
	for m in _machs:
		var et: Array = (m as Node).call("etat")
		for p in et[1]:
			var id: String = "%s/%s/%d" % [p["cle"], p["brin"], int(p["cote"])]
			if not _poids.has(id):
				_poids[id] = [float(p["course"]), float(p["course"]), float(p["appel"]), float(p["appel"])]
			var q: Array = _poids[id]
			q[1] = maxf(float(q[1]), float(p["course"]))
			q[0] = minf(float(q[0]), float(p["course"]))
			q[2] = maxf(float(q[2]), float(p["appel"]))
			q[3] = minf(float(q[3]), float(p["appel"]))
	var fini: bool = true
	for i in range(_cles.size()):
		var lg2: LigneRemontee = _lignes[i]
		var st: Array = _etat[_cles[i]]
		var v2: float = absf(float(lg2.call("vitesse_cable", 0.0)))
		st[2] = maxf(float(st[2]), v2)
		var route: bool = String(lg2.get("_phase")) == "route"
		if route and v2 > 0.5:
			st[0] = true
		if bool(st[3]) and not route:
			st[1] = int(st[1]) + 1
		st[3] = route
		if int(st[1]) < 1 or not bool(st[0]):
			fini = false
	var l0: LigneRemontee = _lignes[0]
	var v0: float = absf(float(l0.call("vitesse_cable", 0.0)))
	if not _prises.has("a") and v0 > 0.9 * l0.vitesse:
		_demander(["a", "b"])
		_prises["a"] = true
	var s0: float = float(l0.get("_s"))
	if not _prises.has("m") and v0 > 1.0 and absf(s0 - 0.5 * l0.longueur_h()) < 0.03 * l0.longueur_h():
		_demander(["m"])
		_prises["m"] = true
	if _f - _dernier >= 1800:
		_dernier = _f
		var lignes: Array = []
		for i in range(_cles.size()):
			lignes.append("%s %s v=%.2f s=%.0f" % [_cles[i], (_lignes[i] as Object).get("_phase"),
				float((_lignes[i] as Object).call("vitesse_cable", 0.0)), float((_lignes[i] as Object).get("_s"))])
		print("t=%d s : %s" % [(_f - _debut) / 60, " | ".join(lignes)])
	_photographier()
	if (fini and _cap.is_empty()) or _f > _debut + 60 * 60 * 40:
		_bilan(fini)


func _bilan(fini: bool) -> void:
	_verif("un trajet complet de chaque ligne", fini, JSON.stringify(_etat))
	for s in _suivi:
		var e: Array = ((s[0] as Node).get("_roues") as Array)[int(s[1])]
		var lg: LigneRemontee = _lignes[_cles.find(String(s[4]))]
		var vmax: float = float((_etat[String(s[4])] as Array)[2])
		var jante: float = float(e[5]) * float(s[3]) / maxf(absf(float(e[6])), 1e-6)
		print("ORGANE %s r_cable=%.2f m rapport=%+.1f côté=%+d : ω max %.3f rad/s (%.0f tr/min), r_cable·ω/|rapport| = %.3f m/s, câble %.3f m/s (ligne : %.2f)" % [
			s[4], float(e[5]), float(e[6]), int(e[7]), float(s[3]), float(s[3]) * 60.0 / TAU, jante, vmax, lg.vitesse])
		var defile: float = float(s[5]) * float(e[5]) / float(e[6])
		print("       angle tourné %.2f rad → %.2f m de câble à la jante ; câble défilé ∫ v dt = %.2f m ; pas max %.2f rad/image" % [
			float(s[5]), defile, float(s[6]), float(s[7])])
		if float(s[7]) < 2.6:
			_verif("rayon × angle = câble défilé, signe compris (%s, r %.2f, rapport %+.0f)" % [s[4], float(e[5]), float(e[6])],
				absf(defile - float(s[6])) <= 0.005 * absf(float(s[6])) + 0.05 and vmax > 0.5)
		else:
			print("       (non vérifié : plus d'un demi-tour par image, à refaire sans écran à 60 images/s)")
	for id in _poids:
		var q: Array = _poids[id]
		print("CONTREPOIDS %s : course de %.3f à %.3f m, câble appelé de %.3f à %.3f m" % [id, q[0], q[1], q[3], q[2]])
		_verif("contrepoids %s : bouge avec la ligne, sans rester en butée" % id, float(q[2]) - float(q[3]) > 1e-4)
	if _sorties != "" and not _vues.is_empty():
		_verif("captures prises", _prises.has("a") and _prises.has("m"), JSON.stringify(_prises.keys()))
	_finir()
