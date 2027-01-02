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

const LOGOS: GDScript = preload("res://scripts/logos_remontees.gd")
const Donnees: GDScript = preload("res://cimes/trains_donnees.gd")
const Rame: GDScript = preload("res://cimes/trains_rame.gd")
const Caverne: GDScript = preload("res://cimes/trains_caverne.gd")
const F: GDScript = preload("res://cimes/formes.gd")

const PAS: float = 2.0                     # m : maille de la voie
const LISSE_VIRAGE: float = 12.0           # m : demi-largeur du lissage à plat du tracé (trois passes)
# raccordements verticaux (ESTIMÉ) : demi-largeur des moyennes glissantes du profil en long. Rayon obtenu pour une
# cassure de pente Δg : ≈ 8·D/(3·Δg) — crémaillère D = 12 m : ~640 m pour 5 % de cassure (les lignes à crémaillère
# acceptent des raccords courts, quelques centaines de mètres) ; adhérence D = 32 m : ~2 800 m pour 3 %.
const DEMI_RACCORD_CREM: float = 12.0
const DEMI_RACCORD_ADH: float = 32.0
const RAYON_MIN_CREM: float = 250.0        # bancs : rayon vertical le plus court toléré (ESTIMÉ)
const RAYON_MIN_ADH: float = 700.0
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
const H_CAPOT: float = 5.9                 # m au-dessus du rail : faîte de la galerie d'un tunnel à découvert (ESTIMÉ)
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
	# (par étapes, une à la fois : d'un trait, trains et édifices figeaient l'écran de chargement 2,1 s — 28/12/2026)
	for d in lues:
		_etapes.append(_etape_tracer.bind(d))
	_etapes.append(_etape_lignes)
	if not (DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees):
		_avancer_etapes(1 << 62)


## Préparation étape par étape : avec un écran, ETAPES_US par image (une étape au moins) ; sans écran, d'un trait.
const ETAPES_US: int = 12000
## Part de chaque image donnée à la pose, en µs : l'écran d'attente l'élargit (porte.gd). 0 en jeu : un morceau de voie par
## image. Un seul par image derrière l'écran, et l'attente durait autant d'images que de morceaux : des minutes sur un PC lent.
var tranche_us: int = 0
var _edifices_poses: bool = false
var _etapes: Array = []


func en_preparation() -> bool:
	return not _etapes.is_empty()


func _avancer_etapes(fin_us: int) -> void:
	while not _etapes.is_empty():
		var e: Callable = _etapes[0]
		var t0: int = Time.get_ticks_usec()
		e.call()
		_etapes.pop_front()
		if Prof.actif:
			Prof.ajouter("trains %s" % e.get_method(), t0)
		if Time.get_ticks_usec() > fin_us:
			return


func _etape_tracer(d: Dictionary) -> void:
	var l: Dictionary = _tracer(d)
	if l.is_empty():
		return
	_horaire(l)
	_evitements(l)
	lignes.append(l)


func _etape_lignes() -> void:
	_relever_axes()
	_nommer_bouts()
	for l in lignes:
		_etapes.append(_poser_quais.bind(l))
		_etapes.append(_poser_rames.bind(l))
		_etapes.append(_prevoir_voie.bind(l))
		_etapes.append(_prevoir_percees.bind(l))
	_etapes.append(_etape_fin)


func _etape_fin() -> void:
	_lancer_voie()
	add_child(load("res://cimes/sons_trains.gd").new())       # roulement, traction, gong, portes, quai (sons_trains.gd)
	add_child(load("res://cimes/affichage_gares.gd").new())   # écrans des départs et plaques au nom des gares
	var resume: Array = []
	for l in lignes:
		resume.append({"cle": l["cle"], "longueur": snappedf(l["L"], 1.0), "arrets": (l["stops"] as Array).size(),
			"rames": l["n_rames"], "evitements": (l["boucles"] as Array).size(), "trajet_s": snappedf(l["T"], 1.0)})
	print("CIMES_TRAINS ", JSON.stringify(resume))
	for q in quais_corriges:
		print("CIMES_TRAINS quai : ", q)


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
	# profil en long : le relevé donne l'altitude par segments droits, et la voie cassait à chaque changement de pente
	# (essai à l'écran du 15/12/2026 : « tes rails forment des angles quand il y a une variation de pente »). Le profil
	# est lissé par raccordements verticaux (_lisser_profil : trois moyennes glissantes = raccord parabolique), et la
	# levée au-dessus du sol affiché est elle-même une bosse lisse ajoutée au profil — avant, `maxf(levée lissée, levée
	# brute)` remettait une cassure au pied de chaque bosse.
	var ys: PackedFloat32Array = PackedFloat32Array()
	ys.resize(n)
	for i in range(n):
		ys[i] = pts[i].y
	var w_raccord: int = int(round((DEMI_RACCORD_CREM if d["cremaillere"] else DEMI_RACCORD_ADH) / PAS))
	ys = _lisser_profil(ys, w_raccord)
	if _relief != null:
		var cible: PackedFloat32Array = PackedFloat32Array()
		cible.resize(n)
		cible.fill(-INF)
		# (sol visé : le plus haut du sol affiché et du sol à 25 m — maille à 50 m, page web : la fenêtre fine qui suit
		# la caméra remet le sol à 25 m autour du train, 0,5 à 4 m au-dessus du rail posé sur la maille à 50 m —, sur
		# l'axe et aux deux bords de la caisse : en dévers, le versant entrait dans la voiture. Banc banc_voie_sol.)
		var demi_g: float = float(Rame.description(d["rame"])["largeur"]) * 0.5 + 0.25
		var a_ligne: bool = _relief.has_method("hauteur_ligne")
		for i in range(n):
			if ouvr[i] == 0:
				var t: Vector3 = pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
				var lat: Vector3 = Vector3(-t.z, 0.0, t.x).normalized() * demi_g
				var h: float = -INF
				for q in [pts[i], pts[i] + lat, pts[i] - lat]:
					var hq: float = float(_relief.call("hauteur_relief", q.x, q.z))
					if a_ligne:
						hq = maxf(hq, float(_relief.call("hauteur_ligne", q.x, q.z)))
					if is_finite(hq):
						h = maxf(h, hq)
				if is_finite(h):
					cible[i] = minf(h + 0.12, ys[i] + 30.0)
		# deux reprises : la bosse ajoutée est lissée (elle s'étale et perd un peu de hauteur au sommet), le reste dû
		# est relevé à la seconde
		# (la bosse est refaite ENTIÈRE à chaque reprise depuis le profil lissé, sur le besoin cumulé : empilées, les
		# bosses des reprises additionnaient leurs courbures — rayon vertical de 174 m pour 250 demandés, banc_trains)
		var base: PackedFloat32Array = ys.duplicate()
		var besoin: PackedFloat32Array = PackedFloat32Array()
		besoin.resize(n)
		besoin.fill(0.0)
		# (adhérence, relance × 2 et 14 reprises : une bosse étroite ne garde qu'un quart de sa hauteur au lissage ; en 8 reprises
		# simples il manquait encore 0,26 m au Mont-Blanc Express à 4 435 m, banc_voie_sol du 27/12/2026.
		# Crémaillère : 8 reprises suffisent, et la relance y ramenait le rayon au ras des 250 m — Wengen, banc_trains.)
		var relance: float = 1.0 if d["cremaillere"] else 2.0
		for reprise in range(8 if d["cremaillere"] else 14):
			var reste: float = 0.0
			for i in range(n):
				var manque: float = maxf(cible[i] - ys[i], 0.0)
				besoin[i] += manque * (relance if reprise > 0 else 1.0)
				reste = maxf(reste, manque)
			if reste < 0.02:
				break
			# bosse : chaque point à lever étalé en parabole de rayon r_bosse (enveloppe), puis lissée sur une
			# largeur double — ses pieds et ses creux ne cassent pas plus que le reste du profil
			var r_bosse: float = RAYON_MIN_CREM * 2.6 if d["cremaillere"] else RAYON_MIN_ADH * 1.6
			var large: PackedFloat32Array = PackedFloat32Array()
			large.resize(n)
			large.fill(0.0)
			for jb in range(n):
				var hj: float = besoin[jb]
				if hj <= 0.0:
					continue
				var portee: int = int(ceil(sqrt(2.0 * hj * r_bosse) / PAS))
				for i in range(maxi(jb - portee, 0), mini(jb + portee + 1, n)):
					var ds: float = (i - jb) * PAS
					large[i] = maxf(large[i], hj - ds * ds / (2.0 * r_bosse))
			# (adhérence : trois demi-raccords — à deux, la bosse levée jusqu'au sol à 25 m et aux bords de la caisse
			# ramenait le rayon vertical à 680 m pour 700 demandés, vallée de Chamonix, banc_trains du 27/12/2026)
			large = _lisser_profil(large, (4 if d["cremaillere"] else 3) * w_raccord, false)
			for i in range(n):
				ys[i] = base[i] + large[i]
	for i in range(n):
		pts[i].y = ys[i]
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
	# (arrêt fermé — « desservi » : false — : ni arrêt à l'horaire, ni quai ; gardé dans « fermes » pour mémoire)
	var fermes: Array = []
	for a in d["arrets"]:
		if a.get("desservi", true) == false:
			fermes.append({"nom": a["nom"], "s": clampf(float(a["d"]), bas, haut)})
			continue
		stops.append({"nom": a["nom"], "s": clampf(float(a["d"]), bas, haut), "batiment": a.get("batiment", true)})
		if a.has("caverne"):
			stops[stops.size() - 1]["caverne"] = a["caverne"]
	l["fermes"] = fermes
	stops.sort_custom(func(a, b) -> bool: return float(a["s"]) < float(b["s"]))
	if stops.is_empty() or float(stops[0]["s"]) > bas + 150.0:
		stops.push_front({"nom": "", "s": bas})
	if float(stops[stops.size() - 1]["s"]) < haut - 150.0:
		stops.append({"nom": "", "s": haut})
	var tries: Array = [stops[0]]
	for k in range(1, stops.size()):
		if float(stops[k]["s"]) - float(tries[tries.size() - 1]["s"]) > 120.0:
			tries.append(stops[k])
	# bout de ligne dont le quai tombe en tunnel (relevé : le Nid d'Aigle) : reculé jusqu'à 120 m pour sortir au jour —
	# le quai, la gare et son auvent étaient dessinés contre la voûte (image du 15/12/2026)
	# Si la voûte n'y mord que de 40 m au plus (Nid d'Aigle : le relevé finit 20 m après la sortie du tunnel), c'est
	# la tête du tunnel qui recule (ESTIMÉ), pas l'arrêt.
	var demi_q: float = float(l["demi_rame"]) + 3.0 + L_RAMPE
	for k in [0, tries.size() - 1]:
		var sens: float = 1.0 if k == 0 else -1.0
		var s0: float = tries[k]["s"]
		var i0: int = maxi(int((s0 - demi_q) / PAS), 0)
		var i1: int = mini(int((s0 + demi_q) / PAS) + 1, n)
		var mordus: int = 0
		for i in range(i0, i1):
			mordus += 1 if ouvr[i] == 1 else 0
		# (et seulement si le relief n'y passe pas au-dessus de la voie : sinon c'est un vrai tunnel, l'arrêt y reste —
		# aux Montuires, le piéton posé à bord était soulevé par la montagne, banc du 15/12/2026)
		var a_ciel: bool = true
		for i in range(i0, i1):
			if ouvr[i] == 1 and _relief != null:
				var hs: float = float(_relief.call("hauteur_relief", pts[i].x, pts[i].z))
				a_ciel = a_ciel and (not is_finite(hs) or hs < pts[i].y + 1.0)
		if mordus > 0 and mordus * PAS <= 40.0 and a_ciel:
			for i in range(i0, i1):
				if ouvr[i] == 1:
					ouvr[i] = 0
			l["ouvr"] = ouvr
			quais_corriges.append("%s, bout à %.0f m : tête de tunnel reculée de %.0f m (quai au jour)" % [l["cle"], s0, mordus * PAS])
			continue
		# Bout de ligne qui sort du tunnel sous son quai, le relief passant au-dessus (Nid d'Aigle : le relevé finit 20 m
		# après la sortie, la maille du relief y porte encore 8 à 12 m de roche) : retour d'essai du 16/12/2026, « le quai
		# est entièrement hors du tunnel ; le tunnel commence au bas du quai ». La tête du tunnel est reculée au bas du quai
		# et le quai posé dans une tranchée à ciel ouvert (relief percé, murs de soutènement : _tranchee). ESTIMÉ.
		var dedans_i: int = i0 if k > 0 else i1 - 1
		var dehors_i: int = n - 1 if k > 0 else 0
		var sorties: int = 0
		for i in range(mini(dedans_i, dehors_i), maxi(dedans_i, dehors_i)):
			sorties += 1 if ouvr[i] != ouvr[i + 1] else 0
		if mordus > 0 and not a_ciel and ouvr[dedans_i] == 1 and ouvr[dehors_i] != 1 and sorties == 1:
			for i in range(i0, i1):
				if ouvr[i] == 1:
					ouvr[i] = 0
			l["ouvr"] = ouvr
			tries[k]["tranchee"] = -1.0 if k > 0 else 1.0
			quais_corriges.append("%s, bout à %.0f m : tête de tunnel reculée de %.0f m au bas du quai, quai en tranchée" % [l["cle"], s0, mordus * PAS])
			continue
		for pas_d in range(61):
			var s1: float = s0 + sens * pas_d * PAS
			if s1 < bas or s1 > haut:
				break
			var sous_voute: bool = false
			for i in range(maxi(int((s1 - demi_q) / PAS), 0), mini(int((s1 + demi_q) / PAS) + 1, n)):
				sous_voute = sous_voute or ouvr[i] == 1
			if not sous_voute:
				tries[k]["s"] = s1
				if pas_d > 0:
					quais_corriges.append("%s, bout à %.0f m : arrêt reculé de %.0f m hors du tunnel" % [l["cle"], s0, pas_d * PAS])
				break
	l["stops"] = tries
	return l


## Profil en long lissé : trois moyennes glissantes de demi-largeur w points (une cassure de pente Δg devient un
## raccord de 6·w·PAS m de long, rayon le plus court ≈ 8·w·PAS / (3·Δg)). Calcul en sommes cumulées (O(n) par passe).
## `tenir_bouts` : la courbe est prolongée en ligne droite au-delà des bouts (sinon à niveau : une bosse ajoutée).
static func _lisser_profil(y: PackedFloat32Array, w: int, tenir_bouts: bool = true) -> PackedFloat32Array:
	var n: int = y.size()
	if w < 1 or n < 3:
		return y
	# (bouts tenus : la courbe est prolongée en ligne droite au-delà de chaque bout, lissée, puis recoupée — resserrer
	# la moyenne aux bouts y laissait une cassure, banc du 15/12/2026)
	var marge: int = 3 * w + 2
	# (sans tenir les bouts — une bosse ajoutée — : prolongée à niveau)
	var cour: PackedFloat32Array = PackedFloat32Array()
	var k0: int = mini(w, n - 1)
	var g0: float = (y[k0] - y[0]) / float(k0) if tenir_bouts else 0.0
	var g1: float = (y[n - 1] - y[n - 1 - k0]) / float(k0) if tenir_bouts else 0.0
	for i in range(marge, 0, -1):
		cour.append(y[0] - g0 * i)
	cour.append_array(y)
	for i in range(1, marge + 1):
		cour.append(y[n - 1] + g1 * i)
	var nn: int = cour.size()
	for passe in range(3):
		var cumul: PackedFloat64Array = PackedFloat64Array()
		cumul.resize(nn + 1)
		cumul[0] = 0.0
		for i in range(nn):
			cumul[i + 1] = cumul[i] + cour[i]
		var sortie: PackedFloat32Array = cour.duplicate()
		for i in range(nn):
			var r: int = mini(w, mini(i, nn - 1 - i))
			sortie[i] = float((cumul[i + r + 1] - cumul[i - r]) / float(2 * r + 1))
		cour = sortie
	return cour.slice(marge, marge + n)


## Rayon de raccordement vertical le plus court de la ligne (m), et son abscisse : pente comparée sur ±10 m (bancs).
func rayon_vertical_min(l: Dictionary) -> Array:
	var pts: PackedVector3Array = l["P"]
	var k: int = int(10.0 / PAS)
	var r_min: float = INF
	var s_min: float = 0.0
	for i in range(k, pts.size() - k):
		var g0: float = (pts[i].y - pts[i - k].y) / (k * PAS)
		var g1: float = (pts[i + k].y - pts[i].y) / (k * PAS)
		var dg: float = absf(g1 - g0)
		if dg > 1e-6 and k * PAS / dg < r_min:
			r_min = k * PAS / dg
			s_min = i * PAS
	return [r_min, s_min]


