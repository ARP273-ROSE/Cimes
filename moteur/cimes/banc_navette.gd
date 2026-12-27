## Funitel à VA-ET-VIENT : pupitre en manuel et sons. On ne peut pas écouter : le banc relève quelles prises jouent, quand
## et à quelle hauteur, contre la marche des trains.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_navette.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
## 1. À pied au quai, en automatique : portes, départ, marche, freinage. 2. Pupitre : train tenu à quai, départ, petite
## vitesse, arrêt en route, reprise, urgence, réarmement, retour, panne et réparation. 3. À bord : un trajet entier.
## Jamais une prise de lanceur, de pneus ou de gare débrayable.
extends SceneTree

var _main: Node = null
var _cle: String = ""
var _lg: LigneRemontee = null
var _f: int = 0
var _t0: int = 0
var _tp: float = 0.0
var _ph: String = "init"
var _ok: bool = true
var _n: int = 0
var _u: float = 0.0
var _sens: float = 1.0
var _prises: Dictionary = {}          # phase → {prise : images}
var _porte0: float = 1.0
var _vraies: Array = []               # ["ouvre"|"ferme", instant où l'ouverture commence, où la fermeture finit]
var _notes: Array = []                # [régime, hauteur du son de la gare]
var _effort: Array = [0.0, 0.0]       # part de la prise en accélération : au départ, au freinage
var _v0: float = 0.0
var _bord: Array = []                 # [régime, hauteur] à bord
var _coups: Dictionary = {}
var _coup_prec: Array = [false, false]
var _ouvre_bord: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	SonsRemontees.journaliser = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _aller(p: String) -> void:
	_ph = p
	_tp = 0.0


