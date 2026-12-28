class_name GareGarage
extends RefCounted
## Garage de cabines dans une aile de gare (clé « garage » d'une aile, GareFunitel) : corps creux et vitré, plancher au
## niveau du quai, voies de rangement en acier pendues au toit, cabines en réserve dessus, ouvert sur la halle au-delà du
## mur de façade. Tracé des voies d'après les plans d'époque (Perdrix 1974), ramené aux cotes de l'aile :
##   aile plus longue que large (gare du bas) : quatre voies le long de la ligne ; la première part du brin d'arrivée, la
##   deuxième et la troisième se rejoignent au fond, la quatrième suit le mur du fond jusqu'au contour ;
##   aile plus large (gare du haut) : quatre voies en travers, prises au contour et au brin d'arrivée, reliées au bout.
## Aiguillages, chaînes anti-retour (rouges) ; atelier et cabine d'essai sans vitres (gare du bas, place ESTIMÉE).
##   {"y": plancher (m au-dessus du sol de l'aile), "voies": nombre de voies, "cabines": nombre, "plein": [largeur, h] pan
##    plein de la façade, contre la halle, "plein_m": matière}
## Repère : celui de l'aile (x en travers, z le long). La halle est du côté cote_halle, sa voie d'arrivée la plus proche.

const Cabine: GDScript = preload("res://scripts/cabine_1974.gd")
const PAS: float = 2.15                    # m entre deux cabines rangées, tampon contre tampon
const Y_RAIL: float = 3.86                 # rail au-dessus du plancher : la hauteur du second rail, au contour
const HS: float = 1.50                     # pince → toit, comme en ligne
const PORTEE: float = 170.0                # m : au-delà, l'intérieur ne se voit plus derrière les vitres
const X_ARRIVEE: float = 3.0               # brin d'arrivée et contour, repère de la gare (voie de 6 m)
const Z_CONTOUR: float = 24.0
const Z_OUVERTURE: float = 10.0            # le mur de la halle ferme les dix premiers mètres (plan)


static func plancher(a: Dictionary) -> float:
	return float((a["garage"] as Dictionary).get("y", 0.0))


## Aile plus large que longue : voies en travers.
static func travers(a: Dictionary) -> bool:
	return float(a["l"]) > float(a["p"])


## Point du plan : t mètres depuis la halle, b mètres depuis le mur du fond, à la hauteur du rail.
static func _pt(a: Dictionary, t: float, b: float) -> Vector3:
	return Vector3(cote_halle(a) * (float(a["l"]) * 0.5 - t), plancher(a) + Y_RAIL, float(a["p"]) * 0.5 - b)


## Point du repère de la gare (x, z depuis le nez), ramené dans l'aile, à la hauteur du rail.
static func _halle(a: Dictionary, x: float, z: float) -> Vector3:
	return Vector3(x - float(a["x"]), plancher(a) + Y_RAIL, z - float(a["z"]))


## Voies de rangement : [bout ouvert, buttoir], hauteur du rail. Écarts lus sur les plans, en parts de l'aile.
static func voies(a: Dictionary) -> Array:
	var l: float = a["l"]
	var p: float = a["p"]
	if travers(a):
		var o: Array = []
		for k in [0.65, 0.876, 0.423]:
			o.append(PackedVector3Array([_pt(a, l - 3.6, float(k) * p), _pt(a, 1.3, float(k) * p)]))
		return o
	var o2: Array = []
	for k in [0.617, 0.895, 0.383, 0.117]:
		o2.append(PackedVector3Array([_pt(a, float(k) * l, 8.0 if k < 0.2 else 6.0), _pt(a, float(k) * l, p - 1.9)]))
	return o2


