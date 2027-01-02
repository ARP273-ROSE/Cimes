class_name GareDeuxEtages
extends RefCounted
## Gare d'un téléphérique à voie unique et cabine à deux niveaux (CabineDeuxEtages) : la moitié d'une gare double, les
## deux lignes voisines bâtissant chacune la leur, dos au plan milieu de leur quai commun. Refaite le 30/12/2026.
##
## MESURÉ dans le relevé laser de l'IGN (LiDAR HD 2025), les deux gares pareilles à 30 cm près : cabine à quai en
## porte-à-faux devant une tour de béton par ligne (3,6 × 7 m, 24 à 27 m au-dessus du quai bas) ; quais superposés à
## 2,77 m, celui du milieu commun, ceux de dehors à pans coupés ; plate-forme arrondie au bout du quai bas du milieu ;
## sabot des porteurs, sabot du brin de retour au-dessus, long bras en haut de la tour ; halle à toit courbe entre et
## derrière les tours ; de chaque côté deux rampes vers le sol de derrière (à 1,4 m au-dessus du quai bas), l'une montant
## du quai bas, l'autre descendant du quai haut ; câbles ancrés au sol derrière. À Plan-Peisey, plate-forme sous la fosse
## et tour d'ascenseur.
## VU sur photos : tours ouvertes devant, sommet en biseau, fenêtres d'ancrage derrière ; quais sur pylônes en treillis ;
## soubassement de béton à hautes portes ; bois rouge-brun, poste vitré, bandeau bleu à l'entrée.
## LU (reportage technique) : montée par le quai du milieu, descente par ceux de dehors ; quais basculants à vérins ;
## motrice à Plan-Peisey (deux moteurs, deux réducteurs), poulie de retour et contrepoids du tracteur à Montchavin.
## ESTIMÉ : aménagement intérieur de la halle, épaisseurs, charpentes, machinerie ; les quais basculants sont dessinés
## à plat et ne bougent pas ; l'escalier de Plan-Peisey est à la place vue, sa longueur ajustée au terrain.
##
## Repère du plan : w en travers depuis l'axe des porteurs (positif vers l'extérieur, le plan milieu à −W_MILIEU), y
## au-dessus du quai bas, t en mètres derrière le nez. Le même plan sert au dessin et aux collisions.

const W_MILIEU: float = 6.5
const T_BOUT: float = 3.0             # bout des quais, au droit de l'avant de la cabine à quai
const T_FOSSE: float = 14.0           # fond de la fosse
const T_TOUR: float = 16.0            # devant de la tour, fond du passage derrière la cabine
const T_TOUR_FOND: float = 23.0
const W_TOUR: float = 1.8
const T_RAMPE_BAS: float = 31.0       # pied des rampes de la halle
const T_FACADE: float = 35.0
const T_SOL: float = 37.0             # les rampes de dehors rejoignent le sol
const Y_SOL: float = 1.40             # sol derrière la gare
const EP: float = 0.22
const W_HALLE: float = 2.4
const T_ANCRE: float = 47.0
## Dessus de la tour (devant, derrière), au-dessus du quai bas : [aval, amont] × [première ligne, seconde].
const HAUT_TOUR: Array = [[[24.6, 22.9], [26.3, 24.8]], [[27.0, 25.6], [25.0, 23.8]]]
const Y_RETOUR: Array = [15.7, 16.8]  # porteurs du brin de retour
const Y_BRAS: Array = [20.7, 21.8]
## Dessous du toit de la halle : [t, y].
const TOIT: Array = [[[13.0, 6.4], [18.0, 7.0], [23.0, 7.6], [30.0, 6.5], [37.0, 5.1]],
	[[13.3, 9.3], [18.0, 9.0], [23.0, 8.2], [30.0, 6.6], [37.0, 4.8]]]
const T_MUR: Array = [15.5, 11.0]     # devant du soubassement
const Y_SOUS_FOSSE: float = -3.4      # plate-forme sous la fosse, à Plan-Peisey

## Aménagement du relief (ReliefBuilder), polygones (w, t) de la paire entière : le sol de derrière au niveau de la
## halle ; devant, rien qui dépasse dans la fosse. Côté de l'ascenseur (première ligne) : jusqu'à w = 20.
const SOL_DERRIERE: Array = [Vector2(-24.0, 36.0), Vector2(20.0, 36.0), Vector2(20.0, 60.0), Vector2(-24.0, 60.0)]
const SOL_DEVANT: Array = [Vector2(-21.0, -2.0), Vector2(8.0, -2.0), Vector2(8.0, 15.0), Vector2(-21.0, 15.0)]
const Y_FOSSE: float = -3.8


## Place d'un point du plan dans le repère de la ligne (y au-dessus du quai bas).
static func _local(l: Telepherique, aval: bool) -> Callable:
	var sg: float = 1.0 if aval else -1.0
	var z0: float = 0.0 if aval else -l.longueur_h()
	var c: float = l.cote_unique()
	return func(w: float, y: float, t: float) -> Vector3:
		return Vector3(c * w, y, z0 + sg * t)


## La ligne de référence de la paire dessine ce qui n'existe qu'une fois (enseigne, ascenseur).
static func premiere(l: Telepherique) -> bool:
	return l.cote_unique() > 0.0


static func y_toit(aval: bool, t: float) -> float:
	var p: Array = TOIT[0 if aval else 1]
	for i in range(1, p.size()):
		if t <= p[i][0] or i == p.size() - 1:
			return lerpf(p[i - 1][1], p[i][1], (t - p[i - 1][0]) / (p[i][0] - p[i - 1][0]))
	return p[0][1]


## Demi-ouverture des garde-corps devant la porte d'un niveau.
static func demi_porte(niveau: int) -> float:
	return maxf(float(CabineDeuxEtages.PORTES[niveau][2]), float(CabineDeuxEtages.PORTES[niveau][3])) + 0.08


