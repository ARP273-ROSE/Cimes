extends RefCounted
## RangementCalcul (chargé par preload) : rangement des véhicules d'une boucle débrayable : cœur de calcul, sans scène ni ligne (tests : banc_rangement_calcul.gd).
## Conception : docs/FERMETURE_STATION.md.
##
## Tout est compté en TEMPS DE PARCOURS à vitesse nominale (s) : une place à `t` passe en `t` au bout de t secondes de
## marche, gares comprises (LigneRemontee._tab_s). Les places du câble (dents) y sont à écart constant, et une ligne qui
## tourne au régime r avance de r·dt : la durée d'un rangement ou d'une sortie sort donc de la vitesse et de
## l'espacement réels, rien n'est minuté.
##
## Une dent libre continue de tourner sans véhicule. Un véhicule est sur une dent, dans une FILE de gare (dessiné, à
## quai ou tassé dans le contour) ou au GARAGE (caché). Leur nombre ne change jamais.
## Tronçons enchaînés : une seule boucle, du bas du premier au haut du dernier ; le garage d'une gare intermédiaire a deux
## aiguillages (à la montée et à la descente), rangs 2 et suivants de `t_aig`, `garage` et `au_garage`.

enum {OUVERTE, DERNIERE, SE_VIDE, RANGE, ARRETEE, SORT_UN, REMET}
const NOMS: Array = ["ouverte", "derniere_montee", "se_vide", "range", "arretee", "sort_un", "remet"]
const T_DERNIERE: float = 120.0         # s, annonce de la dernière montée — ESTIMÉ
const T_SEUL: float = 300.0             # s sans joueur avant de rentrer la cabine sortie seule — ESTIMÉ

var T: float = 0.0                      # durée d'un tour (s)
var pas: float = 0.0                    # écart de deux dents (s)
var t_aig: Array = [0.0, 0.0]           # aiguillage du garage, gare aval puis amont
var fente: Array = [[], []]             # places de la file de chaque gare, de la tête vers la queue
var quai: Array = [[0.0, 0.0], [0.0, 0.0]]     # [centre, demi-durée] à quai, portes ouvertes
var garage: Array = [0, 0]              # places au garage de chaque gare
var contour: Array = [0, 0]             # places du contour utilisées pour ranger (0 : pas de rangement au contour)

var garde: Array = [1, 1]               # véhicules laissés en file à chaque bout quand le garage prend le reste

var etat: int = OUVERTE
var t_etat: float = 0.0
var dents: PackedFloat64Array = PackedFloat64Array()
var sur_dent: PackedInt32Array = PackedInt32Array()       # dent → véhicule, ou −1
var files: Array = [[], []]             # véhicules en file, tête d'abord
var au_garage: Array = [[], []]
var evts: Array = []                    # [nom, véhicule] du dernier pas
var arret_demande: bool = false
var _pos: Dictionary = {}               # véhicule en file → sa place (s)
var _tenir: Dictionary = {}             # véhicule → gare où il s'arrêtera à quai
var _a_lacher: Array = [0, 0]           # têtes de file à relancer
var _reste: float = -1.0                # marche restante avant l'arrêt choisi (s)


## places : temps de parcours de chaque véhicule (dans l'ordre des numéros).
func poser(places: PackedFloat64Array, tour: float) -> void:
	T = tour
	dents = places.duplicate()
	sur_dent = PackedInt32Array(range(places.size()))
	pas = T / maxf(1.0, places.size())
	files = [[], []]
	_vider_garages()
	_pos.clear()
	_tenir.clear()
	_a_lacher = [0, 0]
	_reste = -1.0


func _vider_garages() -> void:
	au_garage = []
	for g in garage:
		au_garage.append([])


## Aiguillage par où le véhicule rangé est entré ; −1 s'il n'est pas au garage.
func aiguillage_de(i: int) -> int:
	for g in au_garage.size():
		if i in au_garage[g]:
			return g
	return -1


func places_garage() -> int:
	var n: int = 0
	for g in garage:
		n += int(g)
	return n


func nombre() -> int:
	return dents.size()


func en_ligne() -> int:
	var n: int = 0
	for i in sur_dent:
		n += int(i >= 0)
	return n


func ranges() -> int:
	return nombre() - en_ligne()


