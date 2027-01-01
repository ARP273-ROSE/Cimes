extends RefCounted
## Petite cabine OUVERTE de quatre places debout (télécabine à trains de cabines du début des années 1980), dessinée d'après des
## photographies : deux larges montants au milieu des bouts, pliés en haut pour porter un toit blanc à dessous bleu, plancher
## sombre cerclé d'un tube, garde-corps grillagé bleu à hauteur de taille, portillon à deux battants du côté du quai.
## Suspente en tube galvanisé : tête à double chape sous la pince, droit puis coudé vers le milieu du toit, collier à deux
## galets qui suit les guides des ouvrages. Pince FIXE à deux cônes, jamais ouverte.
## MESURÉ (LiDAR) : pas de 2,05 m entre deux cabines, toit de 1,5 m sur 1,4 m, 2,3 m du plancher au toit. Le reste : ESTIMÉ.
##
## Repère de la caisse comme CabineModerne : y = 0 à 0,10 m sous le bas de la suspente, plancher à Y_PL, portillon vers x+,
## câble le long de z.

const Moderne: GDScript = preload("res://scripts/cabine_moderne.gd")
const Ancienne: GDScript = preload("res://scripts/cabine_1974.gd")
const NOM: String = "cabine_ouverte"
const Y_PL: float = -2.085                   # (le plancher des autres télécabines : quais inchangés)
const Y_TOIT: float = 0.20                   # dessus du toit
const DX: float = 0.62                       # demi-largeur du plancher (en travers du câble)
const DZ: float = 0.66                       # demi-longueur
const TX: float = 0.70                       # demi-toit
const TZ: float = 0.75
const H_GARDE: float = 1.06
const L_MONTANT: float = 0.30
const E_MONTANT: float = 0.085
const X_TUBE: float = 0.30                   # axe de la suspente, de l'axe du câble
const OUVERT: float = deg_to_rad(84.0)
const PAS: float = 0.115                     # maille du grillage

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func est(nom: String) -> bool:
	return nom == NOM


static func cotes() -> Dictionary:
	return {"banc_z": 0.3, "dy": 0.0, "ech": Vector3(0.53, 1.0, 0.83), "pas": 0.4, "x0": 0.0}


static func _bleu() -> Material:
	return Moderne.matiere("bleu_marine")


static func _matiere(m: String) -> Material:
	return Moderne.matiere(m)


## Places debout (x, z), deux par deux.
static func places() -> Array:
	return [Vector2(0.29, 0.26), Vector2(-0.29, 0.26), Vector2(0.29, -0.30), Vector2(-0.29, -0.30)]


## Place la plus proche du point (x, z) du plancher.
static func place(x: float, z: float) -> int:
	return (0 if x > 0.0 else 1) + (0 if z > 0.0 else 2)


## Demi-plancher où l'on se tient (m).
static func demi() -> Vector2:
	return Vector2(0.34, 0.36)


## Formes de collision [taille, centre, portillon ?] ; yb : plancher, dans le repère du véhicule.
static func formes(hs: float, cote: float) -> Array:
	var yb: float = -hs - 0.10 + Y_PL
	var f: Array = [[Vector3(2.0 * DX, 0.12, 2.0 * DZ), Vector3(0, yb - 0.06, 0), false],
		[Vector3(2.0 * TX, 0.20, 2.0 * TZ), Vector3(0, -hs, 0), false]]
	for sz in [-1.0, 1.0]:
		f.append([Vector3(2.0 * DX, H_GARDE, 0.06), Vector3(0, yb + H_GARDE * 0.5, sz * DZ), false])
		f.append([Vector3(L_MONTANT, 2.1, 0.09), Vector3(0, yb + 1.05, sz * (DZ + 0.03)), false])
	f.append([Vector3(0.06, H_GARDE, 2.0 * DZ), Vector3(-cote * DX, yb + H_GARDE * 0.5, 0), false])
	f.append([Vector3(0.06, H_GARDE, 2.0 * DZ), Vector3(cote * DX, yb + H_GARDE * 0.5, 0), true])
	return f