## Plan : "dalles" [[polygone convexe (w, t), y, matière]…], "rampes" [[w0, w1, t0, y0, t1, y1, matière]…],
## "garde" [[a, b]…] (Vector3 w, y, t : pied du garde-corps), "murs" [[w0, w1, t0, t1, y bas, y haut, matière]…]
## (y bas NAN : jusqu'au terrain).
static func plan(l: Telepherique, aval: bool) -> Dictionary:
	var i: int = 0 if aval else 1
	var b: float = l.demi_baie()
	var he: float = CabineDeuxEtages.H_ETAGE
	var m: float = -W_MILIEU
	var dalles: Array = []
	var garde: Array = []
	var g := func(w0: float, t0: float, w1: float, t1: float, y0: float, y1: float = NAN) -> void:
		garde.append([Vector3(w0, y0, t0), Vector3(w1, y0 if is_nan(y1) else y1, t1)])
	var poly := func(q: Array) -> PackedVector2Array:
		var o: PackedVector2Array = PackedVector2Array()
		for k in range(0, q.size(), 2):
			o.append(Vector2(q[k], q[k + 1]))
		return o
	var r: float = b + TphGrandeMotte.RETRAIT_BARRIERE
	var tapis: String = "caoutchouc_pastilles"
	for niv in [0, 1]:
		var y: float = he * niv
		dalles.append([poly.call([m, T_BOUT, -b, T_BOUT, -b, T_FOSSE, m, T_FOSSE]), y, tapis])
		dalles.append([poly.call([m, T_FOSSE, 6.4, T_FOSSE, 6.4, T_TOUR, m, T_TOUR]), y, tapis])
		dalles.append([poly.call([m, T_TOUR, -W_TOUR, T_TOUR, -W_TOUR, 17.0, m, 17.0]), y, tapis])
		dalles.append([poly.call([b, T_BOUT, 5.5, T_BOUT, 7.1, 5.0, 7.1, 11.0, 6.4, T_FOSSE, b, T_FOSSE]), y, tapis])
		var dp: float = demi_porte(niv)
		for s in [-1.0, 1.0]:
			g.call(s * r, T_BOUT, s * r, Telepherique.D_QUAI - dp, y)
			g.call(s * r, Telepherique.D_QUAI + dp, s * r, T_FOSSE, y)
		g.call(-r, T_FOSSE, r, T_FOSSE, y)
		# dehors : bout, pan coupé, bord
		for e in [[r, T_BOUT, 5.5, T_BOUT], [5.5, T_BOUT, 7.1, 5.0], [7.1, 5.0, 7.1, 11.0], [7.1, 11.0, 6.4, T_FOSSE], [6.4, T_FOSSE, 6.4, T_TOUR]]:
			g.call(e[0], e[1], e[2], e[3], y)
		if niv == 1:
			g.call(m, T_BOUT, -r, T_BOUT, y)
			g.call(W_TOUR, T_TOUR, 4.27, T_TOUR, y)
		else:
			g.call(4.27, T_TOUR, 6.4, T_TOUR, y)
		if l.jumelle(aval) == 0.0:
			g.call(m, T_BOUT, m, 17.0, y)          # (ligne sans voisine : le quai du milieu s'arrête là)
	# plate-forme arrondie au bout du quai bas du milieu
	var nez: PackedVector2Array = PackedVector2Array([Vector2(m, T_BOUT)])
	for k in range(7):
		var a: float = PI * 0.5 * float(k) / 6.0
		nez.append(Vector2(m + 3.2 * sin(a), T_BOUT - 3.9 * cos(a)))
	dalles.append([nez, 0.0, tapis])
	for k in range(1, nez.size() - 1):
		g.call(nez[k].x, nez[k].y, nez[k + 1].x, nez[k + 1].y, 0.0)
	g.call(nez[nez.size() - 1].x, T_BOUT, -r, T_BOUT, 0.0)
	# rampes : dans la halle, celle du milieu descend au quai bas, l'autre monte au quai haut ; dehors, sortie du quai
	# bas puis, à côté, celle du quai haut
	var rampes: Array = [
		[m, -5.0, 17.0, 0.0, T_RAMPE_BAS, Y_SOL, tapis],
		[-5.0, -W_TOUR - 0.05, 17.0, he, T_RAMPE_BAS, Y_SOL, tapis],
		[W_TOUR + 0.05, 4.2, T_TOUR, 0.0, T_SOL, Y_SOL, "caillebotis"],
		[4.35, 6.4, T_TOUR, he, T_SOL, Y_SOL, "caillebotis"],
	]
	g.call(-5.0, 17.0, -5.0, T_RAMPE_BAS, he, Y_SOL)
	g.call(4.27, T_TOUR, 4.27, T_SOL, he, Y_SOL)
	g.call(4.27, T_TOUR, 4.27, T_SOL - 6.0, 0.0, Y_SOL * (T_SOL - 6.0 - T_TOUR) / (T_SOL - T_TOUR))      # (rampe du quai bas, côté vide)
	# bords au ras de la neige : 6 cm de ressaut arrêtaient le marcheur
	for q in [[m, 6.4]] + ([[14.2, 16.9]] if not aval and premiere(l) else []):
		rampes.append([q[0], q[1], T_SOL, Y_SOL, T_SOL + 0.9, Y_SOL - 0.16, "beton_gris"])
	g.call(6.4, T_TOUR, 6.4, T_SOL, he, Y_SOL)
	# sol de la halle, au pied des rampes et derrière la tour
	dalles.append([poly.call([m, T_RAMPE_BAS, W_HALLE, T_RAMPE_BAS, W_HALLE, T_SOL, m, T_SOL]), Y_SOL, "beton_gris"])
	dalles.append([poly.call([-W_TOUR, T_TOUR_FOND, W_HALLE, T_TOUR_FOND, W_HALLE, T_RAMPE_BAS, -W_TOUR, T_RAMPE_BAS]), Y_SOL, "beton_gris"])
	# plancher du poste de conduite, au-dessus de la rampe du milieu
	dalles.append([poly.call([m, 17.0, -5.0, 17.0, -5.0, 20.2, m, 20.2]), he, "beton_gris"])
	var murs: Array = []
	var hb: float = float(HAUT_TOUR[i][0 if premiere(l) else 1][1]) - 1.0
	# tour : deux flancs, dos, devant fermé jusque sous le sabot
	murs.append([-W_TOUR, -W_TOUR + 0.35, T_TOUR, T_TOUR_FOND, NAN, hb, "beton_gris"])
	murs.append([W_TOUR - 0.35, W_TOUR, T_TOUR, T_TOUR_FOND, NAN, hb, "beton_gris"])
	murs.append([-W_TOUR + 0.35, W_TOUR - 0.35, T_TOUR_FOND - 0.35, T_TOUR_FOND, NAN, hb, "beton_gris"])
	murs.append([-W_TOUR + 0.35, W_TOUR - 0.35, T_TOUR + 0.02, T_TOUR + 0.35, NAN, 6.8, "beton_gris"])
	# soubassement
	murs.append([m, 2.2, float(T_MUR[i]), T_TOUR_FOND, NAN, -EP - 0.10, "beton_gris"])
	# murs de la halle, sous le toit : flanc, façade à deux baies, cloisons de la salle vitrée et du quai bas
	var yf: float = y_toit(aval, T_FACADE)
	murs.append([W_HALLE - 0.18, W_HALLE, T_TOUR_FOND, T_FACADE, NAN, yf - 0.02, "cuivre_brun"])
	murs.append([-3.9, -3.5, T_FACADE - 0.2, T_FACADE, Y_SOL, yf, "cuivre_brun"])
	murs.append([-1.6, W_HALLE - 0.18, T_FACADE - 0.2, T_FACADE, Y_SOL, yf, "cuivre_brun"])
	murs.append([-W_TOUR, W_HALLE - 0.18, 30.0, 30.15, Y_SOL, y_toit(aval, 30.15), "cuivre_brun"])
	murs.append([-W_TOUR - 0.05, -W_TOUR + 0.05, T_TOUR_FOND, 30.0, Y_SOL, Y_SOL + 0.9, "cuivre_brun"])
	murs.append([-5.0, -W_TOUR, 17.0, 17.15, 0.0, he - EP, "cuivre_brun"])
	# (âme de la joue entre les deux rampes : on passait dessous, et de là dans le vide derrière le soubassement)
	murs.append([-5.03, -4.99, 17.0, T_RAMPE_BAS, -EP - 0.10, Y_SOL - 0.14, "cuivre_brun"])
	# poste de conduite : allèges et dos (les vitres sont au dessin)
	murs.append([m, -5.0, 16.2, 16.3, he, he + 0.95, "cuivre_brun"])
	murs.append([-5.1, -5.0, 16.3, 20.2, he, he + 0.95, "cuivre_brun"])
	murs.append([m, -5.0, 20.1, 20.2, he, he + 2.4, "cuivre_brun"])
	# massif d'ancrage
	murs.append([-1.3, 1.3, T_ANCRE + 1.2, T_ANCRE + 4.2, NAN, 3.1, "beton_gris"])
	if not aval:
		dalles.append([poly.call([m, T_BOUT + 0.3, 3.0, T_BOUT + 0.3, 3.0, T_MUR[1], m, T_MUR[1]]), Y_SOUS_FOSSE, "caillebotis"])
		if premiere(l):
			# tour d'ascenseur, passerelle vers le sol de derrière, escalier vers la route
			murs.append([13.8, 17.3, 10.8, 14.6, NAN, 5.3, "beton_gris"])
			dalles.append([poly.call([14.2, 14.6, 16.9, 14.6, 16.9, T_SOL, 14.2, T_SOL]), Y_SOL, "caillebotis"])
			dalles.append([poly.call([11.0, 26.0, 14.2, 26.0, 14.2, 27.6, 11.0, 27.6]), Y_SOL, "caillebotis"])
			var E: Array = escalier(l)
			rampes.append([11.0, 12.6, 26.0, Y_SOL, float(E[0]), float(E[1]), "marches"])
			g.call(11.0, 26.0, 11.0, float(E[0]), Y_SOL, float(E[1]))
			g.call(12.6, 26.0, 12.6, float(E[0]), Y_SOL, float(E[1]))
			for e2 in [[11.0, 26.0, 11.0, 27.6], [11.0, 27.6, 14.2, 27.6], [12.6, 26.0, 14.2, 26.0], [14.2, 14.6, 14.2, 26.0],
					[14.2, 27.6, 14.2, T_SOL], [16.9, 14.6, 16.9, T_SOL]]:
				g.call(e2[0], e2[1], e2[2], e2[3], Y_SOL)
	return {"dalles": dalles, "rampes": rampes, "garde": garde, "murs": murs}


