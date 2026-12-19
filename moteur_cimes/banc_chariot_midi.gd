## Banc de rotation des galets du chariot des téléphériques à un porteur (galets dessinés de ChariotMidi) : par ligne
## (--lignes), à chaque image et pour chaque cabine, un point de la jante d'un galet est suivi autour de son axe dans le
## plan (verticale, sens de la ligne) ; l'angle tourné (signé) est comparé à l'avance du chariot sur le porteur, ds / R
## (signée : un galet posé SUR le porteur tourne vers l'avant par le haut). Cabine arrêtée (à quai) : le galet ne doit
## pas tourner. Échec : rapport tourné / attendu hors de 1 ± 0,02, moins de 600 relevés en marche, moins de 60 à
## l'arrêt, plus de 0,01 rad tourné à l'arrêt, ou galets du modèle (pas ceux du moteur).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_chariot_midi.gd -- --mode=normal --station=X.cimes
##       --lignes=clé1,clé2 [--allege]   (--allege : modèles légers, comme la page web)
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _t: float = 0.0
var _phase: int = 0
var _a_faire: Array = []
var _lg: Telepherique = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _allege: bool = false
var _suivi: Dictionary = {}       # cabine -> [centre, angle, Σ tourné, Σ attendu, relevés marche, relevés arrêt, Σ|tourné| à l'arrêt]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_allege = "--allege" in OS.get_cmdline_user_args()
	PerfManager.allege = _allege
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	_suivi.clear()
	if _a_faire.is_empty():
		print("BANC_CHARIOT_MIDI " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_phase = 9
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _phase == 9 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	_t += 1.0 / 60.0
	match _phase:
		0:
			for e in _main.remontees.lignes:
				if e[0] is Telepherique and (_seules.is_empty() or String(e[0].name) in _seules):
					_a_faire.append(e[0])
			_verif("lignes trouvées", not _a_faire.is_empty(), "%d (léger : %s)" % [_a_faire.size(), "oui" if _allege else "non"])
			_suivante()
		1:
			if not _lg.pret:
				if Time.get_ticks_msec() - _debut > 300000:
					_verif("%s : construit" % _lg.name, false, "pas prêt après 300 s réelles")
					_suivante()
				return
			_phase = 2
			_t = 0.0
		2:
			_mesurer()
			var fini: bool = _t > 1500.0
			if not fini and _t > 30.0:
				fini = true
				for k in _suivi:
					var e: Array = _suivi[k]
					fini = fini and int(e[4]) >= 6000 and int(e[5]) >= 120
			if fini:
				_bilan()
				_suivante()


## Sens de la ligne (du quai aval au quai amont), horizontal, dans le monde.
func _sens() -> Vector3:
	var d: Vector3 = _lg.global_transform.basis * Vector3.FORWARD
	d.y = 0.0
	return d.normalized()


func _mesurer() -> void:
	var dd: Vector3 = _sens()
	for k in range(_lg.nombre_vehicules()):
		var v: VehiculeRemontee = _lg._vehicules[k][0]
		if v == null or v._galets_roul.size() < 4:
			continue
		var g: Node3D = v._galets_roul[3]
		var r: float = float(g.get_meta("r", 0.0))
		var c: Vector3 = g.global_position
		var rim: Vector3 = g.global_transform * Vector3(0.0, 0.15, 0.0) - c
		var phi: float = atan2(rim.dot(dd), rim.dot(Vector3.UP))
		if not _suivi.has(k):
			# galet du moteur : Ø hors bandage 2 × ChariotMidi.R_BANDAGE (0,428 m ; ceux du modèle faisaient 0,471 m)
			var dessine: bool = false
			var info: String = ""
			for mi in g.find_children("*", "MeshInstance3D", true, false):
				var bb: AABB = (mi as MeshInstance3D).get_aabb()
				info += " %s %.3f×%.3f×%.3f" % [mi.name, bb.size.x, bb.size.y, bb.size.z]
				dessine = dessine or absf(bb.size.y - 2.0 * ChariotMidi.R_BANDAGE) < 0.004 and bb.size.x < 0.25
			_verif("%s cabine %d : galets dessinés par le moteur (%s), %d galets" % [_lg.name, k, "léger" if PerfManager.allege else "complet",
				v._galets_roul.size()], dessine and r > 0.0, info)
			_suivi[k] = [c, phi, 0.0, 0.0, 0, 0, 0.0]
			continue
		var e: Array = _suivi[k]
		var dc: Vector3 = c - (e[0] as Vector3)
		var dphi: float = wrapf(phi - float(e[1]), -PI, PI)
		var ds: float = dc.length() * signf(dc.dot(dd))
		if dc.length() < 1e-5:
			e[5] = int(e[5]) + 1
			e[6] = float(e[6]) + absf(dphi)
		elif dc.length() < 0.5:              # (pas de saut de pose)
			e[2] = float(e[2]) + dphi
			e[3] = float(e[3]) + ds / r
			e[4] = int(e[4]) + 1
		e[0] = c
		e[1] = phi


func _bilan() -> void:
	for k in _suivi:
		var e: Array = _suivi[k]
		var rapport: float = float(e[2]) / float(e[3]) if absf(float(e[3])) > 1e-6 else 0.0
		print("ROTATION %s cabine %d : %.1f rad tournés pour %.1f rad attendus (ds/R signé), rapport %.4f ; %d relevés en marche, %d à l'arrêt (%.4f rad tournés à l'arrêt)" % [
			_lg.name, k, e[2], e[3], rapport, e[4], e[5], e[6]])
		_verif("%s cabine %d : galets tournent à v/R, dans le bon sens" % [_lg.name, k], int(e[4]) >= 600 and absf(rapport - 1.0) <= 0.02,
			"rapport %.4f" % rapport)
		_verif("%s cabine %d : galets arrêtés avec la cabine" % [_lg.name, k], int(e[5]) >= 60 and float(e[6]) <= 0.01,
			"%d relevés, %.4f rad" % [e[5], e[6]])
	_verif("%s : deux cabines suivies" % _lg.name, _suivi.size() >= 2, "%d" % _suivi.size())
