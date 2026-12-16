## Dameuse pilotée par le joueur (16/12/2026). Près d'une dameuse (en marche ou arrêtée), AGIR (E, bouton DAMEUSE)
## fait monter au poste de conduite ; de nouveau, on en descend et elle reste arrêtée là.
##   Conduite sur chenilles, braquage par différentiel : mode simplifié (Z/S avancer-reculer, Q/D braquer ; joystick
##   tactile) ou à deux leviers (B : Z/S = chenille gauche, flèches haut/bas = chenille droite). 20 km/h au plus.
##   Pentes (ESTIMÉ) : 33° sans treuil, 45° treuillée ; au-delà, les chenilles patinent. Le châssis suit le relief :
##   plan des six points de contact des chenilles, relevé pour qu'aucun ne s'enfonce.
##   L lame, F fraise (levées ou baissées, en marche ou à l'arrêt), T treuil (ancrage le plus proche : celui d'une
##   autre dameuse, sinon en amont sur la piste, sinon en amont dans la plus grande pente), G gyrophare, H phares,
##   V / CAMÉRA : poste de conduite ou vue en orbite (glisser, molette, pincement).
##   Fraise baissée en marche : trace damée (velours) derrière elle.
## Le corps du modèle 3D est découpé ici, à la volée, en caisse, lame et fraise (rien n'est changé au modèle).
## Pas de synchronisation réseau : chez les autres joueurs, seul le personnage se déplace.
class_name DameusePilote
extends Node

const V_MAX: float = 20.0 / 3.6           # m/s
const ACC: float = 2.2                     # m/s² par chenille (transmission hydrostatique)
const VOIE: float = 2.56                   # entraxe des chenilles (2 × Dameuses.CH_X)
const W_MAX: float = 0.75                  # rad/s
const PENTE_LIBRE: float = 33.0            # ° ESTIMÉ, sans treuil
const PENTE_TREUIL: float = 45.0           # ° ESTIMÉ, treuillée
const RAMPE: float = 4.0                   # ° : les chenilles perdent l'adhérence sur les derniers degrés
const DIST_MONTER: float = 3.5             # m de la caisse
const OEIL := Vector3(0.0, 2.38, -1.50)    # poste de conduite (repère de la dameuse) ESTIMÉ
const DESCENTE := Vector3(-3.3, 0.0, -1.2) # on descend côté gauche
const CONTACTS: Array = [-1.9, 0.0, 1.9]   # z des points de contact (chenilles à x = ±CH_X)
const Z_LAME: float = -2.95
const Z_FRAISE: float = 2.75
const PIVOT_LAME := Vector3(0.0, 0.85, -2.7)
const PIVOT_FRAISE := Vector3(0.0, 0.95, 2.6)
const TRACE_MAX: int = 700
const TRACE_PAS: float = 1.5

var main: Node = null
var a_bord: bool = false
var e: Dictionary = {}                     # l'engin de Dameuses piloté (ou le dernier)
var leviers: bool = false
var lame_levee: bool = true
var fraise_levee: bool = true
var gyro: bool = true
var phares: bool = true
var vg: float = 0.0                        # vitesses des chenilles (m/s)
var vd: float = 0.0
var vitesse: float = 0.0
var pente_long: float = 0.0                # ° nez en haut > 0
var devers: float = 0.0
var patine: bool = false
var penetration_max: float = 0.0           # (banc) m : point de contact le plus enfoncé, dernière image
var ecart_min: float = 0.0                 # (banc) m : point de contact le plus proche du sol
var _yaw: float = 0.0
var _pos: Vector3 = Vector3.ZERO
var _lame_h: float = 1.0
var _fraise_h: float = 1.0
var _av_g: float = 0.0
var _av_d: float = 0.0
var _cam: Camera3D = null
var _pp_avant: bool = false
var _pp_prec: bool = true
var _yaw0: float = 0.0
var _dist0: float = 5.0
var _t_cable: float = 0.0
var _b_monter: Button = null
var _b_outils: Array = []
var _caches: Array = []
var _t_ui: float = 0.0
var _trace: MeshInstance3D = null
var _quads: Array = []
var _bord_prec: Array = []
var _d_trace: float = 0.0
var _mat_trace: ShaderMaterial = null

static var _corps_seul: ArrayMesh = null
static var _m_lame: ArrayMesh = null
static var _m_fraise: ArrayMesh = null
static var _mat_noir: StandardMaterial3D = null
const OEIL_DESSINE := Vector3(0.0, 2.45, -0.80)   # poste de la dameuse dessinée (sans le modèle 3D)


static func oeil() -> Vector3:
	return OEIL_DESSINE if Dameuses.procedurale else OEIL
