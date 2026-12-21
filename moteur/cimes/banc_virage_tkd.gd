## Pylônes de virage des téléskis à perches débrayables (VirageTkd) : pour chaque ligne TKD coudée d'une station,
## déviation en plan et en hauteur des deux brins à chaque pylône de virage, câble tangent à la grande poulie, sens et
## vitesse de rotation, jeux des perches vides et occupées, coût (triangles, surfaces, nœuds).
##   --essai : sans station, quatre lignes d'essai (virages à droite et à gauche, bosse et creux, montée à droite et à gauche)
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_virage_tkd.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--dossier=SORTIE] [--sans-virage-tkd] [--allege]   (dossier : captures, sans --headless)
extends SceneTree

var _attente_ms: int = 90000          # (--attente=S : machine lente)

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _depart: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _dossier: String = ""
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _debut: int = 0
var _bilan: Dictionary = {"lignes": 0, "pylones": 0, "brins": 0, "tri": 0, "surf": 0, "noeuds": 0}
var _occupe: bool = false


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--attente="):
			_attente_ms = int(a.trim_prefix("--attente=")) * 1000
		elif a.begins_with("--dossier="):
			_dossier = a.trim_prefix("--dossier=")
	LigneRemontee.fusion_pylones = false   # (la fusion lointaine sort les pièces fixes du pylône : elles échappaient aux jeux)
	if "--essai" in OS.get_cmdline_user_args():
		_essai()
		return
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _essai() -> void:
	await process_frame
	if "--allege" in OS.get_cmdline_user_args():
		PerfManager.allege = true
	var bosse: float = 2.5                  # (--bosse=M : plus haute, poulies plus penchées)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bosse="):
			bosse = float(a.trim_prefix("--bosse="))
	for sens in [true, false]:
		for a in ([1.0, -1.0] if not "--court" in OS.get_cmdline_user_args() else [1.0]):
			var lg: LigneRemontee = LigneRemontee.new()
			var prof: PackedVector2Array = PackedVector2Array()
			for k in range(27):
				var d: float = k * 10.0
				prof.append(Vector2(d, d * 0.22 + bosse * a * sin(d * PI / 130.0)))
			lg.profil = prof
			lg.famille = "perche_debrayable"
			lg.constructeur = "Poma"
			lg.name = "essai_%s_%s" % ["droite" if sens else "gauche", "bosse" if a > 0.0 else "creux"]
			lg.pylones = [{"d": 60.0, "x": 0.0}, {"d": 120.0, "x": 18.0 * a}, {"d": 200.0, "x": 10.0 * a}]
			lg.axe_coude = true
			lg.voie = 3.0
			lg.vitesse = 2.6
			lg.espacement = 12.0
			lg.sens_droite = sens
			lg.diametre_cable = 16.0
			root.add_child(lg)
			await lg.construire()
			for _k in range(600):
				if lg.pret:
					break
				await process_frame
			if not lg.pret:
				_verif("%s construite" % lg.name, false)
				continue
			_lg = lg
			await _ligne()
			lg.queue_free()
	for cle in _pires:
		print("PIRE %-28s %8.2f  %s" % [cle, float(_pires[cle][0]), _pires[cle][1]])
	print("BILAN %s" % JSON.stringify(_bilan))
	print("BANC_VIRAGE_TKD " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	if not cond or detail != "":
		print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	for cle in _pires:
		print("PIRE %-28s %8.2f  %s" % [cle, float(_pires[cle][0]), _pires[cle][1]])
	_bilan["brins_ordinaires"] = _ordinaires
	print("BILAN %s" % JSON.stringify(_bilan))
	print("BANC_VIRAGE_TKD " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	if _occupe:
		return
	var relief = _main.get("relief") if _main != null else null
	if not _lance and (relief == null or not relief.pret or _main.remontees == null or not _main.remontees.pret) \
			and Time.get_ticks_msec() - _depart > _attente_ms:
		_verif("station chargée", false, "pas prête après %d s" % (_attente_ms / 1000))
		_finir()
		return
	if _f < 30 or relief == null or not relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			var lg: LigneRemontee = e[0]
			if lg.famille == "perche_debrayable" and _virages(lg).size() > 0 and (_seules.is_empty() or String(lg.name) in _seules):
				_a_faire.append(lg)
		print("%d téléskis à perches débrayables avec virage" % _a_faire.size())
		_suivante()
		return
	if _lg == null:
		return
	if not _lg.pret:
		if Time.get_ticks_msec() - _debut > 120000:
			_verif("%s construite" % _lg.name, false)
			_suivante()
		return
	_occupe = true
	await _ligne()
	_occupe = false
	_suivante()


func _suivante() -> void:
	_lg = null
	if _a_faire.is_empty():
		_finir()
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


## Rangs des pylônes déviés de plus de 0,05 rad en plan.
func _virages(lg: LigneRemontee) -> Array:
	var r: Array = []
	for i in range(lg.pylones.size()):
		if (lg.pylones[i] as Dictionary).has("x") and absf(_angle(lg, i)) > 0.05:
			r.append(i)
	return r


func _angle(lg: LigneRemontee, i: int) -> float:
	var P: Array = lg.pylones
	var d: float = float(P[i]["d"])
	var x: float = float(P[i].get("x", 0.0))
	var a: Vector2 = Vector2(float(P[i - 1]["d"]), float(P[i - 1].get("x", 0.0))) if i > 0 else Vector2.ZERO
	var b: Vector2 = Vector2(float(P[i + 1]["d"]), float(P[i + 1].get("x", 0.0))) if i < P.size() - 1 else Vector2(lg.longueur_h(), 0.0)
	return atan2(b.y - x, b.x - d) - atan2(x - a.y, d - a.x)


func _cout(n: Node) -> Vector3i:
	var r: Vector3i = Vector3i(0, 0, 1)
	for c in n.find_children("*", "", true, false):
		r.z += 1
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var m: Mesh = (c as MeshInstance3D).mesh
			r.y += m.get_surface_count()
			for s in range(m.get_surface_count()):
				var ar: Array = m.surface_get_arrays(s)
				r.x += ((ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if ar[Mesh.ARRAY_INDEX] != null else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return r


func _ligne() -> void:
	_bilan["lignes"] += 1
	print("LIGNE %s voie %.2f sens_droite %s vitesse %.2f %s" % [_lg.name, _lg.voie, _lg.sens_droite, _lg.vitesse, _lg.constructeur])
	for e in _lg._pyl:
		var py: PyloneRemontee = e[0]
		var i: int = int(String(py.name).trim_prefix("P")) - 1
		if i < 0 or absf(_angle(_lg, i)) <= 0.05:
			continue
		_bilan["pylones"] += 1
		var c: Vector3i = _cout(py)
		if _sans:
			_bilan["tri"] += c.x
			_bilan["surf"] += c.y
			_bilan["noeuds"] += c.z
			continue
		_bilan["tri"] += c.x
		_bilan["surf"] += c.y
		_bilan["noeuds"] += c.z
		print("  %s d %.1f cote %d angle %.1f° h %.2f dy_retour %.2f tri/surf/noeuds %s" % [py.name, e[1], py.cote, rad_to_deg(_angle(_lg, i)), py.hauteur, py.dy_retour, c])
		for m in [true, false]:
			if py.cote != 0 and m != (py.cote == 1):
				continue
			_bilan["brins"] += 1
			var u: Vector3 = (py.dirs_cable[m][0] as Vector3).normalized()
			var v: Vector3 = (py.dirs_cable[m][1] as Vector3).normalized()
			var b: Vector3 = v - u
			var dehors: float = signf(py._x_brin(m) - py.x_fut) * b.x
			# (β : direction du centre de la poulie, vue le long du câble : 0 dessous, 90 à plat dehors, −90 à plat dedans, 180 dessus)
			print("    %s dev %.2f° en travers %.2f° en hauteur %.2f° beta %.0f genre '%s' libre %s x %.2f" % ["montee" if m else "retour",
				rad_to_deg(u.angle_to(v)), rad_to_deg(b.x), rad_to_deg(b.y), rad_to_deg(atan2(dehors, -b.y)), py.genre_poulie_tkd(m), py.retour_libre, py._x_brin(m) - py.x_fut])
			if py.virage_tkd.has(m):
				_poulie(py, m, i)
				_jeux(py, m)
			elif not _sans:
				_ordinaires += 1
		if _dossier != "":
			await _captures(py, float(e[1]))


var _sans: bool = "--sans-virage-tkd" in OS.get_cmdline_user_args()
var _ordinaires: int = 0
var _pires: Dictionary = {}


func _pire(cle: String, v: float, ou: String, bas: bool = true) -> void:
	if not _pires.has(cle) or (v < float(_pires[cle][0]) if bas else v > float(_pires[cle][0])):
		_pires[cle] = [v, ou]


## Câble tracé (boucle du jeu) contre la poulie posée, puis sens et vitesse de rotation.
func _poulie(py: PyloneRemontee, m: bool, i: int) -> void:
	var ou: String = "%s %s %s" % [_lg.name, py.name, "montée" if m else "retour"]
	var p: Dictionary = py.virage_tkd[m]
	var inv: Transform3D = py.transform.affine_inverse()
	var o: Vector3 = p["op"]
	var n: Vector3 = p["n"]
	var r: float = p["r"]
	var c: Vector3 = p["c"]
	var touche: float = 0.0            # m de câble dans la gorge
	var dedans: float = 0.0            # m : axe du câble en dedans de sa place, au pire
	var biais: float = 0.0             # m : écart au plan de la poulie là où le câble la touche
	var bas: float = INF
	var prec: Vector3 = Vector3.INF
	for k in range(_lg._boucle.size()):
		var a: Vector3 = inv * _lg._boucle[k]
		if prec != Vector3.INF and minf(a.distance_to(c), prec.distance_to(c)) < 4.0:
			var pas: int = maxi(1, int(ceil(a.distance_to(prec) / 0.01)))
			for j in range(pas):
				var q: Vector3 = prec.lerp(a, (j + 0.5) / pas)
				if q.distance_to(c) > 1.2:
					continue
				var v: Vector3 = q - o
				var h: float = v.dot(n)
				var ra: float = (v - n * h).length()
				bas = minf(bas, ra - r)
				if ra - r < 0.002:
					touche += a.distance_to(prec) / pas
					biais = maxf(biais, absf(h))
		prec = a
	dedans = maxf(-bas, 0.0)
	var arc: float = r * float(p["th"])
	_verif("%s : câble dans la gorge" % ou, touche > arc * 0.8 and dedans < 0.003 and biais < 0.007 and bas < 0.002,
		"" if touche > arc * 0.8 and dedans < 0.003 and biais < 0.007 and bas < 0.002 else "touche %.0f mm (arc %.0f), enfoncé %.1f mm, au plus près %.1f mm, biais %.1f mm" % [touche * 1000, arc * 1000, dedans * 1000, bas * 1000, biais * 1000])
	_pire("câble enfoncé (mm)", dedans * 1000.0, ou, false)
	_pire("biais dans la gorge (mm)", biais * 1000.0, ou, false)
	# côté : le centre là où le câble tourne
	var tourne_a: float = signf(_angle(_lg, i))
	_verif("%s : poulie du bon côté" % ou, signf(((p["op"] as Vector3) - c).x) == tourne_a)
	_bilan["droite" if tourne_a > 0.0 else "gauche"] = int(_bilan.get("droite" if tourne_a > 0.0 else "gauche", 0)) + 1
	if absf(rad_to_deg(Vector3.UP.angle_to(n))) > float(_pires.get("poulie penchée (°)", [0.0])[0]):
		_pire("poulie penchée (°)", rad_to_deg(Vector3.UP.angle_to(n)), ou, false)
	# rotation : le point de la jante au contact avance comme le câble
	for pq in py._poulies_tkd:
		var roue: Node3D = pq[0]
		if String(roue.name).begins_with("RoueVirage") and roue.position.distance_to(o) < 0.01:
			var t0: Transform3D = roue.transform
			var au_cable: Vector3 = t0.affine_inverse() * (o - (p["vp"] as Vector3) * r)
			py.tourner_roues(0.01 / PyloneRemontee.R_GALET)          # (10 mm de câble)
			var dep: Vector3 = roue.transform * au_cable - t0 * au_cable
			py.tourner_roues(-0.01 / PyloneRemontee.R_GALET)
			var sens: Vector3 = (p["dir"] as Vector3) * (1.0 if m else -1.0)
			_verif("%s : tourne avec le câble" % ou, absf(dep.dot(sens) - 0.01) < 0.0001, "" if absf(dep.dot(sens) - 0.01) < 0.0001 else "%.2f mm pour 10" % (dep.dot(sens) * 1000.0))


var _mats: Dictionary = {}               # premier sommet d'un triangle -> matériau
var _plaques: Dictionary = {}              # premiers sommets des triangles des plaques (le reste : pylône)


## Triangles du pylône et de ses plaques près du brin (repère du pylône) : [poulie, reste], hors galet détecteur (il roule
## sur le câble).
func _triangles(py: PyloneRemontee, boite: AABB) -> Array:
	var r: Array = [PackedVector3Array(), PackedVector3Array()]
	_plaques = {}
	_mats = {}
	var noeuds: Array = [py]
	var pan: Node = _lg.find_child("Panneaux_%s" % py.name, true, false)
	if pan != null:
		noeuds.append(pan)
	for racine in noeuds:
		for mi in (racine as Node).find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = (mi as Node3D).transform
			var genre: int = 1
			var nd: Node = mi.get_parent()
			while nd != racine and nd != null:
				xf = (nd as Node3D).transform * xf
				if String(nd.name).begins_with("Detecteur"):
					genre = -1
				elif String(nd.name).begins_with("RoueVirage"):
					genre = 0
				nd = nd.get_parent()
			if genre < 0 or (mi as MeshInstance3D).mesh == null:
				continue
			if racine != py:
				xf = py.transform.affine_inverse() * (racine as Node3D).transform * xf
			var me: Mesh = (mi as MeshInstance3D).mesh
			for sf in range(me.get_surface_count()):
				var f: PackedVector3Array = _faces(me, sf)
				var mt: Material = (mi as MeshInstance3D).get_active_material(sf)
				var nom_m: String = String(mt.resource_name).trim_prefix("remontee_") if mt != null else "?"
				for k in range(0, f.size() - 2, 3):
					var a: Vector3 = xf * f[k]
					var b: Vector3 = xf * f[k + 1]
					var c: Vector3 = xf * f[k + 2]
					var bb: AABB = AABB(a, Vector3.ZERO).expand(b).expand(c)
					if bb.intersects(boite):
						var g2: int = 0 if genre == 1 and racine == py and _sur_roue(py, a) and _sur_roue(py, b) and _sur_roue(py, c) else genre
						if g2 == 1 and racine == py and _sur_galet(py, a) and _sur_galet(py, b) and _sur_galet(py, c):
							continue
						r[g2].append_array(PackedVector3Array([a, b, c]))
						_mats[a] = nom_m
						if racine != py:
							_plaques[a] = true
	return r


## Triangles d'une surface (sommets à plat, indices dépliés).
static func _faces(me: Mesh, sf: int) -> PackedVector3Array:
	var ar: Array = me.surface_get_arrays(sf)
	var vx: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var ix: Variant = ar[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).is_empty():
		return vx
	var f: PackedVector3Array = PackedVector3Array()
	f.resize((ix as PackedInt32Array).size())
	for n in range(f.size()):
		f[n] = vx[(ix as PackedInt32Array)[n]]
	return f


## Version allégée : la roue est fondue dans le pylône, on la reconnaît à sa place.
static func _sur_roue(py: PyloneRemontee, q: Vector3) -> bool:
	if not PerfManager.allege:
		return false
	for m in py.virage_tkd:
		var p: Dictionary = py.virage_tkd[m]
		var w: Vector3 = q - (p["op"] as Vector3)
		if absf(w.dot(p["n"])) < 0.11 and w.length() < float(p["r"]) + 0.06:
			return true
	return false


## Version allégée : galet détecteur fondu lui aussi (cylindre de 75 mm posé sur le câble, VirageTkd._galet).
static func _sur_galet(py: PyloneRemontee, q: Vector3) -> bool:
	if not PerfManager.allege:
		return false
	for m in py.virage_tkd:
		var p: Dictionary = py.virage_tkd[m]
		var so: Vector3 = p["s"] if m else -(p["e"] as Vector3)
		var o: Vector3 = (p["c"] as Vector3) + so * (float(p["t"]) + 0.42) + (p["haut"] as Vector3) * 0.083
		if q.distance_to(o) < 0.085:
			return true
	return false


static func _dist_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() > 1e-14:
		var q: Vector3 = p - n * ((p - a).dot(n) / n.length_squared())
		if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
			return p.distance_to(q)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)),
		minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)), p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a))))


