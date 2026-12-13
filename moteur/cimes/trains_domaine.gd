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
const Rame: GDScript = preload("res://cimes/trains_rame.gd")
const F: GDScript = preload("res://cimes/formes.gd")

const PAS: float = 2.0                     # m : maille de la voie
const LISSE_VIRAGE: float = 12.0           # m : demi-largeur du lissage à plat du tracé (trois passes)
const PAS_MAILLAGE: float = 4.0            # la voie est dessinée tous les 4 m
const TRONCON: float = 200.0               # longueur d'un morceau de maillage
const PORTEE_VOIE: float = 3000.0          # m : au-delà, la voie n'est plus dessinée
const PORTEE_FIN: float = 450.0            # traverses, fils de contact
const PORTEE_RAME: float = 5000.0
const PORTEE_CORPS: float = 250.0          # m : corps de collision des voitures proches seulement
const ECART_VOIES: float = 4.2
const DEMI_PLAT: float = 45.0              # évitement : demi-longueur à plein écart, puis raccord
const RACCORD: float = 40.0
const H_RAIL: float = 0.25                 # le dessus du rail au-dessus de la plateforme relevée
# voie : traverses, rail Vignole, crémaillère Abt à deux lames (cotes usuelles, ESTIMÉ pour chaque ligne)
const PAS_TRAVERSES: float = 0.60
const PAS_DENTS: float = 0.12
const Y_PIED_DENT: float = 0.020           # au-dessus du rail
const Y_TETE_DENT: float = 0.065
const CELLULE: float = 30.0                # détails de près (dents, selles, attaches) : par cellules
const DETAIL_JUSQUA: float = 110.0
const DETAIL_RENDU: float = 170.0
# marche (ESTIMÉ sans vitesse donnée) : vitesse de ligne, accélération, arrêts
const V_CREMAILLERE: float = 7.5           # m/s (27 km/h)
const V_ADHERENCE: float = 14.0            # m/s (50 km/h)
const ACCELERATION: float = 0.6            # m/s²
const ARRET_S: float = 25.0
const TERMINUS_S: float = 50.0
# une rame toutes les cinq minutes environ, par sens (décision de l'utilisateur du 09/12/2026 : « trains rapides et
# fréquents, pas l'horaire réel » ; à dix minutes, depuis la plupart des remontées de Chamonix, aucune rame ne passait
# jamais à moins d'un kilomètre — retour du 11/12 : « on ne voit pas les trains »)
const CADENCE_S: float = 300.0
const RAMES_MAX: int = 16
const DT_TABLE: float = 0.5
# quais
const LARGEUR_QUAI: float = 2.6
const JEU_QUAI: float = 0.10
const L_RAMPE: float = 6.0
const GARE_LONG: float = 26.0              # m : bâtiment de gare d'un arrêt nommé (ESTIMÉ)
const GARE_PROF: float = 9.0
const GARE_H: float = 5.0

var pret: bool = false
var lignes: Array = []
var rames: Array = []
var _relief: Object = null
var _main: Node = null
var _mats: Dictionary = {}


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
		_poser_quais(l)
		_poser_rames(l)
		_prevoir_voie(l)
	_lancer_voie()
	var resume: Array = []
	for l in lignes:
		resume.append({"cle": l["cle"], "longueur": snappedf(l["L"], 1.0), "arrets": (l["stops"] as Array).size(),
			"rames": l["n_rames"], "evitements": (l["boucles"] as Array).size(), "trajet_s": snappedf(l["T"], 1.0)})
	print("CIMES_TRAINS ", JSON.stringify(resume))


# --- voie : points, ouvrages, arrêts -------------------------------------------------------------------------------

## La ligne relevée, remise à pas égal : P (dessus du rail, tous les PAS m), ouvrage par point (0 dehors, 1 tunnel,
## 2 pont, 3 viaduc de maçonnerie), arrêts (abscisses, les deux bouts compris).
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
	# virages : la carte donne la voie en segments droits (angles de plusieurs degrés tous les 20 à 50 m) ; le tracé à
	# plat est lissé sur ±LISSE_VIRAGE m, bouts tenus — des courbes à la place des cassures (essai à l'écran du
	# 09/12/2026, Montenvers : « la voie fait des angles pour les virages »). Altitude inchangée.
	var demi_l: int = int(LISSE_VIRAGE / PAS)
	for passe in range(3):
		var plat: PackedVector3Array = pts.duplicate()
		for i in range(1, n - 1):
			var r: int = mini(demi_l, mini(i, n - 1 - i))
			var sx: float = 0.0
			var sz: float = 0.0
			for k in range(i - r, i + r + 1):
				sx += plat[k].x
				sz += plat[k].z
			pts[i].x = sx / (2 * r + 1)
			pts[i].z = sz / (2 * r + 1)
	var ouvr: PackedByteArray = PackedByteArray()
	ouvr.resize(n)
	ouvr.fill(0)
	for genre in [[d["tunnels"], 1], [d["ponts"], 2], [d.get("viaducs", []), 3]]:
		for iv in genre[0]:
			for i in range(int(ceil((iv as Vector2).x / PAS)), mini(int(floor((iv as Vector2).y / PAS)) + 1, n)):
				ouvr[i] = int(genre[1])
	# le relief affiché dépasse la plateforme relevée par endroits (versants raides, tranchées que la maille du sol ne
	# porte pas) : la voie est levée jusqu'à lui, hors ouvrages, sur une bosse large — jamais abaissée (un remblai est
	# dessiné dessous). Aussi avec le sol au mètre : au Montenvers, la voie disparaissait sous la neige (essai à
	# l'écran du 09/12/2026) ; là où le sol suit la plateforme, il n'y a rien à lever.
	if _relief != null:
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
	var desc: Dictionary = Rame.description(d["rame"])
	var cotes: Dictionary = Rame.cotes(desc)
	var l: Dictionary = {"cle": d["cle"], "nom": d["nom"], "cremaillere": d["cremaillere"], "ecartement": d["ecartement"],
		"P": pts, "n": n, "L": (n - 1) * PAS, "ouvr": ouvr, "boucles": [], "desc": desc, "cotes": cotes,
		"catenaire": d["catenaire"], "plancher": desc["plancher"], "demi_rame": cotes["demi_rame"],
		"marche": true, "cran": LigneRemontee.CRANS.size() - 1, "regime": 1.0, "retard": 0.0}
	# arrêts : ceux du relevé, tenus à une demi-rame des bouts, plus les deux bouts s'ils n'en ont pas
	var bas: float = float(l["demi_rame"]) + 4.0
	var haut: float = float(l["L"]) - float(l["demi_rame"]) - 4.0
	var stops: Array = []
	for a in d["arrets"]:
		stops.append({"nom": a["nom"], "s": clampf(float(a["d"]), bas, haut), "batiment": a.get("batiment", true)})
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
	if (l["desc"] as Dictionary).has("vitesse_kmh"):
		v = float(l["desc"]["vitesse_kmh"]) / 3.6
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
	l["v_ligne"] = v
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
	var DEMI_RAME: float = l["demi_rame"]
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
	_mats = {"ballast": F.matiere(Color(0.42, 0.40, 0.38), 0.95), "neige": F.matiere(Color(0.93, 0.95, 0.98), 0.9),
		"rail": F.matiere(Color(0.36, 0.30, 0.26), 0.55, 0.6), "rail_dessus": F.matiere(Color(0.78, 0.79, 0.80), 0.3, 0.45),
		"traverse": F.matiere(Color(0.24, 0.19, 0.15), 0.9), "cremaillere": F.matiere(Color(0.40, 0.38, 0.36), 0.45, 0.75),
		"acier": F.matiere(Color(0.30, 0.29, 0.29), 0.6, 0.6), "galva": F.matiere(Color(0.62, 0.64, 0.66), 0.5, 0.5),
		"fil": F.matiere(Color(0.25, 0.17, 0.12), 0.5, 0.6), "isolant": F.matiere(Color(0.45, 0.22, 0.14), 0.4),
		"beton": F.matiere(Color(0.62, 0.61, 0.58), 0.9), "pierre": F.matiere(Color(0.47, 0.45, 0.42), 0.95),
		"tunnel": F.matiere(Color(0.20, 0.19, 0.18), 0.95, 0.0, 0.0, true), "quai": F.matiere(Color(0.55, 0.55, 0.55), 0.9),
		"bord_quai": F.matiere(Color(0.92, 0.92, 0.88), 0.8),
		"toit_gare": F.matiere(Color(0.24, 0.24, 0.26), 0.8), "vitrage_gare": F.matiere(Color(0.10, 0.12, 0.15), 0.2, 0.3)}