## Plus forte cassure de pente d'un pas au suivant (sans raccord : la voie y fait un angle), et son abscisse.
func cassure_max(l: Dictionary) -> Array:
	var pts: PackedVector3Array = l["P"]
	var pire: float = 0.0
	var s_pire: float = 0.0
	for i in range(1, pts.size() - 1):
		var dg: float = absf((pts[i + 1].y - pts[i].y) - (pts[i].y - pts[i - 1].y)) / PAS
		if dg > pire:
			pire = dg
			s_pire = i * PAS
	return [pire, s_pire]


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
		if a < float(b[2]) + RACCORD:
			return float(b[1]) * ECART_VOIES * (1.0 - smoothstep(float(b[2]), float(b[2]) + RACCORD, a))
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
	# sens de marche affiché (girouette, écrans) : vers le début du tracé dès l'arrivée au bout, jusqu'au retour au début
	var vers_debut: bool = u >= duree and u < 2.0 * duree + TERMINUS_S
	return {"s": s, "evite": descente, "portes": a_quai, "v": vit, "u": u, "vers_debut": vers_debut}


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
	# (plein écart sur au moins 3 demi-rames de part et d'autre du croisement : la rame qui attend à un arrêt est croisée
	# par une autre qui se range sur la seconde voie à une rame d'écart, sa queue encore une demi-rame plus loin)
	var demi: float = maxf(DEMI_PLAT, 3.0 * float(l["demi_rame"]) + 3.0)
	# (croisements à moins de 2 demi-longueurs l'un de l'autre : un seul évitement, centré sur le groupe et allongé de
	# la moitié de son étendue — avant, il restait centré sur le premier et le second croisement tombait au bout)
	var groupes: Array = []
	for s in lieux:
		if groupes.is_empty() or float(s) - float(groupes[groupes.size() - 1][1]) > 2.0 * demi:
			groupes.append([float(s), float(s)])
		else:
			groupes[groupes.size() - 1][1] = float(s)
	var boucles: Array = []
	for g in groupes:
		boucles.append([(float(g[0]) + float(g[1])) * 0.5, 1.0, demi + (float(g[1]) - float(g[0])) * 0.5])
	for b in boucles:
		var ecarts: Array = [0.0, 0.0]
		for ds in [-30.0, 0.0, 30.0]:
			var p: Vector3 = _pt(l, float(b[0]) + ds)
			var t: Vector3 = _cap(l, float(b[0]) + ds)
			for c in range(2):
				var q: Vector3 = p + Vector3(-t.z, 0.0, t.x) * ECART_VOIES * (1.0 if c == 0 else -1.0)
				var h: float = float(_relief.call("hauteur_relief", q.x, q.z)) if _relief != null else p.y
				ecarts[c] += absf(h - p.y) if is_finite(h) else 0.0
		b[1] = 1.0 if float(ecarts[0]) <= float(ecarts[1]) else -1.0
		# (arrêt en caverne sur l'évitement : la seconde voie passe du côté opposé au quai demandé — ou à la paroi des baies)
		for st in l["stops"]:
			if st.has("caverne") and absf(float(st["s"]) - float(b[0])) < float(b[2]) + RACCORD:
				var voulu: float = float(st["caverne"]["cote"])
				if voulu == 0.0 and (st["caverne"] as Dictionary).has("baies"):
					voulu = Caverne.cote_paroi(self, l, float(st["s"]), _relief)
				if voulu != 0.0:
					b[1] = -voulu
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
						var proche: Array = [NAN, 0.0]
						for bo in l["boucles"]:
							if is_nan(float(proche[0])) or absf(float(bo[0]) - float(ea["s"])) < absf(float(proche[0]) - float(ea["s"])):
								proche = [float(bo[0]), float(bo[2])]
						conflit = "instant %.0f s, abscisses %.0f et %.0f (évitement %s / %s, le plus proche à %.0f ± %.0f m)" % [u,
							float(etats[a]["s"]), float(etats[b]["s"]), etats[a]["evite"], etats[b]["evite"], float(proche[0]), float(proche[1])]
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
		"toit_gare": F.matiere(Color(0.24, 0.24, 0.26), 0.8), "vitrage_gare": F.matiere(Color(0.10, 0.12, 0.15), 0.2, 0.3),
		# gares (15/12/2026)
		"jaune": F.matiere(Color(0.95, 0.78, 0.10), 0.7), "bois": F.matiere(Color(0.50, 0.32, 0.17), 0.85),
		"bois_sombre": F.matiere(Color(0.30, 0.19, 0.11), 0.85),
		"pavillon_bleu": F.matiere(Color(0.36, 0.40, 0.58), 0.8), "pavillon_clair": F.matiere(Color(0.52, 0.56, 0.74), 0.8),
		"menuiserie": F.matiere(Color(0.92, 0.92, 0.94), 0.6),
		"poteau_bois": F.matiere(Color(0.40, 0.33, 0.26), 0.95), "crepi": F.matiere(Color(0.86, 0.80, 0.66), 0.95),
		"pierre_claire": F.matiere(Color(0.72, 0.69, 0.62), 0.9), "granit": F.matiere(Color(0.55, 0.54, 0.52), 0.95),
		"ardoise": F.matiere(Color(0.22, 0.24, 0.28), 0.7), "lauze": F.matiere(Color(0.36, 0.35, 0.34), 0.95),
		"tuile": F.matiere(Color(0.45, 0.22, 0.14), 0.85), "toit_tole": F.matiere(Color(0.30, 0.33, 0.34), 0.5, 0.4),
		"sous_toit": F.matiere(Color(0.40, 0.30, 0.20), 0.9), "volet": F.matiere(Color(0.25, 0.36, 0.24), 0.8),
		"fonte": F.matiere(Color(0.17, 0.22, 0.20), 0.6, 0.5), "panneau": F.matiere(Color(0.95, 0.95, 0.93), 0.6),
		"panneau_cadre": F.matiere(Color(0.14, 0.18, 0.22), 0.6), "lampe": F.matiere(Color(1.0, 0.86, 0.62), 0.4, 0.0, 2.0),
		# passages à niveau
		"platelage": F.matiere(Color(0.18, 0.18, 0.19), 0.95), "rouge": F.matiere(Color(0.78, 0.08, 0.07), 0.6),
		"blanc": F.matiere(Color(0.93, 0.93, 0.92), 0.6), "feu_eteint": F.matiere(Color(0.22, 0.04, 0.04), 0.3),
		"feu_allume": F.matiere(Color(1.0, 0.12, 0.08), 0.3, 0.0, 6.0)}
	Caverne.matieres(_mats)
	# tunnel courant : voûte et radier sombres, sans éclairage ni brouillard — le Soleil, qui n'a pas d'ombre portée
	# sur la voie, éclairait l'intérieur du tube comme dehors (retour d'essai du 26/12/2026)
	for nom in ["tunnel", "radier"]:
		var mt: StandardMaterial3D = F.matiere(Color(0.11, 0.105, 0.10) if nom == "tunnel" else Color(0.07, 0.068, 0.065), 0.95, 0.0, 0.0, true)
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.disable_fog = true
		mt.resource_name = "voute_sombre"
		RemonteeKit.peinture(mt, RemonteeKit.PEINT_TEINTE)       # (la nuit, plus sombre encore que la roche du dehors)
		_mats[nom] = mt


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
		_a_cuire.append([l, maxf(float(b[0]) - float(b[2]) - RACCORD, 0.0), minf(float(b[0]) + float(b[2]) + RACCORD, longueur), true])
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
	var profil_sol: Array = [["neige", PackedVector2Array([Vector2(-hb - 5.5, -6.5), Vector2(-hb - 0.45, -0.22), Vector2(-hb, -0.17)])],
		["ballast", PackedVector2Array([Vector2(-hb, -0.17), Vector2(hb, -0.17)])],
		["neige", PackedVector2Array([Vector2(hb, -0.17), Vector2(hb + 0.45, -0.22), Vector2(hb + 5.5, -6.5)])]]
	var plat: PackedVector2Array = PackedVector2Array([Vector2(-hb - 0.5, -0.17), Vector2(hb + 0.5, -0.17)])
	var tablier: PackedVector2Array = PackedVector2Array([Vector2(hb + 0.9, -0.17), Vector2(hb + 0.9, -1.1), Vector2(-hb - 0.9, -1.1), Vector2(-hb - 0.9, -0.17)])
	var radier: PackedVector2Array = PackedVector2Array([Vector2(2.7, -0.19), Vector2(-2.7, -0.19)])
	var voute: PackedVector2Array = PackedVector2Array([Vector2(-2.7, -0.19)])
	for k in range(11):
		var ang: float = PI * k / 10.0
		voute.append(Vector2(-2.7 * cos(ang), 1.6 + 3.4 * sin(ang)))
	voute.append(Vector2(2.7, -0.19))
	# tube à découvert : galerie maçonnée autour de la voûte, dans le gabarit de la tête (±3,9 m, 6,0 m), toit enneigé (ESTIMÉ)
	var capot: PackedByteArray = l.get("capot", PackedByteArray())
	var mur_g: PackedVector2Array = PackedVector2Array([Vector2(-3.4, -6.5), Vector2(-3.4, H_CAPOT - 0.45)])
	var mur_d: PackedVector2Array = PackedVector2Array([Vector2(3.4, H_CAPOT - 0.45), Vector2(3.4, -6.5)])
	var toit: PackedVector2Array = PackedVector2Array([Vector2(-3.4, H_CAPOT - 0.45), Vector2(-3.0, H_CAPOT - 0.15), Vector2(0.0, H_CAPOT),
		Vector2(3.0, H_CAPOT - 0.15), Vector2(3.4, H_CAPOT - 0.45)])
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
				if not evite and not _en_caverne(l, (s + sb) * 0.5):
					F.extruder(F.surf(gros, "tunnel"), a, b, voute)
					# radier : le tube est fermé dessous, d'un piédroit à l'autre (le ballast seul laissait 1,1 m de
					# jour de chaque côté : on voyait le paysage sous la voûte, retour d'essai du 26/12/2026)
					F.extruder(F.surf(gros, "radier"), a, b, radier)
					if not capot.is_empty() and capot[clampi(int(round((s + sb) * 0.5 / PAS)), 0, capot.size() - 1)] == 1:
						F.extruder(F.surf(gros, "pierre"), a, b, mur_g)
						F.extruder(F.surf(gros, "neige"), a, b, toit)
						F.extruder(F.surf(gros, "pierre"), a, b, mur_d)
					# veilleuse tous les 24 m, sur un piédroit (ESTIMÉ)
					if int(round(s / PAS_MAILLAGE)) % 6 == 0:
						F.boite(F.surf(gros, "lampe"), Vector3(-2.5, 2.85, -0.35), Vector3(-2.32, 3.03, 0.35), a)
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
				_poteau(gros, l, vers_local * _repere(l, sp, false), _ecart(l, sp), cat, _poteau_hors_quai(l, sp))
			sp += portee
	return {"centre": centre, "gros": gros, "fin": fin}


## [côté, distance à l'axe] du fond du quai qui longe la voie en s (poteau de la ligne de contact à reculer), [] sinon.
func _poteau_hors_quai(l: Dictionary, s: float) -> Array:
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	for st in l["stops"]:
		if st.has("cote") and absf(s - float(st["s"])) < float(l["demi_rame"]) + 3.0 + L_RAMPE + 1.0:
			return [float(st["cote"]), demi_l + JEU_QUAI + float(st.get("largeur", LARGEUR_QUAI)) + 0.7]
	return []


## Tête de tunnel : deux piédroits et un bandeau de pierre autour de la voûte.
func _tete_de_tunnel(d: Dictionary, x: Transform3D) -> void:
	for cote in [-1.0, 1.0]:
		F.boite(F.surf(d, "pierre"), Vector3(minf(cote * 2.7, cote * 3.9), -1.5, -0.35), Vector3(maxf(cote * 2.7, cote * 3.9), 5.6, 0.35), x)
	F.boite(F.surf(d, "pierre"), Vector3(-3.9, 5.0, -0.35), Vector3(3.9, 6.0, 0.35), x)
	F.boite(F.surf(d, "pierre"), Vector3(-2.7, 4.3, -0.30), Vector3(-1.5, 5.0, 0.30), x)
	F.boite(F.surf(d, "pierre"), Vector3(1.5, 4.3, -0.30), Vector3(2.7, 5.0, 0.30), x)
	# tympans : entre l'arc de la voûte et les piédroits, on voyait la neige du dehors
	for cote in [-1.0, 1.0]:
		for k in range(5):
			var a0: float = PI * k / 10.0
			var a1: float = PI * (k + 1) / 10.0
			var p0: Vector3 = Vector3(cote * 2.7 * cos(a0), 1.6 + 3.4 * sin(a0), 0.0)
			var p1: Vector3 = Vector3(cote * 2.7 * cos(a1), 1.6 + 3.4 * sin(a1), 0.0)
			for zf in [-0.28, 0.28]:
				F.quad_vers(F.surf(d, "pierre"), x * Vector3(cote * 2.72, p0.y, zf), x * Vector3(cote * 2.72, p1.y, zf),
					x * Vector3(p1.x, p1.y, zf), x * Vector3(p0.x, p0.y, zf), x.basis.z * signf(zf))


## Poteau de la ligne de contact : fût, console tirée par un hauban, pendules et isolateurs au-dessus de chaque fil.
func _poteau(d: Dictionary, l: Dictionary, x: Transform3D, ecart_evitement: float, cat: Dictionary, hors_quai: Array = []) -> void:
	var e: float = float(l["ecartement"]) * 0.5
	var cote: float = -signf(ecart_evitement) if absf(ecart_evitement) > 0.5 else 1.0
	var xm: float = cote * (e + 2.25)
	# (le long d'un quai de ce côté : derrière lui, pas au milieu)
	if not hors_quai.is_empty() and float(hors_quai[0]) == cote:
		xm = cote * maxf(e + 2.25, float(hors_quai[1]))
	var yf: float = cat["hauteur"]
	var bout: float = -cote * (float(cat["ecart"]) * 0.5 + 0.35) + (ecart_evitement if absf(ecart_evitement) > 0.5 else 0.0)
	if bool(cat.get("poteaux_bois", false)):
		# poteau de bois (Tramway du Mont-Blanc, d'après photo : fût brut grisé, consoles d'acier), planté sans massif
		F.cylindre(F.surf(d, "poteau_bois"), x * Transform3D(Basis.IDENTITY, Vector3(xm, 0.0, 0.0)), 0.14, 0.11, -1.2, yf + 2.0, 8, 0)
	else:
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
			var h: float = float(_relief.call("hauteur_relief", p.x, p.z))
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
			var h: float = float(_relief.call("hauteur_relief", p.x, p.z)) if _relief != null else NAN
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
		FilPrincipal.attendre(_tache_voie)
		_tache_voie = -1
	if _tache_detail >= 0:
		FilPrincipal.attendre(_tache_detail)
		_tache_detail = -1
	if _tache_passages >= 0:
		FilPrincipal.attendre(_tache_passages)
		_tache_passages = -1


# --- quais et gares --------------------------------------------------------------------------------------------------

# Gares (essai à l'écran du 15/12/2026 : « améliore grandement le design de chaque gare, et évite que le quai se trouve
# sur la voie »). Chaque arrêt : un quai à bordure blanche et ligne jaune, rampes d'accès aux deux bouts ; aux grandes
# gares un bâtiment voyageurs et un auvent sur le quai, aux haltes un abri ; bancs, lampadaires, panneau au nom du
# lieu. Style selon la ligne : gare de vallée (pierre de taille, étage crépi, toit à quatre pans d'ardoise) pour le
# train de la vallée, granit et lauzes au Montenvers, chalet de bois à tuiles brunes au Tramway du Mont-Blanc. Toutes
# les cotes sont ESTIMÉES (la carte ne donne ni la place ni la forme des gares). Un maillage fusionné par arrêt.
const LARGEUR_GRANDE: float = 4.0          # m : quai d'une grande gare (ESTIMÉ ; 2,6 m aux haltes)
const GRANDES_GARES: Array = ["chamonix", "montenvers", "saint-gervais", "saint gervais", "fayet", "nid d", "vallorcine", "argenti"]
const DEGAGEMENT_MIN: float = 0.05         # m : entre le quai (ou le bâtiment) et le gabarit d'une rame d'une autre voie
const CASE_AXE: float = 8.0
var _axes: Dictionary = {}                 # Vector2i → [[a, b, demi-largeur de la rame], …] : axes de toutes les voies
var quais_corriges: Array = []             # (bancs, journal) arrêts dont le côté, la largeur ou le bâtiment a été changé
var _geo_quais: Array = []                 # (bancs) [nom, points du dessus du quai et de l'emprise des bâtiments, seuil]


## Axes de toutes les voies de la station (voies principales, voies d'évitement là où elles s'écartent), en
## segments de PAS m rangés par cases : le gabarit que ni un quai ni un bâtiment ne doivent toucher.
func _relever_axes() -> void:
	_axes.clear()
	for l in lignes:
		var dg: float = float(l["desc"]["largeur"]) * 0.5
		var pts: PackedVector3Array = l["P"]
		for i in range(pts.size() - 1):
			_ajouter_axe(pts[i], pts[i + 1], dg)
		for b in l["boucles"]:
			var s: float = maxf(float(b[0]) - float(b[2]) - RACCORD, 0.0)
			var fin: float = minf(float(b[0]) + float(b[2]) + RACCORD, float(l["L"]) - 1.0)
			while s < fin:
				if absf(_ecart(l, s)) > 0.4 or absf(_ecart(l, s + 1.0)) > 0.4:
					_ajouter_axe(point_voie(l, s, true), point_voie(l, s + 1.0, true), dg)
				s += 1.0


func _ajouter_axe(a: Vector3, b: Vector3, dg: float) -> void:
	var m: Vector3 = (a + b) * 0.5
	var k: Vector2i = Vector2i(floori(m.x / CASE_AXE), floori(m.z / CASE_AXE))
	if not _axes.has(k):
		_axes[k] = []
	(_axes[k] as Array).append([a, b, dg])


## Distance en plan du point p au gabarit de rame le plus proche (bord de caisse), parmi les voies à moins de 5 m de
## hauteur de lui ; INF s'il n'y en a pas à 8 m.
func degagement(p: Vector3) -> float:
	var k: Vector2i = Vector2i(floori(p.x / CASE_AXE), floori(p.z / CASE_AXE))
	var q: Vector2 = Vector2(p.x, p.z)
	var mieux: float = INF
	for di in range(-1, 2):
		for dj in range(-1, 2):
			for sg in _axes.get(k + Vector2i(di, dj), []):
				var a: Vector3 = sg[0]
				var b: Vector3 = sg[1]
				if absf(p.y - (a.y + b.y) * 0.5) > 5.0:
					continue
				var d: float = Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(q)
				mieux = minf(mieux, d - float(sg[2]))
	return mieux


