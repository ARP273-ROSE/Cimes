## Banc des sols de gare : deux surfaces VISIBLES presque coplanaires (dalle et relief nivelé, quai et plancher, deux
## dalles superposées, plancher et terrassement) se disputent la profondeur, le sol « clignote » (surtout vu de loin).
## Pour chaque gare (aval, amont) des lignes retenues, une grille de verticales (pas --pas, 0,4 m) sur l'emprise de la
## gare et ses abords : de −20 m côté ligne à 30 m derrière la gare, 18 m de part et d'autre des voies. Sur chaque
## verticale, les surfaces dessinées tournées vers le haut : triangles des MeshInstance3D visibles à --dist m (60), les
## deux faces si la matière n'a pas de face cachée, et le relief affiché (ReliefBuilder.hauteur_sol, là où il n'est
## pas percé : bâtiments des pièces fines, volumes, fosses). Deux surfaces à moins de --seuil m (0,03) l'une de l'autre
## sans rien qui les couvre dans les 30 cm au-dessus : case fautive. Bilan par paire de surfaces (nœud et matière) :
## aire, écart moyen, centre dans le repère de la gare (t : vers l'arrière de la gare depuis le nez ; x : de côté).
## Vue du joueur : --vus ne compte que l'aire visible. Sur un échantillon de cases de chaque paire, un rayon part vers des
## yeux à pied (1,7 m, à 3, 8 et 25 m) et en hauteur (siège, cabine : 35° et 60° à 20 m), 12 directions ; la case est vue
## si l'un d'eux passe (vitres comprises). L'intérieur fermé d'un capot ne compte donc pas.
## Avec --vus, deux surfaces qui se COUPENT franchement (plus de 7,5 % de pente l'une sur l'autre) ne comptent pas : la
## bande à moins de 3 cm n'a qu'une case de large, c'est une arête, pas une plaque ; une case compte si trois de ses
## quatre voisines sont fautives pour la même paire. « même matière » : deux surfaces du même aspect.
## Lignes retenues : --lignes=a,b ; sinon la première ligne de chaque classe de gare (famille, style, modèle), ou les
## --par-classe=N premières. --liste : les classes et leurs lignes, sans mesure. --aire=M2 : aire minimale dite (1 m²).
## --carte : sous chaque paire, son plan par cases de 2 m (hauteur au-dessus du nez en dm / part de la case en dixièmes).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sols_gares.gd -- --mode=normal --depart=domaine --station=X.cimes [--lignes=a,b]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _lignes: PackedStringArray = PackedStringArray()
var _par_classe: int = 1
var _pas: float = 0.4
var _seuil: float = 0.03
var _dist: float = 60.0
var _aire: float = 1.0
var _liste: bool = false
var _carte: bool = false
var _vus: bool = false
var _a_faire: Array = []        # [ligne, aval?]
var _lg: LigneRemontee = null
var _aval: bool = true
var _phase: int = 0
var _debut: int = 0
var _f_pose: int = 0
var _fautes: int = 0
var _gares: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--par-classe="):
			_par_classe = int(a.trim_prefix("--par-classe="))
		elif a.begins_with("--pas="):
			_pas = float(a.trim_prefix("--pas="))
		elif a.begins_with("--seuil="):
			_seuil = float(a.trim_prefix("--seuil="))
		elif a.begins_with("--dist="):
			_dist = float(a.trim_prefix("--dist="))
		elif a.begins_with("--aire="):
			_aire = float(a.trim_prefix("--aire="))
		elif a == "--liste":
			_liste = true
		elif a == "--carte":
			_carte = true
		elif a == "--vus":
			_vus = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_debut = Time.get_ticks_msec()
	process_frame.connect(_tick)


func _fin(code: int) -> void:
	print("BANC_SOLS_GARES %d gare(s), %d paire(s) de sols coplanaires" % [_gares, _fautes])
	_phase = 99
	FinBanc.quitter(self, _main, code)


## Classe de gare d'une ligne : famille, style du carénage, modèle particulier.
func _classe(lg: LigneRemontee) -> String:
	var c: String = "%s|%s" % [lg.famille, lg.style_gare()]
	if lg is Telepherique:
		c = "%s|%s" % [lg.famille, (lg as Object).get_script().resource_path.get_file().get_basename()]
		if lg.has_method("deux_etages") and lg.call("deux_etages"):
			c += "|deux_etages"
		elif lg.has_method("_modele_gares") and String(lg.call("_modele_gares")) != "":
			c += "|" + String(lg.call("_modele_gares"))
		return c
	if LigneRemontee.GareTcdModerne.quai_releve(lg):
		c += "|moderne"
	if lg.gare_oeuf() != null:
		c += "|oeuf"
	if lg.pulsee():
		c += "|pulsee"
	if String(lg.reglage("gare_batie", "")) != "":
		c += "|batie"
	return c