## Repère de la voie en s : origine sur le dessus du rail (axe de la voie), x à droite, y vertical, −z vers l'avant.
func _repere(l: Dictionary, s: float, evite: bool) -> Transform3D:
	var p: Vector3 = point_voie(l, s, evite)
	var t: Vector3 = point_voie(l, s + 1.0, evite) - point_voie(l, s - 1.0, evite)
	t.y = 0.0
	t = t.normalized() if t.length() > 0.001 else Vector3.FORWARD
	return Transform3D(Basis(Vector3(-t.z, 0.0, t.x), Vector3.UP, -t), p)


## Le même, incliné dans la pente (pièces posées sur la voie : dents, traverses, attaches).
func _repere_pente(l: Dictionary, s: float, evite: bool) -> Transform3D:
	var p: Vector3 = point_voie(l, s, evite)
	var t: Vector3 = point_voie(l, s + 1.0, evite) - point_voie(l, s - 1.0, evite)
	if t.length() < 0.001:
		return Transform3D(Basis.IDENTITY, p)
	t = t.normalized()
	var x: Vector3 = Vector3(-t.z, 0.0, t.x).normalized()
	return Transform3D(Basis(x, t.cross(x).normalized() * -1.0, -t), p)


var _a_cuire: Array = []                   # [ligne, s0, s1, sur l'évitement ?]
var _cuits: Array = []                     # morceaux cuits par le fil de travail, à poser
var _verrou: Mutex = Mutex.new()
var _tache_voie: int = -1
var _arret: bool = false
var _cellules: Array = []                  # détails de près : {l, s0, s1, evite, centre, noeud}
var _tache_detail: int = -1
var _detail_cuit: Array = []
var _detail_cellule: int = -1
var _t_detail: float = 0.0
var _bord: int = 0                # 0 à terre · 1 à bord, portes ouvertes · 2 à bord, portes fermées


## Morceaux de voie d'une ligne (TRONCON m), puis ses voies d'évitement ; cellules de détail.
func _prevoir_voie(l: Dictionary) -> void:
	var longueur: float = l["L"]
	var s: float = 0.0
	while s < longueur - 0.5:
		_a_cuire.append([l, s, minf(s + TRONCON, longueur), false])
		s += TRONCON
	for b in l["boucles"]:
		_a_cuire.append([l, maxf(float(b[0]) - DEMI_PLAT - RACCORD, 0.0), minf(float(b[0]) + DEMI_PLAT + RACCORD, longueur), true])
	for e in _a_cuire:
		if e[0] != l:
			continue
		var c: float = float(e[1])
		while c < float(e[2]) - 0.5:
			var c1: float = minf(c + CELLULE, float(e[2]))
			_cellules.append({"l": l, "s0": c, "s1": c1, "evite": e[3], "centre": point_voie(l, (c + c1) * 0.5, e[3]), "noeud": null})
			c = c1


## Les morceaux les plus proches du joueur d'abord, cuits sur un fil de travail, posés un par image (_process).
func _lancer_voie() -> void:
	var ici: Vector3 = Vector3.ZERO
	if _main != null and _main.get("skieur") != null:
		ici = (_main.get("skieur") as Node3D).global_position
	var cles: Array = []
	for e in _a_cuire:
		cles.append([point_voie(e[0], (float(e[1]) + float(e[2])) * 0.5, e[3]).distance_squared_to(ici), cles.size()])
	cles.sort()
	var ordre: Array = []
	for c in cles:
		ordre.append(_a_cuire[int(c[1])])
	_a_cuire = ordre
	if _a_cuire.is_empty():
		pret = true
		return
	_tache_voie = WorkerThreadPool.add_task(_cuire_tout.bind(_a_cuire))


func _cuire_tout(liste: Array) -> void:
	for e in liste:
		if _arret:
			return
		var c: Dictionary = _cuire_morceau(e[0], e[1], e[2], e[3])
		_verrou.lock()
		_cuits.append(c)
		_verrou.unlock()


