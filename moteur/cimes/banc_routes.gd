## Routes d'une station en une seule surface (RoutesDecor), sans écran : croix, fourche, épingle et bout de route d'essai, puis
## le réseau entier de la station ouverte (triangles, temps). Sol plat : seule la forme est contrôlée.
##   godot --headless --path moteur -s cimes/banc_routes.gd -- [--decor=decor.bin] [--carres=N]
extends SceneTree

const RD = preload("res://scripts/routes_decor.gd")
var _echecs: int = 0


func _verif(nom: String, ok: bool, detail: String = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "ÉCHEC", nom, "  (" + detail + ")" if detail != "" else ""])
	if not ok:
		_echecs += 1


func _route(pts: Array, larg: float, imp: int = 5) -> Array:
	var fin: PackedVector2Array = PackedVector2Array()
	for i in range(pts.size() - 1):
		var n: int = maxi(1, int(ceil((pts[i] as Vector2).distance_to(pts[i + 1]) / 3.0)))
		for j in range(n):
			fin.append((pts[i] as Vector2).lerp(pts[i + 1], float(j) / float(n)))
	fin.append(pts[pts.size() - 1])
	var ys: PackedFloat32Array = PackedFloat32Array()
	ys.resize(fin.size())
	ys.fill(0.12)
	var ok: Array = []
	ok.resize(fin.size())
	ok.fill(true)
	return [fin, ys, ok, larg, imp]


func _maille(lues: Array, entrees: Array = []) -> Array:
	var r = RD.new()
	r.preparer(lues, entrees, 600.0)
	var out: Array = []
	for k in r.carres:
		var b: Array = [null]
		r.calculer(k, {}, b)
		for s in b[0][1]:
			out.append([b[0][0], s[1]])
	return out


## Hauteurs des triangles au-dessus de chaque point (la plus haute), et hauteurs des surfaces confondues à cet endroit.
func _hauteurs(mailles: Array, q: Vector2) -> Array:
	var out: Array = []
	for m in mailles:
		var v: PackedVector3Array = m[1][Mesh.ARRAY_VERTEX]
		var i: PackedInt32Array = m[1][Mesh.ARRAY_INDEX]
		var c: Vector3 = m[0]
		for t in range(0, i.size(), 3):
			var a: Vector3 = v[i[t]] + c
			var b: Vector3 = v[i[t + 1]] + c
			var d: Vector3 = v[i[t + 2]] + c
			var x: Variant = Geometry3D.ray_intersects_triangle(Vector3(q.x, 50.0, q.y), Vector3.DOWN, a, b, d)
			if x != null:
				out.append(float((x as Vector3).y))
	return out


