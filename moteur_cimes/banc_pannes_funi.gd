## Pannes d'un funiculaire de la famille du Funival (Funival, funiculaire souterrain, à l'air libre), UNE PAR UNE, par
## le pupitre (commande « panne »), en mode auto : chacune doit se déclencher, avoir l'effet de sa fiche (voyant, plafond
## de vitesse tenu, arrêt normal ou d'urgence, départ refusé à quai), puis se lever et la ligne reprendre sa marche à la
## vitesse de sa fiche. Une panne par trajet, déclenchée en ligne à pleine vitesse (30 s après le départ) ; celles qui ne
## bloquent que le départ, à quai. Pannes graves : arrêt, intervention, puis REMISE EN SERVICE du pupitre. Pannes à
## durée de plus de 45 s : effet observé 35 s, puis leur horloge est avancée à 3 s de la fin (dit dans la sortie).
## Une ligne « SIGNATURE » par panne (sans chiffres propres à la ligne) : à comparer d'une station à l'autre.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pannes_funi.gd -- --mode=normal --depart=domaine \
##       [--station=X.cimes] [--pannes=id,id]
## Sortie : « PANNE_FUNI … », puis BANC_PANNES_FUNI OK / ECHEC.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _lg: Funival = null
var _ex: ExploitationRemontee = null
var _etape: String = "attente"
var _debut: int = 0
var _ids: Array = []
var _seules: Array = []
var _i: int = -1
var _id: String = ""
var _d: Dictionary = {}
var _t: float = 0.0                 # depuis le déclenchement
var _t_route: float = 0.0
var _t_etape: float = 0.0
var _v0: float = 0.0
var _v_min: float = INF
var _v_fin_obs: float = 0.0
var _t_arret: float = -1.0
var _s_decl: float = 0.0
var _d_arret: float = 0.0
var _etat_vu: String = ""
var _voyant_vu: bool = false
var _refus_vu: bool = false
var _parti_trop_tot: bool = false
var _secours_vu: bool = false
var _phases: Array = []
var _levee: String = ""
var _t_levee: float = -1.0
var _avancee: bool = false
var _n: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pannes="):
			_seules = Array(a.trim_prefix("--pannes=").split(",", false))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("PANNE_FUNI %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_PANNES_FUNI %s (%d pannes passées)" % ["OK" if _ok else "ECHEC", _n])
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _v() -> float:
	return absf(_lg._v)


func _suivante() -> void:
	_i += 1
	if _i >= _ids.size():
		_fin()
		return
	_id = _ids[_i]
	_d = PannesRemontees.P[_id]
	_etape = "attendre"
	_t_etape = 0.0


