class_name PyloneTphAncien
extends RefCounted
## Pylônes des téléphériques bicâbles anciens à un porteur par voie, bâtis dans un PyloneTreillis (même repère : X en
## travers, −Z vers l'amont, y = 0 au pied ; mêmes sabots cintrés de toute la déviation et galets de tracteur mobiles).
## Réglage de ligne « pylones » : « rivete_1936 », « chevalet_1975 », « treillis_1976_* » (PyloneTph1976). Formes d'après photos (hors dépôt), cotes ESTIMÉES à l'échelle d'un
## homme et des cabines.

const FORMES: Array = ["rivete_1936", "chevalet_1975", "treillis_1976_brun", "treillis_1976_blanc"]
## Ouvrage de compression devant la gare du bas (il vient avec le chevalet de 1975, jamais choisi seul).
const COMPRESSION: String = "compression_1975"


static func batir(py: PyloneTreillis) -> void:
	match py.forme_ancienne:
		"chevalet_1975":
			_chevalet_1975(py)
		"treillis_1976_brun", "treillis_1976_blanc":
			PyloneTph1976.batir(py)
		"compression_1975":
			_compression_1975(py)
		_:
			_rivete_1936(py)


## Sabot d'une voie, dans un repère incliné de la pente du câble : gorge cintrée, joue pleine sous elle, galets du
## tracteur à la file dessous. Rend le nœud incliné.
static func sabot(py: PyloneTreillis, sx: float, yc: float, m: String, joue: float, r_t: float, pas_galets: float, y_tr: float = 0.45) -> Node3D:
	var ls: float = py.l_sabot
	var s: Node3D = Node3D.new()
	s.position = Vector3(sx * (py.voie * 0.5 - py.dx_porteur), yc, 0.0)
	s.rotation.x = py.pente
	py.add_child(s)
	var kappa: float = maxf(py.deviation, 0.004) / maxf(ls, 1.0)
	var gorge: PackedVector3Array = PackedVector3Array()
	var ame: PackedVector3Array = PackedVector3Array()
	for i in range(17):
		var z: float = lerpf(-ls * 0.5, ls * 0.5, float(i) / 16.0)
		var y: float = -kappa * z * z * 0.5
		gorge.append(Vector3(0.0, y - PyloneRemontee.R_CABLE - 0.05, z))
		ame.append(Vector3(0.0, y - 0.06 - joue * 0.5, z))
	RemonteeKit.tube(s, gorge, 0.075, "acier_noir", 8)
	# (la joue est d'un seul côté, vers l'axe : le tracteur et ses galets restent découverts, photos)
	var dec: float = -sx * 0.20
	for i2 in range(16):
		var a: Vector3 = ame[i2] + Vector3(dec, 0.0, 0.0)
		var b: Vector3 = ame[i2 + 1] + Vector3(dec, 0.0, 0.0)
		RemonteeKit.poutre(s, a, b, 0.05, joue, m)
		RemonteeKit.poutre(s, a + Vector3(-dec * 0.5, joue * 0.5 - 0.02, 0.0), b + Vector3(-dec * 0.5, joue * 0.5 - 0.02, 0.0), 0.26, 0.04, m)
		RemonteeKit.poutre(s, a + Vector3(dec * 0.3, -joue * 0.5, 0.0), b + Vector3(dec * 0.3, -joue * 0.5, 0.0), 0.16, 0.04, m)
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	var n: int = maxi(3, int(round(ls * 0.94 / pas_galets)) + 1)
	for k in range(n):
		var zg: float = lerpf(-ls * 0.47, ls * 0.47, float(k) / (n - 1))
		var yg: float = -y_tr - 0.02 - r_t - kappa * zg * zg * 0.5
		var kg: float = r_t / RollerMesh.R_BANDE
		var g: MeshInstance3D = MeshInstance3D.new()
		g.name = "GaletTracteur"
		g.mesh = PyloneTreillis._maillage_galet
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(0.0, yg, zg))
		s.add_child(g)
		py.mobiles.append(g)
		py._galets.append([g, sx, r_t])
		RemonteeKit.barre(s, Vector3(dec, yg, zg), Vector3(-dec * 0.6, yg, zg), 0.025, "acier_noir", 6)
	return s