var _contre: String = ""


## Plus petit jeu des billes [centre, rayon] aux triangles.
func _jeu(billes: Array, t: PackedVector3Array, borne: float) -> Array:
	var best: float = borne
	var ou: Vector3 = Vector3.INF
	for b in billes:
		var p: Vector3 = b[0]
		var r: float = b[1]
		if p.y < 0.0:
			continue               # (sous la neige : une perche montante n'est jamais vide si bas)
		var lim: float = best + r
		for k in range(0, t.size(), 3):
			var a: Vector3 = t[k]
			# (rejet par les bornes en x, y, z)
			if minf(minf(a.x, t[k + 1].x), t[k + 2].x) - p.x > lim or p.x - maxf(maxf(a.x, t[k + 1].x), t[k + 2].x) > lim \
					or minf(minf(a.y, t[k + 1].y), t[k + 2].y) - p.y > lim or p.y - maxf(maxf(a.y, t[k + 1].y), t[k + 2].y) > lim \
					or minf(minf(a.z, t[k + 1].z), t[k + 2].z) - p.z > lim or p.z - maxf(maxf(a.z, t[k + 1].z), t[k + 2].z) > lim:
				continue
			var d: float = _dist_tri(p, a, t[k + 1], t[k + 2]) - r
			if d < best:
				best = d
				ou = p
				_contre = "%s %s, triangle %s, bille %s" % ["plaque" if _plaques.has(a) else "pylône", _mats.get(a, "?"), (a + t[k + 1] + t[k + 2]) / 3.0, p]
				lim = best + r
	return [best, ou]