static func maillages() -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var p: Moderne.Pile = Moderne.Pile.new()
	_plancher(p)
	_toit(p)
	for sz in [-1.0, 1.0]:
		_montant(p, sz)
		_panneau(p, Vector3(-DX, Y_PL, sz * DZ), Vector3(DX, Y_PL, sz * DZ))
	_panneau(p, Vector3(-DX, Y_PL, -DZ), Vector3(-DX, Y_PL, 0.0))
	_panneau(p, Vector3(-DX, Y_PL, 0.0), Vector3(-DX, Y_PL, DZ))
	var mats: Callable = func(m: String) -> Material: return _matiere(m)
	var res: Dictionary = {"caisse": p.maillage(mats)}
	for sz in [-1.0, 1.0]:
		var v: Moderne.Pile = Moderne.Pile.new()
		_panneau(v, Vector3.ZERO, Vector3(0, 0, -sz * (DZ - 0.01)))          # (repère de la charnière, au coin)
		res["porte_m" if sz < 0.0 else "porte_p"] = v.maillage(mats)
	_verrou.lock()
	if _cache.is_empty():
		_cache = res
	res = _cache
	_verrou.unlock()
	return res


static func _plancher(p: Moderne.Pile) -> void:
	p.boite("acier_noir", Vector3(2.0 * DX - 0.04, 0.05, 2.0 * DZ - 0.04), Vector3(0, Y_PL - 0.025, 0))
	# tube galvanisé du pourtour, coins coupés
	var c: float = 0.10
	var t: Array = [Vector2(DX, DZ - c), Vector2(DX - c, DZ), Vector2(-DX + c, DZ), Vector2(-DX, DZ - c),
		Vector2(-DX, -DZ + c), Vector2(-DX + c, -DZ), Vector2(DX - c, -DZ), Vector2(DX, -DZ + c)]
	for k in range(t.size()):
		var a: Vector2 = t[k]
		var b: Vector2 = t[(k + 1) % t.size()]
		p.barre("galva", Vector3(a.x, Y_PL - 0.03, a.y), Vector3(b.x, Y_PL - 0.03, b.y), 0.055, 0.055)
	for x in [-0.35, 0.35]:
		p.barre("galva", Vector3(x, Y_PL - 0.075, -DZ), Vector3(x, Y_PL - 0.075, DZ), 0.06, 0.05)


## Coquille du toit : bord tombant, dessus bombé, dessous bleu.
static func _toit(p: Moderne.Pile) -> void:
	var anneau: Callable = func(x: float, y: float, z: float, r: float) -> Array:
		return [Vector3(x, y, z - r), Vector3(x - r, y, z), Vector3(-x + r, y, z), Vector3(-x, y, z - r),
			Vector3(-x, y, -z + r), Vector3(-x + r, y, -z), Vector3(x - r, y, -z), Vector3(x, y, -z + r)]
	p.profile("blanc_plaque", [anneau.call(TX, 0.03, TZ, 0.14), anneau.call(TX, 0.10, TZ, 0.14), anneau.call(TX - 0.08, 0.165, TZ - 0.08, 0.13),
		anneau.call(TX - 0.30, Y_TOIT, TZ - 0.30, 0.08)], false)
	var h: Array = anneau.call(TX - 0.30, Y_TOIT, TZ - 0.30, 0.08)
	var b: Array = anneau.call(TX, 0.03, TZ, 0.14)
	var s: Array = anneau.call(TX - 0.16, -0.03, TZ - 0.16, 0.12)
	p.profile("bleu_marine", [s, b], false)
	for k in range(1, 7):
		p.tri("blanc_plaque", [h[0], h[k], h[k + 1]], [Vector3.UP, Vector3.UP, Vector3.UP])
		p.tri("bleu_marine", [s[0], s[k], s[k + 1]], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])


