## Câble tel que la carte graphique le DESSINE, refait par le calcul : anneaux relus dans les maillages du tube, déplacés
## comme dans la partie « vertex » de cable_shader.gdshader avec les réglages réellement posés sur le matériau, puis droits
## d'un anneau au suivant. Rien ne vient des fonctions qui posent les véhicules (point, _fleche) : les deux peuvent se
## contredire, et c'est ce que l'on cherche (banc_pince_cable.gd).
extends RefCounted

const CASE: float = 4.0
var lg: LigneRemontee = null
var segs: Array = []                     # [centre a, centre b, UV2 a, UV2 b, matériau]
var cases: Dictionary = {}
## Plus grand arrachement vu (m) : sommets d'un même anneau déplacés différemment (nappe tendue entre le haut et le bas).
var dechirure: float = 0.0
## Le nuanceur chargé sait-il qu'un signe nul veut dire « un seul brin » (voie unique) ? Lu dans son texte.
var _un_brin: bool = (load("res://scripts/cable_shader.gdshader") as Shader).code.contains("brin_montee")
var _u: Dictionary = {}                  # matériau → réglages relus à l'image en cours


## `mats` : matériaux de câble à relire (tracteur, porteurs).
func _init(l: LigneRemontee, mats: Array) -> void:
	lg = l
	var inv: Transform3D = l.global_transform.affine_inverse()
	for n in l.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for k in range(mi.mesh.get_surface_count()):
			var mt: Material = mi.get_active_material(k)
			if not mt in mats:
				continue
			var ar: Array = mi.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			if ar[Mesh.ARRAY_INDEX] != null and not (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				var v2: PackedVector3Array = PackedVector3Array()
				for ix in ar[Mesh.ARRAY_INDEX]:
					v2.append(v[ix])
				v = v2
			var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV2] if ar[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
			var xf: Transform3D = inv * mi.global_transform
			for w in range(0, v.size() - 47, 48):
				var a: Vector3 = Vector3.ZERO
				var b: Vector3 = Vector3.ZERO
				var ta: PackedVector3Array = PackedVector3Array()
				var tb: PackedVector3Array = PackedVector3Array()
				for q in range(8):
					a += v[w + q * 6]
					b += v[w + q * 6 + 1]
					ta.append(xf * v[w + q * 6])
					tb.append(xf * v[w + q * 6 + 1])
				var s: Array = [xf * (a / 8.0), xf * (b / 8.0), uv[w] if uv.size() == v.size() else Vector2.ZERO,
					uv[w + 1] if uv.size() == v.size() else Vector2.ZERO, mt, ta, tb]
				var i: int = segs.size()
				segs.append(s)
				var m: int = maxi(1, int(ceil((s[0] as Vector3).distance_to(s[1]) / CASE)))
				var vues: Dictionary = {}
				for j in range(m + 1):
					var p: Vector3 = (s[0] as Vector3).lerp(s[1], float(j) / m)
					var c: Vector2i = Vector2i(int(floor(p.x / CASE)), int(floor(p.z / CASE)))
					if not vues.has(c):
						vues[c] = true
						if not cases.has(c):
							cases[c] = PackedInt32Array()
						cases[c].append(i)


## À appeler une fois par image, avant les ecart().
func relire() -> void:
	_u.clear()


func _reglages(m: ShaderMaterial) -> Dictionary:
	if _u.has(m):
		return _u[m]
	var u: Dictionary = {}
	for k in {"n_appuis": 0, "signe_montee": 1.0, "n_charges_m": 0, "n_charges_d": 0, "onde_amp": 0.0, "onde_t": 0.0,
			"onde_c": 88.0, "n_levees_m": 0, "n_levees_d": 0, "w_m": 0.0, "w_d": 0.0, "zone_mode": false,
			"zone_loc": Vector2(1, 0), "w_ref_m": 0.0, "w_ref_d": 0.0, "demi_cadre": 0.0, "k_tracteur": 0.0,
			"n_pinces_m": 0, "n_pinces_d": 0, "n_axe": 0, "axe_suivi": 0.0, "slack": 0.0}.keys():
		var v: Variant = m.get_shader_parameter(k)
		u[k] = v if v != null else {"signe_montee": 1.0, "onde_c": 88.0, "zone_loc": Vector2(1, 0), "zone_mode": false}.get(k, 0)
	for k2 in ["charges_m", "charges_d"]:
		var o: Array = []
		var n: int = int(u["n_" + k2])
		var t: Variant = m.get_shader_parameter(k2)
		for j in range(n):
			var c: Vector4 = t[j / 2]
			o.append(Vector2(c.x, c.y) if j % 2 == 0 else Vector2(c.z, c.w))
		u[k2] = o
	for k3 in ["levees_m", "levees_d"]:
		var o3: Array = []
		var t3: Variant = m.get_shader_parameter(k3)
		for j in range(int(u["n_" + k3])):
			o3.append(t3[j])
		u[k3] = o3
	var ap: Array = []
	var ta: Variant = m.get_shader_parameter("appuis")
	for j in range(int(u["n_appuis"])):
		ap.append(float((ta[j / 4] as Vector4)[j % 4]))
	u["appuis"] = ap
	for k4 in ["pinces_m", "pinces_d"]:
		var o4: Array = []
		var t4: Variant = m.get_shader_parameter(k4)
		for j in range(int(u["n_" + k4])):
			o4.append(float((t4[j / 4] as Vector4)[j % 4]))
		u[k4] = o4
	u["axe_d"] = m.get_shader_parameter("axe_d")
	u["axe_x"] = m.get_shader_parameter("axe_x")
	_u[m] = u
	return u


static func _x_axe(u: Dictionary, d: float) -> float:
	for k in range(1, int(u["n_axe"])):
		if d <= u["axe_d"][k]:
			return lerpf(u["axe_x"][k - 1], u["axe_x"][k], clampf((d - u["axe_d"][k - 1]) / maxf(u["axe_d"][k] - u["axe_d"][k - 1], 0.01), 0.0, 1.0))
	return 0.0


static func _portee(u: Dictionary, d: float) -> Vector2:
	var ap: Array = u["appuis"]
	if ap.size() < 2 or d <= ap[0] or d >= ap[-1]:
		return Vector2(1, 0)
	for i in range(ap.size() - 1):
		if d >= ap[i] and d <= ap[i + 1]:
			return Vector2(ap[i], ap[i + 1])
	return Vector2(1, 0)


static func _fleche(u: Dictionary, d: float, montee: bool, zc: float) -> float:
	var x: Vector2 = _portee(u, d)
	if x.x > x.y:
		return 0.0
	var l: float = maxf(x.y - x.x, 0.01)
	var zm: bool = u["zone_mode"]
	var zl: Vector2 = u["zone_loc"]
	var loc: bool = zm and x.x >= zl.x - 1e-3 and x.y <= zl.y + 1e-3
	var b: String = "m" if montee else "d"
	var f: float = -float(u[("w_ref_" if loc else "w_") + b]) * (d - x.x) * (x.y - d) * 0.5
	if not zm or loc:
		for q in u["charges_" + b]:
			var a: float = q.x
			if a <= x.x or a >= x.y:
				continue
			f += q.y * ((d - x.x) * (x.y - a) if d < a else (a - x.x) * (x.y - d)) / l
			if zc > 0.0:
				f -= q.y * 0.5 * maxf(minf(zc, minf(a - x.x, x.y - a)) - absf(d - a), 0.0)
	if float(u["onde_amp"]) > 0.0:
		var w: float = PI * float(u["onde_c"]) / l
		f += float(u["onde_amp"]) * minf(l / LigneRemontee.PORTEE_ONDE, 1.0) ** 2 * (1.0 if montee else 0.5) * sin(w * float(u["onde_t"]) + (0.0 if montee else 1.5708)) * sin(PI * (d - x.x) / l)
	return f


static func _accrocher(u: Dictionary, d: float, montee: bool, h: float, zc: float) -> float:
	var x: Vector2 = _portee(u, d)
	if h <= 0.0 or x.x > x.y or d < x.x + 0.01 or d > x.y - 0.01:
		return d
	var zl: Vector2 = u["zone_loc"]
	if u["zone_mode"] and not (x.x >= zl.x - 1e-3 and x.y <= zl.y + 1e-3):
		return d
	var res: float = d
	var mieux: float = maxf(h, 2.0 * h - zc) if zc > 0.0 else h       # (comme le nuanceur : un anneau sous chaque pince)
	for q in u["charges_m" if montee else "charges_d"]:
		var a: float = q.x
		if a <= x.x or a >= x.y:
			continue
		if zc > 0.0:
			a += -zc if d < a else zc
			if a <= x.x or a >= x.y:
				continue
		if absf(a - d) < mieux:
			mieux = absf(a - d)
			res = a
	return res


static func _chute(u: Dictionary, d: float, montee: bool) -> float:
	var x: Vector2 = _portee(u, d)
	if float(u["k_tracteur"]) <= 0.0 or x.x > x.y:
		return 0.0
	for p in u["pinces_m" if montee else "pinces_d"]:
		if p <= d:
			x.x = maxf(x.x, p)
		else:
			x.y = minf(x.y, p)
	return float(u["k_tracteur"]) * (d - x.x) * (x.y - d) * 0.5


static func _levee(u: Dictionary, d: float, montee: bool) -> float:
	var h: float = 0.0
	for q in u["levees_m" if montee else "levees_d"]:
		var x: float = d - q.x
		var t: float = absf(x) / maxf(q.z if x < 0.0 else q.w, 0.05)
		if t < 1.0:
			h = maxf(h, q.y * (1.0 - t / 0.875 if t < 0.75 else 2.0 / 0.875 * (1.0 - t) * (1.0 - t)))
	return h


## Centre d'un anneau après le nuanceur (repère de la ligne).
static func deplace(u: Dictionary, c: Vector3, uv2: Vector2, montee: bool) -> Vector3:
	var p: Vector3 = c
	if int(u["n_appuis"]) >= 2:
		var zc: float = float(u["demi_cadre"]) / sqrt(1.0 + uv2.x * uv2.x)
		var dd: float = _accrocher(u, -p.z, montee, uv2.y, zc) + p.z
		p.y += uv2.x * dd
		p.z -= dd
		if float(u["axe_suivi"]) > 0.0:
			p.x += _x_axe(u, -p.z) - _x_axe(u, -c.z)
		p.y -= _fleche(u, -p.z, montee, zc) + _chute(u, -p.z, montee)
	if not u["levees_m"].is_empty() or not u["levees_d"].is_empty():
		p.y += _levee(u, -p.z, montee)
	return p


## Le nuanceur juge le brin SOMMET PAR SOMMET : un tube à cheval sur l'axe peut se déchirer.
func anneau(u: Dictionary, c: Vector3, uv2: Vector2, sommets: PackedVector3Array) -> Vector3:
	if int(u["n_appuis"]) < 2:
		return c
	var x0: float = _x_axe(u, -c.z)
	var sm: float = float(u["signe_montee"])
	var n: int = 0
	for p in sommets:
		if signf(p.x - x0) == sm or sm == 0.0 and _un_brin:
			n += 1
	if n == 0 or n == sommets.size():
		return deplace(u, c, uv2, n > 0)
	var a: Vector3 = deplace(u, c, uv2, true)
	var b: Vector3 = deplace(u, c, uv2, false)
	dechirure = maxf(dechirure, a.distance_to(b))
	return (a * n + b * (sommets.size() - n)) / sommets.size()


## Du point `m` (monde) au câble dessiné le plus proche : vecteur câble − point (repère de la ligne), INF si rien à 6 m.
func ecart(m: Vector3) -> Vector3:
	var p: Vector3 = lg.global_transform.affine_inverse() * m
	var res: Vector3 = Vector3.INF
	var vus: Dictionary = {}
	var c0: Vector2i = Vector2i(int(floor(p.x / CASE)), int(floor(p.z / CASE)))
	for ix in range(-1, 2):
		for iz in range(-1, 2):
			for i in cases.get(c0 + Vector2i(ix, iz), PackedInt32Array()):
				if vus.has(i):
					continue
				vus[i] = true
				var s: Array = segs[i]
				var u: Dictionary = _reglages(s[4])
				var a: Vector3 = anneau(u, s[0], s[2], s[5])
				var b: Vector3 = anneau(u, s[1], s[3], s[6])
				var e: Vector3 = Geometry3D.get_closest_point_to_segment(p, a, b) - p
				if res == Vector3.INF or e.length_squared() < res.length_squared():
					res = e
	return res