## Sabot à DEUX files de galets (lignes à deux tracteurs par voie, photos et film) : une âme mince dans l'axe, la gorge du
## porteur en tête ; de chaque côté de l'âme, une file de galets jaunes, une par câble tracteur, et la flasque ocre qui
## les borde en bas. L'attache de la cabine passe à cheval : rien au-dessus des galets hors de l'âme.
static func sabot_double(py: PyloneTreillis, sx: float, yc: float, r_t: float, pas_galets: float) -> Node3D:
	var ls: float = py.l_sabot
	var s: Node3D = Node3D.new()
	s.position = Vector3(sx * (py.voie * 0.5 - py.dx_porteur), yc, 0.0)
	s.rotation.x = py.pente
	py.add_child(s)
	var kappa: float = maxf(py.deviation, 0.004) / maxf(ls, 1.0)
	var e: float = Telepherique.E_TRACTEURS
	var y_tr: float = Telepherique.Y_TRACTEUR_TPH
	var fleche := func(z: float) -> float: return -kappa * z * z * 0.5
	var gorge: PackedVector3Array = PackedVector3Array()
	var n: int = 18
	for i in range(n + 1):
		var z: float = lerpf(-ls * 0.5, ls * 0.5, float(i) / n)
		gorge.append(Vector3(0.0, float(fleche.call(z)) - PyloneRemontee.R_CABLE - 0.036, z))
	RemonteeKit.tube(s, gorge, 0.040, "acier_noir", 8)
	var y_ax: float = -y_tr - 0.014 - r_t               # axe des galets : le câble roule au fond de leur gorge
	for i2 in range(n):
		var a: Vector3 = gorge[i2]
		var b: Vector3 = gorge[i2 + 1]
		# âme, et son talon large sous les galets (il pose sur la tête du pylône)
		RemonteeKit.poutre(s, a + Vector3(0, -0.33, 0), b + Vector3(0, -0.33, 0), 0.030, 0.66, "ocre_sabot")
		RemonteeKit.poutre(s, a + Vector3(0, y_ax - r_t - 0.02, 0), b + Vector3(0, y_ax - r_t - 0.02, 0), 0.44, 0.05, "ocre_sabot")
		for d in [-1.0, 1.0]:
			RemonteeKit.poutre(s, a + Vector3(d * 0.225, y_ax - r_t * 0.55, 0), b + Vector3(d * 0.225, y_ax - r_t * 0.55, 0), 0.020, r_t * 0.85, "ocre_sabot")
	# bouts : la gorge plonge, la flasque se referme en arrondi
	for bz in [-1.0, 1.0]:
		var ze: float = bz * ls * 0.5
		RemonteeKit.boite_en(s, Vector3(0.44, r_t * 1.3, 0.03), Vector3(0, float(fleche.call(ze)) + y_ax - r_t * 0.6, ze), "ocre_sabot")
		RemonteeKit.barre(s, Vector3(0, float(fleche.call(ze)) - 0.055, ze), Vector3(0, float(fleche.call(ze)) - 0.16, ze + bz * 0.22), 0.034, "acier_noir", 8)
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	var ng: int = maxi(3, int(round(ls * 0.94 / pas_galets)) + 1)
	for k in range(ng):
		var zg: float = lerpf(-ls * 0.47, ls * 0.47, float(k) / (ng - 1))
		var yg: float = y_ax + float(fleche.call(zg))
		var kg: float = r_t / RollerMesh.R_BANDE
		for d2 in [-1.0, 1.0]:
			var g: MeshInstance3D = MeshInstance3D.new()
			g.name = "GaletTracteur"
			g.mesh = PyloneTreillis._maillage_galet
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(d2 * e, yg, zg))
			s.add_child(g)
			py.mobiles.append(g)
			py._galets.append([g, sx, r_t])
			# voile jaune à moyeu sombre, sur la face du dehors
			RemonteeKit.cylindre(s, r_t * 0.80, r_t * 0.80, 0.010, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(d2 * (e + RollerMesh.LARGEUR * 0.5 * kg + 0.004), yg, zg)), "jaune_securite", 18)
			RemonteeKit.cylindre(s, r_t * 0.24, r_t * 0.24, 0.022, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(d2 * (e + RollerMesh.LARGEUR * 0.5 * kg + 0.010), yg, zg)), "acier_noir", 10)
		RemonteeKit.barre(s, Vector3(-0.225, yg, zg), Vector3(0.225, yg, zg), 0.018, "acier_noir", 6)
	return s