static var _mat_vitre_int: StandardMaterial3D = null


func preparer(m: Node) -> void:
	main = m
	name = "DameusePilote"
	_cam = Camera3D.new()
	_cam.name = "CameraDameuse"
	_cam.near = 0.05
	_cam.far = 60000.0
	add_child(_cam)


func _dm() -> Dameuses:
	return main.get("dameuses") if main != null else null


func _skieur() -> SkieurJoueur:
	return main.get("skieur") if main != null else null


# --- maillages : caisse, lame et fraise séparées ------------------------------------------------------------------

static func _decouper() -> void:
	if _corps_seul != null:
		return
	var src: ArrayMesh = Dameuses.modele()
	var sts: Array = [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	var meshes: Array = [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for k in range(src.get_surface_count()):
		var arr: Array = src.surface_get_arrays(k)
		var mat: Material = src.surface_get_material(k)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(vs.size())
			for q in range(vs.size()):
				idx[q] = q
		# (tableaux compacts : copiés à la lecture dans un Array, d'où trois variables)
		var t0 := PackedInt32Array()
		var t1 := PackedInt32Array()
		var t2 := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c: Vector3 = (vs[idx[t]] + vs[idx[t + 1]] + vs[idx[t + 2]]) / 3.0
			var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
			if c.y < (1.5 if Dameuses.procedurale else 1.3) and c.z < (-2.6 if Dameuses.procedurale else Z_LAME):
				t1.append_array(tri)
			elif c.y < (1.0 if Dameuses.procedurale else 1.3) and c.z > (2.15 if Dameuses.procedurale else Z_FRAISE):
				t2.append_array(tri)
			else:
				t0.append_array(tri)
		var parts: Array = [t0, t1, t2]
		for p2 in range(3):
			var ip: PackedInt32Array = parts[p2]
			if ip.is_empty():
				continue
			# sommets réindexés (seulement ceux de la pièce)
			var remap: Dictionary = {}
			var v2 := PackedVector3Array()
			var n2 := PackedVector3Array()
			var u2 := PackedVector2Array()
			var i2 := PackedInt32Array()
			var off: Vector3 = [Vector3.ZERO, PIVOT_LAME, PIVOT_FRAISE][p2]
			for j in ip:
				if not remap.has(j):
					remap[j] = v2.size()
					v2.append(vs[j] - off)
					if not ns.is_empty():
						n2.append(ns[j])
					if not uv.is_empty():
						u2.append(uv[j])
				i2.append(remap[j])
			var a2: Array = []
			a2.resize(Mesh.ARRAY_MAX)
			a2[Mesh.ARRAY_VERTEX] = v2
			if not n2.is_empty():
				a2[Mesh.ARRAY_NORMAL] = n2
			if not u2.is_empty():
				a2[Mesh.ARRAY_TEX_UV] = u2
			a2[Mesh.ARRAY_INDEX] = i2
			var am: ArrayMesh = meshes[p2]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			am.surface_set_material(am.get_surface_count() - 1, mat)
	_corps_seul = meshes[0]
	_m_lame = meshes[1]
	_m_fraise = meshes[2]
	_mat_noir = StandardMaterial3D.new()
	_mat_noir.albedo_color = Color(0.12, 0.10, 0.08)
	_mat_noir.roughness = 0.4
	# vitres vues du poste : teintées, transparentes
	_mat_vitre_int = StandardMaterial3D.new()
	_mat_vitre_int.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_vitre_int.albedo_color = Color(0.55, 0.62, 0.68, 0.12)
	_mat_vitre_int.roughness = 0.05
	_mat_vitre_int.metallic = 0.3
	_mat_vitre_int.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _genre(m: Material) -> String:
	if m is ShaderMaterial:
		return "gyro"
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return "phare"
		if s.emission_enabled and s.roughness < 0.1:
			return "vitre"
	return ""


## Chenilles et galets du piloté : défilent selon la vitesse de CHAQUE chenille (et non à vitesse fixe).
static var _sh_chenille: Shader = null
static var _sh_roue: Shader = null


func _equiper_train(tr: MeshInstance3D) -> void:
	if _sh_chenille == null:
		_sh_chenille = Shader.new()
		_sh_chenille.code = """shader_type spatial;
render_mode cull_disabled;
uniform float avance_g = 0.0;
uniform float avance_d = 0.0;
varying float av;
void vertex() {
	av = VERTEX.x < 0.0 ? avance_g : avance_d;
}
void fragment() {
	float k = fract((UV.x - av) / 0.30);
	float barre = smoothstep(0.0, 0.03, k) * (1.0 - smoothstep(0.42, 0.45, k));
	barre *= step(0.08, UV.y) * step(UV.y, 0.92);
	ALBEDO = mix(vec3(0.035, 0.035, 0.04), vec3(0.42, 0.43, 0.45), barre);
	ROUGHNESS = mix(0.92, 0.45, barre);
	METALLIC = 0.7 * barre;
}
"""
		_sh_roue = Shader.new()
		_sh_roue.code = """shader_type spatial;
uniform float avance_g = 0.0;
uniform float avance_d = 0.0;
uniform vec3 couleur : source_color = vec3(0.1);
uniform float metal = 0.0;
void vertex() {
	float th = -(VERTEX.x < 0.0 ? avance_g : avance_d) / max(UV.x, 0.05);
	float c = cos(th);
	float s = sin(th);
	vec2 p = vec2(VERTEX.z - UV2.x, VERTEX.y - UV2.y);
	VERTEX.y = UV2.y + p.y * c - p.x * s;
	VERTEX.z = UV2.x + p.y * s + p.x * c;
	vec2 n = vec2(NORMAL.z, NORMAL.y);
	NORMAL.y = n.y * c - n.x * s;
	NORMAL.z = n.y * s + n.x * c;
}
void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 0.5;
	METALLIC = metal;
}
"""
	var m: Mesh = tr.mesh
	for k in range(m.get_surface_count()):
		var sm: ShaderMaterial = m.surface_get_material(k) as ShaderMaterial
		if sm == null:
			continue
		var n := ShaderMaterial.new()
		if sm.shader.code.contains("crampons"):
			n.shader = _sh_chenille
		else:
			n.shader = _sh_roue
			n.set_shader_parameter("couleur", sm.get_shader_parameter("couleur"))
			n.set_shader_parameter("metal", sm.get_shader_parameter("metal"))
		tr.set_surface_override_material(k, n)


## L'engin piloté reçoit sa caisse découpée, sa lame et sa fraise mobiles (une fois).
func _equiper(en: Dictionary) -> void:
	if en.has("lame"):
		return
	_decouper()
	var racine: Node3D = en["noeud"]
	var mi: MeshInstance3D = en["corps"]
	mi.mesh = _corps_seul
	for nom in ["lame", "fraise"]:
		var piv := Node3D.new()
		piv.name = nom.capitalize()
		piv.position = PIVOT_LAME if nom == "lame" else PIVOT_FRAISE
		racine.add_child(piv)
		var mo := MeshInstance3D.new()
		mo.mesh = _m_lame if nom == "lame" else _m_fraise
		mo.layers = mi.layers
		mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		piv.add_child(mo)
		en[nom] = piv
	var tr: MeshInstance3D = racine.get_node_or_null("Train")
	if tr != null:
		_equiper_train(tr)
		en["train"] = tr
	en["pilote"] = true


# --- monter, descendre --------------------------------------------------------------------------------------------

## Dameuse à portée du joueur à pied (ou {}).
func dameuse_proche() -> Dictionary:
	var dm: Dameuses = _dm()
	var sk: SkieurJoueur = _skieur()
	if dm == null or sk == null or a_bord or sk.embarque or sk.sur_echelle():
		return {}
	var best: Dictionary = {}
	var dmin: float = DIST_MONTER
	for en in dm.engins:
		var racine: Node3D = en["noeud"]
		if not is_instance_valid(racine):
			continue
		var l: Vector3 = racine.global_transform.affine_inverse() * sk.global_position
		var dx: float = maxf(absf(l.x) - Dameuses.DEMI_LARG, 0.0)
		var dz: float = maxf(absf(l.z) - Dameuses.DEMI_LONG, 0.0)
		var d: float = Vector2(dx, dz).length()
		if d < dmin and absf(l.y - 1.0) < 3.5:
			dmin = d
			best = en
	return best


func peut_monter() -> bool:
	return not dameuse_proche().is_empty()


func monter(en: Dictionary = {}) -> bool:
	if en.is_empty():
		en = dameuse_proche()
	var sk: SkieurJoueur = _skieur()
	if en.is_empty() or sk == null:
		return false
	if sk.chausse and main.has_method("basculer_ski"):
		main.basculer_ski()                    # déchausser (les skis vont dans la cabine)
	e = en
	_equiper(e)
	a_bord = true
	e["a_bord"] = true
	var racine: Node3D = e["noeud"]
	_pos = racine.global_position
	var bz: Vector3 = racine.global_basis.z
	_yaw = atan2(bz.x, bz.z)
	# leviers au neutre : elle s'arrête, en marche ou non
	vg = 0.0
	vd = 0.0
	lame_levee = _lame_h > 0.5
	fraise_levee = _fraise_h > 0.5
	sk.lever()
	sk.embarque = true
	sk.velocity = Vector3.ZERO
	sk.visible = false
	_pp_avant = sk.premiere_personne
	sk.premiere_personne = true
	_pp_prec = true
	_yaw0 = sk.cam_yaw
	sk.cam_pitch = -0.12
	_dist0 = sk.cam_dist
	_cam.make_current()
	_regler_vitres()
	_msg("Aux commandes de la dameuse — Z/S Q/D, L lame, F fraise, T treuil, G gyrophare, H phares, E descendre", 5.0)
	return true


func descendre() -> void:
	if not a_bord:
		return
	a_bord = false
	if not e.is_empty():
		e["a_bord"] = false
	vg = 0.0
	vd = 0.0
	vitesse = 0.0
	var sk: SkieurJoueur = _skieur()
	var racine: Node3D = e["noeud"] if not e.is_empty() else null
	if sk != null:
		var p: Vector3 = sk.global_position
		if racine != null and is_instance_valid(racine):
			p = racine.global_transform * DESCENTE
			var r: ReliefBuilder = main.get("relief")
			if r != null:
				p.y = r.hauteur_sol(p.x, p.z) + 0.05
		sk.embarque = false
		sk.velocity = Vector3.ZERO
		sk._poser_sans_balayage(p)
		sk.dernier_sol = p
		sk.visible = true
		sk.premiere_personne = _pp_avant
		sk.cam_yaw = _yaw
		sk.cam_dist = _dist0
		sk.entree = Vector2.ZERO
		sk.camera.make_current()
	if racine != null and is_instance_valid(racine):
		(e["son"] as AudioStreamPlayer3D).pitch_scale = 0.75      # au ralenti
	_regler_vitres()
	for b in _caches:
		if is_instance_valid(b):
			(b as Control).visible = true
	_caches.clear()
	var cs: CommandesSkieur = main.get("commandes_skieur")
	if cs != null:
		cs.set_info("")
	_msg("Descendu de la dameuse", 2.0)


# --- commandes ----------------------------------------------------------------------------------------------------

## Touche pendant la conduite : rend vrai si elle est prise.
func touche(kc: int) -> bool:
	if not a_bord:
		return false
	match kc:
		KEY_L:
			commande("lame")
		KEY_F:
			commande("fraise")
		KEY_T:
			commande("treuil")
		KEY_G:
			commande("gyro")
		KEY_H:
			commande("phares")
		KEY_B:
			commande("leviers")
		KEY_V:
			# (V passe déjà par le funiculaire quand la station en a un : CommandesSkieur.basculer_vue)
			if bool(main.get("avec_funiculaire")) and is_instance_valid(main.get("funi")):
				return false
			var cs: CommandesSkieur = main.get("commandes_skieur")
			if cs != null:
				cs.basculer_vue()
		_:
			return false
	return true


func commande(nom: String) -> String:
	var t: String = ""
	match nom:
		"lame":
			lame_levee = not lame_levee
			t = "Lame levée" if lame_levee else "Lame baissée"
		"fraise":
			fraise_levee = not fraise_levee
			t = "Fraise levée" if fraise_levee else "Fraise baissée"
		"treuil":
			t = basculer_treuil()
		"gyro":
			gyro = not gyro
			t = "Gyrophare allumé" if gyro else "Gyrophare éteint"
		"phares":
			phares = not phares
			t = "Phares allumés" if phares else "Phares éteints"
		"leviers":
			leviers = not leviers
			t = "Deux leviers : Z/S chenille gauche, flèches haut/bas chenille droite" if leviers \
				else "Conduite simplifiée : Z/S avancer, reculer ; Q/D braquer"
	_appliquer_feux()
	_msg(t, 2.5)
	return t


func _msg(t: String, d: float) -> void:
	var cs: CommandesSkieur = main.get("commandes_skieur") if main != null else null
	if cs != null and t != "":
		cs.message(t, d)


func _appliquer_feux() -> void:
	if e.is_empty() or not is_instance_valid(e["noeud"]):
		return
	e["phares_off"] = not phares
	var mi: MeshInstance3D = e["corps"]
	var m: Mesh = mi.mesh
	for k in range(m.get_surface_count()):
		var g: String = _genre(m.surface_get_material(k))
		if g == "gyro":
			mi.set_surface_override_material(k, null if gyro else _mat_noir)
		elif g == "phare":
			mi.set_surface_override_material(k, null if phares else _mat_noir)


## Vitres transparentes vues du poste ; éclairées (d'origine) de dehors.
func _regler_vitres() -> void:
	if e.is_empty() or not is_instance_valid(e["noeud"]):
		return
	var sk: SkieurJoueur = _skieur()
	var dedans: bool = a_bord and sk != null and sk.premiere_personne
	var mi: MeshInstance3D = e["corps"]
	var m: Mesh = mi.mesh
	for k in range(m.get_surface_count()):
		if _genre(m.surface_get_material(k)) == "vitre":
			mi.set_surface_override_material(k, _mat_vitre_int if dedans else null)
	_appliquer_feux()


# --- treuil -------------------------------------------------------------------------------------------------------

func basculer_treuil() -> String:
	var dm: Dameuses = _dm()
	if dm == null or e.is_empty():
		return ""
	if bool(e["treuil"]):
		dm._lacher(e)
		return "Treuil décroché"
	var a: Vector3 = ancrage_proche()
	if a == Vector3.INF:
		return "Pas d'ancrage en amont à portée du câble"
	e["ancre"] = a + Vector3(0.0, 1.25, 0.0)
	e["treuil"] = true
	e["lache"] = 0.0
	e["t_cable"] = 0.0
	var am: MeshInstance3D = e["ancre_mi"]
	am.global_transform = Transform3D(Basis.IDENTITY, a)
	am.visible = true
	return "Treuil accroché (%.0f m)" % a.distance_to(_pos)


## Ancrage (au sol) le plus proche, en amont, à moins de CABLE_MAX : celui d'une autre dameuse treuillée, sinon en
## haut de la piste la plus proche, sinon en remontant la plus grande pente. Vector3.INF s'il n'y en a pas.
func ancrage_proche() -> Vector3:
	var dm: Dameuses = _dm()
	var cands: Array = []
	for o in dm.engins:
		if o != e and bool(o["treuil"]):
			cands.append((o["ancre"] as Vector3) - Vector3(0.0, 1.25, 0.0))
	var c: Vector2 = Vector2(_pos.x, _pos.z)
	var ech: Array = dm._echantillons(c, 0.0, 90.0)
	var best_e: Array = []
	var dmin: float = INF
	for x in ech:
		var d: float = (x[2] as Vector2).distance_to(c)
		if d < dmin:
			dmin = d
			best_e = x
	if not best_e.is_empty():
		var i: int = best_e[0]
		var s0: float = best_e[1]
		var sgn: float = 1.0 if dm.pente(i, s0) > 0.0 else -1.0
		var sa: float = s0
		var h_prec: float = dm._h(dm._point(i, s0))
		var dd: float = 0.0
		while dd < Dameuses.CABLE_MAX - 60.0:
			var s2: float = clampf(sa + sgn * 20.0, 0.0, dm._long(i))
			if is_equal_approx(s2, sa):
				break
			var h2: float = dm._h(dm._point(i, s2))
			if h2 < h_prec - 0.5:
				break
			sa = s2
			h_prec = h2
			dd += 20.0
		var qa: Vector2 = dm._point(i, sa)
		cands.append(Vector3(qa.x, dm._h(qa), qa.y))
	# plus grande pente
	var q: Vector2 = c
	var h: float = dm._h(q)
	for k in range(15):
		var gx: float = dm._h(q + Vector2(4, 0)) - dm._h(q - Vector2(4, 0))
		var gz: float = dm._h(q + Vector2(0, 4)) - dm._h(q - Vector2(0, 4))
		var g: Vector2 = Vector2(gx, gz)
		if g.length() < 0.05:
			break
		var q2: Vector2 = q + g.normalized() * 20.0
		var h2b: float = dm._h(q2)
		if h2b < h:
			break
		q = q2
		h = h2b
	cands.append(Vector3(q.x, h, q.y))
	var best: Vector3 = Vector3.INF
	var dbest: float = INF
	for a in cands:
		var av: Vector3 = a
		var dh: float = Vector2(av.x, av.z).distance_to(c)
		if dh < 40.0 or dh > Dameuses.CABLE_MAX or av.y < _pos.y + 5.0:
			continue
		if dh < dbest:
			dbest = dh
			best = av
	return best


# --- conduite -----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_maj_boutons(delta)
	if e.is_empty() or not is_instance_valid(e.get("noeud")):
		if a_bord:
			a_bord = false
			var sk0: SkieurJoueur = _skieur()
			if sk0 != null:
				sk0.embarque = false
				sk0.visible = true
				sk0.camera.make_current()
		e = {}
		return
	var dt: float = minf(delta, 0.05)
	_lame_h = move_toward(_lame_h, 1.0 if lame_levee else 0.0, dt / 1.5)
	_fraise_h = move_toward(_fraise_h, 1.0 if fraise_levee else 0.0, dt / 1.8)
	(e["lame"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0) * _lame_h),
		PIVOT_LAME + Vector3(0.0, 0.45 * _lame_h, 0.0))
	(e["fraise"] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-13.0) * _fraise_h), PIVOT_FRAISE)
	if a_bord:
		if not bool(main.get("mode_skieur")):
			descendre()
			return
		_conduire(dt)
	else:
		vg = move_toward(vg, 0.0, ACC * 2.0 * dt)
		vd = move_toward(vd, 0.0, ACC * 2.0 * dt)
		if absf(vg) + absf(vd) > 0.01:
			_avancer(dt)
	_av_g += vg * dt
	_av_d += vd * dt
	var tr: MeshInstance3D = e.get("train")
	if tr != null:
		for k in range(tr.mesh.get_surface_count()):
			var m: ShaderMaterial = tr.get_surface_override_material(k) as ShaderMaterial
			if m != null:
				m.set_shader_parameter("avance_g", _av_g)
				m.set_shader_parameter("avance_d", _av_d)
	_maj_treuil(dt)
	_maj_trace(dt)
	if a_bord:
		_camera()