## Bouts de ligne sans nom dans le relevé (la gare du bas du Montenvers, Le Fayet, le Nid d'Aigle) : le nom de l'arrêt
## nommé d'une autre ligne à moins de 300 m ; sinon celui que donne le nom de la ligne « A → B » (ou « A => B ») — le
## relevé la parcourt de B vers A (Mont-Blanc-Express, Tramway du Mont-Blanc) —, s'il n'est pas déjà un arrêt de la
## ligne. Nom DÉDUIT, pas relevé.
func _nommer_bouts() -> void:
	for l in lignes:
		var stops: Array = l["stops"]
		for k in [0, stops.size() - 1]:
			var st: Dictionary = stops[k]
			if String(st["nom"]) != "":
				continue
			var p: Vector3 = _pt(l, float(st["s"]))
			# une gare modélisée en édifice à moins de 300 m : son nom, pas de second bâtiment — d'abord celle dont le nom
			# reprend un mot du nom de la ligne (« Gare de Chamonix-Montenvers » pour le Montenvers, pas la gare voisine)
			var m_ed: float = 300.0
			var mots: PackedStringArray = PackedStringArray()
			for mot in String(l["nom"]).replace("-", " ").replace(":", " ").split(" ", false):
				if mot.length() > 4:
					mots.append(mot.to_lower())
			for ed in _edifices():
				var de: float = Vector2(p.x - float(ed[0].x), p.z - float(ed[0].y)).length()
				if de >= 300.0:
					continue
				for mot2 in mots:
					if String(ed[1]).to_lower().contains(mot2):
						de -= 1000.0
						break
				if String(ed[1]).begins_with("Gare d") and de < m_ed:
					m_ed = de
					st["nom"] = String(ed[1]).trim_prefix("Gare de ").trim_prefix("Gare du ").trim_prefix("Gare d'")
					st["batiment"] = false
			if String(st["nom"]) != "":
				continue
			var mieux: float = 300.0
			for l2 in lignes:
				if l2 == l:
					continue
				for st2 in l2["stops"]:
					var dd: float = _pt(l2, float(st2["s"])).distance_to(p)
					if String(st2["nom"]) != "" and dd < mieux:
						mieux = dd
						st["nom"] = st2["nom"]
						st["batiment"] = st2.get("batiment", true)     # (gare modélisée en édifice : pas de second bâtiment)
			if String(st["nom"]) != "":
				continue
			var nom_l: String = String(l["nom"])
			var parts: PackedStringArray = PackedStringArray()
			for fl in ["=>", "→"]:
				if nom_l.contains(fl):
					parts = nom_l.substr(nom_l.find(":") + 1).split(fl)
			if parts.size() != 2:
				continue
			var cand: String = parts[1 if k == 0 else 0].strip_edges()
			for st3 in stops:
				if String(st3["nom"]) == cand:
					cand = ""
			st["nom"] = cand
		# bout de ligne nommé comme un arrêt de la même ligne (Montenvers : voie de garage 220 m au-delà de la gare de
		# Chamonix-Montenvers, relevé du 15/12/2026) : le train y retourne, mais pas de second point de départ homonyme
		for k in [0, stops.size() - 1]:
			for k2 in range(stops.size()):
				if k2 != k and String(stops[k2]["nom"]) != "" and stops[k2]["nom"] == stops[k]["nom"]:
					stops[k]["garage"] = true


var _edifices_lus: Array = []
var _edifices_cherches: bool = false


## Édifices modélisés de la station (annexe edifices.json) : [[Vector2 (x, z), nom], …].
func _edifices() -> Array:
	if _edifices_cherches:
		return _edifices_lus
	_edifices_cherches = true
	if DonneesStation.fichiers == null:
		return _edifices_lus
	var brut: PackedByteArray = DonneesStation.octets("edifices.json", "")
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8()) if not brut.is_empty() else null
	if lu is Dictionary and (lu as Dictionary).get("edifices") is Array:
		for e in lu["edifices"]:
			if e is Dictionary and (e as Dictionary).has("x") and (e as Dictionary).has("z"):
				_edifices_lus.append([Vector2(float(e["x"]), float(e["z"])), String(e.get("nom", ""))])
	return _edifices_lus


## Rang d'un arrêt : 2 grande gare (liste, ou bout de ligne nommé), 1 halte nommée, 0 arrêt sans nom.
func _rang(l: Dictionary, k: int) -> int:
	var stops: Array = l["stops"]
	var nom: String = String(stops[k]["nom"]).to_lower()
	if nom == "":
		return 0
	for g in GRANDES_GARES:
		if nom.contains(g):
			return 2
	return 2 if k == 0 or k == stops.size() - 1 else 1


## Style des gares de la ligne : "granit" (Montenvers), "chalet" (Tramway du Mont-Blanc), "vallee" (les autres).
static func _style(l: Dictionary) -> String:
	var c: String = String(l["cle"])
	if c.contains("montenvers"):
		return "granit"
	if c.contains("tramway"):
		return "chalet"
	return "vallee"


## Demi-longueur de la salle d'un arrêt en caverne : le quai, ses rampes, 2 m de plus — et, si les rames s'y croisent,
## toute la voie d'évitement avec ses raccords.
func _demi_caverne(l: Dictionary, s: float) -> float:
	var demi: float = float(l["demi_rame"]) + 3.0 + L_RAMPE + 2.0
	for b in l["boucles"]:
		if absf(s - float(b[0])) < float(b[2]) + RACCORD:
			demi = maxf(demi, absf(s - float(b[0])) + float(b[2]) + RACCORD + 2.0)
	return minf(demi, minf(s, float(l["L"]) - s) - 1.0)


## Vrai si l'abscisse s est dans la salle d'un arrêt en caverne (la voûte courante du tunnel n'y est pas dessinée ;
## elle mord de 2 m dans la salle, pour qu'aucun jour ne reste à la jonction).
func _en_caverne(l: Dictionary, s: float) -> bool:
	for st in l["stops"]:
		if st.has("caverne") and absf(s - float(st["s"])) < _demi_caverne(l, float(st["s"])) - 2.0:
			return true
	return false


## Abscisses du corps du quai (sans les rampes d'accès) et ses bords en travers (inner, outer), pour les contrôles.
func _points_quai(l: Dictionary, s: float, evite: bool, cote: float, larg: float, avec_acces: bool) -> PackedVector3Array:
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var demi: float = float(l["demi_rame"]) + 3.0 + (L_RAMPE if avec_acces else 0.0)
	var h_q: float = float(l["plancher"]) - 0.03
	var out: PackedVector3Array = PackedVector3Array()
	var z: float = -demi
	while z <= demi + 0.01:
		var sz: float = clampf(s + z, 1.0, float(l["L"]) - 1.0)
		var x: Transform3D = _repere(l, sz, evite)
		var h: float = _h_quai(z, float(l["demi_rame"]) + 3.0, h_q)
		for u in [demi_l + JEU_QUAI + 0.02, demi_l + JEU_QUAI + larg * 0.5, demi_l + JEU_QUAI + larg]:
			out.append(x * Vector3(cote * float(u), h, 0.0))
		z += 1.0
	return out


func _degagement_min(pts: PackedVector3Array) -> float:
	var m: float = INF
	for p in pts:
		m = minf(m, degagement(p))
	return m


## Un quai par arrêt (un second de l'autre côté de la voie d'évitement s'il y en a une), son équipement et, aux
## grandes gares, le bâtiment voyageurs : un maillage et un corps de collision par arrêt. Côté du quai : celui où le
## relief est le plus près de la plateforme, sauf s'il touche le gabarit d'une autre voie (autre ligne, évitement) —
## alors l'autre côté, puis un quai plus étroit (contrôle : controler_quais).
func _poser_quais(l: Dictionary) -> void:
	var stops: Array = l["stops"]
	for k in range(stops.size()):
		var st: Dictionary = stops[k]
		var s: float = st["s"]
		var e: float = _ecart(l, s)
		var rang: int = _rang(l, k)
		var force: bool = absf(e) > 0.5
		var libre: float = _cote_libre(l, s)
		var essais: Array = []
		for larg in ([LARGEUR_GRANDE, LARGEUR_QUAI] if rang == 2 else [LARGEUR_QUAI]):
			for c in ([-signf(e)] if force else [libre, -libre]):
				essais.append([c, larg])
		var choix: Array = essais[0]
		var mieux: float = -INF
		for es in essais:
			var dg: float = _degagement_min(_points_quai(l, s, false, float(es[0]), float(es[1]), true))
			if dg >= DEGAGEMENT_MIN:
				choix = es
				mieux = dg
				break
			if dg > mieux:
				mieux = dg
				choix = es
		if choix != essais[0]:
			quais_corriges.append("%s %s : quai %s, %.1f m (gabarit d'une autre voie à %.2f m du côté %s)" % [l["cle"], st["nom"],
				"à droite" if float(choix[0]) > 0.0 else "à gauche", float(choix[1]),
				_degagement_min(_points_quai(l, s, false, float(essais[0][0]), float(essais[0][1]), true)),
				"droit" if float(essais[0][0]) > 0.0 else "gauche"])
		var cote: float = choix[0]
		var larg: float = choix[1]
		# arrêt en caverne : côté et largeur du quai donnés par la salle (côté libre : celui de la paroi s'il y a des baies)
		var ouvr_q: PackedByteArray = l["ouvr"]
		var en_caverne: bool = st.has("caverne") and ouvr_q[clampi(int(round(s / PAS)), 0, ouvr_q.size() - 1)] == 1
		if en_caverne:
			larg = float(st["caverne"]["largeur_quai"])
		if en_caverne and not force:
			if float(st["caverne"]["cote"]) != 0.0:
				cote = float(st["caverne"]["cote"])
			elif (st["caverne"] as Dictionary).has("baies"):
				var vers_paroi: float = Caverne.cote_paroi(self, l, s, _relief)
				cote = vers_paroi if vers_paroi != 0.0 else cote
		st["cote"] = cote
		st["largeur"] = larg
		var d: Dictionary = {}
		var corps: StaticBody3D = StaticBody3D.new()
		corps.collision_layer = CollisionsJeu.COUCHE_DECOR
		corps.collision_mask = 0
		var origine: Vector3 = point_voie(l, s, false)
		corps.position = origine
		_quai(l, s, false, cote, larg, d, corps, origine, String(st["nom"]))
		if force:
			_quai(l, s, true, signf(e), LARGEUR_QUAI, d, corps, origine, String(st["nom"]) + " (évitement)")
		_equiper(l, k, rang, cote, larg, d, corps, origine)
		if en_caverne:
			quais_corriges.append(Caverne.construire(self, l, st, cote, larg, float(l["desc"]["largeur"]) * 0.5 + JEU_QUAI,
				float(l["plancher"]) - 0.03, _demi_caverne(l, s), ECART_VOIES, float(l["ecartement"]) * 0.5, force, LARGEUR_QUAI, d, corps, origine, _relief))
		if st.has("tranchee"):
			_tranchee(l, st, cote, larg, d, corps, origine)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mi.mesh = F.maillage(d, _mats)
		mi.visibility_range_end = PORTEE_VOIE
		corps.add_child(mi)
		add_child(corps)


## Tranchée d'un quai de bout de ligne sorti du tunnel (_tracer : « tranchee », côté du tunnel −1 / +1 en abscisse) :
## une boîte inclinée comme la voie, du pied de la tête du tunnel au bout du quai, où le relief n'est ni dessiné ni
## porteur (relief.percer_volume) ; dedans, un fond de neige 0,4 m sous le rail, des murs de soutènement de pierre le long
## des deux bords jusqu'au sol affiché, et un mur de front autour de la tête du tunnel. Cotes ESTIMÉES.
func _tranchee(l: Dictionary, st: Dictionary, cote: float, larg: float, d: Dictionary, corps: StaticBody3D, origine: Vector3) -> void:
	if _relief == null or not _relief.has_method("percer_volume"):
		return
	var demi_q: float = float(l["demi_rame"]) + 3.0 + L_RAMPE
	var s0: float = st["s"]
	var sa: float = maxf(s0 - demi_q, 1.0)
	var sb: float = minf(s0 + demi_q, float(l["L"]) - 1.0)
	var pa: Vector3 = point_voie(l, sa, false)
	var pb: Vector3 = point_voie(l, sb, false)
	var zv: Vector3 = (pb - pa).normalized()
	var longueur: float = pa.distance_to(pb)
	var yv: Vector3 = (Vector3.UP - zv * Vector3.UP.dot(zv)).normalized()
	var xv: Vector3 = yv.cross(zv).normalized()
	if xv.dot(_repere(l, s0, false).basis.x) < 0.0:
		xv = -xv
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var u_q: float = cote * maxf(4.2, demi_l + JEU_QUAI + larg + 1.5)
	var u_min: float = minf(-cote * 4.2, u_q)
	var u_max: float = maxf(-cote * 4.2, u_q)
	var y_fond: float = -0.40
	# sol affiché au-dessus du plan de la voie, par tranche de 2 m, sur les deux bords et au milieu
	var n: int = maxi(int(ceil(longueur / 2.0)), 1)
	var hauts: Array = []                   # [bord u_min, milieu, bord u_max] pour z = longueur * i / n
	var h_max: float = 0.0
	for i in range(n + 1):
		var z: float = longueur * i / n
		var rang_h: Array = []
		for u in [u_min, 0.0, u_max]:
			var p: Vector3 = pa + zv * z + xv * float(u)
			var hs: float = float(_relief.call("hauteur_relief", p.x, p.z))
			var hy: float = (hs - p.y) * yv.y if is_finite(hs) else -10.0
			rang_h.append(hy)
			h_max = maxf(h_max, hy)
		hauts.append(rang_h)
	var y_haut: float = h_max + 3.0
	var y_bas: float = y_fond - 0.25
	var centre: Vector3 = pa + zv * (longueur * 0.5) + xv * ((u_min + u_max) * 0.5) + yv * ((y_bas + y_haut) * 0.5)
	var boite: Transform3D = Transform3D(Basis(xv * ((u_max - u_min) * 0.5), yv * ((y_haut - y_bas) * 0.5), zv * (longueur * 0.5 + 0.5)), centre)
	_relief.call("percer_volume", "tranchee_" + String(l["cle"]) + "_" + str(int(s0)), [boite], true)
	var q: Callable = func(u: float, y: float, z: float) -> Vector3: return pa + xv * u + yv * y + zv * z - origine
	var sf_mur: F.Surf = F.surf(d, "pierre")
	var sf_fond: F.Surf = F.surf(d, "neige")
	for i in range(n):
		var za: float = longueur * i / n
		var zb: float = longueur * (i + 1) / n
		var ha: Array = hauts[i]
		var hb: Array = hauts[i + 1]
		if maxf(maxf(float(ha[0]), float(ha[2])), maxf(float(hb[0]), float(hb[2]))) > y_fond - 0.2 or maxf(float(ha[1]), float(hb[1])) > y_fond - 0.2:
			F.quad_vers(sf_fond, q.call(u_min, y_fond, za), q.call(u_min, y_fond, zb), q.call(u_max, y_fond, zb), q.call(u_max, y_fond, za), yv)
		for jb in [0, 2]:
			var top: float = maxf(float(ha[jb]), float(hb[jb])) + 0.4
			if top <= y_fond + 0.1:
				continue
			var u: float = u_min if jb == 0 else u_max
			var dedans: Vector3 = xv * (1.0 if jb == 0 else -1.0)
			F.quad_vers(sf_mur, q.call(u, y_fond, za), q.call(u, y_fond, zb), q.call(u, top, zb), q.call(u, top, za), dedans)
			# couronnement (dessus du mur, 0,4 m d'épaisseur, côté terre)
			F.quad_vers(sf_mur, q.call(u, top, za), q.call(u, top, zb), q.call(u - dedans.dot(xv) * 0.4, top, zb), q.call(u - dedans.dot(xv) * 0.4, top, za), yv)
	# mur de front, au bout où la voie entre sous terre : de part et d'autre de la tête du tunnel, et au-dessus
	var z_f: float = 0.0 if float(st["tranchee"]) < 0.0 else longueur
	var hf: Array = hauts[0 if z_f == 0.0 else n]
	var top_f: float = maxf(float(hf[0]), maxf(float(hf[1]), float(hf[2]))) + 0.5
	var vers_quai: Vector3 = zv * (1.0 if z_f == 0.0 else -1.0)
	for piece in [[u_min, -3.9, y_fond], [3.9, u_max, y_fond], [-3.9, 3.9, 6.0]]:
		if float(piece[1]) - float(piece[0]) < 0.05 or top_f <= float(piece[2]):
			continue
		F.quad_vers(sf_mur, q.call(piece[0], piece[2], z_f), q.call(piece[1], piece[2], z_f), q.call(piece[1], top_f, z_f), q.call(piece[0], top_f, z_f), vers_quai)
	# corps : fond, murs des bords, mur de front (le relief n'y porte plus)
	var bt: Basis = Basis(xv, yv, zv)
	var boites: Array = [[Vector3(u_max - u_min, 0.3, longueur), Vector3((u_min + u_max) * 0.5, y_fond - 0.15, longueur * 0.5)]]
	for u2 in [u_min - 0.2, u_max + 0.2]:
		boites.append([Vector3(0.4, y_haut - y_fond, longueur), Vector3(u2, (y_haut + y_fond) * 0.5, longueur * 0.5)])
	for piece2 in [[u_min, -3.9], [3.9, u_max]]:
		if float(piece2[1]) - float(piece2[0]) > 0.05:
			boites.append([Vector3(float(piece2[1]) - float(piece2[0]), y_haut - y_fond, 0.4),
				Vector3((float(piece2[0]) + float(piece2[1])) * 0.5, (y_haut + y_fond) * 0.5, z_f - vers_quai.dot(zv) * 0.2)])
	for b in boites:
		var forme: BoxShape3D = BoxShape3D.new()
		forme.size = b[0]
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = forme
		var c: Vector3 = b[1]
		cs.transform = Transform3D(bt, pa + xv * c.x + yv * c.y + zv * c.z - corps.position)
		corps.add_child(cs)
	quais_corriges.append("%s %s : quai en tranchée, %.0f m, murs jusqu'à %.1f m au-dessus du rail (milieu x %.0f z %.0f, cap %.0f°)" % [l["cle"], st["nom"],
		longueur, h_max, centre.x, centre.z, rad_to_deg(atan2(zv.x, zv.z))])


## Côté de la voie où le relief affiché est le plus près de la plateforme (+1 droite, −1 gauche).
func _cote_libre(l: Dictionary, s: float) -> float:
	if _relief == null:
		return 1.0
	var p: Vector3 = _pt(l, s)
	var t: Vector3 = _cap(l, s)
	var d: Vector3 = Vector3(-t.z, 0.0, t.x) * 3.0
	var hd: float = float(_relief.call("hauteur_relief", p.x + d.x, p.z + d.z))
	var hg: float = float(_relief.call("hauteur_relief", p.x - d.x, p.z - d.z))
	return 1.0 if absf(hd - p.y) <= absf(hg - p.y) else -1.0


const PENTE_ACCES: float = 0.20            # rampe d'accès au quai depuis le sol (ESTIMÉ)
const ACCES_MAX: float = 40.0              # m : au plus (8 m de dénivelé)