func _choisir() -> void:
	var rm: RemonteesDomaine = _main.remontees
	var vus: Dictionary = {}
	for e in rm.lignes:
		var lg: LigneRemontee = e[0]
		var c: String = _classe(lg)
		vus[c] = int(vus.get(c, 0)) + 1
		var pris: bool = (String(lg.name) in _lignes) if not _lignes.is_empty() else int(vus[c]) <= _par_classe
		if _liste:
			print("CLASSE %-52s %s" % [c, lg.name])
		elif pris:
			_a_faire.append([lg, true])
			_a_faire.append([lg, false])
	print("%d ligne(s), %d classe(s) de gare, %d gare(s) à mesurer" % [rm.lignes.size(), vus.size(), _a_faire.size()])


## Nez de la gare (monde, au niveau du quai), sens vers l'arrière de la gare, travers.
func _repere(lg: LigneRemontee, aval: bool) -> Array:
	var xf: Transform3D = lg.global_transform
	var d: float = 0.0 if aval else lg.longueur_h()
	var w: Vector3 = xf * Vector3(0.0, 0.0, -d)
	var y: float = xf.origin.y + lg.terrain(d)
	var s: Vector2 = Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized() * (-1.0 if aval else 1.0)
	return [Vector3(w.x, y, w.z), s, Vector2(-s.y, s.x)]


func _suivante() -> void:
	if _a_faire.is_empty():
		_fin(0)
		return
	var e: Array = _a_faire.pop_front()
	_lg = e[0]
	_aval = e[1]
	_debut = Time.get_ticks_msec()
	if _aval:
		_main.aller_a_remontee(_lg)
	_phase = 1


func _tick() -> void:
	_f += 1
	if _phase == 99:
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _debut > 240000:
			print("[ECHEC] station chargée — rien après quatre minutes")
			_fin(1)
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _t0 == 0:
		_t0 = _f
	if _f < _t0 + 60 or _main.remontees == null or not _main.remontees.pret:
		if Time.get_ticks_msec() - _debut > 240000:
			print("[ECHEC] remontées posées — rien après quatre minutes")
			_fin(1)
		return
	match _phase:
		0:
			_choisir()
			if _liste:
				_fin(0)
				return
			_suivante()
		1:
			if not _lg.pret:
				if Time.get_ticks_msec() - _debut > 300000:
					print("[ECHEC] %s : pas construite après 300 s" % _lg.name)
					_suivante()
				return
			# (skieur posé à côté de la gare : relief fin, pièces de détail et collisions comme pour un joueur)
			var r: Array = _repere(_lg, _aval)
			if not _aval:
				var p: Vector3 = (r[0] as Vector3) + Vector3(r[2].x, 0.0, r[2].y) * (_lg.voie * 0.5 + 9.0) + Vector3(r[1].x, 0.0, r[1].y) * 4.0
				_main.aller_a_point(p, 0.0, "banc")
			_f_pose = _f
			_debut = Time.get_ticks_msec()
			_phase = 2
		2:
			if _f < _f_pose + 240 or Time.get_ticks_msec() - _debut < 6000:
				return
			_mesurer()
			_suivante()


func _nom(n: Node, mat: Material) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var x: Node = n
	while x != null and x != _lg and x != _main and parts.size() < 3:
		parts.insert(0, String(x.name))
		x = x.get_parent()
	var m: String = ""
	if mat != null:
		m = mat.resource_name
		if m == "" and mat is BaseMaterial3D:
			m = "#" + (mat as BaseMaterial3D).albedo_color.to_html(false)
		elif m == "" and mat is ShaderMaterial:
			m = "shader"
	return "%s%s [%s]" % ["" if x == _lg else "(hors ligne) ", "/".join(parts), m]


func _recueillir(n: Node, boite: AABB, hors: Node, sortie: Array) -> void:
	# (« Horizon » : son nuanceur ne dessine rien sur l'emprise de la station)
	if n == hors or n.name == &"Horizon" or (n is Node3D and not (n as Node3D).visible):
		return
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var ok: bool = mi.mesh != null and mi.visibility_range_begin <= _dist \
			and (mi.visibility_range_end <= 0.0 or mi.visibility_range_end >= _dist)
		if ok and (mi.global_transform * mi.get_aabb()).intersects(boite):
			sortie.append(mi)
	for c in n.get_children():
		_recueillir(c, boite, hors, sortie)