func _fin() -> void:
	_ph = "fini"
	print("BANC NAVETTE : %s" % ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _cmd(nom: String, arg: Variant = null) -> String:
	return _lg.exploitation().commande(nom, arg)


func _nom(so: SonsRemontees, s: AudioStream) -> String:
	for k in so._sons:
		if so._sons[k] == s:
			return String(k)
	return "?"


func _entendre(so: SonsRemontees) -> void:
	var g: String = "bord" if _ph.begins_with("bord") else "pied"
	var ici: Dictionary = _prises.get_or_add(g, {})
	var r: float = _lg.regime()
	var l: Array = []
	for k in range(so._gares.size()):
		var p: AudioStreamPlayer3D = so._gares[k][0]
		if so._gares[k][1] != _lg:
			continue
		if p.playing and p.volume_db > -50.0:
			l.append(p.stream)
			if g == "pied" and r > 0.25:
				_notes.append([r, p.pitch_scale])
		if g == "pied":
			var j: int = 0 if _lg.vitesse_reelle > _v0 else 1
			if absf(_lg.vitesse_reelle - _v0) > 0.001:
				_effort[j] = maxf(_effort[j], so._part[k])
	for e in so._cab3d:
		if (e[0] as AudioStreamPlayer3D).playing and e[1] == _lg:
			l.append((e[0] as AudioStreamPlayer3D).stream)
	if g == "bord":
		for p2 in [so._ligne, so._lanceur]:
			if p2.playing and p2.volume_db > -50.0:
				l.append(p2.stream)
		if so._ligne.playing and so._ligne.volume_db > -50.0 and r > 0.1:
			_bord.append([r, so._ligne.pitch_scale])
		var k2: int = 0
		for p3 in [so._coup3s, so._coup3s_b]:
			if p3.playing:
				l.append(p3.stream)
			if p3.playing and not _coup_prec[k2]:
				var nc: String = _nom(so, p3.stream)
				_coups[nc] = int(_coups.get(nc, 0)) + 1
			_coup_prec[k2] = p3.playing
			k2 += 1
	for s in l:
		var n: String = _nom(so, s)
		ici[n] = int(ici.get(n, 0)) + 1
	_v0 = _lg.vitesse_reelle


func _portes(so: SonsRemontees) -> void:
	var p: float = LigneRemontee.FunitelMarche.porte(_lg)
	if p > _porte0 and _porte0 <= 0.0:
		_vraies.append(["ouvre", so._t])
	if p <= 0.0 and _porte0 > 0.0:
		_vraies.append(["ferme", so._t])
	_porte0 = p


## À chaque pas : portes fermées en marche, et trains à leur place quand ils sont arrêtés.
func _tick() -> void:
	_f += 1
	if _ph == "fini":
		return
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var rd: RemonteesDomaine = _main.remontees
	if _lg == null:
		_lg = rd._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne trouvée", false)
			_fin()
			return
		_main.aller_a_remontee(_lg)
	if not _lg.pret or _lg._vehicules.is_empty() or not _lg.roule:
		if Time.get_ticks_msec() > 900000:
			_verif("ligne construite", false)
			_fin()
		return
	var so: SonsRemontees = rd.sons
	if so == null or so._sons.is_empty():
		return
	_tp += 1.0 / 60.0
	_portes(so)
	_entendre(so)
	var v: float = _lg.vitesse_reelle
	var quai: bool = LigneRemontee.FunitelMarche.a_quai(_lg)
	var porte: float = LigneRemontee.FunitelMarche.porte(_lg)
	if v > 0.01 and porte > 0.0:
		_verif("portes fermées en marche", false, "%s, v %.2f, porte %.2f" % [_ph, v, porte])
		_fin()
		return
	if _tp > 900.0:
		_verif("étape « %s » finie" % _ph, false, "v %.2f, état %s, attente %.2f, porte %.2f" % [v, _lg.etat, _lg._pulse_attente, porte])
		_fin()
		return
	match _ph:
		"init":
			_porte0 = porte
			_vraies.clear()
			SonsRemontees.journal.clear()
			_n = 0
			_aller("auto")
		"auto":
			# deux arrêts à quai, vus à pied depuis la gare aval
			if _n == 0 and not quai:
				_n = 1
			elif _n == 1 and quai:
				_n = 2
			elif _n == 2 and not quai:
				_n = 3
			elif _n == 3 and quai and porte >= 1.0:
				_bilan_portes("à pied")
				var hors: int = 0
				for e in _notes:
					if absf(float(e[1]) - clampf(float(e[0]), 0.2, 1.1)) > 0.05:
						hors += 1
				_verif("gare : la note suit la vitesse du câble", _notes.size() > 200 and hors < _notes.size() / 50, "%d relevés, %d hors" % [_notes.size(), hors])
				_verif("prise d'effort au départ et au freinage", _effort[0] > 0.5 and _effort[1] > 0.5, "%.2f / %.2f" % [_effort[0], _effort[1]])
				_cmd("mode", "manuel")
				_aller("tenu")
		"tenu":
			if _tp > 70.0:
				_verif("manuel : train tenu à quai portes ouvertes", quai and porte >= 1.0 and v == 0.0, "%.0f s" % _tp)
				_verif("manuel : on y monte encore", _lg._pulse_attente > 2.2, "attente %.2f s" % _lg._pulse_attente)
				_verif("pupitre : portes ouvertes affichées", String(_lg.exploitation().etat_pupitre(false, false)["portes"]) == "ouvertes")
				_sens = float(_lg.nav["sens"])
				_cmd("cran", 0)
				_verif("départ accepté", _cmd("demarrer") == "")
				_aller("depart")
		"depart":
			if v > 0.1:
				_verif("départ sur ordre, portes fermées d'abord", _tp < 6.0 and porte == 0.0, "%.1f s après l'ordre" % _tp)
				_verif("sens : retour par où il est venu", float(_lg.nav["sens"]) == _sens)
				_aller("petite")
		"petite":
			if _tp > 25.0:
				_verif("petite vitesse", absf(v - _lg.vitesse * LigneRemontee.CRANS[0]) < 0.05, "%.2f m/s" % v)
				_cmd("cran", 2)
				_aller("grande")
		"grande":
			if _tp > 25.0:
				_verif("grande vitesse", absf(v - _lg.vitesse) < 0.05, "%.2f m/s" % v)
				_cmd("arreter")
				_v0 = v
				_n = 0
				_aller("arret")
		"arret":
			if v <= 0.0 and _n == 0:
				_n = 1
				_u = float(_lg.nav["u"])
				_verif("arrêt en route", _lg.etat == "arret", "%.1f s pour s'arrêter, état %s" % [_tp, _lg.etat])
			if _n == 1 and _tp > 60.0:
				_verif("arrêté : trains immobiles, portes fermées", absf(float(_lg.nav["u"]) - _u) < 0.01 and porte == 0.0 and not quai)
				_verif("pupitre : portes fermées affichées", String(_lg.exploitation().etat_pupitre(false, false)["portes"]) == "fermees")
				_cmd("demarrer")
				_aller("reprise")
		"reprise":
			if _tp > 20.0:
				_verif("reprise dans le même sens", v > 1.0 and float(_lg.nav["sens"]) == _sens, "%.2f m/s" % v)
				_cmd("urgence")
				_verif("réarmement refusé en marche", _cmd("rearmer") != "")
				_n = 0
				_aller("urgence")
		"urgence":
			if v <= 0.0 and _n == 0:
				_n = 1
				_verif("arrêt d'urgence", _tp < 12.0, "%.1f s" % _tp)
			if _n == 1 and _tp > 20.0:
				_verif("portes fermées pendant l'urgence en route", porte == 0.0)
				_verif("réarmement à l'arrêt", _cmd("rearmer") == "" and _lg.etat == "arret")
				_cmd("demarrer")
				_aller("retour")
		"retour":
			if quai:
				_verif("arrivée à quai", _lg.etat == "marche", "%.0f s" % _tp)
				_aller("tenu2")
		"tenu2":
			if _tp > 40.0:
				_verif("manuel : de nouveau tenu à quai", quai and porte >= 1.0 and float(_lg.nav["sens"]) == -_sens)
				_cmd("demarrer")
				_aller("ferme")
		"ferme":
			if porte < 0.5:
				_cmd("arreter")
				_aller("rouvre")
		"rouvre":
			if _tp > 5.0:
				_verif("arrêt pendant la fermeture : portes rouvertes, train à quai", porte >= 1.0 and quai and _lg.etat == "arret", _lg.etat)
				_verif("panne de lanceur impossible ici", _cmd("panne", "pneus_lanceur") != "" and _cmd("panne", "refermeture_pince") != "")
				_verif("panne de portes possible", _cmd("panne", "portes") == "")
				_verif("départ refusé, porte en panne", _cmd("demarrer") != "")
				_cmd("depanner")
				_aller("repare")
		"repare":
			if v > 0.5:
				_verif("réparation : la ligne repart seule, en automatique", _lg.exploitation().mode == "auto" and _lg.exploitation().pannes.is_empty(), "%.0f s" % _tp)
				_aller("attente_bord")
		"attente_bord":
			if quai and porte >= 1.0:
				var i: int = 0
				for k in range(_lg._vehicules.size()):
					if _lg.zone_vehicule(k) == "gare_aval":
						i = k
				var vv: VehiculeRemontee = _lg._vehicules[i][0]
				_main.skieur.activer(vv.vers_monde(vv.place_assise(1)) + Vector3(0, 0.05, 0), 0.0)
				rd._asseoir_cabine(_lg, i, 0, "gare_aval", false)
				_verif("à bord au quai aval", not rd.a_bord.is_empty(), "cabine %d" % i)
				_vraies.clear()
				SonsRemontees.journal.clear()
				_coups.clear()
				_aller("bord")
		"bord":
			if not quai:
				_aller("bord_route")
		"bord_route":
			if rd.a_bord.is_empty():
				_verif("resté à bord en route", false)
				_fin()
			elif quai:
				_aller("bord_quai")
		"bord_quai":
			if _tp > 2.5:
				_bilan_portes("à bord")
				var ec: float = 0.0
				for e2 in _bord:
					ec = maxf(ec, float(e2[1]))
				_verif("à bord : le son de ligne suit la vitesse", _bord.size() > 200 and _bord[0][1] < ec - 0.05, "%d relevés, hauteur jusqu'à %.2f" % [_bord.size(), ec])
				var np: int = 0
				for c in _coups:
					if String(c).contains("_pyl"):
						np += int(_coups[c])
				_verif("à bord : pylônes entendus", np >= int(_lg.pylones.size() * 0.6) and np <= _lg.pylones.size(), "%d pour %d pylônes" % [np, _lg.pylones.size()])
				print("  coups à bord : %s" % str(_coups))
				for g in _prises:
					print("  prises %s : %s" % [g, str(_prises[g])])
					var fautes: Array = (_prises[g] as Dictionary).keys().filter(func(n: String) -> bool:
						return n.contains("lanceur") or n == "gare_debrayable" or n == "tcd_gare" or n.contains("_cabine_"))
					_verif("%s : ni lanceur, ni pneus, ni gare débrayable" % g, fautes.is_empty(), str(fautes))
				_fin()


## Chaque ouverture et chaque fermeture vraie a sa prise : à l'ouverture au début, à la fermeture le claquement à la fin.
func _bilan_portes(ou: String) -> void:
	var dits: Array = SonsRemontees.journal.filter(func(e: Array) -> bool: return e[2] == String(_lg.name))
	var pire: float = 0.0
	var n: int = 0
	for w in _vraies:
		var dm: float = INF
		for e in dits:
			if e[1] == w[0]:
				dm = minf(dm, absf(float(e[0]) + (SonsRemontees.T_CLAQUEMENT if w[0] == "ferme" else 0.0) - float(w[1])))
		pire = maxf(pire, dm)
		n += 1
	_verif("portes %s : une prise par mouvement, à l'heure" % ou, n >= 2 and dits.size() == n and pire < 0.12, "%d mouvements, %d prises, écart au pire %.2f s" % [n, dits.size(), pire])