## (fil de travail) Un morceau de voie : plateforme, rails, lames de crémaillère, traverses, ouvrages, ligne de contact.
func _cuire_morceau(l: Dictionary, s0: float, s1: float, evite: bool) -> Dictionary:
	var gros: Dictionary = {}
	var fin: Dictionary = {}
	var e: float = float(l["ecartement"]) * 0.5
	var hb: float = e + 0.62                # demi-largeur du ballast
	var profil_sol: Array = [["neige", PackedVector2Array([Vector2(-hb - 2.6, -2.9), Vector2(-hb - 0.45, -0.22), Vector2(-hb, -0.17)])],
		["ballast", PackedVector2Array([Vector2(-hb, -0.17), Vector2(hb, -0.17)])],
		["neige", PackedVector2Array([Vector2(hb, -0.17), Vector2(hb + 0.45, -0.22), Vector2(hb + 2.6, -2.9)])]]
	var plat: PackedVector2Array = PackedVector2Array([Vector2(-hb - 0.5, -0.17), Vector2(hb + 0.5, -0.17)])
	var tablier: PackedVector2Array = PackedVector2Array([Vector2(hb + 0.9, -0.17), Vector2(hb + 0.9, -1.1), Vector2(-hb - 0.9, -1.1), Vector2(-hb - 0.9, -0.17)])
	var voute: PackedVector2Array = PackedVector2Array([Vector2(-2.7, -0.17)])
	for k in range(11):
		var ang: float = PI * k / 10.0
		voute.append(Vector2(-2.7 * cos(ang), 1.6 + 3.4 * sin(ang)))
	voute.append(Vector2(2.7, -0.17))
	# rail Vignole (patin, âme, champignon), dessus poli à part
	var rails: Array = []
	var dessus: Array = []
	for cote in [-1.0, 1.0]:
		var c: float = cote * (e + 0.0275)
		rails.append(PackedVector2Array([Vector2(c - 0.055, -0.13), Vector2(c - 0.055, -0.118), Vector2(c - 0.008, -0.104),
			Vector2(c - 0.008, -0.040), Vector2(c - 0.0275, -0.032), Vector2(c - 0.0275, -0.004), Vector2(c - 0.020, 0.0)]))
		rails.append(PackedVector2Array([Vector2(c + 0.020, 0.0), Vector2(c + 0.0275, -0.004), Vector2(c + 0.0275, -0.032),
			Vector2(c + 0.008, -0.040), Vector2(c + 0.008, -0.104), Vector2(c + 0.055, -0.118), Vector2(c + 0.055, -0.13)]))
		dessus.append(PackedVector2Array([Vector2(c - 0.020, 0.0), Vector2(c + 0.020, 0.0)]))
	# lames de la crémaillère, jusqu'au pied des dents (les dents : détails de près)
	var lames: Array = []
	if l["cremaillere"]:
		for cote in [-1.0, 1.0]:
			var xa: float = cote * 0.0325 - 0.011
			lames.append(PackedVector2Array([Vector2(xa, -0.13), Vector2(xa, Y_PIED_DENT), Vector2(xa + 0.022, Y_PIED_DENT), Vector2(xa + 0.022, -0.13)]))
	var cat: Dictionary = l["catenaire"]
	var fils: Array = []
	if not cat.is_empty():
		var yf: float = cat["hauteur"]
		for xf in ([-float(cat["ecart"]) * 0.5, float(cat["ecart"]) * 0.5] if int(cat["fils"]) == 2 else [0.0]):
			fils.append(PackedVector2Array([Vector2(xf - 0.012, yf), Vector2(xf - 0.012, yf + 0.024), Vector2(xf + 0.012, yf + 0.024),
				Vector2(xf + 0.012, yf), Vector2(xf - 0.012, yf)]))
	var ouvr: PackedByteArray = l["ouvr"]
	var centre: Vector3 = point_voie(l, (s0 + s1) * 0.5, evite)
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	var s: float = s0
	var a: Transform3D = vers_local * _repere(l, s, evite)
	var genre_avant: int = -1
	while s < s1 - 0.01:
		var sb: float = minf(s + PAS_MAILLAGE, s1)
		var b: Transform3D = vers_local * _repere(l, sb, evite)
		var genre: int = ouvr[clampi(int(round((s + sb) * 0.5 / PAS)), 0, ouvr.size() - 1)]
		# (voie d'évitement : dessinée seulement là où elle s'écarte assez pour ne pas doubler la voie principale)
		var ecart: float = absf(_ecart(l, (s + sb) * 0.5))
		if not evite or ecart > 0.4:
			if genre == 1:
				F.extruder(F.surf(gros, "ballast"), a, b, plat)
				if not evite:
					F.extruder(F.surf(gros, "tunnel"), a, b, voute)
			elif genre == 3:
				# viaduc de maçonnerie : tablier de pierre, parapets pleins avec leur couronnement
				F.extruder(F.surf(gros, "ballast"), a, b, plat)
				F.extruder(F.surf(gros, "pierre"), a, b, tablier)
				for cote in [-1.0, 1.0]:
					var xp: float = cote * (hb + 0.65)
					F.extruder(F.surf(gros, "pierre"), a, b, PackedVector2Array([Vector2(xp - 0.25, -0.17), Vector2(xp - 0.25, 0.85),
						Vector2(xp + 0.25, 0.85), Vector2(xp + 0.25, -0.17), Vector2(xp - 0.25, -0.17)]))
					F.extruder(F.surf(gros, "beton"), a, b, PackedVector2Array([Vector2(xp - 0.32, 0.85), Vector2(xp - 0.32, 0.97),
						Vector2(xp + 0.32, 0.97), Vector2(xp + 0.32, 0.85), Vector2(xp - 0.32, 0.85)]))
			elif genre == 2:
				F.extruder(F.surf(gros, "ballast"), a, b, plat)
				F.extruder(F.surf(gros, "beton"), a, b, tablier)
				for cote in [-1.0, 1.0]:
					# garde-corps : lisse, sous-lisse, un montant par pas
					for yl in [1.05, 0.55]:
						F.extruder(F.surf(gros, "galva"), a, b, PackedVector2Array([Vector2(cote * (hb + 0.8) - 0.025, yl - 0.2), Vector2(cote * (hb + 0.8) - 0.025, yl - 0.15),
							Vector2(cote * (hb + 0.8) + 0.025, yl - 0.15), Vector2(cote * (hb + 0.8) + 0.025, yl - 0.2), Vector2(cote * (hb + 0.8) - 0.025, yl - 0.2)]))
					F.boite(F.surf(gros, "galva"), Vector3(cote * (hb + 0.8) - 0.03, -0.17, -0.03), Vector3(cote * (hb + 0.8) + 0.03, 0.9, 0.03), a)
			else:
				for ps in profil_sol:
					# (entre les deux voies d'un évitement : pas de talus, la plateforme est commune)
					F.extruder(F.surf(gros, ps[0]), a, b, ps[1])
			if genre_avant >= 0 and (genre == 1) != (genre_avant == 1) and not evite:
				_tete_de_tunnel(gros, a)
			for rl in rails:
				F.extruder(F.surf(gros, "rail"), a, b, rl)
			for rd in dessus:
				F.extruder(F.surf(gros, "rail_dessus"), a, b, rd)
			for lm in lames:
				F.extruder(F.surf(gros, "cremaillere"), a, b, lm)
			for fl in fils:
				F.extruder(F.surf(fin, "fil"), a, b, fl)
		genre_avant = genre
		a = b
		s = sb
	# traverses (pas fixe depuis le début de la ligne), inclinées dans la pente
	var k0: int = int(ceil(s0 / PAS_TRAVERSES))
	var st: float = k0 * PAS_TRAVERSES
	while st < s1:
		if not evite or absf(_ecart(l, st)) > 0.9:
			F.boite(F.surf(fin, "traverse"), Vector3(-e - 0.42, -0.27, -0.11), Vector3(e + 0.42, -0.13, 0.11), vers_local * _repere_pente(l, st, evite), 59)
		st += PAS_TRAVERSES
	# poteaux de la ligne de contact : hors tunnel, du côté opposé à la voie d'évitement
	if not cat.is_empty() and not evite:
		var portee: float = cat["portee"]
		var sp: float = ceil(s0 / portee) * portee
		while sp < s1:
			if ouvr[clampi(int(round(sp / PAS)), 0, ouvr.size() - 1)] != 1:
				_poteau(gros, l, vers_local * _repere(l, sp, false), _ecart(l, sp), cat)
			sp += portee
	return {"centre": centre, "gros": gros, "fin": fin}


## Tête de tunnel : deux piédroits et un bandeau de pierre autour de la voûte.
func _tete_de_tunnel(d: Dictionary, x: Transform3D) -> void:
	for cote in [-1.0, 1.0]:
		F.boite(F.surf(d, "pierre"), Vector3(minf(cote * 2.7, cote * 3.9), -1.5, -0.35), Vector3(maxf(cote * 2.7, cote * 3.9), 5.6, 0.35), x)
	F.boite(F.surf(d, "pierre"), Vector3(-3.9, 5.0, -0.35), Vector3(3.9, 6.0, 0.35), x)
	F.boite(F.surf(d, "pierre"), Vector3(-2.7, 4.3, -0.30), Vector3(-1.5, 5.0, 0.30), x)
	F.boite(F.surf(d, "pierre"), Vector3(1.5, 4.3, -0.30), Vector3(2.7, 5.0, 0.30), x)


## Poteau de la ligne de contact : fût, console tirée par un hauban, pendules et isolateurs au-dessus de chaque fil.
func _poteau(d: Dictionary, l: Dictionary, x: Transform3D, ecart_evitement: float, cat: Dictionary) -> void:
	var e: float = float(l["ecartement"]) * 0.5
	var cote: float = -signf(ecart_evitement) if absf(ecart_evitement) > 0.5 else 1.0
	var xm: float = cote * (e + 2.25)
	var yf: float = cat["hauteur"]
	var bout: float = -cote * (float(cat["ecart"]) * 0.5 + 0.35) + (ecart_evitement if absf(ecart_evitement) > 0.5 else 0.0)
	F.boite(F.surf(d, "galva"), Vector3(xm - 0.09, -1.2, -0.09), Vector3(xm + 0.09, yf + 1.9, 0.09), x)
	F.boite(F.surf(d, "beton"), Vector3(xm - 0.30, -1.6, -0.30), Vector3(xm + 0.30, -0.05, 0.30), x)
	Rame._poutre(F.surf(d, "galva"), x * Vector3(xm, yf + 0.75, 0.0), x * Vector3(bout, yf + 0.55, 0.0), 0.06, 0.06)
	Rame._poutre(F.surf(d, "galva"), x * Vector3(xm, yf + 1.75, 0.0), x * Vector3(lerpf(xm, bout, 0.72), yf + 0.62, 0.0), 0.025, 0.025)
	var axes: Array = [0.0]
	if absf(ecart_evitement) > 0.5:
		axes.append(ecart_evitement)
	for xa in axes:
		for xf in ([-float(cat["ecart"]) * 0.5, float(cat["ecart"]) * 0.5] if int(cat["fils"]) == 2 else [0.0]):
			F.boite(F.surf(d, "isolant"), Vector3(float(xa) + xf - 0.035, yf + 0.30, -0.035), Vector3(float(xa) + xf + 0.035, yf + 0.56, 0.035), x)
			F.boite(F.surf(d, "galva"), Vector3(float(xa) + xf - 0.012, yf + 0.02, -0.012), Vector3(float(xa) + xf + 0.012, yf + 0.30, 0.012), x)