## Longueur de la rampe d'accès à ajouter au bout d'un quai (abscisse s_bout, vers `sens`) pour qu'elle touche le sol
## affiché, à x_mi de l'axe de la voie ; 0 si le sol est déjà au niveau du rail (à 0,25 m près) ou sans relief. Elle
## s'arrête avant le gabarit d'une autre voie (évitement qui se rapproche, autre ligne).
func _acces_quai(l: Dictionary, s_bout: float, sens: float, evite: bool, x_mi: float, demi_larg: float = LARGEUR_QUAI * 0.5) -> float:
	if _relief == null:
		return 0.0
	var d: float = 0.0
	while d <= ACCES_MAX:
		var s2: float = s_bout + sens * d
		if s2 < 1.0 or s2 > float(l["L"]) - 1.0:
			return maxf(d - 2.0, 0.0)
		var x: Transform3D = _repere(l, s2, evite)
		var p: Vector3 = x * Vector3(x_mi, -0.17 - PENTE_ACCES * d, 0.0)
		if d > 0.0 and not _axes.is_empty():
			for u in [-demi_larg + 0.02, demi_larg]:
				if degagement(x * Vector3(x_mi + signf(x_mi) * float(u), p.y - x.origin.y, 0.0)) < DEGAGEMENT_MIN:
					return maxf(d - 2.0, 0.0)
		var sol: float = float(_relief.call("hauteur_relief", p.x, p.z))
		if not is_finite(sol) or p.y <= sol + (0.25 if d == 0.0 else 0.05):
			return d
		d += 2.0
	return ACCES_MAX


## Le quai (dessus, bordure blanche, ligne jaune d'éveil, faces), ses rampes d'accès, sa dalle de collision ; dans d
## (coordonnées comptées depuis `origine`).
func _quai(l: Dictionary, s: float, evite: bool, cote: float, larg: float, d: Dictionary, corps: StaticBody3D, origine: Vector3, nom: String) -> void:
	var vers_local: Transform3D = Transform3D(Basis.IDENTITY, -origine)
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var h_quai: float = float(l["plancher"]) - 0.03
	var x0: float = cote * (demi_l + JEU_QUAI)
	var xb: float = cote * (demi_l + JEU_QUAI + 0.30)
	var xj0: float = cote * (demi_l + JEU_QUAI + 0.50)
	var xj1: float = cote * (demi_l + JEU_QUAI + 0.58)
	var x1: float = cote * (demi_l + JEU_QUAI + larg)
	var demi: float = float(l["demi_rame"]) + 3.0
	# au pied de ses rampes, le quai est au niveau du rail — souvent 1 à 3 m au-dessus du sol affiché (voie en remblai) :
	# on ne pouvait pas y monter à pied (banc_depart --trains --gagner du 13/12/2026, Riffelberg : revenu de la gare
	# voisine, le piéton restait 1,5 m sous le quai). Chaque rampe est prolongée en pente jusqu'au sol.
	var x_mi: float = cote * (demi_l + JEU_QUAI + larg * 0.5)
	var acces_a: float = _acces_quai(l, s - demi - L_RAMPE, -1.0, evite, x_mi, larg * 0.5)
	var acces_b: float = _acces_quai(l, s + demi + L_RAMPE, 1.0, evite, x_mi, larg * 0.5)
	var sa: float = clampf(s - demi - L_RAMPE - acces_a, 1.0, float(l["L"]) - 1.0)
	var fin: float = clampf(s + demi + L_RAMPE + acces_b, 1.0, float(l["L"]) - 1.0)
	var controle: PackedVector3Array = PackedVector3Array()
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
		if absf(sa - s) < demi and absf(sb - s) < demi + 0.01:
			var lift: Vector3 = Vector3(0.0, 0.004, 0.0)
			F.quad_vers(F.surf(d, "jaune"), a * Vector3(xj0, ha, 0.0) + lift, b * Vector3(xj0, hb, 0.0) + lift,
				b * Vector3(xj1, hb, 0.0) + lift, a * Vector3(xj1, ha, 0.0) + lift, Vector3.UP)
		F.quad_vers(F.surf(d, "quai"), a0 + bas, b0 + bas, b0, a0, -dehors)
		F.quad_vers(F.surf(d, "quai"), a1, b1, b1 + bas, a1 + bas, dehors)
		for p in [a0 + dehors * 0.02, a1, b0 + dehors * 0.02, b1]:
			controle.append((p as Vector3) + origine)
		# corps : une dalle de 30 cm sous le dessus du quai, orientée comme lui
		var milieu: Vector3 = (a0 + a1 + b0 + b1) * 0.25 - (corps.position - origine)
		var avant: Vector3 = ((b0 + b1) - (a0 + a1)) * 0.5
		var haut: Vector3 = (a1 - a0).cross(avant).normalized()
		if haut.y < 0.0:
			haut = -haut
		var forme: BoxShape3D = BoxShape3D.new()
		forme.size = Vector3(larg, 0.30, avant.length() + 0.05)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = forme
		cs.transform = Transform3D(Basis(haut.cross(avant.normalized()).normalized(), haut, avant.normalized()), milieu - haut * 0.15)
		corps.add_child(cs)
		sa = sb
	_geo_quais.append([String(l["cle"]) + " " + nom, controle, DEGAGEMENT_MIN])


# --- équipement et bâtiments des gares ---------------------------------------------------------------------------------

## Repère à plat d'un arrêt, compté depuis `origine` : x en travers vers le quai (cote), y vertical, z le long de la
## voie (+z : abscisses décroissantes), à l'abscisse s + dz, hauteur du rail en ce point.
func _repere_gare(l: Dictionary, s: float, dz: float, cote: float, origine: Vector3) -> Transform3D:
	var x: Transform3D = _repere(l, clampf(s + dz, 1.0, float(l["L"]) - 1.0), false)
	x.origin -= origine
	if cote < 0.0:
		x.basis = Basis(-x.basis.x, x.basis.y, -x.basis.z)
	return x


## Boîte en coordonnées de gare (u en travers vers le quai, y, z le long de la voie) dans le repère x.
static func _bg(sf: F.Surf, x: Transform3D, u0: float, u1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	F.boite(sf, Vector3(minf(u0, u1), minf(y0, y1), minf(z0, z1)), Vector3(maxf(u0, u1), maxf(y0, y1), maxf(z0, z1)), x)


## Bancs, lampadaires, panneaux au nom du lieu, auvent ou abri, bâtiment voyageurs.
func _equiper(l: Dictionary, k: int, rang: int, cote: float, larg: float, d: Dictionary, corps: StaticBody3D, origine: Vector3) -> void:
	var st: Dictionary = (l["stops"] as Array)[k]
	var s: float = st["s"]
	var nom: String = st["nom"]
	var style: String = _style(l)
	var demi_l: float = float(l["desc"]["largeur"]) * 0.5
	var h: float = float(l["plancher"]) - 0.03
	var u0: float = demi_l + JEU_QUAI
	var u1: float = u0 + larg
	var demi: float = float(l["demi_rame"]) + 3.0
	var bois: String = "bois_sombre" if style == "vallee" else "bois"
	# arrêt sous la voûte d'un tunnel (relevé : le Nid d'Aigle) : ni bâtiment, ni auvent, ni abri contre la roche
	var ouvr: PackedByteArray = l["ouvr"]
	var sous_voute: bool = ouvr[clampi(int(round(s / PAS)), 0, ouvr.size() - 1)] == 1
	# lampadaires : tous les 12 m au fond du quai (sous l'auvent, des lampes pendues à sa charpente)
	# (panneau à la longueur du nom : 0,2 m par lettre, de 2,9 à 5,2 m ; aux grandes gares, un à chaque bout de l'auvent)
	var dp: float = clampf(nom.length() * 0.1 + 0.3, 1.45, 2.6)
	var l_auvent: float = clampf(demi - 1.5 - 2.0 * dp, 4.0, 15.0) if rang == 2 and not sous_voute and not st.has("tranchee") else 0.0
	var z_panneaux: Array = [-(l_auvent + 0.8 + dp), l_auvent + 0.8 + dp] if rang == 2 else ([-6.5] if rang == 1 else [])
	var z: float = -demi + 1.0
	while z <= demi - 0.9:
		var libre: bool = absf(z) > l_auvent + 0.5 and (rang != 1 or absf(z - 6.0) > 3.0)
		for zp0 in z_panneaux:
			libre = libre and absf(z - float(zp0)) > 2.9
		if libre:
			var x: Transform3D = _repere_gare(l, s, z, cote, origine)
			_bg(F.surf(d, "fonte"), x, u1 - 0.33, u1 - 0.21, h, h + 4.2, -0.06, 0.06)
			_bg(F.surf(d, "fonte"), x, u1 - 0.95, u1 - 0.21, h + 4.1, h + 4.2, -0.04, 0.04)
			_bg(F.surf(d, "fonte"), x, u1 - 1.25, u1 - 0.85, h + 3.98, h + 4.12, -0.14, 0.14)
			_bg(F.surf(d, "lampe"), x, u1 - 1.21, u1 - 0.89, h + 3.95, h + 3.98, -0.11, 0.11)
		z += 12.0
	if rang == 0:
		_banc(d, _repere_gare(l, s, 4.0, cote, origine), u1 - 0.55, h, bois)
		return
	# (panneaux au nom du lieu : plaques bleues d'affichage_gares.gd, posées d'abord aux places z_panneaux)
	if st.has("tranchee"):
		# quai de gravier au pied du tunnel (Nid d'Aigle, d'après photo) : ni auvent ni bâtiment, une barrière de bois
		# au fond du quai — poteaux ronds tous les 2 m, deux lisses (cotes ESTIMÉES)
		var zb: float = -demi
		while zb <= demi + 0.01:
			var xb: Transform3D = _repere_gare(l, s, zb, cote, origine)
			F.cylindre(F.surf(d, "bois"), xb * Transform3D(Basis.IDENTITY, Vector3(u1 - 0.12, 0.0, 0.0)), 0.06, 0.06, h - 0.3, h + 1.15, 6, 1)
			if zb + 2.0 <= demi + 0.01:
				var xb2: Transform3D = _repere_gare(l, s, zb + 2.0, cote, origine)
				for yl in [h + 0.55, h + 1.05]:
					Rame._poutre(F.surf(d, "bois"), xb * Vector3(u1 - 0.12, yl, 0.0), xb2 * Vector3(u1 - 0.12, yl, 0.0), 0.05, 0.08)
			zb += 2.0
		_banc(d, _repere_gare(l, s, 4.0, cote, origine), u1 - 0.75, h, bois)
		return
	if sous_voute:
		_banc(d, _repere_gare(l, s, 4.0, cote, origine), u1 - 0.55, h, bois)
		quais_corriges.append("%s %s : arrêt sous la voûte, ni bâtiment ni auvent" % [l["cle"], nom])
		return
	if rang == 2:
		var n_int: int = _auvent(d, l, s, cote, origine, u0, u1, h, l_auvent, style)
		var pas_p: float = 2.0 * l_auvent / n_int
		for kb in {0: true, n_int / 2: true, n_int - 1: true}:
			_banc(d, _repere_gare(l, s, -l_auvent + pas_p * (int(kb) + 0.5), cote, origine), u1 - 0.75, h, bois)
	else:
		if str(st.get("batiment", "")) != "pavillon":
			_abri(d, _repere_gare(l, s, 6.0, cote, origine), u1, h, style)
		_banc(d, _repere_gare(l, s, -2.5, cote, origine), u1 - 0.55, h, bois)
	if str(st.get("batiment", "")) == "pavillon":
		_pavillon(l, st, cote, u1, h, d, origine)
	elif rang == 2 and str(st.get("batiment", true)) == "true" and not st.has("tranchee"):
		_batiment(l, st, cote, u1, h, d, corps, origine, style)


## Texte du lieu (Label3D, pas de logo), posé en p (coordonnées de l'arrêt), lisible depuis `vers`.
func _etiquette(corps: StaticBody3D, origine: Vector3, p: Vector3, vers: Vector3, texte: String, hauteur: float, largeur: float) -> void:
	var lb: Label3D = Label3D.new()
	lb.text = texte
	lb.font_size = 64
	lb.outline_size = 0
	lb.modulate = Color(0.08, 0.10, 0.14)
	RemonteeKit.etiquette_peinte(lb)
	lb.double_sided = false
	lb.pixel_size = hauteur / 64.0
	lb.width = largeur / lb.pixel_size
	lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	var zf: Vector3 = Vector3(vers.x, 0.0, vers.z).normalized()
	lb.transform = Transform3D(Basis(Vector3.UP.cross(zf), Vector3.UP, zf), p - (corps.position - origine) + zf * 0.01)
	# (un nom long : réduit pour tenir dans le panneau — 0,55 × hauteur par caractère, à peu près)
	var n: int = maxi(texte.length(), 1)
	if n * hauteur * 0.55 > largeur:
		lb.pixel_size *= largeur / (n * hauteur * 0.55)
	lb.visibility_range_end = 160.0
	corps.add_child(lb)


## Banc de bois sur deux piètements de fonte, dossier côté fond du quai (x : repère de gare, u : son milieu).
static func _banc(d: Dictionary, x: Transform3D, u: float, h: float, bois: String) -> void:
	for zz in [-0.75, 0.75]:
		_bg(F.surf(d, "fonte"), x, u - 0.22, u + 0.22, h, h + 0.45, zz - 0.03, zz + 0.03)
		_bg(F.surf(d, "fonte"), x, u + 0.16, u + 0.22, h + 0.45, h + 0.9, zz - 0.03, zz + 0.03)
	_bg(F.surf(d, bois), x, u - 0.24, u + 0.20, h + 0.43, h + 0.48, -0.95, 0.95)
	_bg(F.surf(d, bois), x, u + 0.20, u + 0.24, h + 0.55, h + 0.88, -0.95, 0.95)


## Auvent du quai d'une grande gare : poteaux au fond du quai tous les 6 m, consoles, toiture à un pan qui avance
## jusqu'à 0,7 m du bord (hors gabarit de la rame), lampes pendues. Fonte et tôle en vallée, bois ailleurs.
func _auvent(d: Dictionary, l: Dictionary, s: float, cote: float, origine: Vector3, u0: float, u1: float, h: float, demi_a: float, style: String) -> int:
	var poteau: String = "fonte" if style == "vallee" else "bois"
	var couv: String = {"vallee": "toit_tole", "granit": "lauze", "chalet": "tuile"}[style]
	var up: float = u1 - 0.45
	var n_int: int = maxi(1, int(round(2.0 * demi_a / 6.0)))
	var pas_p: float = 2.0 * demi_a / n_int
	for kp in range(n_int + 1):
		var z: float = -demi_a + kp * pas_p
		var x: Transform3D = _repere_gare(l, s, z, cote, origine)
		var r: float = 0.08 if style == "vallee" else 0.10
		_bg(F.surf(d, poteau), x, up - r, up + r, h, h + 3.35, -r, r)
		_bg(F.surf(d, "pierre"), x, up - 0.18, up + 0.18, h, h + 0.25, -0.18, 0.18)
		# console : de la tête du poteau vers l'avant, contre-fiche dessous
		Rame._poutre(F.surf(d, poteau), x * Vector3(up, h + 3.35, 0.0), x * Vector3(u0 + 0.75, h + 3.55, 0.0), 0.07, 0.10)
		Rame._poutre(F.surf(d, poteau), x * Vector3(up, h + 2.55, 0.0), x * Vector3(lerpf(up, u0 + 0.75, 0.55), h + 3.43, 0.0), 0.05, 0.05)
		if kp < n_int:
			var xm: Transform3D = _repere_gare(l, s, z + pas_p * 0.5, cote, origine)
			_bg(F.surf(d, "fonte"), xm, (u0 + up) * 0.5 - 0.15, (u0 + up) * 0.5 + 0.15, h + 3.05, h + 3.25, -0.15, 0.15)
			_bg(F.surf(d, "lampe"), xm, (u0 + up) * 0.5 - 0.12, (u0 + up) * 0.5 + 0.12, h + 3.02, h + 3.05, -0.12, 0.12)
	# toiture : un pan, de 3,55 m à l'avant à 3,30 m au fond, débord de 0,4 m au fond et aux bouts
	var za: float = -demi_a - 0.8
	while za < demi_a + 0.8 - 0.01:
		var zb: float = minf(za + 2.0, demi_a + 0.8)
		var a: Transform3D = _repere_gare(l, s, za, cote, origine)
		var b: Transform3D = _repere_gare(l, s, zb, cote, origine)
		var pa0: Vector3 = a * Vector3(u0 + 0.7, h + 3.60, 0.0)
		var pa1: Vector3 = a * Vector3(u1 + 0.4, h + 3.30, 0.0)
		var pb0: Vector3 = b * Vector3(u0 + 0.7, h + 3.60, 0.0)
		var pb1: Vector3 = b * Vector3(u1 + 0.4, h + 3.30, 0.0)
		var ep: Vector3 = Vector3(0.0, 0.12, 0.0)
		F.quad_vers(F.surf(d, couv), pa0 + ep, pb0 + ep, pb1 + ep, pa1 + ep, Vector3.UP)
		F.quad_vers(F.surf(d, "sous_toit"), pa0, pb0, pb1, pa1, Vector3.DOWN)
		F.quad_vers(F.surf(d, "sous_toit"), pa0, pb0, pb0 + ep, pa0 + ep, (pa0 - pa1).normalized())
		za = zb
	return n_int


## Abri d'une halte : fond et joues de bois (ou de pierre au Montenvers), toit à un pan, banc dedans.
static func _abri(d: Dictionary, x: Transform3D, u1: float, h: float, style: String) -> void:
	var mur: String = "pierre" if style == "granit" else ("bois" if style == "chalet" else "bois_sombre")
	var couv: String = {"vallee": "toit_tole", "granit": "lauze", "chalet": "tuile"}[style]
	var uf: float = u1 - 0.15
	var ua: float = u1 - 1.75
	_bg(F.surf(d, mur), x, uf - 0.12, uf, h, h + 2.55, -2.0, 2.0)
	for zz in [-2.0, 2.0]:
		_bg(F.surf(d, mur), x, ua + 0.6, uf, h, h + 2.45, zz - 0.06, zz + 0.06)
		_bg(F.surf(d, "bois"), x, ua - 0.06, ua + 0.06, h, h + 2.35, zz - 0.06, zz + 0.06)
	_bg(F.surf(d, "vitrage_gare"), x, ua + 0.6, uf - 0.12, h + 1.0, h + 2.0, -1.98, -1.96)
	_bg(F.surf(d, "vitrage_gare"), x, ua + 0.6, uf - 0.12, h + 1.0, h + 2.0, 1.96, 1.98)
	# toit : de 2,45 m devant à 2,65 m au fond, débord 0,3 m
	var a0: Vector3 = x * Vector3(ua - 0.35, h + 2.40, -2.3)
	var a1: Vector3 = x * Vector3(uf + 0.3, h + 2.70, -2.3)
	var b0: Vector3 = x * Vector3(ua - 0.35, h + 2.40, 2.3)
	var b1: Vector3 = x * Vector3(uf + 0.3, h + 2.70, 2.3)
	var ep: Vector3 = Vector3(0.0, 0.10, 0.0)
	F.quad_vers(F.surf(d, couv), a0 + ep, b0 + ep, b1 + ep, a1 + ep, Vector3.UP)
	F.quad_vers(F.surf(d, "sous_toit"), a0, b0, b1, a1, Vector3.DOWN)
	_banc(d, x, uf - 0.45, h, "bois")


## Bâtiment voyageurs d'une grande gare, derrière le quai, au niveau du quai, fondations jusqu'à 6 m dessous. S'il
## touche le gabarit d'une autre voie (gare de bifurcation), il n'est pas posé (journal : quais_corriges).
func _batiment(l: Dictionary, st: Dictionary, cote: float, u1: float, h: float, d: Dictionary, corps: StaticBody3D, origine: Vector3, style: String) -> void:
	var s: float = st["s"]
	# cotes ESTIMÉES : [longueur, profondeur, hauteur sous gouttière]
	var dims: Array = {"vallee": [22.0, 9.0, 7.2], "granit": [18.0, 9.5, 6.0], "chalet": [14.0, 9.0, 5.6]}[style]
	var lg: float = dims[0]
	var pf: float = dims[1]
	var hg: float = dims[2]
	var ua: float = u1 + 0.3
	var ub: float = ua + pf
	# repère à plat au milieu de l'arrêt : un bâtiment ne penche pas avec la rampe
	var x0: Transform3D = _repere_gare(l, s, 0.0, cote, origine)
	var av: Vector3 = Vector3(x0.basis.z.x, 0.0, x0.basis.z.z).normalized()
	var x: Transform3D = Transform3D(Basis(Vector3.UP.cross(av).normalized(), Vector3.UP, av), x0.origin)
	# emprise : contrôlée contre le gabarit de toutes les voies
	var emprise: PackedVector3Array = PackedVector3Array()
	var zz: float = -lg * 0.5
	while zz <= lg * 0.5 + 0.01:
		var uu: float = ua
		while uu <= ub + 0.01:
			emprise.append(x * Vector3(uu, h + 1.0, zz) + origine)
			uu += 1.0
		zz += 1.0
	# (un édifice modélisé à moins de 35 m du bâtiment — la vraie gare du Montenvers — : pas de bâtiment générique)
	var c_bat: Vector3 = x * Vector3((ua + ub) * 0.5, 0.0, 0.0) + origine
	for ed in _edifices():
		if Vector2(c_bat.x - float(ed[0].x), c_bat.z - float(ed[0].y)).length() < 35.0:
			quais_corriges.append("%s %s : bâtiment voyageurs générique non posé (édifice modélisé « %s » à côté)" % [l["cle"], st["nom"], ed[1]])
			return
	if _degagement_min(emprise) < 0.3:
		quais_corriges.append("%s %s : bâtiment voyageurs non posé (gabarit d'une autre voie à %.2f m)" % [l["cle"], st["nom"], _degagement_min(emprise)])
		return
	_geo_quais.append([String(l["cle"]) + " " + String(st["nom"]) + " (bâtiment)", emprise, 0.3])
	var bas: float = h - 6.0
	var dl: float = lg * 0.5
	var um: float = (ua + ub) * 0.5
	match style:
		"vallee":
			# rez-de-chaussée de pierre de taille, étage crépi, bandeau, toit à quatre pans d'ardoise
			_bg(F.surf(d, "pierre"), x, ua, ub, bas, h + 3.9, -dl, dl)
			_bg(F.surf(d, "crepi"), x, ua + 0.05, ub - 0.05, h + 3.9, h + hg, -dl + 0.05, dl - 0.05)
			_bg(F.surf(d, "pierre_claire"), x, ua - 0.08, ub + 0.08, h + 3.75, h + 3.95, -dl - 0.08, dl + 0.08)
			_bg(F.surf(d, "pierre_claire"), x, ua - 0.12, ub + 0.12, h + hg - 0.2, h + hg, -dl - 0.12, dl + 0.12)
			_toit_quatre_pans(d, x, ua - 0.7, ub + 0.7, -dl - 0.7, dl + 0.7, h + hg, 3.4, "ardoise")
			for zc in [-dl * 0.55, dl * 0.55]:
				_bg(F.surf(d, "crepi"), x, um + 1.0, um + 1.7, h + hg + 1.5, h + hg + 4.3, zc - 0.35, zc + 0.35)
			# baies du rez-de-chaussée (portes au milieu), fenêtres de l'étage, encadrements clairs
			var nb: int = 6
			for i in range(nb):
				var zc: float = -dl + 2.2 + i * (lg - 4.4) / (nb - 1)
				var porte: bool = i == 2 or i == 3
				_bg(F.surf(d, "pierre_claire"), x, ua - 0.10, ua, h + (0.0 if porte else 0.8) - 0.1, h + 3.0, zc - 0.85, zc + 0.85)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.12, ua - 0.10, h + (0.0 if porte else 0.9), h + 2.9, zc - 0.7, zc + 0.7)
				_bg(F.surf(d, "pierre_claire"), x, ua - 0.08, ua + 0.05, h + 4.5, h + 6.4, zc - 0.65, zc + 0.65)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.10, ua - 0.08, h + 4.6, h + 6.3, zc - 0.5, zc + 0.5)
				for cv in [-1.0, 1.0]:
					_bg(F.surf(d, "volet"), x, ua - 0.10, ua - 0.04, h + 4.6, h + 6.3, zc + cv * 0.65, zc + cv * 1.15)
			_etiquette(corps, origine, x * Vector3(ua - 0.10, h + 4.2, 0.0), -x.basis.x, String(st["nom"]), 0.42, lg - 6.0)
		"granit":
			# granit en moellons, toit à deux pans de lauzes dans l'axe de la voie, pignons bardés de mélèze
			_bg(F.surf(d, "granit"), x, ua, ub, bas, h + hg, -dl, dl)
			_bg(F.surf(d, "bois"), x, ua - 0.04, ub + 0.04, h + hg - 1.1, h + hg, -dl - 0.04, dl + 0.04)
			_toit_deux_pans(d, x, ua - 0.8, ub + 0.8, -dl - 0.8, dl + 0.8, h + hg, pf * 0.6, "lauze", "bois", true)
			for zc in [-dl * 0.4, dl * 0.4]:
				_bg(F.surf(d, "granit"), x, um - 0.4, um + 0.4, h + hg + 2.0, h + hg + pf * 0.6 + 0.8, zc - 0.4, zc + 0.4)
			var nb2: int = 5
			for i in range(nb2):
				var zc2: float = -dl + 2.4 + i * (lg - 4.8) / (nb2 - 1)
				var porte2: bool = i == 2
				_bg(F.surf(d, "bois"), x, ua - 0.10, ua, h + (0.0 if porte2 else 0.9) - 0.12, h + 2.75, zc2 - 0.78, zc2 + 0.78)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.12, ua - 0.10, h + (0.0 if porte2 else 1.0), h + 2.65, zc2 - 0.62, zc2 + 0.62)
				if not porte2:
					for cv2 in [-1.0, 1.0]:
						_bg(F.surf(d, "volet"), x, ua - 0.10, ua - 0.04, h + 1.0, h + 2.65, zc2 + cv2 * 0.8, zc2 + cv2 * 1.35)
			# fenêtres de l'étage, au-dessus de l'auvent du quai
			for i in range(5):
				var zc3: float = -dl + 3.0 + i * (lg - 6.0) / 4.0
				_bg(F.surf(d, "bois"), x, ua - 0.06, ua, h + 4.0, h + 4.9, zc3 - 0.58, zc3 + 0.58)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.08, ua - 0.06, h + 4.08, h + 4.82, zc3 - 0.48, zc3 + 0.48)
			_etiquette(corps, origine, x * Vector3(ua - 0.02, h + 3.68, 0.0), -x.basis.x, String(st["nom"]), 0.38, lg - 5.0)
		_:
			# chalet : soubassement de pierre, madriers de mélèze, pignon vers la voie, grand débord, tuiles brunes
			_bg(F.surf(d, "pierre"), x, ua, ub, bas, h + 0.9, -dl, dl)
			_bg(F.surf(d, "bois"), x, ua + 0.03, ub - 0.03, h + 0.9, h + hg, -dl + 0.03, dl - 0.03)
			_toit_deux_pans(d, x, ua - 1.3, ub + 1.0, -dl - 1.1, dl + 1.1, h + hg, lg * 0.42, "tuile", "bois", false)
			_bg(F.surf(d, "pierre"), x, um + 1.5, um + 2.2, h + hg + 1.0, h + hg + lg * 0.42 + 0.6, 1.0, 1.7)
			for i in range(4):
				var zc4: float = -dl + 2.0 + i * (lg - 4.0) / 3.0
				var porte4: bool = i == 1
				_bg(F.surf(d, "bois_sombre"), x, ua - 0.08, ua, h + (0.0 if porte4 else 0.9) - 0.1, h + 2.5, zc4 - 0.75, zc4 + 0.75)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.10, ua - 0.08, h + (0.0 if porte4 else 1.0), h + 2.4, zc4 - 0.6, zc4 + 0.6)
				_bg(F.surf(d, "vitrage_gare"), x, ua - 0.06, ua - 0.04, h + 4.1, h + 5.1, zc4 - 0.5, zc4 + 0.5)
			_etiquette(corps, origine, x * Vector3(ua - 0.02, h + 3.65, 0.0), -x.basis.x, String(st["nom"]), 0.36, lg - 3.0)
	var forme: BoxShape3D = BoxShape3D.new()
	forme.size = Vector3(pf, hg + 6.0, lg)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = forme
	cs.transform = Transform3D(x.basis, x * Vector3(um, (bas + h + hg) * 0.5, 0.0) - (corps.position - origine))
	corps.add_child(cs)