## Attache et perche d'un véhicule en billes (repère du pylône) ; la douille, qui roule sur le câble et sur la gorge, à part.
func _billes(v: VehiculeRemontee, inv: Transform3D, attache: bool) -> Array:
	var r: Array = []
	var T: Transform3D = inv * v.transform
	var seg := func(xf: Transform3D, a: Vector3, b: Vector3, ra: float, pas: float) -> void:
		var n: int = maxi(1, int(ceil(a.distance_to(b) / pas)))
		for k in range(n + 1):
			r.append([T * (xf * a.lerp(b, float(k) / n)), ra])
	if attache:
		var at: Transform3D = v._attache_tkd.transform
		seg.call(at, Vector3(0.050, -0.002, 0.005), Vector3(0.074, -0.014, 0.045), 0.018, 0.015)
		seg.call(at, Vector3(0.074, -0.014, 0.045), Vector3(0.086, -0.030, 0.126), 0.017, 0.02)
		seg.call(at, Vector3(0.055, -0.030, 0.105), Vector3(0.180, -0.030, 0.105), 0.011, 0.02)
		seg.call(v._levier_tkd.transform, Vector3(0.026, 0, 0), PercheDessin.TKD_LEVIER_BOUT, 0.020, 0.03)
		seg.call(v._levier_tkd.transform, PercheDessin.TKD_LEVIER_BOUT, PercheDessin.TKD_LEVIER_BOUT + Vector3.DOWN * PercheDessin.TKD_MAILLONS, 0.020, 0.03)
	else:
		var l: float = v.longueur_tkd
		seg.call(v._bras.transform, Vector3.ZERO, Vector3(0, -0.9, 0), 0.030, 0.07)
		seg.call(v._bras.transform, Vector3(0, -0.9, 0), Vector3(0, -l + 0.45, 0), 0.026, 0.12)
		seg.call(v._bras.transform, Vector3(0, -l + 0.45, 0), Vector3(0, -l, VehiculeRemontee.TKD_DEPORT), 0.022, 0.1)
		r.append([T * (v._bras.transform * Vector3(0, -l, VehiculeRemontee.TKD_DEPORT)), 0.10])
	return r


