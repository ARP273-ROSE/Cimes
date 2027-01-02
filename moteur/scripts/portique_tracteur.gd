class_name PortiqueTracteur
extends RefCounted
## Portique-support du câble tracteur (téléphérique à tracteur libre, réglage « rouleaux_tracteur ») : sur une longue portée, le
## tracteur détendu se pose sur des rouleaux au lieu de toucher le sol. Une seule poutre double en travers des deux voies, sur
## deux paires de jambes écartées, cornes relevées aux bouts pour ramener le câble. Largeur et place : photo aérienne ouverte ;
## hauteur et sections ESTIMÉES sur une photo de reportage. Les rouleaux, longs et couchés en travers, sont entraînés par le
## câble tant qu'il est posé dessus, puis s'arrêtent sur leur élan.

const R: float = 0.15                 # rayon des rouleaux
const DZ: float = 1.0                 # demi-écart des deux poutres (et de leurs rouleaux), le long du câble
const BOUT: float = 2.7               # la poutre dépasse l'axe de chaque voie
const T_ELAN: float = 6.0             # s, arrêt d'un rouleau lâché — ESTIMÉ


## Portique en d, câble posé à la hauteur y ; rend les rouleaux [[nœud, montée ?], …].
static func construire(lg: Telepherique, d: float, y: float, rc: float) -> Array:
	var g: Node3D = Node3D.new()
	g.name = "PortiqueTracteur"
	lg._enfant(g)
	var xm: float = absf(lg._x_porteur(true))
	var larg: float = xm + BOUT
	var ya: float = y - rc - R                         # axe des rouleaux
	var yp: float = ya - 0.45                          # milieu de la poutre
	var bati: Node3D = Node3D.new()
	g.add_child(bati)
	var mat: String = "galva"
	for z in [-DZ, DZ]:
		RemonteeKit.poutre(bati, Vector3(-larg, yp, -d + z), Vector3(larg, yp, -d + z), 0.20, 0.40, mat)
		for xp in [-larg + 0.1, 0.0, larg - 0.1]:          # paliers
			RemonteeKit.poutre(bati, Vector3(xp, yp, -d + z), Vector3(xp, ya + 0.10, -d + z), 0.14, 0.14, mat)
	for s in [-1.0, 1.0]:
		for z2 in [-DZ, DZ]:
			RemonteeKit.poutre(bati, Vector3(s * larg, yp + 0.1, -d + z2), Vector3(s * (larg + 2.0), ya + 1.4, -d), 0.12, 0.12, mat)
		_jambes(lg, bati, s, d, yp, larg, mat)
	for k in range(-4, 5):
		RemonteeKit.poutre(bati, Vector3(k * larg * 0.24, yp, -d - DZ), Vector3(k * larg * 0.24, yp, -d + DZ), 0.10, 0.16, mat)
	MeshMerge.merge(bati, [], "Portique")
	var o: Array = []
	var l: float = larg - 0.35                         # un rouleau par voie et par poutre
	for s3 in [-1.0, 1.0]:
		for z3 in [-DZ, DZ]:
			var piv: Node3D = Node3D.new()
			piv.name = "Rouleau"
			piv.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s3 * (l * 0.5 + 0.12), ya, -d + z3))       # Y local → axe du rouleau
			piv.set_meta(MeshMerge.SANS_FUSION, true)
			g.add_child(piv)
			RemonteeKit.cylindre(piv, R, R, l, Transform3D.IDENTITY, "acier_noir", 20)
			RemonteeKit.cylindre(piv, 0.035, 0.035, l + 0.2, Transform3D.IDENTITY, mat, 8)
			# (flasques à quatre bras : on voit que le rouleau tourne)
			for s2 in [-1.0, 1.0]:
				for k2 in range(2):
					RemonteeKit.boite(piv, Vector3(2.0 * R + 0.05, 0.02, 0.05), Transform3D(Basis(Vector3.UP, k2 * PI * 0.5), Vector3(0, s2 * (l * 0.5 + 0.012), 0)), mat)
			MeshMerge.merge(piv, [], "Rouleau")
			o.append([piv, (s3 > 0.0) == (lg._x_porteur(true) > 0.0)])
	return o


static func _pied(lg: Telepherique, b: Node3D, x: float, z: float, y_haut: float) -> Vector3:
	var p: Vector3 = Vector3(x, minf(lg._sol(x, z), y_haut - 0.5), z)
	RemonteeKit.boite_en(b, Vector3(0.9, 0.8, 0.9), p + Vector3(0, -0.15, 0), "beton")
	return p


static func _jambes(lg: Telepherique, b: Node3D, s: float, d: float, yp: float, larg: float, mat: String) -> void:
	var hauts: Array = []
	var pieds: Array = []
	for z in [-DZ, DZ]:
		var h: Vector3 = Vector3(s * (larg - 0.2), yp - 0.15, -d + z)
		var p: Vector3 = _pied(lg, b, s * (larg + 1.0), -d + z * 1.3, h.y)
		RemonteeKit.poutre(b, p, h, 0.24, 0.24, mat, Vector3.BACK)
		RemonteeKit.poutre(b, h.lerp(p, 0.25), Vector3(s * (larg - 1.8), yp - 0.15, -d + z), 0.12, 0.12, mat, Vector3.BACK)
		hauts.append(h)
		pieds.append(p)
	for t in [0.35, 0.75]:
		RemonteeKit.poutre(b, (hauts[0] as Vector3).lerp(pieds[0], t), (hauts[1] as Vector3).lerp(pieds[1], t), 0.08, 0.08, mat)
