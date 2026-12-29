## Banc de la fermeture automatique, dans une vraie station (docs/FERMETURE_STATION.md).
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_fermeture_auto.gd -- --mode=normal --meteo=beau \
##       --depart=domaine --station=X.cimes --ligne=clé [--pupitre-seul]
## Éteinte, l'heure passe sans rien fermer ; allumée la nuit, rien non plus. Allumée : préavis, fermeture à 16 h 45 avec le
## joueur assis en ligne (il arrive avant l'arrêt), joueur en haut (il rallume sa remontée et redescend dedans ou à ski),
## réouverture le matin, autre heure réglée, « tout rallumer » qui tient la nuit, réglage gardé.
## Puis le menu FERMETURE du programme PC : ses ordres, tels que StateReceiver les reçoit, et la télémesure rendue.
## Sortie : BANC_FERMETURE_AUTO OK / ECHEC (code 1).
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
const Station = preload("res://scripts/rangement_station.gd")
var _main: Node = null
var _f: int = 0
var _pret: int = 0
var _depart: int = 0
var _ok: bool = true
var _cle: String = ""
var _lg: LigneRemontee = null
var _st: Node = null
var _i: int = -1
var _pas: int = 0
var _t: float = 0.0
var _dits: Array = []
var _vu: Dictionary = {}