func _commandes() -> Vector2:
	var sk: SkieurJoueur = _skieur()
	if leviers:
		var g: float = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		var d: float = float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
		return Vector2(g, d)
	var c: Vector2 = sk._clavier() if sk != null else Vector2.ZERO
	if c.length() == 0.0 and sk != null:
		c = sk.entree
	if commande_banc != Vector2.INF:
		c = commande_banc
	var k: float = 0.45 if absf(c.y) > 0.1 else 0.6
	return Vector2(clampf(c.y + c.x * k, -1.0, 1.0), clampf(c.y - c.x * k, -1.0, 1.0))


## (bancs) commande simplifiée imposée [braquage, avance] ; INF : clavier et joystick.
var commande_banc: Vector2 = Vector2.INF


func _conduire(dt: float) -> void:
	var lv: Vector2 = _commandes()
	vg = move_toward(vg, lv.x * V_MAX, ACC * dt)
	vd = move_toward(vd, lv.y * V_MAX, ACC * dt)
	_avancer(dt)
	var sk: SkieurJoueur = _skieur()
	if sk != null:
		var racine: Node3D = e["noeud"]
		sk.global_position = racine.global_transform * (oeil() - Vector3(0.0, 1.6, 0.0))
		sk.velocity = Vector3.ZERO
	var cs: CommandesSkieur = main.get("commandes_skieur")
	if cs != null:
		cs.set_info("DAMEUSE  %d km/h · pente %d° · lame %s · fraise %s%s%s" % [roundi(absf(vitesse) * 3.6),
			roundi(absf(pente_long)), "↑" if lame_levee else "↓", "↑" if fraise_levee else "↓",
			" · TREUIL" if bool(e["treuil"]) else "", " · PATINE" if patine else ""])


