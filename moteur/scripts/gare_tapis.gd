extends RefCounted
## Gares de télécabine débrayable d'avant les convoyeurs à pneus (Perdrix 1974 ; réglage de ligne « trainage ») : en ligne
## droite, le dessous de la cabine appuie sur des tapis roulants ; dans le contour, elle roule par gravité sur un second
## rail par ses deux ergots, un pneu la reprend ; le ralentisseur est une rampe qui monte, doublée d'une chaîne
## anti-retour ; le lanceur est la même rampe qui descend — sa chaîne n'a jamais servi, elle ne tourne pas.
##   {"convoyage": 0.6, "contour": 1.0, "bas_lanceur": 2.9 (m/s, mesurés : fiche et texte d'époque),
##    "aval" / "amont": {"montee": [longueurs des tapis, du nez vers le fond], "descente": [...], "massif": "moteur" | "contrepoids"}}
## Hauteur de la rampe : celle que la gravité demande de « convoyage » à « bas_lanceur », sans frottement (calculée).
## Longueurs d'après les plans d'époque, l'écart des deux voies pour échelle ; autres cotes ESTIMÉES sur photos.

const G: float = 9.81
const X_PLAT: float = 1.5              # m de plat au nez : la crémaillère y ouvre ou ferme les pinces
const X_RAMPE: float = 10.0            # haut de la rampe, compté du nez
const X_TAPIS: float = 10.6            # début des tapis
const JEU: float = 0.45                # entre deux tapis bout à bout
const PAS: float = 0.36                # pas des blocs de caoutchouc
const R_TAMBOUR: float = 0.11
const DESSOUS_CAISSE: float = 0.10 + 2.17        # sous le bas de la suspente (Cabine1974 : repère de la caisse, bas du profil)
const X_RAIL: float = 0.22             # galets de la pince (Cabine1974.pince)
const X_ERGOT: float = 0.43            # ergots : second rail, dans le contour
## Tapis et quais au-dessus du béton de la halle (photo : les blocs dépassent de leurs longerons, le caoutchouc du quai
## affleure le tapis, le reste du sol est plus bas) ; hauteur ESTIMÉE, sous le pas que le skieur franchit.
const RELEVE: float = 0.24
const L_RAMPE_QUAI: float = 1.7        # m, plan incliné à chaque bout d'un quai
const FIN_QUAI: float = 2.0            # m : le quai s'arrête avant l'axe de la poulie, la porte de la halle est derrière
const T_CHAINE: float = 8.0            # s de marche de la chaîne après chaque débrayage (texte d'époque)

var lg: LigneRemontee
var v_tapis: float = 0.6
var v_contour: float = 1.0
var v_bas: float = 2.9
var rampe: float = 0.4
var _rubans: Array = []                # [MultiMeshInstance3D, repère, longueur, pas, rayon, n, d, aval, "tapis" | "chaine"]
var _t_chaine: Array = [0.0, 0.0]      # [aval, amont]


func _init(l: LigneRemontee, f: Dictionary) -> void:
	lg = l
	v_tapis = f.get("convoyage", 0.6)
	v_contour = f.get("contour", 1.0)
	v_bas = f.get("bas_lanceur", 2.9)
	rampe = (v_bas * v_bas - v_tapis * v_tapis) / (2.0 * G)


func fiche(aval: bool) -> Dictionary:
	return (lg.reglage("trainage", {}) as Dictionary).get("aval" if aval else "amont", {})


# --- marche -------------------------------------------------------------------------------------------------------

## Hauteur du rail au-dessus du câble, à u mètres du nez.
func hauteur(u: float) -> float:
	return rampe * smoothstep(X_PLAT, X_RAMPE, u)


func pente(u: float) -> float:
	var t: float = clampf((u - X_PLAT) / (X_RAMPE - X_PLAT), 0.0, 1.0)
	return rampe * 6.0 * t * (1.0 - t) / (X_RAMPE - X_PLAT)


## Vitesse à l'abscisse x d'une gare de longueur l. À l'arrivée, l'élan se perd dans la montée (v² = V² − 2 g h) ; s'il ne
## suffit pas, la chaîne finit la rampe à la vitesse des tapis. Au départ, la descente rend « bas_lanceur », puis le
## petit câble du bout du lanceur met la cabine à la vitesse du câble.
func vitesse(x: float, l: float, V: float) -> float:
	var u: float = minf(x, l - x)
	if u >= X_RAMPE:
		if u > lg.l_gare:
			return lerpf(v_tapis, v_contour, smoothstep(lg.l_gare, lg.l_gare + 1.2, u))
		if x < l * 0.5:
			var v_haut: float = sqrt(maxf(V * V - 2.0 * G * rampe, v_tapis * v_tapis))
			return lerpf(v_haut, v_tapis, smoothstep(X_RAMPE, X_TAPIS + 2.0, u))
		return v_tapis
	if x < l * 0.5:
		return sqrt(maxf(V * V - 2.0 * G * hauteur(u), v_tapis * v_tapis))
	var v: float = sqrt(v_tapis * v_tapis + 2.0 * G * (rampe - hauteur(u)))
	return lerpf(V, v, smoothstep(0.0, X_PLAT, u))


func sur_tapis(x: float, l: float) -> bool:
	var u: float = minf(x, l - x)
	return u >= X_TAPIS and u <= lg.l_gare


# --- quais --------------------------------------------------------------------------------------------------------

## Dessus du quai au-dessus du sol de la gare : 12 cm au-dessus du dessous des cabines, comme les autres quais bas.
func y_quai() -> float:
	return lg.h_rail_gare() - (float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) + 2.35) + 0.20


func _bouts_quai() -> PackedFloat64Array:
	var a: float = X_TAPIS - 1.0
	var b: float = lg.l_gare - FIN_QUAI
	return PackedFloat64Array([a - L_RAMPE_QUAI, a, b, b + L_RAMPE_QUAI])


func _bords_quai(aval: bool) -> Vector2:
	var x0: float = lg.voie * 0.5 + LigneRemontee.QUAI_DEMI_CABINE + LigneRemontee.QUAI_JEU
	return Vector2(x0, maxf(float(GareFunitel.cotes(lg, aval)["W"]) - 0.06, x0 + 1.5))


## Hauteur du quai en un point (repère de la ligne), au-dessus de la hauteur où marchent les gens ; 0 hors des quais.
func hauteur_quai(aval: bool, p: Vector3) -> float:
	var x: Vector2 = _bords_quai(aval)
	var d: float = p.z if aval else -lg.longueur_h() - p.z
	var q: PackedFloat64Array = _bouts_quai()
	if absf(p.x) < x.x - 0.02 or absf(p.x) > x.y + 0.1 or d <= q[0] or d >= q[3]:
		return 0.0
	return (y_quai() - 0.05) * clampf(minf((d - q[0]) / (q[1] - q[0]), (q[3] - d) / (q[3] - q[2])), 0.0, 1.0)


