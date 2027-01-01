## Fermeture lancée depuis la gare du haut, puis le joueur descend en bas : état, rangés de chaque gare, banderole.
extends SceneTree
var _main: Node
var _f: int = 0
var _lg: LigneRemontee
var _ph: int = 0
var _t: float = 0.0
var _dit: float = 0.0
var _nom: String = ""
var _loin: bool = false
var _tele: bool = false
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="): _nom = a.trim_prefix("--ligne=")
		if a == "--loin": _loin = true
		if a == "--teleporte": _tele = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)
func _poser(aval: bool) -> void:
	var z: float = 20.0 if aval else -_lg.longueur_h() - 20.0
	var p: Vector3 = _lg.to_global(Vector3(6.0, 0, z))
	p.y = _main.relief.hauteur_ligne(p.x, p.z) + 1.0
	_main.skieur.activer(p, 0.0)
func _dire(q: String) -> void:
	var r = _lg.rangement
	var c = r.c
	print("FD %5.0f %s etat %s fine %s pret %s roule %s veh %d enligne %d files %s garage %s places %s barree %s closes %s marche %s v %.2f mode %s attend %s n_main %s" % [_t, q, c.etat, r.fine, _lg.pret, _lg.roule, _lg._vehicules.size(), c.en_ligne(), str(c.files.map(func(g): return g.size())), str(c.au_garage.map(func(g): return g.size())), str(c.garage), r.barree(), OccupationRemontees.closes.has(String(_lg.name)), _lg.etat, _lg.vitesse_reelle, _lg.exploitation().mode, r._attend, _lg.fois_pret])
func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30: return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret: return
	_t += root.get_process_delta_time()
	if "--comme-web" in OS.get_cmdline_user_args():
		_main.remontees.CONSTRUIRE_JUSQUA = 1200.0; _main.remontees.DEMOLIR_AU_DELA = 2200.0; _main.remontees.VEHICULES_JUSQUA = 450.0
	if _lg == null:
		for e in _main.remontees.lignes:
			if String(e[0].name) == _nom: _lg = e[0]
		if _lg == null:
			print("FD pas de ligne ", _nom); quit(1); return
		_main.aller_a_remontee(_lg)
		return
	match _ph:
		0:
			if _lg.pret and _t > 10.0 and _lg.rangement != null:
				_poser(false); _ph = 1; _t = 0.0; _dire("en haut")
		1:
			if _t > 20.0:
				_dire("avant"); _lg.rangement.fermer(); _dire("ordre"); _ph = 2; _t = 0.0
		2:
			if _t - _dit > 60.0: _dit = _t; _dire("haut")
			if _lg.rangement.c.au_garage[1].size() >= 6 or _t > 1500.0:
				_dire("je descends"); _ph = 3; _t = 0.0; _dit = 0.0
				if _loin:
					var o = null
					for e in _main.remontees.lignes:
						if e[0] != _lg and e[0].global_position.distance_to(_lg.global_position) > 5000.0: o = e[0]
					_main.aller_a_remontee(o)
				elif _tele:
					if "--demolir" in OS.get_cmdline_user_args():
						_lg.demolir(_main.remontees._poubelle); _lg.set_meta("lancee", false)
					_main.aller_a_remontee(_lg)
					print("FD arrivée ", _lg.to_local(_main.skieur.global_position))
				else: _poser(true)
		3:
			if _t - _dit > 30.0: _dit = _t; _dire("bas")
			if _loin and _t > 60.0: _loin = false; _poser(true); _dire("revenu en bas")
			if _t > (240.0 if _tele else 900.0) or _lg.rangement.c.etat == 4 and _t > 60.0: _dire("fin"); quit()
