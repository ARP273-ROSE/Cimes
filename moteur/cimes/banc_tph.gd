## Banc des téléphériques va-et-vient d'une station quelconque : chaque ligne se construit, sa cabine part du quai
## aval, monte en gardant son porteur à plus de 10 m du sol loin des gares et arrive au quai amont. Aucun nom de ligne ici.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_tph.gd -- --mode=normal --station=X.cimes [--lignes=clé,clé]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _phase: int = 0
var _t: float = 0.0
var _a_faire: Array = []
var _lg: Telepherique = null
var _debut: int = 0
var _garde: float = INF
var _garde_d: float = 0.0
var _haut: float = 0.0
var _partie: bool = false
var _tour: float = 0.0
var _seules: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _suivante() -> void:
	_phase = 1
	_t = 0.0
	if _a_faire.is_empty():
		print("BANC_TPH " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_phase = 9
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_garde = INF
	_haut = 0.0
	_partie = false
	_tour = 0.0
	_main.aller_a_remontee(_lg)
	_main.collisions.assurer_autour(_lg.global_transform.origin)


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
			_verif("la station porte des téléphériques", not _a_faire.is_empty(), "%d" % _a_faire.size())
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
			var L: float = _lg.longueur_h()
			var pos: float = float(_lg.etat_va_et_vient()["pos"][0]) if _lg._sens > 0.0 else float(_lg.etat_va_et_vient()["pos"][1])
			# (on attend un départ du bas : la cabine suivie peut être en route à l'arrivée du banc)
			if not _partie:
				_partie = pos < 0.02
				return
			_haut = maxf(_haut, pos)
			var caisse: Node3D = (_lg._vehicules[0][0] as Node).find_child("Caisse", true, false) as Node3D
			if caisse != null:
				_tour = maxf(_tour, absf(caisse.rotation.y))
			for k in range(_lg.nombre_vehicules()):
				var v: Node3D = _lg._vehicules[k][0]
				var d: float = float(_lg._vehicules[k][1])
				if d > 150.0 and d < L - 150.0:
					var g: Vector3 = v.global_position
					# (hauteur du chariot sur le porteur : la caisse pend une dizaine de mètres dessous)
					var marge: float = g.y - _main.relief.hauteur_sol(g.x, g.z)
					if marge < _garde:
						_garde = marge
						_garde_d = d
			if _haut >= 0.995 or _t > 2400.0:
				_verif("%s : monté de quai à quai" % _lg.name, _haut >= 0.995 and _garde > 10.0 and (not _lg._ronde() or _tour > 3.0),
					"%.0f m en %.0f s, %d pylône(s), porteur au plus bas à %.1f m du sol à %.0f m du départ, %d places" % [L, _t, maxi(_lg._n_appuis / 2 - 1, 0),
					_garde, _garde_d, _lg.places_cabine()] + (" ; caisse ronde, a tourné de %.0f°" % rad_to_deg(_tour) if _lg._ronde() else ""))
				_suivante()