## Un quai le long de chaque voie droite (plans d'époque), un plan incliné à chaque bout, cornière d'acier au bord.
func quais(g: Node3D, aval: bool, dessus: Material) -> void:
	var x: Vector2 = _bords_quai(aval)
	var q: PackedFloat64Array = _bouts_quai()
	var y: float = y_quai()
	var h: Array = [0.03, y, y, 0.03]
	var sol: SurfaceTool = SurfaceTool.new()
	var bord: SurfaceTool = SurfaceTool.new()
	sol.begin(Mesh.PRIMITIVE_TRIANGLES)
	bord.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: PackedVector3Array = PackedVector3Array()
	var L: float = lg.longueur_h()
	for sx in [-1.0, 1.0]:
		var pt: Callable = func(xa: float, k: int, dy: float) -> Vector3: return Vector3(sx * xa, dy, q[k] if aval else -L - q[k])
		for k in range(3):
			for z in [[sol, x.x + 0.10, x.y], [bord, x.x, x.x + 0.10]]:
				_quad(z[0], pt.call(z[1], k, h[k]), pt.call(z[1], k + 1, h[k + 1]), pt.call(z[2], k + 1, h[k + 1]), pt.call(z[2], k, h[k]), Vector3.UP)
			_quad(bord, pt.call(x.x, k, -0.02), pt.call(x.x, k + 1, -0.02), pt.call(x.x, k + 1, h[k + 1]), pt.call(x.x, k, h[k]), Vector3(-sx, 0, 0))
			for t in [[[x.x, k, h[k]], [x.x, k + 1, h[k + 1]], [x.y, k + 1, h[k + 1]]], [[x.x, k, h[k]], [x.y, k + 1, h[k + 1]], [x.y, k, h[k]]],
					[[x.x, k, 0.0], [x.x, k + 1, 0.0], [x.x, k + 1, h[k + 1]]], [[x.x, k, 0.0], [x.x, k + 1, h[k + 1]], [x.x, k, h[k]]]]:
				for v in t:
					faces.append(pt.call(v[0], v[1], v[2]))
	for z in [["Quai", sol, dessus], ["NezQuai", bord, RemonteeKit.mat("acier_noir")]]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = z[0]
		mi.mesh = MeshMerge.valider(z[1])
		mi.material_override = z[2]
		g.add_child(mi)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsQuai"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	cc.set_faces(faces)
	cc.backface_collision = true
	cs.shape = cc
	corps.add_child(cs)
	g.add_child(corps)


## Masse pleine entre les deux voies (machine, ou massif des contrepoids) : [taille, centre], repère de la ligne.
func massif(aval: bool) -> Array:
	var ax: Array = _axe(aval)
	var h: float = lg.H_CABLE_GARE
	if String(fiche(aval).get("massif", "")) == "moteur":
		var l: float = 1.32 * lg.voie
		return [Vector3(0.41 * lg.voie, h, l), (ax[0] as Vector3) + (ax[1] as Vector3) * l * 0.5 + Vector3(0, h * 0.5, 0)]
	return [Vector3(2.1, h, 3.1), (ax[0] as Vector3) + (ax[1] as Vector3) * (lg.rayon_poulie(aval) + 0.6) + Vector3(0, h * 0.5, 0)]


## Ce que le joueur ne traverse pas, en plus de la masse du milieu : tapis entre leurs longerons, pupitre, armoires,
## poteaux. [taille, centre], repère de la ligne.
func obstacles(aval: bool) -> Array:
	var o: Array = []
	var y0: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var sg: float = 1.0 if aval else -1.0
	var h: float = lg.h_rail_gare() - float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) - DESSOUS_CAISSE - 0.03
	for arrivee in [true, false]:
		var p: Vector3 = _lieu(aval, arrivee, X_TAPIS)[0]
		o.append([Vector3(0.95, h, lg.l_gare - X_TAPIS), Vector3(p.x, y0 + h * 0.5, p.z + sg * (lg.l_gare - X_TAPIS) * 0.5)])
	var f: Dictionary = fiche(aval)
	if f.has("pupitre"):
		var a: Array = _lieu(aval, false, f["pupitre"][0])
		var c: Vector3 = (a[0] as Vector3) + (a[1] as Vector3) * float(f["pupitre"][1])
		o.append([Vector3(0.9, 1.3, 1.8), Vector3(c.x, y0 + 0.65, c.z)])
		if aval:
			o.append([Vector3(0.45, 2.1, 2.2), Vector3(signf(lg._x_brin(true)) * 7.18, y0 + 1.05, 2.1)])
	return o


# --- dessin -------------------------------------------------------------------------------------------------------

func construire() -> void:
	_rubans.clear()
	for aval in [true, false]:
		var n: Node3D = Node3D.new()
		n.name = "Trainage" + ("Aval" if aval else "Amont")
		lg._enfant(n)
		_rails(n, aval)
		for arrivee in [true, false]:
			_tapis(n, aval, arrivee)
			_rampe(n, aval, arrivee)
			_cremailleres(n, aval, arrivee)
		_pneu(n, aval)
		if String(fiche(aval).get("massif", "")) == "moteur":
			_motrice(n, aval)
		elif fiche(aval).has("massif"):
			_contrepoids(n, aval)
		var f: Dictionary = fiche(aval)
		if f.has("pupitre"):
			_pupitre(n, aval, f["pupitre"])
		if f.has("panneau"):
			_panneau(n, aval, f["panneau"])
		if f.has("barre"):
			_barre(n, aval, f["barre"])
		if f.has("galets"):
			_galets(n, aval, f["galets"])
		if f.has("poteaux"):
			_poteaux(n, aval, f["poteaux"])
		if aval and f.has("pupitre"):
			_armoires(n)
			_signaletique(n)
			GareGarage.nervures(n, Vector3(0, lg.terrain(0.0) + maxf(6.1, lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.7), 0), 7.5, 0.3, 31.4)
		if not aval:                                 # (néons : photos de la gare du haut ; nombre et places ESTIMÉS)
			for sx in [-1.0, 1.0]:
				for u in [7.0, 12.0, 17.0, 22.0]:
					GareGarage.neon(n, _axe(aval)[0] * Vector3(1, 1, 0) + Vector3(sx * 4.7, lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.02, -lg.longueur_h() - u))
		var garder: Array = []
		for r in _rubans:
			if bool(r[7]) == aval:
				garder.append(r[0])
		MeshMerge.merge(n, garder, "Trainage")


## Point du chemin des cabines à u mètres du nez, d'un côté ou de l'autre : [point, dehors, marche].
func _lieu(aval: bool, arrivee: bool, u: float) -> Array:
	var s: float = lg.s_gare(aval, u if arrivee else lg.longueur_zone(aval) - u)
	var t: Vector3 = (lg.point(s + 0.2)[0] as Vector3) - (lg.point(s - 0.2)[0] as Vector3)
	return [lg.point(s)[0], lg._dehors(s), t.normalized()]