## Rails de liaison (lignes brisées), aiguillages (points), chaînes anti-retour ([de, à]).
static func liaisons(a: Dictionary) -> Dictionary:
	var l: float = a["l"]
	var p: float = a["p"]
	var s: float = cote_halle(a)
	if travers(a):
		var f: float = l - 1.5
		var b0: float = 0.197 * p
		var b1: float = 0.423 * p
		var b2: float = 0.65 * p
		var b3: float = 0.876 * p
		var u: PackedVector3Array = PackedVector3Array()
		for i in range(9):
			var g: float = PI * i / 8.0
			u.append(_pt(a, l - 3.6 + sin(g) * (b2 - b1) * 0.5, lerpf(b1, b2, 0.5 - 0.5 * cos(g))))
		return {"rails": [_courbe(_halle(a, -s * 0.6, Z_CONTOUR + X_ARRIVEE + 0.4), _halle(a, -s * 3.4, Z_CONTOUR + X_ARRIVEE + 0.6), _pt(a, -2.0, b0), _pt(a, 1.3, b0)),
				PackedVector3Array([_pt(a, 1.3, b0), _pt(a, f - 1.0, b0), _pt(a, f, b0 + 1.0), _pt(a, f, b3 - 1.0), _pt(a, f - 1.0, b3), _pt(a, l - 3.6, b3)]),
				_courbe(_halle(a, -s * (X_ARRIVEE + 0.3), Z_CONTOUR - 1.0), _halle(a, -s * (X_ARRIVEE + 0.6), Z_CONTOUR + 1.4), _pt(a, -1.0, b1), _pt(a, 1.3, b1)),
				PackedVector3Array([_pt(a, l - 3.6, b1), _pt(a, f - 0.6, b1 - 0.2), _pt(a, f, b1 - 0.9)]), u],
			"aiguillages": [_halle(a, -s * 0.6, Z_CONTOUR + X_ARRIVEE + 0.4), _halle(a, -s * (X_ARRIVEE + 0.3), Z_CONTOUR - 1.0), _pt(a, l - 3.6, b1), _pt(a, f, b1 - 0.9)],
			"chaines": [[_pt(a, l * 0.35, b1), _pt(a, l * 0.60, b1)], [_pt(a, l * 0.12, b2), _pt(a, l * 0.37, b2)]]}
	var t1: float = 0.117 * l
	var t2: float = 0.383 * l
	var t3: float = 0.617 * l
	var t4: float = 0.895 * l
	var d: PackedVector3Array = PackedVector3Array()
	for i in range(11):
		var g: float = PI * i / 10.0
		d.append(_pt(a, lerpf(t2, t3, 0.5 - 0.5 * cos(g)), 6.0 - sin(g) * 2.0))
	var br: PackedVector3Array = PackedVector3Array()
	var q0: Vector3 = _halle(a, -s * (X_ARRIVEE + 0.3), 0.0)
	var q1: Vector3 = _pt(a, t1, 8.0)
	q0.z = q1.z
	for i in range(11):
		var g: float = PI * i / 10.0
		br.append(Vector3(lerpf(q0.x, q1.x, 0.5 - 0.5 * cos(g)), q1.y, q1.z + sin(g) * 2.2))
	var fond: float = _pt(a, 0.0, 1.8).z
	var ai: Vector3 = _halle(a, -s * 1.3, 0.0)
	ai.z = fond
	var bout: Vector3 = _halle(a, s * 4.2, 0.0)
	bout.z = fond
	var c0: Vector3 = _halle(a, s * 1.75, Z_CONTOUR + sqrt(pow(X_ARRIVEE + 0.43, 2.0) - 1.75 * 1.75))
	return {"rails": [d, br, PackedVector3Array([_pt(a, t4, 6.0), _pt(a, t4, 3.4), _pt(a, t4 - 2.6, 1.8), ai, bout]), PackedVector3Array([ai, c0])],
		"aiguillages": [br[0], ai, c0], "chaines": [[_pt(a, t2, p * 0.42), _pt(a, t2, p * 0.55)], [_pt(a, t4, p * 0.42), _pt(a, t4, p * 0.55)]]}


## Courbe de Bézier de p à q, tangente aux deux points de contrôle.
static func _courbe(p: Vector3, c: Vector3, e: Vector3, q: Vector3) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	for i in range(11):
		o.append(p.bezier_interpolate(c, e, q, i / 10.0))
	return o


