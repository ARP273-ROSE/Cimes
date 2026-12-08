extends Node3D
## Trains d'une station (08/12/2026, demande d'un utilisateur : « faudra faire le train du Gornergrat ») : pour chaque
## ligne de l'annexe trains.json — voie, arrêts, tunnels, ponts relevés par outils/releve_trains.py — une voie
## dessinée, des quais, et des rames qui font la navette selon un horaire fixe.
##
## Rien ici n'est propre à un lieu. Ce qui est ESTIMÉ, faute de données par ligne : la rame (deux voitures, dessinée
## ici — pas la copie d'un matériel de marque), sa vitesse, ses accélérations, les temps d'arrêt, le nombre de rames,
## la place des évitements.
##
## Voie unique : les rames qui montent et celles qui descendent se croisent sur des ÉVITEMENTS (seconde voie à
## ECART_VOIES, sur quelques dizaines de mètres). L'horaire étant fixe, les croisements tombent toujours aux mêmes
## endroits : on les calcule, et l'évitement est posé là. La rame qui descend prend la voie d'évitement.
##
## À bord : chaque voiture porte un corps de collision marqué « vehicule » — le piéton qui marche dedans est emporté
## par le moteur comme dans une rame de funiculaire ou une grande cabine (SkieurJoueur._porter). Portes ouvertes à
## l'arrêt, seuils fermés en marche.

const Donnees: GDScript = preload("res://cimes/trains_donnees.gd")

const PAS: float = 2.0                     # m : maille de la voie
const PAS_MAILLAGE: int = 2                # la voie est dessinée un point sur deux (4 m)
const TRONCON: int = 100                   # points par morceau de maillage (200 m)
const PORTEE_VOIE: float = 4000.0          # m : au-delà, la voie n'est plus dessinée
const PORTEE_RAME: float = 5000.0
const PORTEE_CORPS: float = 250.0          # m : corps de collision des voitures proches seulement
const ECART_VOIES: float = 4.2
const DEMI_PLAT: float = 45.0              # évitement : demi-longueur à plein écart, puis raccord
const RACCORD: float = 40.0
const H_RAIL: float = 0.25                 # le dessus du rail au-dessus de la plateforme relevée
# rame (ESTIMÉ) : deux voitures de 15,6 m, plancher à 1 m du rail
const L_VOITURE: float = 15.6
const DEMI_ENTRAXE: float = 8.0            # centre de voiture au centre de la rame
const DEMI_BOGIES: float = 5.0
const LARGEUR: float = 2.6
const H_PLANCHER: float = 1.0
const H_PLAFOND: float = 3.25
const Z_PORTES: float = 4.5
const L_PORTE: float = 1.5
const H_PORTE: float = 2.05
const DEMI_RAME: float = 16.0
# marche (ESTIMÉ) : vitesse de ligne, accélération, arrêts
const V_CREMAILLERE: float = 7.5           # m/s (27 km/h)
const V_ADHERENCE: float = 14.0            # m/s (50 km/h)
const ACCELERATION: float = 0.6            # m/s²
const ARRET_S: float = 25.0
const TERMINUS_S: float = 50.0
const CADENCE_S: float = 600.0             # une rame toutes les dix minutes environ, par sens
const RAMES_MAX: int = 8
const DT_TABLE: float = 0.5
# quais
const L_QUAI: float = 38.0
const LARGEUR_QUAI: float = 2.6
const JEU_QUAI: float = 0.12
const L_RAMPE: float = 6.0

var pret: bool = false
var lignes: Array = []
var rames: Array = []
var _relief: Object = null
var _main: Node = null
var _mats: Dictionary = {}
var _maillage_voiture: Array = []          # [ArrayMesh de la caisse, ArrayMesh d'un vantail]


func preparer(main: Node) -> void:
	_main = main
	_relief = main.get("relief")
	name = "Trains"
	var lues: Array = Donnees.lire()
	if lues.is_empty():
		pret = true
		return
	_materiaux()
	for d in lues:
		var l: Dictionary = _tracer(d)
		if l.is_empty():
			continue
		_horaire(l)
		_evitements(l)
		lignes.append(l)
	for l in lignes:
		await _dessiner_voie(l)
		_poser_quais(l)
		_poser_rames(l)
	pret = true
	var resume: Array = []
	for l in lignes:
		resume.append({"cle": l["cle"], "longueur": snappedf(l["L"], 1.0), "arrets": (l["stops"] as Array).size(),
			"rames": l["n_rames"], "evitements": (l["boucles"] as Array).size(), "trajet_s": snappedf(l["T"], 1.0)})
	print("CIMES_TRAINS ", JSON.stringify(resume))


# --- voie : points, ouvrages, arrêts -------------------------------------------------------------------------------