## Escalier de Plan-Peisey : [t du pied, y du pied], à 34° jusqu'au terrain.
static func escalier(l: Telepherique) -> Array:
	var loc: Callable = _local(l, false)
	var y0: float = l.terrain(l.longueur_h())
	var t: float = 25.0
	while t > 2.0:
		var y: float = Y_SOL - (26.0 - t) * 0.675
		var q: Vector3 = loc.call(11.8, 0.0, t)
		if l._sol(q.x, q.z) - y0 >= y:
			break
		t -= 0.25
	return [t, Y_SOL - (26.0 - t) * 0.675]


## Terrain le plus bas sous un rectangle (au-dessus du quai bas), moins 0,5 m.
static func _pied(l: Telepherique, aval: bool, w0: float, w1: float, t0: float, t1: float) -> float:
	var loc: Callable = _local(l, aval)
	var y0: float = l.terrain(0.0 if aval else l.longueur_h())
	var y: float = INF
	for w in [w0, (w0 + w1) * 0.5, w1]:
		for t in [t0, (t0 + t1) * 0.5, t1]:
			var q: Vector3 = loc.call(w, 0.0, t)
			y = minf(y, l._sol(q.x, q.z) - y0)
	return clampf(y, -40.0, 3.0) - 0.5


# ---------------------------------------------------------------- dessin

static func _prisme(s: CabineDeuxEtages.Sac, m: String, p: PackedVector2Array, y: float, ep: float, loc: Callable) -> void:
	var c: Vector2 = Vector2.ZERO
	for q in p:
		c += q / p.size()
	var o: Vector3 = loc.call(0.0, 0.0, 0.0)
	for k in range(p.size()):
		var a: Vector2 = p[k]
		var b: Vector2 = p[(k + 1) % p.size()]
		if k > 0 and k < p.size() - 1:
			s.tri(m, loc.call(p[0].x, y, p[0].y), loc.call(a.x, y, a.y), loc.call(b.x, y, b.y), Vector3.UP)
			s.tri("galva_mat", loc.call(p[0].x, y - ep, p[0].y), loc.call(a.x, y - ep, a.y), loc.call(b.x, y - ep, b.y), Vector3.DOWN)
		var n2: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized()
		if n2.dot((a + b) * 0.5 - c) < 0.0:
			n2 = -n2
		s.quad("galva_pylone", loc.call(a.x, y, a.y), loc.call(b.x, y, b.y), loc.call(b.x, y - ep, b.y), loc.call(a.x, y - ep, a.y),
			((loc.call(n2.x, 0.0, n2.y) as Vector3) - o).normalized())


## Prisme entre deux sections (w, y) de même nombre de points, en t0 et t1, fermé aux bouts si `bouts`.
static func _entre(s: CabineDeuxEtages.Sac, m: String, a: PackedVector2Array, t0: float, b: PackedVector2Array, t1: float,
		loc: Callable, bouts: bool = true) -> void:
	var o: Vector3 = loc.call(0.0, 0.0, 0.0)
	var nt: Vector3 = ((loc.call(0.0, 0.0, 1.0) as Vector3) - o) * signf(t1 - t0)
	var ca: Vector2 = Vector2.ZERO
	for q in a:
		ca += q / a.size()
	for k in range(a.size()):
		var k2: int = (k + 1) % a.size()
		var n2: Vector2 = Vector2(a[k2].y - a[k].y, a[k].x - a[k2].x).normalized()
		if n2.dot((a[k] + a[k2]) * 0.5 - ca) < 0.0:
			n2 = -n2
		s.quad(m, loc.call(a[k].x, a[k].y, t0), loc.call(a[k2].x, a[k2].y, t0), loc.call(b[k2].x, b[k2].y, t1), loc.call(b[k].x, b[k].y, t1),
			((loc.call(n2.x, n2.y, 0.0) as Vector3) - o).normalized())
		if bouts and k > 0 and k < a.size() - 1:
			s.tri(m, loc.call(a[0].x, a[0].y, t0), loc.call(a[k].x, a[k].y, t0), loc.call(a[k2].x, a[k2].y, t0), -nt)
			s.tri(m, loc.call(b[0].x, b[0].y, t1), loc.call(b[k].x, b[k].y, t1), loc.call(b[k2].x, b[k2].y, t1), nt)


static func _rect(w0: float, w1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(w0, y0), Vector2(w1, y0), Vector2(w1, y1), Vector2(w0, y1)])


## Poutre ou pylône en treillis de section carrée `c` entre deux points.
static func _treillis(g: Node3D, a: Vector3, b: Vector3, c: float, pas: float) -> void:
	var z: Vector3 = (b - a).normalized()
	var x: Vector3 = Vector3.RIGHT if absf(z.x) < 0.7 else Vector3.BACK
	x = (x - z * x.dot(z)).normalized()
	var y: Vector3 = z.cross(x)
	var n: int = maxi(1, int(round(a.distance_to(b) / pas)))
	var co: Array = [x + y, x - y, -x - y, -x + y]
	for k in range(4):
		var o: Vector3 = (co[k] as Vector3) * c * 0.5
		var o2: Vector3 = (co[(k + 1) % 4] as Vector3) * c * 0.5
		RemonteeKit.poutre(g, a + o, b + o, 0.09, 0.09, "galva_pylone", x)
		for j in range(n):
			var p: Vector3 = a.lerp(b, float(j) / n)
			var q: Vector3 = a.lerp(b, float(j + 1) / n)
			RemonteeKit.barre(g, p + (o if j % 2 == 0 else o2), q + (o2 if j % 2 == 0 else o), 0.025, "galva_pylone", 4)
			RemonteeKit.barre(g, q + o, q + o2, 0.02, "galva_pylone", 4)


