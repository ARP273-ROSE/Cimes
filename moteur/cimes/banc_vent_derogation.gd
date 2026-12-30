## Vent fort et « tout réparer » (ExploitationRemontee, `_t_derog_vent`) : la météo du moment déclare le vent fort
## (rafales entre le seuil de ralentissement et le seuil d'arrêt du groupe de la ligne), la ligne passe en petite vitesse ;
## la commande « depanner » du pupitre lui rend sa vitesse d'avant et elle la GARDE pendant T_DEROGATION_VENT (10 min)
## alors que le vent n'a pas baissé ; passé ce délai, le vent fort est déclaré de nouveau ; et pendant une dérogation,
## des rafales au-delà du seuil d'arrêt arrêtent toujours la ligne (tempête).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_vent_derogation.gd -- --mode=normal --meteo=beau \
##       --station=X.cimes --ligne=CLÉ
## Ligne à mouvement continu seulement (télésiège, télécabine, téléski) : un va-et-vient s'arrête à quai, sa vitesse
## tombe à zéro pendant la dérogation et le contrôle « vitesse gardée » échoue à tort (téléphérique du Sancy, 27/12/2026).
## Les rafales sont posées dans Meteo.cond par le banc (pas de relevé réel). Sortie : « VENT [OK] / [ECHEC] … » par
## contrôle, puis BANC_VENT_DEROGATION OK / ECHEC (code de sortie 1).
extends SceneTree

var _main: Node = null
var _cle: String = ""
var _f: int = 0
var _t0: int = 0
var _depart_ms: int = 0
var _attente: int = 0
var _lg: LigneRemontee = null
var _ex: ExploitationRemontee = null
var _ok: bool = true
var _etape: String = "calme"
var _t: float = 0.0                  # s de jeu dans l'étape
var _rafales: float = 4.5
var _seuils: Vector2 = Vector2(14.0, 19.0)
var _v0: float = 0.0
var _v_min: float = INF
var _t_vent: float = -1.0
var _vent_revu: float = -1.0
var _t_tempete: float = -1.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_depart_ms = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("VENT %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_VENT_DEROGATION %s" % ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _a(id: String) -> bool:
	for p in _ex.pannes:
		if String(p["id"]) == id and not p["resolue"]:
			return true
	return false


func _passer(e: String) -> void:
	_etape = e
	_t = 0.0
	_v_min = INF


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		if Time.get_ticks_msec() - _depart_ms > 60000 and (relief == null or not relief.pret):
			_verif("station chargée", false, "relief pas prêt après une minute")
			_fin()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne « %s » dans la station" % _cle, false)
			_fin()
			return
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
	if not _lg.pret:
		if Time.get_ticks_msec() - _attente > 300000:
			_verif("ligne « %s » prête" % _cle, false, "rien après 300 s réelles")
			_fin()
		return
	if _ex == null:
		_ex = _lg.exploitation()
		_ex.hasard = false
		_seuils = _ex.seuils_vent()          # (ceux de la marche choisie quand la ligne en a deux)
		Meteo.actif = true
		print("VENT ligne %s (%s, groupe %s) : seuils %.0f / %.0f m/s, dérogation %.0f s" % [_cle, _lg.famille, _ex.groupe,
			_seuils.x, _seuils.y, ExploitationRemontee.T_DEROGATION_VENT])
	# (rafales du moment, les mêmes à toute altitude : posées à chaque image, rien d'autre ne doit les changer)
	Meteo.cond.erase("etages")
	Meteo.cond["rafales"] = _rafales
	Meteo.cond["vent"] = minf(float(Meteo.cond.get("vent", 2.5)), _rafales)
	var dt: float = 1.0 / 60.0
	_t += dt
	var v: float = maxf(_lg.vitesse_reelle, 0.0)
	var fort: float = (_seuils.x + _seuils.y) * 0.5
	match _etape:
		"calme":
			if _t >= 40.0:
				_v0 = v
				_verif("par vent faible la ligne roule, sans panne", _v0 > 0.3 and _ex.pannes.is_empty(),
					"%.2f m/s, %d panne(s)" % [_v0, _ex.pannes.size()])
				if _v0 <= 0.3:
					_fin()
					return
				_rafales = fort
				_passer("vent")
		"vent":
			if _t_vent < 0.0 and _a("vent_fort"):
				_t_vent = _t
			if _t >= 60.0:
				var plafond: float = float(PannesRemontees.P["vent_fort"].get("cap", 0.5))
				_verif("rafales à %.1f m/s : vent fort déclaré par la météo" % fort, _t_vent >= 0.0 and _t_vent < 1.0,
					"après %.2f s" % _t_vent)
				_verif("petite vitesse tenue", v <= _v0 * plafond + 0.1 and v > 0.1, "%.2f m/s pour %.2f avant" % [v, _v0])
				var refus: String = _ex.commande("depanner")
				_verif("commande « depanner » acceptée, plus de panne, dérogation armée", refus == "" and _ex.pannes.is_empty()
					and _ex._t_derog_vent > ExploitationRemontee.T_DEROGATION_VENT - 1.0, "%s reste %.0f s" % [refus, _ex._t_derog_vent])
				_passer("derogation")
		"derogation":
			# (la ligne a 90 s pour reprendre sa vitesse ; ensuite elle doit la tenir jusqu'à 10 s de la fin)
			var fin: float = ExploitationRemontee.T_DEROGATION_VENT
			if _t < fin - 2.0 and _a("vent_fort") and _vent_revu < 0.0:
				_vent_revu = _t
			if _t >= 90.0 and _t <= fin - 10.0:
				_v_min = minf(_v_min, v)
			if _t >= fin - 10.0 and _t < fin - 10.0 + dt:
				_verif("vitesse d'avant gardée de 90 à %.0f s malgré les rafales à %.1f m/s" % [fin - 10.0, fort],
					_v_min >= _v0 * 0.95, "au plus bas %.2f m/s pour %.2f" % [_v_min, _v0])
				_verif("aucun vent fort redéclaré pendant la dérogation", _vent_revu < 0.0,
					"" if _vent_revu < 0.0 else "redéclaré à %.1f s" % _vent_revu)
			if _t >= fin + 5.0:
				_verif("dérogation finie : vent fort déclaré de nouveau", _a("vent_fort"), "%d panne(s)" % _ex.pannes.size())
				_ex.commande("depanner")
				_passer("avant_tempete")
		"avant_tempete":
			if _t >= 30.0:
				_verif("deuxième dérogation en cours", _ex._t_derog_vent > 0.0 and not _a("vent_fort"), "reste %.0f s" % _ex._t_derog_vent)
				_rafales = _seuils.y + 1.0
				_passer("tempete")
		"tempete":
			if _t_tempete < 0.0 and _a("tempete"):
				_t_tempete = _t
			if _t >= 90.0 or (_t_tempete >= 0.0 and v <= 0.05):
				_verif("rafales à %.1f m/s pendant la dérogation : seuil d'arrêt déclaré" % _rafales, _t_tempete >= 0.0
					and _t_tempete < 1.0, "après %.2f s" % _t_tempete)
				_verif("la tempête arrête la ligne", v <= 0.05, "%.2f m/s après %.0f s" % [v, _t])
				_fin()