func _poser_morceau(c: Dictionary) -> void:
	for e in [["gros", PORTEE_VOIE], ["fin", PORTEE_FIN]]:
		var m: ArrayMesh = F.maillage(c[e[0]], _mats)
		if m.get_surface_count() == 0:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mi.mesh = m
		mi.position = c["centre"]
		mi.visibility_range_end = e[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Piles sous les ponts : une tous les 24 m, du tablier au sol affiché, là où il est à plus de 3 m dessous. Sous un
## viaduc de maçonnerie : arches en plein cintre entre des piles de pierre (_arches).
## Un maillage par kilomètre de voie, placé sur place : la portée d'affichage se compte depuis lui (un seul maillage
## posé au bout de la ligne cachait tout ce qui en était à plus de PORTEE_VOIE — essai à l'écran du 09/12/2026, viaduc
## Sainte-Marie à 7,7 km du Fayet).
func _piles(l: Dictionary) -> void:
	var paquets: Dictionary = {}
	var ouvr: PackedByteArray = l["ouvr"]
	_arches(l, paquets)
	for i in range(ouvr.size() if _relief != null else 0):
		if ouvr[i] == 2 and i % 12 == 6:
			var p: Vector3 = (l["P"] as PackedVector3Array)[i]
			var h: float = float(_relief.call("hauteur_sol", p.x, p.z))
			if is_finite(h) and p.y - 1.1 - h > 3.0:
				var pq: Array = _paquet(paquets, l, i * PAS)
				var q: Vector3 = p - (pq[1] as Vector3)
				F.boite(F.surf(pq[0], "pierre"), Vector3(q.x - 1.3, h - 1.0 - (pq[1] as Vector3).y, q.z - 0.8), Vector3(q.x + 1.3, q.y - 1.1, q.z + 0.8))
	for k in paquets:
		var pq: Array = paquets[k]
		if (pq[0] as Dictionary).is_empty():
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mi.mesh = F.maillage(pq[0], _mats)
		mi.position = pq[1]
		mi.visibility_range_end = PORTEE_VOIE
		add_child(mi)


## [surfaces, origine] du maillage du kilomètre de voie où tombe l'abscisse s.
func _paquet(paquets: Dictionary, l: Dictionary, s: float) -> Array:
	var k: int = int(floor(s / 1000.0))
	if not paquets.has(k):
		paquets[k] = [{}, _pt(l, minf(k * 1000.0 + 500.0, float(l["L"])))]
	return paquets[k]


const ARCHE_MAX: float = 14.0               # m : ouverture la plus grande d'une arche de viaduc (ESTIMÉ)
const PILE_LONG: float = 2.2                # m : épaisseur d'une pile le long de la voie (ESTIMÉ)
const PILE_FOND: float = -70.0              # m sous le rail : une pile de viaduc descend au moins jusque-là


## Viaducs de maçonnerie : la longueur partagée en arches égales (ouverture ≤ ARCHE_MAX), une pile de pierre entre deux
## arches, du sol affiché à la naissance de l'arche ; tympans pleins de la voûte au tablier, intrados de la voûte. Le
## nombre d'arches et leurs dimensions sont ESTIMÉS (la carte ne donne que la longueur de l'ouvrage).
func _arches(l: Dictionary, paquets: Dictionary) -> void:
	var ouvr: PackedByteArray = l["ouvr"]
	var hb: float = float(l["ecartement"]) * 0.5 + 0.62 + 0.9         # (demi-largeur du tablier)
	var i: int = 0
	while i < ouvr.size():
		if ouvr[i] != 3:
			i += 1
			continue
		var j: int = i
		while j + 1 < ouvr.size() and ouvr[j + 1] == 3:
			j += 1
		var s0: float = i * PAS
		var s1: float = j * PAS
		i = j + 1
		var pq: Array = _paquet(paquets, l, s0)
		var d: Dictionary = pq[0]
		var origine: Vector3 = pq[1]
		var n: int = maxi(int(ceil((s1 - s0) / (ARCHE_MAX + PILE_LONG))), 1)
		var travee: float = (s1 - s0) / n
		var r: float = (travee - PILE_LONG) * 0.5
		# piles (les culées aux deux bouts comprises), alignées sur la voie
		for k in range(n + 1):
			var sp: float = s0 + k * travee
			var x: Transform3D = _repere(l, sp, false)
			var p: Vector3 = x.origin
			# (le sol affiché à ce moment-là est souvent le relief à 25 m, qui comble un ravin étroit : la pile descend
			#  au moins à PILE_FOND sous le rail, sa partie enterrée reste cachée — essai à l'écran du 09/12/2026, Sainte-Marie)
			var h: float = float(_relief.call("hauteur_sol", p.x, p.z)) if _relief != null else NAN
			var naissance: float = -1.1 - r
			var bas: float = minf(h - 1.5 - p.y, PILE_FOND) if is_finite(h) else PILE_FOND
			x.origin -= origine
			var demi: float = PILE_LONG * (0.5 if k > 0 and k < n else 0.8)
			F.boite(F.surf(d, "pierre"), Vector3(-hb, bas, -demi), Vector3(hb, naissance + 0.1, demi), x)
			# (fruit de la pile : un empattement au pied, plus large)
			F.boite(F.surf(d, "pierre"), Vector3(-hb - 0.4, bas, -demi - 0.4), Vector3(hb + 0.4, minf(bas + 2.5, naissance), demi + 0.4), x)
		# voûtes : tympans des deux côtés et intrados, par tranches de 1 m le long de la voie
		for k in range(n):
			var sa: float = s0 + k * travee + PILE_LONG * 0.5
			var sb: float = sa + 2.0 * r
			var m: int = maxi(int(ceil(sb - sa)), 2)
			for q in range(m):
				var ua: float = float(q) / m
				var ub: float = float(q + 1) / m
				var xa: Transform3D = _repere(l, lerpf(sa, sb, ua), false)
				var xb: Transform3D = _repere(l, lerpf(sa, sb, ub), false)
				xa.origin -= origine
				xb.origin -= origine
				var ya: float = -1.1 - r + r * sqrt(maxf(1.0 - pow(2.0 * ua - 1.0, 2.0), 0.0))
				var yb: float = -1.1 - r + r * sqrt(maxf(1.0 - pow(2.0 * ub - 1.0, 2.0), 0.0))
				# (sous la voûte : du dessous du tablier à la naissance hors de l'arche, rien dessous)
				for cote in [-1.0, 1.0]:
					var c: float = cote * hb
					F.quad_vers(F.surf(d, "pierre"), xa * Vector3(c, ya, 0.0), xb * Vector3(c, yb, 0.0), xb * Vector3(c, -1.1, 0.0),
						xa * Vector3(c, -1.1, 0.0), xa.basis.x * cote)
				F.quad_vers(F.surf(d, "pierre"), xa * Vector3(-hb, ya, 0.0), xa * Vector3(hb, ya, 0.0), xb * Vector3(hb, yb, 0.0),
					xb * Vector3(-hb, yb, 0.0), -xa.basis.y)


# --- détails de près : dents de la crémaillère, selles, attaches des rails ----------------------------------------------

## (fil de travail) Une cellule : chaque dent des deux lames (décalées d'un demi-pas, système Abt), une selle par
## traverse sous la crémaillère, les attaches des rails sur chaque traverse.
func _cuire_detail(l: Dictionary, s0: float, s1: float, evite: bool, centre: Vector3) -> Dictionary:
	var d: Dictionary = {}
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	var e: float = float(l["ecartement"]) * 0.5
	if l["cremaillere"]:
		var dents: RefCounted = F.surf(d, "cremaillere")
		var k: int = int(ceil(s0 / PAS_DENTS))
		while k * PAS_DENTS < s1:
			for lame in range(2):
				var sd: float = k * PAS_DENTS + lame * PAS_DENTS * 0.5
				if evite and absf(_ecart(l, sd)) < 0.9:
					continue
				var x: Transform3D = vers_local * _repere_pente(l, sd, evite)
				var xc: float = (-0.0325 if lame == 0 else 0.0325)
				var p: Array = []
				for cx in [xc - 0.011, xc + 0.011]:
					for q in [Vector2(0.036, Y_PIED_DENT), Vector2(0.019, Y_TETE_DENT), Vector2(-0.019, Y_TETE_DENT), Vector2(-0.036, Y_PIED_DENT)]:
						p.append(x * Vector3(cx, q.y, q.x))
				F.quad_vers(dents, p[1], p[2], p[6], p[5], x.basis.y)                     # tête
				F.quad_vers(dents, p[0], p[1], p[5], p[4], x.basis.z + x.basis.y * 0.4)   # flanc arrière
				F.quad_vers(dents, p[2], p[3], p[7], p[6], -x.basis.z + x.basis.y * 0.4)  # flanc avant
				F.quad_vers(dents, p[0], p[1], p[2], p[3], -x.basis.x)                    # joue gauche
				F.quad_vers(dents, p[4], p[5], p[6], p[7], x.basis.x)                     # joue droite
			k += 1
	var kt: int = int(ceil(s0 / PAS_TRAVERSES))
	while kt * PAS_TRAVERSES < s1:
		var st: float = kt * PAS_TRAVERSES
		kt += 1
		if evite and absf(_ecart(l, st)) < 0.9:
			continue
		var xt: Transform3D = vers_local * _repere_pente(l, st, evite)
		if l["cremaillere"]:
			# selle : semelle boulonnée sur la traverse, deux joues qui serrent les lames
			F.boite(F.surf(d, "acier"), Vector3(-0.13, -0.13, -0.08), Vector3(0.13, -0.105, 0.08), xt)
			for xj in [-0.052, 0.0, 0.052]:
				F.boite(F.surf(d, "acier"), Vector3(xj - 0.008, -0.105, -0.06), Vector3(xj + 0.008, -0.01, 0.06), xt)
			for xb in [-0.10, 0.10]:
				F.boite(F.surf(d, "acier"), Vector3(xb - 0.012, -0.105, -0.012), Vector3(xb + 0.012, -0.085, 0.012), xt)
		for cote in [-1.0, 1.0]:
			var c: float = cote * (e + 0.0275)
			F.boite(F.surf(d, "acier"), Vector3(c - 0.10, -0.13, -0.07), Vector3(c + 0.10, -0.122, 0.07), xt)
			for xa in [c - 0.075, c + 0.075]:
				F.boite(F.surf(d, "acier"), Vector3(xa - 0.016, -0.122, -0.016), Vector3(xa + 0.016, -0.095, 0.016), xt)
				F.boite(F.surf(d, "acier"), Vector3(minf(xa, lerpf(xa, c, 0.45)), -0.118, -0.03), Vector3(maxf(xa, lerpf(xa, c, 0.45)), -0.108, 0.03), xt)
	return d


## Cellule de détail la plus proche de la caméra à faire, cellules lointaines rendues.
func _avancer_details(delta: float) -> void:
	if _tache_detail >= 0:
		if not WorkerThreadPool.is_task_completed(_tache_detail):
			return
		WorkerThreadPool.wait_for_task_completion(_tache_detail)
		_tache_detail = -1
		var c: Dictionary = _cellules[_detail_cellule]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mi.mesh = F.maillage(_detail_cuit[0], _mats)
		mi.position = c["centre"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		c["noeud"] = mi
		_detail_cuit = []
		return
	_t_detail -= delta
	if _t_detail > 0.0:
		return
	_t_detail = 0.2
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if cam == null:
		return
	var q: Vector3 = cam.global_position
	var best: float = DETAIL_JUSQUA * DETAIL_JUSQUA
	var choix: int = -1
	for i in range(_cellules.size()):
		var c2: Dictionary = _cellules[i]
		var d2: float = (c2["centre"] as Vector3).distance_squared_to(q)
		if c2["noeud"] != null:
			if d2 > DETAIL_RENDU * DETAIL_RENDU:
				(c2["noeud"] as Node).queue_free()
				c2["noeud"] = null
		elif d2 < best:
			best = d2
			choix = i
	if choix >= 0:
		_detail_cellule = choix
		var c3: Dictionary = _cellules[choix]
		_detail_cuit = [null]
		_tache_detail = WorkerThreadPool.add_task(func() -> void:
			_detail_cuit[0] = _cuire_detail(c3["l"], c3["s0"], c3["s1"], c3["evite"], c3["centre"]))


func _exit_tree() -> void:
	_arret = true
	if _tache_voie >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache_voie)
		_tache_voie = -1
	if _tache_detail >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache_detail)
		_tache_detail = -1