## Toit à quatre pans sur le rectangle [ua, ub] × [za, zb] (repère de gare), égout à y0, faîtage f m plus haut.
static func _toit_quatre_pans(d: Dictionary, x: Transform3D, ua: float, ub: float, za: float, zb: float, y0: float, f: float, mat: String) -> void:
	var um: float = (ua + ub) * 0.5
	var demi_p: float = (ub - ua) * 0.5
	var fa: Vector3 = x * Vector3(um, y0 + f, za + demi_p)
	var fb: Vector3 = x * Vector3(um, y0 + f, zb - demi_p)
	var c00: Vector3 = x * Vector3(ua, y0, za)
	var c10: Vector3 = x * Vector3(ub, y0, za)
	var c01: Vector3 = x * Vector3(ua, y0, zb)
	var c11: Vector3 = x * Vector3(ub, y0, zb)
	var sf: F.Surf = F.surf(d, mat)
	F.quad_vers(sf, c00, c01, fb, fa, x.basis * Vector3(-f, demi_p, 0.0))
	F.quad_vers(sf, c10, fa, fb, c11, x.basis * Vector3(f, demi_p, 0.0))
	F.tri_vers(sf, c00, fa, c10, x.basis * Vector3(0.0, demi_p, -f))
	F.tri_vers(sf, c01, c11, fb, x.basis * Vector3(0.0, demi_p, f))
	F.quad_vers(F.surf(d, "sous_toit"), c00, c10, c11, c01, Vector3.DOWN)


## Pavillon de bois peint d'une halte (annexe trains.json : arrêt « batiment » = « pavillon » ; la gare historique du
## Tramway du Mont-Blanc au Fayet, d'après photo, retour d'essai du 16/12/2026) : socle clair, murs de planches
## bleu lavande à pilastres plus clairs, façade tournée vers la voie à deux grandes baies et porte vitrée sous impostes
## à petits bois blancs, fenêtres hautes aux pignons, toit d'ardoise à quatre pans au fort débord, fronton au-dessus
## de la porte avec son oculus, lanterneau d'aération au faîte. Sans inscription. Toutes cotes ESTIMÉES.
func _pavillon(l: Dictionary, st: Dictionary, cote: float, u1: float, h: float, d: Dictionary, origine: Vector3) -> void:
	var s: float = st["s"]
	var lg: float = 7.6                    # le long de la voie
	var pf: float = 5.4                    # en travers
	var x0: Transform3D = _repere_gare(l, s, 0.0, cote, origine)
	var av: Vector3 = Vector3(x0.basis.z.x, 0.0, x0.basis.z.z).normalized()
	var x: Transform3D = Transform3D(Basis(Vector3.UP.cross(av).normalized(), Vector3.UP, av), x0.origin)
	var ua: float = u1 + 2.0                # (un passage de 2 m entre le quai et la façade)
	var ub: float = ua + pf
	var dl: float = lg * 0.5
	var emprise: PackedVector3Array = PackedVector3Array()
	for zz in [-dl, 0.0, dl]:
		for uu in [ua, (ua + ub) * 0.5, ub]:
			emprise.append(x * Vector3(uu, h + 1.0, zz) + origine)
	if _degagement_min(emprise) < 0.3:
		quais_corriges.append("%s %s : pavillon non posé (gabarit d'une autre voie à %.2f m)" % [l["cle"], st["nom"], _degagement_min(emprise)])
		return
	_geo_quais.append([String(l["cle"]) + " " + String(st["nom"]) + " (pavillon)", emprise, 0.3])
	var y_s: float = h + 0.45               # dessus du socle (plancher)
	var y_g: float = y_s + 3.7              # gouttière
	# socle et marches devant la porte
	_bg(F.surf(d, "beton"), x, ua, ub, h - 3.0, y_s, -dl, dl)
	for km in range(2):
		_bg(F.surf(d, "beton"), x, ua - 0.35 * (km + 1), ua - 0.35 * km, h - 0.5, y_s - 0.15 * (km + 1), -0.9, 0.9)
	# murs de planches, bandeau sous la gouttière, pilastres d'angle et de part et d'autre de la porte
	_bg(F.surf(d, "pavillon_bleu"), x, ua, ub, y_s, y_g, -dl, dl)
	_bg(F.surf(d, "pavillon_clair"), x, ua - 0.04, ub + 0.04, y_g - 0.55, y_g - 0.40, -dl - 0.04, dl + 0.04)
	for zp in [-dl, -1.05, 1.05, dl]:
		for up in [ua, ub]:
			_bg(F.surf(d, "pavillon_clair"), x, up - 0.08, up + 0.08, y_s, y_g, float(zp) - 0.14, float(zp) + 0.14)
	for zp2 in [-dl, dl]:
		_bg(F.surf(d, "pavillon_clair"), x, (ua + ub) * 0.5 - 0.12, (ua + ub) * 0.5 + 0.12, y_s, y_g, float(zp2) - 0.08, float(zp2) + 0.08)
	# baies de la façade : allège, vitrage sombre, cadre et impostes à petits bois blancs
	var mn: F.Surf = F.surf(d, "menuiserie")
	for baie in [[-dl + 0.55, -1.45, y_s + 0.55], [-0.62, 0.62, y_s], [1.45, dl - 0.55, y_s + 0.55]]:
		var z0: float = baie[0]
		var z1: float = baie[1]
		var yb: float = baie[2]
		var yh: float = y_s + 3.0
		_bg(F.surf(d, "vitrage_gare"), x, ua - 0.03, ua, yb, yh, z0, z1)
		_bg(mn, x, ua - 0.06, ua - 0.02, yb - 0.08, yb, z0 - 0.08, z1 + 0.08)
		_bg(mn, x, ua - 0.06, ua - 0.02, yh, yh + 0.08, z0 - 0.08, z1 + 0.08)
		for zc in [z0 - 0.08, z1]:
			_bg(mn, x, ua - 0.06, ua - 0.02, yb, yh, zc, zc + 0.08)
		# imposte : traverse à 0,75 m du haut, petits bois
		_bg(mn, x, ua - 0.06, ua - 0.02, yh - 0.80, yh - 0.74, z0, z1)
		var nb: int = maxi(int(round((z1 - z0) / 0.32)), 2)
		for kb in range(1, nb):
			var zb2: float = lerpf(z0, z1, float(kb) / nb)
			_bg(mn, x, ua - 0.05, ua - 0.02, yh - 0.74, yh, zb2 - 0.02, zb2 + 0.02)
		_bg(mn, x, ua - 0.05, ua - 0.02, yh - 0.39, yh - 0.35, z0, z1)
	# fenêtres hautes des pignons (bouts du pavillon)
	for zf in [-dl, dl]:
		var sg: float = signf(zf)
		_bg(F.surf(d, "vitrage_gare"), x, (ua + ub) * 0.5 - 0.7, (ua + ub) * 0.5 + 0.7, y_s + 1.0, y_s + 2.9, zf + sg * 0.0, zf + sg * 0.03)
		_bg(mn, x, (ua + ub) * 0.5 - 0.78, (ua + ub) * 0.5 + 0.78, y_s + 0.92, y_s + 1.0, zf, zf + sg * 0.06)
		_bg(mn, x, (ua + ub) * 0.5 - 0.78, (ua + ub) * 0.5 + 0.78, y_s + 2.9, y_s + 2.98, zf, zf + sg * 0.06)
	# toit d'ardoise à quatre pans, débord de 0,7 m ; chéneau
	_toit_quatre_pans(d, x, ua - 0.7, ub + 0.7, -dl - 0.7, dl + 0.7, y_g, 2.3, "ardoise")
	_bg(F.surf(d, "pavillon_bleu"), x, ua - 0.78, ub + 0.78, y_g - 0.12, y_g, -dl - 0.78, dl + 0.78)
	# fronton au-dessus de la porte : pignon en saillie, deux pans d'ardoise jusqu'au toit, oculus
	var zf0: float = -1.35
	var zf1: float = 1.35
	var y_f: float = y_g + 1.9
	var sfb: F.Surf = F.surf(d, "pavillon_bleu")
	var g0: Vector3 = x * Vector3(ua - 0.35, y_g - 0.6, zf0)
	var g1: Vector3 = x * Vector3(ua - 0.35, y_g - 0.6, zf1)
	var gs: Vector3 = x * Vector3(ua - 0.35, y_f, 0.0)
	F.quad_vers(sfb, x * Vector3(ua - 0.35, y_g - 1.0, zf0), x * Vector3(ua - 0.35, y_g - 1.0, zf1), g1, g0, -x.basis.x)
	F.tri_vers(sfb, g0, g1, gs, -x.basis.x)
	var sfa: F.Surf = F.surf(d, "ardoise")
	var r0: Vector3 = x * Vector3(ua - 0.55, y_g - 0.75, zf0 - 0.25)
	var r1: Vector3 = x * Vector3(ua - 0.55, y_g - 0.75, zf1 + 0.25)
	var rs: Vector3 = x * Vector3(ua - 0.55, y_f + 0.15, 0.0)
	var rf: Vector3 = x * Vector3(ua + 1.9, y_f + 0.15, 0.0)
	F.quad_vers(sfa, r0, rs, rf, x * Vector3(ua + 1.9, y_g + 0.2, zf0 - 0.25), x.basis * Vector3(0.0, 1.0, -0.8))
	F.quad_vers(sfa, r1, x * Vector3(ua + 1.9, y_g + 0.2, zf1 + 0.25), rf, rs, x.basis * Vector3(0.0, 1.0, 0.8))
	_bg(F.surf(d, "vitrage_gare"), x, ua - 0.40, ua - 0.36, y_g + 0.15, y_g + 0.75, -0.45, 0.45)
	_bg(mn, x, ua - 0.42, ua - 0.38, y_g + 0.10, y_g + 0.15, -0.50, 0.50)
	# consoles sous le débord, aux pilastres de la façade
	for zk in [-dl, -1.05, 1.05, dl]:
		_bg(F.surf(d, "pavillon_clair"), x, ua - 0.45, ua, y_g - 0.9, y_g - 0.1, float(zk) - 0.06, float(zk) + 0.06)
	# lanterneau d'aération au faîte : caisson à persiennes, petit toit pyramidal
	var um: float = (ua + ub) * 0.5
	var y_l: float = y_g + 2.3 - 0.3
	_bg(F.surf(d, "pavillon_bleu"), x, um - 0.5, um + 0.5, y_l, y_l + 1.1, -0.5, 0.5)
	for kp in range(4):
		var yp: float = y_l + 0.25 + kp * 0.2
		_bg(F.surf(d, "pavillon_clair"), x, um - 0.53, um + 0.53, yp, yp + 0.06, -0.53, 0.53)
	_toit_quatre_pans(d, x, um - 0.75, um + 0.75, -0.75, 0.75, y_l + 1.1, 0.55, "ardoise")
	var c_p: Vector3 = x * Vector3(ua, y_s, 0.0) + origine
	var n_p: Vector3 = -x.basis.x
	quais_corriges.append("%s %s : pavillon de bois peint (gare historique, cotes ESTIMÉES ; façade x %.0f z %.0f, vers %.2f %.2f)" % [l["cle"], st["nom"],
		c_p.x, c_p.z, n_p.x, n_p.z])


