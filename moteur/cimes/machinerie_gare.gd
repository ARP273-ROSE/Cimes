extends Node3D
## Machinerie d'une gare bâtie en édifice (pièces « poulie » et « contrepoids », edifices_domaine.gd) : des roues, des
## arbres et des contrepoids liés à une remontée de la station par sa clé. Rien ici n'est propre à un lieu : la place,
## le rayon, l'axe, le rapport et la ligne de chaque organe viennent des données de la station.
##   poulie       c (centre), axe [x, y, z], r (rayon dessiné, m), r_cable (rayon d'enroulement, défaut r), rapport
##                (tours de l'organe par tour de la poulie d'enroulement, signé : réducteur, sens), l (épaisseur d'une
##                roue, longueur d'un arbre), style (roue, disque, arbre, fenetres, trous, nervures), m, ligne (clé de la remontée), cote (−1, 1 :
##                côté, en x du repère de la LIGNE, du brin de référence).
##                Vitesse angulaire autour de `axe` (règle de la main droite) : ω = rapport · v / r_cable, v vitesse du
##                brin de référence vers l'amont (vitesse_cable(cote) de la ligne, > 0 quand la cabine de cette voie
##                monte) : à la jante d'une poulie de rapport ± 1, r_cable · |ω| = |v|.
##   contrepoids  c (centre de la base, au repos), r, h, m, ligne, brin (porteur, tracteur), cote (voie du porteur),
##                gain (m de course par m de câble : mouflage, signé), course [bas, haut] (butées, m depuis le repos),
##                haut (hauteur du point d'où pend son câble). Course = gain · longueur de câble que la ligne appelle
##                (LigneRemontee.appel_cable) : calculée par la ligne, pas animée.
## Intégré à pas de temps variable (angle += ω · dt) ; rien n'est calculé à plus de PORTEE m de la caméra.

const F: GDScript = preload("res://cimes/formes.gd")
const PORTEE: float = 400.0
const BRINS: Array = ["porteur", "tracteur"]
const STYLES: Array = ["roue", "disque", "arbre", "fenetres", "trous", "nervures"]
const COTES_ROUE: int = 48

var main: Node = null
var _mats: Dictionary = {}
var _roues: Array = []           # [nœud, clé, ω par m/s de câble (rad/m), base au repos, angle, r_cable, rapport, côté]
var _poids: Array = []           # [nœud, clé, brin, gain, bas, haut, repos, câble (nœud), hauteur du haut, h, côté]
var _lignes: Dictionary = {}     # clé → LigneRemontee (absente : pas encore trouvée)
var _t_lignes: float = 0.0
var _t_trace: float = 0.0
var trace: bool = false