# --- quais -----------------------------------------------------------------------------------------------------------

## Un quai par arrêt, à hauteur de plancher, rampes aux deux bouts ; un second de l'autre côté de la voie d'évitement
## s'il y en a une à cet arrêt. Maillage et corps de collision (décor).
func _poser_quais(l: Dictionary) -> void:
	for st in l["stops"]:
		var s: float = st["s"]
		var e: float = _ecart(l, s)
		var cote: float = -signf(e) if absf(e) > 0.5 else _cote_libre(l, s)
		st["cote"] = cote
		_quai(l, s, false, cote)
		if absf(e) > 0.5:
			_quai(l, s, true, signf(e))
		# (derrière le quai de la voie principale. Avant : comptée depuis la voie d'évitement mais du côté de la voie
		# principale — aux arrêts à évitement le bâtiment était posé SUR la voie principale et son quai ; on n'y tenait
		# pas debout, banc_depart --trains du 13/12/2026 : Legendär, Findelbach, Riffelalp)
		if String(st["nom"]) != "" and st.get("batiment", true):
			_gare(l, s, false, cote)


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


const PENTE_ACCES: float = 0.20            # rampe d'accès au quai depuis le sol (ESTIMÉ)
const ACCES_MAX: float = 40.0              # m : au plus (8 m de dénivelé)


## Longueur de la rampe d'accès à ajouter au bout d'un quai (abscisse s_bout, vers `sens`) pour qu'elle touche le sol
## affiché, à x_mi de l'axe de la voie ; 0 si le sol est déjà au niveau du rail (à 0,25 m près) ou sans relief.
func _acces_quai(l: Dictionary, s_bout: float, sens: float, evite: bool, x_mi: float) -> float:
	if _relief == null:
		return 0.0
	var d: float = 0.0
	while d <= ACCES_MAX:
		var s2: float = s_bout + sens * d
		if s2 < 1.0 or s2 > float(l["L"]) - 1.0:
			return maxf(d - 2.0, 0.0)
		var p: Vector3 = _repere(l, s2, evite) * Vector3(x_mi, -0.17 - PENTE_ACCES * d, 0.0)
		var sol: float = float(_relief.call("hauteur_sol", p.x, p.z))
		if not is_finite(sol) or p.y <= sol + (0.25 if d == 0.0 else 0.05):
			return d
		d += 2.0
	return ACCES_MAX