## Avance d'un pas : chenilles → vitesse et lacet, limite de pente, câble, puis pose sur le relief.
func _avancer(dt: float) -> void:
	var v: float = (vg + vd) * 0.5
	var w: float = clampf(-(vg - vd) / VOIE, -W_MAX, W_MAX)
	# pente dans le sens de la marche : au-delà de la limite, les chenilles patinent
	var lim: float = PENTE_TREUIL if bool(e["treuil"]) else PENTE_LIBRE
	var montee: float = pente_long * signf(v)
	var f: float = clampf((lim - montee) / RAMPE, 0.0, 1.0)
	patine = f < 0.999 and absf(v) > 0.05
	v *= f
	var fwd: Vector3 = Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var p2: Vector3 = _pos + fwd * v * dt
	if bool(e["treuil"]):
		var anc: Vector3 = e["ancre"]
		var d2: float = Vector2(p2.x - anc.x, p2.z - anc.z).length()
		if d2 > Dameuses.CABLE_MAX and d2 > Vector2(_pos.x - anc.x, _pos.z - anc.z).length():
			p2 = _pos                       # câble au bout
			v = 0.0
	vitesse = v
	_pos = p2
	_yaw = wrapf(_yaw + w * dt, -PI, PI)
	_poser(dt)
	(e["son"] as AudioStreamPlayer3D).pitch_scale = clampf(0.85 + 0.45 * absf(vitesse) / V_MAX + (0.15 if patine else 0.0), 0.8, 1.4)