## Le véhicule est-il tenu par la gare ou le garage (le câble ne l'emmène pas) ?
func tenu(i: int) -> bool:
	return _pos.has(i) or cache(i)


func cache(i: int) -> bool:
	return aiguillage_de(i) >= 0


## Place d'un véhicule en temps de parcours ; −1 au garage.
func place(i: int) -> float:
	if _pos.has(i):
		return _pos[i]
	var k: int = sur_dent.find(i)
	return dents[k] if k >= 0 else -1.0


func range_au_contour() -> bool:
	return contour[0] + contour[1] > 0


func sait_ranger() -> bool:
	return range_au_contour() or places_garage() > 0


## Le garage prend-il tout, sauf les deux véhicules gardés à quai ?
func tout_rentre() -> bool:
	return not range_au_contour() and places_garage() >= nombre() - int(garde[0]) - int(garde[1])


# --- ordres -----------------------------------------------------------------------------------------------
func aller(e: int) -> void:
	if e == etat:
		return
	etat = e
	t_etat = 0.0
	arret_demande = false
	_reste = -1.0
	_a_lacher = [0, 0]
	if e != RANGE:
		_tenir.clear()
	if e == SORT_UN:
		for g in 2:
			_a_lacher[g] = 1 if not (files[g] as Array).is_empty() else 0
	evts.append([NOMS[e], -1])


func fermer() -> void:
	if etat == OUVERTE:
		aller(DERNIERE)
	elif etat == REMET or etat == SORT_UN:
		aller(SE_VIDE)


func rallumer() -> void:
	if etat != OUVERTE and etat != REMET:
		aller(REMET if ranges() > 0 else OUVERTE)


func sortir_un() -> void:
	if etat == ARRETEE:
		aller(SORT_UN)


# --- pas de calcul ----------------------------------------------------------------------------------------
## avance : marche du câble (s de parcours) ; dt : temps réel ; frein : marche pendant un arrêt normal demandé
## maintenant ; personne : quelqu'un en ligne ; occupes : véhicules où se trouve un joueur ; joueur : un joueur à bord
## ou sur un quai. Rend vrai quand il faut demander l'arrêt du câble.
func avancer(avance: float, dt: float, frein: float, personne: bool, occupes: Array = [], joueur: bool = false) -> bool:
	evts.clear()
	t_etat += dt
	var immobile: bool = avance <= 0.0
	if avance > 0.0 and etat != ARRETEE or avance > 0.0 and ranges() > 0:
		_tourner(avance, occupes)
	match etat:
		DERNIERE:
			if t_etat >= T_DERNIERE:
				aller(SE_VIDE)
		SE_VIDE:
			if not personne:
				aller(RANGE)
				_retenir(occupes)
		RANGE:
			if arret_demande:
				if immobile:
					aller(ARRETEE)
			elif _finir(avance, frein, personne):
				arret_demande = true
				return true
		SORT_UN:
			if joueur or personne:
				t_etat = 0.0
			elif t_etat >= T_SEUL:
				aller(SE_VIDE)
		REMET:
			if ranges() == 0:
				aller(OUVERTE)
	return false


## Un joueur resté dans sa cabine entre l'aiguillage et le quai quand le rangement commence : elle s'arrête à quai, et
## celles qui la suivent de près derrière elle, au lieu de le remmener pour un tour.
func _retenir(occupes: Array) -> void:
	if dents.is_empty() or not tout_rentre():
		return
	var inter: bool = garage.size() > 2
	for g in 2:
		var d_quai: float = fposmod(_fente(g, 0) - float(t_aig[g]), T)
		var loin: float = -1.0
		for i in occupes:
			var k: int = sur_dent.find(i)
			var d: float = fposmod(dents[k] - float(t_aig[g]), T) if k >= 0 else INF
			if (garage[g] > 0 or inter) and d < d_quai:
				loin = maxf(loin, d)
		var l: Array = []
		for k in dents.size():
			if sur_dent[k] >= 0 and fposmod(dents[k] - float(t_aig[g]), T) <= loin:
				l.append(sur_dent[k])
		if l.size() <= (fente[g] as Array).size():
			for i in l:
				_tenir[i] = g