func _quai(l: Dictionary, s: float, evite: bool, cote: float) -> void:
	var d: Dictionary = {}
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	var centre: Vector3 = point_voie(l, s, evite)
	corps.position = centre
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var h_quai: float = float(l["plancher"]) - 0.03
	var x0: float = cote * (demi_l + JEU_QUAI)
	var xb: float = cote * (demi_l + JEU_QUAI + 0.30)
	var x1: float = cote * (demi_l + JEU_QUAI + LARGEUR_QUAI)
	var demi: float = float(l["demi_rame"]) + 3.0
	# au pied de ses rampes, le quai est au niveau du rail — souvent 1 à 3 m au-dessus du sol affiché (voie en remblai) :
	# on ne pouvait pas y monter à pied (banc_depart --trains --gagner du 13/12/2026, Riffelberg : revenu de la gare
	# voisine, le piéton restait 1,5 m sous le quai). Chaque rampe est prolongée en pente jusqu'au sol.
	var x_mi: float = cote * (demi_l + JEU_QUAI + LARGEUR_QUAI * 0.5)
	var acces_a: float = _acces_quai(l, s - demi - L_RAMPE, -1.0, evite, x_mi)
	var acces_b: float = _acces_quai(l, s + demi + L_RAMPE, 1.0, evite, x_mi)
	var sa: float = clampf(s - demi - L_RAMPE - acces_a, 1.0, float(l["L"]) - 1.0)
	var fin: float = clampf(s + demi + L_RAMPE + acces_b, 1.0, float(l["L"]) - 1.0)
	while sa < fin - 0.01:
		var sb: float = minf(sa + 2.0, fin)
		var a: Transform3D = vers_local * _repere(l, sa, evite)
		var b: Transform3D = vers_local * _repere(l, sb, evite)
		var ha: float = _h_quai(sa - s, demi, h_quai) - PENTE_ACCES * maxf(absf(sa - s) - demi - L_RAMPE, 0.0)
		var hb: float = _h_quai(sb - s, demi, h_quai) - PENTE_ACCES * maxf(absf(sb - s) - demi - L_RAMPE, 0.0)
		var a0: Vector3 = a * Vector3(x0, ha, 0.0)
		var ab: Vector3 = a * Vector3(xb, ha, 0.0)
		var a1: Vector3 = a * Vector3(x1, ha, 0.0)
		var b0: Vector3 = b * Vector3(x0, hb, 0.0)
		var bb: Vector3 = b * Vector3(xb, hb, 0.0)
		var b1: Vector3 = b * Vector3(x1, hb, 0.0)
		var bas: Vector3 = Vector3(0.0, -3.0, 0.0)
		var dehors: Vector3 = (a1 - a0).normalized()
		F.quad_vers(F.surf(d, "bord_quai"), a0, b0, bb, ab, Vector3.UP)
		F.quad_vers(F.surf(d, "quai"), ab, bb, b1, a1, Vector3.UP)
		F.quad_vers(F.surf(d, "quai"), a0 + bas, b0 + bas, b0, a0, -dehors)
		F.quad_vers(F.surf(d, "quai"), a1, b1, b1 + bas, a1 + bas, dehors)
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
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
	mi.mesh = F.maillage(d, _mats)
	mi.visibility_range_end = PORTEE_VOIE
	corps.add_child(mi)
	add_child(corps)


## Bâtiment de gare d'un arrêt nommé, derrière le quai (côté `cote`), au niveau du quai : murs de pierre, toit à
## deux pans dans l'axe de la voie, fenêtres et porte côté quai, fondations jusque sous le sol. Générique (ESTIMÉ :
## 26 × 9 m, 5 m sous gouttière) — la carte ne donne ni la place ni la forme des gares ; ses bâtiments sont écartés
## autour des arrêts (TrainsDonnees.points_gares). Essai à l'écran du 09/12/2026 : « les gares on les voit pas ».
func _gare(l: Dictionary, s: float, evite: bool, cote: float) -> void:
	var d: Dictionary = {}
	var x: Transform3D = _repere(l, s, evite)
	var centre: Vector3 = x.origin
	var h_q: float = float(l["plancher"]) - 0.03
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var x_mur: float = cote * (demi_l + JEU_QUAI + LARGEUR_QUAI + 0.3)
	var x_fond: float = x_mur + cote * GARE_PROF
	var xa: float = minf(x_mur, x_fond)
	var xb: float = maxf(x_mur, x_fond)
	var dl: float = GARE_LONG * 0.5
	var bas: float = h_q - 6.0
	var toit: float = h_q + GARE_H
	# (repère à plat, orienté comme la voie : un bâtiment ne penche pas avec la rampe)
	var avant: Vector3 = Vector3(-x.basis.z.x, 0.0, -x.basis.z.z).normalized()
	var b: Basis = Basis(Vector3(-avant.z, 0.0, avant.x), Vector3.UP, -avant)
	var xf: Transform3D = Transform3D(b, Vector3.ZERO)
	F.boite(F.surf(d, "pierre"), Vector3(xa, bas, -dl), Vector3(xb, toit, dl), xf)
	# toit à deux pans, débord de 0,6 m
	var m: float = (xa + xb) * 0.5
	var fa: Vector3 = Vector3(xa - 0.6, toit - 0.2, -dl - 0.6)
	var fb: Vector3 = Vector3(xb + 0.6, toit - 0.2, -dl - 0.6)
	var ga: Vector3 = Vector3(xa - 0.6, toit - 0.2, dl + 0.6)
	var gb: Vector3 = Vector3(xb + 0.6, toit - 0.2, dl + 0.6)
	var fc: Vector3 = Vector3(m, toit + GARE_PROF * 0.42, -dl - 0.6)
	var gc: Vector3 = Vector3(m, toit + GARE_PROF * 0.42, dl + 0.6)
	var st: F.Surf = F.surf(d, "toit_gare")
	F.quad_vers(st, xf * fa, xf * ga, xf * gc, xf * fc, xf.basis * Vector3(-1, 1, 0))
	F.quad_vers(st, xf * fc, xf * gc, xf * gb, xf * fb, xf.basis * Vector3(1, 1, 0))
	F.tri_vers(F.surf(d, "pierre"), xf * Vector3(xa, toit, -dl), xf * Vector3(xb, toit, -dl), xf * Vector3(m, toit + GARE_PROF * 0.42 - 0.1, -dl), xf.basis * Vector3(0, 0, -1))
	F.tri_vers(F.surf(d, "pierre"), xf * Vector3(xa, toit, dl), xf * Vector3(xb, toit, dl), xf * Vector3(m, toit + GARE_PROF * 0.42 - 0.1, dl), xf.basis * Vector3(0, 0, 1))
	# fenêtres et porte côté quai (vitrages sombres en léger relief)
	var xv: float = x_mur - cote * 0.06
	var nf: int = 6
	for k in range(nf):
		var z0: float = -dl + 2.0 + k * (GARE_LONG - 4.0) / (nf - 1) - 0.7
		var porte: bool = k == nf / 2
		var y0: float = h_q + (0.0 if porte else 1.0)
		F.boite(F.surf(d, "vitrage_gare"), Vector3(minf(xv, x_mur), y0, z0), Vector3(maxf(xv, x_mur), h_q + 2.6, z0 + 1.4), xf)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE
	mi.mesh = F.maillage(d, _mats)
	mi.visibility_range_end = PORTEE_VOIE
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	corps.position = centre
	var forme: BoxShape3D = BoxShape3D.new()
	forme.size = Vector3(xb - xa, toit - bas, GARE_LONG)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = forme
	cs.transform = Transform3D(b, b * Vector3(m, (toit + bas) * 0.5, 0.0))
	corps.add_child(cs)
	mi.position = Vector3.ZERO
	corps.add_child(mi)
	add_child(corps)


## Hauteur du dessus du quai au-dessus du rail, à la distance dz du milieu : à hauteur de plancher, puis la rampe.
static func _h_quai(dz: float, demi: float, h: float) -> float:
	var hors: float = maxf(absf(dz) - demi, 0.0)
	return lerpf(h, -0.17, clampf(hors / L_RAMPE, 0.0, 1.0))


# --- rames -----------------------------------------------------------------------------------------------------------

