## Les réglages d'une remontée tiennent quand le joueur s'en va (elle est démolie au loin) et revient (elle est reconstruite) :
## godot --headless --script res://cimes/banc_reglages_tiennent.gd -- --station=… [--ligne=a,b] (sans --ligne : une par famille)
## Quatre états par remontée : petite vitesse, consigne 60 %, éclairage forcé, en marche ; arrêtée en manuel ; câble à vide ; arrêt
## d'urgence. Un état qui n'a pas pris avant le départ compte comme un échec.
extends SceneTree
const ETATS: Array = ["petite", "arret", "vide", "urgence"]
var _main: Node
var _f: int = 0
var _noms: Array = []
var _l: Array = []
var _k: int = 0
var _phase: int = 0
var _t: float = 0.0
var _attendu: Dictionary = {}
var _faux: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_noms = Array(a.trim_prefix("--ligne=").split(","))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


func _releve(lg: LigneRemontee) -> Dictionary:
	var ex: ExploitationRemontee = lg.exploitation()
	var e: Dictionary = {"mode": ex.mode, "etat": "arret" if lg.etat == "arret_normal" else lg.etat, "cran": lg.cran, "consigne": ex.consigne,
		"eclairage": ex.eclairage_force, "phares": ex.phares_force, "fermee": lg.rangement.c.etat == 4, "vide": lg.rangement.vide,
		"tourne": lg.vitesse_reelle > 0.05 or lg.vaetvient() and lg.etat == "marche"}
	return e


func _tick() -> void:
	_f += 1
	if _main.relief == null or not _main.relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	var rm: Node = _main.remontees
	if rm == null or not rm.pret:
		return
	if _l.is_empty():
		var vues: Dictionary = {}
		for e in rm.lignes:
			var g: String = (e[0] as LigneRemontee).famille
			if String(e[0].name) in _noms or _noms.is_empty() and not vues.has(g):
				vues[g] = true
				_l.append(e[0])
		if _l.is_empty():
			print("RT ECHEC aucune remontée de ce nom (une ancienne demande --version=…)")
			quit(1)
			return
		_main.aller_a_remontee(_l[0])
		return
	var lg: LigneRemontee = _l[0]
	_t += root.get_process_delta_time()
	match _phase:
		0:
			if not lg.pret or lg.rangement == null or _t < 1.0:
				return
			lg.exploitation().hasard = false
			var ex: ExploitationRemontee = lg.exploitation()
			match String(ETATS[_k]):
				"arret":
					ex.commande("arreter")
				"petite":
					ex.commande("rearmer")
					ex.commande("mode", "manuel")
					if lg.etat != "marche":
						lg.demarrer()
					ex.commande("cran", 0)
					ex.commande("consigne", 0.6)
					ex.eclairage_force = 1
				"urgence":
					ex.commande("urgence")
				"vide":
					if not lg.rangement.sait_tourner_a_vide():
						_suite(lg)
						return
					ex.commande("rearmer")
					lg.rangement.fermer()
					lg.rangement.poser_d_un_coup(true)
					lg.rangement.tourner_a_vide(true)
			_phase = 1
			_t = 0.0
		1:
			var e0: String = String(ETATS[_k])
			_attendu = _releve(lg)
			var pris: bool = (_attendu["etat"] == "marche" and (_attendu["tourne"] or lg.has_method("navette") and lg.navette())) if e0 in ["petite", "vide"] else lg.vitesse_reelle <= 0.05
			if _t < 2.0 or not pris and _t < 25.0:
				return
			if not pris:
				print("RT ECHEC %s %s : n'a pas pris (%s)" % [lg.name, e0, _attendu])
				_faux += 1
				_suite(lg)
				return
			# (le départ, sans attendre la distance : la démolition est la même)
			lg.demolir(rm._poubelle)
			lg.set_meta("lancee", false)
			_phase = 2
			_t = 0.0
		2:
			if not lg.pret or not lg.roule or _t < 3.0:
				if _t > 40.0:
					print("RT ECHEC %s jamais reconstruite" % lg.name)
					_faux += 1
					_suite(lg)
				return
			var vu: Dictionary = _releve(lg)
			var ecarts: Array = []
			for c in _attendu:
				if _attendu[c] != vu[c]:
					ecarts.append("%s %s → %s" % [c, _attendu[c], vu[c]])
			_faux += int(not ecarts.is_empty())
			print("RT %s %s (%s) %s : %s" % ["OK" if ecarts.is_empty() else "ECHEC", lg.name, lg.famille, ETATS[_k], ", ".join(PackedStringArray(ecarts)) if not ecarts.is_empty() else str(_attendu["etat"])])
			_suite(lg)


func _suite(lg: LigneRemontee) -> void:
	_phase = 0
	_t = 0.0
	_k += 1
	if _k >= ETATS.size():
		_k = 0
		_l.pop_front()
		if _l.is_empty():
			print("RT FIN %d écart(s)" % _faux)
			quit(1 if _faux > 0 else 0)
			return
		_main.aller_a_remontee(_l[0])
	else:
		lg.exploitation().consigne = 1.0