## Montant d'un bout : caisson sombre entre deux rives claires, du plancher au toit, replié sur le toit par un arrondi.
static func _montant(p: Moderne.Pile, sz: float) -> void:
	var z: float = sz * (DZ + 0.045)
	var trace: Array = [[Y_PL - 0.06, 0.0], [-0.06, 0.0]]
	for k in range(1, 6):                                                  # (arrondi au droit du bord du toit)
		var a: float = PI * 0.5 * k / 5.0
		trace.append([-0.06 + 0.27 * sin(a), 0.22 * (1.0 - cos(a))])
	for i in range(trace.size() - 1):
		var a3: Vector3 = Vector3(0, float(trace[i][0]), z + sz * (0.09 - float(trace[i][1])) * (1.0 if i > 0 else 0.0))
		var b3: Vector3 = Vector3(0, float(trace[i + 1][0]), z + sz * (0.09 - float(trace[i + 1][1])))
		p.barre("peinture_anthracite", a3, b3, L_MONTANT - 0.07, E_MONTANT - 0.012, Vector3(0, 0, sz))
		for sx in [-1.0, 1.0]:
			var d: Vector3 = Vector3(sx * (L_MONTANT * 0.5 - 0.02), 0, 0)
			p.barre("galva", a3 + d, b3 + d, 0.045, E_MONTANT, Vector3(0, 0, sz))


## Panneau de garde-corps de a à b : cadre de tube aux angles coupés, grillage.
static func _panneau(p: Moderne.Pile, a: Vector3, b: Vector3) -> void:
	var u: Vector3 = (b - a).normalized()
	var l: float = a.distance_to(b) - 0.03
	var o: Vector3 = a + u * 0.015
	var q: Callable = func(s: float, y: float) -> Vector3: return o + u * s + Vector3(0, y, 0)
	var y0: float = 0.07
	var c: float = 0.09
	var t: Array = [q.call(0.0, y0), q.call(0.0, H_GARDE - c), q.call(c, H_GARDE), q.call(l - c, H_GARDE), q.call(l, H_GARDE - c), q.call(l, y0)]
	for k in range(6):
		p.barre("bleu_marine", t[k], t[(k + 1) % 6], 0.032, 0.032)
	var n: int = maxi(2, int(round(l / PAS)))
	for k in range(1, n):
		p.barre("bleu_marine", q.call(l * k / n, y0), q.call(l * k / n, H_GARDE - (0.02 if k > 1 and k < n - 1 else 0.05)), 0.007, 0.007)
	for k in range(1, 9):
		p.barre("bleu_marine", q.call(0.0, y0 + (H_GARDE - y0) * k / 9.0), q.call(l, y0 + (H_GARDE - y0) * k / 9.0), 0.007, 0.007)


static func poser(v: VehiculeRemontee, hs: float) -> void:
	var mm: Dictionary = maillages()
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	v.add_child(cab)
	VehiculeRemontee._piece_mi(cab, "Coque", mm["caisse"])
	for sz in [-1.0, 1.0]:
		var n: Node3D = Node3D.new()
		n.name = "Vantail%s" % ("Avant" if sz < 0.0 else "Arriere")
		cab.add_child(n)
		n.set_meta("battant", sz * OUVERT)
		VehiculeRemontee._piece_mi(n, "Vantail", mm["porte_m" if sz < 0.0 else "porte_p"])
		n.position = Vector3(DX, Y_PL, sz * DZ)
		v._portes.append([n, n.position, Vector3.ZERO])
		v._numero(cab, "%d" % v.numero, Vector3(0, -0.55, sz * (DZ + 0.182)), 0.0 if sz > 0.0 else PI, 64, 0.0016, Color(0.92, 0.92, 0.90), 0.0, "%d")


## Tube de suspente : droit sous la chape (légèrement rentré), quart de cercle, posé au milieu du toit.
static func trace_suspente(hs: float) -> PackedVector3Array:
	var y_t: float = -hs - 0.10 + Y_TOIT + 0.045
	var r: float = 0.34
	var o: PackedVector3Array = PackedVector3Array([Vector3(X_TUBE - 0.03, -0.30, 0), Vector3(X_TUBE + 0.03, y_t + r, 0)])
	for k in range(1, 9):
		var a: float = PI * 0.5 * k / 8.0
		o.append(Vector3(X_TUBE + 0.03 - r * (1.0 - cos(a)) , y_t + r * (1.0 - sin(a)), 0))
	o.append(Vector3(-0.06, y_t, 0))
	return o


