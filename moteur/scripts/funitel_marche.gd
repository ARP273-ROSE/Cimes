extends RefCounted
## Funitel à VA-ET-VIENT : deux trains de une à trois cabines à pinces qui restent serrées, un par voie. Un seul mouvement
## de câble les mène l'un vers le haut, l'autre vers le bas ; ils se croisent au milieu, s'arrêtent à quai, les portes
## s'ouvrent, puis le câble repart DANS L'AUTRE SENS : chaque train recule par où il est venu. Ni contour, ni lanceur, ni
## rail d'ouverture. (Funitels débrayables : cabines en boucle, espacées, pinces ouvertes en gare — LigneRemontee.)
## Réglage de ligne : « pulse » : {"va_et_vient": true, "groupe": cabines par train, "ecart": m, "arret": s, "acc": m/s²}.
##
## État (LigneRemontee.nav) : u, chemin fait depuis la gare aval par le train 0 (0 à d) ; sens (+1 : le train 0 monte) ;
## d, longueur du trajet ; k, longueur du trajet du train 1 / d ; s0, abscisses de départ des deux trains sur la boucle ;
## dec, [train, décalage dans le train] de chaque véhicule ; porte (0 à 1).

const ARRET: float = 15.0              # s à quai, portes comprises (ESTIMÉ ; prolongé pour un joueur sur le quai)
const T_PORTE: float = 1.6             # s d'ouverture ou de fermeture (ESTIMÉ)
const A_MARCHE: float = 0.5            # m/s² (ESTIMÉ)
const V_APPROCHE: float = 0.12         # m/s, derniers centimètres
const DEMI_CAISSE: float = 1.50
const RETRAIT_FOND: float = 0.6        # du bout du quai à la première caisse


static func groupe(lg: LigneRemontee) -> int:
	return clampi(int(lg._pulse("groupe", 1.0)), 1, 3)


static func ecart(lg: LigneRemontee) -> float:
	return clampf(lg._pulse("ecart", 4.2), 3.4, 12.0)


## Du nez de la gare au milieu du train à quai (m) : le train au fond de la partie droite.
static func milieu_quai(lg: LigneRemontee) -> float:
	return lg.l_gare - RETRAIT_FOND - DEMI_CAISSE - (groupe(lg) - 1) * 0.5 * ecart(lg)


static func peupler(lg: LigneRemontee) -> void:
	var gr: int = groupe(lg)
	var e: float = ecart(lg)
	var q: float = milieu_quai(lg)
	var lb: float = lg.longueur_boucle
	var a: float = lg.s_gare(true, lg.longueur_zone(true) - q)
	var b: float = lg.s_gare(false, lg.longueur_zone(false) - q)
	var d: float = fposmod(lg.s_gare(false, q) - a, lb)
	var dec: Array = []
	for t in range(2):
		for j in range(gr):
			dec.append([t, (float(j) - (gr - 1) * 0.5) * e])
	lg.nav = {"u": 0.0, "sens": 1.0, "d": d, "k": fposmod(lg.s_gare(true, q) - b, lb) / maxf(d, 1.0), "s0": [a, b], "dec": dec,
		"porte": 1.0, "depart": false}
	for i in range(dec.size()):
		await lg._ajouter_vehicule(abscisse(lg, i))
		await lg._pause("véhicules")
	lg._pulse_attente = duree_arret(lg)
	lg._pulse_t_arret = 0.0


## Livrée et liaison du véhicule qui va être ajouté : une couleur par train, barres vers les voisines du même train.
static func habiller(lg: LigneRemontee, v: VehiculeRemontee) -> void:
	var i: int = lg._vehicules.size()
	if i >= (lg.nav.get("dec", []) as Array).size():
		return
	var gr: int = groupe(lg)
	if i >= gr:
		v.teinte = String(lg.reglage("livree_b", v.teinte))
	if bool((lg.reglage("pulse", {}) as Dictionary).get("lie", false)):
		var j: int = i % gr
		v.lien = Vector2(ecart(lg) * 0.5 if j < gr - 1 else 0.0, ecart(lg) * 0.5 if j > 0 else 0.0)


static func duree_arret(lg: LigneRemontee) -> float:
	return clampf(lg._pulse("arret", ARRET), 2.0 * T_PORTE + 2.0, 60.0)


static func abscisse(lg: LigneRemontee, i: int) -> float:
	var n: Dictionary = lg.nav
	var e: Array = (n["dec"] as Array)[i]
	var u: float = float(n["u"]) * (1.0 if int(e[0]) == 0 else float(n["k"]))
	return fposmod(float((n["s0"] as Array)[int(e[0])]) + u + float(e[1]), lg.longueur_boucle)