## Pose sur le relief : plan des 6 points de contact (moindres carrés), relevé du plus grand enfoncement.
func _poser(dt: float) -> void:
	var dm: Dameuses = _dm()
	var droite_h: Vector3 = Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var arriere_h: Vector3 = Vector3(sin(_yaw), 0.0, cos(_yaw))
	var hs: Array = []
	var sh: float = 0.0
	var sxh: float = 0.0
	var szh: float = 0.0
	var sxx: float = 0.0
	var szz: float = 0.0
	for x in [-Dameuses.CH_X, Dameuses.CH_X]:
		for z in CONTACTS:
			var q: Vector3 = _pos + droite_h * float(x) + arriere_h * float(z)
			var h: float = dm._h(Vector2(q.x, q.z))
			hs.append([float(x), float(z), h])
			sh += h
			sxh += float(x) * h
			szh += float(z) * h
			sxx += float(x) * float(x)
			szz += float(z) * float(z)
	var a: float = sh / 6.0
	var b: float = sxh / sxx                 # dh/dx (vers la droite)
	var c: float = szh / szz                 # dh/dz (vers l'arrière)
	var relev: float = 0.0
	for r in hs:
		relev = maxf(relev, float(r[2]) - (a + b * float(r[0]) + c * float(r[1])))
	a += relev
	var ax: Vector3 = (droite_h + Vector3.UP * b).normalized()
	var az: Vector3 = (arriere_h + Vector3.UP * c).normalized()
	var ay: Vector3 = az.cross(ax).normalized()
	az = ax.cross(ay).normalized()
	_pos.y = a
	pente_long = rad_to_deg(atan(-c))
	devers = rad_to_deg(atan(b))
	var racine: Node3D = e["noeud"]
	racine.global_transform = Transform3D(Basis(ax, ay, az), _pos)
	# (banc) tenue au sol, mesurée sur la pose réelle
	var pen: float = -INF
	var ecart: float = INF
	for r2 in hs:
		var pw: Vector3 = racine.global_transform * Vector3(float(r2[0]), 0.0, float(r2[1]))
		var hg: float = dm._h(Vector2(pw.x, pw.z))
		pen = maxf(pen, hg - pw.y)
		ecart = minf(ecart, pw.y - hg)
	penetration_max = pen
	ecart_min = ecart