## Les deux caisses d'une rame de la ligne (modèles construits une fois par ligne) : maillage, vantaux, girouette,
## corps de collision marqué « vehicule ».
func _voiture(l: Dictionary, rang: int) -> Dictionary:
	if not l.has("modeles"):
		var np: int = int(l["desc"]["pantographes"])
		l["modeles"] = [Rame.caisse(l["desc"], (np + 1) / 2), Rame.caisse(l["desc"], np / 2)]
	var m: Dictionary = l["modeles"][rang]
	var v: Node3D = Node3D.new()
	v.set_meta("rame_de_train", true)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
	mi.mesh = m["mesh"]
	mi.visibility_range_end = PORTEE_RAME
	v.add_child(mi)
	var vantaux: Array = []
	for p in m["portes"]:
		var mv: MeshInstance3D = MeshInstance3D.new()
		mv.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mv.mesh = m["vantail"]
		mv.visibility_range_end = 700.0
		mv.position = p[0]
		v.add_child(mv)
		vantaux.append([mv, p[0], p[1]])
	if not (m["girouette"] as Array).is_empty():
		var lb: Label3D = Label3D.new()
		lb.text = m["girouette"][1]
		lb.font_size = 32
		lb.pixel_size = float(m["girouette"][2]) * 0.62 / 32.0
		lb.modulate = Color(1.0, 0.62, 0.10)
		lb.outline_size = 0
		lb.shaded = false
		lb.transform = m["girouette"][0]
		lb.visibility_range_end = 250.0
		v.add_child(lb)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionRame"
	corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE
	corps.collision_mask = 0
	corps.set_meta("vehicule", v)
	v.add_child(corps)
	for b in m["boites"]:
		corps.add_child(_forme(b[0], b[1]))
	var seuils: Array = []
	for b2 in m["seuils"]:
		var cs: CollisionShape3D = _forme(b2[0], b2[1])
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
			var v: Dictionary = _voiture(l, c)
			add_child(v["noeud"])
			voitures.append(v)
		rames.append({"ligne": l, "phase": k * float(l["C"]) / int(l["n_rames"]), "voitures": voitures, "etat": {}})


## Instant de l'horaire : l'heure réelle (UTC), la même pour tous les joueurs d'un salon — ils voient les rames au
## même endroit, à l'écart de leurs horloges près. Pas l'heure de jeu : chacun peut la choisir et l'accélérer, et une
## rame à soixante fois sa vitesse n'emporterait plus personne.
func instant() -> float:
	return Time.get_unix_time_from_system() if is_nan(instant_fige) else instant_fige


