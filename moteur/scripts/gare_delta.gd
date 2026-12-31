extends RefCounted
## Gare motrice et tension « Delta » (Poma, années 1980) en HAUT d'un télésiège à pinces fixes, renvoi fixe en bas :
## réglage « modele_gares » = « delta_amont ». D'après photos (télésiège de 1983) et la photo aérienne IGN de 2013 pour les
## longueurs (premier cadre à 10 m de la poulie, capsule de 8 m) ; les autres cotes sont ESTIMÉES.
##   deux grands cadres en A (le delta) : pieds hors du passage des sièges, sommet au-dessus de la capsule ; le premier porte
##   la dernière batterie de galets de la ligne ; plate-forme entre eux, sur deux longerons ; capsule vitrée en berceau dans
##   le sens de la ligne, bouts blancs ; quatre jambes derrière, hors de la boucle des sièges.
## Au bas de la ligne : le renvoi à roue plate sur fût carré (GareTsfRenvoi).

const NOM: String = "delta_amont"
const X_PIED: float = 5.2                 # demi-écart des pieds
const DY_PLANCHER: float = 1.72           # plancher de la capsule au-dessus du câble (le bâti de la poulie est dessous)
const AVANT: float = 4.5                  # capsule : devant l'axe de la poulie, derrière
const ARRIERE: float = 3.5
const R_CAPSULE: float = 1.55
const H_MUR: float = 0.55                 # partie droite sous le berceau
const ACIER: String = "peinture_anthracite"


static func voulue(l: LigneRemontee) -> bool:
	return l.famille.begins_with("siege_fixe") and String(l.reglage("modele_gares", "")) == NOM


## Abscisse du premier cadre devant la poulie : au droit de la batterie de nez.
static func _b_cadre(l: LigneRemontee) -> float:
	return -(l.l_gare + maxf(float(l._h_nez[1]), 1.5))


static func _sommets(l: LigneRemontee) -> Array:
	return [[_b_cadre(l), l.H_CABLE_GARE + 4.9], [-3.6, l.H_CABLE_GARE + 4.6]]


## Pieds [x, b] des jambes (dessin et collisions).
static func pieds(l: LigneRemontee) -> Array:
	var o: Array = []
	for sx in [-1.0, 1.0]:
		for q in _sommets(l):
			o.append(Vector2(sx * X_PIED, float(q[0])))
		o.append(Vector2(sx * 4.9, 2.2))
	return o


