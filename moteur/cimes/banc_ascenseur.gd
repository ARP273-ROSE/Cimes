## Banc des ascenseurs d'édifices (pièce « ascenseur ») d'une station quelconque : le skieur, à pied, posé sur le palier
## bas, doit arriver au palier haut après l'attente, y tenir debout (sol solide), puis redescendre de même.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_ascenseur.gd -- --mode=normal --station=X.cimes
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _ed: Node = null
var _i: int = 0
var _etape: int = 0
var _t: float = 0.0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	print("BANC_ASCENSEUR " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_etape = 99


func _poser(p: Vector3) -> void:
	var sk: Node = _main.skieur
	if _main.collisions != null:
		_main.collisions.assurer_autour(p)
	sk.activer(p + Vector3(0.0, 0.1, 0.0), 0.0)
	if sk.chausse:
		sk.basculer_ski()
	sk.support = null
	sk.refuge = p
	sk.dernier_sol = p


func _tick() -> void:
	_f += 1
	if _etape == 99:
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	if _ed == null:
		_ed = get_root().find_child("Edifices", true, false)
		if _ed == null or not _ed.get("pret"):
			_ed = null
			if _f > _t0 + 6000:
				_verif("édifices posés", false)
				_finir()
			return
		_verif("la station porte des ascenseurs", not (_ed.ascenseurs as Array).is_empty(), "%d" % (_ed.ascenseurs as Array).size())
		if (_ed.ascenseurs as Array).is_empty():
			_finir()
			return
	var e: Array = _ed.ascenseurs[_i]
	var bas: Vector3 = e[0]
	var haut: Vector3 = e[1]
	var y: float = (_main.skieur as Node3D).global_position.y
	_t += 1.0 / 60.0
	match _etape:
		0:
			print("ascenseur %d : palier bas %s, palier haut %s (%.1f m)" % [_i, str(bas), str(haut), haut.y - bas.y])
			_poser(bas)
			_etape = 1
			_t = 0.0
		1:
			if _t >= 2.0 and _t - 1.0 / 60.0 < 2.0:
				_verif("ascenseur %d : tenu au palier bas pendant l'attente" % _i, absf(y - bas.y) < 1.0, "y − palier = %.2f m" % (y - bas.y))
			if _t > _ed.ASC_ATTENTE + 3.0:
				_verif("ascenseur %d : monté et debout en haut" % _i, absf(y - haut.y) < 1.0, "y − palier haut = %.2f m" % (y - haut.y))
				# on sort du palier, puis on y revient
				_poser(haut + (e[3] as Vector3) * (float(e[2]) + 1.0))
				_etape = 2
				_t = 0.0
		2:
			if _t > 1.0:
				_verif("ascenseur %d : sol solide à côté du palier haut" % _i, absf(y - haut.y) < 1.5, "y − palier haut = %.2f m" % (y - haut.y))
				_poser(haut)
				_etape = 3
				_t = 0.0
		3:
			if _t > _ed.ASC_ATTENTE + 3.0:
				_verif("ascenseur %d : redescendu et debout en bas" % _i, absf(y - bas.y) < 1.0, "y − palier bas = %.2f m" % (y - bas.y))
				_i += 1
				_etape = 0
				if _i >= (_ed.ascenseurs as Array).size():
					_finir()