## (captures sur une machine lente, plusieurs secondes l'image : l'horaire est figé à cet instant — NAN : heure réelle)
var instant_fige: float = NAN


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("trains_domaine", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if not pret:
		# morceaux de voie cuits : un par image
		var c: Variant = null
		_verrou.lock()
		if not _cuits.is_empty():
			c = _cuits.pop_front()
		_verrou.unlock()
		if c != null:
			_poser_morceau(c)
		elif _tache_voie >= 0 and WorkerThreadPool.is_task_completed(_tache_voie):
			WorkerThreadPool.wait_for_task_completion(_tache_voie)
			_tache_voie = -1
			for l0 in lignes:
				_piles(l0)
			pret = true
	elif not _cellules.is_empty():
		_avancer_details(delta)
	if rames.is_empty():
		return
	var t: float = instant()
	# pupitre : régime de chaque ligne (0 arrêtée … 1 pleine vitesse), mené par rampe vers sa consigne ; le temps que la
	# ligne ne parcourt pas s'ajoute à son retard sur l'horaire. Toutes ses rames ensemble : les croisements restent sur
	# les évitements. En heure réelle, comme l'horaire.
	var dt_reel: float = clampf(t - _t_prec, 0.0, 0.5) if not is_nan(_t_prec) else 0.0
	_t_prec = t
	for l1 in lignes:
		var cible: float = float(LigneRemontee.CRANS[int(l1["cran"])]) if bool(l1["marche"]) else 0.0
		l1["regime"] = move_toward(float(l1["regime"]), cible, dt_reel / T_REGIME)
		l1["retard"] = float(l1["retard"]) + (1.0 - float(l1["regime"])) * dt_reel
	var vue: Vector3 = Vector3.ZERO
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera != null:
		vue = camera.global_position
	# (les corps suivent le joueur, pas la caméra : elle peut être loin de lui — vue libre, carte)
	var joueur: Vector3 = vue
	if _main != null and _main.get("skieur") != null:
		var sk: Node3D = _main.get("skieur")
		joueur = sk.global_position
		# à bord, le relief ne l'arrête plus : la voie passe en tunnel et en tranchée sous le sol affiché, qui
		# traverserait le plancher et le pousserait dehors. Portes fermées, le décor non plus (banc des trains du
		# 13/12/2026) : le relief posé autour d'un point de départ ou d'une gare est sur la couche du décor, et la voie
		# traverse des bâtiments — soulevé de 0,5 m puis sorti par le toit sous la pente du Tramway du Mont-Blanc (en
		# descente, 160 m après l'arrêt) et au départ de Rotenboden, balayé jusqu'au bout de la voiture et dehors par le
		# mur d'un bâtiment 185 m après le départ du Montenvers.
		# Enfermé dans sa caisse, il ne lui faut que les véhicules ; le décor revient dès que les portes s'ouvrent (quai).
		# « Dans sa caisse » : entre ses parois — au bord du quai, contre la rame, il garde la rame pour support (jusqu'à
		# 1,70 m de l'axe) et passerait à travers le quai.
		var bord: int = 0
		var r_sk: Dictionary = rame_de(sk)
		if not r_sk.is_empty():
			bord = 1
			var e_sk: Dictionary = r_sk["etat"]
			if not e_sk.is_empty() and float(e_sk["portes"]) <= 0.0:
				var l_sk: Dictionary = r_sk["ligne"]
				var loc: Vector3 = (sk.get("support") as Node3D).to_local(sk.global_position)
				if absf(loc.x) < float(l_sk["desc"]["largeur"]) * 0.5 and absf(loc.z) < float(l_sk["demi_rame"]) \
						and loc.y > float(l_sk["plancher"]) - 0.5 and loc.y < float(l_sk["plancher"]) + 2.6:
					bord = 2
		if bord != _bord:
			_bord = bord
			var masque: int = int(sk.get("collision_mask")) | CollisionsJeu.COUCHE_RELIEF | CollisionsJeu.COUCHE_DECOR
			if bord >= 1:
				masque &= ~CollisionsJeu.COUCHE_RELIEF
			if bord == 2:
				masque &= ~CollisionsJeu.COUCHE_DECOR
			sk.set("collision_mask", masque)
	for r in rames:
		var l: Dictionary = r["ligne"]
		var e: Dictionary = etat(l, t + float(r["phase"]) - float(l["retard"]))
		e["v"] = float(e["v"]) * float(l["regime"])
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
		var dehors: float = l["cotes"]["appui_dehors"]
		for c2 in range(voitures.size()):
			var v: Dictionary = voitures[c2]
			var noeud: Node3D = v["noeud"]
			noeud.visible = true
			# la caisse repose sur le bogie commun (au milieu de la rame) et sur son bogie d'extrémité ; nez dehors
			var sens: float = 1.0 if c2 == 0 else -1.0
			var pa: Vector3 = point_voie(l, float(e["s"]), e["evite"])
			var pb: Vector3 = point_voie(l, float(e["s"]) + sens * dehors, e["evite"])
			var avant: Vector3 = pb - pa
			if avant.length() < 0.01:
				continue
			noeud.global_transform = Transform3D(Basis.looking_at(avant.normalized(), Vector3.UP), (pa + pb) * 0.5)
			var proche: bool = centre.distance_squared_to(joueur) < PORTEE_CORPS * PORTEE_CORPS
			var corps: StaticBody3D = v["corps"]
			if (corps.collision_layer != 0) != proche:
				corps.collision_layer = CollisionsJeu.COUCHE_VEHICULE if proche else 0
			if float(v["portes"]) != float(e["portes"]):
				v["portes"] = e["portes"]
				for vt in v["vantaux"]:
					(vt[0] as Node3D).position = (vt[1] as Vector3) + Vector3(0.0, 0.0, float(vt[2]) * Rame.L_PORTE * 0.5 * float(e["portes"]))
				for cs in v["seuils"]:
					(cs as CollisionShape3D).disabled = float(e["portes"]) > 0.6


# --- points de départ, à bord, pupitre ---------------------------------------------------------------------------------

const T_REGIME: float = 8.0                # s : de la pleine vitesse à l'arrêt (et retour) au pupitre (ESTIMÉ)
const PORTEE_PUPITRE: float = 60.0         # m : sur le quai ou aux abords d'un arrêt, le pupitre est celui de sa ligne
var _t_prec: float = NAN
var _departs: Array = []
const SOUS_SOL_MAX: float = 1.5            # m : quai plus bas que cela sous le sol affiché → pas de point de départ (ESTIMÉ)


## Points de départ : un par arrêt de chaque ligne, bouts compris, debout au milieu de son quai (côté voie principale),
## le regard le long de la voie — [[position (monde), cap, nom, [les deux bouts du quai, au pied de ses rampes, et l'axe de la voie à l'arrêt]], …],
## comme les points de départ des édifices (main.aller_a_point). Retour d'essai du 13/12/2026 : « on ne peut pas se téléporter à une gare de train ».
func departs() -> Array:
	if not _departs.is_empty() or lignes.is_empty():
		return _departs
	for l in lignes:
		var demi_l: float = float(l["desc"]["largeur"]) * 0.5
		var stops: Array = l["stops"]
		for k in range(stops.size()):
			var st: Dictionary = stops[k]
			var x: Transform3D = _repere(l, float(st["s"]), false)
			var p: Vector3 = to_global(x * Vector3(float(st.get("cote", 1.0)) * (demi_l + JEU_QUAI + LARGEUR_QUAI * 0.5),
				float(l["plancher"]) + 0.05, 0.0))
			# (quai sous le sol affiché — bout de ligne en tunnel ou hors du relief relevé : on y arriverait dans la montagne ;
			# pas de point de départ là. banc_depart --trains du 13/12/2026 : deux bouts de ligne, 4 et 40 m sous le relief)
			if _relief != null:
				var lp: Vector3 = to_local(p)
				var sol: float = float(_relief.call("hauteur_sol", lp.x, lp.z))
				if is_finite(sol) and sol > lp.y + SOUS_SOL_MAX:
					continue
			var avant: Vector3 = -x.basis.z
			var nom: String = String(st["nom"])
			if nom == "":
				nom = "bout de ligne" if k == 0 or k == stops.size() - 1 else "arrêt"
			var bouts: Array = []
			for sens in [-1.0, 1.0]:
				var x_mi: float = float(st.get("cote", 1.0)) * (demi_l + JEU_QUAI + LARGEUR_QUAI * 0.5)
				var s_pied: float = float(st["s"]) + sens * (float(l["demi_rame"]) + 3.0 + L_RAMPE)
				var sb: float = clampf(s_pied + sens * (_acces_quai(l, s_pied, sens, false, x_mi) + 1.5), 1.0, float(l["L"]) - 1.0)
				bouts.append(to_global(_repere(l, sb, false) * Vector3(x_mi, 0.0, 0.0)))
			bouts.append(to_global(x.origin))
			_departs.append([p, atan2(-avant.x, -avant.z), "%s — %s" % [nom, String(l["nom"])], bouts])
	return _departs


## La rame qui porte ce piéton (son support est l'une de ses voitures), ou {}.
func rame_de(sk: Node) -> Dictionary:
	var sup: Variant = sk.get("support") if sk != null else null
	if sup == null or not is_instance_valid(sup) or not (sup as Node).has_meta("rame_de_train"):
		return {}
	for r in rames:
		for v in r["voitures"]:
			if v["noeud"] == sup:
				return r
	return {}


## Ligne du pupitre pour ce piéton : celle de la rame où il est, sinon celle de l'arrêt le plus proche à moins de
## `portee` (PORTEE_PUPITRE au plus) ; {} ailleurs.
func ligne_pupitre(sk: Node3D, portee: float = PORTEE_PUPITRE) -> Dictionary:
	var r: Dictionary = rame_de(sk)
	if not r.is_empty():
		return r["ligne"]
	var p: Vector3 = to_local(sk.global_position)
	var mieux: Dictionary = {}
	var d_min: float = minf(portee, PORTEE_PUPITRE)
	for l in lignes:
		for st in l["stops"]:
			var d: float = _pt(l, float(st["s"])).distance_to(p)
			if d < d_min:
				d_min = d
				mieux = l
	return mieux


## La rame de la ligne la plus proche de ce point (monde), ou {}.
func rame_proche(l: Dictionary, ou: Vector3) -> Dictionary:
	var p: Vector3 = to_local(ou)
	var mieux: Dictionary = {}
	var d_min: float = INF
	for r in rames:
		if r["ligne"] != l or (r["etat"] as Dictionary).is_empty():
			continue
		var d: float = point_voie(l, float(r["etat"]["s"]), bool(r["etat"]["evite"])).distance_squared_to(p)
		if d < d_min:
			d_min = d
			mieux = r
	return mieux


## Prochain arrêt d'une rame, dans son sens de marche (au terminus : le premier du retour) :
## {nom, distance (m le long de la voie), altitude (m, du rail)}.
func prochain_arret(r: Dictionary) -> Dictionary:
	var l: Dictionary = r["ligne"]
	var e: Dictionary = r["etat"]
	if e.is_empty():
		return {}
	var stops: Array = l["stops"]
	var s: float = e["s"]
	var k: int = -1
	if not bool(e["evite"]):
		for i in range(stops.size()):
			if float(stops[i]["s"]) > s + 1.0:
				k = i
				break
		if k < 0:
			k = stops.size() - 2
	else:
		for i in range(stops.size() - 1, -1, -1):
			if float(stops[i]["s"]) < s - 1.0:
				k = i
				break
		if k < 0:
			k = 1
	k = clampi(k, 0, stops.size() - 1)
	var nom: String = String(stops[k]["nom"])
	return {"nom": nom if nom != "" else "bout de ligne", "distance": absf(float(stops[k]["s"]) - s),
		"altitude": to_global(_pt(l, float(stops[k]["s"]))).y}


## Commande du pupitre d'une ligne : « demarrer », « arreter », « cran » (rang dans LigneRemontee.CRANS).
func commander(l: Dictionary, nom: String, arg: Variant = null) -> void:
	match nom:
		"demarrer":
			l["marche"] = true
		"arreter":
			l["marche"] = false
		"cran":
			l["cran"] = clampi(int(arg), 0, LigneRemontee.CRANS.size() - 1)


# --- plan des pistes -------------------------------------------------------------------------------------------------

## Voies pour le plan des pistes (CartePistes) : [tracé (x, z) du monde tous les ~20 m, nom de la ligne, tunnels
## (tracé par morceaux souterrains), arrêts [[(x, z) du monde, nom], …]]. Retour d'utilisateur du 11/12/2026 : « il n'y
## a pas les trains sur la carte ».
func traces_carte() -> Array:
	var res: Array = []
	if not pret:
		return res
	for l in lignes:
		var pts: PackedVector3Array = l["P"]
		var ouvr: PackedByteArray = l["ouvr"]
		var trace: PackedVector2Array = PackedVector2Array()
		var sous: PackedByteArray = PackedByteArray()
		var pas_i: int = maxi(int(20.0 / PAS), 1)
		for i in range(0, pts.size(), pas_i):
			var w: Vector3 = to_global(pts[i])
			trace.append(Vector2(w.x, w.z))
			sous.append(1 if i < ouvr.size() and ouvr[i] == 1 else 0)
		var w1: Vector3 = to_global(pts[pts.size() - 1])
		trace.append(Vector2(w1.x, w1.z))
		sous.append(0)
		var arrets: Array = []
		for st in l["stops"]:
			var wa: Vector3 = to_global(_pt(l, float(st["s"])))
			arrets.append([Vector2(wa.x, wa.z), String(st["nom"])])
		res.append([trace, String(l["nom"]), sous, arrets])
	return res


## Rames en ce moment, pour le plan : position (x, z) du monde du milieu de chaque rame, lue sur son horaire — une
## rame hors de portée de la vue n'est pas posée (son nœud reste où il était, à l'origine s'il n'a jamais été vu : la
## carte la dessinait là).
func rames_carte() -> PackedVector2Array:
	var res: PackedVector2Array = PackedVector2Array()
	for r in rames:
		var e: Dictionary = r["etat"]
		if e.is_empty():
			continue
		var p: Vector3 = to_global(point_voie(r["ligne"], float(e["s"]), bool(e["evite"])))
		res.append(Vector2(p.x, p.z))
	return res