func _rails(n: Node3D, aval: bool) -> void:
	const M: String = "jaune_rail_use"
	var s0: float = lg.s_gare(aval, 0.0)
	var l: float = lg.longueur_zone(aval)
	# rail des galets, en ligne droite ; rail des ergots, plus bas et plus dehors, dans le contour
	for z in [[0.4, lg.l_gare + 0.9, X_RAIL, -0.095, 0.10, 0.16], [l - lg.l_gare - 0.9, l - 0.4, X_RAIL, -0.095, 0.10, 0.16],
			[lg.l_gare - 0.9, l - lg.l_gare + 0.9, X_ERGOT, -0.20, 0.08, 0.14]]:
		var x: float = z[0]
		while x < float(z[1]) - 0.05:
			var x1: float = minf(x + 0.45, z[1])
			var d0: Vector3 = lg._dehors(s0 + x)
			var d1: Vector3 = lg._dehors(s0 + x1)
			RemonteeKit.poutre(n, (lg.point(s0 + x)[0] as Vector3) + d0 * float(z[2]) + Vector3(0, z[3], 0),
				(lg.point(s0 + x1)[0] as Vector3) + d1 * float(z[2]) + Vector3(0, z[3], 0), z[4], z[5], M)
			x = x1
	# suspentes en équerre : du rail vers le dehors, puis à la poutre du plafond ; écharpe une fois sur deux
	var y_haut: float = lg.terrain(0.0 if aval else lg.longueur_h()) + lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.12
	var k: int = 0
	var xs: float = 1.2
	while xs < l - 1.0:
		var o: Vector3 = lg._dehors(s0 + xs)
		var p: Vector3 = (lg.point(s0 + xs)[0] as Vector3) + o * (X_RAIL + 0.02) + Vector3(0, -0.12, 0)
		var q: Vector3 = p + o * 0.44
		var h: Vector3 = Vector3(q.x, y_haut, q.z)
		RemonteeKit.poutre(n, p, q, 0.10, 0.12, M)
		RemonteeKit.poutre(n, q - Vector3(0, 0.06, 0), h, 0.12, 0.12, M, o)
		if k % 2 == 0:
			RemonteeKit.poutre(n, h - Vector3(0, 0.10, 0), Vector3(p.x, y_haut, p.z) - o * 0.55 + Vector3(0, -0.02, 0), 0.10, 0.10, M)
		k += 1
		xs += 2.4
	# poutre de tête, au-dessus du dehors de la voie
	xs = 1.2
	while xs < l - 1.3:
		var xe: float = minf(xs + 0.8, l - 1.2)
		var a: Vector3 = (lg.point(s0 + xs)[0] as Vector3) + lg._dehors(s0 + xs) * (X_RAIL + 0.46)
		var b: Vector3 = (lg.point(s0 + xe)[0] as Vector3) + lg._dehors(s0 + xe) * (X_RAIL + 0.46)
		RemonteeKit.poutre(n, Vector3(a.x, y_haut, a.z), Vector3(b.x, y_haut, b.z), 0.14, 0.20, M)
		xs = xe


## Prisme en travers de la voie : profil (z, y) fermé, de x0 à x1.
static func _prisme(st: SurfaceTool, prof: PackedVector2Array, x0: float, x1: float) -> void:
	var c: int = prof.size()
	for i in range(c):
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[(i + 1) % c]
		var nr: Vector3 = Vector3(0, -(b.x - a.x), b.y - a.y).normalized()       # (profil décrit dans le sens z → y)
		_quad(st, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x), nr)
	for x in [x0, x1]:
		var sx: Vector3 = Vector3(signf(x - (x0 + x1) * 0.5), 0, 0)
		for i in range(1, c - 1):
			_tri(st, Vector3(x, prof[0].y, prof[0].x), Vector3(x, prof[i].y, prof[i].x), Vector3(x, prof[i + 1].y, prof[i + 1].x), sx)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, nr: Vector3) -> void:
	for v in ([a, c, b] if (b - a).cross(c - a).dot(nr) > 0.0 else [a, b, c]):
		st.set_normal(nr)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nr: Vector3) -> void:
	_tri(st, a, b, c, nr)
	_tri(st, a, c, d, nr)


static var _bloc: ArrayMesh = null
static var _crochet: ArrayMesh = null


## Bloc du tapis : deux coins de caoutchouc côte à côte sur leur barrette (dessus à y = 0).
static func _maillage_bloc() -> ArrayMesh:
	if _bloc == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-1.0, 1.0]:
			_prisme(st, PackedVector2Array([Vector2(-0.13, -0.10), Vector2(0.13, -0.10), Vector2(0.07, 0.0), Vector2(-0.09, 0.0)]), minf(sx * 0.03, sx * 0.24), maxf(sx * 0.03, sx * 0.24))
		_prisme(st, PackedVector2Array([Vector2(-0.16, -0.13), Vector2(0.16, -0.13), Vector2(0.16, -0.10), Vector2(-0.16, -0.10)]), -0.29, 0.29)
		var m: ArrayMesh = st.commit()
		m.surface_set_material(0, RemonteeKit.mat("gris_noir"))
		_bloc = m
	return _bloc


static func _maillage_crochet() -> ArrayMesh:
	if _crochet == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_prisme(st, PackedVector2Array([Vector2(-0.05, -0.04), Vector2(0.03, -0.04), Vector2(0.09, 0.09), Vector2(0.05, 0.09)]), -0.03, 0.03)
		_prisme(st, PackedVector2Array([Vector2(-0.22, -0.05), Vector2(0.22, -0.05), Vector2(0.22, -0.02), Vector2(-0.22, -0.02)]), -0.02, 0.02)
		var m: ArrayMesh = st.commit()
		m.surface_set_material(0, RemonteeKit.mat("acier_noir"))
		_crochet = m
	return _crochet


## Ruban sans fin de a à b (dessus), dans le sens de la marche : les pièces du brin du dessus, celles qui tournent sur les
## tambours. Le brin du dessous est caché par le bâti. `envers` : les pièces travaillent sous la chaîne.
func _ruban(n: Node3D, aval: bool, genre: String, a: Vector3, b: Vector3, m: ArrayMesh, pas: float, r: float, envers: bool = false) -> void:
	var t: Vector3 = (b - a).normalized()
	var haut: Vector3 = (Vector3.UP - t * t.y).normalized() * (-1.0 if envers else 1.0)
	var l: float = a.distance_to(b)
	var nb: int = int(floor(l / pas)) + 2
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = nb
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = genre.capitalize()
	mi.multimesh = mm
	mi.transform = Transform3D(Basis(haut.cross(t), haut, t), a)
	mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 0.8, l + 1.0))
	mi.visibility_range_end = 120.0
	n.add_child(mi)
	var e: Array = [mi, mi.transform, l, pas, r, nb, 0.0, aval, genre]
	_rubans.append(e)
	_poser(e)


static func _poser(e: Array) -> void:
	var mm: MultiMesh = (e[0] as MultiMeshInstance3D).multimesh
	var l: float = e[2]
	var r: float = e[4]
	for k in range(int(e[5])):
		var p: float = float(e[6]) + (k - 1) * float(e[3])
		var x: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0, p))
		if p < 0.0:
			var a: float = minf(-p / r, PI)
			x = Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, -r * (1.0 - cos(a)), -r * sin(a)))
		elif p > l:
			var a2: float = minf((p - l) / r, PI)
			x = Transform3D(Basis(Vector3.RIGHT, a2), Vector3(0, -r * (1.0 - cos(a2)), l + r * sin(a2)))
		mm.set_instance_transform(k, x)


## Tapis et chaînes en marche (par LigneRemontee._tourner_pneus) : le tapis va à la vitesse de la cabine qu'il porte.
func avancer(delta: float, reg: float, pres_aval: bool, pres_amont: bool) -> void:
	for g in [0, 1]:
		_t_chaine[g] = maxf(float(_t_chaine[g]) - delta, 0.0)
		var s1: float = lg.s_gare(g == 0, X_PLAT)
		for v in lg._vehicules:
			if float(v[1]) >= s1 and float(v[1]) < s1 + 1.0:
				_t_chaine[g] = T_CHAINE
				break
	if reg <= 0.001:
		return
	for e in _rubans:
		if not (pres_aval if e[7] else pres_amont) or e[8] == "lanceur":
			continue
		if e[8] == "chaine" and float(_t_chaine[0 if e[7] else 1]) <= 0.0:
			continue
		e[6] = fposmod(float(e[6]) + v_tapis * reg * delta, float(e[3]))
		_poser(e)