## Toit à deux pans : faîtage le long de la voie (`long` vrai) ou en travers (pignon vers la voie). Pignons fermés de
## `pignon` (bois) sous le toit.
static func _toit_deux_pans(d: Dictionary, x: Transform3D, ua: float, ub: float, za: float, zb: float, y0: float, f: float, mat: String, pignon: String, long: bool) -> void:
	var sf: F.Surf = F.surf(d, mat)
	var ep: Vector3 = Vector3(0.0, 0.18, 0.0)
	if long:
		var um: float = (ua + ub) * 0.5
		var fa: Vector3 = x * Vector3(um, y0 + f, za)
		var fb: Vector3 = x * Vector3(um, y0 + f, zb)
		for c in [[ua, -1.0], [ub, 1.0]]:
			var ea: Vector3 = x * Vector3(float(c[0]), y0, za)
			var eb: Vector3 = x * Vector3(float(c[0]), y0, zb)
			var n: Vector3 = x.basis * Vector3(float(c[1]) * f, (ub - ua) * 0.5, 0.0)
			F.quad_vers(sf, ea + ep, eb + ep, fb + ep, fa + ep, n)
			F.quad_vers(F.surf(d, "sous_toit"), ea, eb, fb, fa, -n)
		var ia: float = ua + 0.8
		var ib: float = ub - 0.8
		for zc in [za + 0.8, zb - 0.8]:
			F.tri_vers(F.surf(d, pignon), x * Vector3(ia, y0, zc), x * Vector3(ib, y0, zc), x * Vector3(um, y0 + f * (ib - ia) / (ub - ua), zc),
				x.basis * Vector3(0.0, 0.0, signf(zc)))
	else:
		var zm: float = (za + zb) * 0.5
		var fa2: Vector3 = x * Vector3(ua, y0 + f, zm)
		var fb2: Vector3 = x * Vector3(ub, y0 + f, zm)
		for c2 in [[za, -1.0], [zb, 1.0]]:
			var ea2: Vector3 = x * Vector3(ua, y0, float(c2[0]))
			var eb2: Vector3 = x * Vector3(ub, y0, float(c2[0]))
			var n2: Vector3 = x.basis * Vector3(0.0, (zb - za) * 0.5, float(c2[1]) * f)
			F.quad_vers(sf, ea2 + ep, eb2 + ep, fb2 + ep, fa2 + ep, n2)
			F.quad_vers(F.surf(d, "sous_toit"), ea2, eb2, fb2, fa2, -n2)
		var ja: float = za + 1.1
		var jb: float = zb - 1.1
		for uc in [ua + 1.3, ub - 1.0]:
			F.tri_vers(F.surf(d, pignon), x * Vector3(uc, y0, ja), x * Vector3(uc, y0, jb), x * Vector3(uc, y0 + f * (jb - ja) / (zb - za), zm),
				x.basis * Vector3(signf(uc - (ua + ub) * 0.5), 0.0, 0.0))


## (bancs) Quais et bâtiments qui touchent le gabarit d'une voie : [description, dégagement le plus faible (m)], [] si
## aucun.
func controler_quais() -> Array:
	var fautes: Array = []
	for g in _geo_quais:
		var m: float = INF
		var ou: Vector3 = Vector3.ZERO
		for p in (g[1] as PackedVector3Array):
			var dg: float = degagement(p)
			if dg < m:
				m = dg
				ou = p
		if m < float(g[2]) - 0.01:
			fautes.append([String(g[0]), m, ou])
	return fautes


## Hauteur du dessus du quai au-dessus du rail, à la distance dz du milieu : à hauteur de plancher, puis la rampe.
static func _h_quai(dz: float, demi: float, h: float) -> float:
	var hors: float = maxf(absf(dz) - demi, 0.0)
	return lerpf(h, -0.17, clampf(hors / L_RAMPE, 0.0, 1.0))


# --- passages à niveau -----------------------------------------------------------------------------------------------

# Là où la voie croise une route dessinée du décor (DecorPC.routes_lues) au niveau du sol — ni tunnel, ni pont, rail et
# chaussée à moins de PN_ECART_H l'un de l'autre —, un passage à niveau : platelage, deux demi-barrières (une de chaque
# côté de la voie, sur la voie de droite de la route), un feu rouge clignotant sur chaque poteau, croix de Saint-André,
# sonnerie (son 3D synthétisé : outils/son_passage_a_niveau.sh). Retour d'essai du 15/12/2026 : « mets les passages à
# niveau fonctionnels, avec barrière, lumière et sonnerie, là où il faut ».
# Fonctionnement (ESTIMÉ, d'après les passages à niveau automatiques à demi-barrières) : PN_ANNONCE_S s avant l'arrivée
# de la rame, feux et sonnerie ; PN_RETARD_BARRIERE s plus tard, les barrières descendent en PN_COURSE s et la sonnerie
# se tait ; la rame passée (son dernier bout à PN_DEGAGE m), elles remontent et les feux s'éteignent.
const PN_ANNONCE_S: float = 25.0
const PN_RETARD_BARRIERE: float = 7.0
const PN_COURSE: float = 8.0
const PN_DEGAGE: float = 4.0
const PN_ECART_H: float = 1.2              # m : rail et chaussée à moins de cela → au niveau du sol
const PN_ANGLE_MIN: float = 0.42           # rad (24°) : une route plus rasante longe la voie, elle ne la croise pas
const PN_ENTRE: float = 30.0               # m : deux croisements plus proches que cela le long de la voie → un seul
const PN_PORTEE_VUE: float = 700.0
const SON_PN: String = "res://sounds/passage_a_niveau.wav"
var passages: Array = []                   # {l, s, p, noeud, bras, feux, son, occupe, demande, t_dem, barre, feux_on, sonne}
var passages_cherches: bool = false
var _son_pn: AudioStream = null
## Croisements cherchés dans un fil : [par ligne : [[abscisse, direction, largeur, hauteur de la chaussée, sinus], …], décomptes].
var _tache_passages: int = -1
var _passages_boite: Array = []
var _passages_a_poser: Array = []          # poses en attente, une à la fois
var _passage_en_cours: Dictionary = {}     # posé, son occupation se calcule
const PASSAGES_US: int = 4000


## Cherche les passages à niveau quand le décor a lu ses routes (une fois) ; sans décor (PWA), aucun.
func _chercher_passages_si_pret() -> void:
	if not _passages_a_poser.is_empty():
		_avancer_passages(Time.get_ticks_usec() + PASSAGES_US)
		return
	if passages_cherches or _main == null:
		return
	var decor: Variant = _main.get("decor")
	if decor == null or not is_instance_valid(decor) or not bool((decor as Object).get("routes_pretes")):
		return
	if _tache_passages >= 0:
		if not WorkerThreadPool.is_task_completed(_tache_passages):
			return
		WorkerThreadPool.wait_for_task_completion(_tache_passages)
		_tache_passages = -1
		_poser_trouves(_passages_boite[0], (decor as Object).get("routes_lues").size(), false)
		_passages_boite = []
		return
	var routes: Array = (decor as Object).get("routes_lues")
	if OS.has_feature("threads"):
		_passages_boite = [null]
		_tache_passages = WorkerThreadPool.add_task(_croiser.bind(routes, _voies_a_croiser(), _passages_boite))
	else:
		poser_passages(routes)


## Pose les passages à niveau aux croisements des routes [[points (x, z), profil en long, gardés, largeur], …] avec
## les voies principales (bancs : aussi appelé avec des routes d'essai).
func poser_passages(routes: Array) -> void:
	var boite: Array = [null]
	_croiser(routes, _voies_a_croiser(), boite)
	_poser_trouves(boite[0], routes.size(), true)


## Points de chaque voie principale (le fil ne lit pas les lignes, que le fil principal modifie à chaque image).
func _voies_a_croiser() -> Array:
	var o: Array = []
	for l in lignes:
		o.append(l["P"])
	return o


## (fil de travail) Croisements des routes avec chaque voie. Dans une grande vallée (7 400 routes, 9 voies) cette recherche
## figeait l'image plusieurs secondes sur le fil principal (28/12/2026). Un tronçon dont aucun bout n'est à une case d'une
## voie est écarté d'une lecture.
static func _croiser(routes: Array, voies: Array, boite: Array) -> void:
	var ecartes: Dictionary = {"croisements": 0, "rasants": 0, "ouvrage": 0, "dénivelé": 0, "quai ou évitement": 0, "doublon": 0}
	var tous: Array = []
	for pts: PackedVector3Array in voies:
		var cases: Dictionary = {}
		var proches: Dictionary = {}           # cases d'une voie et leurs huit voisines
		for i in range(pts.size() - 1):
			var k: Vector2i = Vector2i(floori(pts[i].x / 50.0), floori(pts[i].z / 50.0))
			if not cases.has(k):
				cases[k] = []
				for di in range(-1, 2):
					for dj in range(-1, 2):
						proches[k + Vector2i(di, dj)] = true
			(cases[k] as Array).append(i)
		var trouves: Array = []
		var non_dessines: int = 0
		var segments: int = 0
		for r in routes:
			var fin: PackedVector2Array = r[0]
			var yl: PackedFloat32Array = r[1]
			var ok: Array = r[2]
			for k2 in range(fin.size() - 1):
				if not ok[k2] or not ok[k2 + 1]:
					non_dessines += 1
					continue
				segments += 1
				var a: Vector2 = fin[k2]
				var b: Vector2 = fin[k2 + 1]
				var ka: Vector2i = Vector2i(floori(a.x / 50.0), floori(a.y / 50.0))
				var kb: Vector2i = Vector2i(floori(b.x / 50.0), floori(b.y / 50.0))
				if not proches.has(ka) and (ka == kb or not proches.has(kb)):
					continue
				var vus: Dictionary = {}
				for kc: Vector2i in [ka, kb]:
					for di in range(-1, 2):
						for dj in range(-1, 2):
							for i in cases.get(kc + Vector2i(di, dj), []):
								vus[i] = true
				for i in vus:
					var pa: Vector2 = Vector2(pts[i].x, pts[i].z)
					var pb: Vector2 = Vector2(pts[i + 1].x, pts[i + 1].z)
					var x: Variant = Geometry2D.segment_intersects_segment(a, b, pa, pb)
					if x == null:
						continue
					ecartes["croisements"] += 1
					var s: float = (i + clampf(pa.distance_to(x) / maxf(pa.distance_to(pb), 0.001), 0.0, 1.0)) * PAS
					var dr: Vector2 = (b - a).normalized()
					var dt: Vector2 = (pb - pa).normalized()
					var sin_a: float = absf(dr.x * dt.y - dr.y * dt.x)
					if sin_a < sin(PN_ANGLE_MIN):
						ecartes["rasants"] += 1
						continue
					var y_route: float = lerpf(yl[k2], yl[k2 + 1], clampf(a.distance_to(x) / maxf(a.distance_to(b), 0.001), 0.0, 1.0))
					trouves.append([s, dr, float(r[3]), y_route, sin_a])
		if non_dessines > 0:
			ecartes["non dessinés"] = int(ecartes.get("non dessinés", 0)) + non_dessines
		if segments > 0:
			ecartes["segments"] = int(ecartes.get("segments", 0)) + segments
		tous.append(trouves)
	boite[0] = [tous, ecartes]


## Fil principal : tri, contrôles et pose des croisements trouvés.
func _poser_trouves(cherche: Array, nb_routes: int, d_un_trait: bool) -> void:
	var ecartes: Dictionary = cherche[1]
	for il in range(lignes.size()):
		var l: Dictionary = lignes[il]
		var ouvr: PackedByteArray = l["ouvr"]
		var trouves: Array = cherche[0][il]
		trouves.sort_custom(func(p, q) -> bool: return float(p[0]) < float(q[0]))
		var poses: Array = []
		for tr in trouves:
			var s: float = tr[0]
			if not poses.is_empty() and s - float(poses[poses.size() - 1]) < PN_ENTRE:
				ecartes["doublon"] += 1
				continue
			# au niveau du sol : hors ouvrage sur ±12 m, rail et chaussée à moins de PN_ECART_H
			var hors_ouvrage: bool = true
			for j in range(maxi(int(s / PAS) - 6, 0), mini(int(s / PAS) + 7, ouvr.size())):
				hors_ouvrage = hors_ouvrage and ouvr[j] == 0
			var y_rail: float = _pt(l, s).y
			if not hors_ouvrage:
				ecartes["ouvrage"] += 1
				continue
			if absf(y_rail - 0.15 - float(tr[3])) > PN_ECART_H:
				ecartes["dénivelé"] += 1
				continue
			# pas sur un quai ni sur un évitement (aiguillages)
			var libre: bool = absf(_ecart(l, s)) < 0.01
			for st in l["stops"]:
				libre = libre and absf(s - float(st["s"])) > float(l["demi_rame"]) + 3.0 + L_RAMPE + 4.0
			if not libre:
				ecartes["quai ou évitement"] += 1
				continue
			poses.append(s)
			_passages_a_poser.append(_poser_passage.bind(l, s, tr[1], maxf(float(tr[2]), 4.0), float(tr[4])))
	_passages_a_poser.append(_dire_passages.bind(nb_routes, ecartes))
	if d_un_trait:
		_avancer_passages(1 << 62)


## Pose des passages trouvés jusqu'à l'échéance (un au moins) : l'occupation de chacun parcourt tout un cycle de l'horaire.
func _avancer_passages(fin_us: int) -> void:
	while not _passages_a_poser.is_empty():
		if _passage_en_cours.is_empty():
			(_passages_a_poser.pop_front() as Callable).call()
		if not _passage_en_cours.is_empty() and _occuper(_passage_en_cours, fin_us):
			passages.append(_passage_en_cours)
			_passage_en_cours = {}
		if Time.get_ticks_usec() > fin_us:
			return


func _dire_passages(nb_routes: int, ecartes: Dictionary) -> void:
	var resume: Array = []
	for pn in passages:
		resume.append("%s %.0f m" % [pn["l"]["cle"], pn["s"]])
	passages_cherches = true
	print("CIMES_TRAINS passages à niveau : %d — %s (%d routes ; %s)" % [passages.size(), ", ".join(resume), nb_routes, JSON.stringify(ecartes)])


