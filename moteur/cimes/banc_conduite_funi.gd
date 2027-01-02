## Conduite des funiculaires (ConduiteFuni) : rupture du câble tracteur (les deux voitures se séparent, s'arrêtent chacune pour
## son compte, celle qui montait plus court ; le câble casse au dessin ; réparation : voitures de nouveau face à face), frein
## tenu, DÉFI (arrivée freinée à la main et notée, butoir, survitesse qui casse le câble).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_conduite_funi.gd -- --mode=normal --station=X.cimes [--lignes=a,b]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _ok: bool = true
var _t: float = 0.0
var _phase: int = 0
var _a_faire: Array = []
var _lg: Funival = null
var _seules: PackedStringArray = PackedStringArray()
var _s_r: Array = [0.0, 0.0]
var _v_r: float = 0.0
var _trou: bool = false
var _n: int = 0
var _pres: bool = false


func _initialize() -> void:
	ConduiteFuni.garder_records = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("RESULTAT : %s (%d lignes)" % ["OK" if _ok and _n > 0 else "ECHEC", _n])
	_phase = 99
	FinBanc.quitter(self, _main, 0 if _ok and _n > 0 else 1)


func _passer(p: int) -> void:
	_pres = false
	_phase = p
	_t = 0.0


func _ex() -> ExploitationRemontee:
	return _lg.exploitation()


func _sr(i: int) -> float:
	return _lg.s_de_d(float(_lg._vehicules[i][1]))


func _somme() -> float:
	return _sr(0) + _sr(1)


func _suivante() -> void:
	if _a_faire.is_empty():
		_fin()
		return
	_lg = _a_faire.pop_front()
	_n += 1
	print("== ", _lg.nom_ligne)
	_main.aller_a_remontee(_lg)
	_passer(1)


func _partir(defi: bool) -> void:
	_ex().commande("depanner")
	_ex().hasard = false
	if _lg.conduite().defi != defi:
		_ex().commande("defi")
	_ex().commande("mode", "manuel")
	_ex().commande("consigne", 1.0)
	_ex().commande("portes", "fermer")


## Fait partir la voiture à quai ; vrai une fois en route.
func _en_route() -> bool:
	if _lg._phase == "route":
		return true
	if fmod(_t, 2.0) < 1.0 / 30.0:
		_ex().commande("portes", "fermer")
		_ex().commande("rearmer")
		_ex().commande("demarrer")
	return false