## Le véhicule i monte-t-il (à quai : montera-t-il au prochain départ) ?
static func monte(lg: LigneRemontee, i: int) -> bool:
	return (float(lg.nav.get("sens", 1.0)) > 0.0) == (train(lg, i) == 0)


static func train(lg: LigneRemontee, i: int) -> int:
	var dec: Array = lg.nav.get("dec", [])
	return int(dec[i][0]) if i < dec.size() else 0


## Avance les trains de `ds` m de câble (positif) dans le sens de marche.
static func avancer(lg: LigneRemontee, ds: float) -> void:
	var n: Dictionary = lg.nav
	n["u"] = clampf(float(n["u"]) + ds * float(n["sens"]), 0.0, float(n["d"]))
	for i in range(mini(lg._vehicules.size(), (n["dec"] as Array).size())):
		lg._vehicules[i][1] = abscisse(lg, i)


static func a_quai(lg: LigneRemontee) -> bool:
	return lg._pulse_attente > 0.0


static func _reste(lg: LigneRemontee) -> float:
	var n: Dictionary = lg.nav
	return float(n["d"]) - float(n["u"]) if float(n["sens"]) > 0.0 else float(n["u"])


## Vitesse du câble (m/s, positive) : à quai, portes et attente ; en route, accélération et freinage constants, arrêt
## exactement à quai. En manuel (pupitre), le train attend l'ordre de départ (depart_quai).
static func marche(lg: LigneRemontee, delta: float, cible: float) -> void:
	var n: Dictionary = lg.nav
	lg.vitesse_reelle = maxf(lg.vitesse_reelle, 0.0)
	if lg._pulse_attente > 0.0:
		lg.vitesse_reelle = 0.0
		lg._pulse_t_arret += delta
		var retenu: bool = lg._pulse_t_arret < LigneRemontee.ARRET_PULSE_MAX and lg._joueur_quai_pulse()
		var manuel: bool = lg._exploit != null and lg._exploit.mode == "manuel" and not bool(n["depart"])
		var fin: float = T_PORTE + 0.4
		if lg._pulse_attente > fin or not (retenu or manuel):
			lg._pulse_attente -= delta
			if lg._pulse_attente <= fin and (retenu or manuel):
				lg._pulse_attente = fin + 0.01
		n["porte"] = move_toward(float(n["porte"]), 1.0 if lg._pulse_attente > fin else 0.0, delta / T_PORTE)
		if lg._pulse_attente <= 0.0:
			if float(n["porte"]) > 0.0:
				lg._pulse_attente = 0.05
			else:
				lg._pulse_attente = 0.0
				n["depart"] = false
				lg._pulse_t_trajet = 0.0
		return
	n["porte"] = 0.0
	lg._pulse_t_trajet += delta
	var reste: float = _reste(lg)
	if reste < 0.004:
		avancer(lg, reste)
		lg.vitesse_reelle = 0.0
		n["sens"] = -float(n["sens"])
		lg._pulse_attente = duree_arret(lg)
		lg._pulse_t_arret = 0.0
		lg._pulse_duree_trajet = lg._pulse_t_trajet
		lg._pulse_t_trajet = 0.0
		return
	var a: float = lg._pulse("acc", A_MARCHE)
	var v: float = minf(cible, maxf(sqrt(2.0 * a * maxf(reste - 0.02, 0.0)), V_APPROCHE))
	lg.vitesse_reelle = move_toward(lg.vitesse_reelle, v, a * delta) if v > lg.vitesse_reelle else maxf(v, lg.vitesse_reelle - 2.0 * a * delta)
	if delta > 0.0:
		lg.vitesse_reelle = minf(lg.vitesse_reelle, maxf(reste / delta, 0.0))


## Portes du véhicule (0 fermées, 1 ouvertes) : à quai seulement, tous en même temps.
static func porte(lg: LigneRemontee) -> float:
	return float(lg.nav.get("porte", 0.0)) if a_quai(lg) or lg.nav.is_empty() else 0.0


## Le train qui est, ou qui arrivera le premier, à la gare voulue.
static func train_attendu(lg: LigneRemontee, aval: bool) -> int:
	var n: Dictionary = lg.nav
	if n.is_empty():
		return 0 if aval else 1
	# (à quai, le sens est déjà celui du départ : en gare aval se trouve le train qui va monter)
	var monte0: bool = float(n["sens"]) > 0.0
	return 0 if monte0 == (aval == a_quai(lg)) else 1


## Milieu du quai de la gare voulue (repère de la ligne, à la hauteur du câble), côté du train attendu.
static func point_quai(lg: LigneRemontee, aval: bool) -> Vector3:
	var montee: bool = train_attendu(lg, aval) == 0
	var q: float = milieu_quai(lg)
	return Vector3(lg._x_brin(montee), 0.0, q if aval else -lg.longueur_h() - q)