static func construire(l: LigneRemontee, g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var H: float = l.H_CABLE_GARE
	var yp: float = H + DY_PLANCHER
	var Z := func(b: float) -> float: return zc + sg * b
	for q in _sommets(l):
		var z: float = Z.call(float(q[0]))
		var ys: float = q[1]
		var X := func(y: float) -> float: return X_PIED * (1.0 - y / ys)
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(g, Vector3(sx * X_PIED, 0.0, z), Vector3(sx * 0.06, ys, z), 0.30, 0.34, ACIER, Vector3.BACK)
			RemonteeKit.boite_en(g, Vector3(1.0, 1.4, 1.2), Vector3(sx * (X_PIED + 0.1), -0.55, z), "beton")
		# entrait haut, et traverse au-dessus du câble (elle porte les longerons, et les galets au premier cadre)
		var yh: float = H + 3.0
		RemonteeKit.boite_en(g, Vector3(2.0 * X.call(yh), 0.18, 0.18), Vector3(0, yh, z), ACIER)
		RemonteeKit.boite_en(g, Vector3(2.0 * X.call(yp - 0.45) + 0.2, 0.30, 0.26), Vector3(0, yp - 0.45, z), ACIER)
	# potelets du premier cadre : du sol à la traverse, dehors
	var z1: float = Z.call(_b_cadre(l))
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.26, yp - 0.1, 0.26), Vector3(sx * 4.35, (yp - 0.1) * 0.5, z1), ACIER)
		RemonteeKit.boite_en(g, Vector3(2.0, 0.22, 0.22), Vector3(sx * 3.45, yp - 0.45, z1), ACIER)
		# longerons du premier cadre au bout de la capsule
		RemonteeKit.poutre(g, Vector3(sx * 1.2, yp - 0.22, z1), Vector3(sx * 1.2, yp - 0.22, Z.call(ARRIERE + 0.6)), 0.18, 0.30, ACIER, Vector3.UP)
		# jambes arrière, hors de la boucle des sièges, et leur traverse
		RemonteeKit.poutre(g, Vector3(sx * 4.9, 0.0, Z.call(2.2)), Vector3(sx * 3.5, yp + 0.1, Z.call(1.2)), 0.30, 0.32, ACIER, Vector3.BACK)
		RemonteeKit.boite_en(g, Vector3(1.0, 1.4, 1.2), Vector3(sx * 5.0, -0.55, Z.call(2.2)), "beton")
	RemonteeKit.boite_en(g, Vector3(7.2, 0.28, 0.26), Vector3(0, yp - 0.22, Z.call(1.2)), ACIER)
	for sx in [-1.0, 1.0]:
		# suspentes de la batterie de galets
		RemonteeKit.boite_en(g, Vector3(0.18, 1.7, 0.22), Vector3(sx * 0.95, H + 0.45, z1), ACIER)
	_capsule(l, g, yp, Z, sg)
	# plate-forme arrière à garde-corps
	var za: float = Z.call(ARRIERE)
	var zb: float = Z.call(ARRIERE + 0.9)
	RemonteeKit.boite_en(g, Vector3(3.4, 0.06, 0.9), Vector3(0, yp - 0.03, (za + zb) * 0.5), "caillebotis")
	for y in [0.55, 1.05]:
		RemonteeKit.barre(g, Vector3(-1.65, yp + y, zb), Vector3(1.65, yp + y, zb), 0.022, "galva", 5)
		for sx in [-1.65, 1.65]:
			RemonteeKit.barre(g, Vector3(sx, yp + y, za), Vector3(sx, yp + y, zb), 0.022, "galva", 5)
	for k in range(5):
		RemonteeKit.barre(g, Vector3(lerpf(-1.65, 1.65, k / 4.0), yp, zb), Vector3(lerpf(-1.65, 1.65, k / 4.0), yp + 1.05, zb), 0.022, "galva", 5)
	# plaque du constructeur (dessinée ici : jaune, bout blanc)
	RemonteeKit.boite_en(g, Vector3(1.7, 0.55, 0.03), Vector3(0.25, yp + 0.80, zb + sg * 0.03), "jaune_securite")
	RemonteeKit.boite_en(g, Vector3(0.55, 0.55, 0.031), Vector3(-0.85, yp + 0.80, zb + sg * 0.03), "blanc_plaque")
	var t: MeshInstance3D = RemonteeKit.texte_fige(g, "POMA", 90, 0.0014, Color(0.05, 0.15, 0.45))
	t.position = Vector3(-0.85, yp + 0.80, zb + sg * 0.05)
	t.rotation.y = 0.0 if sg > 0.0 else PI
	# échelle orange le long d'une jambe du second cadre, matelas orange au pied
	var q2: Array = _sommets(l)[1]
	var z2: float = Z.call(float(q2[0]) + 0.28)
	var sxl: float = -signf(l._x_brin(true))
	var a: Vector3 = Vector3(sxl * X_PIED, 0.0, z2)
	var b2: Vector3 = Vector3(sxl * X_PIED * (1.0 - yp / float(q2[1])), yp, z2)
	for d in [-0.17, 0.17]:
		RemonteeKit.barre(g, a + Vector3(d, 0, 0), b2 + Vector3(d, 0, 0), 0.022, "orange_perche", 5)
	var n: int = int(a.distance_to(b2) / 0.3)
	for k in range(1, n):
		var p: Vector3 = a.lerp(b2, float(k) / n)
		RemonteeKit.barre(g, p - Vector3(0.17, 0, 0), p + Vector3(0.17, 0, 0), 0.013, "orange_perche", 4)
	var dj: Vector3 = Vector3(-sxl * X_PIED, float(q2[1]), 0.0).normalized()
	RemonteeKit.coussin(g, Vector3(0.62, 1.5, 0.66), Transform3D(Basis(dj.cross(Vector3.BACK), dj, Vector3.BACK), Vector3(sxl * X_PIED, 0, Z.call(float(q2[0]))) + dj * 0.95), "mousse_orange", 0.08)


