## Banc du trajet complet d'un joueur en télécabine, sans écran : la rampe et les quatre approches de banc_acces_gare, puis,
## à pied, il entre dans la cabine qui passe portes ouvertes, monte, est rendu au quai du haut, essaie de marcher DANS la
## masse du milieu et sur le tapis, reprend une cabine, redescend et ressort jusqu'au pied de la rampe.
## Contrôles : entré par la porte (côté du quai, en face de l'ouverture), assis dans SA cabine pendant tout le trajet, durée,
## rendu au quai à la hauteur du quai, jamais sous le tapis ni dans la masse, aucun repêchage.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_trajet_cabine.gd -- --mode=normal --station=X.cimes --ligne=CLÉ [--direct]
## --direct : sans les quatre approches, posé d'emblée au quai.
extends "res://cimes/banc_acces_gare.gd"

var _phase: String = ""
var _sorti: bool = false
var _sens: bool = true                 # monte
var _avant: Vector3 = Vector3.INF      # skieur dans le repère de la cabine, juste avant de monter
var _ecart: float = 0.0
var _n: int = 0
var _i: int = -1
var _tt: float = 0.0
var _enfonce: float = 0.0
var _dans: bool = false


func _finir() -> void:
	if _phase == "" and _ok and not _main.remontees.a_bord.is_empty():
		_porte()
		_depart()
		return
	_e = 99
	_phase = "fin"
	print("BANC_TRAJET_CABINE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _suivant() -> void:
	if "--direct" in OS.get_cmdline_user_args() and _e < 0:
		_e = _essais.size() - 1
		var sk: Node = _main.skieur
		var p: Vector3 = _lg.global_transform * _attente()
		p.y += _haut(true, p) + 0.15
		_main.collisions.assurer_autour(p)
		sk.activer(p, 0.0)
		sk.support = null
	super._suivant()


func _haut(aval: bool, p: Vector3) -> float:
	return LigneRemontee.GareTcdModerne.haut_monde(_lg, aval, p)


func _loc(p: Vector3) -> Vector3:
	return _lg.global_transform.affine_inverse() * p


func _porte() -> void:
	var lim: Vector2 = _lg.demi_interieur()
	_verif("%s : entré par la porte" % ("montée" if _sens else "descente"), absf(_avant.x) > minf(0.3, 0.2 * lim.x) and absf(_avant.z) < lim.y,
		"skieur en %s dans le repère de la cabine, une image avant (demi-intérieur %s)" % [str(_avant.snappedf(0.01)), str(lim)])


func _depart() -> void:
	_i = int(_main.remontees.a_bord[1])
	_phase = "trajet"
	_tt = 0.0
	_ecart = 0.0


func _tick() -> void:
	if _phase == "":
		if _cab >= 0 and _main.remontees != null and _main.remontees.a_bord.is_empty():
			_avant = _lg.vehicule(_cab).global_transform.affine_inverse() * _main.skieur.global_position
		super._tick()
		return
	if _phase == "fin":
		return
	_n += 1
	_t += 1.0 / 60.0
	_tt += 1.0 / 60.0
	var rm: RemonteesDomaine = _main.remontees
	var sk: CharacterBody3D = _main.skieur
	var L: float = _lg.longueur_h()
	match _phase:
		"trajet":
			if rm.a_bord.is_empty():
				var l: Vector3 = _loc(sk.global_position)
				var aval: bool = not _sens
				var y0: float = _lg.terrain(0.0 if aval else L)
				var d: float = l.z if aval else -L - l.z
				var att: float = y0 + _haut(aval, sk.global_position)
				_verif("%s : trajet dans la même cabine" % ("montée" if _sens else "descente"), _ecart < 1.6, "%.0f s, écart au pire %.2f m de sa caisse" % [_tt, _ecart])
				# (portes ouvertes, il est debout à sa place, la cabine avance encore : à lui d'en sortir)
				_verif("%s : portes ouvertes en gare" % ("montée" if _sens else "descente"), d > 0.0 and d < 32.0,
					"à %.1f m du nez, pieds %+.2f m par rapport au quai" % [d, l.y - att])
				_t = 0.0
				_phase = "pause"
				return
			if _tt > 1800.0:
				_verif("trajet", false, "toujours à bord après 30 min")
				_finir()
				return
			_ecart = maxf(_ecart, Vector2((_lg.vehicule(_i).global_transform.affine_inverse() * sk.global_position).x, (_lg.vehicule(_i).global_transform.affine_inverse() * sk.global_position).z).length())
			if _n % 7200 == 0:
				print("       %.0f s à bord, cabine %d, zone %s" % [_tt, _i, _lg.zone_vehicule(_i)])
		"pause":
			var lp: Vector3 = _loc(sk.global_position)
			var bord: float = signf(lp.x) * (_lg.voie * 0.5 + 2.2)
			if _lg.pulsee() and not _lg.navette() and _t < 10.0:          # (train arrêté au tour de la roue : il sort droit par sa porte)
				var vt: Transform3D = _lg.vehicule(_i).global_transform
				var lv: Vector3 = vt.affine_inverse() * sk.global_position
				if absf(lv.x) < 2.3:
					_marcher(sk, vt * Vector3(2.6 * signf(_avant.x), lv.y, 0.0))
					return
			elif absf(lp.x) < absf(bord) - 0.3 and _t < 10.0:
				_marcher(sk, _lg.global_transform * Vector3(bord, lp.y, lp.z))
				return
			sk.entree = Vector2.ZERO
			if not _sorti:
				_sorti = true
				_t = 7.0
				return
			if _t > 10.0:
				var yq: float = _lg.terrain(0.0 if not _sens else L) + _haut(not _sens, sk.global_position)
				if _lg.pulsee() and not _lg.navette() and String(_lg.reglage("quai_bati", "")) != "":      # (quai de la gare bâtie : sous le câble de sa hauteur de gare)
					yq = _lg.point(_lg.s_pose(_i))[0].y - _lg.H_CABLE_GARE
				var hors: bool = absf((_lg.vehicule(_i).global_transform.affine_inverse() * sk.global_position).x) > 1.2 if _lg.pulsee() else absf(lp.x) > _lg.voie * 0.5 + 1.2
				_verif("%s : sorti à pied sur le quai" % ("montée" if _sens else "descente"), hors and absf(lp.y - yq) < 0.15,
					"à %.2f m de l'axe, pieds %+.2f m par rapport au quai" % [lp.x, lp.y - yq])
				_sorti = false
				_repeches = 0
				_t = 0.0
				_phase = "masse" if _sens else "sortie"
				_k = 0
				_pts = []
		"masse":
			# il marche droit sur la masse du milieu, à travers la voie (la cabine peut le gêner : 14 s)
			var ms: Array = _lg.trainage.massif(false) if _lg.trainage != null else [Vector3.ONE, Vector3(0, 0, -L - 12.0)]
			_marcher(sk, _lg.global_transform * (ms[1] as Vector3))
			var l2: Vector3 = _loc(sk.global_position)
			var e: Vector3 = (l2 - (ms[1] as Vector3)).abs() - (ms[0] as Vector3) * 0.5
			_dans = _dans or (e.x < 0.0 and e.z < 0.0)
			for ob in (_lg.trainage.obstacles(false) if _lg.trainage != null else []):
				var e2: Vector3 = (l2 - (ob[1] as Vector3)).abs() - (ob[0] as Vector3) * 0.5
				if e2.x < -0.05 and e2.z < -0.05:
					_enfonce = maxf(_enfonce, (ob[1] as Vector3).y + (ob[0] as Vector3).y * 0.5 - l2.y)
			if _t > 14.0 or not rm.a_bord.is_empty():
				if String(_lg.reglage("gare_batie", "")) == "":          # (gare dessinée à part : on passe derrière sa roue)
					_verif("masse du milieu infranchissable", not _dans, "arrêté en %s ; touche %s" % [str(l2.snappedf(0.1)), _heurte()])
				_verif("tapis et pupitre : on ne passe pas dedans", _enfonce < 0.08, "pieds au pire %.2f m sous le dessus" % _enfonce)
				if not rm.a_bord.is_empty():
					print("       (monté dans la cabine %d en traversant la voie)" % int(rm.a_bord[1]))
					rm.a_bord = []
					sk.embarque = false
					sk.lever()
				_sens = false
				_cab = -1
				var p: Vector3 = _lg.global_transform * _att2()
				p.y += _haut(false, p) + 0.15
				sk.activer(p, 0.0)
				sk.support = null
				_t = 0.0
				_phase = "attente"
		"attente":
			if not rm.a_bord.is_empty():
				_verif("descente : monté dans une cabine", rm.a_bord[0] == _lg, "après %.1f s, cabine %d" % [_t, int(rm.a_bord[1])])
				_porte()
				_depart()
				return
			if _t > (240.0 if _lg.pulsee() else 120.0):
				_verif("descente : monté dans une cabine", false, "rien en 120 s, en %s" % str(_loc(sk.global_position).snappedf(0.1)))
				_finir()
				return
			var m: Vector2 = _lg.x_montee_cabine(_lg.longueur_zone(false), "gare_amont")
			if _lg.pulsee() and not _lg.navette():
				_cab = _cabine_arretee(sk, "gare_amont")
				if _cab >= 0:
					_avant = _lg.vehicule(_cab).global_transform.affine_inverse() * sk.global_position
					_marcher(sk, _vers_porte(sk))
					return
			elif _cab < 0:
				for i in range(_lg._vehicules.size()):
					var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
					if String(z[0]) == "gare_amont" and float(z[1]) > m.x and float(z[1]) < lerpf(m.x, m.y, 0.6) \
							and absf((_lg.vehicule(i).global_transform.affine_inverse() * sk.global_position).z) < 0.5:
						_cab = i
			else:
				_avant = _lg.vehicule(_cab).global_transform.affine_inverse() * sk.global_position
				var z2: Array = _lg.zone(float(_lg._vehicules[_cab][1]))
				if String(z2[0]) != "gare_amont" or float(z2[1]) > m.y:
					_cab = -1
			_marcher(sk, _lg.vehicule(_cab).global_position if _cab >= 0 else _lg.global_transform * _att2())
		"sortie":
			var s: Dictionary = GareSocle.fiche(_lg, true)
			if s.is_empty():
				_finir()
				return
			var c: Array = _chemin(s)
			c.reverse()
			# (la descente rend du côté d'arrivée : il fait le tour par le fond de la halle)
			var l3: Vector3 = _loc(sk.global_position)
			if _pts.is_empty():
				_pts = [Vector3(l3.x, 0, 29.5), Vector3((c[0] as Vector3).x, 0, 29.5)] + c
			if (_pts[_k] - l3).slide(Vector3.UP).length() < TOL:
				_k += 1
				_t = 0.0
			if _k >= _pts.size() or _t > 25.0:
				_verif("sortie à pied par la halle et la rampe", _k >= _pts.size() and _repeches == 0, "point %d sur %d, en %s, touche %s" % [_k, _pts.size(), str(l3.snappedf(0.1)), _heurte()])
				_finir()
				return
			_marcher(sk, _lg.global_transform * (_pts[_k] as Vector3))


func _marcher(sk: CharacterBody3D, but: Vector3) -> void:
	var plan: Vector2 = Vector2(but.x - sk.global_position.x, but.z - sk.global_position.z)
	sk.entree = Vector2.ZERO
	if plan.length() > 0.25:
		sk.cam_yaw = atan2(-plan.x, -plan.y)
		sk.entree = Vector2(0, 1)


## Point d'attente au quai de départ du haut.
func _att2() -> Vector3:
	var m: Vector2 = _lg.x_montee_cabine(_lg.longueur_zone(false), "gare_amont")
	var s: float = _lg.s_gare(false, lerpf(m.x, m.y, 0.35))
	var q: Vector3 = (_lg._point_cable(s)[0] as Vector3) + _lg._dehors(s) * 2.3
	return Vector3(q.x, _lg.terrain(_lg.longueur_h()), q.z)