func _tapis(n: Node3D, aval: bool, arrivee: bool) -> void:
	var y: float = -float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) - DESSOUS_CAISSE - 0.004
	var y_sol: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var u: float = X_TAPIS
	for lt in fiche(aval).get("montee" if aval != arrivee else "descente", []):
		var u1: float = minf(u + float(lt), lg.l_gare + 0.3)
		var a: Array = _lieu(aval, arrivee, u + 0.25)
		var b: Array = _lieu(aval, arrivee, u1 - 0.25)
		var pa: Vector3 = (a[0] as Vector3) + Vector3(0, y, 0)
		var pb: Vector3 = (b[0] as Vector3) + Vector3(0, y, 0)
		if arrivee:
			_ruban(n, aval, "tapis", pa, pb, _maillage_bloc(), PAS, R_TAMBOUR)
		else:
			_ruban(n, aval, "tapis", pb, pa, _maillage_bloc(), PAS, R_TAMBOUR)
		var o: Vector3 = a[1]
		var t: Vector3 = (pb - pa).normalized()
		# longerons en U, un peu sous le dessus des blocs, posés sur le sol ; tambours, moteur du côté intérieur
		var h: float = maxf(pa.y - 0.035 - y_sol + 0.10, 0.10)
		for s in [-1.0, 1.0]:
			RemonteeKit.poutre(n, pa + o * 0.36 * s - t * 0.28 - Vector3(0, 0.035 + h * 0.5, 0), pb + o * 0.36 * s + t * 0.28 - Vector3(0, 0.035 + h * 0.5, 0), 0.07, h, "acier_noir")
		for e in [pa, pb]:
			RemonteeKit.cylindre(n, 0.055, 0.055, 0.66, Transform3D(Basis(Quaternion(Vector3.UP, o)), (e as Vector3) - Vector3(0, R_TAMBOUR, 0)), "acier", 12)
		RemonteeKit.boite_en(n, Vector3(0.30, 0.26, 0.42), Vector3(pb.x, y_sol + 0.19, pb.z) - o * 0.62 - t * 0.4, "vert_bouteille")
		u = u1 + JEU


## Rampe : chaîne à crochets au-dessus du rail (anti-retour à l'arrivée ; au départ, la chaîne de lancement arrêtée).
func _rampe(n: Node3D, aval: bool, arrivee: bool) -> void:
	var a: Array = _lieu(aval, arrivee, 5.4 if arrivee else 3.0)
	var b: Array = _lieu(aval, arrivee, X_RAMPE - 0.4)
	var o: Vector3 = a[1]
	var pa: Vector3 = (a[0] as Vector3) + o * 0.14 + Vector3(0, 0.42, 0)
	var pb: Vector3 = (b[0] as Vector3) + o * 0.14 + Vector3(0, 0.42, 0)
	if arrivee:
		_ruban(n, aval, "chaine", pa, pb, _maillage_crochet(), 0.44, 0.10, true)
	else:
		_ruban(n, aval, "lanceur", pb, pa, _maillage_crochet(), 0.44, 0.10, true)
	var m: String = "rouge_carmin" if arrivee else "vert_bouteille"
	for s in [-0.09, 0.09]:
		RemonteeKit.poutre(n, pa + o * s + Vector3(0, 0.12, 0), pb + o * s + Vector3(0, 0.12, 0), 0.03, 0.16, m)
	for e in [pa, pb]:
		RemonteeKit.cylindre(n, 0.09, 0.09, 0.05, Transform3D(Basis(Quaternion(Vector3.UP, o)), (e as Vector3) + Vector3(0, 0.10, 0)), "acier", 14)
	RemonteeKit.boite_en(n, Vector3(0.26, 0.24, 0.40), pb + o * 0.26 + Vector3(0, 0.22, 0), "vert_bouteille")
	for q in [0.1, 0.5, 0.9]:
		var c: Vector3 = pa.lerp(pb, q)
		RemonteeKit.barre(n, c + Vector3(0, 0.18, 0), Vector3(c.x, lg.terrain(0.0 if aval else lg.longueur_h()) + lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.1, c.z), 0.03, "jaune_rail_use", 6)
	if not arrivee:
		# petit câble du bout du lanceur : deux poulies, il met la cabine à la vitesse du câble porteur
		var c0: Array = _lieu(aval, false, 0.5)
		var c1: Array = _lieu(aval, false, 1.5)
		var r: float = 0.13
		var t: Vector3 = ((c1[0] as Vector3) - (c0[0] as Vector3)).normalized()
		var p0: Vector3 = (c0[0] as Vector3) + o * 0.17 + Vector3(0, 0.27 + r, 0)
		var p1: Vector3 = (c1[0] as Vector3) + o * 0.17 + Vector3(0, 0.27 + r, 0)
		for e in [p0, p1]:
			RemonteeKit.cylindre(n, r, r, 0.05, Transform3D(Basis(Quaternion(Vector3.UP, o)), e), "acier", 18)
		for sy in [-1.0, 1.0]:
			RemonteeKit.barre(n, p0 + Vector3(0, r * sy, 0) - t * 0.02, p1 + Vector3(0, r * sy, 0) + t * 0.02, 0.012, "cable", 6)


## Crémaillères : elles vissent et dévissent les pinces. Au nez, au-dessus du rail à l'arrivée, au-dessous au départ ; au
## départ, après les tapis : la remise à zéro (peigne blanc au-dessus) et le doigt qui redonne 1/8 de tour (vert, dessous).
func _cremailleres(n: Node3D, aval: bool, arrivee: bool) -> void:
	var l: Array = [[0.4, 1.4, 0.30 if arrivee else -0.05, "acier"]]
	if not arrivee:
		l.append([18.2, 18.44, 0.27, "blanc_plaque"])
		l.append([17.0, 17.12, -0.05, "vert_bouteille"])
	for c in l:
		var a: Array = _lieu(aval, arrivee, c[0])
		var b: Array = _lieu(aval, arrivee, c[1])
		var o: Vector3 = a[1]
		var d: Vector3 = o * 0.10 + Vector3(0, c[2], 0)
		var pa: Vector3 = (a[0] as Vector3) + d
		var pb: Vector3 = (b[0] as Vector3) + d
		var sy: float = -1.0 if float(c[2]) > 0.0 else 1.0
		RemonteeKit.poutre(n, pa - Vector3(0, sy * 0.03, 0), pb - Vector3(0, sy * 0.03, 0), 0.05, 0.03, c[3])
		var nd: int = maxi(2, int(round(pa.distance_to(pb) / 0.08)))
		for k in range(nd):
			RemonteeKit.boite_en(n, Vector3(0.05, 0.035, 0.03), pa.lerp(pb, (k + 0.5) / nd), c[3])
		if sy < 0.0:
			RemonteeKit.barre(n, pa.lerp(pb, 0.5) + Vector3(0, 0.04, 0), pa.lerp(pb, 0.5) + Vector3(0, 0.55, 0) + o * 0.3, 0.02, "vert_bouteille", 6)