## Une perche menée tout le long du pylône : attache tournée par l'anneau-guide ; vide (d'aplomb, puis balancée de part et
## d'autre de ce que donne le virage) ; au brin montant, tirée par un skieur 2, 3,5 et 5 m derrière.
func _jeux(py: PyloneRemontee, m: bool) -> void:
	var ou: String = "%s %s %s" % [_lg.name, py.name, "montée" if m else "retour"]
	var p: Dictionary = py.virage_tkd[m]
	var c: Vector3 = p["c"]
	var inv: Transform3D = py.transform.affine_inverse()
	var t: Array = _triangles(py, AABB(c - Vector3(1.6, 5.2, 3.6), Vector3(3.2, 6.2, 7.2)))
	var v: VehiculeRemontee = _lg._vehicules[0][0]
	var garde: Transform3D = v.transform
	var bras: Transform3D = v._bras.transform
	var l0: float = v.longueur_tkd
	var ecart0: float = v.ecart_tkd
	# balancement au plus : saut de vitesse en travers v·sin θ à l'articulation, tige pendue par un bout
	var w: float = sqrt(3.0 * 9.81 / (2.0 * VehiculeRemontee.PERCHE_L))
	var phi: float = _lg.vitesse * sin(float(p["th"])) * 1.5 / VehiculeRemontee.PERCHE_L / w
	_pire("balancement calculé (°)", rad_to_deg(phi), ou, false)
	var sens: float = -1.0 if p["dehors"] else 1.0
	# abscisse de la boucle au milieu de la poulie
	var s0: float = 0.0
	var dm: float = INF
	var but: Vector3 = py.transform * c
	for k in range(_lg._boucle.size()):
		var dd: float = _lg._boucle[k].distance_to(but)
		if dd < dm:
			dm = dd
			s0 = _lg._cumul[k]
	var h_fixe: float = 0.0
	for q in t[1]:
		h_fixe = maxf(h_fixe, (q as Vector3).y)
	_verif("%s : pièces fixes du pylône présentes" % ou, h_fixe > c.y - 0.6 and (t[1] as PackedVector3Array).size() > 900, "%d triangles, haut %.2f m" % [(t[1] as PackedVector3Array).size() / 3, h_fixe])
	var pire: Dictionary = {"attache-poulie": [INF, ""], "attache-reste": [INF, ""], "vide-poulie": [INF, ""], "vide-reste": [INF, ""], "skieur-poulie": [INF, ""], "skieur-reste": [INF, ""]}
	for ia in range(-22, 23):
		var a: float = ia * 0.07 * (1.0 if absi(ia) < 12 else 1.8)
		var s: float = s0 + a
		var pt: Array = _lg.point(s)
		var dir: Vector3 = pt[1]
		dir.y = 0.0
		var b: Basis = Basis.looking_at(dir.normalized(), Vector3.UP)
		if not _lg.sens_droite:
			b = b * Basis.from_scale(Vector3(-1, 1, 1))
		v.transform = Transform3D(b, pt[0])
		v.inclinaison(atan2((pt[1] as Vector3).y, dir.length()))
		v._bras.basis = Basis.IDENTITY
		v.serrage_tkd = 0.0
		v._telescoper(VehiculeRemontee.TKD_REPOS)
		v.ecart_tkd = 99.0
		v.ecarter_tkd(_lg.ecart_guides_tkd(-(pt[0] as Vector3).z, m))
		var cas: Array = [[_billes(v, inv, true), "attache", ""]]
		# (balancée seulement après la poulie, en grandissant jusqu'au quart de période)
		for f in ([0.0] if a <= 0.0 else [0.0, 1.0]):
			var ph: float = f * sens * phi * sin(minf(a / _lg.vitesse * w, PI * 0.5))
			v._bras.basis = Basis(Vector3.BACK, ph)
			v.poser_attache_tkd()
			cas.append([_billes(v, inv, false), "vide", "%.0f°" % rad_to_deg(ph)])
		if m:
			for rec in [2.0, 3.5, 5.0]:
				var q: Vector3 = _lg.point(s - rec)[0]
				q.y = _lg._sol(q.x, q.z) + 0.75
				v.serrage_tkd = 1.0
				v._bras.basis = Basis.IDENTITY
				v.poser_attache_tkd()
				v.tendre_perche(v.transform.affine_inverse() * q)
				cas.append([_billes(v, inv, false), "skieur", "%.1f m" % rec])
		for e in cas:
			for g in range(2):
				var cle: String = "%s-%s" % [e[1], "poulie" if g == 0 else "reste"]
				var j: Array = _jeu(e[0], t[g], minf(float(pire[cle][0]), 1.0))
				if float(j[0]) < float(pire[cle][0]):
					pire[cle] = [j[0], "à %.2f m, %s, %s" % [a, e[2], "" if j[1] == Vector3.INF else str((j[1] as Vector3 - c).snappedf(0.01)) + " contre " + _contre]]
	v.transform = garde
	v._bras.transform = bras
	v.serrage_tkd = 0.0
	v._telescoper(l0)
	v.ecarter_tkd(ecart0)
	v.poser_attache_tkd()
	var l: String = ""
	var ok: bool = true
	for cle in pire:
		if is_inf(float(pire[cle][0])):
			continue
		var mini_: float = 0.005 if cle == "attache-poulie" else (0.02 if String(cle).begins_with("attache") else 0.05)
		if float(pire[cle][0]) < mini_:
			ok = false
			l += " %s %.0f mm (%s) ;" % [cle, float(pire[cle][0]) * 1000.0, pire[cle][1]]
		_pire("jeu " + cle + " (mm)", float(pire[cle][0]) * 1000.0, ou)
	_verif("%s : la perche passe" % ou, ok, l)


