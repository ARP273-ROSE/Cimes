## Aucune pièce détachée sur les véhicules (retour du 29/12/2026 : rails de porte et porte-skis dans le vide). Chaque modèle
## est découpé en cellules de 2 cm ; deux cellules voisines (coins compris : 2 à 4 cm d'écart au plus) se touchent ; tout ce
## qui ne tient pas au plus gros morceau est « détaché ». Portes fermées, à mi-course, ouvertes.
##   godot --headless --path moteur -s cimes/banc_pieces_attachees.gd [-- --seul=NOM] [--sans-modeles] [--capture=DOSSIER : avec écran, portes fermées et ouvertes]
## Sortie : « PIECES modèle portes … », place et taille de chaque morceau ; « BANC_PIECES OK|ECHEC » ; code 1 si un morceau flotte.
extends SceneTree

const PAS: float = 0.02
const MIN_CELLULES: int = 12              # (moins : éclats de quelques millimètres)
var _f: int = 0
var _liste: Array = []
var _n: int = 0
var _mauvais: int = 0
var _v: VehiculeRemontee = null
var _nom: String = ""
var _att: int = 0
var _cap: String = ""
var _cam: Camera3D = null


func _initialize() -> void:
	Modeles3D.sans_modeles = "--sans-modeles" in OS.get_cmdline_user_args()
	var seul: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seul="):
			seul = a.trim_prefix("--seul=")
		elif a.begins_with("--capture="):
			_cap = a.trim_prefix("--capture=")
	for m in [["omega4_10", {"famille": "cabine_omega4", "places_cabine": 10}],
			["omega4_sans_porte_skis", {"famille": "cabine_omega4", "places_cabine": 10, "sans_porte_skis": true}],
			["omega4_8", {"famille": "cabine_omega4", "places_cabine": 8}], ["omega4_6", {"famille": "cabine_omega4", "places_cabine": 6}],
			["omega5", {"famille": "cabine_omega4", "places_cabine": 10, "modele_cabine": "telecabine_omega5"}],
			["diamond", {"famille": "cabine_diamond", "places_cabine": 10}], ["symphony", {"famille": "cabine_symphony", "places_cabine": 10}],
			["sigma_diamond_8", {"famille": "cabine_sigma_diamond", "places_cabine": 8}],
			["sigma_diamond_10", {"famille": "cabine_sigma_diamond", "places_cabine": 10}],
			["sigma_symphony", {"famille": "cabine_sigma_symphony", "places_cabine": 10}],
			["ancienne_6", {"famille": "cabine_ancienne", "places_cabine": 6}], ["ancienne_4", {"famille": "cabine_ancienne", "places_cabine": 4}],
			["oeuf", {"famille": "cabine_ancienne", "places_cabine": 4, "modele_cabine": "telecabine_oeuf"}],
			["pulse", {"famille": "cabine_omega4", "places_cabine": 4, "sans_tige": true}],
			["3s", {"famille": "cabine_3s"}]]:
		if seul == "" or String(m[0]) == seul:
			_liste.append(m)


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		RemonteeKit.preparer_matieres()
	if _f < 5:
		return false
	if _liste.is_empty():
		print("BANC_PIECES %s : %d essais, %d avec une pièce détachée" % ["OK" if _mauvais == 0 and _n > 0 else "ECHEC", _n, _mauvais])
		quit(0 if _mauvais == 0 and _n > 0 else 1)
		return true
	if _v == null:
		_nom = String(_liste[0][0])
		_v = VehiculeRemontee.new()
		_v.cabine = true
		for k in _liste[0][1]:
			if k in _v:
				_v.set(k, _liste[0][1][k])
		_v.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne("", _v.famille, _v.places_cabine)
		get_root().add_child(_v)
		_att = 60                             # (la cabine se construit sur plusieurs images)
		return false
	_att -= 1
	if _att == 30 and _v.sans_tige:
		LigneRemontee.chariot_pulse(_v)
	if _att > 0:
		return false
	if _att == 0:
		for t in [0.0, 0.5, 1.0]:
			_v.portes(t)
			_controler(_nom, t, _v)
	if _cap != "":
		# (portes fermées puis ouvertes : posées, trois images d'attente, prises)
		if _att == 0:
			_filmer()
			_v.portes(0.0)
		elif _att == -4 or _att == -8:
			get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [_cap, _nom, "fermees" if _att == -4 else "ouvertes"])
			_v.portes(1.0)
		if _att > -8:
			return false
	_v.free()
	_v = null
	_liste.pop_front()
	return false