## Pneu du contour (1 m/s) : il reprend la cabine lancée par gravité ; moteur et support verts.
func _pneu(n: Node3D, aval: bool) -> void:
	var l: float = lg.longueur_zone(aval)
	var s: float = lg.s_gare(aval, lerpf(lg.l_gare, l - lg.l_gare, 0.72))
	var p: Vector3 = lg.point(s)[0]
	var o: Vector3 = lg._dehors(s)
	var t: Vector3 = (lg.point(s)[1] as Vector3)
	t.y = 0.0
	t = t.normalized()
	var c: Vector3 = p + o * 0.17 + Vector3(0, 0.26 + LigneRemontee.R_PNEU, 0)
	var pn: Node3D = Node3D.new()
	var base: Basis = Basis(t, o, t.cross(o)).orthonormalized()
	pn.transform = Transform3D(base, c)
	lg._enfant(pn)
	RemonteeKit.cylindre(pn, LigneRemontee.R_PNEU, LigneRemontee.R_PNEU, 0.12, Transform3D.IDENTITY, "caoutchouc", 20)
	RemonteeKit.cylindre(pn, 0.12, 0.12, 0.14, Transform3D.IDENTITY, "vert_bouteille", 12)
	for b in range(5):
		RemonteeKit.cylindre(pn, 0.012, 0.012, 0.16, Transform3D(Basis.IDENTITY, Vector3(cos(TAU * b / 5.0) * 0.08, 0, sin(TAU * b / 5.0) * 0.08)), "acier_noir", 6)
	MeshMerge.fusion_partagee(pn, "PneuContour")
	pn.set_meta("pneu_tourne", true)
	lg._pneus.append([pn, s, base, 0.0])
	var bm: Basis = Basis(o, Vector3.UP, o.cross(Vector3.UP))
	RemonteeKit.boite(n, Vector3(0.50, 0.24, 0.24), Transform3D(bm, c + o * 0.44), "vert_bouteille")
	RemonteeKit.boite(n, Vector3(0.16, 0.30, 0.34), Transform3D(bm, c + o * 0.17), "vert_bouteille")
	RemonteeKit.barre(n, c + o * 0.44, c + o * 0.44 + Vector3(0, 0.75, 0), 0.05, "vert_bouteille", 8)


## Repère de la poulie : [centre au sol, vers la ligne].
func _axe(aval: bool) -> Array:
	var z: float = lg.z_poulie(aval)
	return [Vector3(lg.x_poulie(aval), lg.terrain(0.0 if aval else lg.longueur_h()), z), Vector3(0, 0, -1.0 if aval else 1.0)]


## Gare motrice : la poulie est portée par des poutres bleues sur le bâti vert de la machine, au milieu des deux voies.
func _motrice(n: Node3D, aval: bool) -> void:
	var ax: Array = _axe(aval)
	var c: Vector3 = ax[0]
	var v: Vector3 = ax[1]
	var e: float = lg.voie
	var h: float = lg.H_CABLE_GARE - 0.42
	var l: float = 1.32 * e                      # (rectangle du plan)
	var w: float = 0.41 * e
	var m: Vector3 = c + v * l * 0.5
	var y0: float = 0.40
	var hc: float = h - 0.75                     # dessus du coffret
	RemonteeKit.boite_en(n, Vector3(w, 0.35, l), m + Vector3(0, 0.23, 0), "beton_use")
	RemonteeKit.boite_en(n, Vector3(w - 0.42, hc - y0, l - 0.42), m + Vector3(0, (hc + y0) * 0.5, 0), "tole_machine")
	# ossature verte : montants, lisses basse, médiane et haute, sur les quatre faces
	var zs: Array = [-l * 0.5 + 0.12, -l * 0.17, l * 0.17, l * 0.5 - 0.12]
	for sx in [-1.0, 1.0]:
		var xf: float = sx * (w * 0.5 - 0.12)
		for z in zs:
			RemonteeKit.boite_en(n, Vector3(0.14, h - 0.40 - y0, 0.14), m + Vector3(xf, (h - 0.40 + y0) * 0.5, z), "vert_machine")
			RemonteeKit.boite_en(n, Vector3(0.20, 0.16, 0.20), m + Vector3(xf, h - 0.48, z), "bleu_chassis")
		for y in [y0 + 0.06, y0 + (hc - y0) * 0.36, hc - 0.06]:
			RemonteeKit.boite_en(n, Vector3(0.09, 0.10, l - 0.24), m + Vector3(xf, y, 0), "vert_machine")
		# panneaux : portes grises à nervures en haut, tôles pleines et ouïes en bas
		for k in range(3):
			var za: float = float(zs[k]) + 0.10
			var zb: float = float(zs[k + 1]) - 0.10
			var ya: float = y0 + (hc - y0) * 0.36 + 0.08
			var yb: float = hc - 0.14
			var xp: float = sx * (w * 0.5 - 0.19)
			RemonteeKit.boite_en(n, Vector3(0.04, yb - ya, zb - za), m + Vector3(xp, (ya + yb) * 0.5, (za + zb) * 0.5), "tole_grise" if k != 1 else "tole_machine")
			if k != 1:
				var nb: int = int((zb - za) / 0.16)
				for q in range(1, nb):
					RemonteeKit.boite_en(n, Vector3(0.04, yb - ya - 0.10, 0.04), m + Vector3(xp + sx * 0.03, (ya + yb) * 0.5, lerpf(za, zb, float(q) / nb)), "tole_grise")
				RemonteeKit.boite_en(n, Vector3(0.05, 0.34, 0.05), m + Vector3(xp + sx * 0.07, (ya + yb) * 0.5, zb - 0.12), "acier_noir")
			for g in range(5):
				RemonteeKit.boite_en(n, Vector3(0.05, 0.03, zb - za - 0.16), m + Vector3(xp + sx * 0.01, y0 + 0.24 + 0.10 * g, (za + zb) * 0.5), "acier_noir")
	for sz in [-1.0, 1.0]:
		for y in [y0 + 0.06, hc - 0.06]:
			RemonteeKit.boite_en(n, Vector3(w - 0.24, 0.10, 0.09), m + Vector3(0, y, sz * (l * 0.5 - 0.12)), "vert_machine")
		RemonteeKit.boite_en(n, Vector3(0.10, hc - y0, 0.09), m + Vector3(0, (hc + y0) * 0.5, sz * (l * 0.5 - 0.12)), "vert_machine")
	# châssis bleu : deux longerons sous la poulie, qui la dépassent, platines aux bouts, traverses sur les montants
	var r: float = lg.rayon_poulie(aval)
	var zl0: Vector3 = c - v * (r * 0.92)
	var zl1: Vector3 = c + v * (l + 0.15)
	for sx in [-0.62, 0.62]:
		var x: Vector3 = Vector3(sx, h - 0.10, 0)
		RemonteeKit.poutre(n, zl0 + x, zl1 + x, 0.12, 0.30, "bleu_chassis")
		for y in [-0.15, 0.15]:
			RemonteeKit.poutre(n, zl0 + x + Vector3(0, y, 0), zl1 + x + Vector3(0, y, 0), 0.22, 0.03, "bleu_chassis")
		RemonteeKit.boite_en(n, Vector3(0.24, 0.52, 0.04), zl0 + x + Vector3(0, 0.08, 0), "bleu_chassis")
	for z in zs:
		RemonteeKit.boite_en(n, Vector3(w + 0.30, 0.18, 0.18), m + Vector3(0, h - 0.33, z), "bleu_chassis")
	# réducteur et arbre sous la poulie, conduit de ventilation incliné, armoire électrique au bout côté ligne
	RemonteeKit.cylindre(n, 0.34, 0.40, 0.55, Transform3D(Basis.IDENTITY, c + v * 0.35 + Vector3(0, h - 0.52, 0)), "bleu_chassis", 20)
	var ca: Vector3 = c + v * (l + 0.05)
	RemonteeKit.barre(n, ca - v * 0.10 + Vector3(0.30, hc - 0.15, 0), ca + v * 0.55 + Vector3(0.30, 1.95, 0), 0.15, "galva_patine", 14)
	RemonteeKit.boite_en(n, Vector3(1.10, 1.95, 0.55), ca + v * 0.55 + Vector3(0.30, 1.03, 0), "tole_machine")
	RemonteeKit.boite_en(n, Vector3(0.03, 1.75, 0.02), ca + v * 0.835 + Vector3(0.30, 1.03, 0), "acier_noir")
	for q in [0.20, 0.40]:
		RemonteeKit.boite_en(n, Vector3(0.03, 0.16, 0.05), ca + v * 0.85 + Vector3(q, 1.10, 0), "acier")


