extends RefCounted
## Logos des remontées (stations, exploitants, constructeurs), REDESSINÉS par nous (outils/logos/) : rangés dans une image
## par station et une image commune (res://logos/), posés à plat sur une face.
##
##   const Logos: GDScript = preload("res://scripts/logos_remontees.gd")
##   Logos.poser(parent, "valthorens", centre, normale, largeur)              un logo, deux triangles
##   Logos.poser_groupe(parent, [[logo, centre, normale, largeur], …])        plusieurs faces en un seul appel de dessin
##   Logos.liste("cabine", cle_de_ligne, secteur)                             ce que porte la vraie ligne : [[logo, où, largeur], …]
##
## Un logo de PORTE se pose sur le nœud du VANTAIL (jamais sur la caisse), sinon il reste en l'air porte ouverte.
## Aucune épaisseur, aucun clignotement : posé sur la tôle même (écart nul admis), il est tiré vers l'œil de 2 pour mille par
## la carte graphique, sans changer de place à l'écran. Véhicule ou gare en miroir : l'écriture se remet à l'endroit seule
## (signe de la matrice). Éclairé comme la tôle qui le porte, de jour et de nuit ; retiré au-delà de `portee`.

const PORTEE: float = 90.0
const ORDINAIRE: int = 0
const LUMINEUX: int = 1        # enseigne éclairée du dedans

