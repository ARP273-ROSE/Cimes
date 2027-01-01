## Flocons autour de la caméra (Meteo.flocons : 0 = rien, 1 = forte neige) : un nuage de particules qui suit la caméra,
## porté par le vent du moment (LigneRemontee.vent_monde), seulement dehors (Main : meteo_dehors).
## Physique (27/12/2026) : un flocon n'a presque pas d'inertie — il tombe à sa vitesse limite V_CHUTE (≈ 1 m/s pour
## un flocon en étoile ou un agrégat sec : 0,5 à 1,5 m/s, Locatelli et Hobbs 1974) et va à l'horizontale à la vitesse du
## vent. Chaque flocon naît donc avec la vitesse (vent, −V_CHUTE), sans accélération ni freinage, et la couche où ils
## naissent (H_NAISSANCE au-dessus de la caméra) est décalée contre le vent de vent × H_NAISSANCE / V_CHUTE : ils
## arrivent autour de la caméra, sous l'angle vrai (45° à 1 m/s de vent, 6° de l'horizontale à 10 m/s). Avant : une
## accélération de 0,35 × vent pendant toute la chute — trois fois la vitesse du vent à hauteur d'yeux par jour de
## neige, et des flocons emportés loin de la caméra.
## Vent fort (27/12/2026) : nés 11 s avant d'arriver, les flocons manquaient la caméra dès que le vent changeait en route
## (±4 m/s de rafale sur 11 s : 44 m, pour une boîte de 22 m) — la neige disparaissait dans la tempête. Ils naissent
## maintenant au plus à DIST_NAISSANCE m contre le vent, dans une boîte qui s'étire en hauteur jusqu'au sol. Et chacun
## est étiré dans le sens de sa course de ce qu'il parcourt en EXPOSITION s, comme l'œil et l'appareil le voient.
## Mouvement de la vue (demande d'utilisateur du 01/01/2027) : ce qui tombe est porté par le vent À SA PLACE (Meteo.vent_lieu, freiné près
## du sol), et vu depuis un joueur qui avance : il naît là d'où il viendra croiser sa route — vitesse relative × durée du vol — et
## s'étire le long de sa course RELATIVE. À 80 km/h la neige arrive donc de face, à l'arrêt elle tombe selon le vent. Le même nœud
## fait la pluie et le grésil (`genre`) : gouttes à leur vitesse limite (4 à 9 m/s selon l'intensité, Atlas et coll. 1973), grêlons fins.
class_name MeteoNeige
extends CPUParticles3D

const V_CHUTE: float = 1.0
const H_NAISSANCE: float = 11.0
const DIST_NAISSANCE: float = 30.0      # m — ESTIMÉ : au-delà, les flocons ne se distinguent plus
const EXPOSITION: float = 1.0 / 60.0    # s — ESTIMÉ

const N_MAX: int = 5200                 # (durée de vie doublée : même densité qu'avant)
const N_MAX_WEB: int = 1800
var main: Node = null
var genre: String = "neige"              # neige, pluie, gresil
var _v_vue: Vector3 = Vector3.ZERO       # m/s, vitesse de la vue, lissée
var _p_vue: Vector3 = Vector3.INF
var _t: float = 0.0
var _vent: Vector3 = Vector3.ZERO
var _mat: ShaderMaterial = null
var _t_vol: float = H_NAISSANCE / V_CHUTE     # s, de la naissance au passage près de la caméra

