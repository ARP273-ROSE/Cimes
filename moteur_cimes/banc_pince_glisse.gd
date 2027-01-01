## La pince tient le câble : de près, elle ne bouge ni d'avant en arrière sur lui (torons dessinés), ni par à-coups (pas
## d'une image sur l'autre), et la cabine ne penche pas en travers sur son cadre (funitel).
##   godot --headless --path moteur -s cimes/banc_pince_glisse.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
## Images à durée inégale (12 à 50 ms), comme dans un navigateur.
extends SceneTree

const IMAGES: int = 900
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _f: int = 0
var _debut: int = 0
var _prec: Dictionary = {}
var _n: int = 0
var _pire: Dictionary = {"glisse": 0.0, "pas": 0.0, "tangage": 0.0, "travers": 0.0}
var _sauts: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees.call("_ligne_nommee", _cle)
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret or _lg._vehicules.is_empty():
		return
	if _debut == 0:
		_debut = _f
	if _f - _debut < 240:
		return
	# le skieur sous le câble, à 120 m du nez : des cabines passent près de lui
	if _f - _debut == 240:
		var w: Vector3 = _lg.to_global(Vector3(_lg._x_brin(true) + 6.0, _lg.terrain(120.0) + 1.0, -120.0))
		_main.skieur.global_position = w
		return
	OS.delay_usec(8000 + (_f * 7919) % 30000)
	var ph: float = _lg._phase_cable
	for i in range(_lg._vehicules.size()):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		var s: float = float(_lg._vehicules[i][1])
		if v == null or not v.visible or v._pince == null or String(_lg.zone(s)[0]) != "ligne" \
				or v.global_position.distance_to(_main.skieur.global_position) > 140.0:
			_prec.erase(i)
			continue
		var p: Vector3 = v.position
		var d: float = -p.z
		if d < 12.0 or d > _lg.longueur_h() - 12.0:
			_prec.erase(i)
			continue
		var m: bool = _lg._cote(p) == signf(_lg._x_brin(true))
		if _prec.has(i):
			var q: Array = _prec[i]
			var dep: float = p.distance_to(q[0])
			var pas: float = 0.45 * _lg.diametre_cable / 52.0
			_pire["glisse"] = maxf(_pire["glisse"], absf(dep - absf(s - float(q[3]))))
			var dt_g: float = absf(v._pince.rotation.x - float(q[2]))
			for py in _lg.pylones:                  # (sur un pylône, le câble tourne pour de vrai)
				if absf(float(py["d"]) - d) < 10.0:
					dt_g = 0.0
			if dt_g > 0.006:
				_sauts.append("d=%.1f %s %.2f° (pas %.0f mm)" % [d, "m" if m else "d", rad_to_deg(v._pince.rotation.x - float(q[2])), dep * 1000.0])
			_pire["tangage"] = maxf(_pire["tangage"], dt_g)
			_pire["pas"] = maxf(_pire["pas"], absf(wrapf((ph - float(q[1])) - (s - float(q[3])), -pas * 0.5, pas * 0.5)))
			if m and v.ecart_funitel > 0.0:
				_pire["travers"] = maxf(_pire["travers"], absf(v._susp.rotation.z - v._pince.rotation.z))
			_n += 1
		_prec[i] = [p, ph, v._pince.rotation.x, s]
	if _f - _debut < 240 + IMAGES:
		return
	_debut = 1 << 60
	var ok: bool = _n > 200 and _pire["glisse"] < 0.01 and _pire["pas"] < 0.01 and _pire["travers"] < 0.0002 and _pire["tangage"] < 0.01
	print("%s %s : %d mesures ; au pire d'une image à l'autre : pas de la pince à %.1f mm de son abscisse, câble (torons) à %.1f mm d'elle, tangage %.2f° ; %.2f° en travers entre cabine et cadre" % [
		"[OK]  " if ok else "[ECHEC]", _cle, _n, _pire["glisse"] * 1000.0, _pire["pas"] * 1000.0, rad_to_deg(_pire["tangage"]), rad_to_deg(_pire["travers"])])
	print("  %d à-coups de tangage : %s ; pylônes : %s" % [_sauts.size(), " | ".join(_sauts.slice(0, 24)), str(_lg.pylones.map(func(q: Dictionary) -> float: return snappedf(float(q["d"]), 0.1)).slice(0, 4))])
	print("BANC_PINCE_GLISSE ", "OK" if ok else "ECHEC")
	FinBanc.quitter(self, _main, 0 if ok else 1)
