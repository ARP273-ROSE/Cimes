## Échelle d'un pylône : le joueur la prend, monte jusqu'en haut, redescend ; la jambe qui la porte est derrière elle (vers le
## pylône), jamais entre l'échelle et lui. Côté de l'échelle : --cote=amont ou aval (facultatif). --image=X.png : vue de côté.
##   godot --fixed-fps 60 --path moteur -s cimes/banc_echelle_pylone.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--pylone=3]
extends SceneTree

var _main: Node = null
var _o: Dictionary = {}
var _f: int = 0
var _e: int = 0
var _t: float = 0.0
var _ok: bool = true
var _py: PyloneRemontee = null
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _y0: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _finir() -> void:
	_e = 9
	print("BANC_ECHELLE_PYLONE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	_t += 1.0 / 60.0
	if _e == 9 or _main.get("relief") == null or not _main.relief.pret or _f < 60:
		return
	var sk: Node = _main.skieur
	match _e:
		0:
			if not _main.mode_skieur:
				_main.basculer_skieur()
				return
			if _main.remontees == null or not _main.remontees.pret:
				return
			for l in _main.remontees.lignes:
				if String(l[0].name) == String(_o.get("ligne", "")):
					if _lg == null:
						_lg = l[0]
						_main.aller_a_remontee(_lg)
						_t = 0.0
			if _lg == null or not _lg.pret or _t < 6.0:
				return
			var k: int = int(_o.get("pylone", "3"))
			if k < _lg._pyl.size() and _lg._pyl[k][0].a_echelle:
				_py = _lg._pyl[k][0]
			_verif("pylône trouvé", _py != null, str(_py.name) if _py != null else "")
			if _py == null:
				_finir()
				return
			var b: Vector3 = _py.global_transform * _py.echelle_bas
			b.y = _main.relief.hauteur_sol(b.x, b.z) + 0.1
			sk.activer(b, 0.0)
			if sk.chausse:
				sk.basculer_ski(true)
			sk.global_position = b
			sk.prendre_echelle(_py)
			_y0 = sk.global_position.y
			var amont: float = signf((_py.global_transform.basis.z * Vector3(1, 0, 1)).dot(sk.global_position - _py.global_position * Vector3(1, 0, 1) - Vector3(0, sk.global_position.y, 0)))
			print("joueur côté %s" % ["aval" if amont > 0.0 else "amont"])
			if _o.has("cote"):
				_verif("échelle du bon côté", (_o["cote"] == "aval") == (amont > 0.0))
			_t = 0.0
			_e = 1
		1:
			if _cam != null and _t > 5.0 and _t < 5.02 and _o.has("image"):
				get_root().get_texture().get_image().save_png(String(_o["image"]))
			if _cam == null and _t > 3.0 and _o.has("image"):
				_cam = Camera3D.new()
				_main.add_child(_cam)
				_cam.look_at_from_position(sk.global_position + _py.global_transform.basis.x.normalized() * 8.0 + Vector3(0, 2, 0), sk.global_position + Vector3(0, 1, 0))
				_cam.current = true
			if sk.echelle_en_haut():
				_verif("monté en haut", true, "%.1f m en %.0f s" % [sk.global_position.y - _y0, _t])
				sk.sens_echelle()
				_t = 0.0
				_e = 2
			elif _t > 90.0:
				_verif("monté en haut", false, "%.1f m" % (sk.global_position.y - _y0))
				_finir()
		2:
			if not sk.sur_echelle():
				_verif("redescendu", absf(sk.global_position.y - _y0) < 1.5, "%.1f m du départ" % (sk.global_position.y - _y0))
				_finir()
			elif _t > 90.0:
				_verif("redescendu", false)
				_finir()