const CODE: String = "shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled;
uniform sampler2D feuille : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lueur = 0.0;
void vertex() {
	if (determinant(mat3(MODEL_MATRIX)) < 0.0) { UV = UV2; }
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(feuille, UV);
	ALBEDO = t.rgb;
	EMISSION = t.rgb * lueur;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
"

static var _verrou: Mutex = Mutex.new()
static var _table: Dictionary = {}
static var _nuanceur: Shader = null
static var _matieres: Dictionary = {}
static var _maillages: Dictionary = {}


static func _lire() -> Dictionary:
	_verrou.lock()
	if _table.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://logos/logos.json")) \
			if FileAccess.file_exists("res://logos/logos.json") else null
		if j == null and ResourceLoader.exists("res://logos/logos.json"):
			var r: Resource = load("res://logos/logos.json")
			j = (r as JSON).data if r is JSON else null
		_table = j if j is Dictionary else {"images": {}, "logos": {}, "stations": {}}
	var t: Dictionary = _table
	_verrou.unlock()
	return t


static func existe(logo: String) -> bool:
	return (_lire()["logos"] as Dictionary).has(logo)


## Largeur et hauteur (m) d'un logo posé sur `largeur` mètres.
static func taille(logo: String, largeur: float) -> Vector2:
	var r: Array = _lire()["logos"].get(logo, [])
	return Vector2(largeur, largeur * float(r[4]) / float(r[3])) if r.size() == 5 else Vector2.ZERO


## Plus grande largeur qui tient dans une face de l × h mètres, sans dépasser `voulue`.
static func largeur_dans(logo: String, voulue: float, l: float, h: float) -> float:
	var t: Vector2 = taille(logo, 1.0)
	return minf(voulue, minf(l, h / t.y)) if t.y > 0.0 else 0.0


## Station du paquet en cours ; le domaine d'origine n'a pas d'identifiant.
static func station() -> String:
	var s: String = String(ReliefFin.station_pack)
	return "tignes-val-disere" if s.is_empty() else s


## Logos relevés sur les photos pour une ligne ; `genre` : "cabine", "siege" ou "gare". À défaut de la ligne, ceux du secteur.
static func liste(genre: String, ligne: String, secteur: String = "", de_station: String = "") -> Array:
	var st: Dictionary = _lire()["stations"].get(de_station if not de_station.is_empty() else station(), {})
	var a: Dictionary = (st.get("lignes", {}) as Dictionary).get(ligne, {})
	if a.has(genre):
		return a[genre]
	return ((st.get("secteurs", {}) as Dictionary).get(secteur, {}) as Dictionary).get(genre, [])


static func _matiere(feuille: String, mode: int) -> ShaderMaterial:
	var k: String = "%s|%d" % [feuille, mode]
	_verrou.lock()
	var m: ShaderMaterial = _matieres.get(k)
	_verrou.unlock()
	if m != null:
		return m
	var image: Texture2D = load("res://logos/%s.png" % feuille)
	m = FilPrincipal.demander(func() -> ShaderMaterial:
		if _nuanceur == null:
			_nuanceur = Shader.new()
			_nuanceur.code = CODE
		var n: ShaderMaterial = ShaderMaterial.new()
		n.shader = _nuanceur
		n.resource_name = "logos_" + feuille
		n.set_shader_parameter("feuille", image)
		n.set_shader_parameter("lueur", 0.9 if mode == LUMINEUX else 0.0)
		return n)
	_verrou.lock()
	if _matieres.has(k):
		m = _matieres[k]
	else:
		_matieres[k] = m
	_verrou.unlock()
	return m


## Une face : [logo, centre, normale, largeur, haut (facultatif)]. Rend false si le logo n'existe pas.
static func _face(st: Array, f: Array) -> bool:
	var r: Array = _lire()["logos"].get(String(f[0]), [])
	if r.size() != 5:
		return false
	var dim: Array = _lire()["images"][r[0]]
	var t: Vector2 = taille(String(f[0]), float(f[3]))
	var z: Vector3 = (f[2] as Vector3).normalized()
	var haut: Vector3 = f[4] if f.size() > 4 else (Vector3.UP if absf(z.y) < 0.95 else Vector3.FORWARD)
	var x: Vector3 = haut.cross(z).normalized() * t.x * 0.5
	var y: Vector3 = z.cross(x).normalized() * t.y * 0.5
	var u0: float = float(r[1]) / float(dim[0])
	var u1: float = float(r[1] + r[3]) / float(dim[0])
	var v0: float = float(r[2]) / float(dim[1])
	var v1: float = float(r[2] + r[4]) / float(dim[1])
	var n: int = (st[0] as PackedVector3Array).size()
	for c in [[-1.0, 1.0, u0, v0], [1.0, 1.0, u1, v0], [1.0, -1.0, u1, v1], [-1.0, -1.0, u0, v1]]:
		st[0].append((f[1] as Vector3) + x * float(c[0]) + y * float(c[1]))
		st[1].append(z)
		st[2].append(Vector2(c[2], c[3]))
		st[3].append(Vector2(u0 + u1 - float(c[2]), c[3]))
	for i in [0, 1, 2, 0, 2, 3]:
		st[4].append(n + i)
	return true


static func poser(parent: Node3D, logo: String, centre: Vector3, normale: Vector3, largeur: float,
		haut: Vector3 = Vector3.ZERO, portee: float = PORTEE, mode: int = ORDINAIRE) -> MeshInstance3D:
	var f: Array = [logo, centre, normale, largeur]
	if haut != Vector3.ZERO:
		f.append(haut)
	return poser_groupe(parent, [f], portee, mode)


## Plusieurs logos en un seul maillage (une surface par image : une ou deux). Maillage partagé par tous les véhicules qui
## portent la même liste. null si aucun logo n'est connu.
static func poser_groupe(parent: Node3D, faces: Array, portee: float = PORTEE, mode: int = ORDINAIRE) -> MeshInstance3D:
	var cle: String = "%s|%d" % [str(faces), mode]
	_verrou.lock()
	var am: ArrayMesh = _maillages.get(cle)
	_verrou.unlock()
	if am == null:
		var par_image: Dictionary = {}
		for f in faces:
			var r: Array = _lire()["logos"].get(String(f[0]), [])
			if r.is_empty():
				continue
			if not par_image.has(r[0]):
				par_image[r[0]] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
			_face(par_image[r[0]], f)
		if par_image.is_empty():
			return null
		am = ArrayMesh.new()
		for k in par_image:
			var st: Array = par_image[k]
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = st[0]
			a[Mesh.ARRAY_NORMAL] = st[1]
			a[Mesh.ARRAY_TEX_UV] = st[2]
			a[Mesh.ARRAY_TEX_UV2] = st[3]
			a[Mesh.ARRAY_INDEX] = st[4]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			am.surface_set_material(am.get_surface_count() - 1, _matiere(k, mode))
		_verrou.lock()
		if _maillages.has(cle):
			am = _maillages[cle]
		else:
			_maillages[cle] = am
		_verrou.unlock()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Logos"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = portee
	mi.set_meta(MeshMerge.SANS_FUSION, true)
	mi.set_meta("sans_collision", true)
	mi.set_meta("logos", true)
	mi.set_meta("portee_max", portee)
	parent.add_child(mi)
	return mi