func _tick() -> void:
	_f += 1
	if _phase == 99 or _f < 30 or not _main.relief.pret:
		return
	if _phase == 0:
		if _main.remontees == null:
			_main.basculer_skieur()
			return
		if not _main.remontees.pret:
			return
		for l in _main.remontees.get_children():
			if l is Funival and (_seules.is_empty() or String(l.name) in _seules):
				_a_faire.append(l)
		_suivante()
		return
	_t += 1.0 / 60.0
	if _t > 400.0:
		_verif("phase %d finie à temps" % _phase, false, "etat %s, phase %s, v %.2f" % [_lg.etat, _lg._phase, _lg._v])
		_suivante()
		return
	var va: float = absf(_lg._v)
	match _phase:
		1:
			if _lg.pret and _t > 2.0:
				_partir(false)
				_passer(2)
		2:
			if _en_route() and _t > 20.0 and va > _lg.vitesse * 0.7:
				_ex().commande("frein", true)
				_v_r = va
				_passer(3)
		3:
			if _t > 3.0:
				_verif("frein tenu : ralentit", va < _v_r - minf(1.0, _v_r * 0.5), "%.2f → %.2f m/s en 3 s" % [_v_r, va])
				_ex().commande("frein", false)
				_passer(4)
		4:
			if _t > 5.0 and va > _lg.vitesse * 0.7:
				_s_r = [_sr(0), _sr(1)]
				_v_r = va
				_trou = false
				_ex().commande("panne", "f_rupture")
				_verif("rupture déclarée", _ex().a_panne("f_rupture"))
				_passer(5)
		5:
			_trou = _trou or (_lg.voie_pn != null and not (_lg.voie_pn._rupture as Dictionary).is_empty())
			if _t > 12.0:
				var m: int = _lg.conduite().rame
				var a: float = _lg.conduite().d_arret[m]
				var b: float = _lg.conduite().d_arret[1 - m]
				_verif("rupture : les deux voitures arrêtées", _lg.conduite().w[0] == 0.0 and _lg.conduite().w[1] == 0.0)
				_verif("celle qui montait s'arrête plus court", a < b and a > 0.0 and b < 60.0, "%.1f m et %.1f m, à %.1f m/s" % [a, b, _v_r])
				_verif("câble cassé au dessin", _trou, str(_lg.voie_pn._rupture).left(160))
				_verif("départ refusé", String(_ex().commande("demarrer")) != "" or _lg.etat != "marche")
				_partir(false)
				_passer(6)
		6:
			if _t > 1.0:
				_verif("réparé : voitures face à face", absf(_somme() - _lg.s_de_d(_lg._x_quai(true)) - _lg.s_de_d(_lg._x_quai(false))) < 1.0, "%.2f" % _somme())
				_verif("câble refait au dessin", (_lg.voie_pn._rupture as Dictionary).is_empty())
				_partir(true)
				_passer(7)
		7, 9:
			# défi : freiné comme un bon conducteur (7), puis pas freiné du tout (9)
			if _lg.conduite().resultat.is_empty() and not _en_route():
				return
			# (le trajet est raccourci : voiture menée à 150 m du quai)
			if not _pres:
				_pres = true
				var b0: float = _lg.s_de_d(_lg._but_marche())
				if absf(b0 - _sr(0)) > 150.0:
					_lg._s = _lg.d_de_s(b0 - 150.0 * _lg._sens)
			if _lg.etat != "marche" and va == 0.0 and fmod(_t, 2.0) < 1.0 / 30.0:
				_ex().commande("demarrer")
			if _phase == 7 and _lg.conduite().resultat.is_empty():
				var but: float = _lg.s_de_d(_lg._but_marche())
				var reste: float = absf(but - _sr(0))
				_ex().consigne = 1.0                 # (_v_permise en dépend)
				var vp: float = minf(_lg._v_permise(_sr(0), _lg._but_marche()), sqrt(2.0 * 0.25 * maxf(reste - 0.3, 0.0)))
				_ex().consigne = clampf(vp / _lg.vitesse, 0.0, 1.0)
				if reste < 0.35:
					_ex().commande("frein", true)
			var r: Dictionary = _lg.conduite().resultat
			if not r.is_empty() and _lg._phase == "quai":
				_ex().commande("frein", false)
				if _phase == 7:
					_verif("défi : arrivée notée", r["sorte"] == "arrivee" and float(r["note"]) > 60.0, str(r))
				else:
					_verif("défi sans freiner : butoir", r["sorte"] == "butoir", str(r))
				_lg.conduite().resultat = {}
				_partir(true)
				_passer(_phase + 1)
		8:
			_passer(9)
		10:
			if _en_route() and _t > 3.0:
				_ex().commande("consigne", 1.25)
				_passer(11)
		11:
			var r2: Dictionary = _lg.conduite().resultat
			if _lg.conduite().rompue or _lg._phase == "quai":
				_verif("défi en survitesse : le câble casse", r2.get("sorte", "") == "casse" and _lg.conduite().rompue, str(r2))
				_ex().commande("defi")
				_ex().commande("depanner")
				_passer(12)
		12:
			if _t > 20.0:
				_verif("dépanné : repart en auto", _lg.etat == "marche" and _ex().mode == "auto", "%s %s" % [_lg.etat, _ex().mode])
				_suivante()