static func _nombre(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


static func _cle(v: Variant) -> String:
	if not (v is String) or (v as String).length() > 80 or (v as String).is_empty():
		return ""
	for ch in (v as String):
		if not (ch in "abcdefghijklmnopqrstuvwxyz0123456789_"):
			return ""
	return v


## Pièce « poulie » contrôlée : [c, axe, r, r_cable, rapport, l, style, clé, côté] ou null.
static func lire_poulie(p: Dictionary, c: Vector3) -> Variant:
	var cle: String = _cle(p.get("ligne"))
	if cle == "" or not _nombre(p.get("r"), 0.03, 6.0):
		return null
	var axe: Vector3 = Vector3.UP
	var a: Variant = p.get("axe")
	if a is Array and (a as Array).size() == 3 and _nombre(a[0], -1.0, 1.0) and _nombre(a[1], -1.0, 1.0) and _nombre(a[2], -1.0, 1.0):
		axe = Vector3(float(a[0]), float(a[1]), float(a[2]))
	if axe.length() < 0.5:
		return null
	var r: float = p["r"]
	var rc: float = float(p["r_cable"]) if _nombre(p.get("r_cable"), 0.1, 6.0) else maxf(r, 0.1)
	var k: float = float(p["rapport"]) if _nombre(p.get("rapport"), -400.0, 400.0) else 1.0
	var style: String = String(p["style"]) if p.get("style") is String and String(p["style"]) in STYLES else "roue"
	var l: float = float(p["l"]) if _nombre(p.get("l"), 0.02, 12.0) else (0.22 if style != "arbre" else 1.0)
	var cote: float = signf(float(p["cote"])) if _nombre(p.get("cote"), -1.0, 1.0) else 0.0
	return [c, axe.normalized(), r, rc, k, l, style, cle, cote]


## Pièce « contrepoids » contrôlée : [c, r, h, clé, brin, gain, bas, haut, hauteur du point de suspension, côté] ou null.
static func lire_contrepoids(p: Dictionary, c: Vector3) -> Variant:
	var cle: String = _cle(p.get("ligne"))
	if cle == "" or not _nombre(p.get("r"), 0.2, 6.0) or not _nombre(p.get("h"), 0.2, 12.0) \
			or not (p.get("brin") is String) or not (String(p["brin"]) in BRINS):
		return null
	var bas: float = -2.0
	var haut: float = 2.0
	var co: Variant = p.get("course")
	if co is Array and (co as Array).size() == 2 and _nombre(co[0], -60.0, 0.0) and _nombre(co[1], 0.0, 60.0):
		bas = co[0]
		haut = co[1]
	var gain: float = float(p["gain"]) if _nombre(p.get("gain"), -8.0, 8.0) else 1.0
	var y_haut: float = float(p["haut"]) if _nombre(p.get("haut"), -400.0, 400.0) else c.y + float(p["h"]) + haut + 2.0
	var cote: float = signf(float(p["cote"])) if _nombre(p.get("cote"), -1.0, 1.0) else 0.0
	return [c, float(p["r"]), float(p["h"]), cle, String(p["brin"]), gain, bas, haut, y_haut, cote]


func preparer(p_main: Node, mats: Dictionary) -> void:
	main = p_main
	_mats = mats.duplicate()
	_mats["mach_repere"] = F.matiere(Color(0.93, 0.93, 0.90), 0.6)
	_mats["mach_cable"] = F.matiere(Color(0.20, 0.20, 0.21), 0.5, 0.6)
	_mats["mach_acier"] = F.matiere(Color(0.30, 0.31, 0.33), 0.45, 0.7)
	trace = "--trace-machinerie" in OS.get_cmdline_user_args()


func _poser(s: Dictionary, x: Transform3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE
	mi.mesh = F.maillage(s, _mats)
	mi.transform = x
	mi.visibility_range_end = 1500.0
	add_child(mi)
	return mi


## Repère dont l'axe y est `axe`.
static func _repere(c: Vector3, axe: Vector3) -> Transform3D:
	var u: Vector3 = axe.cross(Vector3.RIGHT if absf(axe.x) < 0.9 else Vector3.FORWARD).normalized()
	return Transform3D(Basis(u, axe, u.cross(axe)), c)


func ajouter_poulie(e: Array, m: String) -> void:
	var r: float = e[2]
	var l: float = e[5]
	var s: Dictionary = {}
	var id: Transform3D = Transform3D.IDENTITY
	match String(e[6]):
		"roue":
			# jante, six rayons, moyeu ; un rayon clair : le tour se compte à l'œil
			var ep: float = l * 0.5
			var rj: float = maxf(r * 0.10, 0.06)
			F.cylindre(F.surf(s, m), id, r, r, -ep, ep, 36, 0)
			var ri: float = r - rj
			for k in range(36):
				var d0: Vector3 = Vector3(cos(TAU * k / 36.0), 0.0, sin(TAU * k / 36.0))
				var d1: Vector3 = Vector3(cos(TAU * (k + 1) / 36.0), 0.0, sin(TAU * (k + 1) / 36.0))
				var bas: Vector3 = Vector3(0.0, -ep, 0.0)
				var haut: Vector3 = Vector3(0.0, ep, 0.0)
				F.quad_vers(F.surf(s, m), d0 * ri + bas, d1 * ri + bas, d1 * ri + haut, d0 * ri + haut, -(d0 + d1))
				F.quad_vers(F.surf(s, m), d0 * ri + haut, d1 * ri + haut, d1 * r + haut, d0 * r + haut, Vector3.UP)
				F.quad_vers(F.surf(s, m), d0 * ri + bas, d1 * ri + bas, d1 * r + bas, d0 * r + bas, Vector3.DOWN)
			for k in range(6):
				var xr: Transform3D = Transform3D(Basis(Vector3.UP, TAU * k / 6.0), Vector3.ZERO)
				F.boite(F.surf(s, "mach_repere" if k == 0 else m), Vector3(r * 0.12, -ep * 0.55, -rj * 0.6), Vector3(r - rj + 0.01, ep * 0.55, rj * 0.6), xr)
			F.cylindre(F.surf(s, m), id, r * 0.16, r * 0.16, -ep * 1.5, ep * 1.5, 20)
		"fenetres", "trous", "nervures":
			_roue_pleine(s, m, r, l, String(e[6]))
		"disque":
			F.cylindre(F.surf(s, m), id, r, r, -l * 0.5, l * 0.5, 32)
			F.boite(F.surf(s, "mach_repere"), Vector3(r * 0.25, -l * 0.5 - 0.004, -r * 0.07), Vector3(r * 0.96, l * 0.5 + 0.004, r * 0.07))
			for k in range(1, 6):
				var xb: Transform3D = Transform3D(Basis(Vector3.UP, TAU * k / 6.0), Vector3.ZERO)
				F.boite(F.surf(s, "mach_acier"), Vector3(r * 0.62, -l * 0.5 - 0.02, -r * 0.05), Vector3(r * 0.72, l * 0.5 + 0.02, r * 0.05), xb)
		_:
			# arbre : sa clavette claire le long de la génératrice
			F.cylindre(F.surf(s, m), id, r, r, -l * 0.5, l * 0.5, 16)
			F.boite(F.surf(s, "mach_repere"), Vector3(r * 0.80, -l * 0.42, -r * 0.22), Vector3(r * 1.08, l * 0.42, r * 0.22))
	var x0: Transform3D = _repere(e[0], e[1])
	var mi: MeshInstance3D = _poser(s, x0)
	_roues.append([mi, String(e[7]), float(e[4]) / float(e[3]), x0.basis, 0.0, float(e[3]), float(e[4]), float(e[8])])


## Roue en tôle à deux gorges (une par câble tracteur), voile plein percé, d'après photos de salles des machines :
##   fenetres  huit fenêtres en trapèze ; trous  huit trous ronds ; nervures  six grands trous ronds, une nervure entre eux.
## r : fond des gorges ; l : largeur de la jante.
func _roue_pleine(s: Dictionary, m: String, r: float, l: float, style: String) -> void:
	var sm: Object = F.surf(s, m)
	var id: Transform3D = Transform3D.IDENTITY
	# jante : joues, gorges à ±0,35 l, cordon entre elles
	var prof: Array = [[-0.50, 0.035], [-0.42, 0.035], [-0.35, 0.0], [-0.27, 0.022], [0.27, 0.022], [0.35, 0.0], [0.42, 0.035], [0.50, 0.035]]
	if l < 0.20:                                       # roue étroite : une seule gorge
		prof = [[-0.50, 0.035], [-0.34, 0.035], [-0.15, 0.0], [0.15, 0.0], [0.34, 0.035], [0.50, 0.035]]
	for k in range(prof.size() - 1):
		var fond: bool = absf(float(prof[k][1]) + float(prof[k + 1][1])) < 0.001 or l >= 0.20 and absf(absf(float(prof[k][0]) + float(prof[k + 1][0])) * 0.5 - 0.35) < 0.06
		F.cylindre(F.surf(s, "mach_acier" if fond else m), id, r + float(prof[k][1]), r + float(prof[k + 1][1]), float(prof[k][0]) * l, float(prof[k + 1][0]) * l, COTES_ROUE, 0)
	var ri: float = r - maxf(r * 0.07, 0.06)
	var ep: float = l * 0.10
	for k in range(COTES_ROUE):
		var d0: Vector3 = Vector3(cos(TAU * k / COTES_ROUE), 0.0, sin(TAU * k / COTES_ROUE))
		var d1: Vector3 = Vector3(cos(TAU * (k + 1) / COTES_ROUE), 0.0, sin(TAU * (k + 1) / COTES_ROUE))
		for sy in [-1.0, 1.0]:
			var hb: Vector3 = Vector3(0, sy * l * 0.5, 0)
			F.quad_vers(sm, d0 * ri + hb, d1 * ri + hb, d1 * (r + 0.035) + hb, d0 * (r + 0.035) + hb, Vector3(0, sy, 0))
			F.quad_vers(sm, d0 * ri + hb, d1 * ri + hb, d1 * ri + Vector3(0, sy * ep, 0), d0 * ri + Vector3(0, sy * ep, 0), -(d0 + d1))
	# voile : une part par ouverture, coupée en deux dans l'axe de l'ouverture (chaque moitié n'a qu'une échancrure)
	var n: int = 6 if style == "nervures" else 8
	for k in range(n):
		var a: float = TAU * k / n
		var trou: PackedVector2Array = PackedVector2Array()
		if style == "fenetres":
			for q in [Vector2(0.34, -0.055), Vector2(0.72, -0.15), Vector2(0.76, -0.13), Vector2(0.77, 0.0), Vector2(0.76, 0.13), Vector2(0.72, 0.15), Vector2(0.34, 0.055), Vector2(0.31, 0.0)]:
				trou.append((q * r).rotated(a))
		else:
			var rt: float = r * (0.19 if n == 6 else 0.135)
			var c0: Vector2 = Vector2(r * (0.60 if n == 6 else 0.68), 0.0).rotated(a)
			for j in range(20):
				trou.append(c0 + Vector2(rt, 0.0).rotated(TAU * j / 20.0))
		for dm in [-1.0, 1.0]:
			var part: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
			var pas: int = COTES_ROUE / n / 2
			for i in range(pas + 1):
				part.append(Vector2(ri + 0.004, 0.0).rotated(a + dm * PI / n * float(i) / pas))
			for reste in Geometry2D.clip_polygons(part, trou):
				var ix: PackedInt32Array = Geometry2D.triangulate_polygon(reste)
				for t in range(0, ix.size(), 3):
					for sy2 in [-1.0, 1.0]:
						F.tri_vers(sm, _v(reste[ix[t]], sy2 * ep), _v(reste[ix[t + 1]], sy2 * ep), _v(reste[ix[t + 2]], sy2 * ep), Vector3(0, sy2, 0))
		var cen: Vector2 = Vector2.ZERO
		for q2 in trou:
			cen += q2 / float(trou.size())
		for j2 in range(trou.size()):                      # chant de l'ouverture
			var p0: Vector2 = trou[j2]
			var p1: Vector2 = trou[(j2 + 1) % trou.size()]
			F.quad_vers(F.surf(s, "mach_acier" if style == "nervures" else m), _v(p0, -ep), _v(p1, -ep), _v(p1, ep), _v(p0, ep), _v(cen - (p0 + p1) * 0.5, 0.0))
		if style == "nervures":
			for sy3 in [-1.0, 1.0]:
				var xn: Transform3D = Transform3D(Basis(Vector3.UP, a + PI / n), Vector3.ZERO)
				F.boite(sm, Vector3(r * 0.18, sy3 * (ep + l * 0.11) - l * 0.11, -0.018), Vector3(ri, sy3 * (ep + l * 0.11) + l * 0.11, 0.018), xn)
	# moyeu, boulons, bout d'arbre ; un repère clair sur la jante : le tour se compte à l'œil
	F.cylindre(sm, id, r * 0.17, r * 0.17, -l * 0.62, l * 0.62, 24)
	F.cylindre(F.surf(s, "mach_acier"), id, r * 0.075, r * 0.075, -l * 0.95, l * 0.95, 16)
	for kb in range(8):
		var vb: Vector2 = Vector2(r * 0.13, 0.0).rotated(TAU * kb / 8.0)
		F.cylindre(F.surf(s, "mach_acier"), Transform3D(Basis.IDENTITY, _v(vb, 0.0)), 0.018, 0.018, -l * 0.66, l * 0.66, 6)
	F.boite(F.surf(s, "mach_repere"), Vector3(ri + 0.01, -l * 0.5 - 0.003, -0.05), Vector3(r + 0.01, l * 0.5 + 0.003, 0.05))


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func ajouter_contrepoids(e: Array, m: String) -> void:
	var r: float = e[1]
	var h: float = e[2]
	var s: Dictionary = {}
	var id: Transform3D = Transform3D.IDENTITY
	F.cylindre(F.surf(s, m), id, r, r, 0.0, h, 32)
	# chape et axe de suspension, quatre patins de guidage
	F.boite(F.surf(s, "mach_acier"), Vector3(-0.25, h, -0.12), Vector3(0.25, h + 0.55, 0.12))
	for k in range(4):
		var xg: Transform3D = Transform3D(Basis(Vector3.UP, TAU * (k + 0.5) / 4.0), Vector3.ZERO)
		F.boite(F.surf(s, "mach_acier"), Vector3(r - 0.02, h * 0.15, -0.12), Vector3(r + 0.16, h * 0.85, 0.12), xg)
	var mi: MeshInstance3D = _poser(s, Transform3D(Basis.IDENTITY, e[0]))
	var sc: Dictionary = {}
	F.cylindre(F.surf(sc, "mach_cable"), id, 0.035, 0.035, 0.0, 1.0, 8, 0)
	var cable: MeshInstance3D = _poser(sc, Transform3D(Basis.IDENTITY, e[0]))
	_poids.append([mi, String(e[3]), String(e[4]), float(e[5]), float(e[6]), float(e[7]), e[0], cable, float(e[8]), h, float(e[9])])
	_placer_poids(_poids[_poids.size() - 1], 0.0)


func _placer_poids(e: Array, course: float) -> void:
	var c: Vector3 = e[6]
	var y: float = c.y + clampf(course, float(e[4]), float(e[5]))
	(e[0] as Node3D).position = Vector3(c.x, y, c.z)
	var haut: float = y + float(e[9]) + 0.55
	var cable: Node3D = e[7]
	cable.position = Vector3(c.x, haut, c.z)
	cable.scale = Vector3(1.0, maxf(float(e[8]) - haut, 0.01), 1.0)


func _ligne(cle: String) -> Object:
	var lg: Variant = _lignes.get(cle)
	return lg if lg != null and is_instance_valid(lg) else null


func _chercher_lignes() -> void:
	var rem: Variant = main.get("remontees") if main != null else null
	if rem == null or not (rem as Object).has_method("ligne_par_id"):
		return
	for e in _roues + _poids:
		var cle: String = e[1]
		if _ligne(cle) == null:
			var lg: Variant = (rem as Object).call("ligne_par_id", cle)
			if lg != null and (lg as Object).has_method("vitesse_cable"):
				_lignes[cle] = lg


## État des organes (bancs) : [{cle, v, r_cable, rapport, omega, angle}], [{cle, brin, appel, course}].
func etat() -> Array:
	var ro: Array = []
	for e in _roues:
		var lg: Object = _ligne(e[1])
		var v: float = float(lg.call("vitesse_cable", e[7])) if lg != null else 0.0
		ro.append({"cle": e[1], "cote": e[7], "v": v, "r_cable": e[5], "rapport": e[6], "omega": float(e[2]) * v, "angle": e[4]})
	var po: Array = []
	for e in _poids:
		var lg2: Object = _ligne(e[1])
		var ap: float = float(lg2.call("appel_cable", e[2], e[10])) if lg2 != null and lg2.has_method("appel_cable") else 0.0
		po.append({"cle": e[1], "brin": e[2], "cote": e[10], "appel": ap, "course": clampf(float(e[3]) * ap, float(e[4]), float(e[5]))})
	return [ro, po]


func _process(delta: float) -> void:
	if _roues.is_empty() and _poids.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and cam.global_position.distance_to(global_position) > PORTEE and not trace:
		return
	_t_lignes -= delta
	if _t_lignes <= 0.0:
		_t_lignes = 2.0
		_chercher_lignes()
	for e in _roues:
		var lg: Object = _ligne(e[1])
		var v: float = float(lg.call("vitesse_cable", e[7])) if lg != null else 0.0
		if v == 0.0:
			continue
		e[4] = fposmod(float(e[4]) + float(e[2]) * v * delta, TAU)
		(e[0] as Node3D).basis = (e[3] as Basis) * Basis(Vector3.UP, float(e[4]))
	for e in _poids:
		var lg2: Object = _ligne(e[1])
		if lg2 != null and lg2.has_method("appel_cable"):
			_placer_poids(e, float(e[3]) * float(lg2.call("appel_cable", e[2], e[10])))
	if trace:
		_t_trace -= delta
		if _t_trace <= 0.0:
			_t_trace = 5.0
			print("CIMES_MACHINERIE ", name, " ", JSON.stringify(etat()))