## Places de rangement (axe de la pince ; z le long de la voie), les plus proches du buttoir d'abord, voie après voie.
static func places(a: Dictionary) -> Array:
	var o: Array = []
	for v in voies(a):
		var b: Vector3 = v[1]
		var d: Vector3 = ((v[0] as Vector3) - b)
		var l: float = d.length()
		d /= l
		for k in range(int(l / PAS)):
			o.append(Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), b + d * (0.9 + k * PAS)))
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
	RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.1, 0.24, 2.0 * hz - 0.1), Vector3(0, y - 0.12, 0), "beton_use")
	# poteaux et poutres du toit
	var np: int = maxi(1, int(round(2.0 * hz / 7.5)))
	for i in range(np + 1):
		var z: float = lerpf(-hz + 0.5, hz - 0.5, float(i) / np)
		RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.4, 0.34, 0.22), Vector3(0, H - 0.22, z), "acier_noir")
	# rails, suspentes en équerre (dans la halle, elles montent à sa charpente)
	var li: Dictionary = liaisons(a)
	var rails: Array = voies(a)
	rails.append_array(li["rails"])
	for v in rails:
		var reste: float = 0.6
		for i in range((v as PackedVector3Array).size() - 1):
			var p: Vector3 = v[i]
			var q: Vector3 = v[i + 1]
			var d: Vector3 = (q - p).normalized()
			var o: Vector3 = d.cross(Vector3.UP).normalized()
			RemonteeKit.poutre(n, p + o * 0.22 - d * 0.03, q + o * 0.22 + d * 0.03, 0.10, 0.16, acier)
			var l: float = p.distance_to(q)
			while reste < l:
				var c: Vector3 = p + d * reste + o * 0.40
				var haut: float = H + 0.02 if absf(c.x) < hx else c.y + 2.20
				RemonteeKit.boite_en(n, Vector3(0.12, haut - c.y + 0.05, 0.12), Vector3(c.x, (haut + c.y) * 0.5, c.z), acier)
				RemonteeKit.poutre(n, c - o * 0.20, c + o * 0.04, 0.10, 0.12, acier)
				reste += 3.0
			reste -= l
	for q in li["aiguillages"]:
		RemonteeKit.boite_en(n, Vector3(0.34, 0.24, 0.46), (q as Vector3) + Vector3(0, 0.50, 0), "vert_bouteille")
		RemonteeKit.boite_en(n, Vector3(0.10, 0.30, 0.10), (q as Vector3) + Vector3(0, 0.25, 0), "vert_bouteille")
	for c in li["chaines"]:
		var m: Vector3 = Vector3(0, 0.55, 0)
		for s in [-0.09, 0.09]:
			var e: Vector3 = ((c[1] as Vector3) - (c[0] as Vector3)).normalized().cross(Vector3.UP) * s
			RemonteeKit.poutre(n, (c[0] as Vector3) + m + e, (c[1] as Vector3) + m + e, 0.03, 0.16, "rouge_carmin")
		for k in range(9):
			RemonteeKit.boite_en(n, Vector3(0.05, 0.10, 0.05), (c[0] as Vector3).lerp(c[1], (k + 0.5) / 9.0) + Vector3(0, 0.44, 0), "acier_noir")
	var l2: Array = places(a)
	for i in range(mini(int(g.get("cabines", 0)), l2.size())):
		_cabine(n, l2[i], livree)
	if travers(a):
		_mur_quai(n, a)
	else:
		_atelier(n, a, livree)
		for t in [0.25, 0.75]:
			for k in range(3):
				neon(n, _pt(a, t * float(a["l"]), (k + 0.5) * float(a["p"]) / 3.0) * Vector3(1, 0, 1) + Vector3(0, H - 0.48, 0))
	MeshMerge.merge(n, [], "Garage")
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = PORTEE


## Réglette à tube fluorescent, dans le sens z.
static func neon(n: Node3D, p: Vector3) -> void:
	RemonteeKit.boite_en(n, Vector3(0.14, 0.06, 1.30), p + Vector3(0, 0.05, 0), "blanc_use")
	RemonteeKit.boite_en(n, Vector3(0.07, 0.04, 1.20), p, "neon")


