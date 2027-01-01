## Arrêt d'urgence demandé à pied, puis montée à bord : la ligne reste arrêtée tant que personne ne réarme (01/01/2027).
##   godot --headless --fixed-fps 30 --path moteur -s cimes/banc_urgence_bord.gd -- --mode=normal --station=X.cimes --lignes=a,b
extends SceneTree

const ATTENTE: float = 95.0               # s : plus que la minute d'un arrêt d'usager et que tous les délais automatiques
var _main: Node = null
var _cles: PackedStringArray = PackedStringArray()
var _lg: LigneRemontee = null
var _k: int = -1
var _f: int = 0
var _t: float = 0.0
var _etape: int = 0
var _ok: bool = true
var _bouge: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cles = a.trim_prefix("--lignes=").split(",", false)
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
	var rd: Node = _main.remontees
	_t += 1.0 / 30.0
	match _etape:
		0:
			_k += 1
			if _k >= _cles.size():
				_etape = 99
				print("BANC_URGENCE_BORD ", "OK" if _ok and _k > 0 else "ECHEC")
				FinBanc.quitter(self, _main, 0 if _ok and _k > 0 else 1)
				return
			_lg = rd.call("_ligne_nommee", _cles[_k])
			_main.aller_a_remontee(_lg)
			_etape = 1
			_t = 0.0
		1:
			if not _lg.pret or _t < 25.0:
				return
			_lg.exploitation().commande("urgence")
			_etape = 2
			_t = 0.0
		2:
			if _lg.vitesse_reelle > 0.0 or _t < 3.0:
				return
			var best: int = 0
			for i in range(_lg._vehicules.size()):
				if (_lg._vehicules[i][0] as Node3D).global_position.distance_to(_main.skieur.global_position) \
						< (_lg._vehicules[best][0] as Node3D).global_position.distance_to(_main.skieur.global_position):
					best = i
			if not _lg.teleski():
				rd._rasseoir_reste(_lg, best, true, Vector3.ZERO)
			_etape = 3
			_t = 0.0
			_bouge = 0.0
		3:
			_bouge = maxf(_bouge, absf(_lg.vitesse_reelle))
			if _t < ATTENTE and _lg.etat == "urgence":
				return
			var bon: bool = _lg.etat == "urgence" and _bouge < 0.05
			_ok = _ok and bon
			print("%s %s : %s après %.0f s à bord (%s), %.2f m/s au plus, mode %s — %s" % ["[OK]  " if bon else "[ECHEC]", _cles[_k], _lg.etat, _t,
				"à bord" if not rd.a_bord.is_empty() else "à pied", _bouge, _lg.exploitation().mode, str(_lg.exploitation().journal.slice(-4)) if "journal" in _lg.exploitation() else ""])
			if not rd.a_bord.is_empty():
				rd.quitter()
			_etape = 0