func _initialize() -> void:
	_depart = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	OccupationRemontees.heure_forcee = 16.0
	Station.autorise = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("AUTO %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Station.REGLAGE))
	print("BANC_FERMETURE_AUTO %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _heure(h: float) -> void:
	OccupationRemontees.heure_forcee = h


func _suite() -> void:
	_pas += 1
	_t = 0.0


func _toutes_fermees() -> bool:
	return _st.toutes().all(func(r: RefCounted) -> bool: return r.etat() == Calcul.ARRETEE)


func _aucune_fermee() -> bool:
	return not _st.fermee and _st.toutes().all(func(r: RefCounted) -> bool: return r.ouverte())


func _tick() -> void:
	_f += 1
	if Time.get_ticks_msec() - _depart > 2400000:
		_verif("durée du banc, étape %d" % _pas, false)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	_pret += 1
	if _pret < 60 or _main.remontees == null or not _main.remontees.pret:
		return
	var rd: RemonteesDomaine = _main.remontees
	if _lg == null:
		_st = Station.actif
		_lg = rd._ligne_nommee(_cle)
		_verif("éteinte par défaut", _st != null and not Station.fermeture_auto and _lg != null)
		if not _ok:
			_fin()
			return
		rd.message.connect(func(t: String) -> void: _dits.append(t))
		_main.aller_a_remontee(_lg)
		return
	if not (_lg.pret and _lg.is_processing()) and _pas < 2:
		return
	_t += 1.0 / 30.0
	var r: RefCounted = _st.de(_lg)
	if _pas == 0 and "--pupitre-seul" in OS.get_cmdline_user_args():
		_pas = 9
	match _pas:
		0:
			for l in r.lignes():
				l.exploitation().hasard = false
			_heure(16.6 if _t < 3.0 else 17.0)
			if _t > 6.0:
				_verif("éteinte : 16 h 45 passe, rien ne ferme", _aucune_fermee())
				Station.choisir_auto(true)
				_suite()
		1:
			if _t > 3.0 and not _vu.has("nuit"):
				_vu["nuit"] = true
				_verif("allumée après l'heure : rien ne ferme d'un coup", _aucune_fermee())
				_heure(16.0)
			if _t > 6.0:
				var l: LigneRemontee = r.lignes()[-1]
				for i in l._vehicules.size():
					if l.zone_vehicule(i) == "ligne" and rd._brin_montant(l, i) and l.point(float(l._vehicules[i][1]))[0].z > -0.5 * l.longueur_h():
						rd.quitter()
						rd.a_bord = [l, i, 0, true, false]
						_main.skieur.embarque = true
						_i = i
						break
				_verif("joueur assis, il monte", _i >= 0)
				_dits.clear()
				_heure(16.62)
				_suite()
		2:
			if _t > 2.0 and not _vu.has("preavis"):
				_vu["preavis"] = true
				_verif("préavis dix minutes avant", not _st.fermee and _dits.any(func(m: String) -> bool: return "16 h 45" in m or "4.45" in m), str(_dits))
				_heure(16.76)
			if _t > 4.0 and not _vu.has("ferme"):
				_vu["ferme"] = true
				_verif("16 h 45 : la station ferme", _st.fermee and _lg.etat == "marche", Calcul.NOMS[r.etat()])
			if _vu.has("ferme"):
				var b: Array = rd.vehicule_du_skieur()
				if not b.is_empty() and b[0].zone_vehicule(b[1]) == "ligne" and b[0].vitesse_reelle <= 0.0:
					_vu["bloque"] = true
				if b.is_empty() and not _vu.has("arrive"):
					_vu["arrive"] = _t
				if r.etat() == Calcul.ARRETEE and _vu.has("arrive") or _t > 2500.0:
					var haut: Vector3 = _st._haut(r)
					_verif("joueur en ligne : il arrive en haut avant l'arrêt", not _vu.has("bloque") and _vu.has("arrive") and r.etat() == Calcul.ARRETEE
						and _main.skieur.global_position.distance_to(haut) < 250.0, "descendu après %.0f s, arrêt après %.0f s, à %.0f m de la gare du haut" % [
						_vu.get("arrive", -1.0), _t, _main.skieur.global_position.distance_to(haut)])
					_suite()
		3:
			if _toutes_fermees() or _t > 1500.0:
				_verif("toute la station finit par fermer", _toutes_fermees(), "%d ouvertes, %.0f s après" % [
					_st.toutes().filter(func(q: RefCounted) -> bool: return q.etat() != Calcul.ARRETEE).size(), _t])
				# (joueur en haut, tout est fermé : il rallume sa remontée depuis la gare du haut)
				_st.rallumer(_lg)
				_suite()
		4:
			if _t > 20.0:
				_verif("joueur en haut : il rallume sa remontée, le reste demeure fermé", _lg.etat == "marche" and r.etat() in [Calcul.REMET, Calcul.OUVERTE]
					and _st.fermee and not r.refuse(_main.skieur.global_position), Calcul.NOMS[r.etat()])
				_heure(8.9)
				_suite()
		5:
			if _t > 3.0:
				_verif("le matin, tout rouvre", not _st.fermee and _st.toutes().all(func(q: RefCounted) -> bool: return q.etat() in [Calcul.OUVERTE, Calcul.REMET]))
				Station.choisir_auto(true, 18.0)
				_heure(17.0)
				_suite()
		6:
			if _t > 3.0 and not _vu.has("h17"):
				_vu["h17"] = true
				_verif("réglée à 18 h : ouverte à 17 h", not _st.fermee)
				_heure(18.05)
			if _t > 5.0:
				_verif("réglée à 18 h : ferme à 18 h", _st.fermee)
				_st.rallumer_tout()
				_heure(18.3)
				_suite()
		7:
			_heure(18.3 + _t * 0.05)
			if _t > 40.0:
				_verif("tout rallumé le soir : rien ne referme", not _st.fermee and _lg.etat == "marche")
				Station.fermeture_auto = false
				Station.heure_auto = 16.75
				var n: Node = Station.new()
				n._enter_tree()
				_verif("réglage gardé", Station.fermeture_auto and is_equal_approx(Station.heure_auto, 18.0))
				n.free()
				Station.actif = _st
				_heure(23.9)
				_suite()
		8:
			_heure(0.1)
			if _t > 2.0:
				_verif("minuit passe : rien ne change", not _st.fermee)
				_suite()
		# (sièges tous ressortis : le rangement a pu commencer avant « tout rallumer »)
		9 when _t > 3.0 and (r.etat() == Calcul.OUVERTE or _t > 900.0):
			_pupitre_pc(r)
			_fin()


func _pupitre_pc(r: RefCounted) -> void:
	var sr: Node = load("res://scripts/state_receiver.gd").new()
	sr.set("main", _main)
	sr.call("set_physics", _main.physics)
	var ex: ExploitationRemontee = _lg.exploitation()
	var mode0: String = ex.mode
	for o in [["fermer", [Calcul.DERNIERE]], ["rallumer", [Calcul.OUVERTE]], ["fermer_station", [Calcul.DERNIERE, Calcul.OUVERTE]],
			["rallumer_tout", [Calcul.OUVERTE]], ["fermer", [Calcul.DERNIERE]], ["une", [Calcul.SORT_UN]], ["rallumer", [Calcul.REMET, Calcul.OUVERTE]],
			["n'importe quoi", [Calcul.REMET, Calcul.OUVERTE]]]:
		if o[0] == "une":
			r.poser_d_un_coup(true)
		sr.call("_apply", {"remontee_cmd": [[String(_lg.name), ex.ack + 1, "rangement", o[0]]]})
		var d: Dictionary = JSON.parse_string(JSON.stringify(ex.etat_pupitre(false, false))).get("rangement", {})
		_verif("pupitre du PC : « %s »" % o[0], r.etat() in o[1] and d.get("etat") == Calcul.NOMS[r.etat()] and d.get("station") == _st.fermee
			and _st.fermee == (o[0] == "fermer_station"), str(d))
	_verif("pupitre du PC : le mode de conduite ne change pas", ex.mode == mode0, ex.mode)
	sr.free()
