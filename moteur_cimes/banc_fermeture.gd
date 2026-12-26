## Banc de la fermeture des remontées : sur une remontée fermée (réglage `--remontees-fermees=Nom;Nom`, ou hors des
## heures d'exploitation, `--heure-jeu=…`), plus personne n'embarque ; ceux qui sont en ligne finissent leur montée.
## Le skieur est déposé à la gare aval de --ligne ; pendant --duree secondes de jeu (90), on compte les embarquements :
## TKD, chaque perche qui quitte le magasin ; autres lignes, chaque véhicule qui repart de la gare vers le haut avec
## un passager au moins (tirage de LigneRemontee.passagers). Fermée : aucun embarquement, sinon échec. Ouverte : le
## compte est écrit ; avec --attendu=ouvert, il en faut au moins un. --fermer-a=T : la remontée, ouverte, est fermée par
## réglage à T secondes ; il faut des embarquements avant, aucun après, et ceux qui montaient encore en ligne 5 s après.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_fermeture.gd -- --mode=normal --station=X.cimes
##       --ligne=CLÉ [--heure-jeu=2026-02-15T21:30] [--remontees-fermees=Nom] [--duree=90] [--attendu=ouvert] [--fermer-a=40]
extends SceneTree

const PlanPistes: GDScript = preload("res://scripts/plan_pistes_panneau.gd")

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = -1
var _attente: int = 0
var _depart_ms: int = 0
var _cle: String = ""
var _duree: float = 90.0
var _attendu: String = ""
var _lg: LigneRemontee = null
var _fermee: bool = false
var _t: float = 0.0
var _magasin: Array = []
var _pax: Dictionary = {}
var _embarques: int = 0
var _en_ligne0: int = 0
var _fermer_a: float = -1.0
var _avant: int = 0                # embarquements avant la fermeture en cours d'essai
var _en_ligne_f: int = -1          # en ligne à la fermeture, puis 5 s après
var _en_ligne_f5: int = -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--ligne="):
			_cle = v
		elif a.begins_with("--duree="):
			_duree = float(v)
		elif a.begins_with("--attendu="):
			_attendu = v
		elif a.begins_with("--fermer-a="):
			_fermer_a = float(v)
	_depart_ms = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _finir(ok: bool, detail: String) -> void:
	print("BANC_FERMETURE %s — %s" % ["OK" if ok else "ECHEC", detail])
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if ok else 1)


## Passagers qui montent en ce moment (perches montantes hors magasin, ou véhicules tirés vers le haut et chargés).
func _en_ligne() -> int:
	var n: int = 0
	for i in range(_lg._vehicules.size()):
		if _lg.famille == "perche_debrayable":
			if float(_lg._au_magasin[i]) < 0.0 and (_lg._point_cable(float(_lg._vehicules[i][1]))[1] as Vector3).z < 0.0:
				n += 1
		else:
			var e: Array = _lg._pax_veh.get(i, [])
			if not e.is_empty() and bool(e[0]):
				n += int(e[2])
	return n


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		if relief == null and Time.get_ticks_msec() - _depart_ms > 60000:
			_finir(false, "station pas chargée après une minute")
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
			_finir(false, "ligne « %s » introuvable" % _cle)
			return
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
	if not _lg.pret:
		if Time.get_ticks_msec() - _attente > 300000:
			_finir(false, "ligne « %s » pas prête après 300 s réelles" % _cle)
		return
	if _debut < 0:
		_debut = _f
	if _f < _debut + 300:
		return
	var dt: float = 1.0 / 60.0
	if _f == _debut + 300:
		_fermee = PlanPistes.remontee_fermee(_lg)
		_magasin = Array(_lg._au_magasin) if _lg.famille == "perche_debrayable" else []
		_pax = _lg._pax_veh.duplicate(true)
		_en_ligne0 = _en_ligne()
		print("FERMETURE %s « %s » (%s) : %s, heure %.2f, taux %.2f, occupation %.2f, régime %.2f, %d en ligne au début" % [_cle,
			_lg.nom_ligne, _lg.famille, "FERMÉE" if _fermee else "ouverte", OccupationRemontees.heure(),
			OccupationRemontees.taux(_lg, true), _lg.occupation(true), _lg.regime(), _en_ligne0])
		return
	_t += dt
	if _fermer_a >= 0.0 and not _fermee and _t >= _fermer_a:
		_fermee = true
		_avant = _embarques
		_embarques = 0
		_en_ligne_f = _en_ligne()
		OccupationRemontees.fermees[_lg.nom_ligne.to_lower()] = true
		print("  t %.1f s : fermeture par réglage, %d embarquement(s) avant, %d en ligne" % [_t, _avant, _en_ligne_f])
	if _en_ligne_f >= 0 and _en_ligne_f5 < 0 and _t >= _fermer_a + 5.0:
		_en_ligne_f5 = _en_ligne()
	if _lg.famille == "perche_debrayable":
		for i in range(mini(_magasin.size(), _lg._au_magasin.size())):
			if float(_magasin[i]) >= 0.0 and float(_lg._au_magasin[i]) < 0.0:
				_embarques += 1
				print("  t %.1f s : la perche %d quitte le magasin (occupation %.2f, demande du joueur %s, skieur à %.1f m du départ)" % [_t, i,
					_lg.occupation(true), str(_main.remontees.get("_perche_demandee")),
					(_main.skieur.global_position as Vector3).distance_to(_lg.global_transform * _lg.point_depart_teleski())])
			_magasin[i] = _lg._au_magasin[i]
	else:
		for i in _lg._pax_veh:
			var e: Array = _lg._pax_veh[i]
			var a: Array = _pax.get(i, [])
			if bool(e[0]) and int(e[2]) > 0 and (a.is_empty() or not bool(a[0]) or int(a[1]) != int(e[1])):
				_embarques += int(e[2])
				print("  t %.1f s : le véhicule %d repart avec %d passager(s)" % [_t, i, int(e[2])])
			_pax[i] = e.duplicate()
	if _t < _duree:
		return
	var bilan: String = "%s %s : %d embarquement(s) en %.0f s, %d en ligne au début, %d à la fin" % [_cle,
		"fermée" if _fermee else "ouverte", _embarques, _duree, _en_ligne0, _en_ligne()]
	if _fermer_a >= 0.0:
		_finir(_avant > 0 and _embarques == 0 and _en_ligne_f > 0 and _en_ligne_f5 > 0,
			bilan + " ; avant la fermeture : %d embarquement(s) ; en ligne à la fermeture %d, 5 s après %d" % [_avant, _en_ligne_f, _en_ligne_f5])
	elif _fermee:
		_finir(_embarques == 0, bilan)
	else:
		_finir(_attendu != "ouvert" or _embarques > 0, bilan)