func _declencher() -> void:
	_v0 = _v()
	_s_decl = _lg.s_de_d(_lg._s)
	var refus: String = _ex.commande("panne", _id)
	_verif("%s : déclenchée par le pupitre" % _id, refus == "" and _ex.pannes.size() == 1, refus)
	if refus != "":
		_suivante()
		return
	_t = 0.0
	_v_min = INF
	_t_arret = -1.0
	_etat_vu = ""
	_voyant_vu = false
	_refus_vu = false
	_parti_trop_tot = false
	_secours_vu = false
	_phases = []
	_levee = ""
	_t_levee = -1.0
	_avancee = false
	_etape = "observer"


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() > 900000:
			_verif("station chargée", false, "relief pas prêt")
			_fin()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 3600 and (_main.remontees == null or not _main.remontees.pret):
			_verif("remontées posées", false, "rien après une minute de jeu")
			_fin()
		return
	var dt: float = 1.0 / 60.0
	match _etape:
		"attente":
			for e in _main.remontees.lignes:
				if e[0] is Funival and _lg == null:
					_lg = e[0]
			if _lg == null:
				_verif("funiculaire de la famille du Funival dans la station", false)
				_fin()
				return
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_etape = "construction"
		"construction":
			if _lg.pret and _lg.roule:
				_ex = _lg.exploitation()
				_ex.hasard = false
				_ex.commande("mode", "auto")
				var toutes: Array = PannesRemontees.du_groupe(_ex.groupe)
				for id in toutes:
					if not _ex._possible(PannesRemontees.P[id]):
						print("PANNE_FUNI %s : sans objet sur cette ligne (tout souterrain), refusée par le pupitre : %s" % [id,
							_ex.commande("panne", id) != ""])
					elif PhysiquePannes.mesure_seule(id) or not _ex.phys.temps_permet(id):
						# (28/12/2026 : la mesure ou le temps qu'il fait décide, pas le bouton)
						_verif("%s : ne se commande pas" % id, _ex.commande("panne", id) != "" and _ex.pannes.is_empty())
					elif _seules.is_empty() or id in _seules:
						_ids.append(id)
				print("PANNE_FUNI ligne %s (%s), groupe %s, %.2f m/s, %.0f m le long des rails ; %d pannes au catalogue, %d à passer" % [_lg.name,
					_lg.get_script().get_global_name(), _ex.groupe, _lg.vitesse, _lg.s_de_d(_lg.longueur_h()), toutes.size(), _ids.size()])
				_suivante()
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("ligne construite", false, "pas prête après 900 s réelles")
				_fin()
		"attendre":
			_t_etape += dt
			_t_route = _t_route + dt if _lg._phase == "route" else 0.0
			var a_quai: bool = _d.get("bloque", false)
			if not _ex.pannes.is_empty() or _lg.etat != "marche":
				if _t_etape > 400.0:
					_verif("%s : ligne en marche et sans panne avant l'essai" % _id, false, "état %s, pannes %s" % [_lg.etat, str(_ex.pannes)])
					_fin()
				return
			if a_quai:
				if _lg._phase == "quai" and _lg._t_quai > 18.0 and _lg._t_quai < 30.0 and _lg.portes_ouvertes():
					_declencher()
			elif _t_route > 30.0 and _t_route < 40.0 and _v() > 0.97 * _lg.vitesse:
				_declencher()
			if _etape == "attendre" and _t_etape > 900.0:
				_verif("%s : occasion de la déclencher" % _id, false, "phase %s, v %.1f" % [_lg._phase, _v()])
				_suivante()
		"observer":
			_observer(dt)
		"reprise":
			_t_etape += dt
			var repartie: bool = _lg.etat == "marche" and (_v() > 0.9 * _lg.vitesse or (_lg._phase == "quai" and not _d.get("bloque", false)) \
				or (_d.get("bloque", false) and _lg._phase == "route"))
			if repartie and _ex.pannes.is_empty():
				var voy: Array = []
				var vv: Dictionary = _ex.voyants()
				for k in vv:
					if vv[k]:
						voy.append(k)
				_verif("%s : levée (%s) puis marche reprise" % [_id, _levee], voy.is_empty() and not _ex.hors_service() and _ex.cap() >= 0.999,
					"levée à %.0f s, reprise %.0f s plus tard, %.2f m/s (%s), voyants allumés %s" % [_t_levee, _t_etape, _v(), _lg._phase, str(voy)])
				_signature(true)
				_suivante()
			elif _t_etape > 240.0:
				_verif("%s : marche reprise après la levée" % _id, false, "état %s, phase %s, v %.2f, pannes %s, refus « %s »" % [_lg.etat, _lg._phase, _v(),
					str(_ex.pannes), _ex.refus_depart()])
				_signature(false)
				_ex.commande("depanner")
				_suivante()