static func construire(l: Telepherique, g: Node3D, aval: bool) -> void:
	var P: Dictionary = plan(l, aval)
	var loc: Callable = _local(l, aval)
	var s: CabineDeuxEtages.Sac = CabineDeuxEtages.Sac.new()
	for d in P["dalles"]:
		_prisme(s, d[2], d[0], d[1], EP, loc)
	for r in P["rampes"]:
		_rampe(s, g, r, loc)
	for m in P["murs"]:
		var yb: float = float(m[4])
		if is_nan(yb):
			yb = _pied(l, aval, m[0], m[1], m[2], m[3])
		if float(m[5]) > yb:
			_entre(s, m[6], _rect(m[0], m[1], yb, m[5]), m[2], _rect(m[0], m[1], yb, m[5]), m[3], loc)
	for e in P["garde"]:
		_garde_corps(g, loc.call(e[0].x, e[0].y, e[0].z), loc.call(e[1].x, e[1].y, e[1].z))
	_tour(l, s, g, aval, loc)
	_sabots(l, s, g, aval, loc)
	_charpente(l, g, aval, loc)
	_halle(l, s, g, aval, loc)
	_ancrages(l, g, aval, loc)
	s.poser(g)


static func _garde_corps(g: Node3D, a: Vector3, b: Vector3) -> void:
	var d: float = a.distance_to(b)
	if d < 0.08:
		return
	RemonteeKit.barre(g, a + Vector3(0, 1.1, 0), b + Vector3(0, 1.1, 0), 0.026, "galva", 6)
	for yy in [0.30, 0.57, 0.84]:
		RemonteeKit.barre(g, a + Vector3(0, yy, 0), b + Vector3(0, yy, 0), 0.014, "galva", 4)
	RemonteeKit.poutre(g, a + Vector3(0, 0.08, 0), b + Vector3(0, 0.08, 0), 0.012, 0.13, "galva")
	var n: int = maxi(1, int(ceil(d / 1.6)))
	for k in range(n + 1):
		var q: Vector3 = a.lerp(b, float(k) / n)
		RemonteeKit.barre(g, q, q + Vector3(0, 1.1, 0), 0.026, "galva", 5)


static func _rampe(s: CabineDeuxEtages.Sac, g: Node3D, r: Array, loc: Callable) -> void:
	if String(r[6]) == "marches":
		var n: int = maxi(2, int(ceil(absf(float(r[3]) - float(r[5])) / 0.18)))
		for k in range(n):
			var t: float = lerpf(r[2], r[4], (k + 0.5) / n)
			var y: float = lerpf(r[3], r[5], float(k + 1) / n)
			RemonteeKit.boite_en(g, Vector3(float(r[1]) - float(r[0]), 0.04, 0.30), loc.call((r[0] + r[1]) * 0.5, y - 0.02, t), "caillebotis")
	else:
		_entre(s, r[6], _rect(r[0], r[1], float(r[3]) - 0.10, r[3]), r[2], _rect(r[0], r[1], float(r[5]) - 0.10, r[5]), r[4], loc)
	for w in [r[0], r[1]]:
		RemonteeKit.poutre(g, loc.call(w, float(r[3]) - 0.24, r[2]), loc.call(w, float(r[5]) - 0.24, r[4]), 0.08, 0.26, "galva_pylone")


## Haut de la tour : linteau, couronnement en biseau, planchers de service, poulies de renvoi, fenêtres du dos.
static func _tour(l: Telepherique, s: CabineDeuxEtages.Sac, g: Node3D, aval: bool, loc: Callable) -> void:
	var i: int = 0 if aval else 1
	var h: Array = HAUT_TOUR[i][0 if premiere(l) else 1]
	var hb: float = float(h[1]) - 1.0
	var wi: float = W_TOUR - 0.35
	# couronnement : le dessus monte vers la vallée
	_entre(s, "beton_gris", _rect(-W_TOUR, W_TOUR, hb, h[0]), T_TOUR, _rect(-W_TOUR, W_TOUR, hb, h[1]), T_TOUR_FOND, loc)
	_entre(s, "beton_gris", _rect(-wi, wi, hb - 1.6, hb), T_TOUR + 0.02, _rect(-wi, wi, hb - 1.6, hb), T_TOUR + 0.35, loc)
	RemonteeKit.boite_en(g, Vector3(0.9, 0.7, 0.04), loc.call(0.0, float(h[0]) - 1.2, T_TOUR - 0.01), "vitrage_sombre")
	RemonteeKit.poutre(g, loc.call(0.0, float(h[0]) + 0.04, T_TOUR - 0.1), loc.call(0.0, float(h[1]) + 0.04, T_TOUR_FOND + 0.1), 2.0 * W_TOUR + 0.2, 0.08, "galva_mat")
	RemonteeKit.barre(g, loc.call(0.6, float(h[0]) - 0.1, T_TOUR + 0.6), loc.call(0.6, float(h[0]) + 1.9, T_TOUR + 0.6), 0.03, "galva", 6)
	# planchers de service et échelle dans la fente
	var y_r: float = Y_RETOUR[i]
	for y in [6.8, 12.4, y_r + 2.2]:
		_entre(s, "caillebotis", _rect(-wi, wi, y - 0.08, y), T_TOUR + 0.05, _rect(-wi, wi, y - 0.08, y), T_TOUR + 1.4, loc)
		_garde_corps(g, loc.call(-wi + 0.05, y, T_TOUR + 0.10), loc.call(-0.75, y, T_TOUR + 0.10))
		_garde_corps(g, loc.call(0.75, y, T_TOUR + 0.10), loc.call(wi - 0.05, y, T_TOUR + 0.10))
	for x in [1.02, 1.32]:
		RemonteeKit.barre(g, loc.call(x, 6.8, T_TOUR + 0.5), loc.call(x, y_r + 3.2, T_TOUR + 0.5), 0.02, "galva", 5)
	for k in range(int((y_r - 3.8) / 0.3)):
		RemonteeKit.barre(g, loc.call(1.02, 7.0 + 0.3 * k, T_TOUR + 0.5), loc.call(1.32, 7.0 + 0.3 * k, T_TOUR + 0.5), 0.012, "galva", 4)
	# poulies de renvoi : le tracteur de la voie, et son brin de retour, plongent dans la tour vers la machinerie
	var rp: float = l.r_renvoi()
	var lq: float = l._lq_tph(aval)
	for yp in [l.H_CABLE_GARE - Telepherique.Y_TRACTEUR_TPH, y_r - 0.30]:
		RemonteeKit.galet(g, loc.call(0.0, float(yp) - rp - 0.02, lq), rp)
		RemonteeKit.boite_en(g, Vector3(2.0 * wi, 0.35, 0.40), loc.call(0.0, float(yp) - rp - 0.02, lq), "bleu_ardoise")
	# fenêtres d'ancrage du dos, cadre clair
	for yf in [l.H_CABLE_GARE + 0.05, y_r]:
		RemonteeKit.boite_en(g, Vector3(1.7, 1.0, 0.06), loc.call(0.0, yf, T_TOUR_FOND + 0.02), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(1.4, 0.7, 0.06), loc.call(0.0, yf, T_TOUR_FOND + 0.04), "noir_mat")
	if aval:
		# grand panneau du dos (paysage de montagne, dessin propre au jeu)
		var y0: float = y_r + 1.3
		var y1: float = float(h[1]) - 0.3
		RemonteeKit.boite_en(g, Vector3(3.1, y1 - y0, 0.05), loc.call(0.0, (y0 + y1) * 0.5, T_TOUR_FOND + 0.03), "bandage_bleu")
		var n: Vector3 = (loc.call(0.0, 0.0, 1.0) as Vector3) - (loc.call(0.0, 0.0, 0.0) as Vector3)
		var kt: float = 0.07
		for q in [[-1.0, 1.5, 3.2, "blanc_plaque"], [-1.5, 0.5, 2.4, "ardoise"], [-0.2, 1.52, 1.6, "ardoise"]]:
			s.tri(q[3], loc.call(q[0], y0 + 0.05, T_TOUR_FOND + kt), loc.call(q[1], y0 + 0.05, T_TOUR_FOND + kt),
				loc.call((float(q[0]) + float(q[1])) * 0.5, y0 + float(q[2]), T_TOUR_FOND + kt), n)
			kt += 0.01