## La ligne relevée, remise à pas égal : P (dessus du rail, tous les PAS m), ouvrage par point (0 dehors, 1 tunnel,
## 2 pont), arrêts (abscisses, les deux bouts compris).
func _tracer(d: Dictionary) -> Dictionary:
	var src: PackedVector3Array = d["points"]
	var cumul: PackedFloat32Array = PackedFloat32Array([0.0])
	for k in range(1, src.size()):
		cumul.append(cumul[k - 1] + Vector2(src[k].x - src[k - 1].x, src[k].z - src[k - 1].z).length())
	var longueur: float = cumul[cumul.size() - 1]
	var n: int = int(floor(longueur / PAS)) + 1
	if n < 50:
		return {}
	var pts: PackedVector3Array = PackedVector3Array()
	pts.resize(n)
	var j: int = 0
	for i in range(n):
		var s: float = i * PAS
		while j < cumul.size() - 2 and cumul[j + 1] < s:
			j += 1
		var u: float = clampf((s - cumul[j]) / maxf(cumul[j + 1] - cumul[j], 0.001), 0.0, 1.0)
		pts[i] = src[j].lerp(src[j + 1], u) + Vector3(0.0, H_RAIL, 0.0)
	var ouvr: PackedByteArray = PackedByteArray()
	ouvr.resize(n)
	ouvr.fill(0)
	for genre in [[d["tunnels"], 1], [d["ponts"], 2]]:
		for iv in genre[0]:
			for i in range(int(ceil((iv as Vector2).x / PAS)), mini(int(floor((iv as Vector2).y / PAS)) + 1, n)):
				ouvr[i] = int(genre[1])
	# sans le sol au mètre, le relief affiché dépasse la plateforme relevée par endroits (versants raides) : la voie
	# est levée jusqu'à lui, hors ouvrages, sur une bosse large — jamais abaissée (un remblai est dessiné dessous)
	if _relief != null and not _sol_au_metre():
		var leve: PackedFloat32Array = PackedFloat32Array()
		leve.resize(n)
		leve.fill(0.0)
		for i in range(n):
			if ouvr[i] == 0:
				var h: float = float(_relief.call("hauteur_sol", pts[i].x, pts[i].z))
				if is_finite(h):
					leve[i] = clampf(h + 0.12 - pts[i].y, 0.0, 30.0)
		var large: PackedFloat32Array = leve.duplicate()
		for i in range(n):
			for k in range(maxi(i - 6, 0), mini(i + 7, n)):
				large[i] = maxf(large[i], leve[k])
		for passe in range(2):
			var lisse: PackedFloat32Array = large.duplicate()
			for i in range(n):
				var somme: float = 0.0
				var nb: int = 0
				for k in range(maxi(i - 8, 0), mini(i + 9, n)):
					somme += large[k]
					nb += 1
				lisse[i] = maxf(somme / nb, leve[i])
			large = lisse
		for i in range(n):
			pts[i].y += large[i]
	var l: Dictionary = {"cle": d["cle"], "nom": d["nom"], "cremaillere": d["cremaillere"], "ecartement": d["ecartement"],
		"P": pts, "n": n, "L": (n - 1) * PAS, "ouvr": ouvr, "boucles": []}
	# arrêts : ceux du relevé, tenus à une demi-rame des bouts, plus les deux bouts s'ils n'en ont pas
	var bas: float = DEMI_RAME + 4.0
	var haut: float = float(l["L"]) - DEMI_RAME - 4.0
	var stops: Array = []
	for a in d["arrets"]:
		stops.append({"nom": a["nom"], "s": clampf(float(a["d"]), bas, haut)})
	stops.sort_custom(func(a, b) -> bool: return float(a["s"]) < float(b["s"]))
	if stops.is_empty() or float(stops[0]["s"]) > bas + 150.0:
		stops.push_front({"nom": "", "s": bas})
	if float(stops[stops.size() - 1]["s"]) < haut - 150.0:
		stops.append({"nom": "", "s": haut})
	var tries: Array = [stops[0]]
	for k in range(1, stops.size()):
		if float(stops[k]["s"]) - float(tries[tries.size() - 1]["s"]) > 120.0:
			tries.append(stops[k])
	l["stops"] = tries
	return l


func _sol_au_metre() -> bool:
	return _relief != null and _relief.get("fin") != null and ReliefFin.niveau_hd() > 0


func _pt(l: Dictionary, s: float) -> Vector3:
	var pts: PackedVector3Array = l["P"]
	var f: float = clampf(s / PAS, 0.0, float(l["n"]) - 1.001)
	var i: int = int(f)
	return pts[i].lerp(pts[i + 1], f - i)


## Direction de la voie en s, à plat, vers les abscisses croissantes.
func _cap(l: Dictionary, s: float) -> Vector3:
	var t: Vector3 = _pt(l, s + 2.0) - _pt(l, s - 2.0)
	t.y = 0.0
	return t.normalized() if t.length() > 0.001 else Vector3.FORWARD


## Écart de la voie d'évitement en s (m, signé : + à droite dans le sens des abscisses croissantes).
func _ecart(l: Dictionary, s: float) -> float:
	for b in l["boucles"]:
		var a: float = absf(s - float(b[0]))
		if a < DEMI_PLAT + RACCORD:
			return float(b[1]) * ECART_VOIES * (1.0 - smoothstep(DEMI_PLAT, DEMI_PLAT + RACCORD, a))
	return 0.0


## Point de la voie en s : la voie principale, ou la voie d'évitement (`evite`).
func point_voie(l: Dictionary, s: float, evite: bool) -> Vector3:
	var p: Vector3 = _pt(l, s)
	if evite:
		var e: float = _ecart(l, s)
		if e != 0.0:
			var t: Vector3 = _cap(l, s)
			p += Vector3(-t.z, 0.0, t.x) * e
	return p


# --- horaire ---------------------------------------------------------------------------------------------------------

