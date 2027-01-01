class_name ChariotRivete
extends RefCounted
## Chariots à huit galets des deux téléphériques à un porteur et deux tracteurs par voie, d'après photos (hors dépôt) :
## le bleu riveté (2,60 m, 0,84 fois la caisse) et le bordeaux soudé (4,05 m, 0,88 fois la caisse) — longueurs MESURÉES
## au rapport de la caisse sur des vues de profil ; les autres cotes ESTIMÉES sur les mêmes photos.
## Repère du chariot : y = 0 à l'axe du porteur, −z vers l'amont, `c` : côté de la suspente.

const L_BLEU: float = 2.60
const L_BORDEAUX: float = 4.05


## Tôle plane de contour `pts` (z, y), d'épaisseur `e`, à l'abscisse x ; chants compris.
static func tole(pere: Node3D, x: float, pts: PackedVector2Array, e: float, m: String) -> void:
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tri.is_empty():
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(a: Vector3, b: Vector3, d: Vector3, n: Vector3) -> void:
		var q: Array = [a, b, d] if (d - a).cross(b - a).dot(n) > 0.0 else [a, d, b]
		for v in q:
			st.set_normal(n)
			st.add_vertex(v)
	for s in [-1.0, 1.0]:
		var xs: float = x + s * e * 0.5
		for k in range(0, tri.size(), 3):
			face.call(Vector3(xs, pts[tri[k]].y, pts[tri[k]].x), Vector3(xs, pts[tri[k + 1]].y, pts[tri[k + 1]].x),
				Vector3(xs, pts[tri[k + 2]].y, pts[tri[k + 2]].x), Vector3(s, 0, 0))
	var horaire: bool = Geometry2D.is_polygon_clockwise(pts)
	for i in range(pts.size()):
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % pts.size()]
		if a2.distance_to(b2) < 0.0005:
			continue
		var n2: Vector2 = (b2 - a2).normalized()
		n2 = Vector2(n2.y, -n2.x) if not horaire else Vector2(-n2.y, n2.x)
		var n3: Vector3 = Vector3(0, n2.y, n2.x)
		var p0: Vector3 = Vector3(x - e * 0.5, a2.y, a2.x)
		var p1: Vector3 = Vector3(x - e * 0.5, b2.y, b2.x)
		var p2: Vector3 = Vector3(x + e * 0.5, b2.y, b2.x)
		var p3: Vector3 = Vector3(x + e * 0.5, a2.y, a2.x)
		face.call(p0, p1, p2, n3)
		face.call(p0, p2, p3, n3)
	var am: ArrayMesh = ArrayMesh.new()
	MeshMerge.valider(st, am)
	am.surface_set_material(0, RemonteeKit.mat(m))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.name = "Tole"
	pere.add_child(mi)


## Tôle cintrée debout : un ruban de hauteur `h`, centré sur la ligne `pts`, aux bords parallèles à cette ligne (des barres
## bout à bout y faisaient des dents de scie dans une pente). `e` : épaisseur, vers le dedans (dir de l'axe x = 0).
static func ruban(pere: Node3D, pts: PackedVector3Array, h: float, e: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var q: Array = [a, b, c, a, c, d] if (c - a).cross(b - a).dot(n) > 0.0 else [a, c, b, a, d, c]
		for v in q:
			st.set_normal(n)
			st.add_vertex(v)
	var u: Vector3 = Vector3(0, h * 0.5, 0)
	for i in range(pts.size() - 1):
		var a0: Vector3 = pts[i]
		var b0: Vector3 = pts[i + 1]
		var n0: Vector3 = (b0 - a0).cross(Vector3.UP).normalized()
		if n0.dot(Vector3((a0.x + b0.x) * 0.5, 0, 0)) < 0.0:
			n0 = -n0
		var d0: Vector3 = Vector3(-signf(a0.x + b0.x) * e, 0, 0)
		quad.call(a0 - u, b0 - u, b0 + u, a0 + u, n0)
		quad.call(a0 - u + d0, b0 - u + d0, b0 + u + d0, a0 + u + d0, -n0)
		quad.call(a0 + u, b0 + u, b0 + u + d0, a0 + u + d0, Vector3.UP)
		quad.call(a0 - u, b0 - u, b0 - u + d0, a0 - u + d0, Vector3.DOWN)
	var am: ArrayMesh = ArrayMesh.new()
	MeshMerge.valider(st, am)
	am.surface_set_material(0, RemonteeKit.mat(m))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.name = "Ruban"
	pere.add_child(mi)


## Contour symétrique : la moitié z ≥ 0, du bas au haut, puis son miroir.
static func _miroir(demi: Array) -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array()
	for q in demi:
		p.append(Vector2(float(q[0]), float(q[1])))
	for k in range(demi.size() - 1, -1, -1):
		if float(demi[k][0]) > 0.001:
			p.append(Vector2(-float(demi[k][0]), float(demi[k][1])))
	return p


static func _x(p: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.FORWARD, PI * 0.5), p)