static func suspente(v: VehiculeRemontee, hs: float) -> void:
	var n: Node3D = Node3D.new()
	n.name = "SuspenteModele"
	v.add_child(n)
	RemonteeKit.tube(n, trace_suspente(hs), 0.052, "galva", 12)
	var y_t: float = -hs - 0.10 + Y_TOIT
	RemonteeKit.boite_en(n, Vector3(0.42, 0.05, 0.16), Vector3(0.02, y_t + 0.02, 0), "galva")
	# collier à deux galets, à mi-hauteur : il court dans les guides des ouvrages et des gares
	RemonteeKit.boite_en(n, Vector3(0.20, 0.11, 0.13), Vector3(X_TUBE + 0.012, -0.86, 0), "galva")
	for sx in [-1.0, 1.0]:
		RemonteeKit.cylindre(n, 0.045, 0.045, 0.05, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(X_TUBE + 0.012 + sx * 0.115, -0.86, 0)), "caoutchouc", 12)


static var _corps: ArrayMesh = null


## Pince fixe : étrier boulonné sur le câble entre deux longs cônes, bloc dessous, bras vers la double chape de la suspente.
static func pince(v: VehiculeRemontee) -> void:
	v.pivot = Vector3(X_TUBE, 0.0, 0)
	var n: Node3D = Node3D.new()
	n.name = "Pince"
	v.add_child(n)
	_verrou.lock()
	var m: ArrayMesh = _corps
	_verrou.unlock()
	if m == null:
		m = _dessiner_pince()
		_verrou.lock()
		if _corps == null:
			_corps = m
		m = _corps
		_verrou.unlock()
	VehiculeRemontee._piece_mi(n, "Corps", m)
	v._pince = n
	v._machoire = Node3D.new()
	n.add_child(v._machoire)


static func _dessiner_pince() -> ArrayMesh:
	var p: Moderne.Pile = Moderne.Pile.new()
	const F: String = "acier_noir"
	for sz in [-1.0, 1.0]:
		Ancienne._rond(p, F, Vector3(0, 0.004, sz * 0.09), Vector3(0, 0, sz), [[0.0, 0.046], [0.05, 0.043], [0.34, 0.027], [0.345, 0.018]], 12)
		p.boite("galva", Vector3(0.115, 0.06, 0.05), Vector3(0, 0.022, sz * 0.075))
	p.boite(F, Vector3(0.10, 0.10, 0.20), Vector3(0.0, 0.02, 0))
	p.boite(F, Vector3(0.11, 0.045, 0.17), Vector3(0.05, -0.055, 0))
	p.boite("galva", Vector3(0.085, 0.16, 0.10), Vector3(0.085, -0.13, 0))
	p.boite("galva", Vector3(0.27, 0.055, 0.12), Vector3(0.20, -0.20, 0))
	for x in [X_TUBE - 0.075, X_TUBE + 0.065]:                               # double chape et son axe
		p.boite("galva", Vector3(0.028, 0.13, 0.11), Vector3(x, -0.255, 0))
	Ancienne._rond(p, F, Vector3(X_TUBE - 0.115, -0.275, 0), Vector3.RIGHT, [[0.0, 0.030], [0.215, 0.030]], 12)
	Ancienne._rond(p, F, Vector3(X_TUBE + 0.10, -0.275, 0), Vector3.RIGHT, [[0.0, 0.046], [0.018, 0.046]], 6)
	Ancienne._rond(p, "galva", Vector3(X_TUBE - 0.05, -0.285, 0), Vector3.RIGHT, [[0.0, 0.062], [0.09, 0.062]], 14)
	return p.maillage(func(m: String) -> Material: return _matiere(m))