## Tour rivetée de 1936 (Sancy, Applevage ; cartes postales de l'époque, photos de 2010, film d'un trajet) : quatre pieds
## évasés vers le terrain sur de grands socles de béton en pyramide, membrures en cornières doublées, croisillons ; tête :
## poutre-caisson rivetée au dessous en étrave, un sabot à deux files de galets à chaque bout ; au sommet, le cadre de
## levage des câbles : deux cornes de treillis effilées qui s'écartent jusqu'au droit des porteurs, réunies par une
## traverse, deux montants au milieu et deux diagonales ; plate-forme à garde-corps à trois lisses. Dessous, deux grandes
## tôles cintrées couchées dans la pente, où glissent les cabines par vent, et une longue barre en travers, sous elles.
static func _rivete_1936(py: PyloneTreillis) -> void:
	var m: String = "vert_tilleul"
	var yc: float = py.hauteur_porteurs()
	var x0: float = py.voie * 0.5
	var ls: float = py.l_sabot
	# tête : poutre-caisson, 0,32 m de haut aux bouts, 0,95 m au milieu
	var y_p: float = yc - 1.08                            # dessus de la poutre, sous le talon des sabots
	var xb: float = x0 - 0.20
	var x_m: float = 1.0
	for sz in [-0.42, 0.42]:
		for k in range(3):                                 # âme pleine : deux trapèzes et le milieu, tôle de 3 cm
			var q: Array = [[[-xb, -0.32], [-x_m, -0.95]], [[-x_m, -0.95], [x_m, -0.95]], [[x_m, -0.95], [xb, -0.32]]][k]
			var nt: int = 1 if k == 1 else 8
			for j in range(nt):
				var ua: float = float(j) / nt
				var ub: float = float(j + 1) / nt
				var ha: float = -lerpf(float(q[0][1]), float(q[1][1]), (ua + ub) * 0.5)
				RemonteeKit.boite_en(py, Vector3((float(q[1][0]) - float(q[0][0])) / nt, ha, 0.03), Vector3(lerpf(float(q[0][0]), float(q[1][0]), (ua + ub) * 0.5), y_p - ha * 0.5, sz), m)
			RemonteeKit.poutre(py, Vector3(float(q[0][0]), y_p + float(q[0][1]), sz), Vector3(float(q[1][0]), y_p + float(q[1][1]), sz), 0.17, 0.03, m)
		RemonteeKit.poutre(py, Vector3(-xb, y_p, sz), Vector3(xb, y_p, sz), 0.17, 0.03, m)
		for k2 in range(9):                                # raidisseurs, et les rivets de part et d'autre
			var xr: float = lerpf(-xb + 0.06, xb - 0.06, float(k2) / 8.0)
			var hr: float = lerpf(0.95, 0.32, clampf((absf(xr) - x_m) / (xb - x_m), 0.0, 1.0))
			RemonteeKit.boite_en(py, Vector3(0.10, hr, 0.02), Vector3(xr, y_p - hr * 0.5, sz + signf(sz) * 0.024), m)
			for kr in range(int(hr / 0.10)):
				RemonteeKit.cylindre(py, 0.014, 0.010, 0.014, Transform3D(Basis(Vector3.RIGHT, signf(sz) * PI * 0.5), Vector3(xr, y_p - 0.05 - 0.10 * kr, sz + signf(sz) * 0.040)), m, 6)
		for kl in range(int(2.0 * xb / 0.16)):             # files de rivets des cornières
			var xl: float = -xb + 0.08 + 0.16 * kl
			var hl2: float = lerpf(0.95, 0.32, clampf((absf(xl) - x_m) / (xb - x_m), 0.0, 1.0))
			for yl in [y_p - 0.06, y_p - hl2 + 0.06]:
				RemonteeKit.cylindre(py, 0.014, 0.010, 0.014, Transform3D(Basis(Vector3.RIGHT, signf(sz) * PI * 0.5), Vector3(xl, yl, sz + signf(sz) * 0.022)), m, 6)
	RemonteeKit.boite_en(py, Vector3(2.0 * xb, 0.02, 0.84), Vector3(0.0, y_p + 0.01, 0.0), "caillebotis")
	for sxf in [-1.0, 1.0]:
		RemonteeKit.boite_en(py, Vector3(0.03, 0.32, 0.84), Vector3(sxf * xb, y_p - 0.16, 0.0), m)
	var y_h: float = yc + 1.50                             # pointe des cornes
	var x_h: float = x0 - 0.10
	var x_c: float = x0 - 0.98                             # leur pied
	for sx in [-1.0, 1.0]:
		var r_t: float = 0.145
		var s: Node3D = sabot_double(py, sx, yc, r_t, 0.40)
		var y_t: float = -Telepherique.Y_TRACTEUR_TPH - 0.10 - 2.0 * r_t
		# chaise noire entre la poutre et le talon du sabot, contrefiches sous ses deux moitiés, tirants au-dessus
		for dz in [-0.34, 0.34]:
			var haut: Vector3 = s.transform * Vector3(0.0, y_t, dz)
			RemonteeKit.poutre(py, Vector3(sx * (xb - 0.25), y_p - 0.14, dz), haut, 0.16, 0.20, "noir_mat")
		for z in [-ls * 0.40, -ls * 0.22, ls * 0.22, ls * 0.40]:
			var bout: Vector3 = s.transform * Vector3(-sx * 0.10, y_t - maxf(py.deviation, 0.004) / ls * z * z * 0.5, z)
			RemonteeKit.poutre(py, bout, Vector3(sx * (xb - 0.55), y_p - 0.24, signf(z) * 0.42), 0.09, 0.09, m if absf(z) > ls * 0.3 else "noir_mat")
		for zt in [-ls * 0.26, ls * 0.26]:
			var bt: Vector3 = s.transform * Vector3(-sx * 0.225, y_t + 0.12 - maxf(py.deviation, 0.004) / ls * zt * zt * 0.5, zt)
			RemonteeKit.barre(py, bt, Vector3(sx * x_c, y_p + 0.10, signf(zt) * 0.38), 0.035, m, 8)
		# corne : deux membrures qui se rejoignent en pointe au droit du porteur, lacées ; œil de levage en tête
		var pte: Vector3 = Vector3(sx * x_h, y_h, 0.0)
		var p_a: Vector3 = Vector3(sx * x_c, y_p, -0.40)
		var p_b: Vector3 = Vector3(sx * x_c, y_p, 0.40)
		var av: Vector3 = Vector3(0, 0, 0.055)
		for q2 in [[p_a, pte - av], [p_b, pte + av]]:
			RemonteeKit.poutre(py, q2[0], q2[1], 0.11, 0.09, m)
			RemonteeKit.boite_en(py, Vector3(0.26, 0.05, 0.22), (q2[0] as Vector3) + Vector3(0, 0.03, 0), m)
		for k3 in range(1, 8):
			var u3: float = float(k3) / 8.0
			var u4: float = float(k3 - 1) / 8.0
			RemonteeKit.poutre(py, p_a.lerp(pte - av, u3), p_b.lerp(pte + av, u3), 0.045, 0.045, m)
			RemonteeKit.poutre(py, p_a.lerp(pte - av, u4 if k3 % 2 else u3), p_b.lerp(pte + av, u3 if k3 % 2 else u4), 0.035, 0.035, m)
		RemonteeKit.boite_en(py, Vector3(0.14, 0.20, 0.20), pte, m)
		RemonteeKit.cylindre(py, 0.045, 0.045, 0.24, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pte + Vector3(0, 0.02, 0)), "acier_noir", 12)
		# traverse de tête et diagonale, à 86 % de la corne
		var pt1: Vector3 = Vector3(sx * lerpf(x_c, x_h, 0.86), lerpf(y_p, y_h, 0.86), 0.0)
		RemonteeKit.poutre(py, pt1, Vector3(0, pt1.y, 0), 0.09, 0.08, m)
		RemonteeKit.poutre(py, pt1, Vector3(sx * 0.34, y_p + 0.05, 0.0), 0.08, 0.08, m)
		RemonteeKit.boite_en(py, Vector3(0.26, 0.24, 0.02), pt1 + Vector3(-sx * 0.05, -0.06, 0.055), m)
		RemonteeKit.poutre(py, Vector3(sx * 0.14, y_p, 0.0), Vector3(sx * 0.14, pt1.y + 0.05, 0.0), 0.08, 0.08, m)       # montant du milieu
		RemonteeKit.boite_en(py, Vector3(0.24, 0.20, 0.30), Vector3(sx * 0.16, y_p + 0.10, 0.0), m)
		# garde-corps à trois lisses, un panneau par côté, ouvert au milieu pour l'échelle ; lisse basse en plinthe
		var xg0: float = 0.34
		for sz2 in [-0.46, 0.46]:
			for h in [0.10, 0.48, 0.86, 1.06]:
				# (la lisse s'arrête à la corne, qui penche vers le dehors)
				var xg2: float = lerpf(x_c, x_h, clampf(h / (y_h - y_p), 0.0, 1.0)) - 0.03
				RemonteeKit.barre(py, Vector3(sx * xg0, y_p + h, sz2), Vector3(sx * xg2, y_p + h, sz2 * (1.0 - h / (y_h - y_p) * 0.35)), 0.020 if h > 0.9 or h < 0.2 else 0.017, m, 6)
			for xg in [xg0, (xg0 + x_c) * 0.5, x_c - 0.06]:
				RemonteeKit.barre(py, Vector3(sx * xg, y_p, sz2), Vector3(sx * xg, y_p + 1.06, sz2), 0.022, m, 6)
	# tour : gabarit des cabines (paroi intérieure à x0 − 1,25, de 3,1 à 5,8 m sous les porteurs) laissé libre
	var yt: float = y_p - 0.95
	var y_g: float = yc - 4.6                              # milieu des tôles de guidage
	var xg1: float = maxf(x0 - 1.62, 0.55)                 # leur demi-largeur dehors
	var y_l: float = yc - 6.2                              # en dessous des cabines, la tour s'évase
	var ht: float = 0.66                                  # demi-côté en tête
	var demi := func(y: float) -> Vector2:
		var hl: float = maxf(xg1 - 0.22, ht)
		if y >= y_l:
			var u: float = clampf((yt - y) / maxf(yt - y_l, 0.1), 0.0, 1.0)
			return Vector2(lerpf(ht, hl, u), lerpf(0.52, 1.10, u))
		return Vector2(hl + (y_l - y) * 0.32, 1.10 + (y_l - y) * 0.27)
	var coins: Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var niv: Array = [yt]
	var y: float = yt
	while y > 0.6:
		y -= 1.4 if y > y_l + 0.2 else 2.1
		if absf(y - y_l) < 0.7:
			y = y_l
		niv.append(maxf(y, 0.0))
	var pt := func(c: Vector2, yy: float) -> Vector3:
		var h: Vector2 = demi.call(yy)
		return Vector3(c.x * h.x, yy, c.y * h.y)
	# membrure : deux cornières dos à dos, l'une dans chaque face
	var membrure := func(c: Vector2, a: Vector3, b: Vector3) -> void:
		RemonteeKit.poutre(py, a + Vector3(-c.x * 0.075, 0, 0), b + Vector3(-c.x * 0.075, 0, 0), 0.17, 0.022, m, Vector3.BACK)
		RemonteeKit.poutre(py, a + Vector3(0, 0, -c.y * 0.075), b + Vector3(0, 0, -c.y * 0.075), 0.17, 0.022, m, Vector3.RIGHT)
	for c in coins:
		for k4 in range(niv.size() - 1):
			membrure.call(c, pt.call(c, niv[k4]), pt.call(c, niv[k4 + 1]))
			# gousset rivé au nœud, dans les deux faces
			var g0: Vector3 = pt.call(c, niv[k4 + 1])
			RemonteeKit.boite_en(py, Vector3(0.34, 0.34, 0.014), g0 + Vector3(-c.x * 0.14, 0.02, c.y * 0.016), m)
			RemonteeKit.boite_en(py, Vector3(0.014, 0.34, 0.34), g0 + Vector3(c.x * 0.016, 0.02, -c.y * 0.14), m)
			for kg2 in range(6):
				var dg: Vector2 = Vector2(-0.07 - 0.07 * (kg2 % 3), 0.10 if kg2 < 3 else -0.06)
				RemonteeKit.cylindre(py, 0.014, 0.010, 0.014, Transform3D(Basis(Vector3.RIGHT, c.y * PI * 0.5), g0 + Vector3(c.x * dg.x, dg.y, c.y * 0.030)), m, 6)
				RemonteeKit.cylindre(py, 0.014, 0.010, 0.014, Transform3D(Basis(Vector3.FORWARD, c.x * PI * 0.5), g0 + Vector3(c.x * 0.030, dg.y, c.y * dg.x)), m, 6)
		# pied : la membrure descend jusqu'au terrain, sur son socle de béton en pyramide tronquée
		# (point où la membrure, prolongée, touche le terrain : au-dessus du pied à l'amont, en dessous à l'aval)
		var y_sol: float = 0.0
		var p0: Vector3 = pt.call(c, 0.0)
		for it in range(12):
			y_sol = lerpf(y_sol, py._sol(p0.x, p0.z), 0.6)
			p0 = pt.call(c, y_sol)
		var y_s: float = y_sol + 0.75                      # dessus du socle
		if y_s < 0.0:
			membrure.call(c, pt.call(c, 0.0), pt.call(c, y_s))
		var ps: Vector3 = pt.call(c, y_s)
		RemonteeKit.cylindre(py, 1.15, 0.52, 2.5, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(ps.x, y_s - 1.25, ps.z)), "beton", 4)
		RemonteeKit.boite_en(py, Vector3(0.46, 0.05, 0.46), ps + Vector3(0, 0.02, 0), m)
		for kb in range(4):
			RemonteeKit.cylindre(py, 0.022, 0.022, 0.12, Transform3D(Basis.IDENTITY, ps + Vector3(-0.17 if kb % 2 else 0.17, 0.07, -0.17 if kb < 2 else 0.17)), "rouille_mate", 6)
	for k5 in range(niv.size() - 1):
		for f2 in range(4):
			var c0: Vector2 = coins[f2]
			var c1: Vector2 = coins[(f2 + 1) % 4]
			RemonteeKit.poutre(py, pt.call(c0, niv[k5 + 1]), pt.call(c1, niv[k5 + 1]), 0.10, 0.08, m)
			RemonteeKit.poutre(py, pt.call(c0, niv[k5]), pt.call(c1, niv[k5 + 1]), 0.075, 0.05, m)
			RemonteeKit.poutre(py, pt.call(c1, niv[k5]), pt.call(c0, niv[k5 + 1]), 0.075, 0.05, m)
			var mil: Vector3 = ((pt.call(c0, niv[k5]) as Vector3) + pt.call(c1, niv[k5]) + pt.call(c0, niv[k5 + 1]) + pt.call(c1, niv[k5 + 1])) * 0.25
			RemonteeKit.boite_en(py, Vector3(0.20, 0.20, 0.10) if f2 % 2 == 0 else Vector3(0.10, 0.20, 0.20), mil, m)
	# tôles de guidage : une par voie, haute d'un mètre, cintrée, couchée dans la pente ; leurs bouts rentrent vers l'axe
	# sans se toucher (l'échelle passe entre les deux), raidies par trois cornières au dos
	var lg: float = minf(ls * 0.5 + 0.9, 3.9)
	var tp: float = tan(py.pente)
	var k_y := func(z: float) -> float: return y_g - z * tp
	var ht_g: float = 0.98
	for sx2 in [-1.0, 1.0]:
		var arc: PackedVector3Array = PackedVector3Array()
		for i3 in range(21):
			var a3: float = lerpf(-PI * 0.5, PI * 0.5, float(i3) / 20.0)
			var pz: float = lg * sin(a3)
			var px: float = sx2 * (0.26 + (xg1 - 0.26) * pow(maxf(cos(a3), 0.0), 0.55))
			var q3: Vector3 = Vector3(px, k_y.call(pz), pz)
			arc.append(q3)
		ChariotRivete.ruban(py, arc, ht_g, 0.012, "tole_guide")
		for dy in [-0.45, 0.0, 0.45]:
			var nerf: PackedVector3Array = PackedVector3Array()
			for q4 in arc:
				nerf.append(q4 + Vector3(-sx2 * 0.012, dy, 0))
			ChariotRivete.ruban(py, nerf, 0.05, 0.055, m)
		for zb in [-lg * 0.55, 0.0, lg * 0.55]:            # bras horizontaux qui la tiennent à la tour, en haut et en bas
			var xb2: float = sx2 * (0.26 + (xg1 - 0.26) * pow(cos(asin(zb / lg)), 0.55))
			for dyb in [-0.36, 0.36]:
				var yb: float = float(k_y.call(zb)) + dyb
				var hy: Vector2 = demi.call(yb)
				RemonteeKit.poutre(py, Vector3(xb2 - sx2 * 0.05, yb, zb), Vector3(sx2 * hy.x, yb, clampf(zb, -hy.y, hy.y)), 0.08, 0.08, m)
	# longue barre claire en travers, sous le passage des cabines, et ses deux jambes de force
	var y_b: float = y_l - 0.35
	var z_b: float = -float((demi.call(y_b) as Vector2).y) - 0.10
	RemonteeKit.poutre(py, Vector3(-x0 - 1.30, y_b, z_b), Vector3(x0 + 1.30, y_b, z_b), 0.12, 0.12, "tole_guide")
	for sx4 in [-1.0, 1.0]:
		var y_j: float = y_b - 1.7
		if y_j > 0.3:
			RemonteeKit.poutre(py, Vector3(sx4 * (x0 - 0.35), y_b, z_b), Vector3(sx4 * float((demi.call(y_j) as Vector2).x), y_j, -float((demi.call(y_j) as Vector2).y)), 0.08, 0.08, m)
	# échelle, dans la tour, jusqu'à la plate-forme
	py._echelle(Vector3(0.0, 0.4, 0.30), Vector3(0.0, y_p, 0.30))