## Attache des deux tracteurs : chacun passe SON côté du porteur, tenu par sa mordache sous la flasque du même flanc. Rien
## ne traverse dans l'axe : l'âme du sabot des pylônes y passe, entre les deux files de galets.
static func _attaches(ch: Node3D, y_haut: float, dz: float, m: String, mordache: String) -> void:
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	for s in [-1.0, 1.0]:
		var xt: float = s * Telepherique.E_TRACTEURS
		tole(ch, s * 0.222, _miroir([[dz * 1.25, y_haut], [dz, yt + 0.16], [dz, yt - 0.01]]), 0.024, m)
		RemonteeKit.boite_en(ch, Vector3(0.11, 0.085, dz * 1.8), Vector3(s * 0.157, yt + 0.035, 0), mordache)   # (rien sous le câble : les galets du sabot)
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.11, 0.03, 0.10), Vector3(s * 0.160, yt + 0.09, sz * dz * 0.55), "acier_noir")
			for kz in [-0.03, 0.03]:
				RemonteeKit.cylindre(ch, 0.011, 0.011, 0.12, Transform3D(Basis.IDENTITY, Vector3(s * 0.19, yt + 0.06, sz * dz * 0.55 + kz)), "acier", 6)
			# culot : le câble y entre par un cône, puis son manchon
			RemonteeKit.cylindre(ch, 0.022, 0.042, 0.24, Transform3D(Basis(Vector3.RIGHT, sz * PI * 0.5), Vector3(xt, yt, sz * (dz * 0.9 + 0.12))), "acier_noir", 10)
			RemonteeKit.cylindre(ch, 0.026, 0.026, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xt, yt, sz * (dz * 0.9 + 0.25))), "acier", 10)