## Gare de tension : massif de béton à pans coupés et quatre grandes roues rouges à rayons, posées dessus ; leurs câbles
## descendent par le plancher de bois aux contrepoids du puits ; garde-corps vert (photos). Place du massif, entre la
## poulie et la ligne : ESTIMÉE.
const R4: float = 0.80


func _contrepoids(n: Node3D, aval: bool) -> void:
	var ax: Array = _axe(aval)
	var v: Vector3 = ax[1]
	var c: Vector3 = (ax[0] as Vector3) + v * (lg.rayon_poulie(aval) + 1.5)
	var yc: float = lg.H_CABLE_GARE - 0.09 - R4          # axe des roues : leur dessus au câble de tension
	var h: float = yc - R4 * 0.72
	# profil le long de la ligne : face droite sous les roues, dessus, pan incliné, petit mur bas côté poulie
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o: float = v.z
	for q in [[PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.55, h), Vector2(-0.85, h), Vector2(-2.05, h * 0.62), Vector2(-2.45, h * 0.62 - 0.35), Vector2(-2.45, 0.0)]), -0.95, 0.60],
			[PackedVector2Array([Vector2(0.35, 0.0), Vector2(0.35, h * 0.80), Vector2(-0.85, h * 0.80), Vector2(-1.95, 0.42), Vector2(-1.95, 0.0)]), 0.60, 1.05]]:
		var p2: PackedVector2Array = PackedVector2Array()
		for w in q[0]:
			p2.append(Vector2(w.x * o, w.y))
		if o < 0.0:
			p2.reverse()
		_prisme(st, p2, q[1], q[2])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = RemonteeKit.mat("beton_use")
	mi.position = c
	n.add_child(mi)
	# plancher de bois autour du puits, trémie sombre
	RemonteeKit.boite_en(n, Vector3(2.6, 0.03, 1.9), c + v * 1.52 + Vector3(0, 0.075, 0), "bois_grise")
	for k in range(1, 9):
		RemonteeKit.boite_en(n, Vector3(0.012, 0.032, 1.9), c + v * 1.52 + Vector3(-1.3 + 2.6 * k / 9.0, 0.077, 0), "bois_fonce")
	RemonteeKit.boite_en(n, Vector3(1.7, 0.036, 0.34), c + v * 0.76 + Vector3(0, 0.08, 0), "noir_mat")
	var bz: Basis = Basis(Vector3.BACK, PI * 0.5)
	for k in range(4):
		var x: float = lerpf(-0.63, 0.63, k / 3.0)
		var p: Vector3 = c + Vector3(x, yc, 0) + v * 0.18
		# jante : gorge et deux flasques
		RemonteeKit.tube(n, RemonteeKit.arc(p, Vector3.UP, Vector3.BACK, R4 - 0.03, 0.0, TAU, 40), 0.045, "rouge_carmin", 6)
		for d in [-0.045, 0.045]:
			RemonteeKit.tube(n, RemonteeKit.arc(p + Vector3(d, 0, 0), Vector3.UP, Vector3.BACK, R4 + 0.01, 0.0, TAU, 40), 0.018, "rouge_carmin", 4)
		RemonteeKit.cylindre(n, 0.12, 0.12, 0.16, Transform3D(bz, p), "rouge_carmin", 14)
		for q in range(6):
			var a: float = TAU * (q + 0.5) / 6.0
			RemonteeKit.poutre(n, p, p + Vector3(0, cos(a), sin(a)) * (R4 - 0.05), 0.05, 0.10, "rouge_carmin")
		# câble : de la grande poulie par-dessus la roue, puis droit dans le plancher
		var bas: Vector3 = p + v * (R4 + 0.02)
		RemonteeKit.barre(n, bas, Vector3(bas.x, c.y + 0.06, bas.z), 0.014, "cable", 6)
		RemonteeKit.barre(n, p + Vector3(0, R4 + 0.02, 0), Vector3(p.x, p.y + R4 + 0.02, (ax[0] as Vector3).z), 0.014, "cable", 6)
		RemonteeKit.boite_en(n, Vector3(0.12, 0.05, 0.12), Vector3(bas.x, c.y + 0.11, bas.z), "acier_noir")
	RemonteeKit.barre(n, c + Vector3(-0.85, yc, 0) + v * 0.18, c + Vector3(0.85, yc, 0) + v * 0.18, 0.05, "acier_noir", 10)
	for sx in [-0.86, 0.86]:
		RemonteeKit.boite_en(n, Vector3(0.10, yc - h * 0.80, 0.30), c + v * 0.18 + Vector3(sx, (yc + h * 0.80) * 0.5, 0), "rouge_carmin")
	# garde-corps : poteaux et bras verts, main courante noire, entre le massif et le tapis
	var g0: Vector3 = c - v * 2.6 + Vector3(-1.35, 0, 0)
	var g1: Vector3 = c + v * 0.4 + Vector3(-1.35, 0, 0)
	for g in [g0, g0.lerp(g1, 0.5), g1]:
		RemonteeKit.boite_en(n, Vector3(0.07, 1.02, 0.07), g + Vector3(0, 0.51, 0), "vert_bouteille")
	RemonteeKit.poutre(n, g0 + Vector3(0, 1.02, 0), g1 + Vector3(0, 1.02, 0), 0.06, 0.06, "acier_noir")
	RemonteeKit.poutre(n, g0 + Vector3(0, 0.98, 0), g0 + Vector3(0.55, 1.12, 0) + v * 0.15, 0.05, 0.05, "vert_bouteille")


## Pupitre du conducteur, tourné vers la voie : meuble bleu clair, plan incliné gris, voyants (photos des deux gares).
## [u depuis le nez, écart au dehors de la voie], côté départ.
func _pupitre(n: Node3D, aval: bool, d: Array) -> void:
	var a: Array = _lieu(aval, false, d[0])
	var o: Vector3 = a[1]
	var c: Vector3 = (a[0] as Vector3) + o * float(d[1])
	c.y = lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05 + hauteur_quai(aval, c)
	var b: Transform3D = Transform3D(Basis(Vector3.UP.cross(-o), Vector3.UP, -o), c)
	var w: Node3D = Node3D.new()
	w.transform = b
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.7, 0.78, 0.62), Vector3(0, 0.39, 0), "bleu_moteur")
	var pl: Basis = Basis(Vector3.RIGHT, -0.22)
	RemonteeKit.boite(w, Vector3(1.8, 0.06, 0.85), Transform3D(pl, Vector3(0, 0.87, 0)), "bleu_moteur")
	RemonteeKit.boite(w, Vector3(1.68, 0.02, 0.74), Transform3D(pl, Vector3(0, 0.905, 0)), "peinture_gris")
	if aval:
		# tableau vertical des cadrans, au fond
		RemonteeKit.boite_en(w, Vector3(1.8, 0.55, 0.12), Vector3(0, 1.22, 0.42), "bleu_moteur")
		RemonteeKit.boite_en(w, Vector3(1.68, 0.45, 0.02), Vector3(0, 1.24, 0.35), "peinture_gris")
		for i in range(6):
			RemonteeKit.boite_en(w, Vector3(0.11, 0.10, 0.02), Vector3(0.72 - 0.13 * (i % 3), 1.33 - 0.15 * int(i / 3.0), 0.335), "blanc_plaque")
		# compteur de cadencement : quatre chiffres rouges (photo : C089), quatre molettes dessous
		RemonteeKit.boite_en(w, Vector3(0.34, 0.20, 0.06), Vector3(0.0, 1.30, 0.32), "noir_mat")
		for i in range(4):
			_chiffre(w, Vector3(0.115 - 0.077 * i, 1.325, 0.286), "C089"[i])
			RemonteeKit.boite_en(w, Vector3(0.03, 0.03, 0.02), Vector3(0.115 - 0.077 * i, 1.235, 0.285), "tole_grise")
		for i in range(12):
			RemonteeKit.boite_en(w, Vector3(0.06, 0.045, 0.02), Vector3(-0.33 - 0.085 * (i % 4), 1.36 - 0.10 * int(i / 4.0), 0.335), ["orange_perche", "orange_perche", "vert_sortie"][int(i / 4.0)])
	const VOYANTS: Array = ["orange_perche", "vert_sortie", "rouge_val", "blanc_plaque", "orange_perche", "jaune_securite"]
	for i in range(24):
		var q: Vector3 = Vector3(-0.72 + 0.205 * (i % 8), 0.02, -0.24 + 0.17 * int(i / 8.0) + 0.03 * (i % 3))
		RemonteeKit.boite(w, Vector3(0.035, 0.02, 0.035), Transform3D(pl, Vector3(0, 0.905, 0)) * Transform3D(Basis.IDENTITY, q), VOYANTS[(i * 5 + int(i / 8.0)) % 6])