## Chevalet de 1975 (Charlannes, Weber ; photos) : deux grands A en caisson vert, l'un derrière l'autre ; en tête, une
## plate-forme à garde-corps, un long sabot noir de chaque côté qui rend la ligne horizontale, une flèche effilée à
## l'amont, un mât d'instruments à l'aval, deux potences obliques. Au milieu, le contrepoids des porteurs : deux
## massifs de béton pendus à leurs câbles, un par voie (fiche : porteurs tendus au niveau du pylône, 50 t). Hauteurs de
## la fiche : 25 m en tout, 20 m aux porteurs ; le reste ESTIMÉ sur photo.
static func _chevalet_1975(py: PyloneTreillis) -> void:
	var m: String = "vert_pylone_1975"
	var yc: float = py.hauteur_porteurs()
	var x0: float = py.voie * 0.5
	var ls: float = py.l_sabot
	var y_p: float = yc - 1.35                             # plancher de la plate-forme
	var y_a: float = y_p - 1.1                             # sommet des A
	# quatre jambes en caisson, jusqu'à leur massif
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var haut: Vector3 = Vector3(sx * 0.42, y_a, sz * 0.95)
			var fx: float = 3.1 / 18.0
			var fz: float = 1.7 / 18.0
			var ys: float = 0.0
			var bas: Vector3 = haut
			for it in range(12):
				bas = Vector3(sx * (0.42 + fx * (y_a - ys)), ys, sz * (0.95 + fz * (y_a - ys)))
				ys = lerpf(ys, py._sol(bas.x, bas.z), 0.6)
			RemonteeKit.poutre(py, bas, bas.lerp(haut, 0.55), 0.66, 0.50, m)
			RemonteeKit.poutre(py, bas.lerp(haut, 0.55), haut, 0.56, 0.46, m)
			RemonteeKit.boite_en(py, Vector3(1.5, 1.6, 1.5), Vector3(bas.x, ys - 0.55, bas.z), "beton")
		# gousset en losange où les jambes se rejoignent, puis le caisson de tête
		RemonteeKit.poutre(py, Vector3(0, y_a - 2.6, sz * 1.0), Vector3(0, y_a + 0.1, sz * 0.95), 1.0, 0.30, m)
		RemonteeKit.boite_en(py, Vector3(1.5, 1.2, 0.5), Vector3(0, y_a + 0.5, sz * 0.95), m)
	for yh in [y_a - 0.2, y_a - 3.2]:                       # entretoises d'un A à l'autre
		for sx1 in [-0.45, 0.45]:
			RemonteeKit.poutre(py, Vector3(sx1, yh, -1.1), Vector3(sx1, yh, 1.1), 0.16, 0.20, m)
	# plate-forme : deux poutres en travers, caillebotis, garde-corps
	var xb: float = x0 - 1.0                                # (la suspente penchée de 4° passe à côté : banc_passage_ouvrages)
	for sz1 in [-0.95, 0.95]:
		RemonteeKit.poutre(py, Vector3(-xb, y_p - 0.22, sz1), Vector3(xb, y_p - 0.22, sz1), 0.20, 0.42, m)
	RemonteeKit.boite_en(py, Vector3(2.0 * xb - 0.4, 0.03, 1.9), Vector3(0, y_p + 0.01, 0), "caillebotis")
	for sz2 in [-1.0, 1.0]:
		for h in [0.55, 1.05]:
			RemonteeKit.barre(py, Vector3(-xb + 0.5, y_p + h, sz2), Vector3(xb - 0.5, y_p + h, sz2), 0.022, m, 5)
		for k in range(8):
			var xg: float = lerpf(-xb + 0.5, xb - 0.5, k / 7.0)
			RemonteeKit.barre(py, Vector3(xg, y_p, sz2), Vector3(xg, y_p + 1.05, sz2), 0.022, m, 5)
	# flèche effilée, sur le A de l'amont, et ses échelons
	for t in range(4):
		var u0: float = t / 4.0
		var y0: float = lerpf(y_p, 25.0 + yc - 20.0, u0)
		var y1: float = lerpf(y_p, 25.0 + yc - 20.0, (t + 1) / 4.0)
		var c: float = lerpf(1.05, 0.55, (t + 0.5) / 4.0)
		RemonteeKit.boite_en(py, Vector3(c, y1 - y0, c * 0.62), Vector3(0, (y0 + y1) * 0.5, -0.95), m)
	for ke in range(18):
		var ye: float = y_p + 0.3 + ke * 0.33
		RemonteeKit.barre(py, Vector3(-0.17, ye, -1.33), Vector3(0.17, ye, -1.33), 0.014, "galva_pylone", 4)
	# mât d'instruments, sur le A de l'aval : caisson, petite cage, tige
	RemonteeKit.boite_en(py, Vector3(0.62, 3.1, 0.5), Vector3(0, y_p + 1.55, 0.95), m)
	RemonteeKit.boite_en(py, Vector3(1.3, 0.06, 0.9), Vector3(0, y_p + 3.1, 0.95), m)
	for sx2 in [-0.6, 0.6]:
		for h2 in [0.5, 1.0]:
			RemonteeKit.barre(py, Vector3(sx2, y_p + 3.1 + h2, 0.6), Vector3(sx2, y_p + 3.1 + h2, 1.3), 0.018, m, 4)
		for zz in [0.6, 1.3]:
			RemonteeKit.barre(py, Vector3(sx2, y_p + 3.1, zz), Vector3(sx2, y_p + 4.1, zz), 0.018, m, 4)
	RemonteeKit.cylindre(py, 0.05, 0.03, 2.2, Transform3D(Basis.IDENTITY, Vector3(0, y_p + 4.2, 0.95)), "cabine_blanche", 8)
	for sx3 in [-1.0, 1.0]:
		# potence oblique, sa poulie et son hauban
		var pp: Vector3 = Vector3(sx3 * (x0 + 0.15), y_p + 2.9, 0.0)
		RemonteeKit.poutre(py, Vector3(sx3 * 0.5, y_p + 0.1, 0.0), pp, 0.16, 0.16, m)
		RemonteeKit.boite_en(py, Vector3(0.34, 0.36, 0.26), pp, m)
		RemonteeKit.barre(py, pp, Vector3(sx3 * 0.3, y_p + 3.6, -0.9), 0.015, "acier_noir", 4)
		# sabot : gorge et joue noires, galets du tracteur ; il tient à la tête par des bras et deux contrefiches
		var s: Node3D = sabot(py, sx3, yc, "noir_mat", 0.62, 0.13, 0.42, LigneRemontee.DY_PORTEUR_PULSE)
		for z in [-ls * 0.42, -ls * 0.2, 0.0, ls * 0.2, ls * 0.42]:
			var a: Vector3 = s.transform * Vector3(-sx3 * 0.24, -0.45 - maxf(py.deviation, 0.004) / ls * z * z * 0.5, z)
			var q: Vector3 = Vector3(sx3 * 0.6, minf(a.y - 0.1, y_p - 0.3), clampf(a.z, -1.0, 1.0))
			RemonteeKit.poutre(py, a, q, 0.15, 0.18, m)
			if z > 0.0:
				# (du milieu du bras, et non du sabot : le coin du toit des cabines y passait à 20 cm dedans)
				RemonteeKit.poutre(py, a.lerp(q, 0.5), Vector3(sx3 * 0.7, y_a - 2.4, 1.05), 0.12, 0.12, m)
		# contrepoids du porteur de cette voie : massif entre ses guides, ses deux câbles, la poulie de renvoi en tête
		var y_m: float = 1.9
		RemonteeKit.boite_en(py, Vector3(0.85, 2.9, 1.3), Vector3(sx3 * 0.52, y_m, 0.0), "beton")
		for sg in [-0.30, 0.30]:
			RemonteeKit.barre(py, Vector3(sx3 * 0.52, y_m + 1.45, sg), Vector3(sx3 * 0.52, y_p - 0.3, sg), 0.022, "acier_noir", 5)
		RemonteeKit.poutre(py, Vector3(0, py._sol(0.0, 0.0) - 0.3, sx3 * 0.55), Vector3(0, y_a, sx3 * 0.55), 0.10, 0.10, m)
	# échelle à crinoline, le long d'une jambe
	var e0: Vector3 = Vector3(-3.75, 0.4, -2.3)
	var e1: Vector3 = Vector3(-0.9, y_p, -1.35)
	for dx in [-0.2, 0.2]:
		RemonteeKit.barre(py, e0 + Vector3(dx, 0, 0), e1 + Vector3(dx, 0, 0), 0.025, "galva_pylone", 5)
	var n: int = int((e1.y - e0.y) / 0.33)
	for k5 in range(n):
		var q5: Vector3 = e0.lerp(e1, float(k5) / n)
		RemonteeKit.barre(py, q5 + Vector3(-0.2, 0, 0), q5 + Vector3(0.2, 0, 0), 0.014, "galva_pylone", 4)


