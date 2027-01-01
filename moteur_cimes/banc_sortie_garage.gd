## Garage à rail continu (GarageRail) dans la vraie station : fermeture, rangement, puis réouverture complète, joueur sur place.
## À chaque image : aucun véhicule du rail ne saute ni ne recule ni n'entre dans le précédent ; au passage du câble au rail
## et du rail au câble, même place et même orientation ; premier entré, premier sorti ; à la fin, tous sur le câble,
## écarts mesurés ; câble jamais ralenti pour ranger ; appareil à deux marches : grande vitesse pendant le rangement,
## vitesse d'avant à la réouverture.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sortie_garage.gd -- --mode=normal --station=X.cimes --version=CLÉ --ligne=CLÉ
## `--petite` : partir de la petite marche (retour à cette marche une fois tout rangé). `--deja` : essai court, cabines posées
## au garage d'un coup, puis les 420 premières secondes de la réouverture seulement.
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _cle: String = ""
var _f: int = 0
var _lg: LigneRemontee = null
var _st: Node = null
var _r: RefCounted = null
var _phase: String = ""
var _t: float = 0.0
var _ok: bool = true
var _attente: int = 0
var _files: Dictionary = {}              # garage → [positions], image d'avant
var _au: Array = [[], []]                # contenu des garages, image d'avant
var _entres: Array = [[], []]
var _sortis: Array = [[], []]
var _pire: Dictionary = {}
var _cran: int = -1


var _vus_avant: Dictionary = {}
const DEJA: float = 420.0
var _deja: bool = "--deja" in OS.get_cmdline_user_args()
var _tout: bool = "--tout" in OS.get_cmdline_user_args()      # avec --deja : jusqu'à la dernière cabine sortie
var _f_vus: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.get_slice("=", 1)
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, ok: bool, detail: String) -> void:
	_ok = _ok and ok
	print("%s %s : %s" % ["  bon  " if ok else "  FAUX ", nom, detail])


func _max(cle: String, v: float, quoi: String = "") -> void:
	if not _pire.has(cle) or v > float(_pire[cle][0]):
		_pire[cle] = [v, quoi]


func _p(cle: String) -> float:
	return float(_pire[cle][0]) if _pire.has(cle) else 0.0