## Chariot bleu riveté : poutre maîtresse en dos d'âne, pleine de rivets, qui couvre les quatre galets du milieu ; à
## chaque bout un petit chariot bas à deux galets, articulé, percé de trois trous ; deux pots à ressort et un gros
## moyeu au flanc opposé à la suspente, sabots clairs du frein sous le milieu, plaque de repérage à l'amont.
static func bleu(v: VehiculeRemontee, ch: Node3D, c: float) -> void:
	var m: String = "bleu_chariot"
	var r: float = 0.105
	var yg: float = r + PyloneRemontee.R_CABLE
	for z0 in [-0.33, 0.33]:
		var pn: Node3D = v._paire_tph(ch, 0.0, z0, 0.32)
		for sj in [-1.0, 1.0]:
			CabineMonoporteur._galet_voile(v, pn, Vector3(0, yg, sj * 0.16), r)
		for sf in [-1.0, 1.0]:
			RemonteeKit.boite_en(pn, Vector3(0.016, 0.075, 0.44), Vector3(sf * 0.088, yg, 0), m)
		RemonteeKit.cylindre(pn, 0.028, 0.028, 0.27, _x(Vector3(0, yg, 0)), "acier", 10)
	for sp in [-1.0, 1.0]:
		# petit chariot de bout : ses flasques suivent le câble avec la paire
		var pb: Node3D = v._paire_tph(ch, 0.0, sp * 0.97, 0.40)
		for sj2 in [-1.0, 1.0]:
			CabineMonoporteur._galet_voile(v, pb, Vector3(0, yg, sj2 * 0.20), r)
			RemonteeKit.cylindre(pb, 0.022, 0.022, 0.24, _x(Vector3(0, yg, sj2 * 0.20)), "acier", 8)
		for sf2 in [-1.0, 1.0]:
			var x: float = sf2 * 0.096
			tole(pb, x, PackedVector2Array([Vector2(-sp * 0.30, 0.045), Vector2(sp * 0.33, 0.045), Vector2(sp * 0.33, 0.115), Vector2(sp * 0.20, 0.170),
				Vector2(-sp * 0.30, 0.185)]), 0.018, m)
			RemonteeKit.boite_en(pb, Vector3(0.050, 0.014, 0.60), Vector3(x + sf2 * 0.016, 0.045, sp * 0.015), m)
			for kh in range(3):                           # trous ronds de la flasque (fond sombre)
				RemonteeKit.cylindre(pb, 0.020, 0.020, 0.006, _x(Vector3(x + sf2 * 0.010, 0.125, sp * (0.06 - 0.085 * kh))), "acier_noir", 12)
			for kr in range(7):
				RemonteeKit.cylindre(pb, 0.009, 0.009, 0.014, _x(Vector3(x + sf2 * 0.012, 0.068, sp * (-0.26 + 0.09 * kr))), "acier", 6)
		RemonteeKit.boite_en(pb, Vector3(0.19, 0.016, 0.16), Vector3(0, 0.190, -sp * 0.20), m)
		# garde-câble : deux doigts qui descendent de part et d'autre du porteur
		for sg in [-1.0, 1.0]:
			RemonteeKit.boite_en(pb, Vector3(0.014, 0.13, 0.05), Vector3(sg * 0.060, 0.0, sp * 0.02), m)
	# poutre maîtresse
	var haut: Array = [[0.86, 0.075], [0.86, 0.215], [0.66, 0.335], [0.36, 0.425], [0.13, 0.450]]
	for sf3 in [-1.0, 1.0]:
		var xf: float = sf3 * 0.140
		tole(ch, xf, _miroir(haut), 0.022, m)
		RemonteeKit.boite_en(ch, Vector3(0.055, 0.016, 1.72), Vector3(xf + sf3 * 0.024, 0.078, 0), m)       # cornière du bas
		for sp2 in [-1.0, 1.0]:
			for k in range(haut.size() - 1):              # cornière du haut, qui suit le dos d'âne
				if k == 0:
					continue
				var a: Array = haut[k]
				var b: Array = haut[k + 1]
				RemonteeKit.poutre(ch, Vector3(xf + sf3 * 0.022, float(a[1]) - 0.008, sp2 * float(a[0])), Vector3(xf + sf3 * 0.022, float(b[1]) - 0.008, sp2 * float(b[0])), 0.045, 0.014, m)
				var nr: int = maxi(2, int(Vector2(float(a[0]) - float(b[0]), float(a[1]) - float(b[1])).length() / 0.065))
				for j in range(nr):
					var u: float = (j + 0.5) / nr
					RemonteeKit.cylindre(ch, 0.010, 0.010, 0.016, _x(Vector3(xf + sf3 * 0.014, lerpf(float(a[1]), float(b[1]), u) - 0.036, sp2 * lerpf(float(a[0]), float(b[0]), u))), "acier", 6)
			for j2 in range(13):
				RemonteeKit.cylindre(ch, 0.010, 0.010, 0.016, _x(Vector3(xf + sf3 * 0.014, 0.108, sp2 * (0.04 + 0.065 * j2))), "acier", 6)
			# pan de tôle doublée au bout, ses boulons, l'axe du petit chariot
			tole(ch, xf + sf3 * 0.016, PackedVector2Array([Vector2(sp2 * 0.60, 0.09), Vector2(sp2 * 0.85, 0.09), Vector2(sp2 * 0.85, 0.205), Vector2(sp2 * 0.60, 0.345)]), 0.012, m)
			for q in [Vector2(0.64, 0.14), Vector2(0.64, 0.29), Vector2(0.72, 0.25), Vector2(0.81, 0.19), Vector2(0.81, 0.12)]:
				RemonteeKit.cylindre(ch, 0.014, 0.014, 0.018, _x(Vector3(xf + sf3 * 0.028, q.y, sp2 * q.x)), "acier", 6)
			RemonteeKit.cylindre(ch, 0.030, 0.030, 0.05, _x(Vector3(xf + sf3 * 0.02, 0.150, sp2 * 0.755)), "acier", 12)
			for zt in [0.30, 0.50]:                          # trous ronds
				RemonteeKit.cylindre(ch, 0.022, 0.022, 0.006, _x(Vector3(xf + sf3 * 0.013, 0.215, sp2 * zt)), "acier_noir", 12)
	for k2 in range(haut.size() - 2):                     # dessus
		for sp3 in [-1.0, 1.0]:
			RemonteeKit.poutre(ch, Vector3(0, float(haut[k2 + 1][1]), sp3 * float(haut[k2 + 1][0])), Vector3(0, float(haut[k2 + 2][1]), sp3 * float(haut[k2 + 2][0])), 0.28, 0.014, m)
	RemonteeKit.boite_en(ch, Vector3(0.28, 0.014, 0.28), Vector3(0, 0.450, 0), m)
	# flanc opposé à la suspente : gros moyeu et deux pots à ressort du frein, tige en haut et en bas
	var xo: float = -c * 0.155
	RemonteeKit.boite_en(ch, Vector3(0.03, 0.25, 0.20), Vector3(xo, 0.345, 0), m)
	RemonteeKit.cylindre(ch, 0.095, 0.095, 0.11, _x(Vector3(xo - c * 0.06, 0.300, 0)), m, 20)
	RemonteeKit.cylindre(ch, 0.060, 0.050, 0.03, _x(Vector3(xo - c * 0.125, 0.300, 0)), m, 16)
	for zp in [-0.24, 0.24]:
		var pp: Vector3 = Vector3(xo - c * 0.055, 0.285, zp)
		RemonteeKit.cylindre(ch, 0.055, 0.055, 0.10, Transform3D(Basis.IDENTITY, pp), m, 14)
		RemonteeKit.cylindre(ch, 0.066, 0.066, 0.018, Transform3D(Basis.IDENTITY, pp + Vector3(0, -0.05, 0)), m, 14)
		RemonteeKit.cylindre(ch, 0.022, 0.018, 0.20, Transform3D(Basis.IDENTITY, pp + Vector3(0, 0.14, 0)), m, 10)
		RemonteeKit.cylindre(ch, 0.030, 0.030, 0.025, Transform3D(Basis.IDENTITY, pp + Vector3(0, 0.24, 0)), m, 8)
		RemonteeKit.cylindre(ch, 0.014, 0.014, 0.10, Transform3D(Basis.IDENTITY, pp + Vector3(0, -0.10, 0)), "acier", 6)
		RemonteeKit.boite_en(ch, Vector3(0.07, 0.05, 0.09), pp + Vector3(c * 0.02, -0.01, 0), m)
	# sabots clairs du frein, sous le milieu, de part et d'autre du porteur
	for sm in [-1.0, 1.0]:
		tole(ch, sm * 0.085, _miroir([[0.15, -0.035], [0.17, 0.035], [0.12, 0.070]]), 0.05, "alu_pince")
		for kb in range(3):
			RemonteeKit.cylindre(ch, 0.014, 0.014, 0.012, _x(Vector3(sm * 0.114, 0.020, (kb - 1) * 0.095)), "acier_noir", 8)
	# plaque de repérage, à l'amont : tôle claire, deux aimants jaunes, un bleu
	RemonteeKit.boite_en(ch, Vector3(0.010, 0.30, 0.25), Vector3(xo - c * 0.055, 0.250, -0.72), "alu_pince")
	for kp in range(3):
		RemonteeKit.boite_en(ch, Vector3(0.035, 0.045, 0.085), Vector3(xo - c * 0.078, 0.345 - 0.095 * kp, -0.72), "jaune_securite" if kp != 1 else "bleu_chariot")
	# flanc de la suspente : palier de son axe
	RemonteeKit.cylindre(ch, 0.11, 0.11, 0.07, _x(Vector3(c * 0.185, 0.02, 0)), m, 18)
	tole(ch, c * 0.165, _miroir([[0.20, -0.09], [0.24, 0.10], [0.20, 0.30]]), 0.030, m)
	_attaches(ch, 0.10, 0.16, m, "alu_pince")