## Le pylône sous l'angle des photos (d'en haut, vers l'amont), de près aux poulies, et vu du skieur.
func _captures(py: PyloneRemontee, d: float) -> void:
	var cam: Camera3D = Camera3D.new()
	get_root().add_child(cam)
	cam.far = 6000.0
	for n in ["hud", "commandes_skieur"]:
		if _main.get(n) != null and _main.get(n) is CanvasItem or _main.get(n) is CanvasLayer:
			_main.get(n).visible = false
	if _lg.etat != "marche":
		_lg.demarrer()
	var T: Transform3D = _lg.global_transform * py.transform
	var yh: float = py.haut_fut
	DirAccess.make_dir_recursive_absolute(_dossier)
	for vue in [["photo", Vector3(-0.8, yh + 2.2, 8.0), Vector3(-0.1, yh * 0.55, 0), 52.0, 1], ["montee", Vector3(3.6, yh - 0.6, 3.0), Vector3(1.2, yh - 2.9, 0), 45.0, 2],
			["retour", Vector3(-3.8, yh + 0.6, 3.0), Vector3(-1.4, yh - 1.4, 0), 45.0, 0], ["skieur", Vector3(1.6, 1.9, 10.0), Vector3(0.0, yh * 0.62, 0), 60.0, 0]]:
		var sx: float = 1.0 if _lg.sens_droite else -1.0
		var o: Vector3 = vue[1]
		var b: Vector3 = vue[2]
		cam.global_position = T * Vector3(o.x * sx, o.y, o.z)
		cam.look_at(T * Vector3(b.x * sx, b.y, b.z), Vector3.UP)
		cam.fov = vue[3]
		cam.make_current()
		# (une perche au droit du pylône : montante pour « photo », descendante pour « retour » ; 25 s au plus)
		for k in range(1500):
			await process_frame
			cam.make_current()
			if k > 90 and _perche_pres(d, int(vue[4]) > 0):
				break
		get_root().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_dossier, _lg.name, py.name, vue[0]])
	print("  captures %s %s" % [_lg.name, py.name])
	cam.queue_free()


func _perche_pres(d: float, montee: bool) -> bool:
	for e in _lg._vehicules:
		var v: Node3D = e[0]
		if v.visible and absf(-v.position.z - d) < 0.5 and (_lg._cote(v.position) == signf(_lg._x_brin(true))) == montee:
			return true
	return false