## Table de marche d'une montée : abscisse tous les DT_TABLE, d'arrêt en arrêt (départ arrêté, vitesse de ligne,
## arrêt), temps d'arrêt compris. Les descentes sont la même table lue à l'envers. Cycle : montée, terminus,
## descente, terminus.
func _horaire(l: Dictionary) -> void:
	var v: float = V_CREMAILLERE if l["cremaillere"] else V_ADHERENCE
	var table: PackedFloat32Array = PackedFloat32Array()
	var arrets: Array = []                  # [t0, t1, rang de l'arrêt] : arrêts intermédiaires
	var stops: Array = l["stops"]
	var t: float = 0.0
	for k in range(stops.size() - 1):
		var s0: float = stops[k]["s"]
		var dist: float = float(stops[k + 1]["s"]) - s0
		var t_acc: float = v / ACCELERATION
		var d_acc: float = 0.5 * v * t_acc
		var v_max: float = v
		if 2.0 * d_acc > dist:
			t_acc = sqrt(dist / ACCELERATION)
			d_acc = 0.5 * dist
			v_max = ACCELERATION * t_acc
		var t_palier: float = (dist - 2.0 * d_acc) / v_max
		var duree: float = 2.0 * t_acc + t_palier
		var t_fin: float = t + duree
		while table.size() * DT_TABLE < t_fin:
			var x: float = table.size() * DT_TABLE - t
			var d: float
			if x < t_acc:
				d = 0.5 * ACCELERATION * x * x
			elif x < t_acc + t_palier:
				d = d_acc + v_max * (x - t_acc)
			else:
				var r: float = duree - x
				d = dist - 0.5 * ACCELERATION * r * r
			table.append(s0 + d)
		t = t_fin
		if k < stops.size() - 2:
			arrets.append([t, t + ARRET_S, k + 1])
			while table.size() * DT_TABLE < t + ARRET_S:
				table.append(stops[k + 1]["s"])
			t += ARRET_S
	table.append(stops[stops.size() - 1]["s"])
	l["table"] = table
	l["T"] = (table.size() - 1) * DT_TABLE
	l["arrets_t"] = arrets
	l["C"] = 2.0 * (float(l["T"]) + TERMINUS_S)
	l["n_rames"] = clampi(int(float(l["C"]) / CADENCE_S), 1, RAMES_MAX)


func _s_table(l: Dictionary, tau: float) -> float:
	var table: PackedFloat32Array = l["table"]
	var f: float = clampf(tau / DT_TABLE, 0.0, float(table.size()) - 1.001)
	var i: int = int(f)
	return lerpf(table[i], table[i + 1], f - i)


## État d'une rame à l'instant u de son cycle : abscisse, sur la voie d'évitement ?, portes ouvertes (0..1),
## vitesse signée (m/s, + vers le haut).
func etat(l: Dictionary, u: float) -> Dictionary:
	var duree: float = l["T"]
	var cycle: float = l["C"]
	u = fposmod(u, cycle)
	var tau: float
	var descente: bool = false
	var a_quai: float = 0.0
	if u < duree:
		tau = u
	elif u < duree + TERMINUS_S:
		tau = duree
		a_quai = _ouverture(u - duree, TERMINUS_S)
	elif u < 2.0 * duree + TERMINUS_S:
		tau = duree - (u - duree - TERMINUS_S)
		descente = true
	else:
		tau = 0.0
		a_quai = _ouverture(u - 2.0 * duree - TERMINUS_S, TERMINUS_S)
	if a_quai == 0.0 and tau > 0.0 and tau < duree:
		for a in l["arrets_t"]:
			if tau >= float(a[0]) and tau <= float(a[1]):
				a_quai = _ouverture(tau - float(a[0]), float(a[1]) - float(a[0]))
				break
	var s: float = _s_table(l, tau)
	var vit: float = (_s_table(l, tau + 0.5) - _s_table(l, tau - 0.5)) * (-1.0 if descente else 1.0) \
		if tau > 0.0 and tau < duree else 0.0
	return {"s": s, "evite": descente, "portes": a_quai, "v": vit}


## Portes : ouvertes 3 s après l'arrêt, refermées 4 s avant le départ (1,5 s de course).
static func _ouverture(depuis: float, duree: float) -> float:
	return clampf((depuis - 3.0) / 1.5, 0.0, 1.0) * clampf((duree - 4.0 - depuis) / 1.5, 0.0, 1.0)


## Évitements : les abscisses où une rame qui monte croise une rame qui descend. L'horaire est périodique, donc ces
## abscisses sont fixes. Côté de la seconde voie : celui où le relief affiché est le plus près de la plateforme.
func _evitements(l: Dictionary) -> void:
	var n: int = l["n_rames"]
	var duree: float = l["T"]
	var cycle: float = l["C"]
	var lieux: Array = []
	for k in range(1, n):
		var avant: float = NAN
		var u: float = 0.0
		while u <= duree:
			var w: float = fposmod(u + k * cycle / n, cycle) - duree - TERMINUS_S
			var f: float = NAN
			if w >= 0.0 and w <= duree:
				f = _s_table(l, u) - _s_table(l, duree - w)
			if not is_nan(f) and not is_nan(avant) and avant * f <= 0.0 and (avant != 0.0 or f != 0.0):
				lieux.append(_s_table(l, u))
			avant = f
			u += DT_TABLE
	lieux.sort()
	var boucles: Array = []
	for s in lieux:
		if boucles.is_empty() or float(s) - float(boucles[boucles.size() - 1][0]) > 2.0 * DEMI_PLAT:
			boucles.append([float(s), 1.0])
	for b in boucles:
		var ecarts: Array = [0.0, 0.0]
		for ds in [-30.0, 0.0, 30.0]:
			var p: Vector3 = _pt(l, float(b[0]) + ds)
			var t: Vector3 = _cap(l, float(b[0]) + ds)
			for c in range(2):
				var q: Vector3 = p + Vector3(-t.z, 0.0, t.x) * ECART_VOIES * (1.0 if c == 0 else -1.0)
				var h: float = float(_relief.call("hauteur_sol", q.x, q.z)) if _relief != null else p.y
				ecarts[c] += absf(h - p.y) if is_finite(h) else 0.0
		b[1] = 1.0 if float(ecarts[0]) <= float(ecarts[1]) else -1.0
	l["boucles"] = boucles


