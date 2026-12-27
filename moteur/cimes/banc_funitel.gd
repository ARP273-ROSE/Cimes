## Marche d'un funitel à VA-ET-VIENT (FunitelMarche) : deux trains, un par voie, qui se croisent à mi-parcours, s'arrêtent
## à quai portes ouvertes et repartent dans l'autre sens. Une ligne débrayable donnée ici est seulement contrôlée : boucle.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_funitel.gd -- --mode=normal --station=X.cimes --lignes=CLÉ,CLÉ
## Contrôles : nombre et place des véhicules, croisement au milieu, arrêts, portes fermées en marche, vitesse et
## accélération, écart constant dans un train, véhicules à leur voie, distance de deux caisses.
extends SceneTree

var _main: Node = null
var _lignes: PackedStringArray = PackedStringArray()
var _lg: LigneRemontee = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _attente: int = 0
var _ok: bool = true
var _r: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC FUNITEL : %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


func _tick() -> void:
	_f += 1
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
	if _lg == null:
		if _lignes.is_empty():
			_fin()
			return
		_lg = _main.remontees._ligne_nommee(_lignes[0])
		_lignes.remove_at(0)
		if _lg == null:
			_verif("ligne trouvée", false)
			return
		_attente = Time.get_ticks_msec()
		_debut = -1
		_main.aller_a_remontee(_lg)
	if not _lg.pret or _lg._vehicules.is_empty():
		if Time.get_ticks_msec() - _attente > 300000:
			_verif("%s construite" % _lg.nom_ligne, false)
			_lg = null
		return
	if _debut < 0:
		_debut = _f
		_r = {"arrets": 0, "vmax": 0.0, "amax": 0.0, "v": _lg.vitesse_reelle, "quai": _lg.navette() and _lg._pulse_attente > 0.0, "porte": 0.0,
			"ferme": true, "ecart": 0.0, "croise": -1.0, "dd": NAN, "mini": INF, "voie": true, "duree": 0, "pas": []}
		print("--- %s : %s, %d véhicules, %.0f m, nez à quai %.1f m, l_gare %.1f" % [_lg.nom_ligne, "va-et-vient" if _lg.navette() else "boucle",
			_lg._vehicules.size(), _lg.longueur_h(), LigneRemontee.FunitelMarche.milieu_quai(_lg) if _lg.navette() else 0.0, _lg.l_gare])
		if not _lg.navette():
			_verif("%s débrayable : cabines en boucle" % _lg.nom_ligne, _lg._vehicules.size() > 6 and _lg.nav.is_empty(), "%d" % _lg._vehicules.size())
			_lg = null
			return
		var gr: int = LigneRemontee.FunitelMarche.groupe(_lg)
		_verif("deux trains de %d" % gr, _lg._vehicules.size() == 2 * gr and _lg.places_vehicule() > 0, "%d places" % _lg.places_vehicule())
	_mesurer()


func _mesurer() -> void:
	var gr: int = LigneRemontee.FunitelMarche.groupe(_lg)
	var v: float = _lg.vitesse_reelle
	var quai: bool = _lg._pulse_attente > 0.0
	var porte: float = LigneRemontee.FunitelMarche.porte(_lg)
	_r["vmax"] = maxf(_r["vmax"], v)
	if v > 0.3 and float(_r["v"]) > 0.3:
		_r["amax"] = maxf(_r["amax"], absf(v - float(_r["v"])) * 60.0)
	_r["v"] = v
	if v > 0.001 and porte > 0.0:
		_r["ferme"] = false
	if quai:
		_r["porte"] = maxf(_r["porte"], porte)
	var pts: Array = []
	for e in _lg._vehicules:
		pts.append(_lg.point(float(e[1]))[0])
	var e0: float = LigneRemontee.FunitelMarche.ecart(_lg)
	for i in range(pts.size()):
		_r["voie"] = _r["voie"] and signf(pts[i].x) == signf(_lg._x_brin(i < gr))
		for j in range(i):
			_r["mini"] = minf(_r["mini"], Vector2(pts[i].x - pts[j].x, pts[i].z - pts[j].z).length())
		if i % gr > 0:
			_r["ecart"] = maxf(_r["ecart"], absf(pts[i].distance_to(pts[i - 1]) - e0))
	var dd: float = pts[0].z - pts[gr].z
	if not quai and not is_nan(_r["dd"]) and dd * float(_r["dd"]) < 0.0:
		_r["croise"] = -pts[0].z / _lg.longueur_h()
	_r["dd"] = dd
	if quai and not bool(_r["quai"]):
		_r["arrets"] += 1
		(_r["pas"] as Array).append("%.0f s" % ((_f - _debut) / 60.0))
		_verif("arrêt %d : trains à quai aux deux gares" % _r["arrets"], absf(absf(dd) - _lg.longueur_h()) < 2.0 * _lg.l_gare + 4.0, "écart %.1f m" % absf(dd))
	_r["quai"] = quai
	if int(_r["arrets"]) >= 3 or _f - _debut > 60 * 900:
		_verif("trois arrêts à quai", int(_r["arrets"]) >= 3, ", ".join(PackedStringArray(_r["pas"])))
		_verif("croisement au milieu", absf(float(_r["croise"]) - 0.5) < 0.03, "à %.3f de la ligne" % _r["croise"])
		_verif("portes ouvertes à quai, fermées en marche", _r["ferme"] and float(_r["porte"]) > 0.99)
		_verif("chaque train garde sa voie", _r["voie"])
		_verif("vitesse nominale atteinte, jamais dépassée", absf(float(_r["vmax"]) - _lg.vitesse) < 0.05, "%.2f sur %.2f m/s" % [_r["vmax"], _lg.vitesse])
		_verif("accélération douce", float(_r["amax"]) < 1.2, "%.2f m/s²" % _r["amax"])
		_verif("écart constant dans le train", float(_r["ecart"]) < 0.35, "au plus %.2f m" % _r["ecart"])
		_verif("caisses jamais au contact", float(_r["mini"]) > 3.3, "%.2f m d'axe en axe" % _r["mini"])
		_lg = null
