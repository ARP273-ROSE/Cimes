## Toits et murs DESSINÉS autour de la caméra, en formes que seuls les rayons d'AbriNeige voient (COUCHE_ABRI) : presque tous les
## toits des gares n'ont pas de collision, et la tempête entrait dans les halles (retours d'utilisateur des 30/12/2026 et
## 01/01/2027). Gares des remontées et édifices de la station à moins de PORTEE m ; faces d'au moins AIRE m², lues en tâche de
## fond, une racine à la fois ; gardées GARDE racines au plus. Jamais heurtées : aucun corps ne regarde cette couche.
class_name AbriVolumes
extends RefCounted

const COUCHE_ABRI: int = 1 << 8
const PORTEE: float = 45.0
const AIRE: float = 0.25
const GARDE: int = 6
const FACES_MAX: int = 60000

static var _faits: Dictionary = {}         # clé de la racine → corps (null : rien à garder)
static var _ordre: Array = []
static var _tache: int = -1
static var _pour: Node3D = null
static var _cle: String = ""
static var _faces: PackedVector3Array = PackedVector3Array()
static var _t: int = 0


## Une racine de plus si la caméra s'en approche ; racines : [[nœud, clé]] (une remontée en a deux, une par gare). Vrai quand une forme vient d'être posée (le relevé est à refaire).
static func suivre(racines: Array, cam: Vector3) -> bool:
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return false
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		return _poser()
	var ms: int = Time.get_ticks_msec()
	if ms < _t:
		return false
	_t = ms + 500
	for e in racines:
		var r: Variant = e[0]
		if not is_instance_valid(r):
			continue
		if _faits.has(e[1]):
			if typeof(_faits[e[1]]) == TYPE_NIL or is_instance_valid(_faits[e[1]]):
				continue
			_faits.erase(e[1])                     # (ligne démontée puis reconstruite)
			_ordre.erase(e[1])
		var l: Array = []
		_maillages(r, cam, l)
		if l.is_empty():
			continue
		_pour = r
		_cle = e[1]
		_faces = PackedVector3Array()
		_tache = WorkerThreadPool.add_task(_lire.bind(l, (r as Node3D).global_transform.affine_inverse()), false, "toits et murs")
		return false
	return false


## Maillages opaques d'une racine dont la boîte est à portée : [[maillage, repère]]. Ni véhicules, ni pièces qui bougent.
static func _maillages(n: Node, cam: Vector3, l: Array) -> void:
	if n is VehiculeRemontee or n is GPUParticles3D or n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var mi: MeshInstance3D = n
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		if b.size.x < 400.0 and b.size.z < 400.0 and b.grow(PORTEE).has_point(cam):
			l.append([mi.mesh, mi.global_transform])
	for c in n.get_children():
		_maillages(c, cam, l)


static func _lire(l: Array, inverse: Transform3D) -> void:
	var f: PackedVector3Array = PackedVector3Array()
	for e in l:
		var m: ArrayMesh = e[0]
		var t: Transform3D = inverse * (e[1] as Transform3D)
		for s in range(m.get_surface_count()):
			if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a: Array = m.surface_get_arrays(s)
			if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
				continue
			var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var nb: int = idx.size() if not idx.is_empty() else v.size()
			for k in range(0, nb - 2, 3):
				var p: Vector3 = v[idx[k] if not idx.is_empty() else k]
				var q: Vector3 = v[idx[k + 1] if not idx.is_empty() else k + 1]
				var r: Vector3 = v[idx[k + 2] if not idx.is_empty() else k + 2]
				if (q - p).cross(r - p).length_squared() >= 4.0 * AIRE * AIRE:
					f.append(p)
					f.append(q)
					f.append(r)
			if f.size() >= FACES_MAX * 3:
				break
	_faces = f


static func _poser() -> bool:
	var r: Node3D = _pour
	_pour = null
	if not is_instance_valid(r):
		return false
	var corps: StaticBody3D = null
	if not _faces.is_empty():
		corps = StaticBody3D.new()
		corps.name = "Abri"
		corps.collision_layer = COUCHE_ABRI
		corps.collision_mask = 0
		var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		cc.backface_collision = true
		cc.set_faces(_faces)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = cc
		corps.add_child(cs)
		r.add_child(corps)
	_faces = PackedVector3Array()
	_faits[_cle] = corps
	_ordre.append(_cle)
	while _ordre.size() > GARDE:
		var v: String = _ordre.pop_front()
		var vieux: Variant = _faits.get(v)
		_faits.erase(v)
		if is_instance_valid(vieux):
			(vieux as Node).queue_free()
	return corps != null


static func oublier() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	_pour = null
	_faits.clear()
	_ordre.clear()
	_faces = PackedVector3Array()