## Chiffre à sept segments, 6 cm de haut, vu de −z.
static func _chiffre(w: Node3D, c: Vector3, k: String) -> void:
	var seg: String = {"C": "afed", "0": "abcdef", "8": "abcdefg", "9": "abcdfg"}[k]
	var pos: Dictionary = {"a": Vector3(0, 0.030, 0), "g": Vector3.ZERO, "d": Vector3(0, -0.030, 0), "f": Vector3(0.016, 0.015, 0), "e": Vector3(0.016, -0.015, 0),
		"b": Vector3(-0.016, 0.015, 0), "c": Vector3(-0.016, -0.015, 0)}
	for s in seg:
		RemonteeKit.boite_en(w, Vector3(0.028, 0.006, 0.004) if s in ["a", "g", "d"] else Vector3(0.006, 0.026, 0.004), c + pos[s], "rouge_val")


## Armoires de l'automate, contre le mur du quai de départ : montants bleus, rangées de relais et de bornes, voyants orange,
## fils rouges (photo ; place ESTIMÉE).
func _armoires(n: Node3D) -> void:
	var sx: float = signf(lg._x_brin(true))
	var y: float = lg.terrain(0.0) + 0.05
	var x: float = sx * 7.18
	for z0 in [1.55, 2.65]:
		RemonteeKit.boite_en(n, Vector3(0.40, 2.10, 1.06), Vector3(x, y + 1.05, z0), "bleu_moteur")
		RemonteeKit.boite_en(n, Vector3(0.02, 1.94, 0.94), Vector3(x - sx * 0.20, y + 1.05, z0), "tole_grise")
		var rangees: int = 9 if z0 > 2.0 else 5
		for r in range(rangees):
			var h: float = 1.90 / rangees
			var yr: float = y + 0.12 + h * (r + 0.5)
			RemonteeKit.boite_en(n, Vector3(0.03, 0.03, 0.94), Vector3(x - sx * 0.215, yr - h * 0.42, z0), "bleu_chassis")
			for q in range(8):
				RemonteeKit.boite_en(n, Vector3(0.05, h * (0.40 if rangees == 9 else 0.55), 0.085), Vector3(x - sx * 0.22, yr, z0 - 0.40 + 0.114 * q),
					"blanc_use" if rangees == 9 or (q + r) % 3 == 0 else ("noir_mat" if (q * 5 + r) % 4 < 2 else "tole_grise"))
			for q in range(2):
				RemonteeKit.boite_en(n, Vector3(0.03, 0.035, 0.035), Vector3(x - sx * 0.255, yr, z0 - 0.32 + 0.114 * ((r * 3 + q * 4) % 7)), "orange_perche")
			if rangees == 5:
				RemonteeKit.barre(n, Vector3(x - sx * 0.25, yr + h * 0.36, z0 - 0.44), Vector3(x - sx * 0.25, yr + h * 0.30, z0 + 0.44), 0.02, "rouge_carmin", 5)


## Panneau d'accueil, dehors, au long de la rampe : bandeau, nom, plan de la ligne, ouvert et fermé (photo ; sans logo ni
## marque, place ESTIMÉE).
func _signaletique(n: Node3D) -> void:
	var sx: float = signf(lg._x_brin(true))
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * 7.92, lg.terrain(0.0) + 1.95, 20.6))
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.30, 1.86, 0.05), Vector3(0, 0, 0), "vert_machine")
	RemonteeKit.boite_en(w, Vector3(1.24, 0.30, 0.02), Vector3(0, 0.74, 0.03), "blanc_plaque")
	RemonteeKit.boite_en(w, Vector3(1.24, 0.34, 0.02), Vector3(0, 0.40, 0.03), "bois_blond")
	RemonteeKit.boite_en(w, Vector3(1.24, 1.10, 0.02), Vector3(0, -0.34, 0.03), "bois_blond")
	RemonteeKit.boite_en(w, Vector3(0.50, 0.66, 0.01), Vector3(-0.32, -0.18, 0.045), "blanc_plaque")
	for q in [["BIENVENUE", 0.0, 0.79, 0.0017, Color(0.10, 0.25, 0.60)], ["Welcome  Willkommen  Benvenuto", 0.0, 0.67, 0.0007, Color(0.75, 0.10, 0.12)],
			["TÉLÉCABINE", -0.10, 0.47, 0.0015, Color(0.08, 0.08, 0.08)], ["DE LA PERDRIX", -0.06, 0.34, 0.0015, Color(0.08, 0.08, 0.08)],
			["1800 m", -0.32, 0.10, 0.0006, Color(0.1, 0.1, 0.1)], ["1300 m", -0.32, -0.46, 0.0006, Color(0.1, 0.1, 0.1)],
			["longueur : 2000 m   dénivelé : 500 m", -0.12, -0.60, 0.0006, Color(0.1, 0.1, 0.1)],
			["LE TITRE DE TRANSPORT EST OBLIGATOIRE", 0.0, -0.78, 0.0006, Color(0.72, 0.10, 0.10)]]:
		var l: MeshInstance3D = RemonteeKit.texte_fige(w, String(q[0]), 64, float(q[3]), q[4])
		l.position = Vector3(q[1], q[2], 0.056)
	var pl: Array = [[[-0.32, 0.06], [-0.44, -0.10], [-0.36, -0.28], [-0.32, -0.42]], [[-0.32, 0.06], [-0.16, -0.04], [-0.22, -0.24], [-0.32, -0.42]]]
	for k in range(2):
		for i in range(3):
			RemonteeKit.barre(w, Vector3(pl[k][i][0], pl[k][i][1], 0.053), Vector3(pl[k][i + 1][0], pl[k][i + 1][1], 0.053), 0.005, ["noir_mat", "rouge_val"][k], 5)
	for i in range(5):
		RemonteeKit.boite_en(w, Vector3(0.44, 0.055, 0.01), Vector3(0.32, 0.02 - 0.085 * i, 0.045), "blanc_plaque")
		RemonteeKit.boite_en(w, Vector3(0.16, 0.05, 0.012), Vector3(0.26, 0.02 - 0.085 * i, 0.048), "vert_sortie")