## Faut-il demander l'arrêt maintenant ?
func _finir(avance: float, frein: float, personne: bool) -> bool:
	if personne:
		return false                    # (jamais d'arrêt avec quelqu'un en ligne)
	if en_ligne() == 0:
		return true
	if range_au_contour():
		for g in 2:
			if contour[g] > 0 and _arrivees(g, frein + avance) >= contour[g] - (files[g] as Array).size():
				return true
		return false
	if tout_rentre():
		return false
	for g in garage.size():
		if (au_garage[g] as Array).size() < garage[g]:
			return false
	# le reste demeure sur le câble : on s'arrête quand chaque gare a un véhicule à quai
	if _reste >= 0.0:
		_reste -= avance
	if _reste < 0.0:
		_reste = choisir_arret(frein)
	return _reste <= frein + avance * 0.5


## Véhicules qui auront rejoint la file de la gare g après `marche` s.
func _arrivees(g: int, marche: float) -> int:
	var d: Array = []
	for k in dents.size():
		if sur_dent[k] >= 0:
			d.append(fposmod(float(fente[g][0]) - dents[k], T))
	d.sort()
	var n: int = 0
	var p: float = pas_file(g)
	for x in d:
		if x - ((files[g] as Array).size() + n) * p <= marche:
			n += 1
		else:
			break
	return n


func pas_file(g: int) -> float:
	var f: Array = fente[g]
	return float(f[0]) - float(f[1]) if f.size() > 1 else pas


func _fente(g: int, k: int) -> float:
	var f: Array = fente[g]
	return float(f[mini(k, f.size() - 1)])


## Écart signé de a vers b (s), le plus court sur la boucle.
func _vers(a: float, b: float) -> float:
	return wrapf(b - a, -T * 0.5, T * 0.5)


func _passe(t0: float, avance: float, x: float) -> bool:
	var d: float = fposmod(x - t0, T)
	return d > 0.0 and d <= avance


## Véhicules sur le câble entre l'aiguillage de g et celui de l'autre gare, hors ceux qui vont s'arrêter.
func _troncon(g: int, sauf: int) -> int:
	var n: int = 0
	var l: float = fposmod(float(t_aig[1 - g]) - float(t_aig[g]), T)
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(dents[k] - float(t_aig[g]), T) < l:
			n += 1
	return n


## Véhicules qui manquent encore en file à la gare g.
func _manque(g: int) -> int:
	return int(garde[g]) - (files[g] as Array).size() - _tenir.values().count(g)


func _garde(g: int) -> bool:
	return not (files[g] as Array).is_empty() or g in _tenir.values()


func _tourner(avance: float, occupes: Array) -> void:
	# la file avance sur les pneus de la gare, à la vitesse des véhicules
	for g in 2:
		for r in (files[g] as Array).size():
			var j: int = files[g][r]
			var reste: float = _vers(_pos[j], _fente(g, r))
			_pos[j] = fposmod(_pos[j] + clampf(reste, 0.0, avance), T)
	for k in dents.size():
		var t0: float = dents[k]
		var t1: float = fposmod(t0 + avance, T)
		dents[k] = t1
		for g in 2:
			if sur_dent[k] >= 0 and etat == RANGE and _passe(t0, avance, float(t_aig[g])):
				_aiguiller(k, g, occupes)
			elif sur_dent[k] < 0 and etat == REMET and not (au_garage[g] as Array).is_empty() \
					and _passe(t0, avance, float(t_aig[g])):
				sur_dent[k] = (au_garage[g] as Array).pop_back()
				evts.append(["ressort", sur_dent[k]])
			if sur_dent[k] >= 0:
				_joindre(k, g, t1, avance)
			if sur_dent[k] < 0:
				_lacher(k, g, t0, avance)
		for g in range(2, garage.size()):
			if not _passe(t0, avance, float(t_aig[g])):
				continue
			if sur_dent[k] >= 0 and etat == RANGE:
				_aiguiller_inter(k, g, occupes)
			elif sur_dent[k] < 0 and etat == REMET:
				# (même garage des deux côtés de la gare : il se vide par les deux)
				var d: Array = au_garage[g] if not (au_garage[g] as Array).is_empty() else au_garage[g ^ 1]
				if not d.is_empty():
					sur_dent[k] = d.pop_back()
					evts.append(["ressort", sur_dent[k]])


## Véhicules attendus à la gare g : sur le câble entre `t` et son quai, hors ceux qui s'arrêteront ailleurs.
func _viennent(t: float, g: int, sauf: int) -> bool:
	var l: float = fposmod(_fente(g, 0) - t, T)
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(dents[k] - t, T) < l:
			return true
	return false


