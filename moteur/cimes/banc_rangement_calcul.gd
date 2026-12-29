## Cœur du rangement des véhicules (RangementCalcul), sans station ni 3D : godot --headless --path moteur -s
## cimes/banc_rangement_calcul.gd. Pour chaque type : fermeture, une cabine la nuit, remise en ligne ; compte, choc,
## véhicules à quai, durée ([-- --tirages=N]), réouverture et fermeture au milieu, pas de temps irréguliers, suites du réseau.
extends SceneTree

const C = preload("res://scripts/rangement_calcul.gd")
var _ok: bool = true


func _verif(l: String, c: bool, d: String = "") -> void:
	print("RANG %s %s%s" % ["[OK]  " if c else "[ECHEC]", l, " — " + d if d != "" else ""])
	_ok = _ok and c


## Boucle de n véhicules : tour de 700 s, gares à 0–45 s et 350–395 s ; contour de `c` places par gare.
## inter : aiguillages de gares intermédiaires, [places (s), véhicules admis].
func _faire(n: int, gar: Array, cont: Array, decale: float, inter: Array = [[], []]) -> C:
	var c: C = C.new()
	var p: PackedFloat64Array = PackedFloat64Array()
	for k in n:
		p.append(fposmod(k * 700.0 / n + decale, 700.0))
	c.poser(p, 700.0)
	c.t_aig = [8.0, 358.0] + inter[0]
	c.quai = [[22.0, 14.0], [372.0, 14.0]]
	c.garage = gar + inter[1]
	c._vider_garages()
	c.contour = cont
	for g in 2:
		var f: Array = []
		for r in (int(cont[g]) + 2 if cont[g] > 0 else 8):
			f.append((38.0 if cont[g] > 0 else 22.0) + 350.0 * g - r * (30.0 / (cont[g] + 1) if cont[g] > 0 else 1.9))
		c.fente[g] = f
	return c


## Fait tourner une ligne simple (accélération 0,16 m/s² à 5 m/s : 31 s pour partir ou s'arrêter).
var _v: float = 1.0
var _arret: bool = false


func _tourner(c: C, fin: int, t_max: float, rng: RandomNumberGenerator, occupes: Array = [], joueur: bool = false) -> Array:
	var t: float = 0.0
	var pire: String = ""
	var tours: int = 0
	if c.etat != C.ARRETEE:
		_arret = false
	while t < t_max and c.etat != fin:
		var dt: float = rng.randf_range(0.02, 0.4)
		if c.etat in [C.SORT_UN, C.REMET]:
			_arret = false
		_v = move_toward(_v, 0.0 if _arret else 1.0, 0.032 * dt)
		if c.avancer(_v * dt, dt, _v * _v / 0.064, false, occupes, joueur):
			_arret = true
		tours += 1
		var e: String = c.controle() if tours % 3 == 0 else ""
		if e != "" and pire == "":
			pire = "%s à %.0f s (%s)" % [e, t, C.NOMS[c.etat]]
		t += dt
	return [t, pire]