## Flocon : carré tourné vers la caméra autour de l'axe de sa course (Y de l'instance, particle_flag_align_y), étiré.
const _SHADER: String = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;\n" + AbriNeige.NUANCEUR + """
uniform float etire = 0.0;
uniform float grosseur = 1.0;
uniform vec3 axe = vec3(0.0);
uniform vec3 teinte = vec3(1.0);
uniform float opacite = 0.9;
uniform float fin = 0.0;
varying float pres;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float e = length(MODEL_MATRIX[1].xyz);
	float g = max(e * grosseur, distance(CAMERA_POSITION_WORLD, o) * fin / 0.06);      // (jamais plus fin qu'un point d'écran)
	vec3 a = dot(axe, axe) > 0.1 ? axe : MODEL_MATRIX[1].xyz / max(e, 1e-4);
	vec3 vers = normalize(CAMERA_POSITION_WORLD - o);
	vec3 c = cross(a, vers);
	float s = length(c);
	c = s > 1e-3 ? c / s : vec3(1.0, 0.0, 0.0);
	// (vu dans l'axe de sa course : un point, pas un trait)
	vec3 h = normalize(cross(vers, c));
	vec3 w = o + c * VERTEX.x * g + h * VERTEX.y * g + a * sign(VERTEX.y) * etire * 0.5;
	if (a_l_abri(o)) { w = o; }                            // (dans un bâtiment : pas de flocon)
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	pres = mix(1.0, smoothstep(0.7, 2.5, length(CAMERA_POSITION_WORLD - o)), clamp(0.7 + etire * 5.0, 0.0, 1.0));      // (près de l'œil, en tempête : flous, effacés)
}
void fragment() {
	ALBEDO = teinte;
	ALPHA = opacite * pres * (1.0 - smoothstep(0.6, 1.0, length(UV * 2.0 - 1.0) * 0.9));
}
"""


func _ready() -> void:
	name = "MeteoNeige" if genre == "neige" else "MeteoPluie"
	emitting = false
	amount = N_MAX_WEB if OS.has_feature("web") else N_MAX
	# (retour d'essai du 29/11/2026 : « la neige ne tombe pas longtemps » — nés 10 m au-dessus de la caméra, ils
	# mouraient au bout de 6 s, à hauteur des yeux : ils naissent maintenant dans une couche de 8 à 14 m au-dessus et
	# vivent 14 s, assez pour tomber jusqu'à ~10 m sous la caméra)
	lifetime = 14.0
	preprocess = 10.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(22.0, 3.0, 22.0)
	direction = Vector3.DOWN
	spread = 12.0
	initial_velocity_min = 0.8 * V_CHUTE
	initial_velocity_max = 1.2 * V_CHUTE
	gravity = Vector3.ZERO
	damping_min = 0.0
	damping_max = 0.0
	scale_amount_min = 0.6
	scale_amount_max = 1.4
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.06, 0.06)          # (un peu plus gros qu'un vrai flocon : visible à l'écran)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = _SHADER
	_mat = m
	particle_flag_align_y = true
	q.material = m
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Intensité (0..1) de ce que ce nœud fait tomber, et vitesse de chute (m/s).
func _intensite() -> float:
	if genre == "neige":
		return Meteo.flocons()
	var g: float = Meteo.gresil()
	return g if g > 0.0 else clampf(pow(Meteo.pluie() / 25.0, 0.5), 0.0, 1.0)


func _chute() -> float:
	if genre == "neige":
		# (neige humide, gros agrégats trempés : plus vite — 1 m/s au froid, 1,8 vers 1 °C, ESTIMÉ)
		return V_CHUTE * lerpf(1.0, 1.8, smoothstep(-1.5, 1.0, Meteo.temperature_a(Meteo.altitude_vue)))
	if Meteo.gresil() > 0.0:
		return 6.0
	# goutte médiane D0 = 3,67 / (4,1 · R^−0,21) mm (Marshall et Palmer 1948), vitesse 9,65 − 10,3 · e^(−0,6 D)
	return 9.65 - 10.3 * exp(-0.6 * 3.67 / (4.1 * pow(maxf(Meteo.pluie(), 0.3), -0.21)))


func _process(delta: float) -> void:
	var k: float = _intensite()
	var dehors: bool = main != null and bool(main.get("meteo_dehors"))
	var cam: Camera3D = get_viewport().get_camera_3d()
	if k <= 0.01 or not dehors or cam == null:
		if emitting:
			emitting = false
		visible = false
		_p_vue = Vector3.INF
		return
	visible = true
	emitting = true
	# (nombre par paliers de 100 : changer `amount` relance l'émission)
	var n_max: int = N_MAX_WEB if OS.has_feature("web") else N_MAX
	var voulu: int = maxi(100, int(round(n_max * (0.15 + 0.85 * k) / 100.0)) * 100)
	if absi(voulu - amount) >= 100 and (absi(voulu - amount) >= 400 or _t_nombre <= 0.0):
		amount = voulu
		_t_nombre = 6.0
	_t_nombre -= delta
	# vitesse de la vue : la sienne, sans les sauts (changement de vue, téléportation)
	var p: Vector3 = cam.global_position
	if _p_vue.is_finite() and delta > 0.0:
		var v: Vector3 = (p - _p_vue) / delta
		_v_vue = _v_vue.lerp(v, 1.0 - exp(-delta / 0.25)) if v.length() < 70.0 else Vector3.ZERO
	_p_vue = p
	var vch: float = _chute()
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		# (à bord d'un véhicule, en l'air : le vent de la ligne ; à pied ou à skis : celui du sol)
		var a_bord: bool = main.get("remontees") != null and not main.remontees.a_bord.is_empty()
		_vent = Meteo.vent_lieu(Meteo.horloge(), p) * (1.0 if a_bord else Meteo.K_SOL)
		var vf: Vector3 = Vector3(_vent.x, -vch, _vent.z)
		direction = vf.normalized()
		# (dispersion : ±12° par vent nul, resserrée quand le vent domine — la turbulence ne grandit pas comme lui)
		spread = rad_to_deg(atan((0.21 if genre == "neige" else 0.15) * minf(vch, 2.0) / vf.length()))
		initial_velocity_min = 0.85 * vf.length()
		initial_velocity_max = 1.15 * vf.length()
	var rel: Vector3 = Vector3(_vent.x, -vch, _vent.z) - _v_vue
	_t_vol = minf(H_NAISSANCE / vch, DIST_NAISSANCE / maxf(Vector2(rel.x, rel.z).length(), 0.1))
	var f: float = 1.0 - _t_vol * vch / H_NAISSANCE          # 0 : tout vient d'en haut, vers 1 : tout vient de face
	emission_box_extents = Vector3(22.0, lerpf(3.0, 9.0, f), 22.0)
	var vie: float = snappedf(maxf(_t_vol * 1.4, 2.5 if genre == "neige" else 1.6), 0.5)
	if absf(vie - lifetime) > 0.4:
		lifetime = vie
	var course: float = rel.length()
	_mat.set_shader_parameter("axe", rel / maxf(course, 0.01) if course > 2.0 or genre != "neige" else Vector3.ZERO)
	if genre == "neige":
		_mat.set_shader_parameter("etire", course * EXPOSITION)
		# (flocons brisés par le vent : des grains, trois fois plus fins dans la tempête — ESTIMÉ)
		_mat.set_shader_parameter("grosseur", lerpf(1.0, 0.33, clampf((Vector2(_vent.x, _vent.z).length() - 3.0) / 15.0, 0.0, 1.0)))
	else:
		var gr: bool = Meteo.gresil() > 0.0
		_mat.set_shader_parameter("etire", course * (EXPOSITION * 0.5 if gr else EXPOSITION * 1.5))
		_mat.set_shader_parameter("grosseur", 0.30 if gr else 0.16)
		_mat.set_shader_parameter("opacite", 0.95 if gr else 0.7)
		_mat.set_shader_parameter("fin", 0.0020 if gr else 0.0014)
		var lum: float = clampf(0.16 + float(main.get("_lumiere_dehors")), 0.16, 1.0)
		_mat.set_shader_parameter("teinte", (Vector3(0.96, 0.97, 1.0) if gr else Vector3(0.62, 0.68, 0.78)) * lum)
	AbriNeige.suivre(get_world_3d(), p, _vent)
	AbriNeige.regler(_mat)
	# (né là d'où il croisera la vue dans _t_vol secondes)
	global_position = p - rel * _t_vol


var _t_nombre: float = 0.0