## Sabot des porteurs, en porte-à-faux depuis la tour. Son âme passe DANS la suspente, qui fait le tour des câbles : au
## droit de la cabine sa section tient au-dessus du V de la traverse basse ; elle s'épaissit vers la tour. Au-dessus,
## sabot du brin de retour et long bras du haut de la tour.
static func _sabots(l: Telepherique, s: CabineDeuxEtages.Sac, g: Node3D, aval: bool, loc: Callable) -> void:
	var i: int = 0 if aval else 1
	var y0: float = l.terrain(0.0 if aval else l.longueur_h())
	var e2: float = VehiculeRemontee.E_PORTEURS_TPH * 0.5
	var r: float = l.r_porteur()
	var sec := func(t: float, yc: float) -> PackedVector2Array:
		var k: float = clampf((t - 9.4) / 5.0, 0.0, 1.0)
		var bas: float = lerpf(0.74, 2.3, k) if t > 1.0 else lerpf(0.44, 0.74, clampf(t, 0.0, 1.0))
		var lb: float = lerpf(0.17, 0.40, k)
		return PackedVector2Array([Vector2(-0.45, yc - 0.40), Vector2(-lb, yc - bas), Vector2(lb, yc - bas), Vector2(0.45, yc - 0.40)])
	var n: int = 28
	for k in range(n):
		var ta: float = lerpf(-0.2, T_TOUR + 1.2, float(k) / n)
		var tb: float = lerpf(-0.2, T_TOUR + 1.2, float(k + 1) / n)
		var ya: float = l._y_dans_gare(aval, ta) - y0
		var yb: float = l._y_dans_gare(aval, tb) - y0
		var bout: bool = k == 0 or k == n - 1
		_entre(s, "galva_pylone", sec.call(ta, ya), ta, sec.call(tb, yb), tb, loc, bout)
		for sx in [-1.0, 1.0]:
			# joue, longeron et garniture du porteur
			_entre(s, "galva_pylone", _rect(sx * 0.45 - 0.02, sx * 0.45 + 0.02, ya - 0.42, ya - 0.05), ta,
				_rect(sx * 0.45 - 0.02, sx * 0.45 + 0.02, yb - 0.42, yb - 0.05), tb, loc, bout)
			_entre(s, "galva_pylone", _rect(sx * e2 - 0.06, sx * e2 + 0.06, ya - 0.41, ya - r - 0.09), ta,
				_rect(sx * e2 - 0.06, sx * e2 + 0.06, yb - 0.41, yb - r - 0.09), tb, loc, bout)
			_entre(s, "orange_sabot", _rect(sx * e2 - 0.045, sx * e2 + 0.045, ya - r - 0.09, ya - r), ta,
				_rect(sx * e2 - 0.045, sx * e2 + 0.045, yb - r - 0.09, yb - r), tb, loc, bout)
	# passerelles de service de part et d'autre du chariot, tenues à la tour et par deux portiques au-dessus
	var y_p: float = l.H_CABLE_GARE - 1.05
	for sx in [-1.0, 1.0]:
		var wa: float = minf(sx * 1.45, sx * 2.25)
		var wb: float = maxf(sx * 1.45, sx * 2.25)
		_entre(s, "caillebotis", _rect(wa, wb, y_p - 0.05, y_p), 3.2, _rect(wa, wb, y_p - 0.05, y_p), T_TOUR, loc)
		for wx in [1.45, 2.25]:
			RemonteeKit.poutre(g, loc.call(sx * wx, y_p - 0.18, 3.1), loc.call(sx * wx, y_p - 0.30, T_TOUR + 0.1), 0.12, 0.28, "galva_pylone")
		_garde_corps(g, loc.call(sx * 2.22, y_p, 3.2), loc.call(sx * 2.22, y_p, T_TOUR))
		_garde_corps(g, loc.call(sx * 1.45, y_p, 3.2), loc.call(sx * 2.22, y_p, 3.2))
		RemonteeKit.poutre(g, loc.call(sx * 2.05, y_p - 0.35, 10.6), loc.call(sx * 1.6, y_p - 3.0, T_TOUR + 0.1), 0.16, 0.20, "galva_pylone")
		RemonteeKit.poutre(g, loc.call(sx * 2.25, y_p - 0.3, T_TOUR - 0.1), loc.call(sx * 1.6, y_p - 0.3, T_TOUR - 0.1), 0.20, 0.28, "galva_pylone")
		for tp in [5.0, 12.0]:
			RemonteeKit.boite_en(g, Vector3(0.14, 3.2, 0.14), loc.call(sx * 2.25, y_p + 1.5, tp), "galva_pylone")
	for tp2 in [5.0, 12.0]:
		RemonteeKit.boite_en(g, Vector3(4.64, 0.22, 0.18), loc.call(0.0, y_p + 3.1, tp2), "galva_pylone")
	# sabot du brin de retour : deux porteurs plus fins, le tracteur entre ses joues
	var y_r: float = Y_RETOUR[i]
	for sx in [-1.0, 1.0]:
		var w0: float = sx * 0.25 - 0.05
		_entre(s, "galva_pylone", _rect(w0, w0 + 0.10, y_r - 0.60, y_r - 0.03), 12.2, _rect(w0, w0 + 0.10, y_r - 1.5, y_r - 0.03), T_TOUR + 1.0, loc)
		var wc: float = minf(sx * 0.6, sx * 1.4)
		_entre(s, "caillebotis", _rect(wc, wc + 0.8, y_r - 1.25, y_r - 1.2), 12.6, _rect(wc, wc + 0.8, y_r - 1.25, y_r - 1.2), T_TOUR + 0.4, loc)
		_garde_corps(g, loc.call(sx * 1.38, y_r - 1.2, 12.6), loc.call(sx * 1.38, y_r - 1.2, T_TOUR))
		_garde_corps(g, loc.call(sx * 0.6, y_r - 1.2, 12.6), loc.call(sx * 1.38, y_r - 1.2, 12.6))
		RemonteeKit.poutre(g, loc.call(sx * 1.0, y_r - 1.36, 12.6), loc.call(sx * 1.0, y_r - 1.36, T_TOUR + 0.4), 0.10, 0.20, "galva_pylone")
		RemonteeKit.poutre(g, loc.call(sx * 1.0, y_r - 1.5, 13.4), loc.call(sx * 1.6, y_r - 3.2, T_TOUR + 0.1), 0.12, 0.12, "galva_pylone")
	RemonteeKit.boite_en(g, Vector3(2.6, 0.16, 0.16), loc.call(0.0, y_r - 1.36, 13.2), "galva_pylone")
	# long bras effilé en haut de la tour
	var y_b: float = Y_BRAS[i]
	var t_b: float = 9.8 if aval else 4.8
	_entre(s, "galva_mat", _rect(-0.55, 0.55, y_b - 0.28, y_b), t_b, _rect(-0.75, 0.75, y_b - 1.25, y_b), T_TOUR + 0.6, loc)
	_entre(s, "galva_pylone", _rect(-0.80, 0.80, y_b, y_b + 0.06), t_b - 0.2, _rect(-0.95, 0.95, y_b, y_b + 0.06), T_TOUR + 0.6, loc)