## Gare du haut : porte et rideau métallique dans le mur de la halle, en face du garage, derrière les deux voies (photo ; places ESTIMÉES).
static func _mur_quai(n: Node3D, a: Dictionary) -> void:
	var s: float = cote_halle(a)
	var y: float = plancher(a)
	var x: float = s * 7.44                   # nu intérieur du mur, repère de la gare
	var au: Callable = func(dx: float, h: float, z: float) -> Vector3:
		var p: Vector3 = _halle(a, x - s * dx, z)
		return Vector3(p.x, y + h, p.z)
	RemonteeKit.boite_en(n, Vector3(0.05, 2.36, 3.20), au.call(0.02, 1.18, 10.65), "tole_grise")
	for k in range(18):
		RemonteeKit.boite_en(n, Vector3(0.05, 0.085, 3.10), au.call(0.055, 0.10 + 0.13 * k, 10.65), "galva_patine")
	RemonteeKit.boite_en(n, Vector3(0.30, 0.30, 3.40), au.call(0.13, 2.50, 10.65), "galva_patine")
	for z in [9.0, 12.3]:
		RemonteeKit.boite_en(n, Vector3(0.12, 2.40, 0.10), au.call(0.06, 1.20, z), "galva_sombre")
	RemonteeKit.boite_en(n, Vector3(0.07, 2.10, 1.00), au.call(0.03, 1.05, 7.4), "galva_sombre")
	RemonteeKit.boite_en(n, Vector3(0.05, 2.02, 0.88), au.call(0.08, 1.02, 7.4), "blanc_use")
	RemonteeKit.boite_en(n, Vector3(0.06, 0.03, 0.12), au.call(0.13, 1.05, 7.75), "acier_noir")


## Atelier, au bout vitré de la première voie : la cabine d'essai (pinces rouges, sans vitres ni fermeture des portes),
## établi, étagère, fût bleu (photos ; place ESTIMÉE).
static func _atelier(n: Node3D, a: Dictionary, livree: String) -> void:
	var t: float = 0.117 * float(a["l"])
	var p: float = a["p"]
	var c: Vector3 = _pt(a, t, p - 5.6)
	_cabine(n, Transform3D(Basis.IDENTITY, c), livree, true)
	var y: float = plancher(a)
	var s: float = cote_halle(a)
	var e: Vector3 = _pt(a, t, p - 1.0)
	RemonteeKit.boite_en(n, Vector3(2.4, 0.08, 0.7), Vector3(e.x, y + 0.90, e.z), "bois_blond")
	for q in [-1.1, 1.1]:
		RemonteeKit.boite_en(n, Vector3(0.08, 0.86, 0.6), Vector3(e.x + q, y + 0.43, e.z), "acier_noir")
	RemonteeKit.boite_en(n, Vector3(0.30, 0.22, 0.24), Vector3(e.x - 0.6, y + 1.05, e.z), "bleu_moteur")
	for k in range(3):
		RemonteeKit.boite_en(n, Vector3(1.6, 0.04, 0.45), Vector3(e.x - s * 3.0, y + 0.5 + 0.55 * k, e.z), "tole_grise")
	for q in [-0.78, 0.78]:
		RemonteeKit.boite_en(n, Vector3(0.05, 1.75, 0.45), Vector3(e.x - s * 3.0 + q, y + 0.87, e.z), "tole_grise")
	RemonteeKit.cylindre(n, 0.29, 0.29, 0.88, Transform3D(Basis.IDENTITY, Vector3(e.x - s * 1.7, y + 0.44, e.z + 0.2)), "bleu_moteur", 16)