## Deux poteaux jaunes contreventés en croix, tête en V sous la poutre, du côté intérieur du tapis d'arrivée (photo).
## [u du premier, écart entre les deux]
func _poteaux(n: Node3D, aval: bool, d: Array) -> void:
	const M: String = "jaune_rail_use"
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05
	var ht: float = lg.h_rail_gare() - 0.75
	var pied: Array = []
	for k in range(2):
		var a: Array = _lieu(aval, true, float(d[0]) + k * float(d[1]))
		var p: Vector3 = (a[0] as Vector3) - (a[1] as Vector3) * 1.32
		p.y = y
		pied.append(p)
		RemonteeKit.boite_en(n, Vector3(0.17, ht, 0.17), p + Vector3(0, ht * 0.5, 0), M)
		RemonteeKit.boite_en(n, Vector3(0.34, 0.03, 0.34), p + Vector3(0, 0.015, 0), M)
		var t: Vector3 = a[2]
		t.y = 0.0
		t = t.normalized()
		RemonteeKit.poutre(n, p + Vector3(0, ht, 0) - t * 0.24, p + Vector3(0, ht, 0) + t * 0.24, 0.17, 0.06, M)
		for s in [-1.0, 1.0]:
			RemonteeKit.poutre(n, p + Vector3(0, ht, 0) + t * 0.20 * s, p + Vector3(0, ht + 0.62, 0) + t * 0.36 * s, 0.08, 0.06, M)
		RemonteeKit.poutre(n, p + Vector3(0, ht + 0.66, 0) - t * 0.42, p + Vector3(0, ht + 0.66, 0) + t * 0.42, 0.14, 0.12, M)
	var u: Vector3 = ((pied[1] as Vector3) - (pied[0] as Vector3))
	RemonteeKit.poutre(n, (pied[0] as Vector3) + Vector3(0, ht * 0.70, 0), (pied[0] as Vector3) + u * 0.72, 0.08, 0.05, M)
	RemonteeKit.poutre(n, (pied[1] as Vector3) + Vector3(0, ht * 0.70, 0), (pied[1] as Vector3) - u * 0.72, 0.05, 0.08, M)
	# bas de la croix boulonné au sol
	for q in [0.28, 0.72]:
		RemonteeKit.boite_en(n, Vector3(0.20, 0.02, 0.20), (pied[0] as Vector3) + u * q + Vector3(0, 0.01, 0), M)


## Pancarte pendue à la charpente, côté débarquement : deux ou trois lignes, celle du milieu en petit.
func _panneau(n: Node3D, aval: bool, t: Array) -> void:
	var a: Array = _lieu(aval, true, 14.6)
	var o: Vector3 = a[1]
	var c: Vector3 = (a[0] as Vector3) - o * 1.9 + Vector3(0, -0.55, 0)
	var vers: Vector3 = o                    # (lue du quai, de l'autre côté du tapis)
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP.cross(vers), Vector3.UP, vers), c)
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.25, 0.42, 0.03), Vector3.ZERO, "blanc_plaque")
	for z in [1.0, -1.0]:
		for i in range(t.size()):
			var petit: bool = t.size() == 3 and i == 1
			var l: MeshInstance3D = RemonteeKit.texte_fige(w, String(t[i]), 64, 0.0011 if petit else 0.0018, Color(0.72, 0.10, 0.10))
			l.position = Vector3(0, lerpf(0.12, -0.12, float(i) / maxf(t.size() - 1.0, 1.0)), 0.021 * z)
			l.rotation.y = 0.0 if z > 0.0 else PI
	for x in [-0.55, 0.55]:
		RemonteeKit.barre(w, Vector3(x, 0.2, 0), Vector3(x, 1.75, 0), 0.012, "acier_noir", 6)


## Dernier appui du câble, dans la gare : [distance devant le nez, nombre de galets par brin]. Galets sous le câble, pendus
## à une poutre comme ceux du pylône d'entrée. Nombre d'après le reportage, place et support ESTIMÉS.
func _galets(n: Node3D, aval: bool, d: Array) -> void:
	var L: float = lg.longueur_h()
	var z: float = -float(d[0]) if aval else -L + float(d[0])
	var y: float = lg.y_cable(-z)
	var r: float = PyloneRemontee.R_GALET
	var k: int = int(d[1])
	var h: float = PyloneTripode.H_POUTRE
	RemonteeKit.boite_en(n, Vector3(lg.voie + 2.0 * PyloneTripode.X_JAMBE + 0.4, 0.34, 0.30), Vector3(0, y + h, z), "tole_brune")
	for montee in [true, false]:
		var x: float = lg._x_brin(montee)
		var ext: float = signf(x)
		var bas: float = -r - PyloneRemontee.R_CABLE
		RemonteeKit.boite_en(n, Vector3(0.14, h - bas + 0.10, 0.18), Vector3(x + ext * 0.42, y + (h + bas) * 0.5 - 0.10, z), "tole_brune")
		RemonteeKit.boite_en(n, Vector3(0.40, 0.12, 0.14), Vector3(x + ext * 0.26, y + bas - 0.05, z), "tole_brune")
		RemonteeKit.boite_en(n, Vector3(0.06, 0.16, 0.50 * k), Vector3(x + ext * 0.13, y + bas - 0.05, z), "tole_brune")
		for i in range(k):
			RemonteeKit.galet(n, Vector3(x, y + bas, z + (float(i) - 0.5 * (k - 1)) * 0.50), r, 0.10, "moyeu", "garniture", true)


## Barre anti-balancement : sur ressort, entre les deux voies, elle arrête la ligne si une cabine la heurte.
## [distance devant le nez, longueur, décalage vers la voie montante], hauteur ESTIMÉE.
func _barre(n: Node3D, aval: bool, d: Array) -> void:
	var sg: float = 1.0 if aval else -1.0
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var x: float = signf(lg._x_brin(true)) * float(d[2])
	var z0: float = (0.0 if aval else -lg.longueur_h()) - sg * float(d[0])
	var z1: float = z0 - sg * float(d[1])
	for z in [z0, z1]:
		RemonteeKit.boite_en(n, Vector3(0.14, 1.9, 0.14), Vector3(x, y + 0.95, z), "jaune_rail_use")
		RemonteeKit.boite_en(n, Vector3(0.44, 0.14, 0.10), Vector3(x, y + 1.80, z), "jaune_rail_use")
	RemonteeKit.poutre(n, Vector3(x, y + 1.55, z0), Vector3(x, y + 1.55, z1), 0.08, 0.08, "jaune_rail_use")


## Poulie de ligne en tôle pleine : voile rouge bombé, bandage clair, bossages (photos des deux gares).
static func poulie(g: Node3D, c: Vector3, R: float) -> void:
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - 0.05, 0.0, TAU, 56), 0.045, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * 0.055, 0), Vector3.RIGHT, Vector3.BACK, R - 0.035, 0.0, TAU, 56), 0.022, "garniture", 6)
	RemonteeKit.cylindre(g, R - 0.42, R - 0.07, 0.10, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.08, 0)), "rouge_poulie", 56)
	RemonteeKit.cylindre(g, R - 0.07, R - 0.42, 0.10, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.08, 0)), "rouge_poulie", 56)
	RemonteeKit.cylindre(g, 0.34, 0.34, 0.40, Transform3D(Basis.IDENTITY, c), "rouge_carmin", 24)
	for k in range(8):
		var a: float = TAU * (k + 0.5) / 8.0
		RemonteeKit.cylindre(g, 0.13, 0.13, 0.30, Transform3D(Basis.IDENTITY, c + Vector3(cos(a), 0, sin(a)) * R * 0.52), "rouge_carmin", 14)