## Véhicules entre le dernier aiguillage intermédiaire et celui de la gare g, sans compter `sauf`.
func _apres_inter(g: int, sauf: int) -> int:
	var l: float = T
	for j in range(2, garage.size()):
		l = minf(l, fposmod(float(t_aig[g]) - float(t_aig[j]), T))
	var n: int = 0
	for k in dents.size():
		var i: int = sur_dent[k]
		if i >= 0 and i != sauf and not _tenir.has(i) and fposmod(float(t_aig[g]) - dents[k], T) < l:
			n += 1
	return n


## Garage d'une gare intermédiaire : le véhicule y entre, sauf s'il est le seul à pouvoir garder la gare où il va.
func _aiguiller_inter(k: int, g: int, occupes: Array) -> void:
	var t: float = float(t_aig[g])
	var h: int = 0 if fposmod(_fente(0, 0) - t, T) < fposmod(_fente(1, 0) - t, T) else 1
	if sur_dent[k] in occupes or (au_garage[g] as Array).size() >= garage[g]:
		return
	if tout_rentre() and not _garde(h) and not _viennent(t, h, sur_dent[k]):
		return
	_rentrer(k, g)


## Le véhicule de la dent k est à l'aiguillage de la gare g : garage, quai, ou il passe.
func _aiguiller(k: int, g: int, occupes: Array) -> void:
	if range_au_contour():
		return
	var i: int = sur_dent[k]
	var h: int = 1 - g
	if not tout_rentre():
		if i not in occupes and (au_garage[g] as Array).size() < garage[g]:
			_rentrer(k, g)
		return
	if garage.size() > 2:
		# (l'aiguillage d'avant n'envoie ici un véhicule que s'il manque : le dernier de ceux qui l'ont passé garde la gare)
		if i in occupes or _apres_inter(g, i) < _manque(g):
			_tenir[i] = g
		elif garage[g] > 0 and (_garde(h) or _viennent(float(t_aig[g]), h, i)):
			_rentrer(k, g)
		return
	var autres: int = 0
	for j in sur_dent:
		autres += int(j >= 0 and j != i and not _tenir.has(j))
	var viennent: int = _troncon(h, i) if garage[h] > 0 else autres - int(not _garde(h))
	if garage[g] == 0:
		if viennent < _manque(g):
			_tenir[i] = g
		return
	# personne n'ira garder l'autre gare après lui : il y va
	if not _garde(h) and _troncon(g, i) == 0 and (autres > 0 or _garde(g)) and i not in occupes:
		return
	# (joueur à bord : jamais au garage tant qu'il n'est pas construit ; la cabine l'attend à quai, portes ouvertes)
	if i in occupes or viennent < _manque(g):
		_tenir[i] = g
		return
	if (au_garage[g] as Array).size() < garage[g]:
		_rentrer(k, g)


func _rentrer(k: int, g: int) -> void:
	(au_garage[g] as Array).append(sur_dent[k])
	evts.append(["rentre", sur_dent[k]])
	sur_dent[k] = -1


## Un véhicule arrive derrière la file, ou à la place où il doit s'arrêter.
func _joindre(k: int, g: int, t1: float, avance: float) -> void:
	var i: int = sur_dent[k]
	var f: Array = files[g]
	var arrete: bool = _tenir.get(i, -1) == g or etat == RANGE and contour[g] > 0
	if f.is_empty() and not arrete:
		return
	var x: float = _fente(g, f.size())
	if not f.is_empty():
		var y: float = fposmod(float(_pos[f[-1]]) - pas_file(g), T)
		if _vers(x, y) < 0.0:
			x = y
	var d: float = _vers(t1, x)
	if d > 0.0 or d < -avance - pas_file(g):
		return
	# (elle ne garde que sa part : la tête repart quand la file est pleine, ou quand il ne fait que passer)
	if not arrete or contour[g] > 0 and f.size() >= int(contour[g]):
		_a_lacher[g] += 1
	f.append(i)
	_pos[i] = x
	_tenir.erase(i)
	sur_dent[k] = -1
	evts.append(["a_quai", i])