## Ouvrage de compression de Charlannes, devant la gare du bas (photos) : le porteur y devient un rail vert où roulent les
## chariots, cintré de l'horizontale de la gare à la pente de la ligne ; sous le rail, une file de galets blancs tient le
## tracteur en bas. Le tout sur des poteaux de béton entre les deux voies, avec deux grandes poulies vertes et, à hauteur
## des caisses, une bande noire cintrée. z = 0 au nez de la gare, −z vers l'amont ; `cable_y` : tracteur ; `l_amont` : fin
## de la courbe. Tout ce qui porte est du côté de l'axe : la suspente passe dehors. Cotes ESTIMÉES sur photo.
static func _compression_1975(py: PyloneTreillis) -> void:
	var v: String = "vert_pylone_1975"
	var x0: float = py.voie * 0.5
	var fin: float = py.l_amont
	var yp: float = LigneRemontee.DY_PORTEUR_PULSE
	var y := func(d: float, montee: bool) -> float: return float(py.cable_y.call(-d, montee))
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	for sx in [-1.0, 1.0]:
		var mt: bool = signf(py.x_montee) == sx
		var x: float = sx * x0
		var n: int = int(ceil((fin + 1.6) / 0.5))
		var av: Vector3 = Vector3.ZERO
		var avg: Vector3 = Vector3.ZERO
		for i in range(n + 1):
			var d: float = (fin + 1.6) * i / n
			var u: float = clampf((d - fin) / 1.6, 0.0, 1.0)      # (le bout du rail s'effile sur le porteur)
			var h: float = lerpf(0.20, 0.07, u)
			var p: Vector3 = Vector3(x, float(y.call(d, mt)) + yp - h * 0.5 + 0.01, -d)
			# bande noire, à hauteur du bas des caisses, du côté de l'axe
			var g: Vector3 = Vector3(sx * (x0 - 1.30), float(y.call(d, mt)) - 3.05, -d)
			if i > 0:
				RemonteeKit.poutre(py, av, p, lerpf(0.16, 0.07, u), h, v)
				RemonteeKit.poutre(py, avg, g, 0.05, 0.42, "noir_mat")
			av = p
			avg = g
		var ng: int = int(fin / 0.34)
		for k in range(ng):
			var dg: float = 0.25 + k * 0.34
			var gl: MeshInstance3D = MeshInstance3D.new()
			var r: float = 0.13
			gl.name = "GaletTracteur"
			gl.mesh = PyloneTreillis._maillage_galet
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var kg: float = r / RollerMesh.R_BANDE
			var yg: float = float(y.call(dg, mt)) + 0.017 + r
			gl.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(x, yg, -dg))
			py.add_child(gl)
			py.mobiles.append(gl)
			py._galets.append([gl, sx, r])
			RemonteeKit.cylindre(py, r * 0.8, r * 0.8, 0.012, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x + sx * 0.045, yg, -dg)), "cabine_blanche", 14)
			RemonteeKit.barre(py, Vector3(x, yg, -dg), Vector3(x - sx * 0.16, yg, -dg), 0.02, "acier_noir", 5)
		# longeron du côté de l'axe : il porte le rail et la file de galets par des consoles
		var xl: float = x - sx * 0.62
		var a2: Vector3 = Vector3.ZERO
		var nl: int = maxi(2, int(fin / 1.1))
		for i2 in range(nl + 1):
			var d2: float = fin * i2 / nl
			var yc: float = float(y.call(d2, mt))
			var q: Vector3 = Vector3(xl, yc + 0.16, -d2)
			if i2 > 0:
				RemonteeKit.poutre(py, a2, q, 0.14, 0.24, v)
			a2 = q
			RemonteeKit.poutre(py, q, Vector3(x - sx * 0.10, yc + yp - 0.12, -d2), 0.10, 0.12, v)
			RemonteeKit.poutre(py, q, Vector3(x - sx * 0.17, yc + 0.15, -d2), 0.05, 0.10, v)
	# traverses et poteaux de béton : le premier à console, le dernier penché vers la ligne
	var places: Array = [fin * 0.34, fin * 0.70, fin]
	for k2 in range(3):
		var dp: float = places[k2]
		var yb: float = minf(float(y.call(dp, true)), float(y.call(dp, false))) - 0.02
		RemonteeKit.poutre(py, Vector3(-x0 + 0.55, yb - 0.10, -dp), Vector3(x0 - 0.55, yb - 0.10, -dp), 0.24, 0.26, v)
		for sx2 in [-1.0, 1.0]:
			var xp: float = sx2 * (x0 - 1.95)
			var haut: Vector3 = Vector3(xp, yb - 0.22, -dp)
			var pied: Vector3 = Vector3(xp, 0.0, -dp - (0.0 if k2 < 2 else -0.7))
			pied.y = py._sol(pied.x, pied.z) - 0.5
			RemonteeKit.poutre(py, pied, haut, 0.55, 0.62 if k2 < 2 else 0.9, "beton")
			if k2 == 0:
				RemonteeKit.poutre(py, haut + Vector3(0, -1.5, 0.0), haut + Vector3(0, -0.25, 0.75), 0.5, 0.45, "beton")
			# attaches de la bande noire
			RemonteeKit.poutre(py, Vector3(xp, float(y.call(dp, sx2 == signf(py.x_montee))) - 3.05, -dp), Vector3(sx2 * (x0 - 1.32), float(y.call(dp, sx2 == signf(py.x_montee))) - 3.05, -dp), 0.12, 0.12, v)
	# deux grandes poulies vertes à six bras, entre les voies, sur leur massif ; la petite poulie noire derrière
	var ym: float = float(y.call(0.8, true)) - 1.75
	var dw: float = minf(1.45, fin * 0.34 - 0.9)
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	for sx3 in [-1.0, 1.0]:
		var c: Vector3 = Vector3(sx3 * 0.55, ym, -dw)
		var rr: float = 1.2
		var pa: Vector3 = Vector3.ZERO
		for ka in range(25):
			var an: float = TAU * ka / 24.0
			var pj: Vector3 = c + Vector3(0, cos(an) * rr, sin(an) * rr)
			if ka > 0:
				RemonteeKit.poutre(py, pa, pj, 0.16, 0.10, v)
			pa = pj
		for kb in range(6):
			var ab: float = TAU * kb / 6.0
			RemonteeKit.poutre(py, c, c + Vector3(0, cos(ab) * rr, sin(ab) * rr), 0.06, 0.14, v)
		RemonteeKit.cylindre(py, 0.16, 0.16, 0.24, Transform3D(ax, c), v, 14)
	RemonteeKit.barre(py, Vector3(-0.9, ym, -dw), Vector3(0.9, ym, -dw), 0.07, "acier", 10)
	var sm: float = py._sol(0.0, -dw)
	RemonteeKit.boite_en(py, Vector3(0.7, maxf(ym - 0.1 - sm, 0.4) + 0.5, 0.7), Vector3(0, (ym - 0.1 + sm - 0.5) * 0.5, -dw), "beton")