func _initialize() -> void:
	var cas: Dictionary = {
		"garage aval": [60, [999, 0], [0, 0]], "garage amont": [60, [0, 999], [0, 0]], "deux garages": [60, [999, 999], [0, 0]],
		"garage, 3S": [14, [999, 0], [0, 0]], "contour": [75, [0, 0], [31, 31]], "contour, tout": [40, [0, 0], [31, 31]],
		"contour aval seul": [50, [0, 0], [31, 0]], "partiel": [60, [30, 0], [0, 0]], "partiel, deux": [60, [20, 15], [0, 0]],
		"aucun": [60, [0, 0], [0, 0]], "aucun, espacé": [14, [0, 0], [0, 0]],
		"garage intermédiaire": [60, [0, 0], [0, 0], [[150.0, 540.0], [999, 999]]],
		"intermédiaire et haut": [60, [0, 999], [0, 0], [[150.0, 540.0], [999, 999]]],
		"bas, haut, intermédiaire": [80, [999, 999], [0, 0], [[250.0, 440.0], [999, 999]]],
		"deux garages, sept au contour": [126, [999, 30], [0, 0], [[], []], [7, 1]],
		"intermédiaire partiel": [60, [0, 0], [0, 0], [[150.0, 540.0], [15, 10]]]}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tirages: int = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tirages="):
			tirages = int(a.trim_prefix("--tirages="))
			rng.seed = 100 + tirages
	for nom in cas:
		for essai in tirages:
			var x: Array = cas[nom]
			var inter: Array = x[3] if x.size() > 3 else [[], []]
			var c: C = _faire(x[0], x[1], x[2], rng.randf() * 40.0, inter)
			var bilan: Array = []
			var garde: Array = x[4] if x.size() > 4 else [1, 1]
			c.garde = garde
			_v = 1.0
			c.fermer()
			var r: Array = _tourner(c, C.RANGE, 200.0, rng)
			var prevu: float = c.duree_restante()
			r = _tourner(c, C.ARRETEE, 2500.0, rng)
			var ok: bool = c.etat == C.ARRETEE and r[1] == ""
			var q: bool = c.a_quai(0) >= 1 and c.a_quai(1) >= 1
			bilan.append("fermée en %.0f s (prévu %.0f), %d en ligne, quais %d/%d %s" % [r[0], prevu, c.en_ligne(), c.a_quai(0), c.a_quai(1), r[1]])
			ok = ok and (q or nom in ["contour aval seul", "aucun, espacé"])
			if c.tout_rentre():
				ok = ok and c.en_ligne() == 0 and c.files[0].size() == garde[0] and c.files[1].size() == garde[1] and r[0] <= 1.6 * c.T
			var avant: int = c.en_ligne()
			# une cabine la nuit : un joueur pendant dix minutes, puis plus personne
			c.sortir_un()
			r = _tourner(c, -1, 600.0, rng, [], true)
			var dehors: int = c.en_ligne()
			ok = ok and r[1] == "" and c.etat == C.SORT_UN
			if c.tout_rentre():
				ok = ok and dehors == 2
			bilan.append("sorties %d %s" % [dehors - avant, r[1]])
			r = _tourner(c, C.ARRETEE, 3500.0, rng)
			ok = ok and c.etat == C.ARRETEE and r[1] == ""
			if c.tout_rentre():
				ok = ok and c.files[0].size() == garde[0] and c.files[1].size() == garde[1]
			bilan.append("rentrées, quais %d/%d %s" % [c.a_quai(0), c.a_quai(1), r[1]])
			c.rallumer()
			r = _tourner(c, C.OUVERTE, 2500.0, rng)
			ok = ok and c.etat == C.OUVERTE and r[1] == "" and c.en_ligne() == c.nombre()
			bilan.append("rouverte en %.0f s %s" % [r[0], r[1]])
			# cadence : chaque dent porte un véhicule, à l'écart nominal
			var ds: Array = Array(c.dents)
			ds.sort()
			for k in range(1, ds.size()):
				ok = ok and absf(ds[k] - ds[k - 1] - c.pas) < 0.01 * c.pas
			# réouverture puis fermeture au milieu
			c.fermer()
			_tourner(c, C.RANGE, 200.0, rng)
			for tr in [150.0, 90.0, 200.0]:
				r = _tourner(c, -1, tr, rng)
				ok = ok and r[1] == ""
				if c.etat == C.REMET:
					c.fermer()
				else:
					c.rallumer()
			r = _tourner(c, C.ARRETEE if c.etat != C.REMET else C.OUVERTE, 4000.0, rng)
			ok = ok and r[1] == "" and c.etat in [C.ARRETEE, C.OUVERTE]
			if essai == 0 or not ok:
				_verif("%s, tirage %d" % [nom, essai], ok, " ; ".join(bilan) + " ; milieu : %s %s" % [C.NOMS[c.etat], r[1]])
			# d'un coup, et suites du réseau
			var c2: C = _faire(x[0], x[1], x[2], 3.0, inter)
			c2.garde = garde
			c2.poser_final(true)
			var c3: C = _faire(x[0], x[1], x[2], 11.0, inter)
			c3.garde = garde
			var rep: bool = c3.reprendre(c2.etat, c2.suites(), [c2.files[0].size(), c2.files[1].size()])
			var bon: bool = c2.controle() == "" and rep and c3.controle() == "" and c3.suites() == c2.suites() \
				and (c2.a_quai(0) >= 1 and c2.a_quai(1) >= 1 or nom in ["contour aval seul", "aucun, espacé"])
			if essai == 0:
				_verif("%s, d'un coup et réseau" % nom, bon, "%d en ligne, quais %d/%d, %d suites %s %s" % [c2.en_ligne(), c2.a_quai(0),
					c2.a_quai(1), c2.suites().size() - 1, c2.controle(), c3.controle()])
	# joueur resté dans une cabine : jamais au garage, à quai, et tout le reste rentre
	for g in [[999, 0], [999, 999], [0, 0]]:
		var c: C = _faire(60, g, [0, 0], 5.0, [[150.0, 540.0], [999, 999]] if g == [0, 0] else [[], []])
		_v = 1.0
		c.fermer()
		var r: Array = _tourner(c, C.ARRETEE, 3000.0, rng, [17])
		_verif("joueur dans la cabine 17, garages %s" % str(g), c.etat == C.ARRETEE and r[1] == "" and not c.cache(17) and c.tenu(17),
			"file aval %s, amont %s %s" % [c.files[0], c.files[1], r[1]])
	# le rangement commence quand il est déjà entre l'aiguillage et le quai
	var c6: C = _faire(60, [999, 0], [0, 0], 0.0)
	c6.aller(C.SE_VIDE)
	_v = 1.0
	while not (c6.place(17) > 12.0 and c6.place(17) < 16.0):
		c6.avancer(0.1, 0.1, 15.0, true, [17])
	var r6: Array = _tourner(c6, C.ARRETEE, 3000.0, rng, [17])
	_verif("joueur entre l'aiguillage et le quai", c6.etat == C.ARRETEE and r6[1] == "" and 17 in c6.files[0] and r6[0] < 1.6 * c6.T,
		"en %.0f s, file aval %s, amont %s %s" % [r6[0], c6.files[0], c6.files[1], r6[1]])
	# personne en ligne : l'arrêt attend
	var c4: C = _faire(60, [0, 0], [0, 0], 0.0)
	c4.aller(C.SE_VIDE)
	var tot: bool = false
	for _k in 5000:
		tot = c4.avancer(0.1, 0.1, 15.0, true) or tot
	_verif("quelqu'un en ligne : pas d'arrêt en 500 s", not tot and c4.etat == C.SE_VIDE)
	var t0: int = Time.get_ticks_usec()
	var c5: C = _faire(126, [999, 0], [0, 0], 0.0)
	c5.aller(C.RANGE)
	for _k in 1000:
		c5.avancer(0.016, 0.016, 15.0, false)
	print("RANG coût : %.0f µs par image, 126 véhicules" % ((Time.get_ticks_usec() - t0) / 1000.0))
	print("BANC_RANGEMENT_CALCUL %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
