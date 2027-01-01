## Remontée fermée et rangée : CÂBLE À VIDE fait tourner le câble sans ressortir un véhicule ni rouvrir ; RALLUMER rouvre.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_cable_vide.gd -- --mode=normal --station=X.cimes --ligne=clé
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _f: int = 0
var _t: float = 0.0
var _etape: int = 0
var _ok: bool = true
var _v: float = 0.0
var _sortis: int = 0
var _phase0: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(l: String, c: bool, d: String = "") -> void:
	print("%s %s — %s" % ["[OK]  " if c else "[ECHEC]", l, d])
	_ok = _ok and c


func _visibles() -> int:
	var n: int = 0
	for i in _lg._vehicules.size():
		if not _lg.rangement.tient(_lg, i) and not _lg.teleski():
			n += 1
	return n


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	_t += 1.0 / 30.0
	var st: Node = load("res://scripts/rangement_station.gd").actif
	match _etape:
		0:
			_lg = _main.remontees.call("_ligne_nommee", _cle)
			_main.aller_a_remontee(_lg)
			_etape = 1
			_t = 0.0
		1:
			if not _lg.pret or _t < 12.0:
				return
			_lg.rangement.fermer()
			_lg.rangement.poser_d_un_coup(true)
			for l in _lg.rangement.lignes():
				l.arreter()
			_etape = 2
			_t = 0.0
		2:
			if (_lg.rangement.etat() != Calcul.ARRETEE or _lg.vitesse_reelle > 0.0) and _t < 400.0:
				return
			_verif("fermée, à l'arrêt", _lg.rangement.etat() == Calcul.ARRETEE, "%d véhicules dehors sur %d" % [_visibles(), _lg._vehicules.size()])
			_sortis = _visibles()
			st.tourner_a_vide(_lg)
			_phase0 = _lg._phase_cable
			_etape = 3
			_t = 0.0
		3:
			_v = maxf(_v, _lg.vitesse_reelle)
			if _t < 90.0:
				return
			_verif("le câble tourne à vide", _v > 0.5 * _lg.vitesse and _lg.etat == "marche", "%.2f m/s" % _v)
			_verif("aucun véhicule ressorti, toujours fermée", _visibles() <= _sortis and _lg.rangement.etat() == Calcul.ARRETEE and OccupationRemontees.closes.has(String(_lg.name)), "%d dehors" % _visibles())
			st.tourner_a_vide(_lg)
			_etape = 4
			_t = 0.0
		4:
			if _lg.vitesse_reelle > 0.0 and _t < 90.0:
				return
			_verif("le câble s'arrête", _lg.vitesse_reelle <= 0.0 and _lg.rangement.etat() == Calcul.ARRETEE, "en %.0f s" % _t)
			st.tourner_a_vide(_lg)
			_etape = 5
			_t = 0.0
		5:
			if _t < 20.0:
				return
			st.rallumer(_lg)
			_etape = 6
			_t = 0.0
		6:
			if _t < 15.0:
				return
			_verif("RALLUMER la rouvre", _lg.rangement.etat() in [Calcul.REMET, Calcul.OUVERTE] and _lg.etat == "marche", Calcul.NOMS[_lg.rangement.etat()])
			print("BANC_CABLE_VIDE %s %s" % [_cle, "OK" if _ok else "ECHEC"])
			process_frame.disconnect(_tick)
			FinBanc.quitter(self, _main, 0 if _ok else 1)