## Cabine rangée : caisse, vantaux fermés, cadre du toit et suspente. `x` : axe de la pince, z le long de la voie.
## `essai` : la cabine d'essai, sans vitres, portes ouvertes, pinces rouges.
static func _cabine(n: Node3D, x: Transform3D, livree: String, essai: bool = false) -> void:
	var mm: Dictionary = Cabine.maillages("cabine_omega4", livree)
	var c: Node3D = Node3D.new()
	c.transform = x
	n.add_child(c)
	for k in mm:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _sans_vitres(mm[k], livree) if essai else mm[k]
		mi.position = Vector3(0, -HS - 0.10, 0)
		if essai and k != "caisse":
			mi.position += Vector3(Cabine.DEBOITE, 0, -0.40 if k == "porte_m" else 0.40)
		c.add_child(mi)
	for z in [-0.58, 0.58]:
		RemonteeKit.boite_en(c, Vector3(0.60, 0.13, 0.05), Vector3(0, -HS + 0.055, z), "blanc_plaque")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(c, Vector3(0.07, 0.10, 1.20), Vector3(sx * 0.26, -HS + 0.03, 0), "blanc_plaque")
	RemonteeKit.tube(c, PackedVector3Array([Vector3(0.36, 0.02, 0), Vector3(0.36, -HS + 0.46, 0), Vector3(0.27, -HS + 0.22, 0), Vector3(0.04, -HS + 0.14, 0), Vector3(-0.10, -HS + 0.14, 0)]), 0.052, "blanc_plaque", 8)
	RemonteeKit.boite_en(c, Vector3(0.16, 0.12, 1.10), Vector3(0.18, 0.10, 0), "blanc_plaque")
	for z in [-0.34, 0.34]:
		RemonteeKit.boite_en(c, Vector3(0.13, 0.11, 0.30), Vector3(0.17, 0.20, z), "rouge_val" if essai else "rouille")


static func _sans_vitres(m: ArrayMesh, livree: String) -> ArrayMesh:
	var vitre: Material = Cabine._matiere("vitre", "cabine_omega4", livree)
	var o: ArrayMesh = ArrayMesh.new()
	for i in range(m.get_surface_count()):
		if m.surface_get_material(i) == vitre:
			continue
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
		o.surface_set_material(o.get_surface_count() - 1, m.surface_get_material(i))
	return o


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
	var l: Array = places(a)
	var t: Vector3 = Vector3(1.95, 2.3, 1.7) if travers(a) else Vector3(1.7, 2.3, 1.95)
	for i in range(mini(int((a["garage"] as Dictionary).get("cabines", 0)), l.size())):
		o.append([t, Vector3((l[i] as Transform3D).origin.x, y + 1.25, (l[i] as Transform3D).origin.z)])
	if not travers(a):
		var c: Vector3 = _pt(a, 0.117 * float(a["l"]), float(a["p"]) - 5.6)
		o.append([Vector3(1.7, 2.3, 1.95), Vector3(c.x, y + 1.25, c.z)])
	return o


## Bandes du mur de la halle, coupées au toit du garage : ouvertes jusque-là, le mur ne cache ni ne perce les rails.
static func bandes_mur(l: Array, a: Dictionary) -> Array:
	var ha: float = float(a.get("y", 0.0)) + float(a["h"])
	var o: Array = []
	var y: float = 0.0
	var ouvertes: int = 0
	for b in l:
		var h: float = b["h"]
		var b0: Dictionary = (b as Dictionary).duplicate()
		if y + h > ha + 0.2 and y < ha - 0.2:
			var k: float = (ha - y) / h
			var b1: Dictionary = b0.duplicate()
			b1["h"] = ha - y
			b0["h"] = h - (ha - y)
			if b.has("dx"):
				b1["dx"] = float(b["dx"]) * k
				b0["dx"] = float(b["dx"]) * (1.0 - k)
			o.append(b1)
			ouvertes = o.size()
		elif y + h <= ha + 0.2:
			ouvertes = o.size() + 1
		o.append(b0)
		y += h
	(o[0] as Dictionary)["ouvertes"] = ouvertes
	return o


## Bouts pleins du mur de la halle le long du garage : [z0, z1] ; ouvert entre les deux (plan).
static func bouts_mur(a: Dictionary, z0: float, z1: float) -> Array:
	var de: float = maxf(Z_OUVERTURE, float(a["z"]) - float(a["p"]) * 0.5 + 0.3)
	return [[z0, de], [minf(z1 - 0.3, float(a["z"]) + float(a["p"]) * 0.5 - 0.3), z1]]


## Côté de l'aile tourné vers la halle (+1 : x croissants).
static func cote_halle(a: Dictionary) -> float:
	return 1.0 if float(a["x"]) < 0.0 else -1.0