## Contrôle de l'horaire d'une ligne sur un cycle entier, seconde par seconde (bancs, tests) : rames toujours sur la
## voie, vitesse la plus forte, et premier instant où deux rames se chevauchent ailleurs que sur un évitement assez
## écarté ("" : aucun).
func controler(l: Dictionary) -> Dictionary:
	var n: int = l["n_rames"]
	var cycle: float = l["C"]
	var v_max: float = 0.0
	var conflit: String = ""
	var hors: bool = false
	var u: float = 0.0
	while u < cycle:
		var etats: Array = []
		for k in range(n):
			etats.append(etat(l, u + k * cycle / n))
		for e in etats:
			v_max = maxf(v_max, absf(float(e["v"])))
			if float(e["s"]) < DEMI_RAME - 1.0 or float(e["s"]) > float(l["L"]) - DEMI_RAME + 1.0:
				hors = true
		for a in range(n):
			for b in range(a + 1, n):
				if absf(float(etats[a]["s"]) - float(etats[b]["s"])) < 2.0 * DEMI_RAME + 2.0:
					var ea: Dictionary = etats[a] if bool(etats[a]["evite"]) else etats[b]
					var autre: Dictionary = etats[b] if bool(etats[a]["evite"]) else etats[a]
					var libre: bool = bool(ea["evite"]) and not bool(autre["evite"])
					for ds in [-DEMI_RAME, 0.0, DEMI_RAME]:
						if absf(_ecart(l, float(ea["s"]) + ds)) < 3.6:
							libre = false
					if not libre and conflit == "":
						conflit = "instant %.0f s, abscisses %.0f et %.0f" % [u, float(etats[a]["s"]), float(etats[b]["s"])]
		u += 1.0
	return {"hors": hors, "v_max": v_max, "conflit": conflit}


# --- dessin de la voie -----------------------------------------------------------------------------------------------

