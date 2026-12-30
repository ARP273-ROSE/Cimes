## Fermeture par le vrai chemin du joueur : bouton FERMETURE, puis FERMER LA STATION (--cas=station) ou FERMER CETTE REMONTÉE
## (--cas=seule), le joueur près de la gare, puis loin d'elle (à une autre remontée). Les véhicules doivent finir rangés.
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_fermeture_boutons.gd -- --mode=normal --meteo=beau
##       --depart=domaine --station=X.cimes --version=clé --ligne=clé --cas=station|seule
extends SceneTree

const Calcul = preload("res://scripts/rangement_calcul.gd")
var _main: Node = null
var _lg: LigneRemontee = null
var _st: Node = null
var _cle: String = ""
var _cas: String = "seule"
var _f: int = 0
var _pret: int = 0
var _phase: String = "pres_construit"
var _t: float = 0.0
var _dit: float = 0.0
var _t_premier: float = -1.0
var _ok: bool = true
var _t0: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		if a.begins_with("--cas="):
			_cas = a.trim_prefix("--cas=")
	OccupationRemontees.heure_forcee = 11.0
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(l: String, c: bool, d: String = "") -> void:
	print("BOUTONS %s %s — %s" % ["[OK]  " if c else "[ECHEC]", l, d])
	_ok = _ok and c


func _fin() -> void:
	print("BANC_FERMETURE_BOUTONS %s" % ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _presser(texte: String) -> bool:
	for b in _main.find_children("*", "Button", true, false):
		if String((b as Button).text).replace("\n", " ") == texte and not (b as Button).disabled:
			(b as Button).pressed.emit()
			return true
	return false


func _fermer() -> void:
	_verif("bouton FERMETURE", _presser("FERMETURE"))
	var quoi: String = "FERMER LA STATION" if _cas == "station" else "FERMER CETTE REMONTÉE"
	if _phase.begins_with("loin") and _cas == "seule":
		# (de loin, le panneau commande la remontée voisine : la nôtre se ferme avant de partir)
		_st.fermer(_lg)
	else:
		_verif("bouton " + quoi, _presser(quoi))
	_presser("REVENIR AU JEU")
	_t = 0.0
	_dit = 0.0
	_t_premier = -1.0


func _tick() -> void:
	_f += 1
	if Time.get_ticks_msec() - _t0 > 5000000:
		_verif("durée", false, _phase)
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
	if _st == null:
		_st = load("res://scripts/rangement_station.gd").actif
		_lg = _main.remontees._ligne_nommee(_cle)
		_verif("ligne et fonction présentes", _st != null and _lg != null)
		if not _ok:
			_fin()
			return
		_main.aller_a_remontee(_lg)
	_t += 1.0 / 30.0
	var r: RefCounted = _st.de(_lg)
	var c: RefCounted = r.c
	if _phase.ends_with("construit"):
		if _phase.begins_with("pres") and not (_lg.pret and _lg.is_processing()) or _t < 60.0:
			if _t > 400.0:
				_verif("ligne construite", false)
				_fin()
			return
		print("BOUTONS place %s, type %s, garage %s" % [_phase, r.donnees.get("type", "aucun"), c.garage])
		_fermer()
		_phase = _phase.get_slice("_", 0) + "_ferme"
		return
	if _phase.ends_with("ferme"):
		if c.ranges() > 0 and _t_premier < 0.0:
			_t_premier = _t
		_dit -= 1.0 / 30.0
		if _dit <= 0.0:
			_dit = 120.0
			print("BOUTONS %s %5.0f s : état %s, rangés %d / %d, en ligne %d, files %d+%d" % [_phase, _t, Calcul.NOMS[c.etat], c.ranges(), c.nombre(), c.en_ligne(), c.files[0].size(), c.files[1].size()])
		if c.etat == Calcul.ARRETEE or _t > 6000.0:
			var au_g: int = c.ranges() - c.files[0].size() - c.files[1].size()
			_verif("cabines rangées, joueur " + ("près" if _phase.begins_with("pres") else "loin"), c.etat == Calcul.ARRETEE and au_g * 2 > c.nombre(),
				"%d au garage sur %d, première à %.0f s, fini à %.0f s" % [au_g, c.nombre(), _t_premier, _t])
			if _phase.begins_with("loin"):
				_fin()
				return
			_st.rallumer_tout()
			_st.rallumer(_lg)
			_phase = "loin_attend"
			_t = 0.0
		return
	if _phase == "loin_attend":
		if c.etat != Calcul.OUVERTE and _t < 4000.0:
			return
		var loin: LigneRemontee = null
		var d: float = 0.0
		for e in _main.remontees.lignes:
			var q: float = (e[0] as LigneRemontee).global_position.distance_to(_lg.global_position)
			if q > d:
				d = q
				loin = e[0]
		_main.aller_a_remontee(loin)
		print("BOUTONS joueur à %.0f m, %s" % [d, loin.name])
		_phase = "loin_construit"
		_t = 0.0
