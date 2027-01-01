## Banc de la puissance affichée au pupitre (01/01/2027) : pour chaque ligne demandée, `--duree` s de marche établie ;
## puissance = v × (pesanteur + frottements) de LigneRemontee.forces_ligne, relevée quatre fois par seconde. Écrit la
## moyenne, l'écart type et le plus grand saut ; échec si un saut dépasse 12 % de la plus forte puissance (l'aiguille
## sautait à chaque véhicule qui changeait de brin), ou si la valeur n'est pas finie.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_puissance.gd -- --mode=normal --station=X.cimes --lignes=a,b [--duree=60]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _duree: float = 60.0
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _t: float = 0.0
var _releves: PackedFloat32Array = PackedFloat32Array()
var _ok: bool = true
var _lance: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_PUISSANCE " + ("OK" if _ok else "ECHEC"))
		_f = -1000000
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		return
	_lg = _a_faire.pop_front()
	_t = 0.0
	_releves.clear()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		_f = 30
		return
	if _f < 90 or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		HeureJeu.regler(2026, 2, 15, 11, 0, 1.0, false)
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		if _a_faire.is_empty():
			print("aucune ligne ; il y a : ", _main.remontees.lignes.map(func(e): return String(e[0].name)))
			_ok = false
		_suivante()
		return
	if _lg == null or not _lg.pret or _lg._vehicules.is_empty():
		return
	_t += 1.0 / 60.0
	if _t < 30.0 or _f % 15 != 0:
		return
	var f: Array = _lg.forces_ligne()
	var va: float = _lg.vitesse_reelle
	_releves.append((float(f[0]) + float(f[1])) * va / 1000.0)
	if _t < 30.0 + _duree:
		return
	var moy: float = 0.0
	var haut: float = 1.0
	var saut: float = 0.0
	for k in range(_releves.size()):
		moy += _releves[k] / _releves.size()
		haut = maxf(haut, absf(_releves[k]))
		if k > 0 and not _lg.vaetvient():
			saut = maxf(saut, absf(_releves[k] - _releves[k - 1]))
	var et: float = 0.0
	for x in _releves:
		et += (x - moy) * (x - moy) / _releves.size()
	var bon: bool = is_finite(moy) and saut <= 0.12 * haut
	_ok = _ok and bon
	print("%s %s : %.0f kW (de %.0f à %.0f), écart type %.1f, plus grand saut %.1f kW ; pesanteur %.0f N, frottements %.0f N, %.0f t en mouvement ; %.1f m/s, dénivelé %.0f m" % [
		"[OK]  " if bon else "[ECHEC]", _lg.name, moy, Array(_releves).min(), Array(_releves).max(), sqrt(et), saut, f[0], f[1], float(f[2]) / 1000.0, va,
		_lg.terrain(_lg.longueur_h()) - _lg.terrain(0.0)])
	_suivante()