## Mode réseau : abscisse `s` et vitesse signée `v` du train 0 chez le pilote → notre marche, calée. Rend le facteur de
## temps à prendre.
static func recevoir(lg: LigneRemontee, s: float, v: float, a_bord: bool) -> float:
	var n: Dictionary = lg.nav
	if n.is_empty() or (n["dec"] as Array).is_empty():
		return 1.0
	var u: float = wrapf(s - float((n["s0"] as Array)[0]) - float((n["dec"] as Array)[0][1]), -lg.longueur_boucle * 0.5, lg.longueur_boucle * 0.5)
	u = clampf(u, 0.0, float(n["d"]))
	var ec: float = u - float(n["u"])
	if absf(v) > 0.05:
		if a_quai(lg):
			lg._pulse_attente = minf(lg._pulse_attente, T_PORTE)          # (parti chez le pilote : on ferme et on suit)
			n["depart"] = true
			return 1.0
		n["sens"] = signf(v)
	if absf(ec) > (30.0 if a_bord else 6.0):
		n["u"] = u
		avancer(lg, 0.0)
		return 1.0
	if absf(ec) < 0.05 or lg.vitesse_reelle < 0.3:
		return 1.0
	return clampf(1.0 + ec * float(n["sens"]) / (lg.vitesse_reelle * 6.0), 0.8, 1.25)


## Ligne d'état du joueur : à bord (véhicule i) ou au quai (i = −1). "" : rien à dire.
static func texte(lg: LigneRemontee, i: int) -> String:
	var r: float = lg.pulse_reprise()
	if i >= 0:
		if lg._pulse_attente > 0.0 and lg._exploit != null and lg._exploit.mode == "manuel":
			return "Funitel à va-et-vient : à quai, départ sur commande du pupitre"
		return "Funitel à va-et-vient : départ dans %d s" % ceili(r) if r > 0.0 else ""
	if r > 0.0:
		return ("Funitel à va-et-vient : train à quai, il attend qu'on monte — départ au plus tard dans %d s" if lg.pulse_attend_joueur()
			else "Funitel à va-et-vient : un train à quai en bas, l'autre en haut — départ dans %d s") % ceili(r)
	var n: float = lg.pulse_prochain_arret()
	return "Funitel à va-et-vient : prochain train à quai dans %d s" % ceili(n) if n >= 0.0 else ""


## Galets des pylônes proches recalés sur le câble (LigneRemontee._caler_galets, sans noyau C++ : 5 ms par pylône et par
## image). La flèche ne change que si un train est dans une portée voisine : un seul brin d'un seul pylône à la fois, et
## rien quand le câble autour de lui n'a pas bougé depuis son dernier calage.
static func caler_galets(lg: LigneRemontee) -> void:
	var n: Dictionary = lg.nav
	if n.is_empty() or lg._pyl.is_empty():
		return
	if not n.has("cales"):
		n["cales"] = {}
		n["cale_k"] = 0
	var faits: Dictionary = n["cales"]
	var ds: Array = []
	for e in lg._vehicules:
		var p: Vector3 = lg._point_cable(float(e[1]))[0]
		ds.append([-p.z, lg._cote(p)])
	var np: int = lg._pyl.size()
	lg._cales_vues.clear()
	var libre: bool = true
	for j in range(np * 2):
		var c: int = (int(n["cale_k"]) + j) % (np * 2)
		var k: int = c >> 1
		var montee: bool = c % 2 == 0
		var py: PyloneRemontee = lg._pyl[k][0]
		if py._paires[true].is_empty():
			continue
		if lg.vue_active and Vector2(py.position.x - lg.point_vue.x, py.position.z - lg.point_vue.z).length() > LigneRemontee.CALAGE_JUSQUA:
			continue
		if not faits.has(c) and not libre:
			continue
		lg._cales_vues[py] = true
		var d: float = float(lg._pyl[k][1])
		var d0: float = float(lg._pyl[k - 1][1]) if k > 0 else 0.0
		var d1: float = float(lg._pyl[k + 1][1]) if k < np - 1 else lg.longueur_h()
		var x: float = signf(lg._x_brin(montee))
		var pres: float = 0.0                    # place des véhicules des deux portées : change quand le câble bouge
		for e2 in ds:
			if float(e2[1]) == x and float(e2[0]) > minf(d0, d1) and float(e2[0]) < maxf(d0, d1):
				pres += 1000.0 + float(e2[0])
		if not libre or absf(float(faits.get(c, INF)) - pres) < 0.02:
			continue
		var y_t: float = py.position.y + py.hauteur_cable()
		py.caler(montee, func(z: float) -> float:
			var dp: float = lg._d_calage(py, d, z, montee)
			return lg.y_cable(dp, montee) - lg._fleche(dp, montee) - y_t)
		faits[c] = pres
		n["cale_k"] = c + 1
		libre = false