func _initialize() -> void:
	var croix: Array = _maille([_route([Vector2(100, 200), Vector2(200, 200)], 5.0), _route([Vector2(200, 200), Vector2(300, 200)], 5.0),
		_route([Vector2(200, 100), Vector2(200, 200)], 5.0), _route([Vector2(200, 200), Vector2(200, 300)], 5.0)])
	var trous: int = 0
	var haut: float = -9.0
	var ecart: float = 0.0
	for x in range(-9, 10):
		for w in [-1.8, 0.0, 1.8]:
			for q in [Vector2(200.03 + x, 200.02 + w), Vector2(200.02 + w, 200.03 + x)]:
				var h: Array = _hauteurs(croix, q)
				if h.is_empty():
					trous += 1
					continue
				haut = maxf(haut, h.max())
				ecart = maxf(ecart, float(h.max()) - float(h.min()))
	_verif("croix : chaussée sans trou ni bourrelet en travers", trous == 0 and haut < 0.30, "%d trous, au plus haut %.2f m" % [trous, haut])
	_verif("croix : surfaces confondues à 15 cm près", ecart < 0.15, "%.3f m" % ecart)
	var bord: Array = _hauteurs(croix, Vector2(160.0, 200.0 + 2.5 + 1.05))
	_verif("bourrelet le long de la route", not bord.is_empty() and float(bord.max()) > 0.25, str(bord))
	var coin: Array = _hauteurs(croix, Vector2(200.0 + 2.5 + 0.35, 200.0 + 2.5 + 0.35))
	_verif("coin du carrefour dégagé, arrondi", not coin.is_empty() and float(coin.max()) < 0.25, str(coin))
	var porte: Array = _maille([_route([Vector2(100, 200), Vector2(300, 200)], 5.0)], [[Vector2(200, 207), Vector2(0, -1)]])
	var devant: Array = _hauteurs(porte, Vector2(200.0, 203.55))
	var cote: Array = _hauteurs(porte, Vector2(206.0, 203.55))
	_verif("bourrelet ouvert devant une porte seulement", not devant.is_empty() and float(devant.max()) < 0.12 and float(cote.max()) > 0.25, "%s, à côté %s" % [devant, cote])
	# la matière reçoit les ombres portées comme le terrain (variante écrite par remplacement de lignes)
	var code: String = RD.code(ReliefBuilder.SHADER_TERRAIN)
	_verif("nuanceur : ancrages du terrain gardés", code.contains("render_mode unshaded, fog_disabled, cull_disabled;") and code.contains(ReliefBuilder._ALBEDO_TERRAIN)
		and code.contains("float imp = floor") and code.contains("uint h = (e.x") and not code.contains("texture(ortho, UV)"))
	var file: String = ""
	var max_carres: int = 1 << 30
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--decor="):
			file = mot.trim_prefix("--decor=")
		if mot.begins_with("--carres="):
			max_carres = int(mot.trim_prefix("--carres="))
	if file != "":
		_reseau(file, max_carres)
	print("BANC_ROUTES %s" % ("OK" if _echecs == 0 else "ECHEC"))
	quit(0 if _echecs == 0 else 1)


func _reseau(file: String, max_carres: int) -> void:
	var b: PackedByteArray = FileAccess.get_file_as_bytes(file)
	var nb: int = b.decode_u32(8)
	var corps: PackedByteArray = b.slice(20)
	var o: int = DecorPC.offsets_batiments(corps, nb)[nb]
	var lues: Array = []
	var avant: int = 0
	for i in range(b.decode_u32(12)):
		var n: int = corps.decode_u16(o)
		var larg: float = float(corps[o + 2]) * 0.2
		var imp: int = corps[o + 3]
		var p: PackedVector2Array = DecorPC._suite_octets(corps, o + 4, n)
		o += 12 + 4 * (n - 1)
		if imp < 6:
			lues.append(_route(Array(p), larg, imp))
			avant += ((lues[-1][0] as PackedVector2Array).size() - 1) * (20 if larg >= 6.0 else 16)
	var t0: int = Time.get_ticks_msec()
	var r = RD.new()
	r.preparer(lues, [], 600.0)
	var t1: int = Time.get_ticks_msec()
	var pire: int = 0
	var tri: int = 0
	var cles: Array = r.carres.keys()
	cles.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return (r.carres[x] as Array).size() > (r.carres[y] as Array).size())
	var nc: int = mini(max_carres, cles.size())
	var pris: Dictionary = {}
	for k in cles.slice(0, nc):
		pris[k] = true
	var avant_pris: int = 0
	for l in lues:
		var p: PackedVector2Array = l[0]
		for i in range(p.size() - 1):
			if pris.has(Vector2i(((p[i] + p[i + 1]) * 0.5 / 600.0).floor())):
				avant_pris += 20 if float(l[3]) >= 6.0 else 16
	var t2: int = Time.get_ticks_msec()
	for k in cles.slice(0, nc):
		var bo: Array = [null]
		var tc: int = Time.get_ticks_msec()
		r.calculer(k, {}, bo)
		pire = maxi(pire, Time.get_ticks_msec() - tc)
		for s in bo[0][1]:
			tri += (s[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var tcalc: int = Time.get_ticks_msec() - t2
	print("[Routes] %d tronçons, %d routes bout à bout, %d carrés : préparés en %d ms ; %d carrés calculés en %d ms (pire %d ms), %d triangles (%d avant) ; tout le réseau dessiné comme avant : %d triangles" % [
		lues.size(), r.chaines.size(), cles.size(), t1 - t0, nc, tcalc, pire, tri, avant_pris, avant])
	_verif("réseau de la station calculé", tri > 0)