func _meme(a: String, b: String) -> String:
	var ma: String = a.get_slice("[", 1)
	return "  (même matière)" if ma != "" and ma == b.get_slice("[", 1) else ""


## Part des cases vues par le joueur (échantillon de 40 cases au plus).
func _part_vue(pts: Array, masque: TriangleMesh, relief: ReliefBuilder) -> float:
	if masque == null:
		return 1.0
	var pas: int = maxi(1, pts.size() / 40)
	var vues: int = 0
	var n: int = 0
	for i in range(0, pts.size(), pas):
		n += 1
		var p: Vector3 = (pts[i] as Vector3) + Vector3(0.0, 0.035, 0.0)
		var ok: bool = false
		for az in range(12):
			var d: Vector3 = Vector3(cos(az * TAU / 12.0), 0.0, sin(az * TAU / 12.0))
			for q in [3.0, 8.0, 25.0, -35.0, -60.0]:
				var oeil: Vector3
				if q > 0.0:
					oeil = p + d * float(q)
					oeil.y = maxf(relief.hauteur_sol(oeil.x, oeil.z), minf(p.y, relief.hauteur_sol(oeil.x, oeil.z) + 1.2)) + 1.7
				else:
					oeil = p + (d * cos(deg_to_rad(q)) + Vector3.UP * sin(deg_to_rad(-q))) * 20.0
				if oeil.y < p.y + 0.02:
					continue
				if masque.intersect_segment(p, oeil).is_empty():
					ok = true
					break
			if ok:
				break
		if ok:
			vues += 1
	return float(vues) / maxf(n, 1.0)


