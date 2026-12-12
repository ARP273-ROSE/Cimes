extends Node3D
## Couronne grossière d'un anneau lointain à deux mailles (table RELIEF_COURONNE, relief_couronne.f32 et
## relief_couronne.jpg, déduits par la porte : porte.gd, _deux_mailles) : au-delà de l'anneau fin, jusqu'au bord du
## relevé lointain, à la maille du relevé. Même nuanceur que l'anneau (ReliefBuilder.SHADER_LOINTAIN : photo, neige
## d'hiver, brume) ; le fondu de bord passe de l'anneau fin au bord de la couronne. Rien sans la table : une station
## sans anneau à deux mailles n'en a pas.
## Raccord : les bords de l'anneau fin et du trou de la couronne sont confondus (porte.gd, _raccorder_couronne) ; une
## jupe de JUPE m pend sous le bord du trou contre les fentes d'arrondi (hauteurs de l'anneau fin en image 16 bits).
## Maillage préparé dans un fil (WorkerThreadPool) puis posé sous le relief, sur le fil principal.

const JUPE: float = 40.0
var _relief: Node = null
var _tache: int = -1
var _tableaux: Array = []
var _cadre: Vector4 = Vector4.ZERO
var _t0: int = 0
## Durée de la demande à la pose de la couronne (ms, maillage préparé dans un fil) : lue par les bancs.
var preparation_ms: int = -1


## Vrai si la station porte une couronne lisible : la préparation est lancée, la couronne sera posée sous `relief`.
func preparer(relief: Node) -> bool:
	var t: Dictionary = DonneesStation.table("RELIEF_COURONNE")
	if t.is_empty() or relief == null:
		return false
	var n: int = int(t["n"])
	var pas: float = float(t["pas"])
	var a: int = int(t["trou"][0])
	var b: int = int(t["trou"][1])
	var h: PackedFloat32Array = DonneesStation.octets("relief_couronne.f32", "").to_float32_array()
	if n < 4 or n > 16384 or not (pas > 0.0) or h.size() != n * n or a < 1 or b <= a or b >= n - 1:
		push_warning("Cimes : couronne du relief lointain illisible, laissée")
		return false
	_relief = relief
	_cadre = Vector4(float(t["x_ouest"]), float(t["z_nord"]), float(t["x_ouest"]) + (n - 1) * pas,
		float(t["z_nord"]) + (n - 1) * pas)
	_t0 = Time.get_ticks_msec()
	var uv: Rect2 = Rect2(float(t["uv"][0]), float(t["uv"][1]), float(t["uv"][2]) - float(t["uv"][0]),
		float(t["uv"][3]) - float(t["uv"][1]))
	var travail: Callable = _preparer_tableaux.bind(h, n, pas, float(t["x_ouest"]), float(t["z_nord"]), a, b, uv)
	if OS.has_feature("threads"):
		_tache = WorkerThreadPool.add_task(travail, false, "couronne")
	else:
		travail.call()
	name = "CouronneLointaine"
	return true


func _process(_d: float) -> void:
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	if _tableaux.is_empty():
		return
	_poser()
	set_process(false)


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Sommets (n × n, plus la jupe), normales, coordonnées de la photo et triangles hors du trou.
func _preparer_tableaux(h: PackedFloat32Array, n: int, pas: float, xo: float, zn: float, a: int, b: int, uv: Rect2) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var normales: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var nb: int = n * n
	var nj: int = 4 * (b - a)                  # sommets de la jupe : le tour du trou
	verts.resize(nb + nj)
	normales.resize(nb + nj)
	uvs.resize(nb + nj)
	var inv: float = 1.0 / (n - 1)
	for q in range(nb):
		if not is_finite(h[q]):
			h[q] = 0.0
	for j in range(n):
		var j0: int = maxi(j - 1, 0)
		var j1: int = mini(j + 1, n - 1)
		var z: float = zn + j * pas
		for i in range(n):
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, n - 1)
			var q: int = j * n + i
			verts[q] = Vector3(xo + i * pas, h[q], z)
			normales[q] = Vector3(-(h[j * n + i1] - h[j * n + i0]) / (pas * (i1 - i0)), 1.0,
				-(h[j1 * n + i] - h[j0 * n + i]) / (pas * (j1 - j0))).normalized()
			uvs[q] = uv.position + uv.size * Vector2(i * inv, j * inv)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(((n - 1) * (n - 1) - (b - a) * (b - a)) * 6 + nj * 6)
	var m: int = 0
	for j in range(n - 1):
		var dans_j: bool = j >= a and j < b
		for i in range(n - 1):
			if dans_j and i >= a and i < b:
				continue
			var c: int = j * n + i
			idx[m] = c; idx[m + 1] = c + 1; idx[m + 2] = c + n
			idx[m + 3] = c + 1; idx[m + 4] = c + n + 1; idx[m + 5] = c + n
			m += 6
	# jupe : tour du trou (nord, est, sud, ouest), chaque sommet du bord recopié JUPE m plus bas
	var tour: PackedInt32Array = PackedInt32Array()
	for i in range(a, b):
		tour.append(a * n + i)
	for j in range(a, b):
		tour.append(j * n + b)
	for i in range(b, a, -1):
		tour.append(b * n + i)
	for j in range(b, a, -1):
		tour.append(j * n + a)
	for t in range(nj):
		verts[nb + t] = verts[tour[t]] - Vector3(0.0, JUPE, 0.0)
		normales[nb + t] = normales[tour[t]]
		uvs[nb + t] = uvs[tour[t]]
	for t in range(nj):
		var u: int = (t + 1) % nj
		idx[m] = tour[t]; idx[m + 1] = tour[u]; idx[m + 2] = nb + t
		idx[m + 3] = tour[u]; idx[m + 4] = nb + u; idx[m + 5] = nb + t
		m += 6
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normales
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	_tableaux = arr


func _poser() -> void:
	var mat: ShaderMaterial = _relief.call("_shader", ReliefBuilder.SHADER_LOINTAIN)
	var img: Image = DonneesStation.image("relief_couronne.jpg", "")
	if img == null:
		img = Image.create(4, 4, false, Image.FORMAT_RGB8)
	var larg: int = int(_relief.get("_ortho_l"))
	if larg > 0 and img.get_width() > larg:
		img.resize(larg, int(img.get_height() * float(larg) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	mat.set_shader_parameter("ortho", ImageTexture.create_from_image(img))
	# (aucun trou découpé au nuanceur : le maillage n'a pas de triangle dans l'anneau fin, la jupe reste entière)
	mat.set_shader_parameter("bloc", Vector4(1e9, 1e9, -1e9, -1e9))
	mat.set_shader_parameter("anneau", _cadre)
	_relief.call("_hiver_mat", mat, false)
	# l'anneau fin ne s'efface plus à son bord : c'est la couronne qui s'efface au sien
	var mat_l: Variant = _relief.get("_mat_loin")
	if mat_l is ShaderMaterial:
		(mat_l as ShaderMaterial).set_shader_parameter("anneau", _cadre)
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tableaux)
	am.surface_set_material(0, mat)
	_tableaux = []
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Couronne"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | Cabin.LAYER_RELIEF
	_relief.add_child(mi)
	preparation_ms = Time.get_ticks_msec() - _t0
	print("COURONNE ", JSON.stringify({"sommets": am.surface_get_array_len(0),
		"triangles": am.surface_get_array_index_len(0) / 3, "pret_ms": preparation_ms}))