func _maj_treuil(dt: float) -> void:
	if not bool(e["treuil"]):
		return
	var dm: Dameuses = _dm()
	var anc: Vector3 = e["ancre"]
	if Vector2(anc.x - _pos.x, anc.z - _pos.z).length() < 12.0:
		dm._lacher(e)
		_msg("Arrivé à l'ancrage : treuil décroché", 2.5)
		return
	var piv: Node3D = e["fleche"]
	if piv.global_position.distance_to(anc) > 0.5:
		piv.look_at(anc, Vector3.UP)
	_t_cable -= dt
	if _t_cable <= 0.0:
		_t_cable = 0.08
		dm._tendre(e)


# --- caméra -------------------------------------------------------------------------------------------------------

func _camera() -> void:
	var sk: SkieurJoueur = _skieur()
	if sk == null:
		return
	if get_viewport().get_camera_3d() != _cam:
		_cam.make_current()
	var racine: Node3D = e["noeud"]
	if sk.premiere_personne != _pp_prec:
		_pp_prec = sk.premiere_personne
		if sk.premiere_personne:
			_yaw0 = sk.cam_yaw
			sk.cam_pitch = -0.12
		else:
			sk.cam_yaw = _yaw
			sk.cam_pitch = -0.35
		_regler_vitres()
	if sk.premiere_personne:
		var bl: Basis = Basis.from_euler(Vector3(clampf(sk.cam_pitch, -1.2, 1.0), sk.cam_yaw - _yaw0, 0.0))
		_cam.global_transform = Transform3D(racine.global_basis.orthonormalized() * bl, racine.global_transform * oeil())
		_cam.fov = 70.0
	else:
		var dist: float = clampf(sk.cam_dist * 3.0, 8.0, 45.0)
		var bo: Basis = Basis.from_euler(Vector3(clampf(sk.cam_pitch, -1.3, 0.2), sk.cam_yaw, 0.0))
		var cible: Vector3 = racine.global_position + Vector3(0.0, 2.0, 0.0)
		var p: Vector3 = cible + bo * Vector3(0.0, 0.0, dist)
		var dm: Dameuses = _dm()
		p.y = maxf(p.y, dm._h(Vector2(p.x, p.z)) + 1.5)
		_cam.global_position = p
		if p.distance_to(cible) > 0.5:
			_cam.look_at(cible, Vector3.UP)
		_cam.fov = 60.0