## Un passage à niveau en s de la ligne l, route de direction dr (à plat), largeur larg, angle de croisement (sinus).
func _poser_passage(l: Dictionary, s: float, dr: Vector2, larg: float, sin_a: float) -> void:
	var p: Vector3 = point_voie(l, s, false)
	var noeud: Node3D = Node3D.new()
	noeud.name = "PassageANiveau"
	noeud.position = p
	add_child(noeud)
	var d: Dictionary = {}
	var e: float = float(l["ecartement"]) * 0.5
	var hb: float = e + 0.62
	var av: Vector3 = Vector3(dr.x, 0.0, dr.y)
	var droite: Vector3 = av.cross(Vector3.UP)
	var xr: Basis = Basis(droite, Vector3.UP, -av)          # repère de la route : x en travers, −z le long
	var demi_w: float = larg * 0.5 + 0.5
	# platelage : la largeur de la route, sur toute la plateforme (en biais si la route croise en biais), 5 mm sous
	# le dessus du rail — les rails restent visibles
	var demi_long: float = (hb + 0.8) / sin_a
	F.boite(F.surf(d, "platelage"), Vector3(-demi_w, -0.30, -demi_long), Vector3(demi_w, -0.005, demi_long), Transform3D(xr, Vector3.ZERO))
	# barrières : de chaque côté de la voie, poteau à droite de la route pour qui arrive vers la voie
	var dist: float = (hb + 2.4) / sin_a
	var bras: Array = []
	var feux: Array = []
	var mesh_bras: ArrayMesh = _maillage_bras(larg * 0.5 + 0.2)
	var mesh_feu: ArrayMesh = _maillage_feu()
	for cote in [-1.0, 1.0]:
		# cote −1 : l'automobiliste vient des z positifs du repère de la route et roule vers −z ; +1 l'inverse
		var vers_voie: Vector3 = av if cote < 0.0 else -av
		var sa_droite: Vector3 = vers_voie.cross(Vector3.UP)
		var base: Vector3 = -vers_voie * dist + sa_droite * (larg * 0.5 + 0.7)
		var y_sol: float = -0.17
		var xp: Transform3D = Transform3D(Basis(-sa_droite, Vector3.UP, vers_voie), base)   # −z : face à l'automobiliste, x vers la route
		# fût, coffret du mécanisme, socle
		F.boite(F.surf(d, "blanc"), Vector3(-0.06, y_sol, -0.06), Vector3(0.06, y_sol + 3.3, 0.06), xp)
		F.boite(F.surf(d, "beton"), Vector3(-0.35, y_sol - 0.4, -0.35), Vector3(0.35, y_sol + 0.08, 0.35), xp)
		F.boite(F.surf(d, "blanc"), Vector3(0.08, y_sol + 0.08, -0.22), Vector3(0.42, y_sol + 1.15, 0.22), xp)
		# feu : écran noir, visière, la lampe à part (allumée ou éteinte)
		F.boite(F.surf(d, "acier"), Vector3(-0.28, y_sol + 2.05, -0.14), Vector3(0.28, y_sol + 2.61, -0.08), xp)
		F.boite(F.surf(d, "acier"), Vector3(-0.17, y_sol + 2.48, -0.32), Vector3(0.17, y_sol + 2.52, -0.14), xp)
		var feu: MeshInstance3D = MeshInstance3D.new()
		feu.mesh = mesh_feu
		feu.material_override = _mats["feu_eteint"]
		feu.layers = 1 | Cabin.LAYER_VOIE
		feu.transform = xp * Transform3D(Basis.IDENTITY, Vector3(0.0, y_sol + 2.33, -0.15))
		feu.visibility_range_end = PN_PORTEE_VUE
		noeud.add_child(feu)
		feux.append(feu)
		# croix de Saint-André : deux planches blanches bordées de rouge, face à l'automobiliste
		for ang in [PI * 0.25, -PI * 0.25]:
			var xc: Transform3D = xp * Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(0.0, y_sol + 3.05, -0.10))
			F.boite(F.surf(d, "rouge"), Vector3(-0.62, -0.10, -0.015), Vector3(0.62, 0.10, 0.0), xc)
			F.boite(F.surf(d, "blanc"), Vector3(-0.56, -0.06, -0.025), Vector3(0.56, 0.06, -0.015), xc)
		# bras : pivot sur le coffret, vers le milieu de la route ; tourne autour de l'axe de la route
		var pivot: Node3D = Node3D.new()
		var b0: Basis = Basis(-sa_droite, Vector3.UP, (-sa_droite).cross(Vector3.UP))
		pivot.position = base + Vector3(0.0, y_sol + 0.95, 0.0) - sa_droite * 0.25 - vers_voie * 0.3
		pivot.basis = b0 * Basis(Vector3(0, 0, 1), PI * 0.5 * 0.97)
		var mb: MeshInstance3D = MeshInstance3D.new()
		mb.mesh = mesh_bras
		mb.layers = 1 | Cabin.LAYER_VOIE
		mb.visibility_range_end = PN_PORTEE_VUE
		pivot.add_child(mb)
		noeud.add_child(pivot)
		bras.append([pivot, b0])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE
	mi.mesh = F.maillage(d, _mats)
	mi.visibility_range_end = PN_PORTEE_VUE
	noeud.add_child(mi)
	var son: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	son.stream = _sonnerie()
	son.position = Vector3(0.0, 2.5, 0.0)
	son.unit_size = 6.0
	son.max_distance = 300.0
	son.volume_db = -4.0
	son.bus = "Master"
	noeud.add_child(son)
	_passage_en_cours = {"l": l, "s": s, "p": p, "noeud": noeud, "bras": bras, "feux": feux, "son": son, "occupe": [],
		"demande": false, "t_dem": 0.0, "barre": 0.0, "feux_on": false, "sonne": false, "allume": false, "u": 0.0, "debut": NAN}


## Occupation sur un cycle de l'horaire (rame de phase 0) : [début, fin] où l'une de ses voitures est sur le passage.
## Par tranches jusqu'à l'échéance ; vrai quand le cycle est fini.
func _occuper(pn: Dictionary, fin_us: int) -> bool:
	var l: Dictionary = pn["l"]
	var s: float = pn["s"]
	var occupe: Array = pn["occupe"]
	var u: float = pn["u"]
	var debut: float = pn["debut"]
	var portee: float = float(l["demi_rame"]) + PN_DEGAGE
	var k: int = 0
	while u <= float(l["C"]) + 0.5:
		var dedans: bool = absf(float(etat(l, u)["s"]) - s) < portee
		if dedans and is_nan(debut):
			debut = u
		elif not dedans and not is_nan(debut):
			occupe.append([debut, u])
			debut = NAN
		u += 0.5
		k += 1
		if k % 64 == 0 and Time.get_ticks_usec() > fin_us:
			pn["u"] = u
			pn["debut"] = debut
			return false
	if not is_nan(debut):
		occupe.append([debut, u])
	return true


## Bras de demi-barrière : de 0 à longueur le long de x, bandes rouges et blanches de 0,5 m, lanterne rouge au bout.
func _maillage_bras(longueur: float) -> ArrayMesh:
	var d: Dictionary = {}
	var x: float = 0.1
	var k: int = 0
	F.boite(F.surf(d, "acier"), Vector3(-0.35, -0.08, -0.08), Vector3(0.1, 0.08, 0.08))      # contrepoids
	while x < longueur - 0.01:
		var x1: float = minf(x + 0.5, longueur)
		F.boite(F.surf(d, "rouge" if k % 2 == 0 else "blanc"), Vector3(x, -0.045, -0.035), Vector3(x1, 0.045, 0.035))
		x = x1
		k += 1
	return F.maillage(d, _mats)


func _maillage_feu() -> ArrayMesh:
	var d: Dictionary = {}
	F.cylindre(F.surf(d, "feu_eteint"), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3.ZERO), 0.13, 0.13, -0.02, 0.02, 16)
	return F.maillage(d, _mats)


func _sonnerie() -> AudioStream:
	if _son_pn == null and ResourceLoader.exists(SON_PN):
		_son_pn = load(SON_PN)
		if _son_pn is AudioStreamWAV:
			var w: AudioStreamWAV = (_son_pn as AudioStreamWAV).duplicate()
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = maxi(int(w.get_length() * w.mix_rate) - 1, 0)
			_son_pn = w
	return _son_pn


## Un passage à niveau est-il demandé à l'instant t : une rame de sa ligne l'occupe, ou l'occupera dans PN_ANNONCE_S s
## (son horaire est connu d'avance) ?
func _pn_demande(pn: Dictionary, t: float) -> bool:
	var l: Dictionary = pn["l"]
	var cycle: float = l["C"]
	for r in rames:
		if r["ligne"] != l:
			continue
		var u: float = fposmod(t + float(r["phase"]) - float(l["retard"]), cycle)
		for iv in pn["occupe"]:
			for w in [u, u + cycle, u - cycle]:
				if float(w) >= float(iv[0]) - PN_ANNONCE_S and float(w) <= float(iv[1]):
					return true
	return false


## Les passages à niveau à l'instant t (dt : temps écoulé depuis l'appel précédent) : demande, barrières, feux,
## sonnerie ; les nœuds sont mis à jour près de la caméra seulement.
func maj_passages(t: float, dt: float, vue: Vector3) -> void:
	for pn in passages:
		var dem: bool = _pn_demande(pn, t)
		pn["demande"] = dem
		pn["t_dem"] = float(pn["t_dem"]) + dt if dem else 0.0
		var cible: float = 1.0 if dem and float(pn["t_dem"]) >= PN_RETARD_BARRIERE else 0.0
		pn["barre"] = move_toward(float(pn["barre"]), cible, dt / PN_COURSE)
		pn["feux_on"] = dem or float(pn["barre"]) > 0.0
		pn["sonne"] = dem and float(pn["barre"]) < 1.0
		var pres: bool = (pn["p"] as Vector3).distance_squared_to(vue) < PN_PORTEE_VUE * PN_PORTEE_VUE
		var son: AudioStreamPlayer3D = pn["son"]
		if bool(pn["sonne"]) and pres:
			if not son.playing and son.stream != null:
				son.play()
		elif son.playing:
			son.stop()
		if not pres:
			continue
		var angle: float = PI * 0.5 * 0.97 * (1.0 - float(pn["barre"]))
		for b in pn["bras"]:
			(b[0] as Node3D).basis = (b[1] as Basis) * Basis(Vector3(0, 0, 1), angle)
		var allume: bool = bool(pn["feux_on"]) and fposmod(t, 1.0) < 0.55
		if allume != bool(pn["allume"]):
			pn["allume"] = allume
			for f in pn["feux"]:
				(f as MeshInstance3D).material_override = _mats["feu_allume" if allume else "feu_eteint"]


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
	v.set_meta("assises", m["assises"])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
	mi.mesh = m["mesh"]
	mi.visibility_range_end = PORTEE_RAME
	v.add_child(mi)
	var vantaux: Array = []
	var girouette: Array = []
	for p in m["portes"]:
		var mv: MeshInstance3D = MeshInstance3D.new()
		mv.layers = 1 | Cabin.LAYER_VOIE          # (le Soleil du skieur n'éclaire que cette couche)
		mv.mesh = m["vantail"]
		mv.visibility_range_end = 700.0
		mv.position = p[0]
		v.add_child(mv)
		vantaux.append([mv, p[0], p[1]])
	var logos: Array = LOGOS.liste("cabine", String(l["cle"]))
	if not logos.is_empty():
		# (logo de la compagnie sous les baies, entre les deux portes, sur les deux flancs)
		var d: Dictionary = l["desc"]
		var z: float = 0.0
		for p in m["portes"]:
			z += (p[0] as Vector3).z / (m["portes"] as Array).size()
		var large: float = LOGOS.largeur_dans(logos[0][0], logos[0][2], 4.0, float(d["allege"]) * 0.8)
		var faces: Array = []
		for sx in [-1.0, 1.0]:
			faces.append([logos[0][0], Vector3(sx * (float(d["largeur"]) * 0.5 + 0.004), float(d["plancher"]) + float(d["allege"]) * 0.5, z), Vector3(sx, 0, 0), large])
		var ml: MeshInstance3D = LOGOS.poser_groupe(v, faces, 200.0)
		if ml != null:
			ml.layers = 1 | Cabin.LAYER_VOIE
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
		girouette = [lb, float(m["girouette"][2]) * 0.62 / 32.0, float(m["girouette"][3])]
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
	return {"noeud": v, "corps": corps, "vantaux": vantaux, "seuils": seuils, "portes": -1.0, "girouette": girouette,
		"ecrans": m["ecrans"]}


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
		# (caméra du skieur : les caisses de la rame où il est ne l'arrêtent pas — SkieurJoueur._camera)
		var rids: Array = [(voitures[0]["corps"] as StaticBody3D).get_rid(), (voitures[1]["corps"] as StaticBody3D).get_rid()]
		for v2 in voitures:
			(v2["noeud"] as Node3D).set_meta("corps_rame", rids)
		rames.append({"ligne": l, "phase": k * float(l["C"]) / int(l["n_rames"]), "voitures": voitures, "etat": {}})


## Instant de l'horaire : l'heure réelle (UTC), la même pour tous les joueurs d'un salon — ils voient les rames au
## même endroit, à l'écart de leurs horloges près. Pas l'heure de jeu : chacun peut la choisir et l'accélérer, et une
## rame à soixante fois sa vitesse n'emporterait plus personne.
func instant() -> float:
	return Time.get_unix_time_from_system() if is_nan(instant_fige) else instant_fige


## (captures sur une machine lente, plusieurs secondes l'image : l'horaire est figé à cet instant — NAN : heure réelle)
var instant_fige: float = NAN


# --- tunnels : le relief n'est pas dessiné dans le tube --------------------------------------------------------------
# Près des têtes (et sous une faible couverture), la surface du relief coupe le tube : on la voyait dans le tunnel, et
# le train la traversait (retour d'essai du 26/12/2026, page web). Le relief sait ne rien dessiner dans des boîtes
# (ReliefBuilder.percer_volume, 16 au plus, partagées avec les salles en caverne) : les tronçons de tube coupés sont
# relevés une fois (boîtes de PERCEE_L m au plus), et seules les PERCEES_MAX plus proches de la caméra sont percées.
const PERCEE_L: float = 20.0
const PERCEE_ECART: float = 0.25           # m : écart toléré entre la corde d'une boîte et le virage (tube : ±2,7, boîte : ±3,0)
const PERCEES_MAX: int = 8
const PERCEE_PORTEE: float = 500.0
var percees: Array = []                    # [centre, boîte (Transform3D du cube ±1)]
var _percees_en_place: Array = []
var _t_percees: float = 0.0


func _prevoir_percees(l: Dictionary) -> void:
	if _relief == null or not _relief.has_method("percer_volume"):
		return
	var pts: PackedVector3Array = l["P"]
	var ouvr: PackedByteArray = l["ouvr"]
	var n: int = pts.size()
	var coupe: PackedByteArray = PackedByteArray()
	coupe.resize(n)
	coupe.fill(0)
	# tube à découvert (`capot`, lu par _cuire_morceau) : le sol affiché, sur l'axe ou contre un piédroit, est plus bas
	# que la clé de voûte — l'extérieur noir du tube se voyait au-dessus de la neige, à droite de la tête d'entrée du
	# premier tunnel de Wengen (essais du 27/12/2026)
	var capot: PackedByteArray = PackedByteArray()
	capot.resize(n)
	capot.fill(0)
	var a_ligne: bool = _relief.has_method("hauteur_ligne")
	for i in range(1, n - 1):
		if ouvr[i] != 1 or _en_caverne(l, i * PAS):
			continue
		var t: Vector3 = pts[i + 1] - pts[i - 1]
		var lat: Vector3 = Vector3(-t.z, 0.0, t.x).normalized() * 2.7
		var e_max: float = -INF
		var e_min: float = INF
		for q in [pts[i], pts[i] + lat, pts[i] - lat]:
			var h: float = float(_relief.call("hauteur_relief", q.x, q.z))
			if not is_finite(h):
				continue
			var h2: float = float(_relief.call("hauteur_ligne", q.x, q.z)) if a_ligne else h
			e_max = maxf(e_max, maxf(h, h2) - pts[i].y)
			e_min = minf(e_min, minf(h, h2) - pts[i].y)
		if e_min < H_CAPOT + 0.3:
			for k in range(maxi(i - 2, 0), mini(i + 3, n)):
				capot[k] = 1 if ouvr[k] == 1 else 0
		if e_max > -1.0 and e_min < 6.5:
			for k in range(maxi(i - 2, 0), mini(i + 3, n)):
				coupe[k] = 1 if ouvr[k] == 1 else 0
	l["capot"] = capot
	var pas_b: int = int(PERCEE_L / PAS)
	var i0: int = 0
	while i0 < n - 1:
		if coupe[i0] == 0:
			i0 += 1
			continue
		var i1: int = i0
		# (virage : boîte raccourcie tant que la voie s'écarte de sa corde — droite, elle dépassait du tube d'un côté)
		while i1 + 1 < n and coupe[i1 + 1] == 1 and i1 + 1 - i0 < pas_b and _fleche_corde(pts, i0, i1 + 1) < PERCEE_ECART:
			i1 += 1
		if i1 > i0:
			var a: Vector3 = pts[i0]
			var b: Vector3 = pts[i1]
			var z: Vector3 = (b - a).normalized()
			var x: Vector3 = Vector3(-z.z, 0.0, z.x).normalized()
			var y: Vector3 = z.cross(x).normalized()
			if y.y < 0.0:
				y = -y
			# (0,3 m de plus que les piédroits et la clé : la corde d'un virage ne laisse pas de liseré de sol dans le tube)
			var centre: Vector3 = (a + b) * 0.5 + y * 2.4
			percees.append([centre, Transform3D(Basis(x * 3.0, y * 2.9, z * (a.distance_to(b) * 0.5 + 0.6)), centre)])
		# (la suivante part du même point : partie du point d'après, elle laissait 0,8 m de relief en travers du tube, la
		# bande grise oblique des têtes de tunnel de Wengen — essais du 27/12/2026)
		i0 = i1 if i1 > i0 else i0 + 1


## Écart à plat (m) entre la voie et la corde de ses points i0 à i1, au milieu.
static func _fleche_corde(pts: PackedVector3Array, i0: int, i1: int) -> float:
	var m: Vector3 = pts[(i0 + i1) / 2] - (pts[i0] + pts[i1]) * 0.5
	var t: Vector3 = pts[i1] - pts[i0]
	return absf(m.x * t.z - m.z * t.x) / maxf(Vector2(t.x, t.z).length(), 0.01)


func _maj_percees(delta: float) -> void:
	_t_percees -= delta
	if percees.is_empty() or _t_percees > 0.0:
		return
	_t_percees = 0.4
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var vue: Vector3 = cam.global_position
	var proches: Array = []
	for k in range(percees.size()):
		var d2: float = (percees[k][0] as Vector3).distance_squared_to(vue)
		if d2 < PERCEE_PORTEE * PERCEE_PORTEE:
			proches.append([d2, k])
	proches.sort()
	var voulues: Array = []
	for e in proches.slice(0, PERCEES_MAX):
		voulues.append(int(e[1]))
	voulues.sort()
	if voulues == _percees_en_place:
		return
	_percees_en_place = voulues
	if voulues.is_empty():
		_relief.call("reboucher_volume", "voie_tunnel")
		return
	var boites: Array = []
	for k in voulues:
		boites.append(percees[k][1])
	_relief.call("percer_volume", "voie_tunnel", boites, false)