func _mesurer() -> void:
	var relief: ReliefBuilder = _main.relief
	var r: Array = _repere(_lg, _aval)
	var o: Vector3 = r[0]
	var s: Vector2 = r[1]
	var lat: Vector2 = r[2]
	var lgg: float = maxf(float(_lg.l_gare), 12.0)
	var t0: float = -20.0
	var t1: float = lgg + 30.0
	var demi: float = _lg.voie * 0.5 + 18.0
	var nt: int = int((t1 - t0) / _pas)
	var nx: int = int(2.0 * demi / _pas)
	var cases: Array = []
	cases.resize(nt * nx)
	var y_bas: float = o.y - 12.0
	var y_haut: float = o.y + 25.0
	var c0: Vector3 = Vector3(o.x, 0.0, o.z)
	var coins: Array = []
	for a in [t0, t1]:
		for b in [-demi, demi]:
			coins.append(c0 + Vector3(s.x, 0.0, s.y) * a + Vector3(lat.x, 0.0, lat.y) * b)
	var boite: AABB = AABB(coins[0] + Vector3(0.0, y_bas, 0.0), Vector3.ZERO)
	for c in coins:
		boite = boite.expand(c + Vector3(0.0, y_bas, 0.0)).expand(c + Vector3(0.0, y_haut, 0.0))
	var mis: Array = []
	_recueillir(get_root(), boite, relief, mis)
	var noms: Array = ["relief affiché"]
	var n_tri: int = 0
	# (centres des cases décalés d'une fraction irrationnelle : jamais sur l'arête commune de deux triangles d'un carré)
	var jt: float = 0.3819
	var jx: float = 0.6180
	var opaques: PackedVector3Array = PackedVector3Array()
	for mi in mis:
		var xf: Transform3D = (mi as MeshInstance3D).global_transform
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for sf in range(mesh.get_surface_count()):
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(sf) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var mat: Material = (mi as MeshInstance3D).get_active_material(sf)
			var deux: bool = false
			if mat is BaseMaterial3D:
				deux = (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
				if (mat as BaseMaterial3D).albedo_color.a < 0.05:
					continue
			elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
				deux = (mat as ShaderMaterial).shader.code.find("cull_disabled") >= 0
			var arr: Array = mesh.surface_get_arrays(sf)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n: int = (idx.size() if not idx.is_empty() else vs.size()) / 3
			var id: int = -1
			var opaque: bool = _vus and not (mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
			for k in range(n):
				var a: Vector3 = xf * vs[idx[3 * k] if not idx.is_empty() else 3 * k]
				var b: Vector3 = xf * vs[idx[3 * k + 1] if not idx.is_empty() else 3 * k + 1]
				var c: Vector3 = xf * vs[idx[3 * k + 2] if not idx.is_empty() else 3 * k + 2]
				if maxf(a.y, maxf(b.y, c.y)) < y_bas or minf(a.y, minf(b.y, c.y)) > y_haut:
					continue
				if opaque and boite.grow(2.0).intersects(AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001)):
					opaques.append(a)
					opaques.append(b)
					opaques.append(c)
				var nrm: Vector3 = (c - a).cross(b - a)
				var ln: float = nrm.length()
				if ln < 1e-9:
					continue
				var ny: float = nrm.y / ln
				if not (ny > 0.5 or (deux and ny < -0.5)):
					continue
				# repère de la grille
				var pa: Vector2 = Vector2((Vector2(a.x - o.x, a.z - o.z).dot(s) - t0) / _pas - jt, (Vector2(a.x - o.x, a.z - o.z).dot(lat) + demi) / _pas - jx)
				var pb: Vector2 = Vector2((Vector2(b.x - o.x, b.z - o.z).dot(s) - t0) / _pas - jt, (Vector2(b.x - o.x, b.z - o.z).dot(lat) + demi) / _pas - jx)
				var pc: Vector2 = Vector2((Vector2(c.x - o.x, c.z - o.z).dot(s) - t0) / _pas - jt, (Vector2(c.x - o.x, c.z - o.z).dot(lat) + demi) / _pas - jx)
				var i0: int = maxi(0, int(ceil(minf(pa.x, minf(pb.x, pc.x)))))
				var i1: int = mini(nt - 1, int(floor(maxf(pa.x, maxf(pb.x, pc.x)))))
				var j0: int = maxi(0, int(ceil(minf(pa.y, minf(pb.y, pc.y)))))
				var j1: int = mini(nx - 1, int(floor(maxf(pa.y, maxf(pb.y, pc.y)))))
				if i0 > i1 or j0 > j1:
					continue
				var den: float = (pb.y - pc.y) * (pa.x - pc.x) + (pc.x - pb.x) * (pa.y - pc.y)
				if absf(den) < 1e-12:
					continue
				if id < 0:
					id = noms.size()
					noms.append(_nom(mi, mat))
				n_tri += 1
				for i in range(i0, i1 + 1):
					for j in range(j0, j1 + 1):
						var w1: float = ((pb.y - pc.y) * (i - pc.x) + (pc.x - pb.x) * (j - pc.y)) / den
						var w2: float = ((pc.y - pa.y) * (i - pc.x) + (pa.x - pc.x) * (j - pc.y)) / den
						var w3: float = 1.0 - w1 - w2
						if w1 < 0.0 or w2 < 0.0 or w3 < 0.0:
							continue
						var q: int = i * nx + j
						if cases[q] == null:
							cases[q] = []
						(cases[q] as Array).append(Vector2(w1 * a.y + w2 * b.y + w3 * c.y, id))
	# relief affiché
	var volumes: Array = []
	var vol_d: Variant = relief.get("_volumes")
	if vol_d is Dictionary:
		for cle in vol_d:
			for bx in vol_d[cle]:
				volumes.append((bx as Transform3D).affine_inverse())
	var fosses: Array = []
	var fo_d: Variant = relief.get("_fosses")
	if fo_d is Dictionary:
		for cle in fo_d:
			if String(cle) != "relief_fin":
				fosses.append(fo_d[cle])
	var n_relief: int = 0
	var bilan: Dictionary = {}        # "idA|idB" → [cases, somme des écarts, somme t, somme x, somme y]
	for i in range(nt):
		for j in range(nx):
			var t: float = t0 + (i + jt) * _pas
			var x: float = -demi + (j + jx) * _pas
			var w: Vector2 = Vector2(o.x, o.z) + s * t + lat * x
			var l: Array = cases[i * nx + j] if cases[i * nx + j] != null else []
			var h: float = relief.hauteur_sol(w.x, w.y)
			var tp: Array = relief.terrain_piece(w.x, w.y)
			var vu: bool = h > y_bas and h < y_haut and not bool(tp[1])
			if vu and is_nan(float(tp[0])):
				for fo in fosses:
					if (fo as Rect2).has_point(w):
						vu = false
						break
			if vu:
				for inv in volumes:
					var pl: Vector3 = (inv as Transform3D) * Vector3(w.x, h, w.y)
					if absf(pl.x) < 1.0 and absf(pl.y) < 1.0 and absf(pl.z) < 1.0:
						vu = false
						break
			if vu:
				l.append(Vector2(h, 0))
				n_relief += 1
			if l.size() < 2:
				continue
			l.sort_custom(func(p: Vector2, q2: Vector2) -> bool: return p.x < q2.x)
			for k in range(l.size() - 1):
				var e0: Vector2 = l[k]
				var e1: Vector2 = l[k + 1]
				if e1.x - e0.x >= _seuil or (int(e0.y) == int(e1.y) and e1.x - e0.x < 0.0005):
					continue
				# couverte par une autre surface dans les 30 cm au-dessus : on ne la voit pas
				var couverte: bool = false
				for k2 in range(k + 2, l.size()):
					if (l[k2] as Vector2).x - e1.x >= _seuil and (l[k2] as Vector2).x - e1.x < 0.30:
						couverte = true
						break
				if couverte:
					continue
				var ia: int = mini(int(e0.y), int(e1.y))
				var ib: int = maxi(int(e0.y), int(e1.y))
				var cle2: String = "%d|%d" % [ia, ib]
				if not bilan.has(cle2):
					bilan[cle2] = [0, 0.0, 0.0, 0.0, 0.0, ia, ib, {}, []]
				var bl: Array = bilan[cle2]
				if _carte:
					# (plan de la paire : cases de 2 m, [nombre de verticales, somme des hauteurs])
					var cc: Vector2i = Vector2i(int(floor(t * 0.5)), int(floor(x * 0.5)))
					var d7: Dictionary = bl[7]
					if not d7.has(cc):
						d7[cc] = [0, 0.0]
					d7[cc][0] += 1
					d7[cc][1] += e1.x
				if _vus:
					(bl[8] as Array).append([i, j, Vector3(w.x, e1.x, w.y)])
				bl[0] += 1
				bl[1] += e1.x - e0.x
				bl[2] += t
				bl[3] += x
				bl[4] += e1.x
	_gares += 1
	var fin_ici: bool = relief.fin != null and relief.fin.fine_ici(o.x, o.z)
	print("GARE %s %s (%s) : nez %.0f, %.0f, %.0f ; %d maillages, %d triangles vers le haut, relief affiché sur %.0f %% des cases%s" % [
		_lg.name, "aval" if _aval else "amont", _classe(_lg), o.x, o.y, o.z, mis.size(), n_tri,
		100.0 * n_relief / maxf(nt * nx, 1.0), " (grille fine)" if fin_ici else ""])
	var masque: TriangleMesh = null
	if _vus and not opaques.is_empty():
		masque = TriangleMesh.new()
		masque.create_from_faces(opaques)
	var lignes: Array = bilan.values()
	lignes.sort_custom(func(p: Array, q3: Array) -> bool: return int(p[0]) > int(q3[0]))
	for bl in lignes:
		var aire: float = int(bl[0]) * _pas * _pas
		if aire < _aire:
			continue
		var part: float = 1.0
		if _vus:
			var plein: Dictionary = {}
			for e8 in bl[8]:
				plein[Vector2i(e8[0], e8[1])] = true
			var garde: Array = []
			for e8 in bl[8]:
				var nv: int = 0
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					nv += int(plein.has(Vector2i(e8[0], e8[1]) + dv))
				if nv >= 3:
					garde.append(e8[2])
			aire = garde.size() * _pas * _pas
			if aire < _aire:
				continue
			part = _part_vue(garde, masque, relief)
			if aire * part < _aire:
				continue
			aire *= part
		_fautes += 1
		var nb: float = float(bl[0])
		print("  COPLANAIRE %6.1f m2  écart %4.1f mm  t %+6.1f x %+6.1f y %+6.2f  | %s  <>  %s" % [aire, 1000.0 * float(bl[1]) / nb,
			float(bl[2]) / nb, float(bl[3]) / nb, float(bl[4]) / nb - o.y, noms[int(bl[5])], str(noms[int(bl[6])]) + _meme(str(noms[int(bl[5])]), str(noms[int(bl[6])]))])
		if _carte:
			# une ligne par tranche de 2 m vers l'arrière ; par case de 2 m en travers : hauteur moyenne au-dessus du nez
			# (dm) et part de la case (dixièmes), « . » si la paire n'y est pas
			var d7: Dictionary = bl[7]
			var ts: Array = d7.keys().map(func(c: Vector2i) -> int: return c.x)
			var xs: Array = d7.keys().map(func(c: Vector2i) -> int: return c.y)
			for ti in range(int(ts.min()), int(ts.max()) + 1):
				var txt: String = ""
				for xi in range(int(xs.min()), int(xs.max()) + 1):
					var cs: Variant = d7.get(Vector2i(ti, xi))
					txt += "      ." if cs == null else " %+4d/%d" % [int(round(10.0 * (float(cs[1]) / float(cs[0]) - o.y))), mini(9, int(round(10.0 * float(cs[0]) * _pas * _pas / 4.0)))]
				print("    t %+4d m, x de %+d m :%s" % [ti * 2, int(xs.min()) * 2, txt])
