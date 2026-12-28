extends Node3D
## Horizon d'une station (annexe relief_horizon.f32 + relief_horizon.json du paquet, outils/relief_lointain.py
## --horizon) : les montagnes au-delà de l'anneau lointain, jusqu'à 190 km, en silhouettes sans détail — maille de
## 1,5 km, neige au-dessus de la limite des neiges, roche sur les pentes raides, ombrées par le soleil du décor.
## Demande d'un utilisateur (09/12/2026) : « du Mont Blanc on voit loin, vers Lyon, le Léman, les Écrins ».
## La rotondité de la Terre (réfraction comprise) est appliquée autour de la caméra : à 150 km, les sommets
## s'abaissent de 1,5 km. Seul l'air très lointain se voile (au-delà de 40 km) ; plus près, contraste entier.
## Dessiné seulement hors de l'anneau lointain, sous son fondu de bord.

const TAILLE_MAX: int = 4 * 1024 * 1024
const R_TERRE_REFRACTEE: float = 7.32e6        # 6 371 km / (1 − 0,13) : réfraction standard
const FONDU_ANNEAU: float = 4000.0              # = fondu_bord de l'anneau lointain (relief_builder)

const SHADER: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform vec4 anneau;               // emprise de l'anneau lointain, rétrécie de son fondu : rien dessous
uniform float r_terre = 7.32e6;
uniform vec2 limite_neige = vec2(1750.0, 2300.0);
uniform vec3 voile = vec3(0.62, 0.72, 0.86);
global uniform vec3 pn_soleil;
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
varying vec3 pw;
varying float alt;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dc = p.xz - CAMERA_POSITION_WORLD.xz;
	alt = p.y;
	p.y -= dot(dc, dc) / (2.0 * r_terre);
	pw = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	if (pw.x > anneau.x && pw.x < anneau.z && pw.z > anneau.y && pw.z < anneau.w) {
		discard;
	}
	vec3 n = normalize(cross(dFdx(pw), dFdy(pw)));
	if (n.y < 0.0) {
		n = -n;
	}
	float neige = smoothstep(0.55, 0.75, n.y) * smoothstep(limite_neige.x, limite_neige.y, alt);
	vec3 c = alt <= 1.0 ? vec3(0.16, 0.25, 0.36) : mix(vec3(0.33, 0.33, 0.35), vec3(0.93, 0.95, 0.99), neige);
	c *= 0.40 + 0.70 * max(dot(n, normalize(pn_soleil)), 0.0);
	float d = distance(pw, CAMERA_POSITION_WORLD);
	c = mix(c, voile, clamp(1.0 - exp(-max(d - 40000.0, 0.0) / 160000.0), 0.0, 0.6));
	c = mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x));
	ALBEDO = c * pn_jour;
}
"""


func preparer(lire: Callable) -> bool:
	var entete: PackedByteArray = lire.call("relief_horizon.json")
	if entete.is_empty():
		return false       # (station sans horizon lointain : rien d'anormal)
	var tete: Variant = JSON.parse_string(entete.get_string_from_utf8())
	var brut: PackedByteArray = lire.call("relief_horizon.f32")
	if not (tete is Dictionary) or brut.is_empty() or brut.size() > TAILLE_MAX:
		return false
	var t: Dictionary = tete
	var nx: int = int(t.get("nx", 0))
	var nz: int = int(t.get("nz", 0))
	var pas: float = float(t.get("pas", 0.0))
	var x0: float = float(t.get("x0", 0.0))
	var z0: float = float(t.get("z0", 0.0))
	if nx < 2 or nz < 2 or brut.size() != nx * nz * 4 or not (pas >= 200.0 and pas <= 5000.0) \
			or not (is_finite(x0) and is_finite(z0) and absf(x0) < 1e6 and absf(z0) < 1e6):
		push_warning("Cimes : horizon du paquet illisible, laissé")
		return false
	var h: PackedFloat32Array = brut.to_float32_array()
	var verts: PackedVector3Array = PackedVector3Array()
	verts.resize(nx * nz)
	for k in range(nz):
		for i in range(nx):
			var v: float = h[k * nx + i]
			verts[k * nx + i] = Vector3(x0 + i * pas, clampf(v if is_finite(v) else 0.0, 0.0, 9000.0), z0 + k * pas)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var m: int = 0
	for k in range(nz - 1):
		for i in range(nx - 1):
			var a: int = k * nx + i
			idx[m] = a; idx[m + 1] = a + 1; idx[m + 2] = a + nx
			idx[m + 3] = a + 1; idx[m + 4] = a + nx + 1; idx[m + 5] = a + nx
			m += 6
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# (la rotondité abaisse les sommets dans le nuanceur : boîte agrandie, jamais écartée à tort)
	am.custom_aabb = AABB(Vector3(x0, -20000.0, z0), Vector3((nx - 1) * pas, 30000.0, (nz - 1) * pas))
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = SHADER
	mat.shader = sh
	var cote_l: float = (ReliefLointainDonnees.N - 1) * ReliefLointainDonnees.PAS
	var f: float = FONDU_ANNEAU if ReliefLointainDonnees.N > 2 else 0.0
	var x_l: float = ReliefLointainDonnees.X_OUEST
	var z_l: float = ReliefLointainDonnees.Z_NORD
	# (anneau à deux mailles : le relief lointain s'arrête au bord de sa couronne grossière, ReliefBuilder._couronne_lancer)
	var c: Dictionary = DonneesStation.table("RELIEF_COURONNE")
	if not c.is_empty():
		x_l = float(c["x_ouest"])
		z_l = float(c["z_nord"])
		cote_l = (int(c["n"]) - 1) * float(c["pas"])
	mat.set_shader_parameter("anneau", Vector4(x_l + f, z_l + f, x_l + cote_l - f, z_l + cote_l - f))
	mat.set_shader_parameter("r_terre", R_TERRE_REFRACTEE)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Horizon"
	mi.mesh = am
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	return true
