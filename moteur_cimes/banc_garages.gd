## Banc des garages de véhicules (docs/GARAGES_REMONTEES.md) : à CHAQUE image d'un rangement et d'une réouverture, tout véhicule
## visible reste visible et avance sans saut (jamais plus que sa vitesse), et deux véhicules ne se touchent pas.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_garages.gd -- --mode=normal --meteo=beau --depart=domaine \
##       --station=X.cimes --lignes=clé,clé [--cas=vide|joueur] [--suivi] [--vite]
##   --cas=deux : un second joueur (simulé, comme au salon) dans une autre cabine ; --cas=ensemble : dans la même.
##   --cas=joueur : un joueur reste dans sa cabine, qui monte (ou descend) vers la gare du garage ; ce qui lui arrive est écrit.
## Sortie : BANC_GARAGES OK / ECHEC (code 1).
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var DT: float = 1.0 / 30.0                # --images=15 : images par seconde du banc (la même valeur dans --fixed-fps)
var _main: Node = null
var _depart: int = 0
var _f: int = 0
var _pret: int = 0
var _ok: bool = true
var _cles: PackedStringArray = PackedStringArray()
var _lignes: Array = []
var _lg: LigneRemontee = null
var _st: Node = null
var _r: RefCounted = null
var _phase: String = ""
var _t: float = 0.0
var _joueur: bool = false
var _suivi: bool = false
var _avant: Dictionary = {}            # véhicule → place à l'image d'avant (repère du monde)
var _defauts: Dictionary = {}
var _i: int = -1
var _dit: float = 0.0
var _mess: Array = []
var _z0: float = 0.5                   # --depuis=0,9 : part de la montée déjà faite quand la remontée ferme
var _sk: Vector3 = Vector3.INF
var _assis_vu: bool = false


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cles = a.trim_prefix("--lignes=").split(",", false)
		if a.begins_with("--images="):
			DT = 1.0 / float(a.trim_prefix("--images="))
		if a.begins_with("--depuis="):
			_z0 = float(a.trim_prefix("--depuis="))
		_joueur = _joueur or a in ["--cas=joueur", "--cas=pied", "--cas=deux", "--cas=ensemble"]
		_suivi = _suivi or a == "--suivi"
	OccupationRemontees.heure_forcee = 11.0
	load("res://scripts/rangement_station.gd").autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("GAR %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_GARAGES %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	RemonteesDomaine.autres_joueurs = Callable()      # (le second joueur simulé s'en va avec le banc)
	RemonteesDomaine.compagnons = Callable()
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _aller(p: String) -> void:
	_phase = p
	_t = 0.0
	_defauts = {}


func _suivante() -> void:
	if _lignes.is_empty():
		_fin()
		return
	_lg = _lignes.pop_front()
	_r = null
	_avant = {}
	print("GAR ===== %s" % _lg.name)
	_main.aller_a_remontee(_lg)
	_aller("construction")


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() - _depart > 600000:
			_verif("station chargée", false)
			_fin()
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		for e in _main.remontees.lignes:
			if String(e[0].name) in _cles:
				_lignes.append(e[0])
		_verif("lignes trouvées", _lignes.size() == _cles.size() and _st != null, "%d sur %d" % [_lignes.size(), _cles.size()])
		_main.remontees.message.connect(func(t: String) -> void: _mess.append("%.0f s : %s" % [_t, t]))
		_main.remontees.pique.connect(func(e: String, _l: LigneRemontee) -> void: _mess.append("%.0f s : pique %s" % [_t, e]))
		_suivante()
		return
	_t += DT
	if _r != null:
		_continuite()
	call("_ph_" + _phase)


# --- ce qu'on voit ---------------------------------------------------------------------------------------------
## Place de chaque véhicule visible : {numéro: point}. Au garage : celle du garage dessiné, sinon rien.
func _places() -> Dictionary:
	var p: Dictionary = {}
	var c: Calcul = _r.c
	for v in c.nombre():
		if not c.cache(v):
			var o: Array = [_lg, v] if _r._ch.is_empty() else ([_r._ch[_r._obj[v][0]], _r._obj[v][1]] if not _r._obj[v].is_empty() else [])
			if not o.is_empty():
				p[v] = o[0].global_transform * (o[0].point(float(o[0]._vehicules[o[1]][1]))[0] as Vector3)
	for d in _r._dessins:
		if is_instance_valid(d) and d.has_method("vus"):
			p.merge(d.vus(), true)
	return p


var _etat: int = -1


func _continuite() -> void:
	if _r.c.etat != _etat:
		_etat = _r.c.etat
		print("GAR à %.0f s : %s" % [_t, Calcul.NOMS[_etat]])
	var ici: Dictionary = _places()
	var vmax: float = _lg.vitesse * 1.05 * DT + 0.02
	for v in _avant:
		if not ici.has(v):
			_note("véhicule disparu", "n° %d à %s, %s" % [v, _avant[v].snappedf(0.1), Calcul.NOMS[_r.c.etat]])
		elif (ici[v] as Vector3).distance_to(_avant[v]) > vmax:
			_note("saut", "n° %d de %.2f m, %s, %s" % [v, ici[v].distance_to(_avant[v]), Calcul.NOMS[_r.c.etat], "au garage" if _r.c.cache(v) else "en gare ou en ligne"])
	for v in ici:
		if not _avant.is_empty() and not _avant.has(v):
			_note("véhicule apparu", "n° %d, %s" % [v, Calcul.NOMS[_r.c.etat]])
	_avant = ici


func _note(quoi: String, detail: String) -> void:
	if not _defauts.has(quoi):
		_defauts[quoi] = [0, detail]
	_defauts[quoi][0] += 1


func _bilan() -> String:
	return "aucun défaut" if _defauts.is_empty() else ", ".join(_defauts.keys().map(func(k: String) -> String: return "%s × %d (%s)" % [k, _defauts[k][0], _defauts[k][1]]))


# --- déroulé ---------------------------------------------------------------------------------------------------
func _ph_construction() -> void:
	if not (_lg.pret and _lg.roule and _lg.is_processing()) or _t < 5.0 or _t < 200.0 and _lg.jumele() \
			and _lg.chaine().any(func(l: LigneRemontee) -> bool: return not l.pret):
		if Time.get_ticks_msec() - _depart > 2400000:
			_verif("%s construite" % _lg.name, false)
			_fin()
		return
	_r = _st.de(_lg)
	for l in _r.lignes():
		l.exploitation().hasard = false
	_r.preparer()
	var c: Calcul = _r.c
	print("GAR type %s, %d véhicules, garage %s, tour %.0f s, écart %.1f s, au quai %s m/s, aiguillages %s" % [_r.donnees.get("type"), c.nombre(), c.garage, c.T, c.pas, c.vq, c.t_aig])
	if _joueur:
		_aller("asseoir")
		return
	_st.fermer(_lg)
	_aller("fermer")


func _ph_fermer() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0:
		_verif("rangement", _defauts.is_empty(), "%.0f s ; %d au garage ; %s" % [_t, c.ranges() if c.places_garage() else 0, _bilan()])
		_aller("range")
	elif _t > 5000.0:
		_verif("rangement", false, "bloqué à %s ; %s" % [Calcul.NOMS[c.etat], _bilan()])
		_suivante()


func _ph_range() -> void:
	if _t < 60.0:
		return
	_verif("rangée depuis une minute", _defauts.is_empty(), _bilan())
	_st.rallumer(_lg)
	_aller("rouvrir")


func _ph_rouvrir() -> void:
	var c: Calcul = _r.c
	if c.etat == Calcul.OUVERTE and _t > 5.0 or _t > 5000.0:
		_verif("réouverture", c.etat == Calcul.OUVERTE and _defauts.is_empty(), "%.0f s ; %s" % [_t, _bilan()])
		_suivante()


func _ph_asseoir() -> void:
	var rd: RemonteesDomaine = _main.remontees
	var amont: bool = "amont" in _r.donnees.get("ou", [])
	for i in _lg._vehicules.size():
		var z: float = -_lg.point(float(_lg._vehicules[i][1]))[0].z / _lg.longueur_h()
		if _lg.zone_vehicule(i) == "ligne" and rd._brin_montant(_lg, i) == amont and (z > _z0 and z < _z0 + 0.1):
			rd.quitter()
			rd.a_bord = [_lg, i, 0, true, false] if amont else [_lg, i, 0, false, true]
			_main.skieur.embarque = true
			_lg._placer(i)
			_main.skieur.global_position = _lg._vehicules[i][0].global_position
			_i = i
			_second(i, amont)
			_assis_vu = false
			_sk = Vector3.INF
			_mess.clear()
			_st.fermer(_lg)
			_r.c.t_etat = 100.0
			_aller("bord")
			return


func _ph_bord() -> void:
	var c: Calcul = _r.c
	var rd: RemonteesDomaine = _main.remontees
	var b: Array = rd.vehicule_du_skieur()
	_dit -= DT
	_suivre_second()
	var ps: Vector3 = _main.skieur.global_position
	if _suivi and _dit <= 0.0:
		print("GAR rail ", _r._dessins.map(func(d) -> Array: return [d.name, d.g, d.c == c, d.is_processing(), d.can_process(), d.places.size(), d.file.size(), d.numeros.size(), d._reels, d._occupe] if is_instance_valid(d) else ["perdu"]),
			" cabine ", _lg._vehicules[_i][0].global_position, " skieur ", ps, " l ", _lg.is_processing(), " roule ", _lg.roule, " jumele ", _lg.jumele(), " numeros ", c.au_garage)
	if not _assis_vu and _t < 0.5 and _sk != Vector3.INF and ps.distance_to(_sk) > 0.6 and ps.distance_to(_lg._vehicules[_i][0].global_position) < 4.5:
		_assis_vu = true                       # (une seule fois : le jeu l'assoit à la place que le banc vient de lui donner)
		print("GAR assis par le banc à %.2f s, déplacé de %.2f m" % [_t, ps.distance_to(_sk)])
	elif _sk != Vector3.INF and ps.distance_to(_sk) > 0.6:
		_note("joueur projeté", "de %.1f m à %.1f s, %s → %s" % [ps.distance_to(_sk), _t, _sk.snappedf(0.1), ps.snappedf(0.1)])
		print("GAR projeté : ", _t, " ", _sk, " → ", ps, " à bord ", b, " assis ", rd.a_bord, " embarqué ", _main.skieur.embarque)
	_sk = ps
	if _suivi and _dit <= 0.0 and _lg.zone_vehicule(_i) != "ligne":
		_dit = 5.0
		var g: int = 0 if _lg.zone_vehicule(_i) == "gare_aval" else 1
		var x: float = c._x(g, c.place(_i)) if not c.cache(_i) else -1.0
		var autres: Array = []
		for v in c.nombre():
			if v != _i and not c.cache(v):
				var y: float = c._x(g, c.place(v))
				if not is_nan(y):
					autres.append("%d:%.1f" % [v, y])
		print("GAR suivi %5.0f s %-9s cabine %d %s x %.2f m, à bord %s, assis %s, portes %s, tenue %s, file %s, à lâcher %s, garage %s ; autres en gare %s" % [_t, Calcul.NOMS[c.etat], _i, _lg.zone_vehicule(_i), x,
			b, rd.a_bord, "fermées" if _lg.portes_fermees(_i) else "ouvertes", c._tenir, c.files, c._a_lacher, c.au_garage.map(func(q: Array) -> int: return q.size()), autres])
	if c.controle() != "":
		_note("calcul", c.controle())
	if c.etat == Calcul.ARRETEE and _lg.vitesse_reelle <= 0.0 and _t > 30.0:
		_verif("joueur resté à bord", _defauts.is_empty() and not b.is_empty() and int(b[1]) == _i, "%.0f s ; %d au garage ; second joueur : %s ; cabine %d au garage : %s ; à bord %s ; skieur à %.1f m de sa cabine ; portes %s ; %s" % [_t, c.ranges(), "aucun" if _j < 0 else "cabine %d au garage : %s" % [_j, c.cache(_j)], _i, c.cache(_i), b,
			_main.skieur.global_position.distance_to(_lg._vehicules[_i][0].global_position), "fermées" if _lg.portes_fermees(_i) else "ouvertes", _bilan()])
		print("GAR dit : ", _mess)
		_mess.clear()
		if _pied:
			_k = 0
			_route = _chemin_pied()
			if _route.is_empty():
				_verif("un passage à pied jusqu'à la porte", false)
				_suivante()
				return
			_route += [Vector2(-5.9, 36.3), Vector2(0.0, 35.4), Vector2(4.2, 33.0), Vector2(7.6, 29.0), Vector2(7.6, 27.0), Vector2(11.0, 27.0)]
			_aller("a_pied")
		else:
			_st.rallumer(_lg)
			_aller("repartir")
	elif _t > 3000.0:
		_verif("joueur resté à bord", false, "bloqué à %s ; %s" % [Calcul.NOMS[c.etat], _bilan()])
		print("GAR dit : ", _mess)
		_suivante()


var _j: int = -1                       # cabine du second joueur
var _sj: Vector3 = Vector3.INF


## Second joueur, vu comme le salon le donne (ReseauClient.autres_joueurs, compagnons_a_bord) : assis dans sa cabine.
func _second(i: int, amont: bool) -> void:
	_j = -1
	_sj = Vector3.INF
	if "--cas=ensemble" in OS.get_cmdline_user_args():
		_j = i
	elif "--cas=deux" in OS.get_cmdline_user_args():
		var zi: float = _lg.point(float(_lg._vehicules[i][1]))[0].z
		var mieux: float = INF
		for k in _lg._vehicules.size():
			var e: float = absf(_lg.point(float(_lg._vehicules[k][1]))[0].z - zi)
			if k != i and _lg.zone_vehicule(k) == "ligne" and _main.remontees._brin_montant(_lg, k) == amont and e < mieux:
				mieux = e
				_j = k
	if _j < 0:
		return
	RemonteesDomaine.autres_joueurs = func() -> Array: return [[_lg._vehicules[_j][0].global_position, String(_lg.name)]]
	RemonteesDomaine.compagnons = func(l: LigneRemontee) -> Array: return [[_j, 0.5, -0.5, 2, 9000.0]] if l == _lg else []


func _suivre_second() -> void:
	if _j < 0:
		return
	if not _avant.has(_j):                  # (_avant : ce que l'écran montre à cette image, véhicule vrai ou lot du garage)
		_note("cabine du second joueur invisible", "à %.0f s" % _t)
		return
	var p: Vector3 = _avant[_j]
	if _t > 0.5 and _sj != Vector3.INF and p.distance_to(_sj) > _lg.vitesse * 1.05 * DT + 0.05:
		_note("second joueur projeté", "de %.2f m à %.0f s" % [p.distance_to(_sj), _t])
	_sj = p


var _pied: bool = "--cas=pied" in OS.get_cmdline_user_args()
var _k: int = 0
var _route: Array = []


func _plan(p: Vector3) -> Vector2:
	var q: Vector3 = _lg.global_transform.affine_inverse() * p
	return Vector2(q.x, -q.z - _lg.longueur_h())


## Passage à pied entre les cabines rangées, de la porte de la cabine du joueur à la porte de service : parcours en largeur
## sur une grille de 25 cm, cabines élargies de 30 cm (le joueur). Dit aussi de combien de cabines on peut sortir ainsi.
func _chemin_pied() -> Array:
	const M: float = 0.25
	var g: Array = LigneRemontee.GareEnterree.fiche(_lg, false)["garage"]
	var r: Node3D = null
	for d in _r._dessins:
		if is_instance_valid(d) and "file" in d and d.file.size() > 0:
			r = d
	var n: Vector2i = Vector2i(int((g[2] - g[0]) / M), int((g[3] - g[1]) / M))
	var pris: PackedByteArray = PackedByteArray()
	pris.resize(n.x * n.y)
	var poses: Array = []
	for f in r.file:
		poses.append(r.global_transform * r.ici(f[0]))
	for y in n.y:
		for x in n.x:
			var q: Vector2 = Vector2(g[0] + (x + 0.5) * M, g[1] + (y + 0.5) * M)
			var non: bool = q.x < g[0] + 0.35 or q.x > g[2] - 0.35 or q.y < g[1] + 0.35 or q.y > g[3] - 0.35
			var m: Vector3 = _lg.global_transform * Vector3(q.x, 0.0, -q.y - _lg.longueur_h())
			for t in poses:
				if non:
					break
				var e: Vector3 = (t as Transform3D).affine_inverse() * Vector3(m.x, t.origin.y, m.z)
				non = absf(e.z) < r.enc.x * 0.5 + 0.3 and absf(e.x) < r.enc.y * 0.5 + 0.3
			pris[y * n.x + x] = 1 if non else 0
	var but: Vector2i = Vector2i(int((-5.9 - g[0]) / M), int((38.5 - g[1]) / M))
	var vers: Dictionary = {but: but}
	var file: Array = [but]
	var i: int = 0
	while i < file.size():
		var c0: Vector2i = file[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c0 + d
			if q.x >= 0 and q.y >= 0 and q.x < n.x and q.y < n.y and pris[q.y * n.x + q.x] == 0 and not vers.has(q):
				vers[q] = c0
				file.append(q)
	# (porte : la forme mobile du corps de la cabine du joueur, sortie vers le dehors)
	var mienne: Transform3D = r.global_transform * r.ici(r.file[r.numeros.find(_i)][0])
	var porte: Vector3 = Vector3.ZERO
	for cs in _lg._corps[_i][1]:
		porte += (mienne.affine_inverse() * (cs as Node3D).global_position) / float((_lg._corps[_i][1] as Array).size())
	var dehors: Vector3 = Vector3(signf(porte.x) * (r.enc.y * 0.5 + 0.45), porte.y, porte.z)
	var bons: int = 0
	var out: Array = []
	for k in poses.size():
		var o: Vector2 = _plan((poses[k] as Transform3D) * dehors)
		var c1: Vector2i = Vector2i(int((o.x - g[0]) / M), int((o.y - g[1]) / M))
		var ok: bool = vers.has(c1)
		bons += int(ok)
		if not ok:
			print("GAR sans passage : place %d, devant la porte %s" % [k, o.snappedf(0.1)])
		if ok and k == r.numeros.find(_i):
			out.append(o)
			var pas: int = 0
			while c1 != but:
				c1 = vers[c1]
				pas += 1
				if pas % 2 == 0:
					out.append(Vector2(g[0] + (c1.x + 0.5) * M, g[1] + (c1.y + 0.5) * M))
	print("GAR à pied : on peut sortir de %d cabines sur %d ; portes côté %s ; %d étapes" % [bons, poses.size(), porte.snappedf(0.01), out.size()])
	return out


## Il sort de sa cabine au garage et gagne la piste à pied, par la porte de service et la porte du vitrage.
func _ph_a_pied() -> void:
	var sk: Node3D = _main.skieur
	var o: Vector2 = _plan(sk.global_position)
	if _k >= _route.size():
		sk.entree = Vector2.ZERO
		_verif("sorti à pied jusqu'à la piste", _defauts.is_empty(), "%.0f s ; %s" % [_t, _bilan()])
		_suivante()
		return
	var v: Vector2 = _route[_k] - o
	if v.length() < 0.45:
		_k += 1
		return
	var w: Vector3 = _lg.global_transform.basis * Vector3(v.x, 0.0, -v.y).normalized()
	sk.cam_yaw = atan2(-w.x, -w.z)
	sk.entree = Vector2(0, 0.8)
	if _t > 240.0:
		_verif("sorti à pied jusqu'à la piste", false, "arrêté en %s vers l'étape %d (%s), hauteur %.2f m ; %s" % [o.snappedf(0.01), _k, _route[_k],
			sk.global_position.y - (_lg.global_transform * Vector3(0, _lg.terrain(_lg.longueur_h()), 0)).y, _bilan()])
		_suivante()


## Il rallume depuis sa cabine garée : elle ressort à son rang et redescend avec lui.
func _ph_repartir() -> void:
	var rd: RemonteesDomaine = _main.remontees
	var b: Array = rd.vehicule_du_skieur()
	_suivre_second()
	var ps: Vector3 = _main.skieur.global_position
	if ps.distance_to(_lg._vehicules[_i][0].global_position) > 4.0:
		_note("joueur séparé de sa cabine", "%.1f m à %.0f s" % [ps.distance_to(_lg._vehicules[_i][0].global_position), _t])
	if _lg.zone_vehicule(_i) == "ligne" or _t > 1500.0:
		_verif("reparti dans sa cabine", _t < 1500.0 and _defauts.is_empty() and not rd.a_bord.is_empty() and int(rd.a_bord[1]) == _i, "%.0f s ; assis %s ; %s" % [_t, rd.a_bord, _bilan()])
		print("GAR dit : ", _mess)
		_suivante()