func _process(delta: float) -> void:
	if not _etapes.is_empty():
		_avancer_etapes(Time.get_ticks_usec() + maxi(ETAPES_US, tranche_us))
		return
	# (les édifices se posent sur le sol d'avant les percées, dans l'ordre de toujours)
	if not _edifices_poses:
		var ed: Node = get_parent().get_node_or_null("Edifices") if get_parent() != null else null
		_edifices_poses = ed == null or ed.get("pret") == true
	if _edifices_poses:
		_maj_percees(delta)
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("trains_domaine", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if not pret:
		# morceaux de voie cuits : un par image, plus derrière l'écran d'attente (tranche_us)
		var fin_pose: int = Time.get_ticks_usec() + tranche_us
		var c: Variant = null
		while true:
			c = null
			_verrou.lock()
			if not _cuits.is_empty():
				c = _cuits.pop_front()
			_verrou.unlock()
			if c == null:
				break
			_poser_morceau(c)
			if Time.get_ticks_usec() >= fin_pose:
				break
		if c == null and _tache_voie >= 0 and WorkerThreadPool.is_task_completed(_tache_voie) and _cuits.is_empty():
			WorkerThreadPool.wait_for_task_completion(_tache_voie)
			_tache_voie = -1
			for l0 in lignes:
				_piles(l0)
			pret = true
	elif not _cellules.is_empty():
		_avancer_details(delta)
	if pret:
		_chercher_passages_si_pret()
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
		# portes ouvertes en pleine voie (demande du 01/01/2027) : elles se referment avant que la ligne reparte
		if bool(l1["marche"]):
			l1["portes_voie"] = false
		var ouv: float = float(l1.get("ouv_voie", 0.0))
		ouv = move_toward(ouv, 1.0 if bool(l1.get("portes_voie", false)) and float(l1["regime"]) <= 0.0 else 0.0, dt_reel / T_PORTES_VOIE)
		l1["ouv_voie"] = ouv
		if ouv > 0.0:
			cible = 0.0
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
	maj_passages(t, dt_reel, vue)
	_maj_ecrans(delta, vue)
	for r in rames:
		var l: Dictionary = r["ligne"]
		var e: Dictionary = etat(l, t + float(r["phase"]) - float(l["retard"]))
		e["v"] = float(e["v"]) * float(l["regime"])
		if float(l.get("ouv_voie", 0.0)) > 0.0 and not en_tunnel(l, float(e["s"])):
			e["portes"] = maxf(float(e["portes"]), float(l["ouv_voie"]))
		r["etat"] = e
		if r.get("vers_debut") != e["vers_debut"]:
			r["vers_debut"] = e["vers_debut"]
			_girouette(r)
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


# --- girouette et écrans d'information voyageurs ----------------------------------------------------------------------

## Terminus vers lequel roule la rame (nom de l'arrêt du bout ; à défaut, la girouette de la description).
func terminus(r: Dictionary) -> String:
	var l: Dictionary = r["ligne"]
	var stops: Array = l["stops"]
	var nom: String = String(stops[0 if bool(r.get("vers_debut", false)) else stops.size() - 1]["nom"])
	return nom if nom != "" else String(l["desc"]["girouette"])


## Girouette des deux caisses : le terminus du sens de marche, changé au rebroussement (retour d'essai du 16/12/2026 :
## « Gornergrat en montée, Zermatt en descente »). Texte réduit pour tenir dans la largeur du bandeau.
func _girouette(r: Dictionary) -> void:
	var txt: String = terminus(r)
	for v in r["voitures"]:
		var g: Array = v["girouette"]
		if g.is_empty():
			continue
		var lb: Label3D = g[0]
		lb.text = txt
		var px: float = g[1]
		var larg: float = _largeur_texte(txt, lb.font_size) * px
		lb.pixel_size = px * minf(1.0, float(g[2]) * 0.94 / maxf(larg, 0.001))


static func _largeur_texte(txt: String, taille: int) -> float:
	return ThemeDB.fallback_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


## Passages de la rame dans son sens de marche, à partir de l'instant u de son cycle : arrêt où elle est (ou ""), et
## arrêts à venir [[nom, secondes d'ici l'arrivée], …] jusqu'au terminus (voies de garage et arrêts sans nom omis).
func passages_rame(r: Dictionary) -> Dictionary:
	var l: Dictionary = r["ligne"]
	var e: Dictionary = r["etat"]
	if e.is_empty():
		return {}
	var stops: Array = l["stops"]
	var n: int = stops.size()
	var duree: float = l["T"]
	var cycle: float = l["C"]
	var u: float = e["u"]
	var tab: Dictionary = {}
	for a in l["arrets_t"]:
		tab[int(a[2])] = [float(a[0]), float(a[1])]
	var seq: Array = []                     # [rang, arrivée, départ] (instants du cycle)
	if not bool(e["vers_debut"]):
		if u >= 2.0 * duree + TERMINUS_S:
			u -= cycle
		seq.append([0, -TERMINUS_S, 0.0])
		for k in range(1, n - 1):
			seq.append([k, tab[k][0], tab[k][1]])
		seq.append([n - 1, duree, duree + TERMINUS_S])
	else:
		var t_d: float = duree + TERMINUS_S
		seq.append([n - 1, duree, t_d])
		for k2 in range(n - 2, 0, -1):
			seq.append([k2, t_d + duree - float(tab[k2][1]), t_d + duree - float(tab[k2][0])])
		seq.append([0, t_d + duree, cycle])
	var actuel: String = ""
	var liste: Array = []
	var lent: float = maxf(float(l["regime"]), 0.05)
	for p in seq:
		var st: Dictionary = stops[int(p[0])]
		if u >= float(p[1]) - 0.5 and u <= float(p[2]) + 0.5:
			actuel = String(st["nom"])
		elif float(p[1]) > u and String(st["nom"]) != "" and not bool(st.get("garage", false)):
			liste.append([String(st["nom"]), (float(p[1]) - u) / lent])
	return {"actuel": actuel, "liste": liste, "terminus": terminus(r)}


const PORTEE_ECRANS: float = 35.0          # m : les écrans d'une rame s'allument quand la caméra en est si près
const N_LISTE: int = 3                     # lignes de la liste des arrêts suivants, défilante
var _ecrans: Array = []                    # écrans posés dans la rame la plus proche : [{noeud, rangs…}]
var _ecrans_rame: Dictionary = {}
var _t_ecrans: float = 0.0
## Annonce en cours dans la rame (sons_trains.gd, à l'approche d'un arrêt) : elle défile sur le dernier rang des écrans.
var annonce: String = ""
## (captures : la caméra du banc, qui ne reste la caméra courante qu'au moment du dessin — null : celle de la vue)
var vue_banc: Node3D = null


## Écran d'information voyageurs (retour d'essai du 16/12/2026, « à la suisse ») : direction et heure, arrêt où l'on
## est ou prochain arrêt, temps restant et heure d'arrivée, puis les arrêts suivants qui défilent avec leur heure
## d'arrivée. Heures : horloge du jeu (HeureJeu), le trajet compté en temps réel (l'horaire des trains). Texte simple,
## sans logo. Un seul jeu d'étiquettes, posé dans la rame la plus proche de la caméra (quatre écrans : deux par caisse).
func _maj_ecrans(delta: float, vue: Vector3) -> void:
	_t_ecrans -= delta
	if _t_ecrans > 0.0:
		return
	_t_ecrans = 0.5
	if vue_banc != null and is_instance_valid(vue_banc):
		vue = vue_banc.global_position
	var proche: Dictionary = {}
	var d_min: float = PORTEE_ECRANS * PORTEE_ECRANS
	for r in rames:
		if (r["etat"] as Dictionary).is_empty():
			continue
		var d2: float = point_voie(r["ligne"], float(r["etat"]["s"]), bool(r["etat"]["evite"])).distance_squared_to(vue)
		if d2 < d_min:
			d_min = d2
			proche = r
	if proche.is_empty():
		for ec in _ecrans:
			(ec["noeud"] as Node3D).visible = false
		_ecrans_rame = {}
		return
	if _ecrans.is_empty():
		for i in range(4):
			_ecrans.append(_creer_ecran())
	if proche != _ecrans_rame:
		_ecrans_rame = proche
		var i2: int = 0
		for v in proche["voitures"]:
			for xe in v["ecrans"]:
				if i2 < _ecrans.size():
					var nd: Node3D = _ecrans[i2]["noeud"]
					if nd.get_parent() != null:
						nd.get_parent().remove_child(nd)
					(v["noeud"] as Node3D).add_child(nd)
					nd.transform = xe
					nd.visible = true
				i2 += 1
	var pa: Dictionary = passages_rame(proche)
	if pa.is_empty():
		return
	var t_jeu: float = HeureJeu.unix_utc()
	var loc: float = t_jeu + float(HeureJeu.decalage_paris(t_jeu))
	var acc: float = HeureJeu.acceleration if HeureJeu.choisie else 1.0
	var liste: Array = pa["liste"]
	var lignes_txt: Array = []
	lignes_txt.append(["Direction " + String(pa["terminus"]), _hhmm(loc)])
	var suite: Array = liste
	if String(pa["actuel"]) != "":
		lignes_txt.append("Arrêt")
		lignes_txt.append(String(pa["actuel"]))
		if liste.is_empty():
			lignes_txt.append("Terminus")
		else:
			lignes_txt.append("Prochain arrêt : %s, %s" % [liste[0][0], _hhmm(loc + float(liste[0][1]) * acc)])
			suite = liste.slice(1)
	elif not liste.is_empty():
		lignes_txt.append("Prochain arrêt")
		lignes_txt.append(String(liste[0][0]))
		var mn: int = maxi(int(ceil(float(liste[0][1]) / 60.0)), 1)
		lignes_txt.append("dans %d min, arrivée %s" % [mn, _hhmm(loc + float(liste[0][1]) * acc)])
		suite = liste.slice(1)
	else:
		lignes_txt.append("")
		lignes_txt.append("")
		lignes_txt.append("")
	if annonce != "":
		lignes_txt[3] = preload("res://cimes/sons_trains.gd").defiler(annonce, Time.get_ticks_msec())
	# liste défilante : fenêtre de N_LISTE arrêts, avancée d'un rang toutes les 3 s quand ils ne tiennent pas
	var rangs: Array = []
	if suite.size() <= N_LISTE:
		rangs = suite
	else:
		var d0: int = int(Time.get_ticks_msec() / 3000) % suite.size()
		for j in range(N_LISTE):
			rangs.append(suite[(d0 + j) % suite.size()])
	for ec2 in _ecrans:
		_remplir_ecran(ec2, lignes_txt, rangs, loc, acc)


static func _hhmm(loc: float) -> String:
	var m: int = int(fposmod(loc, 86400.0) / 60.0)
	return "%02d:%02d" % [m / 60, m % 60]


## Étiquettes d'un écran : [gauche ou centre, y, hauteur des lettres (m), couleur]. Face de 0,80 × 0,36 m.
const ECRAN_RANGS: Array = [[0.152, 0.030, Color(1.0, 1.0, 1.0)], [0.108, 0.024, Color(0.62, 0.68, 0.78)],
	[0.064, 0.052, Color(1.0, 1.0, 1.0)], [0.016, 0.026, Color(0.85, 0.88, 0.94)]]
const ECRAN_X0: float = -0.37
const ECRAN_LARG: float = 0.74


func _creer_ecran() -> Dictionary:
	var nd: Node3D = Node3D.new()
	nd.name = "EcranVoyageurs"
	var lbs: Array = []
	for i in range(ECRAN_RANGS.size() + 1 + 2 * N_LISTE):
		var lb: Label3D = Label3D.new()
		lb.font_size = 48
		lb.outline_size = 0
		lb.shaded = false
		lb.double_sided = false
		lb.layers = 1 | Cabin.LAYER_VOIE
		lb.visibility_range_end = PORTEE_ECRANS + 5.0
		nd.add_child(lb)
		lbs.append(lb)
	# filet entre l'en-tête et la liste
	var filet: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(ECRAN_LARG, 0.003, 0.001)
	filet.mesh = bm
	filet.material_override = F.matiere(Color(0.45, 0.52, 0.65), 0.8, 0.0, 0.6)
	filet.position = Vector3(0.0, -0.010, 0.0005)
	nd.add_child(filet)
	return {"noeud": nd, "labels": lbs}


## Pose un texte à gauche à x0 (ou à droite contre x0 + larg si `droite`), lettres de `haut` m, réduit pour tenir dans `larg`.
static func _poser_texte(lb: Label3D, txt: String, x0: float, y: float, haut: float, larg: float, col: Color, droite: bool = false) -> void:
	lb.text = txt
	lb.modulate = col
	if txt == "":
		return
	var px: float = haut / float(lb.font_size)
	var w: float = _largeur_texte(txt, lb.font_size) * px
	if w > larg:
		px *= larg / w
		w = larg
	lb.pixel_size = px
	lb.position = Vector3((x0 + larg - w * 0.5) if droite else (x0 + w * 0.5), y, 0.0)


func _remplir_ecran(ec: Dictionary, lignes_txt: Array, rangs: Array, loc: float, acc: float) -> void:
	var lbs: Array = ec["labels"]
	var tete: Array = lignes_txt[0]
	var w_h: float = _largeur_texte(String(tete[1]), 48) * float(ECRAN_RANGS[0][1]) / 48.0
	_poser_texte(lbs[0], String(tete[0]), ECRAN_X0, ECRAN_RANGS[0][0], ECRAN_RANGS[0][1], ECRAN_LARG - w_h - 0.04, ECRAN_RANGS[0][2])
	_poser_texte(lbs[ECRAN_RANGS.size()], String(tete[1]), ECRAN_X0, ECRAN_RANGS[0][0], ECRAN_RANGS[0][1], ECRAN_LARG, ECRAN_RANGS[0][2], true)
	for i in range(1, ECRAN_RANGS.size()):
		var rg: Array = ECRAN_RANGS[i]
		_poser_texte(lbs[i], String(lignes_txt[i]), ECRAN_X0, rg[0], rg[1], ECRAN_LARG, rg[2])
	var b: int = ECRAN_RANGS.size() + 1
	for j in range(N_LISTE):
		var y: float = -0.045 - j * 0.045
		if j < rangs.size():
			_poser_texte(lbs[b + 2 * j], _hhmm(loc + float(rangs[j][1]) * acc), ECRAN_X0, y, 0.026, 0.12, Color(0.98, 0.85, 0.35))
			_poser_texte(lbs[b + 2 * j + 1], String(rangs[j][0]), ECRAN_X0 + 0.14, y, 0.026, ECRAN_LARG - 0.14, Color(1.0, 1.0, 1.0))
		else:
			_poser_texte(lbs[b + 2 * j], "", 0.0, y, 0.026, 0.1, Color.WHITE)
			_poser_texte(lbs[b + 2 * j + 1], "", 0.0, y, 0.026, 0.1, Color.WHITE)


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
			if st.get("garage", false):
				continue
			var x: Transform3D = _repere(l, float(st["s"]), false)
			var larg_q: float = float(st.get("largeur", LARGEUR_QUAI))
			var p: Vector3 = to_global(x * Vector3(float(st.get("cote", 1.0)) * (demi_l + JEU_QUAI + larg_q * 0.5),
				float(l["plancher"]) + 0.05, 0.0))
			# (quai sous le sol affiché — bout de ligne en tunnel ou hors du relief relevé : on y arriverait dans la montagne ;
			# pas de point de départ là. banc_depart --trains du 13/12/2026 : deux bouts de ligne, 4 et 40 m sous le relief)
			if _relief != null:
				var lp: Vector3 = to_local(p)
				var sol: float = float(_relief.call("hauteur_relief", lp.x, lp.z))
				if is_finite(sol) and sol > lp.y + SOUS_SOL_MAX:
					continue
				# quai sous le sol affiché de moins de SOUS_SOL_MAX (versant qui monte à côté de la voie : terminus
				# d'Émosson, 0,48 m, banc du 15/12/2026) : le piéton est posé sur ce sol, là où il atterrit de toute façon
				if is_finite(sol) and sol > lp.y:
					p = to_global(Vector3(lp.x, sol + 0.05, lp.z))
			var avant: Vector3 = -x.basis.z
			var nom: String = String(st["nom"])
			if nom == "":
				nom = "bout de ligne" if k == 0 or k == stops.size() - 1 else "arrêt"
			var bouts: Array = []
			for sens in [-1.0, 1.0]:
				var x_mi: float = float(st.get("cote", 1.0)) * (demi_l + JEU_QUAI + larg_q * 0.5)
				var s_pied: float = float(st["s"]) + sens * (float(l["demi_rame"]) + 3.0 + L_RAMPE)
				var sb: float = clampf(s_pied + sens * (_acces_quai(l, s_pied, sens, false, x_mi, larg_q * 0.5) + 1.5), 1.0, float(l["L"]) - 1.0)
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


## Pente de la voie (tangente) sous la rame, prise sur 20 m ; NAN : inconnue.
func pente_rame(r: Dictionary) -> float:
	var s: float = float((r["etat"] as Dictionary).get("s", NAN))
	if not is_finite(s):
		return NAN
	var t: Vector3 = point_voie(r["ligne"], s + 10.0, false) - point_voie(r["ligne"], s - 10.0, false)
	return t.y / maxf(Vector2(t.x, t.z).length(), 0.1)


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
const T_PORTES_VOIE: float = 2.5            # s ESTIMÉ, ouverture ou fermeture en pleine voie


## Voie couverte (tunnel, galerie) à l'abscisse s : on n'y ouvre pas les portes.
func en_tunnel(l: Dictionary, s: float) -> bool:
	var ouvr: PackedByteArray = l["ouvr"]
	var i: int = int(s / PAS)
	return i >= 0 and i < ouvr.size() and ouvr[i] == 1


func commander(l: Dictionary, nom: String, arg: Variant = null) -> void:
	match nom:
		"demarrer":
			l["marche"] = true
		"arreter":
			l["marche"] = false
		"cran":
			l["cran"] = clampi(int(arg), 0, LigneRemontee.CRANS.size() - 1)
		"portes":
			# (ligne arrêtée seulement ; sans argument : l'inverse de maintenant)
			var on: bool = bool(arg) if arg != null else not bool(l.get("portes_voie", false))
			l["portes_voie"] = on and not bool(l["marche"])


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