# --- trace damée --------------------------------------------------------------------------------------------------

func _maj_trace(dt: float) -> void:
	var travail: bool = _fraise_h < 0.15 and absf(vitesse) > 0.2
	if not travail:
		_bord_prec = []
		return
	_d_trace += absf(vitesse) * dt
	var racine: Node3D = e["noeud"]
	var dm: Dameuses = _dm()
	var bord: Array = []
	for x in [-2.1, 2.1]:
		var p: Vector3 = racine.global_transform * Vector3(x, 0.0, 4.0)
		p.y = dm._h(Vector2(p.x, p.z)) + 0.05
		bord.append(p)
	if _bord_prec.is_empty():
		_bord_prec = bord
		_d_trace = 0.0
		return
	if _d_trace < TRACE_PAS:
		return
	_quads.append([_bord_prec[0], _bord_prec[1], bord[0], bord[1]])
	if _quads.size() > TRACE_MAX:
		_quads.pop_front()
	_bord_prec = bord
	_d_trace = 0.0
	_reconstruire_trace()


func _reconstruire_trace() -> void:
	if _trace == null:
		_trace = MeshInstance3D.new()
		_trace.name = "TraceDamee"
		_trace.top_level = true
		_trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trace.layers = 1 | Cabin.LAYER_VOIE
		add_child(_trace)
		_mat_trace = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled;