func _filmer() -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 40.0
		get_root().add_child(_cam)
		var so: DirectionalLight3D = DirectionalLight3D.new()
		so.rotation = Vector3(-0.8, 1.0, 0)
		get_root().add_child(so)
		var en: WorldEnvironment = WorldEnvironment.new()
		en.environment = Environment.new()
		en.environment.background_mode = Environment.BG_COLOR
		en.environment.background_color = Color(0.62, 0.74, 0.88)
		en.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
		get_root().add_child(en)
	var e: float = 1.6 if _v.famille == "cabine_3s" else 1.0
	_cam.look_at_from_position(Vector3(6.0, -1.6, -3.6) * e, Vector3(0, -2.3 * e, 0))
	_cam.make_current()


func _controler(nom: String, t: float, v: VehiculeRemontee) -> void:
	var cel: Dictionary = {}
	var inv: Transform3D = v.global_transform.affine_inverse()
	for n in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh != null and mi.is_visible_in_tree():
			_remplir(cel, mi.mesh, inv * mi.global_transform)
	for n in v.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMeshInstance3D = n
		if mm.multimesh != null and mm.multimesh.mesh != null and mm.is_visible_in_tree():
			for i in range(mm.multimesh.instance_count):
				_remplir(cel, mm.multimesh.mesh, inv * mm.global_transform * mm.multimesh.get_instance_transform(i))
	var morceaux: Array = []
	while not cel.is_empty():
		var c0: Vector3i = cel.keys()[0]
		cel.erase(c0)
		var pile: Array = [c0]
		var nb: int = 0
		var bb: AABB = AABB(Vector3(c0) * PAS, Vector3.ZERO)
		while not pile.is_empty():
			var c: Vector3i = pile.pop_back()
			nb += 1
			bb = bb.expand(Vector3(c) * PAS)
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						var q: Vector3i = c + Vector3i(x, y, z)
						if cel.has(q):
							cel.erase(q)
							pile.append(q)
		if nb >= MIN_CELLULES:
			morceaux.append([nb, bb])
	morceaux.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# (inscriptions des caisses achetées : feuilles sans épaisseur de moins de 0,25 m, à 2 ou 4 cm devant la vitre ; dites, pas comptées)
	var feuilles: int = 0
	for k in range(morceaux.size() - 1, 0, -1):
		var t3: Vector3 = (morceaux[k][1] as AABB).size
		if minf(t3.x, minf(t3.y, t3.z)) < 0.001 and maxf(t3.x, maxf(t3.y, t3.z)) < 0.25:
			morceaux.remove_at(k)
			feuilles += 1
	_n += 1
	if morceaux.size() > 1:
		_mauvais += 1
	print("PIECES %-24s portes %.1f : %s" % [nom, t, "tout se tient" if morceaux.size() == 1 else "%d pièce(s) détachée(s)" % (morceaux.size() - 1)]
		+ (" (%d inscription(s) devant la vitre)" % feuilles if feuilles > 0 else ""))
	for k in range(1, mini(morceaux.size(), 9)):
		var b: AABB = morceaux[k][1]
		print("    centre (%.2f ; %.2f ; %.2f), taille %.2f × %.2f × %.2f m" % [b.get_center().x, b.get_center().y, b.get_center().z, b.size.x, b.size.y, b.size.z])


## Cellules touchées par les triangles du maillage.
static func _remplir(cel: Dictionary, mesh: Mesh, xf: Transform3D) -> void:
	for s in range(mesh.get_surface_count()):
		var ar: Array = mesh.surface_get_arrays(s)
		var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
		for k in range(0, I.size() - 2, 3):
			var a: Vector3 = xf * V[I[k]] / PAS
			var ab: Vector3 = xf * V[I[k + 1]] / PAS - a
			var ac: Vector3 = xf * V[I[k + 2]] / PAS - a
			var n: int = maxi(1, int(ceil(maxf(ab.length(), ac.length()) * 1.1)))
			var m2: int = maxi(1, int(ceil((ac - ab).length() * 1.1)))
			for i in range(n + 1):
				var u: float = float(i) / n
				var nj: int = maxi(1, int(ceil(m2 * u)))
				for j in range(nj + 1):
					cel[Vector3i((a + (ab.lerp(ac, float(j) / nj)) * u).round())] = true