## Pylônes en treillis au bout des quais, poutre treillis qui les relie, poteaux, poutres et vérins sous les quais.
static func _charpente(l: Telepherique, g: Node3D, aval: bool, loc: Callable) -> void:
	var he: float = CabineDeuxEtages.H_ETAGE
	var b: float = l.demi_baie()
	for w in [-2.95, 2.95]:
		var yb: float = _pied(l, aval, w - 0.3, w + 0.3, 2.3, 2.9)
		_treillis(g, loc.call(w, yb, 2.55), loc.call(w, 5.4, 2.55), 0.62, 1.1)
		RemonteeKit.boite_en(g, Vector3(1.3, 1.0, 1.3), loc.call(w, yb + 0.3, 2.55), "beton_gris")
		RemonteeKit.boite_en(g, Vector3(0.5, 0.35, 0.30), loc.call(w, 5.6, 2.55), "peinture_anthracite")
	_treillis(g, loc.call(-W_MILIEU, -2.7, 2.55), loc.call(7.0, -2.7, 2.55), 0.70, 1.2)
	var yo: float = _pied(l, aval, 5.8, 6.2, 9.8, 10.2)
	_treillis(g, loc.call(6.0, yo, 10.0), loc.call(6.0, -0.4, 10.0), 0.45, 1.0)
	RemonteeKit.poutre(g, loc.call(6.0, -2.7, 2.6), loc.call(6.0, -2.7, 10.0), 0.14, 0.14, "galva_pylone")
	for niv in [0, 1]:
		var y: float = he * niv - EP
		for t in [3.4, 6.2, 9.0, 11.8, 13.8, 15.8]:
			var we: float = 5.6 if t < 4.0 else 6.3
			var fosse: bool = t < T_FOSSE - 0.3
			RemonteeKit.poutre(g, loc.call(-W_MILIEU, y - 0.09, t), loc.call(-b if fosse else we, y - 0.09, t), 0.12, 0.18, "galva_pylone")
			if fosse:
				RemonteeKit.poutre(g, loc.call(b, y - 0.09, t), loc.call(we, y - 0.09, t), 0.12, 0.18, "galva_pylone")
		for sw in [-1.0, 1.0]:
			var w1: float = sw * (b + 0.12)
			RemonteeKit.poutre(g, loc.call(w1, y - 0.11, T_BOUT), loc.call(w1, y - 0.11, T_FOSSE), 0.12, 0.22, "galva_pylone")
			# bord basculant du quai : bande jaune, charnière, vérins dessous
			var tm: float = (11.0 + T_BOUT) * 0.5
			RemonteeKit.boite_en(g, Vector3(0.10, 0.012, 11.0 - T_BOUT), loc.call(w1 + sw * 0.35, he * niv + 0.008, tm), "jaune_securite")
			RemonteeKit.boite_en(g, Vector3(0.05, 0.02, 11.0 - T_BOUT), loc.call(w1 + sw * 0.90, he * niv + 0.004, tm), "galva")
			for t2 in [4.6, 9.8]:
				RemonteeKit.barre(g, loc.call(w1 + sw * 0.5, y - 0.26, t2), loc.call(w1 + sw * 1.5, y - 0.42, t2), 0.045, "peinture_anthracite", 8)
				RemonteeKit.barre(g, loc.call(w1, y - 0.18, t2), loc.call(w1 + sw * 0.6, y - 0.28, t2), 0.025, "acier", 8)
	# poteaux entre les deux quais ; éclairage sous le quai haut et au-dessus
	for t3 in [3.5, 8.6, 13.8]:
		for w3 in [-W_MILIEU + 0.6, 5.3]:
			RemonteeKit.boite_en(g, Vector3(0.14, he - EP, 0.14), loc.call(w3, (he - EP) * 0.5, t3), "galva_pylone")
	for t4 in [5.0, 10.4, 14.9]:
		for w4 in [-4.3, 4.3]:
			RemonteeKit.boite_en(g, Vector3(0.12, 0.05, 1.2), loc.call(w4, he - EP - 0.03, t4), "neon")
	for w5 in [-3.4, 6.2]:
		RemonteeKit.boite_en(g, Vector3(0.10, 3.4, 0.10), loc.call(w5, he + 1.7, 12.6), "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(0.9, 0.08, 0.30), loc.call(w5, he + 3.4, 12.4), "neon")
	# jambes de force du soubassement au bord des quais ; hautes portes du soubassement
	var t_m: float = T_MUR[0 if aval else 1]
	for w6 in [-5.6, -2.6, 2.1]:
		RemonteeKit.poutre(g, loc.call(w6, -3.0, t_m), loc.call(w6, -0.45, t_m - 4.5), 0.16, 0.20, "galva_pylone")
	for w7 in [-4.4, -0.4]:
		var yp: float = _pied(l, aval, w7 - 1.2, w7 + 1.2, t_m - 0.2, t_m) + 0.7
		if yp < -2.6:
			var hp: float = minf(4.2, -0.9 - yp)
			RemonteeKit.boite_en(g, Vector3(2.4, hp, 0.10), loc.call(w7, yp + hp * 0.5, t_m - 0.04), "tole_grise")
			RemonteeKit.boite_en(g, Vector3(0.05, hp, 0.03), loc.call(w7, yp + hp * 0.5, t_m - 0.11), "peinture_anthracite")
	# poteaux des rampes de dehors, et de la passerelle de Plan-Peisey
	for t5 in [19.0, 24.0, 29.0]:
		for w8 in [2.1, 6.3]:
			var yh: float = lerpf(0.0 if w8 < 4.0 else he, Y_SOL, (t5 - T_TOUR) / (T_SOL - T_TOUR)) - 0.35
			var yq: float = _pied(l, aval, w8, w8, t5, t5)
			if yq < yh:
				RemonteeKit.boite_en(g, Vector3(0.18, yh - yq, 0.18), loc.call(w8, (yh + yq) * 0.5, t5), "galva_pylone")
	if not aval and premiere(l):
		for t6 in [20.0, 27.0, 34.0]:
			var ye: float = _pied(l, aval, 14.4, 16.7, t6, t6)
			if ye < Y_SOL - 0.4:
				for w9 in [14.4, 16.7]:
					RemonteeKit.boite_en(g, Vector3(0.18, Y_SOL - 0.2 - ye, 0.18), loc.call(w9, (Y_SOL - 0.2 + ye) * 0.5, t6), "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(1.6, 2.1, 0.06), loc.call(15.55, Y_SOL + 1.05, 14.62), "galva")
		RemonteeKit.boite_en(g, Vector3(3.8, 0.12, 4.1), loc.call(15.55, 5.36, 12.7), "galva_mat")


## Halle : toit courbe, façade et bandeau d'entrée, tourniquets, poste de conduite vitré, machinerie.
static func _halle(l: Telepherique, s: CabineDeuxEtages.Sac, g: Node3D, aval: bool, loc: Callable) -> void:
	var he: float = CabineDeuxEtages.H_ETAGE
	var yf: float = y_toit(aval, T_FACADE)
	var t: float = 13.0
	while t < T_SOL - 0.01:
		var tn: float = t + (1.0 if t < T_TOUR_FOND - 0.01 else 2.0)
		var wx: float = -W_TOUR - 0.02 if t < T_TOUR_FOND - 0.01 else 2.95
		var ya: float = y_toit(aval, t)
		var yb: float = y_toit(aval, tn)
		var bout: bool = t < 13.01 or tn > T_SOL - 0.01 or absf(t - T_TOUR_FOND) < 0.01
		_entre(s, "bois_fonce", _rect(-W_MILIEU, wx, ya, ya + 0.22), t, _rect(-W_MILIEU, wx, yb, yb + 0.22), tn, loc, bout)
		_entre(s, "toit_brun", _rect(-W_MILIEU, wx + 0.05, ya + 0.22, ya + 0.32), t, _rect(-W_MILIEU, wx + 0.05, yb + 0.22, yb + 0.32), tn, loc, bout)
		if t >= 14.0:
			_entre(s, "neige_damee", _rect(-W_MILIEU, wx - 0.12, ya + 0.32, ya + 0.46), t, _rect(-W_MILIEU, wx - 0.12, yb + 0.32, yb + 0.46), tn, loc,
				bout or t < 14.01)
		# flanc de bois jusque sous le toit
		if t >= T_TOUR_FOND - 0.01 and t < T_FACADE - 0.01:
			_entre(s, "cuivre_brun", _rect(W_HALLE - 0.18, W_HALLE, yf - 0.02, maxf(ya, yf)), t, _rect(W_HALLE - 0.18, W_HALLE, yf - 0.02, maxf(yb, yf)), tn, loc)
		t = tn
	for tv in [25.0, 28.0]:
		RemonteeKit.boite_en(g, Vector3(0.24, 1.5, 2.2), loc.call(W_HALLE - 0.09, Y_SOL + 2.0, tv), "vitrage_sombre")
	# poteaux de bois lamellé, néons
	for tp in [23.4, 29.0, 34.6]:
		RemonteeKit.boite_en(g, Vector3(0.22, y_toit(aval, tp) - Y_SOL, 0.22), loc.call(-W_TOUR - 0.14, (y_toit(aval, tp) + Y_SOL) * 0.5, tp), "bois_meleze")
	for tn2 in [15.0, 21.5, 26.0, 30.0, 33.5]:
		RemonteeKit.boite_en(g, Vector3(0.12, 0.05, 1.4), loc.call(-3.5, y_toit(aval, tn2) - 0.12, tn2), "neon")
	for tn3 in [18.6, 22.5]:
		RemonteeKit.boite_en(g, Vector3(0.05, 0.10, 1.0), loc.call(-5.07, 1.75, tn3), "neon")
	# joue pleine entre la rampe du quai bas et celle du quai haut
	_entre(s, "cuivre_brun", _rect(-5.04, -4.98, 0.0, he - 0.1), 17.0, _rect(-5.04, -4.98, Y_SOL - 0.12, Y_SOL - 0.1), T_RAMPE_BAS, loc)
	# façade : linteau, vantaux vitrés ouverts, bandeau bleu sous la rive, enseigne
	_entre(s, "cuivre_brun", _rect(-W_MILIEU, -1.6, Y_SOL + 2.5, yf), T_FACADE - 0.2, _rect(-W_MILIEU, -1.6, Y_SOL + 2.5, yf), T_FACADE, loc)
	for wv in [-3.98, -3.42, -1.68]:
		RemonteeKit.boite_en(g, Vector3(0.05, 2.4, 0.9), loc.call(wv, Y_SOL + 1.2, T_FACADE - 0.65), "vitre")
	var yr: float = y_toit(aval, T_SOL)
	RemonteeKit.boite_en(g, Vector3(W_MILIEU + 2.95, 0.64, 0.08), loc.call((2.95 - W_MILIEU) * 0.5, yr - 0.30, T_SOL + 0.05), "plaque_bleue")
	RemonteeKit.boite_en(g, Vector3(4.9, 0.5, 0.10), loc.call(-W_MILIEU + 2.45, Y_SOL + 2.78, T_FACADE + 0.06), "cabine_rouge")
	var bz: Basis = Basis.IDENTITY if aval else Basis(Vector3.UP, PI)
	var ecrire := func(txt: String, w: float, y: float, t0: float, px: float) -> void:
		var mi: MeshInstance3D = RemonteeKit.texte_fige(g, txt, 64, px, Color(0.96, 0.97, 0.98), HORIZONTAL_ALIGNMENT_CENTER, true)
		mi.transform = Transform3D(bz, loc.call(w, y, t0))
	if premiere(l):
		ecrire.call("Téléphérique VANOISE EXPRESS", -W_MILIEU, yr - 0.30, T_SOL + 0.10, 0.0047)
		ecrire.call("Quai bas", -W_MILIEU, Y_SOL + 2.78, T_FACADE + 0.12, 0.0042)
	ecrire.call("Accès Les Arcs\nPeisey-Vallandry" if aval else "Accès La Plagne\nMontchavin", 0.9, yr - 0.30, T_SOL + 0.10, 0.0030)
	ecrire.call("Quai haut", -3.4, Y_SOL + 2.78, T_FACADE + 0.12, 0.0042)
	ecrire.call("Voie 1" if premiere(l) else "Voie 2", 0.4, Y_SOL + 2.2, T_FACADE + 0.02, 0.006)
	# tourniquets : bornes, passages de 85 cm (sans collision : on passe)
	for wt in [-6.05, -4.95, -3.0, -1.95]:
		RemonteeKit.boite_en(g, Vector3(0.22, 1.0, 1.0), loc.call(wt, Y_SOL + 0.5, 33.2), "galva_mat")
		RemonteeKit.boite_en(g, Vector3(0.24, 0.05, 1.02), loc.call(wt, Y_SOL + 1.02, 33.2), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(0.10, 0.06, 0.12), loc.call(wt, Y_SOL + 1.07, 33.6), "feu_vert")
	# poste de conduite : vitres, montants, plafond, pupitre et écrans
	var wp: float = (-W_MILIEU - 5.0) * 0.5
	RemonteeKit.boite_en(g, Vector3(1.5, 1.35, 0.03), loc.call(wp, he + 1.62, 16.25), "vitre")
	RemonteeKit.boite_en(g, Vector3(0.03, 1.35, 3.9), loc.call(-5.05, he + 1.62, 18.2), "vitre")
	for tq in [16.25, 18.2, 20.15]:
		RemonteeKit.boite_en(g, Vector3(0.09, 2.4, 0.09), loc.call(-5.05, he + 1.2, tq), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(1.6, 0.12, 4.2), loc.call(wp, he + 2.42, 18.2), "bois_fonce")
	RemonteeKit.boite_en(g, Vector3(0.10, 0.05, 1.8), loc.call(-6.2, he + 2.33, 18.2), "neon")
	RemonteeKit.boite_en(g, Vector3(1.3, 0.85, 0.65), loc.call(-5.8, he + 0.42, 16.75), "tole_grise")
	for k in [-0.32, 0.32]:
		RemonteeKit.boite_en(g, Vector3(0.50, 0.34, 0.05), loc.call(-5.8 + k, he + 1.08, 16.60), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.44, 0.28, 0.05), loc.call(-5.8 + k, he + 1.08, 16.61), "bleu_moteur")
	# derrière la tour, salle vitrée : motrice et ses deux moteurs à Plan-Peisey, poulie de retour et contrepoids à
	# Montchavin (dispositions ESTIMÉES)
	RemonteeKit.boite_en(g, Vector3(0.05, 1.9, 6.6), loc.call(-W_TOUR, Y_SOL + 1.85, 26.7), "vitre")
	RemonteeKit.boite_en(g, Vector3(0.10, 0.10, 6.8), loc.call(-W_TOUR, Y_SOL + 2.85, 26.6), "bois_meleze")
	RemonteeKit.galet(g, loc.call(0.7, Y_SOL + 1.75, 25.4), 1.45)
	for dw in [-0.55, 0.55]:
		RemonteeKit.boite_en(g, Vector3(0.30, 1.9, 0.5), loc.call(0.7 + dw, Y_SOL + 0.95, 25.4), "bleu_ardoise")
	if not aval:
		for tm in [27.6, 29.0]:
			RemonteeKit.boite_en(g, Vector3(0.95, 1.0, 0.95), loc.call(-0.9, Y_SOL + 0.62, tm), "bleu_reducteur")
			RemonteeKit.cylindre(g, 0.42, 0.42, 1.5, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), loc.call(0.75, Y_SOL + 0.68, tm)), "bleu_moteur", 18)
			RemonteeKit.barre(g, loc.call(-0.45, Y_SOL + 0.68, tm), loc.call(0.1, Y_SOL + 0.68, tm), 0.07, "acier", 10)
	else:
		RemonteeKit.boite_en(g, Vector3(2.2, 1.9, 1.6), loc.call(0.3, Y_SOL + 0.95, 28.6), "beton_gris")
		for wg in [-0.95, 1.55]:
			RemonteeKit.boite_en(g, Vector3(0.12, 3.4, 0.2), loc.call(wg, Y_SOL + 1.7, 28.6), "bleu_ardoise")
	RemonteeKit.boite_en(g, Vector3(0.10, 0.05, 1.6), loc.call(0.3, Y_SOL + 3.3, 26.8), "neon")