func _finir() -> void:
	print("BANC_SORTIE_GARAGE %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _aller(p: String) -> void:
	print("--- %s (après %.0f s) ; %d rangés sur %d, câble %.2f m/s" % [p, _t, _r.c.ranges(), _r.c.nombre(), _lg.vitesse_reelle])
	_phase = p
	_t = 0.0


## Place de chaque véhicule rangé qu'on voit (rails des garages), numéro → place.
func _vus() -> Dictionary:
	var d: Dictionary = {}
	for g in _r._dessins:
		if is_instance_valid(g) and not g.is_queued_for_deletion():
			d.merge(g.vus())
	return d


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne", false, "absente")
			_finir()
			return
		_st = load("res://scripts/rangement_station.gd").actif
		_main.aller_a_remontee(_lg)
		_attente = Time.get_ticks_msec()
		return
	if _phase == "" and (not _lg.pret or not _lg.is_processing()):
		if Time.get_ticks_msec() - _attente > 900000:
			_verif("ligne", false, "pas construite")
			_finir()
		return
	_t += 1.0 / 60.0
	if _phase == "":
		_r = _st.de(_lg)
		_lg.exploitation().hasard = false
		if "--petite" in OS.get_cmdline_user_args():
			_lg.regler_cran(1)
		_cran = _lg.cran
		_efforts()
		_aller("ouverte")
		return
	_suivre()
	match _phase:
		"ouverte":
			if _t > 20.0:
				_r.fermer()
				_r.c.aller(Calcul.RANGE)       # (dernière montée et vidage sautés : seul le rangement est à voir)
				_r._changer()
				if _deja:
					_r.poser_d_un_coup(true)
					_entres = _r.c.au_garage.duplicate(true)
					_au = _r.c.au_garage.duplicate(true)
				_aller("rangement")
		"rangement":
			# (câble encore en marche : il freine avant la fin, pour s'arrêter quand la dernière est rangée)
			if _t > 60.0 and _r.c.etat == Calcul.RANGE and _lg.etat == "marche":
				_max("v_rang_min", -_lg.vitesse_reelle)
			if _r.c.etat == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0 and _repos() or _t > 5400.0:
				_verif("toutes rangées", _r.c.etat == Calcul.ARRETEE and _r.c.en_ligne() == 0, "%d s, %s au garage, %s au contour, %d encore sur le câble" % [
					int(_t), _r.c.au_garage.map(func(x: Array) -> int: return x.size()), _r.c.files.map(func(x: Array) -> int: return x.size()), _r.c.en_ligne()])
				var v_v: float = _lg.vitesse_cran(2)
				if not _deja:
					_verif("câble pas ralenti pour ranger", -_p("v_rang_min") > v_v - 0.05, "%.2f m/s au plus bas, %.2f voulus" % [-_p("v_rang_min"), v_v])
				if _deja:
					_pire.clear()                  # (la pose d'un coup n'est pas un défaut du rangement)
				_bilan("rangement")
				_aller("repos")
		"repos":
			# (appareil à deux marches : on change de marche et on revient, tout rangé ; rien ne doit bouger ni disparaître)
			if _t > 2.0 and _f_vus == 0:
				_vus_avant = _vus()
				_f_vus = 1
				_lg.regler_cran(3 - _cran)
			elif _t > 4.0 and _f_vus == 1:
				_f_vus = 2
				_verif("marche changée à l'arrêt", _lg.cran != _cran, "cran %d" % _lg.cran)
				_lg.regler_cran(_cran)
			elif _f_vus > 0 and not _vus_avant.is_empty():
				var v: Dictionary = _vus()
				_max("absents", _vus_avant.keys().filter(func(i: int) -> bool: return not v.has(i)).size())
				for i in v:
					_max("bouge", (v[i] as Vector3).distance_to(_vus_avant.get(i, v[i])))
			if _t > 6.0:
				_verif("changement de marche : aucun véhicule rangé ne disparaît ni ne bouge", not _vus_avant.is_empty() and _p("absents") < 1.0 and _p("bouge") < 0.05,
					"%d vus avant, %d absents au pire, %.2f m au plus" % [_vus_avant.size(), int(_p("absents")), maxf(_p("bouge"), 0.0)])
				_st.rallumer(_lg)
				_aller("sortie")
		"sortie":
			if _t > 60.0 and _r.c.etat == Calcul.REMET:
				_max("v_sortie_min", -_lg.vitesse_reelle)
			if int(_t * 60.0) % 3600 == 0:
				print("  info  %.0f s : %d encore rangés, câble %.2f m/s, %s ; rails %s, au garage %s, au contour %s" % [_t, _r.c.ranges(), _lg.vitesse_reelle, _lg.etat,
					_r._dessins.map(func(n) -> String: return "%s %d" % [n.name, n.file.size()] if is_instance_valid(n) else "?"),
					_r.c.au_garage.map(func(x: Array) -> int: return x.size()), _r.c.files.map(func(x: Array) -> int: return x.size())])
			if _deja and not _tout and _t > DEJA:
				_verif("la sortie a commencé", (_sortis[0] as Array).size() + (_sortis[1] as Array).size() >= 5, "%s sorties" % str(_sortis.map(func(x: Array) -> int: return x.size())))
			elif _r.c.etat == Calcul.OUVERTE or _t > 5400.0:
				_verif("toutes ressorties", _r.c.etat == Calcul.OUVERTE and _r.c.ranges() == 0, "%d s, reste %d" % [int(_t), _r.c.ranges()])
			if _deja and not _tout and _t > DEJA or _r.c.etat == Calcul.OUVERTE or _t > 5400.0:
				_verif("câble à pleine vitesse", -_p("v_sortie_min") > _lg.vitesse_cran(_cran) - 0.05, "%.2f m/s au plus bas, %.2f voulus" % [-_p("v_sortie_min"), _lg.vitesse_cran(_cran)])
				_bilan("sortie")
				for g in 2:
					var n: int = (_sortis[g] as Array).size()
					_verif("premier entré, premier sorti, garage %d" % g, _sortis[g] == (_entres[g] as Array).slice(0, n) and (n > 0 or _deja and not _tout), "%d entrées, %d sorties" % [(_entres[g] as Array).size(), n])
				if _deja:
					_finir()
					return
				_aller("reprise")
		"reprise":
			if _t > 30.0:
				var ts: Array = []
				for i in _lg._vehicules.size():
					ts.append([_lg._t_de_s(float(_lg._vehicules[i][1])), i])
				ts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
				var T: float = (_lg._tab_s.size() - 1) * 0.05
				var e_min: float = INF
				var e_max: float = 0.0
				var ruptures: int = 0
				for k in ts.size():
					var e: float = fposmod(float(ts[(k + 1) % ts.size()][0]) - float(ts[k][0]), T)
					e_min = minf(e_min, e)
					e_max = maxf(e_max, e)
					ruptures += int(posmod(int(ts[(k + 1) % ts.size()][1]) - int(ts[k][1]), ts.size()) != 1)
				_verif("écarts sur le câble", e_min > 0.97 * T / ts.size() and e_max < 1.03 * T / ts.size(), "%.2f à %.2f s, juste %.2f s, %d cabines" % [e_min, e_max, T / ts.size(), ts.size()])
				print("  info  ordre des numéros : %d ruptures de suite (deux garages, deux contours)" % ruptures)
				_verif("marche d'avant", _lg.cran == _cran, "cran %d" % _lg.cran)
				_finir()


func _garages() -> Array:
	return _r._dessins.filter(func(n) -> bool: return is_instance_valid(n) and not n.is_queued_for_deletion() and n.get("places") != null)


func _repos() -> bool:
	return _garages().all(func(n: Node) -> bool: return n.file.all(func(e: Array) -> bool: return float(e[1]) == 0.0))


func _suivre() -> void:
	if Engine.get_process_frames() % 6 == 0:
		_croiser()
	for n in _garages():
		var g: int = n.g
		var l: Array = n.file.map(func(e: Array) -> float: return e[0])
		var av: Array = _files.get(g, [])
		var dn: int = l.size() - av.size()
		if absi(dn) > 1:
			_max("bloc", absi(dn), "garage %d" % g)
		else:
			for k in mini(l.size(), av.size() - (1 if dn < 0 else 0)):
				var d: float = float(l[k]) - float(av[k + (1 if dn < 0 else 0)])
				_max("pas", d, "garage %d, %d-ième" % [g, k])
				_max("recul", -d)
		for k in range(1, l.size()):
			if n.touchent(n.ici(l[k - 1]), n.ici(l[k]), n.enc, 0.0):
				_max("choc", 1.0, "garage %d, %d et %d, à %.1f et %.1f m, %s après %.1f s" % [g, k - 1, k, l[k - 1], l[k], _phase, _t])
		_files[g] = l
		# passages câble → rail → câble
		var au: Array = (_r.c.au_garage[g] as Array).duplicate()
		var a0: Array = _au[g]
		if au.size() == a0.size() + 1:
			_entres[g].append(au[-1])
			_max("entrée", _ecart(au[-1], n.ici(0.0)), "cabine %d" % int(au[-1]))
		elif au.size() == a0.size() - 1:
			var i: int = a0.filter(func(x: int) -> bool: return not x in au)[0]
			_sortis[g].append(i)
			_max("sortie", _ecart(i, n.ici(n.longueur)), "cabine %d, %.2f m sans le cap" % [i, (_lg.point(_lg._vehicules[i][1])[0] as Vector3).distance_to(n.ici(n.longueur).origin)])
		_au[g] = au


## Mètres entre une cabine de la ligne (place exacte, sans balancement) et un repère du rail ; le cap compte pour un bras de 1 m.
func _ecart(i: int, t: Transform3D) -> float:
	var s: float = _lg._vehicules[i][1]
	var q: Array = _lg.point(s)
	var h: Vector3 = (q[1] as Vector3).normalized() * _lg.sens_marche()
	return (q[0] as Vector3).distance_to(t.origin) + Vector2(h.x, h.z).normalized().distance_to(Vector2(-t.basis.z.x, -t.basis.z.z).normalized())


## Cabines vues dans chaque gare, sur le câble, au contour ou sur le rail du garage : aucune dans une autre (vu de dessus ; caisse de 1,62 m, 2,24 m aux pare-chocs, coins arrondis : 2,16 sur 1,62).
func _croiser() -> void:
	var la: Array = [[], []]
	for i in _lg._vehicules.size():
		if _r.c.cache(i):
			continue
		var s: float = _lg._vehicules[i][1]
		var z: String = _lg.zone(s)[0]
		if z != "ligne":
			var q: Array = _lg.point(s)
			var h: Vector3 = (q[1] as Vector3) * _lg.sens_marche()
			la[0 if z == "gare_aval" else 1].append([i, Transform3D(Basis.looking_at(Vector3(h.x, 0.0, h.z).normalized()), q[0])])
	for n in _garages():
		for k in mini(n.file.size(), (_r.c.au_garage[n.g] as Array).size()):
			la[n.g].append([_r.c.au_garage[n.g][k], n.ici(n.file[k][0]), n.file[k][0]])
	for g in 2:
		for a in la[g].size():
			for b in range(a + 1, la[g].size()):
				var ta: Transform3D = la[g][a][1]
				var tb: Transform3D = la[g][b][1]
				if (ta.origin - tb.origin).length_squared() < 9.0 and load("res://scripts/garage_rail.gd").touchent(ta, tb, Vector2(2.16, 1.62), 0.0):
					_n_croise += 1
					var cle: String = "%d-%d" % [la[g][a][0], la[g][b][0]]
					if not _croises.has(cle):
						_croises[cle] = 0
						if _croises.size() <= 12:
							print("  choc  gare %d, %s à %.0f s : %s et %s, à %.2f m" % [g, _phase, _t, _dire(la[g][a]), _dire(la[g][b]), ta.origin.distance_to(tb.origin)])


var _croises: Dictionary = {}
var _n_croise: int = 0


func _dire(e: Array) -> String:
	return "%d %s" % [e[0], "au garage à %.1f m" % e[2] if e.size() > 2 else ("au contour à %.1f m" if _r.c.tenu(e[0]) else "sur le câble à %.1f m") % float(_lg.zone(float(_lg._vehicules[e[0]][1]))[1])]


func _bilan(quoi: String) -> void:
	_verif("%s : aucune cabine dans une autre, contour compris" % quoi, _croises.is_empty(), "%d paires, %d images" % [_croises.size(), _n_croise])
	_croises.clear()
	_n_croise = 0
	_verif("%s : jamais plusieurs d'un coup" % quoi, not _pire.has("bloc"), str(_pire.get("bloc", "")))
	_verif("%s : pas d'une image" % quoi, _p("pas") < 0.07 and _p("recul") < 0.001, "%.3f m au plus (%s), recul %.3f m" % [_p("pas"), _pire.get("pas", [0, ""])[1], _p("recul")])
	_verif("%s : jamais l'une dans l'autre" % quoi, not _pire.has("choc"), str(_pire.get("choc", "")))
	for k in ["entrée", "sortie"]:
		if _pire.has(k):
			_verif("raccord %s" % k, _p(k) < 0.35, "%.2f m (%s)" % [_p(k), _pire[k][1]])


## Appui du câble sur chaque pylône (kN, un brin ; négatif : le câble pousse vers le haut, il faut des contre-galets).
## R = poids des deux demi-portées + T × (pente d'avant − pente d'après). T : tension du haut moins le poids du câble sur la
## dénivelée, corrigée de l'inertie (démarrage 0,3 m/s², arrêt 0,7 m/s²). Masse des cabines et tension du moteur : ESTIMÉES.
func _efforts() -> void:
	var g: float = 9.81
	var w0: float = 0.0039 * _lg.diametre_cable * _lg.diametre_cable * g
	var e: float = maxf(_lg.espacement, 8.0)
	var mv: float = _lg.masse_vehicule()
	var L: float = _lg.longueur_h()
	var xs: Array = [0.0]
	var ys: Array = [_lg.terrain(0.0) + 4.0]
	for i in _lg.pylones.size():
		xs.append(float(_lg.pylones[i]["d"]))
		ys.append(float(_lg._tetes[i]))
	xs.append(L)
	ys.append(_lg.terrain(L) + 4.0)
	print("EFFORTS câble %.0f mm, tension %.0f kN, cabine %.0f kg tous les %.0f m" % [_lg.diametre_cable, _lg.tension_h() / 1000.0, mv, e])
	for i in range(1, xs.size() - 1):
		var l1: float = float(xs[i]) - float(xs[i - 1])
		var l2: float = float(xs[i + 1]) - float(xs[i])
		var courbe: float = (float(ys[i]) - float(ys[i - 1])) / l1 - (float(ys[i + 1]) - float(ys[i])) / l2
		var r: Array = []
		for c in [[0.0, 0.0], [1.0, 0.0], [0.0, 0.3], [0.0, -0.7], [1.0, 0.3], [1.0, -0.7]]:
			var w: float = w0 + (mv + 480.0 * float(c[0])) * g / e
			var t: float = _lg.tension_h() - w * (float(ys[-1]) - float(ys[i])) - w / g * float(c[1]) * (L - float(xs[i]))
			r.append(snappedf((w * (l1 + l2) * 0.5 + t * courbe) / 1000.0, 0.1))
		print("EFFORT P%d d %.0f portées %.0f/%.0f cassure %.1f° galets %s : vide %s, chargé %s, démarrage vide %s, arrêt vide %s, démarrage chargé %s, arrêt chargé %s" % [
			i, xs[i], l1, l2, rad_to_deg(courbe), str(_lg.pylones[i - 1].get("trains", _lg.pylones[i - 1].get("galets", ""))), r[0], r[1], r[2], r[3], r[4], r[5]])