func _materiaux() -> void:
	for e in [["ballast", Color(0.50, 0.48, 0.46), 0.95, 0.0], ["rail", Color(0.42, 0.40, 0.38), 0.45, 0.8],
			["beton", Color(0.62, 0.61, 0.58), 0.9, 0.0], ["tunnel", Color(0.20, 0.19, 0.18), 0.95, 0.0],
			["quai", Color(0.52, 0.52, 0.52), 0.9, 0.0], ["caisse", Color(0.58, 0.13, 0.10), 0.45, 0.2],
			["bande", Color(0.90, 0.87, 0.78), 0.5, 0.1], ["toit", Color(0.55, 0.57, 0.58), 0.6, 0.3],
			["chassis", Color(0.10, 0.10, 0.11), 0.7, 0.4], ["interieur", Color(0.80, 0.78, 0.72), 0.8, 0.0],
			["banc", Color(0.20, 0.30, 0.42), 0.85, 0.0], ["sol_rame", Color(0.30, 0.30, 0.32), 0.9, 0.0]]:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = e[1]
		m.roughness = e[2]
		m.metallic = e[3]
		_mats[e[0]] = m
	(_mats["tunnel"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var verre: StandardMaterial3D = StandardMaterial3D.new()
	verre.albedo_color = Color(0.20, 0.28, 0.34, 0.38)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.08
	verre.metallic = 0.3
	verre.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["verre"] = verre


## Quadrilatère a-b-c-d (deux triangles), normale de la face, ajouté aux tableaux d'un matériau.
static func _quad(t: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var nrm: Vector3 = (b - a).cross(d - a).normalized() * -1.0
	var v: PackedVector3Array = t[0]
	var nn: PackedVector3Array = t[1]
	for p in [a, b, c, a, c, d]:
		v.append(p)
		nn.append(nrm)
	t[0] = v
	t[1] = nn


## Le même, tourné pour que sa face regarde vers `dehors`.
static func _quad_vers(t: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, dehors: Vector3) -> void:
	if ((b - a).cross(d - a) * -1.0).dot(dehors) >= 0.0:
		_quad(t, a, b, c, d)
	else:
		_quad(t, d, c, b, a)


## Boîte alignée sur les axes, de `lo` à `hi`, dans les tableaux d'un matériau.
static func _boite(t: Array, lo: Vector3, hi: Vector3) -> void:
	var p: Array = []
	for k in range(8):
		p.append(Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z))
	_quad_vers(t, p[0], p[2], p[3], p[1], Vector3.FORWARD)
	_quad_vers(t, p[5], p[7], p[6], p[4], Vector3.BACK)
	_quad_vers(t, p[4], p[6], p[2], p[0], Vector3.LEFT)
	_quad_vers(t, p[1], p[3], p[7], p[5], Vector3.RIGHT)
	_quad_vers(t, p[2], p[6], p[7], p[3], Vector3.UP)
	_quad_vers(t, p[4], p[0], p[1], p[5], Vector3.DOWN)


func _maillage(surfaces: Dictionary) -> ArrayMesh:
	var m: ArrayMesh = ArrayMesh.new()
	for nom in surfaces:
		var t: Array = surfaces[nom]
		if (t[0] as PackedVector3Array).is_empty():
			continue
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = t[0]
		a[Mesh.ARRAY_NORMAL] = t[1]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, _mats[nom])
	return m


## Profil en travers extrudé de `a` à `b` : liste de points (x vers la droite, y vers le haut), un quad par segment.
static func _extruder(t: Array, a: Transform3D, b: Transform3D, profil: PackedVector2Array) -> void:
	for k in range(profil.size() - 1):
		var p0: Vector3 = Vector3(profil[k].x, profil[k].y, 0.0)
		var p1: Vector3 = Vector3(profil[k + 1].x, profil[k + 1].y, 0.0)
		_quad(t, a * p0, b * p0, b * p1, a * p1)


## Repère de la voie en s : origine sur le dessus du rail (axe de la voie), x à droite, y vertical, −z vers l'avant.
func _repere(l: Dictionary, s: float, evite: bool) -> Transform3D:
	var p: Vector3 = point_voie(l, s, evite)
	var t: Vector3 = point_voie(l, s + 1.0, evite) - point_voie(l, s - 1.0, evite)
	t.y = 0.0
	t = t.normalized() if t.length() > 0.001 else Vector3.FORWARD
	return Transform3D(Basis(Vector3(-t.z, 0.0, t.x), Vector3.UP, -t), p)


## La voie, par morceaux de 200 m (un par image : pas de gel), puis les voies d'évitement.
func _dessiner_voie(l: Dictionary) -> void:
	var n: int = l["n"]
	var i0: int = 0
	while i0 < n - 1:
		var i1: int = mini(i0 + TRONCON, n - 1)
		_morceau(l, i0 * PAS, i1 * PAS, false)
		i0 = i1
		# (--trains-d-un-coup : captures sur une machine sans carte graphique, où une image dure des minutes)
		if is_inside_tree() and not "--trains-d-un-coup" in OS.get_cmdline_user_args():
			await get_tree().process_frame
	for b in l["boucles"]:
		var s0: float = maxf(float(b[0]) - DEMI_PLAT - RACCORD, 0.0)
		var s1: float = minf(float(b[0]) + DEMI_PLAT + RACCORD, l["L"])
		_morceau(l, s0, s1, true)
	_piles(l)


func _morceau(l: Dictionary, s0: float, s1: float, evite: bool) -> void:
	var surfaces: Dictionary = {"ballast": [PackedVector3Array(), PackedVector3Array()],
		"rail": [PackedVector3Array(), PackedVector3Array()], "beton": [PackedVector3Array(), PackedVector3Array()],
		"tunnel": [PackedVector3Array(), PackedVector3Array()]}
	var g: float = float(l["ecartement"]) * 0.5
	var remblai: PackedVector2Array = PackedVector2Array([Vector2(-3.4, -2.7), Vector2(-1.5, -0.20), Vector2(1.5, -0.20), Vector2(3.4, -2.7)])
	var plat: PackedVector2Array = PackedVector2Array([Vector2(-1.5, -0.20), Vector2(1.5, -0.20)])
	var tablier: PackedVector2Array = PackedVector2Array([Vector2(2.1, -0.20), Vector2(2.1, -1.0), Vector2(-2.1, -1.0), Vector2(-2.1, -0.20)])
	var voute: PackedVector2Array = PackedVector2Array()
	for k in range(11):
		var ang: float = PI * k / 10.0
		voute.append(Vector2(-2.7 * cos(ang), 1.2 + 3.0 * sin(ang)))
	voute.insert(0, Vector2(-2.7, -0.20))
	voute.append(Vector2(2.7, -0.20))
	var rails: Array = []
	for cote in [-1.0, 1.0]:
		rails.append(PackedVector2Array([Vector2(cote * g - 0.035, -0.14), Vector2(cote * g - 0.035, 0.0),
			Vector2(cote * g + 0.035, 0.0), Vector2(cote * g + 0.035, -0.14)]))
	if l["cremaillere"]:
		rails.append(PackedVector2Array([Vector2(-0.04, -0.14), Vector2(-0.04, 0.05), Vector2(0.04, 0.05), Vector2(0.04, -0.14)]))
	var ouvr: PackedByteArray = l["ouvr"]
	var pas: float = PAS * PAS_MAILLAGE
	var s: float = s0
	var a: Transform3D = _repere(l, s, evite)
	var centre: Vector3 = point_voie(l, (s0 + s1) * 0.5, evite)
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	a = vers_local * a
	while s < s1 - 0.01:
		var sb: float = minf(s + pas, s1)
		var b: Transform3D = vers_local * _repere(l, sb, evite)
		var genre: int = ouvr[clampi(int(round((s + sb) * 0.5 / PAS)), 0, ouvr.size() - 1)]
		# (voie d'évitement : dessinée seulement là où elle s'écarte assez pour ne pas doubler la voie principale)
		if not evite or absf(_ecart(l, (s + sb) * 0.5)) > 0.4:
			if genre == 1:
				_extruder(surfaces["ballast"], a, b, plat)
				if not evite:
					_extruder(surfaces["tunnel"], a, b, voute)
			elif genre == 2:
				_extruder(surfaces["ballast"], a, b, plat)
				_extruder(surfaces["beton"], a, b, tablier)
			else:
				_extruder(surfaces["ballast"], a, b, remblai)
			for r in rails:
				_extruder(surfaces["rail"], a, b, r)
		a = b
		s = sb
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _maillage(surfaces)
	mi.position = centre
	mi.visibility_range_end = PORTEE_VOIE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Piles sous les ponts : une tous les 24 m, du tablier au sol affiché, là où il est à plus de 3 m dessous.
func _piles(l: Dictionary) -> void:
	if _relief == null:
		return
	var t: Array = [PackedVector3Array(), PackedVector3Array()]
	var ouvr: PackedByteArray = l["ouvr"]
	var origine: Vector3 = _pt(l, 0.0)
	var i: int = 0
	while i < ouvr.size():
		if ouvr[i] == 2 and i % 12 == 6:
			var p: Vector3 = (l["P"] as PackedVector3Array)[i]
			var h: float = float(_relief.call("hauteur_sol", p.x, p.z))
			if is_finite(h) and p.y - 1.0 - h > 3.0:
				var q: Vector3 = p - origine
				_boite(t, Vector3(q.x - 1.2, h - 1.0 - origine.y, q.z - 0.7), Vector3(q.x + 1.2, q.y - 1.0, q.z + 0.7))
		i += 1
	if (t[0] as PackedVector3Array).is_empty():
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _maillage({"beton": t})
	mi.position = origine
	mi.visibility_range_end = PORTEE_VOIE
	add_child(mi)


# --- quais -----------------------------------------------------------------------------------------------------------

## Un quai par arrêt, à hauteur de plancher, rampes aux deux bouts ; un second de l'autre côté de la voie d'évitement
## s'il y en a une à cet arrêt. Maillage et corps de collision (décor).
func _poser_quais(l: Dictionary) -> void:
	for st in l["stops"]:
		var s: float = st["s"]
		var e: float = _ecart(l, s)
		var cote: float = -signf(e) if absf(e) > 0.5 else _cote_libre(l, s)
		_quai(l, s, false, cote)
		if absf(e) > 0.5:
			_quai(l, s, true, signf(e))


## Côté de la voie où le relief affiché est le plus près de la plateforme (+1 droite, −1 gauche).
func _cote_libre(l: Dictionary, s: float) -> float:
	if _relief == null:
		return 1.0
	var p: Vector3 = _pt(l, s)
	var t: Vector3 = _cap(l, s)
	var d: Vector3 = Vector3(-t.z, 0.0, t.x) * 3.0
	var hd: float = float(_relief.call("hauteur_sol", p.x + d.x, p.z + d.z))
	var hg: float = float(_relief.call("hauteur_sol", p.x - d.x, p.z - d.z))
	return 1.0 if absf(hd - p.y) <= absf(hg - p.y) else -1.0


func _quai(l: Dictionary, s: float, evite: bool, cote: float) -> void:
	var t: Array = [PackedVector3Array(), PackedVector3Array()]
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	var centre: Vector3 = point_voie(l, s, evite)
	corps.position = centre
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	var x0: float = cote * (LARGEUR * 0.5 + JEU_QUAI)
	var x1: float = cote * (LARGEUR * 0.5 + JEU_QUAI + LARGEUR_QUAI)
	var demi: float = L_QUAI * 0.5
	var pas: float = 2.0
	var sa: float = clampf(s - demi - L_RAMPE, 1.0, float(l["L"]) - 1.0)
	var fin: float = clampf(s + demi + L_RAMPE, 1.0, float(l["L"]) - 1.0)
	while sa < fin - 0.01:
		var sb: float = minf(sa + pas, fin)
		var a: Transform3D = vers_local * _repere(l, sa, evite)
		var b: Transform3D = vers_local * _repere(l, sb, evite)
		var ha: float = _h_quai(sa - s, demi)
		var hb: float = _h_quai(sb - s, demi)
		var a0: Vector3 = a * Vector3(x0, ha, 0.0)
		var a1: Vector3 = a * Vector3(x1, ha, 0.0)
		var b0: Vector3 = b * Vector3(x0, hb, 0.0)
		var b1: Vector3 = b * Vector3(x1, hb, 0.0)
		var bas: Vector3 = Vector3(0.0, -3.0, 0.0)
		var dehors: Vector3 = (a1 - a0).normalized()
		_quad_vers(t, a0, b0, b1, a1, Vector3.UP)
		_quad_vers(t, a0 + bas, b0 + bas, b0, a0, -dehors)
		_quad_vers(t, a1, b1, b1 + bas, a1 + bas, dehors)
		# corps : une dalle de 30 cm sous le dessus du quai, orientée comme lui
		var milieu: Vector3 = (a0 + a1 + b0 + b1) * 0.25
		var avant: Vector3 = ((b0 + b1) - (a0 + a1)) * 0.5
		var haut: Vector3 = (a1 - a0).cross(avant).normalized()
		if haut.y < 0.0:
			haut = -haut
		var forme: BoxShape3D = BoxShape3D.new()
		forme.size = Vector3(LARGEUR_QUAI, 0.30, avant.length() + 0.05)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = forme
		cs.transform = Transform3D(Basis(haut.cross(avant.normalized()).normalized(), haut, avant.normalized()), milieu - haut * 0.15)
		corps.add_child(cs)
		sa = sb
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _maillage({"quai": t})
	mi.visibility_range_end = PORTEE_VOIE
	corps.add_child(mi)
	add_child(corps)


## Hauteur du dessus du quai au-dessus du rail, à la distance dz du milieu : à hauteur de plancher, puis la rampe.
static func _h_quai(dz: float, demi: float) -> float:
	var hors: float = maxf(absf(dz) - demi, 0.0)
	return lerpf(H_PLANCHER - 0.03, -0.15, clampf(hors / L_RAMPE, 0.0, 1.0))


# --- rames -----------------------------------------------------------------------------------------------------------

## La caisse d'une voiture (repère : axe de la voie sur le dessus du rail, au milieu de la voiture, z le long de la
## voie) : plancher, parois basses, baies vitrées, bandeau, toit, châssis, bogies, bancs. Et un vantail de porte.
func _modele_voiture() -> Array:
	if not _maillage_voiture.is_empty():
		return _maillage_voiture
	var s: Dictionary = {}
	for nom in ["caisse", "bande", "toit", "chassis", "interieur", "banc", "sol_rame", "verre"]:
		s[nom] = [PackedVector3Array(), PackedVector3Array()]
	var w: float = LARGEUR * 0.5
	var d: float = L_VOITURE * 0.5
	var ep: float = 0.07
	_boite(s["sol_rame"], Vector3(-w, H_PLANCHER - 0.12, -d), Vector3(w, H_PLANCHER, d))
	_boite(s["chassis"], Vector3(-w + 0.25, 0.50, -d + 0.3), Vector3(w - 0.25, H_PLANCHER - 0.12, d - 0.3))
	for zb in [-DEMI_BOGIES, DEMI_BOGIES]:
		_boite(s["chassis"], Vector3(-1.0, 0.06, zb - 1.3), Vector3(1.0, 0.50, zb + 1.3))
	_boite(s["toit"], Vector3(-w, H_PLAFOND, -d), Vector3(w, H_PLAFOND + 0.14, d))
	_boite(s["toit"], Vector3(-w + 0.45, H_PLAFOND + 0.14, -d + 0.5), Vector3(w - 0.45, H_PLAFOND + 0.26, d - 0.5))
	# parois latérales : trois pans entre les portes, chacun avec sa baie
	var pans: Array = [[-d, -Z_PORTES - L_PORTE * 0.5], [-Z_PORTES + L_PORTE * 0.5, Z_PORTES - L_PORTE * 0.5], [Z_PORTES + L_PORTE * 0.5, d]]
	for cote in [-1.0, 1.0]:
		var xe: float = cote * w
		var xi: float = cote * (w - ep)
		var xa: float = minf(xe, xi)
		var xb: float = maxf(xe, xi)
		for pan in pans:
			var z0: float = pan[0]
			var z1: float = pan[1]
			_boite(s["caisse"], Vector3(xa, H_PLANCHER, z0), Vector3(xb, 1.95, z1))
			_boite(s["bande"], Vector3(xa, 2.90, z0), Vector3(xb, H_PLAFOND, z1))
			_boite(s["verre"], Vector3(xa + 0.02, 1.95, z0 + 0.10), Vector3(xb - 0.02, 2.90, z1 - 0.10))
			var nb: int = maxi(int(round((z1 - z0) / 1.9)), 1)
			for k in range(nb + 1):
				var zm: float = lerpf(z0, z1, float(k) / nb)
				_boite(s["bande"], Vector3(xa, 1.95, clampf(zm - 0.06, z0, z1 - 0.12)), Vector3(xb, 2.90, clampf(zm + 0.06, z0 + 0.12, z1)))
		for zp in [-Z_PORTES, Z_PORTES]:
			_boite(s["bande"], Vector3(xa, H_PLANCHER + H_PORTE, zp - L_PORTE * 0.5), Vector3(xb, H_PLAFOND, zp + L_PORTE * 0.5))
		# bancs le long de la paroi, dans la salle du milieu et aux deux bouts
		for banc in [[-Z_PORTES + L_PORTE * 0.5 + 0.2, Z_PORTES - L_PORTE * 0.5 - 0.2], [-d + 0.9, -Z_PORTES - L_PORTE * 0.5 - 0.2],
				[Z_PORTES + L_PORTE * 0.5 + 0.2, d - 0.9]]:
			var xs0: float = cote * (w - ep - 0.48)
			var xs1: float = cote * (w - ep)
			_boite(s["banc"], Vector3(minf(xs0, xs1), H_PLANCHER + 0.40, banc[0]), Vector3(maxf(xs0, xs1), H_PLANCHER + 0.47, banc[1]))
			_boite(s["banc"], Vector3(minf(xs1 - cote * 0.07, xs1), H_PLANCHER + 0.47, banc[0]), Vector3(maxf(xs1 - cote * 0.07, xs1), H_PLANCHER + 0.95, banc[1]))
	# bouts : paroi basse, pare-brise, bandeau
	for bout in [-1.0, 1.0]:
		var ze: float = bout * d
		var zi: float = bout * (d - ep)
		_boite(s["caisse"], Vector3(-w, H_PLANCHER, minf(ze, zi)), Vector3(w, 2.0, maxf(ze, zi)))
		_boite(s["verre"], Vector3(-w + 0.15, 2.0, minf(ze, zi) + 0.02), Vector3(w - 0.15, 2.90, maxf(ze, zi) - 0.02))
		_boite(s["bande"], Vector3(-w, 2.90, minf(ze, zi)), Vector3(w, H_PLAFOND, maxf(ze, zi)))
		for xm in [-w, w - 0.15]:
			_boite(s["bande"], Vector3(xm, 2.0, minf(ze, zi)), Vector3(xm + 0.15, 2.90, maxf(ze, zi)))
	_boite(s["interieur"], Vector3(-w + ep, H_PLAFOND - 0.04, -d + ep), Vector3(w - ep, H_PLAFOND, d - ep))
	var vantail: Dictionary = {"caisse": [PackedVector3Array(), PackedVector3Array()], "verre": [PackedVector3Array(), PackedVector3Array()]}
	var lv: float = L_PORTE * 0.5
	_boite(vantail["caisse"], Vector3(-0.025, 0.0, -lv * 0.5), Vector3(0.025, 0.95, lv * 0.5))
	_boite(vantail["caisse"], Vector3(-0.025, 1.85, -lv * 0.5), Vector3(0.025, H_PORTE, lv * 0.5))
	_boite(vantail["verre"], Vector3(-0.012, 0.95, -lv * 0.5 + 0.04), Vector3(0.012, 1.85, lv * 0.5 - 0.04))
	_maillage_voiture = [_maillage(s), _maillage(vantail)]
	return _maillage_voiture


func _voiture() -> Dictionary:
	var modele: Array = _modele_voiture()
	var v: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = modele[0]
	mi.visibility_range_end = PORTEE_RAME
	v.add_child(mi)
	var w: float = LARGEUR * 0.5
	var d: float = L_VOITURE * 0.5
	var vantaux: Array = []
	for cote in [-1.0, 1.0]:
		for zp in [-Z_PORTES, Z_PORTES]:
			for sens in [-1.0, 1.0]:
				var mv: MeshInstance3D = MeshInstance3D.new()
				mv.mesh = modele[1]
				mv.visibility_range_end = 600.0
				v.add_child(mv)
				vantaux.append([mv, Vector3(cote * (w + 0.03), H_PLANCHER, zp + sens * L_PORTE * 0.25), sens])
	# corps : plancher, parois (pleine hauteur), bouts, et un seuil par porte, fermé en marche
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionRame"
	corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE
	corps.collision_mask = 0
	corps.set_meta("vehicule", v)
	v.add_child(corps)
	var boites: Array = [[Vector3(LARGEUR, 0.16, L_VOITURE), Vector3(0.0, H_PLANCHER - 0.08, 0.0)],
		[Vector3(LARGEUR, H_PLAFOND - H_PLANCHER, 0.10), Vector3(0.0, (H_PLAFOND + H_PLANCHER) * 0.5, -d + 0.05)],
		[Vector3(LARGEUR, H_PLAFOND - H_PLANCHER, 0.10), Vector3(0.0, (H_PLAFOND + H_PLANCHER) * 0.5, d - 0.05)],
		[Vector3(LARGEUR, 0.10, L_VOITURE), Vector3(0.0, H_PLAFOND + 0.05, 0.0)]]
	for cote in [-1.0, 1.0]:
		for pan in [[-d, -Z_PORTES - L_PORTE * 0.5], [-Z_PORTES + L_PORTE * 0.5, Z_PORTES - L_PORTE * 0.5], [Z_PORTES + L_PORTE * 0.5, d]]:
			boites.append([Vector3(0.10, H_PLAFOND - H_PLANCHER, float(pan[1]) - float(pan[0])),
				Vector3(cote * (w - 0.05), (H_PLAFOND + H_PLANCHER) * 0.5, (float(pan[0]) + float(pan[1])) * 0.5)])
	for b in boites:
		corps.add_child(_forme(b[0], b[1]))
	var seuils: Array = []
	for cote in [-1.0, 1.0]:
		for zp in [-Z_PORTES, Z_PORTES]:
			var cs: CollisionShape3D = _forme(Vector3(0.10, H_PLAFOND - H_PLANCHER, L_PORTE),
				Vector3(cote * (w - 0.05), (H_PLAFOND + H_PLANCHER) * 0.5, zp))
			corps.add_child(cs)
			seuils.append(cs)
	return {"noeud": v, "corps": corps, "vantaux": vantaux, "seuils": seuils, "portes": -1.0}


static func _forme(taille: Vector3, centre: Vector3) -> CollisionShape3D:
	var b: BoxShape3D = BoxShape3D.new()
	b.size = taille
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = b
	cs.position = centre
	return cs


func _poser_rames(l: Dictionary) -> void:
	for k in range(int(l["n_rames"])):
		var voitures: Array = []
		for c in range(2):
			var v: Dictionary = _voiture()
			add_child(v["noeud"])
			voitures.append(v)
		rames.append({"ligne": l, "phase": k * float(l["C"]) / int(l["n_rames"]), "voitures": voitures, "etat": {}})


## Instant de l'horaire : l'heure réelle (UTC), la même pour tous les joueurs d'un salon — ils voient les rames au
## même endroit, à l'écart de leurs horloges près. Pas l'heure de jeu : chacun peut la choisir et l'accélérer, et une
## rame à soixante fois sa vitesse n'emporterait plus personne.
func instant() -> float:
	return Time.get_unix_time_from_system()


func _process(_delta: float) -> void:
	if not pret or rames.is_empty():
		return
	var t: float = instant()
	var vue: Vector3 = Vector3.ZERO
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera != null:
		vue = camera.global_position
	for r in rames:
		var l: Dictionary = r["ligne"]
		var e: Dictionary = etat(l, t + float(r["phase"]))
		r["etat"] = e
		var centre: Vector3 = point_voie(l, e["s"], e["evite"])
		var loin2: float = centre.distance_squared_to(vue)
		var voitures: Array = r["voitures"]
		# (hors de portée : la rame n'est ni dessinée ni posée — son horaire seul continue)
		var visible_ici: bool = loin2 < PORTEE_RAME * PORTEE_RAME
		if not visible_ici:
			if bool(r.get("vue", true)):
				r["vue"] = false
				for v0 in voitures:
					(v0["noeud"] as Node3D).visible = false
					(v0["corps"] as StaticBody3D).collision_layer = 0
			continue
		r["vue"] = true
		for c in range(voitures.size()):
			var v: Dictionary = voitures[c]
			var noeud: Node3D = v["noeud"]
			noeud.visible = true
			var sc: float = float(e["s"]) + (DEMI_ENTRAXE if c == 0 else -DEMI_ENTRAXE)
			var pa: Vector3 = point_voie(l, sc - DEMI_BOGIES, e["evite"])
			var pb: Vector3 = point_voie(l, sc + DEMI_BOGIES, e["evite"])
			var avant: Vector3 = pb - pa
			if avant.length() < 0.01:
				continue
			noeud.global_transform = Transform3D(Basis.looking_at(avant.normalized(), Vector3.UP), (pa + pb) * 0.5)
			var proche: bool = loin2 < PORTEE_CORPS * PORTEE_CORPS
			var corps: StaticBody3D = v["corps"]
			if (corps.collision_layer != 0) != proche:
				corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE if proche else 0
			if float(v["portes"]) != float(e["portes"]):
				v["portes"] = e["portes"]
				for vt in v["vantaux"]:
					(vt[0] as Node3D).position = (vt[1] as Vector3) + Vector3(0.0, 0.0, float(vt[2]) * L_PORTE * 0.5 * float(e["portes"]))
				for cs in v["seuils"]:
					(cs as CollisionShape3D).disabled = float(e["portes"]) > 0.6