## Porteurs et porteurs du brin de retour, du fond de la fosse à leurs ancrages au sol derrière la gare.
static func _ancrages(l: Telepherique, g: Node3D, aval: bool, loc: Callable) -> void:
	var y_r: float = Y_RETOUR[0 if aval else 1]
	var e2: float = VehiculeRemontee.E_PORTEURS_TPH * 0.5
	var hc: float = l.H_CABLE_GARE
	for sx in [-1.0, 1.0]:
		RemonteeKit.barre(g, loc.call(sx * e2, hc, T_FOSSE - 1.2), loc.call(sx * e2, hc, T_TOUR_FOND - 0.4), l.r_porteur(), "cable", 8)
		# [w, y et t de la chape ; w, y du départ ; rayon du câble ; largeur, hauteur, longueur des flasques]
		for q in [[0.42, 3.30, T_ANCRE, e2, hc, l.r_porteur(), 0.34, 0.55, 1.9],
				[1.0, 3.90, T_ANCRE + 0.8, 0.25, y_r, Telepherique.D_PORTE_RETOUR / 2000.0, 0.22, 0.36, 1.5]]:
			var a: Vector3 = loc.call(sx * float(q[0]), q[1], q[2])
			var haut: Vector3 = loc.call(sx * float(q[3]), q[4], T_TOUR_FOND - 0.4)
			var u: Vector3 = (a - haut).normalized()
			RemonteeKit.barre(g, haut, a, q[5], "cable", 8)
			RemonteeKit.poutre(g, a - u * 0.2, a + u * float(q[8]), q[6], q[7], "galva_pylone")
			for k in range(5):
				var c: Vector3 = a + u * (0.1 + 0.26 * k)
				RemonteeKit.barre(g, c - Vector3(float(q[6]) * 0.5 + 0.05, 0, 0), c + Vector3(float(q[6]) * 0.5 + 0.05, 0, 0), 0.035, "acier", 6)
	for e in [[-1.9, 45.4, 1.9, 45.4], [-1.9, 45.4, -1.9, 51.6], [1.9, 45.4, 1.9, 51.6], [-1.9, 51.6, 1.9, 51.6]]:
		_garde_corps(g, loc.call(e[0], Y_SOL - 0.05, e[1]), loc.call(e[2], Y_SOL - 0.05, e[3]))