## Une dent libre passe devant la tête de la file : elle l'emmène s'il le faut.
func _lacher(k: int, g: int, t0: float, avance: float) -> void:
	var f: Array = files[g]
	if f.is_empty() or etat != REMET and _a_lacher[g] <= 0:
		return
	if not _passe(t0, avance, _fente(g, 0)) or absf(_vers(_pos[f[0]], _fente(g, 0))) > 0.05:
		return
	_a_lacher[g] = maxi(int(_a_lacher[g]) - 1, 0)
	var i: int = f.pop_front()
	_pos.erase(i)
	sur_dent[k] = i
	evts.append(["part", i])


## Marche (s, au moins `mini_`) jusqu'à la première position où chaque gare a un véhicule à quai ; à défaut, la
## meilleure pour l'embarquement du bas. −1 : aucun véhicule sur le câble.
func choisir_arret(mini_: float) -> float:
	var best: float = -1.0
	var cout: float = INF
	var ds: Array = []
	for k in dents.size():
		if sur_dent[k] >= 0:
			ds.append(dents[k])
	for a in ds:
		for u in [0.0, 0.3, -0.3, 0.6, -0.6, 0.85, -0.85]:
			var x: float = mini_ + fposmod(float(quai[0][0]) + u * float(quai[0][1]) - a - mini_, T)
			var e: float = INF
			for b in ds:
				e = minf(e, absf(_vers(b + x, quai[1][0])))
			var c: float = absf(u) * 0.01 + maxf(e / maxf(float(quai[1][1]), 0.01) - 0.85, 0.0)
			# (à qualité égale, le plus tôt)
			c += x / T * 0.1
			if c < cout:
				cout = c
				best = x
	return best


## Véhicules à quai, portes ouvertes, dans la gare g.
func a_quai(g: int) -> int:
	var n: int = (files[g] as Array).size()
	for k in dents.size():
		if sur_dent[k] >= 0 and absf(_vers(dents[k], quai[g][0])) <= float(quai[g][1]):
			n += 1
	return n


## Temps restant (s, à vitesse nominale) avant que tout soit rangé (RANGE) ou ressorti (REMET), sans compter l'arrêt.
func duree_restante() -> float:
	if etat != RANGE and etat != REMET:
		return 0.0
	var c: RefCounted = copie()
	var t: float = 0.0
	while t < 3.0 * T:
		var fini: bool = c.avancer(0.25, 0.25, 0.0, false)
		t += 0.25
		if fini or c.etat != etat:
			return t
	return -1.0


func copie() -> RefCounted:
	var c: RefCounted = get_script().new()
	for p in ["T", "pas", "etat", "t_etat", "arret_demande", "_reste"]:
		c.set(p, get(p))
	for p in ["t_aig", "fente", "quai", "garage", "contour", "dents", "sur_dent", "files", "au_garage", "garde", "_pos", "_tenir", "_a_lacher"]:
		c.set(p, get(p).duplicate(true) if not get(p) is PackedFloat64Array and not get(p) is PackedInt32Array else get(p).duplicate())
	return c


# --- d'un coup (loin de tout joueur), et réseau -----------------------------------------------------------
## Pose directement l'état final : tout sur le câble (OUVERTE) ou rangé, un véhicule à quai à chaque bout (ARRETEE).
func poser_final(ferme: bool) -> void:
	var n: int = nombre()
	var t0: float = dents[0] if n > 0 else 0.0
	files = [[], []]
	_vider_garages()
	_pos.clear()
	_tenir.clear()
	for k in n:
		dents[k] = fposmod(t0 + k * pas, T)
		sur_dent[k] = k
	aller(ARRETEE if ferme else OUVERTE)
	if not ferme:
		return
	if tout_rentre():
		var libres: Array = range(n)
		for g in 2:
			for _r in int(garde[g]):
				if not libres.is_empty():
					_mettre_en_file(libres.pop_front(), g)
		var g2: int = 0
		for i in libres:
			for _r in garage.size():
				g2 = (g2 + 1) % garage.size()
				if (au_garage[g2] as Array).size() < garage[g2]:
					break
			(au_garage[g2] as Array).append(i)
			sur_dent[sur_dent.find(i)] = -1
		return
	if range_au_contour():
		# (les plus proches de l'entrée d'abord, comme en vrai ; ceux qui restent en ligne sont hors des gares)
		for tour_ in maxi(contour[0], contour[1]):
			for g in 2:
				if tour_ < contour[g]:
					var k: int = _prochaine(g)
					if k >= 0:
						_mettre_en_file(sur_dent[k], g)
		return
	for g in garage.size():
		for _r in garage[g]:
			var k: int = _prochaine(g)
			if k >= 0:
				(au_garage[g] as Array).append(sur_dent[k])
				sur_dent[k] = -1
	var x: float = choisir_arret(0.0)
	for k in n:
		dents[k] = fposmod(dents[k] + maxf(x, 0.0), T)