void fragment() {
	// velours de la fraise : sillons fins dans le sens de la marche (UV.x : travers, 0..1 sur 4,2 m)
	float r = 0.5 + 0.5 * sin(UV.x * 4.2 / 0.11 * 6.2832);
	float bord = smoothstep(0.0, 0.03, UV.x) * smoothstep(1.0, 0.97, UV.x);
	ALBEDO = vec3(0.86, 0.89, 0.93) * mix(0.86, 1.0, r);
	ROUGHNESS = 0.85;
	NORMAL_MAP = vec3(0.5 + 0.35 * cos(UV.x * 4.2 / 0.11 * 6.2832) * bord, 0.5, 1.0);
}
"""
		_mat_trace.shader = sh
	var o: Vector3 = (_quads[_quads.size() - 1][0] as Vector3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for qd in _quads:
		var a0: Vector3 = qd[0]
		var b0: Vector3 = qd[1]
		var a1: Vector3 = qd[2]
		var b1: Vector3 = qd[3]
		var n: Vector3 = (a1 - a0).cross(b0 - a0).normalized()
		if n.y < 0.0:
			n = -n
		var tg: Vector3 = (b0 - a0).normalized()
		st.set_normal(n)
		st.set_tangent(Plane(tg, 1.0))
		for pv in [[a0, Vector2(0, 0)], [b0, Vector2(1, 0)], [a1, Vector2(0, 1)], [b0, Vector2(1, 0)], [b1, Vector2(1, 1)], [a1, Vector2(0, 1)]]:
			st.set_uv(pv[1])
			st.add_vertex((pv[0] as Vector3) - o)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _mat_trace)
	_trace.mesh = m
	_trace.global_transform = Transform3D(Basis.IDENTITY, o)


func n_trace() -> int:
	return _quads.size()


# --- boutons tactiles (colonne de CommandesSkieur) ---------------------------------------------------------------

func _maj_boutons(delta: float) -> void:
	_t_ui -= delta
	if _t_ui > 0.0:
		return
	_t_ui = 0.25
	var cs: CommandesSkieur = main.get("commandes_skieur") if main != null else null
	if cs == null or cs._col == null:
		return
	if _b_monter == null:
		_b_monter = cs._bouton("DAMEUSE", "Monter dans la dameuse toute proche, ou en descendre (touche E)", "E")
		_b_monter.visible = false
		_b_monter.pressed.connect(func() -> void:
			if a_bord:
				descendre()
			else:
				monter())
		cs._col.add_child(_b_monter)
		for d in [["LAME", "Monter ou baisser la lame avant (touche L)", "L", "lame"],
				["FRAISE", "Monter ou baisser la fraise arrière (touche F)", "F", "fraise"],
				["TREUIL", "Accrocher le treuil à l'ancrage le plus proche en amont, ou le décrocher (touche T)", "T", "treuil"],
				["GYROPHARE", "Gyrophare (touche G)", "G", "gyro"],
				["PHARES", "Phares (touche H)", "H", "phares"]]:
			var b: Button = cs._bouton(d[0], d[1], d[2])
			b.visible = false
			var nom: String = d[3]
			b.pressed.connect(func() -> void: commande(nom))
			cs._col.add_child(b)
			_b_outils.append(b)
	var proche: bool = a_bord or peut_monter()
	if _b_monter.visible != proche:
		_b_monter.visible = proche
	cs.libeller(_b_monter, "DESCENDRE" if a_bord else "DAMEUSE")
	for b2 in _b_outils:
		if (b2 as Button).visible != a_bord:
			(b2 as Button).visible = a_bord
	if a_bord:
		for b3 in [cs._b_ski, cs._b_courir]:
			if b3 != null and (b3 as Button).visible:
				(b3 as Button).visible = false
				if not b3 in _caches:
					_caches.append(b3)
