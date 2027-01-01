## Gares à tapis : au démarrage, une cabine arrêtée au nez ou dans la rampe monte sur l'élan pris à la vitesse RÉELLE du câble, et la
## chaîne fait le reste ; en pleine marche, rien ne change ; les cabines gardent leur écart ; le balancement s'éteint peu à peu.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_rampe_elan.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--version=V] --meteo=beau
extends SceneTree

var _main: Node
var _cle: String = ""
var _lg: LigneRemontee = null
var _f: int = 0
var _t: float = 0.0
var _ph: int = 0
var _i: int = -1
var _s0: float = 0.0
var _pire: float = 0.0
var _pente: Array = []
var _ecart0: float = 0.0
var _min: float = INF
var _phi: Array = []
var _ok: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, bon: bool, detail: String = "") -> void:
	_ok = _ok and bon
	print("[%s] %s%s" % ["OK" if bon else "ECHEC", nom, " — " + detail if detail != "" else ""])


## Plus petit écart (s de la table de parcours) entre deux cabines qui se suivent.
func _ecart() -> float:
	var t: Array = []
	for v in _lg._vehicules:
		t.append(_lg._t_de_s(float(v[1])))
	t.sort()
	var tour: float = (_lg._tab_s.size() - 1) * 0.05
	var m: float = float(t[0]) + tour - float(t[-1])
	for k in range(1, t.size()):
		m = minf(m, float(t[k]) - float(t[k - 1]))
	return m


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
		for e in _main.remontees.lignes:
			if String(e[0].name) == _cle:
				_lg = e[0]
		if _lg == null or _lg.trainage == null and _lg.pret:
			print("BANC_RAMPE_ELAN ECHEC : pas de gare à tapis")
			quit(1)
			return
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret or not _lg.roule:
		return
	_t += 1.0 / 60.0
	match _ph:
		0:        # en pleine marche, une cabine qui arrive en bas : vitesse de la table, et son balancement
			if _t < 20.0:
				return
			if _i < 0:
				_ecart0 = _ecart()
				for k in _lg._vehicules.size():
					var z: Array = _lg.zone(float(_lg._vehicules[k][1]))
					if z[0] == "gare_aval" and float(z[1]) < 0.3:
						_i = k
				if _t > 90.0:
					_verif("une cabine arrive", false)
					_fin()
				return
			var zv: Array = _lg.zone(float(_lg._vehicules[_i][1]))
			_phi.append([float(zv[1]), rad_to_deg(_lg._vehicules[_i][0].phi)])
			if zv[0] != "gare_aval" or float(zv[1]) > 16.0:
				_verif("pleine marche : écart entre cabines inchangé", absf(_ecart() - _ecart0) < 0.3, "%.2f puis %.2f s" % [_ecart0, _ecart()])
				var saut: float = 0.0
				for k in range(1, _phi.size()):
					saut = maxf(saut, absf(float(_phi[k][1]) - float(_phi[k - 1][1])))
				var t: String = ""
				for k in range(0, _phi.size(), 30):
					t += " %.1fm:%.2f°" % _phi[k]
				_verif("balancement sans à-coup", saut < 0.5, "au pire %.2f° par image ;%s" % [saut, t])
				_i = -1
				_ph = 1
				_t = 0.0
		1:        # arrêt, avec une cabine amenée près du nez
			if _i < 0:
				for k in _lg._vehicules.size():
					var s: float = fposmod(-float(_lg._vehicules[k][1]), _lg.longueur_boucle)
					if s < 8.0 and s > 4.0:
						_i = k
						_lg.arreter()
				return
			if _lg.vitesse_reelle <= 0.0 and _t > 3.0:
				_ph = 2
				_t = 0.0
		2:        # la cabine est mise au nez, et l'appareil repart
			_lg._vehicules[_i][1] = float(_lg._zones[0][0]) + 0.2
			_lg.demarrer()
			_ph = 3
			_t = 0.0
			_pente = []
		3:
			var z3: Array = _lg.zone(float(_lg._vehicules[_i][1]))
			var s3: float = float(z3[1])
			_min = minf(_min, _ecart())
			if int(round(_t * 60.0)) % 30 == 0:      # (sur une demi-seconde : la ligne regroupe parfois plusieurs pas en une image)
				var v: float = (s3 - _s0) / 0.5 if _s0 > 0.0 and z3[0] == "gare_aval" else 0.0
				var um: float = (s3 + _s0) * 0.5
				_s0 = s3
				_pente.append("%.1fs câble %.2f u %.2f v %.2f" % [_t, _lg.vitesse_reelle, s3, v])
				var ve: float = float(_lg.trainage.entrees.get(_i, INF))
				if ve < INF and um > 2.0 and s3 < 9.9:
					var permis: float = maxf(sqrt(maxf(ve * ve - 2.0 * 9.81 * _lg.trainage.hauteur(um), 0.0)), _lg.trainage.v_tapis * maxf(_lg.regime(), 0.0))
					_pire = maxf(_pire, v - permis)
			if s3 > 12.5 or _t > 90.0:
				print("       " + "\n       ".join(_pente))
				_verif("démarrage : jamais plus vite que son élan ou que la chaîne", _pire < 0.15, "au pire %+.2f m/s" % _pire)
				_verif("rampe montée", s3 > 12.5, "%.0f s" % _t)
				_ph = 4
				_t = 0.0
		4:
			_min = minf(_min, _ecart())
			if _t > 60.0:
				_verif("les cabines gardent leur distance", _min > 4.0, "au moins %.1f s (%.1f en marche)" % [_min, _ecart0])
				_fin()


func _fin() -> void:
	print("BANC_RAMPE_ELAN %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
