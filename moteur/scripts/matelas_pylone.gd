extends RefCounted
## Matelas de protection au pied d'un pylône (photos prises sur place, 21/12/2026) : housse de section carrée à coins
## ronds, légèrement boudinée, fendue du côté aval et lacée en zigzag par-dessus la fente. Cotes ESTIMÉES sur photos.

const TOURS: int = 5                      # boudins


## Matelas de demi-largeur r et de hauteur h, pied en o (repère du parent), fente vers +Z.
static func poser(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	_housse(parent, o, r, h, m)


## Téléskis (photos) : un coussin de chaque côté du fût et un derrière, vers l'amont d'où descendent les skieurs ; la face
## aval du fût reste visible, un lacet la croise d'un coussin à l'autre.
static func ouvert(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	var e: float = 0.12
	for s in [-1.0, 1.0]:
		RemonteeKit.coussin(parent, Vector3(e, h, r * 1.7), Transform3D(Basis.IDENTITY, o + Vector3(s * (r - e * 0.5), h * 0.5, 0)), m, 0.05)
	RemonteeKit.coussin(parent, Vector3(r * 2.0 - e, h, e), Transform3D(Basis.IDENTITY, o + Vector3(0, h * 0.5, -r + e * 0.5)), m, 0.05)
	var n: int = maxi(4, roundi(h / 0.28))
	for k in range(n):
		var s: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.barre(parent, o + Vector3(-s * r * 0.92, h * (k + 0.25) / n, r * 0.87), o + Vector3(s * r * 0.92, h * (k + 0.95) / n, r * 0.87), 0.008, "noir_mat", 4)


static func _housse(parent: Node3D, o: Vector3, r: float, h: float, m: String) -> void:
	var ang: int = 16
	var niv: int = TOURS * 2 + 1
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var I: PackedInt32Array = PackedInt32Array()
	for j in range(niv):
		var y: float = h * j / (niv - 1.0)
		var k_r: float = r * (1.0 if j % 2 == 1 else 0.945)
		for k in range(ang + 1):
			var a: float = TAU * k / ang
			var c: Vector2 = Vector2(cos(a), sin(a))
			# superellipse : carré à coins ronds
			var q: float = pow(pow(absf(c.x), 5.0) + pow(absf(c.y), 5.0), -0.2)
			V.append(Vector3(c.x * q * k_r, y, c.y * q * k_r))
			N.append(Vector3(signf(c.x) * pow(absf(c.x), 2.2), 0.35 if j % 2 == 0 and j > 0 else 0.0, signf(c.y) * pow(absf(c.y), 2.2)).normalized())
	for j in range(niv - 1):
		for k in range(ang):
			var i: int = j * (ang + 1) + k
			I.append_array([i, i + 1, i + ang + 1, i + 1, i + ang + 2, i + ang + 1])
	var i0: int = V.size()
	for k in range(ang + 1):
		V.append(V[(niv - 1) * (ang + 1) + k])
		N.append(Vector3.UP)
	V.append(Vector3(0, h + 0.03, 0))
	N.append(Vector3.UP)
	for k in range(ang):
		I.append_array([i0 + k, i0 + k + 1, i0 + ang + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, RemonteeKit.mat(m))
	MeshMerge.retenir(am, 0, arr)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Matelas"
	mi.mesh = am
	mi.position = o
	parent.add_child(mi)
	# fente sombre et lacet blanc en zigzag
	RemonteeKit.boite_en(parent, Vector3(r * 0.16, h * 0.96, 0.02), o + Vector3(0, h * 0.5, r * 0.985), "noir_mat")
	var n: int = maxi(4, roundi(h / 0.28))
	for k in range(n):
		var s: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.barre(parent, o + Vector3(-s * r * 0.42, h * (k + 0.25) / n, r * 1.015), o + Vector3(s * r * 0.42, h * (k + 1.0) / n, r * 1.015), 0.009, "blanc_plaque", 4)
