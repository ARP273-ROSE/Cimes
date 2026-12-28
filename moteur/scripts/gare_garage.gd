class_name GareGarage
extends RefCounted
## Garage de cabines dans une aile de gare (clé « garage » d'une aile, GareFunitel) : corps creux et vitré, plancher au
## niveau du quai, voies de rangement en acier pendues au toit, cabines en réserve dessus. On y entre par la porte de côté
## de la halle. D'après photos (Perdrix 1974) ; plan des voies simplifié, cotes ESTIMÉES.
##   {"y": plancher (m au-dessus du sol de l'aile), "voies": nombre de voies, "cabines": nombre, "plein": [largeur, h] pan
##    plein de la façade, contre la halle, "plein_m": matière}
## Repère : celui de l'aile (x en travers, z le long). La fermeture de la station rangera les véhicules sur voies().

const Cabine: GDScript = preload("res://scripts/cabine_1974.gd")
const PAS: float = 2.15                    # m entre deux cabines rangées, tampon contre tampon
const Y_RAIL: float = 3.45                 # rail au-dessus du plancher
const PORTEE: float = 170.0                # m : au-delà, l'intérieur ne se voit plus derrière les vitres
const MARGE: float = 1.9


static func plancher(a: Dictionary) -> float:
	return float((a["garage"] as Dictionary).get("y", 0.0))


## Voies de rangement : une ligne brisée par voie, de l'aiguillage au buttoir (hauteur du rail).
static func voies(a: Dictionary) -> Array:
	var g: Dictionary = a["garage"]
	var n: int = maxi(1, int(g.get("voies", 2)))
	var hx: float = float(a["l"]) * 0.5 - MARGE
	var hz: float = float(a["p"]) * 0.5 - MARGE
	var y: float = plancher(a) + Y_RAIL
	var o: Array = []
	for i in range(n):
		var x: float = lerpf(-hx, hx, (i + 0.5) / n)
		o.append(PackedVector3Array([Vector3(x, y, hz), Vector3(x, y, -hz)]))
	return o


## Places de rangement, les plus proches du buttoir d'abord, voie après voie.
static func places(a: Dictionary) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	for v in voies(a):
		var b: Vector3 = v[1]
		var l: float = (v[0] as Vector3).distance_to(b)
		for k in range(int(l / PAS)):
			o.append(b + Vector3(0, 0, 0.9 + k * PAS))
	return o


static func construire(w: Node3D, a: Dictionary, acier: String, livree: String) -> void:
	var g: Dictionary = a["garage"]
	var n: Node3D = Node3D.new()
	n.name = "Garage"
	w.add_child(n)
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var y: float = plancher(a)
	var H: float = a["h"]
	RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.1, 0.24, 2.0 * hz - 0.1), Vector3(0, y - 0.12, 0), "beton")
	# poteaux et poutres du toit
	var np: int = maxi(1, int(round(2.0 * hz / 7.5)))
	for i in range(np + 1):
		var z: float = lerpf(-hz + 0.5, hz - 0.5, float(i) / np)
		RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.4, 0.34, 0.22), Vector3(0, H - 0.22, z), "acier_noir")
	# voies : rail, suspentes, traverses
	var vs: Array = voies(a)
	for v in vs:
		var p: Vector3 = v[0]
		var q: Vector3 = v[1]
		RemonteeKit.poutre(n, p + Vector3(0.22, 0, 0), q + Vector3(0.22, 0, 0), 0.10, 0.16, acier)
		var k: int = maxi(2, int(round(p.distance_to(q) / 3.6)))
		for i in range(k + 1):
			var c: Vector3 = p.lerp(q, float(i) / k) + Vector3(0.22, 0, 0)
			RemonteeKit.boite_en(n, Vector3(0.12, H - 0.3 - c.y, 0.12), Vector3(c.x + 0.16, (H - 0.3 + c.y) * 0.5, c.z), acier)
			RemonteeKit.boite_en(n, Vector3(0.24, 0.10, 0.12), Vector3(c.x + 0.08, c.y, c.z), acier)
	# rail de liaison devant l'aiguillage
	if vs.size() > 1:
		var d: Vector3 = vs[0][0]
		var e: Vector3 = vs[vs.size() - 1][0]
		RemonteeKit.poutre(n, d + Vector3(0, 0, 0.4), e + Vector3(0, 0, 0.4), 0.10, 0.16, acier)
	var l: PackedVector3Array = places(a)
	for i in range(mini(int(g.get("cabines", 0)), l.size())):
		_cabine(n, l[i], livree)
	MeshMerge.merge(n, [], "Garage")
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = PORTEE


## Cabine rangée : caisse, vantaux fermés, cadre du toit et suspente. `p` : axe de la pince.
static func _cabine(n: Node3D, p: Vector3, livree: String) -> void:
	var mm: Dictionary = Cabine.maillages("cabine_omega4", livree)
	var c: Node3D = Node3D.new()
	c.position = p
	n.add_child(c)
	const HS: float = 1.10
	for k in mm:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mm[k]
		mi.position = Vector3(0, -HS - 0.10, 0)
		c.add_child(mi)
	for z in [-0.58, 0.58]:
		RemonteeKit.boite_en(c, Vector3(0.60, 0.13, 0.05), Vector3(0, -HS + 0.055, z), "blanc_plaque")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(c, Vector3(0.07, 0.10, 1.20), Vector3(sx * 0.26, -HS + 0.03, 0), "blanc_plaque")
	RemonteeKit.tube(c, PackedVector3Array([Vector3(0.36, 0.02, 0), Vector3(0.36, -HS + 0.46, 0), Vector3(0.27, -HS + 0.22, 0), Vector3(0.04, -HS + 0.14, 0), Vector3(-0.10, -HS + 0.14, 0)]), 0.052, "blanc_plaque", 8)
	RemonteeKit.boite_en(c, Vector3(0.16, 0.12, 1.10), Vector3(0.18, 0.10, 0), "blanc_plaque")


## Collisions, repère de l'aile : étage du dessous, trois murs (le quatrième est celui de la halle), cabines.
static func boites(a: Dictionary) -> Array:
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var y: float = plancher(a)
	var H: float = a["h"]
	var s: float = cote_halle(a)
	var o: Array = [[Vector3(2.0 * hx, y + 3.0, 2.0 * hz), Vector3(0, (y - 3.0) * 0.5, 0)]]
	var h: float = H - y
	o.append([Vector3(0.3, h, 2.0 * hz), Vector3(-s * hx, y + h * 0.5, 0)])
	for sz in [-1.0, 1.0]:
		o.append([Vector3(2.0 * hx, h, 0.3), Vector3(0, y + h * 0.5, sz * hz)])
	var l: PackedVector3Array = places(a)
	for i in range(mini(int((a["garage"] as Dictionary).get("cabines", 0)), l.size())):
		o.append([Vector3(1.7, 2.3, 1.95), Vector3(l[i].x, y + 1.25, l[i].z)])
	return o


## Côté de l'aile tourné vers la halle (+1 : x croissants).
static func cote_halle(a: Dictionary) -> float:
	return 1.0 if float(a["x"]) < 0.0 else -1.0