## Chariot bordeaux soudé : deux grandes poutres en losange, hautes sous l'axe de la suspente, arrondies à leurs bouts ;
## chacune porte à son extrémité un balancier bas à deux galets dont on voit tout le dessus ; freins à manivelle noire
## et leur tringle, gros axes clairs, gousset à galets qui descend vers les tracteurs ; grande plaque et butoir orange
## au seul bout amont.
static func bordeaux(v: VehiculeRemontee, ch: Node3D, _c: float) -> void:
	var m: String = "bordeaux_sancy"
	var r: float = 0.150
	var yg: float = r + PyloneRemontee.R_CABLE
	for sp in [-1.0, 1.0]:
		var pi: Node3D = v._paire_tph(ch, 0.0, sp * 0.60, 0.42)
		var pb: Node3D = v._paire_tph(ch, 0.0, sp * 1.44, 0.42)
		for pn in [pi, pb]:
			for sj in [-1.0, 1.0]:
				CabineMonoporteur._galet_voile(v, pn, Vector3(0, yg, sj * 0.21), r)
				RemonteeKit.cylindre(pn, 0.026, 0.026, 0.25, _x(Vector3(0, yg, sj * 0.21)), "acier", 10)
		for sf in [-1.0, 1.0]:
			RemonteeKit.boite_en(pi, Vector3(0.018, 0.10, 0.58), Vector3(sf * 0.098, yg, 0), m)
			# balancier de bout : flasque basse en biseau, semelles haute et basse
			tole(pb, sf * 0.108, PackedVector2Array([Vector2(-sp * 0.36, 0.060), Vector2(sp * 0.46, 0.060), Vector2(sp * 0.46, 0.160), Vector2(sp * 0.30, 0.250),
				Vector2(-sp * 0.36, 0.265)]), 0.020, m)
			RemonteeKit.poutre(pb, Vector3(sf * 0.120, 0.265, -sp * 0.36), Vector3(sf * 0.120, 0.250, sp * 0.30), 0.055, 0.014, m)
			RemonteeKit.boite_en(pb, Vector3(0.055, 0.014, 0.82), Vector3(sf * 0.120, 0.060, sp * 0.05), m)
			RemonteeKit.cylindre(pb, 0.030, 0.030, 0.03, _x(Vector3(sf * 0.128, yg, sp * 0.21)), "acier", 12)
			for kb in range(4):
				RemonteeKit.cylindre(ch, 0.017, 0.017, 0.030, _x(Vector3(sf * 0.176, 0.160, sp * (0.98 + 0.075 * kb))), "laiton", 8)
			# gousset de garde-câble, à cheval sur le porteur
			tole(pb, sf * 0.070, PackedVector2Array([Vector2(-sp * 0.30, 0.07), Vector2(-sp * 0.12, 0.07), Vector2(-sp * 0.15, -0.060), Vector2(-sp * 0.27, -0.060)]), 0.016, m)
		# racleur au bout
		RemonteeKit.boite(pb, Vector3(0.17, 0.012, 0.13), Transform3D(Basis(Vector3.RIGHT, sp * 0.55), Vector3(0, 0.080, sp * 0.50)), m)
	# poutres maîtresses : 0,46 m sous l'axe, 0,17 m au bout, coins arrondis
	var demi: Array = [[0.0, 0.055], [0.26, 0.055], [1.18, 0.090], [1.245, 0.120], [1.26, 0.165], [1.245, 0.215], [1.18, 0.245], [0.34, 0.500], [0.20, 0.520]]
	for sf2 in [-1.0, 1.0]:
		var x: float = sf2 * 0.150
		tole(ch, x, _miroir(demi), 0.030, m)
		for sp2 in [-1.0, 1.0]:
			# pli des bords (la poutre est en tôle pliée) et cornière soudée sous le losange
			RemonteeKit.poutre(ch, Vector3(x - sf2 * 0.020, 0.245, sp2 * 1.18), Vector3(x - sf2 * 0.020, 0.500, sp2 * 0.34), 0.060, 0.020, m)
			RemonteeKit.poutre(ch, Vector3(x - sf2 * 0.020, 0.090, sp2 * 1.18), Vector3(x - sf2 * 0.020, 0.055, sp2 * 0.26), 0.060, 0.020, m)
			# gros axe du balancier : bague, écrou, bout d'axe
			for q in [Vector2(0.60, 0.215), Vector2(1.14, 0.170)]:
				RemonteeKit.cylindre(ch, 0.052, 0.052, 0.014, _x(Vector3(x + sf2 * 0.022, q.y, sp2 * q.x)), m, 16)
				RemonteeKit.cylindre(ch, 0.036, 0.036, 0.040, _x(Vector3(x + sf2 * 0.035, q.y, sp2 * q.x)), "acier", 6)
				RemonteeKit.cylindre(ch, 0.020, 0.020, 0.040, _x(Vector3(x + sf2 * 0.070, q.y, sp2 * q.x)), "acier", 8)
			for q2 in [Vector2(0.20, 0.30), Vector2(0.20, 0.20), Vector2(0.28, 0.38)]:
				RemonteeKit.cylindre(ch, 0.022, 0.022, 0.034, _x(Vector3(x + sf2 * 0.030, q2.y, sp2 * q2.x)), "acier", 6)
			# trou bordé, bouchon noir
			RemonteeKit.cylindre(ch, 0.034, 0.034, 0.010, _x(Vector3(x + sf2 * 0.018, 0.225, sp2 * 0.83)), m, 16)
			RemonteeKit.cylindre(ch, 0.023, 0.023, 0.014, _x(Vector3(x + sf2 * 0.018, 0.225, sp2 * 0.83)), "noir_mat", 14)
			# frein à main : boîtier noir, manivelle pendante, tringle vers le milieu
			var pm: Vector3 = Vector3(x + sf2 * 0.065, 0.355, sp2 * 0.50)
			RemonteeKit.boite_en(ch, Vector3(0.05, 0.14, 0.15), pm + Vector3(-sf2 * 0.03, -0.01, -sp2 * 0.03), "noir_mat")
			RemonteeKit.cylindre(ch, 0.055, 0.055, 0.13, _x(pm), "noir_mat", 16)
			RemonteeKit.cylindre(ch, 0.026, 0.026, 0.03, _x(pm + Vector3(sf2 * 0.075, 0, 0)), "acier_noir", 8)
			var pf: Vector3 = pm + Vector3(sf2 * 0.055, -0.225, sp2 * 0.035)
			RemonteeKit.poutre(ch, pm + Vector3(sf2 * 0.055, 0, 0), pf, 0.022, 0.050, "noir_mat", Vector3.RIGHT)
			RemonteeKit.barre(ch, pf, Vector3(pf.x, 0.118, sp2 * 0.16), 0.013, "acier", 6)
			# gousset rouge qui passe sous le porteur, et son petit galet de guidage du tracteur
			tole(ch, x - sf2 * 0.012, PackedVector2Array([Vector2(sp2 * 0.72, 0.09), Vector2(sp2 * 1.08, 0.09), Vector2(sp2 * 1.02, -0.20), Vector2(sp2 * 0.80, -0.26),
				Vector2(sp2 * 0.72, -0.18)]), 0.016, m)
			RemonteeKit.boite_en(ch, Vector3(0.045, 0.16, 0.17), Vector3(x + sf2 * 0.030, 0.030, sp2 * 0.63), m)
			RemonteeKit.cylindre(ch, 0.050, 0.050, 0.030, _x(Vector3(x - sf2 * 0.010, -0.235, sp2 * 0.99)), "noir_mat", 14)
			# capot galvanisé des garnitures, le long du porteur, sous la tête
			tole(ch, sf2 * 0.085, PackedVector2Array([Vector2(sp2 * 0.06, -0.035), Vector2(sp2 * 0.44, -0.035), Vector2(sp2 * 0.46, 0.020), Vector2(sp2 * 0.34, 0.060),
				Vector2(sp2 * 0.06, 0.075)]), 0.045, "alu_pince")
	for sp3 in [-1.0, 1.0]:
		RemonteeKit.poutre(ch, Vector3(0, 0.505, sp3 * 0.32), Vector3(0, 0.430, sp3 * 0.56), 0.27, 0.016, m)
	RemonteeKit.boite_en(ch, Vector3(0.27, 0.016, 0.64), Vector3(0, 0.508, 0), m)
	# plaque de bout et butoir, à l'amont
	RemonteeKit.boite_en(ch, Vector3(0.30, 0.46, 0.035), Vector3(0, 0.250, -1.945), m)
	for bx in [-0.10, 0.10]:
		RemonteeKit.boite_en(ch, Vector3(0.020, 0.16, 0.14), Vector3(bx, 0.130, -1.870), m)
		for by in [0.10, 0.22, 0.34, 0.42]:
			RemonteeKit.cylindre(ch, 0.014, 0.014, 0.016, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(bx, by, -1.925)), "acier", 6)
	RemonteeKit.boite_en(ch, Vector3(0.20, 0.19, 0.075), Vector3(0, 0.330, -2.000), "orange_sabot")
	_attaches(ch, 0.10, 0.22, m, "peinture_anthracite")