# ---------------------------------------------------------------- collisions

static func collisions(l: Telepherique, corps: StaticBody3D, aval: bool) -> void:
	var P: Dictionary = plan(l, aval)
	var loc: Callable = _local(l, aval)
	var haut: Vector3 = Vector3(0, l.terrain(0.0 if aval else l.longueur_h()), 0)
	var poser := func(f: Shape3D, x: Transform3D) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = f
		x.origin += haut
		cs.transform = x
		corps.add_child(cs)
	var boite := func(taille: Vector3, x: Transform3D) -> void:
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		poser.call(bx, x)
	# (boîte de bout en bout, qui suit la pente ; `dy` : décalage de son milieu au-dessus de la ligne a-b)
	var pente := func(a: Vector3, b: Vector3, larg: float, ep: float, dy: float) -> void:
		var u: Vector3 = (b - a).normalized()
		var x: Vector3 = Vector3.UP.cross(u).normalized()
		var n: Vector3 = u.cross(x)
		boite.call(Vector3(larg, ep, a.distance_to(b) + 0.04), Transform3D(Basis(x, n, u), (a + b) * 0.5 + n * dy))
	for d in P["dalles"]:
		var pts: PackedVector3Array = PackedVector3Array()
		for q in d[0]:
			pts.append(loc.call(q.x, float(d[1]), q.y))
			pts.append(loc.call(q.x, float(d[1]) - EP, q.y))
		var cv: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		cv.points = pts
		poser.call(cv, Transform3D.IDENTITY)
	for r in P["rampes"]:
		var wm: float = (float(r[0]) + float(r[1])) * 0.5
		pente.call(loc.call(wm, r[3], r[2]), loc.call(wm, r[5], r[4]), float(r[1]) - float(r[0]), 0.2, -0.1)
	for m in P["murs"]:
		var yb: float = float(m[4])
		if is_nan(yb):
			yb = _pied(l, aval, m[0], m[1], m[2], m[3])
		if float(m[5]) > yb:
			boite.call(Vector3(float(m[1]) - float(m[0]), float(m[5]) - yb, float(m[3]) - float(m[2])),
				Transform3D(Basis.IDENTITY, loc.call((m[0] + m[1]) * 0.5, (float(m[5]) + yb) * 0.5, (m[2] + m[3]) * 0.5)))
	for e in P["garde"]:
		var a2: Vector3 = loc.call(e[0].x, e[0].y, e[0].z)
		var b2: Vector3 = loc.call(e[1].x, e[1].y, e[1].z)
		if a2.distance_to(b2) > 0.05:
			pente.call(a2, b2, 0.12, 1.3, 0.65)
	# vitres du poste et de la salle des machines
	boite.call(Vector3(0.06, 1.5, 3.9), Transform3D(Basis.IDENTITY, loc.call(-5.05, CabineDeuxEtages.H_ETAGE + 1.6, 18.2)))
	boite.call(Vector3(0.08, 3.2, 7.0), Transform3D(Basis.IDENTITY, loc.call(-W_TOUR, Y_SOL + 1.6, 26.5)))