## Berceau vitré entre des arceaux clairs, bouts blancs à grande baie, machine dedans.
static func _capsule(l: LigneRemontee, g: Node3D, yp: float, Z: Callable, sg: float) -> void:
	var r: float = R_CAPSULE
	var n: int = 10
	var prof: Array = [Vector2(-r, 0.0)]
	for k in range(n + 1):
		var a: float = PI - PI * k / n
		prof.append(Vector2(cos(a) * r, H_MUR + sin(a) * r))
	prof.append(Vector2(r, 0.0))
	var z0: float = Z.call(-AVANT)
	var z1: float = Z.call(ARRIERE)
	var c: Vector3 = Vector3(0, yp + H_MUR, (z0 + z1) * 0.5)
	RemonteeKit.boite_en(g, Vector3(2.0 * r + 0.2, 0.10, absf(z1 - z0)), Vector3(0, yp - 0.05, c.z), "blanc_plaque")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sb := SurfaceTool.new()
	sb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dz: Vector3 = Vector3(0, 0, z1 - z0)
	for k in range(prof.size() - 1):
		var p: Vector3 = Vector3(prof[k].x, yp + prof[k].y, z0)
		var q: Vector3 = Vector3(prof[k + 1].x, yp + prof[k + 1].y, z0)
		var nn: Vector3 = Vector3(p.x + q.x, p.y + q.y - 2.0 * c.y, 0.0).normalized() if k > 0 and k < prof.size() - 2 else Vector3(signf(p.x), 0, 0)
		var s: SurfaceTool = sb if k == 0 or k == prof.size() - 2 else st
		LigneRemontee.GareAlpha._tri(s, p, q, q + dz, nn)
		LigneRemontee.GareAlpha._tri(s, p, q + dz, p + dz, nn)
		for e in [[z0, -sg], [z1, sg]]:
			var o: Vector3 = Vector3(0, yp + 0.2, float(e[0]))
			LigneRemontee.GareAlpha._tri(sb, o, Vector3(p.x, p.y, float(e[0])), Vector3(q.x, q.y, float(e[0])), Vector3(0, 0, float(e[1])))
	for e2 in [[z0, -sg], [z1, sg]]:
		LigneRemontee.GareAlpha._tri(sb, Vector3(0, yp + 0.2, float(e2[0])), Vector3(-r, yp, float(e2[0])), Vector3(r, yp, float(e2[0])), Vector3(0, 0, float(e2[1])))
		RemonteeKit.boite_en(g, Vector3(1.5, 0.95, 0.05), Vector3(0, yp + 1.15, float(e2[0]) + float(e2[1]) * 0.02), "vitrage_sombre")
	LigneRemontee.GareAlpha._poser(g, st, "vitrage_sombre")
	LigneRemontee.GareAlpha._poser(g, sb, "blanc_plaque")
	for i in range(8):
		var z: float = lerpf(z0, z1, i / 7.0)
		RemonteeKit.tube(g, RemonteeKit.arc(Vector3(0, c.y, z), Vector3.RIGHT, Vector3.UP, r + 0.01, 0.0, PI, n), 0.035, "blanc_plaque", 5)


## Boîtes de collision [taille, centre], repère de la ligne (sol de la gare à y = 0).
static func collisions(l: LigneRemontee) -> Array:
	var o: Array = []
	for p in pieds(l):
		o.append([Vector3(1.0, 2.6, 0.8), Vector3(p.x - signf(p.x) * 0.45, 1.2, -l.longueur_h() - l.l_gare - p.y)])
	return o