func _observer(dt: float) -> void:
	_t += dt
	var v: float = _v()
	var grave: bool = String(_d["grav"]) == "grave"
	var stop: String = String(_d.get("stop", ""))
	var bloque: bool = _d.get("bloque", false)
	var cap: float = float(_d.get("cap", 1.0))
	var active: bool = false
	for p in _ex.pannes:
		if p["id"] == _id:
			active = not p["resolue"]
			if grave and not (String(p["phase"]) in _phases):
				_phases.append(String(p["phase"]))
	_v_min = minf(_v_min, v)
	if active:
		_voyant_vu = _voyant_vu or bool(_ex.voyants().get(String(_d.get("voyant", "")), false))
		if _etat_vu == "" or _lg.etat != "marche":
			_etat_vu = _lg.etat
		_refus_vu = _refus_vu or _ex.refus_depart() != ""
		_secours_vu = _secours_vu or _ex.secours
		if bloque and _lg._phase == "route":
			_parti_trop_tot = true
	if _t_arret < 0.0 and v <= 0.0 and (stop != "" or grave):
		_t_arret = _t
		_d_arret = absf(_lg.s_de_d(_lg._s) - _s_decl)
	if _t > 35.0 and _v_fin_obs == 0.0:
		_v_fin_obs = v
	# levée
	if grave:
		if "intervention" in _phases and _t > 35.0 and _levee == "":
			_levee = "REMISE EN SERVICE du pupitre"
			_t_levee = _t
			_ex.commande("remise_service")
	else:
		var duree: float = float(_d.get("duree", 0.0))
		if duree > 45.0 and _t > 35.0 and not _avancee and active:
			for p2 in _ex.pannes:
				if p2["id"] == _id:
					p2["t"] = duree - 3.0
			_avancee = true
		if not active and _levee == "":
			_levee = ("durée de %.0f s" % duree) + (", horloge avancée après 35 s" if _avancee else "") if duree > 0.0 else "agent, 40 s"
			_t_levee = _t
	if _levee != "":
		_bilan(v)
		_etape = "reprise"
		_t_etape = 0.0
	elif _t > 400.0:
		_verif("%s : levée" % _id, false, "toujours active après 400 s : %s" % str(_ex.pannes))
		_signature(false)
		_ex.commande("depanner")
		_suivante()


## Effet attendu d'après la fiche de la panne, contre ce qui a été mesuré.
func _bilan(_v_now: float) -> void:
	_n += 1
	var grave: bool = String(_d["grav"]) == "grave"
	var stop: String = String(_d.get("stop", ""))
	var bloque: bool = _d.get("bloque", false)
	var cap: float = float(_d.get("cap", 1.0))
	_verif("%s : voyant « %s » allumé" % [_id, _d.get("voyant", "")], _voyant_vu)
	if stop != "" or grave:
		var a: float = _v0 * _v0 / (2.0 * maxf(_d_arret, 0.01))
		var etat_ok: bool = _etat_vu == "urgence" if (stop == "urgence" or grave) else _etat_vu in ["arret", "arret_normal"]
		# (freinage plausible : pas plus de 3 m/s² à bord d'une rame debout, pas moins de 0,2)
		_verif("%s : arrêt %s en ligne" % [_id, "d'urgence" if (stop == "urgence" or grave) else "normal"], _t_arret > 0.0 and etat_ok and a > 0.2 and a < 3.0,
			"de %.2f m/s à l'arrêt en %.1f s sur %.1f m (%.2f m/s² en moyenne), état %s" % [_v0, _t_arret, _d_arret, a, _etat_vu])
		if grave:
			_verif("%s : départ refusé, intervention annoncée" % _id, _refus_vu and "intervention" in _phases, "phases %s" % str(_phases))
	elif bloque:
		_verif("%s : départ refusé à quai tant qu'elle est active" % _id, _refus_vu and not _parti_trop_tot, "refus vu %s, partie avant la levée %s" % [_refus_vu, _parti_trop_tot])
	elif cap < 1.0:
		var plafond: float = cap * _lg.vitesse
		_verif("%s : plafond de %.0f %% tenu sans arrêt" % [_id, cap * 100.0], _v_fin_obs <= plafond + 0.1 and _v_fin_obs > plafond - 0.6 and _v_min > 0.5,
			"de %.2f à %.2f m/s après 35 s (plafond %.2f m/s), mini %.2f" % [_v0, _v_fin_obs, plafond, _v_min])
	else:
		_verif("%s : avis, marche inchangée" % _id, _v_min > 0.75 * _v0 and _etat_vu == "marche", "de %.2f m/s, mini %.2f, état %s" % [_v0, _v_min, _etat_vu])
	_v_fin_obs = 0.0


func _signature(reprise: bool) -> void:
	print("SIGNATURE %s | %s | cap %.2f | état %s | arrêt %s | voyant %s | refus %s | levée %s | reprise %s" % [_id, _d["grav"], float(_d.get("cap", 1.0)),
		_etat_vu, "oui" if _t_arret > 0.0 else "non", "oui" if _voyant_vu else "non", "oui" if _refus_vu else "non", _levee, "oui" if reprise else "non"])