func _prochaine(g: int) -> int:
	var best: int = -1
	var dm: float = INF
	for k in dents.size():
		if sur_dent[k] >= 0:
			var d: float = fposmod((float(fente[g][0]) if range_au_contour() else float(t_aig[g])) - dents[k], T)
			if d < dm:
				dm = d
				best = k
	return best


func _mettre_en_file(i: int, g: int) -> void:
	_pos[i] = _fente(g, (files[g] as Array).size())
	(files[g] as Array).append(i)
	sur_dent[sur_dent.find(i)] = -1


## Dents libres et prises, en suites, depuis la première dent après l'origine : [sa place, longueurs alternées en
## commençant par des dents prises]. Les numéros des véhicules ne sont pas les mêmes d'un joueur à l'autre.
func suites() -> Array:
	var ordre: Array = range(dents.size())
	ordre.sort_custom(func(a: int, b: int) -> bool: return dents[a] < dents[b])
	var out: Array = [dents[ordre[0]] if not ordre.is_empty() else 0.0]
	var pris: bool = true
	var n: int = 0
	for k in ordre:
		if (sur_dent[k] >= 0) != pris:
			out.append(n)
			n = 0
			pris = not pris
		n += 1
	out.append(n)
	return out


## Reprend la répartition d'un autre joueur ; faux si elle ne va pas avec cette ligne (rien n'est changé).
func reprendre(e: int, s: Array, n_files: Array) -> bool:
	var total: int = 0
	var pris: int = 0
	for j in range(1, s.size()):
		total += int(s[j])
		pris += int(s[j]) if j % 2 == 1 else 0
	if total != nombre() or total == 0 or pris + int(n_files[0]) + int(n_files[1]) > total:
		return false
	if pris + int(n_files[0]) + int(n_files[1]) < total and places_garage() == 0:
		return false
	files = [[], []]
	_vider_garages()
	_pos.clear()
	_tenir.clear()
	var i: int = 0
	var k: int = 0
	for j in range(1, s.size()):
		for _r in int(s[j]):
			dents[k] = fposmod(float(s[0]) + k * pas, T)
			sur_dent[k] = -1
			if j % 2 == 1:
				sur_dent[k] = i
				i += 1
			k += 1
	for g in 2:
		for _r in int(n_files[g]):
			_pos[i] = _fente(g, (files[g] as Array).size())
			(files[g] as Array).append(i)
			i += 1
	# (les garages dont le nombre de places est connu d'abord)
	var ordre: Array = range(garage.size()).filter(func(g: int) -> bool: return garage[g] > 0)
	ordre.sort_custom(func(a: int, b: int) -> bool: return garage[a] < garage[b])
	var r1: int = 0
	while i < total:
		while r1 < ordre.size() - 1 and (au_garage[ordre[r1]] as Array).size() >= garage[ordre[r1]]:
			r1 += 1
		var g1: int = ordre[r1]
		(au_garage[g1] as Array).append(i)
		i += 1
	if e != etat:
		aller(e)
	return true


## Contrôle (bancs) : "" si chaque véhicule est à une seule place et si aucun n'en touche un autre en gare.
func controle() -> String:
	var vus: Dictionary = {}
	for l in [Array(sur_dent).filter(func(i: int) -> bool: return i >= 0), files[0], files[1]] + au_garage:
		for i in l:
			if vus.has(i):
				return "véhicule %d en double" % i
			vus[i] = true
	if vus.size() != nombre():
		return "%d véhicules sur %d" % [vus.size(), nombre()]
	for g in 2:
		for f in files[g]:
			for k in dents.size():
				if sur_dent[k] >= 0 and absf(_vers(dents[k], _pos[f])) < pas_file(g) * 0.45:
					return "véhicules %d et %d l'un dans l'autre, gare %d" % [sur_dent[k], f, g]
	return ""
