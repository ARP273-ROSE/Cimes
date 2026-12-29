extends RefCounted
## Jeu entre les cabines d'un funitel et ses pylônes, balancement et vent compris (banc_gabarit_cabines --pylones) : les
## pièces dessinées de la première cabine sont promenées tous les 25 cm devant celles du pylône. La partie suspendue penche
## de l'angle qu'une rafale de travers lui donne là où elle est (LigneRemontee.raideur_roulis), doublé : rafale soudaine.
## Hors du compte : les galets et leurs balanciers mobiles, que les mors frôlent par construction.

const PAS: float = 0.10            # points posés sur les pièces (m)
const TRANCHE: float = 0.10        # hauteur des tranches de la cabine (m)
const FIN: float = 0.02            # celles du cadre et des mors (m)
const PORTEE: float = 24.0         # de part et d'autre du pylône (m)
const RECUL: float = 0.10          # balancement en long (rad) ajouté aux deux bouts de la cabine


static func points(n: Node3D, xf0: Transform3D, pas: float, saute: Array = []) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	for q in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = q
		if mi.mesh == null:
			continue
		var xf: Transform3D = mi.transform
		var p: Node = mi
		var hors: bool = false
		while p != n:
			for s in saute:
				hors = hors or (String(p.name).begins_with(s) if s is String else p == s)
			p = p.get_parent()
			if p != n:
				xf = (p as Node3D).transform * xf
		if hors:
			continue
		xf = xf0 * xf
		var f: PackedVector3Array = mi.mesh.get_faces()
		for i in range(0, f.size() - 2, 3):
			var a: Vector3 = xf * f[i]
			var b: Vector3 = xf * f[i + 1]
			var c: Vector3 = xf * f[i + 2]
			var m: int = clampi(ceili(maxf(a.distance_to(b), a.distance_to(c)) / pas), 1, 400)
			for u in range(m + 1):
				var d: Vector3 = a.lerp(b, float(u) / m)
				var e: Vector3 = a.lerp(c, float(u) / m)
				var k: int = maxi(1, ceili(d.distance_to(e) / pas))
				for w in range(k + 1):
					o.append(d.lerp(e, float(w) / k))
	return o


## tranche de hauteur (repère du câble) → [demi-largeur, demi-longueur]
static func _tranches(pts: PackedVector3Array, pas: float) -> Dictionary:
	var t: Dictionary = {}
	for p in pts:
		var h: int = floori(p.y / pas)
		var e: Vector2 = t.get(h, Vector2.ZERO)
		t[h] = Vector2(maxf(e.x, absf(p.x)), maxf(e.y, absf(p.z)))
	return t


## Penché (rad) par une rafale de `vent` m/s de travers, cabine vide en d : équilibre, doublé.
static func penche(lg: LigneRemontee, v: VehiculeRemontee, d: float, vent: float) -> float:
	var f: float = v.cxs_vent(0).x * 0.5 * Meteo.RHO_REF * vent * vent
	var l: float = v.longueur_pendule
	return 2.0 * f * l / (v.masse * 9.81 * l + lg.raideur_roulis(d))


## [{nom, montee, jeu (m), ou, jeu_fixe, ou_fixe}] par pylône et par brin.
static func mesurer(lg: LigneRemontee, vent: float) -> Array:
	var v: VehiculeRemontee = lg._vehicules[0][0]
	var susp: Dictionary = _tranches(points(v._susp, v._susp.transform * Transform3D(Basis(), Vector3.ZERO), PAS), TRANCHE)
	var fixe: Dictionary = _tranches(points(v, Transform3D.IDENTITY, 0.02, [v._susp]), FIN)
	var bas: float = float(susp.keys().min()) * TRANCHE
	var o: Array = []
	for q in lg._pyl:
		var py: PyloneRemontee = q[0]
		var d0: float = q[1]
		if not String(py.name).trim_prefix("P").is_valid_int():
			continue           # (batteries des gares : banc --halle)
		var pp: PackedVector3Array = points(py, py.transform, PAS, ["Paire"])
		for montee in [true, false]:
			var xt: float = lg._x_brin(montee)
			# (points groupés par petites cases : le même endroit n'est regardé qu'une fois)
			var cases: Dictionary = {}
			for p in pp:
				if absf(p.x - xt) < 3.0 and absf(-p.z - d0) < PORTEE:
					cases[Vector3i(roundi((p.x - xt) / 0.02), roundi(p.y / 0.02), roundi(p.z / 0.10))] = p
			var r: Dictionary = {"nom": String(py.name), "d": d0, "montee": montee, "jeu": INF, "ou": "", "jeu_fixe": INF, "ou_fixe": ""}
			var dc: float = d0 - PORTEE
			while dc <= d0 + PORTEE:
				var yc: float = lg.y_cable(dc, montee)
				var a: float = penche(lg, v, dc, vent)
				for p in cases.values():
					var dz: float = absf(-p.z - dc)
					if dz > 5.0:
						continue
					var x: float = absf(p.x - xt)
					var y: float = p.y - yc
					var bras: float = absf(y - v.pivot.y)
					var e: Vector2 = susp.get(floori(y / TRANCHE), Vector2.ZERO)
					if e.x > 0.0:
						var g: float = maxf(x - e.x - bras * a, dz - e.y - bras * RECUL)
						if g < r["jeu"]:
							r["jeu"] = g
							r["ou"] = "d %.1f, x %+.2f, y %+.2f, cabine en %.1f penchée de %.1f°" % [-p.z, p.x - xt, y, dc, rad_to_deg(a)]
					elif y < bas and y > bas - 0.6 and x < 1.2 and dz < 1.8:
						if bas - y < r["jeu"]:
							r["jeu"] = bas - y
							r["ou"] = "sous le plancher : d %.1f, x %+.2f, y %+.2f" % [-p.z, p.x - xt, y]
					# (cadre et mors, tenus par les câbles : au droit de la pièce seulement, la pente les suit)
					if dz < 0.13:
						var f: Vector2 = fixe.get(floori(y / FIN), Vector2.ZERO)
						if f.x > 0.0 and x - f.x < r["jeu_fixe"]:
							r["jeu_fixe"] = x - f.x
							r["ou_fixe"] = "d %.1f, x %+.2f, y %+.2f" % [-p.z, p.x - xt, y]
				dc += 0.25
			o.append(r)
	return o
