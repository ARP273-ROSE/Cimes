## Banc de la marche pulsée (réglage « pulse » d'une ligne) : la ligne tourne `--duree` s (600 par défaut) ; elle doit
## s'arrêter en gare au moins deux fois, chaque arrêt au bon endroit (reste ~0), et atteindre sa pleine vitesse.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pulse.gd -- --mode=normal --station=X.cimes --lignes=clé
##       [--a-bord]   (le skieur monte dans une cabine du premier train arrêté en gare aval et fait le trajet : texte de
##                     la ligne d'état à chaque seconde, place du joueur assis dans la caisse, vitesse de la cabine
##                     quand il en sort ; la ligne doit aussi donner 4 places à ses petites cabines)
##       [--quai]     (le skieur reste à pied sur le quai de départ sans monter : chaque seconde d'arrêt, le texte de la
##                     ligne d'état et le délai annoncé ; au départ du train, chaque délai annoncé contre le départ réel —
##                     écart de plus de 1,5 s : échec ; arrêt prolongé pour lui, au plus ARRET_PULSE_MAX s)
extends SceneTree

var _t_mes: int = 0
var _vmax: float = 0.0
var _v_prec: float = 0.0
var _arrets: int = 0
var _duree: int = 600
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _lg: Node = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false
var _a_bord: bool = false
var _bord: Dictionary = {}           # suivi du trajet à bord
var _txt_prec: String = ""
var _estime: Array = []              # [image de l'estimation, secondes annoncées avant le prochain arrêt]
var _regime: float = -1.0       # part de la vitesse permise (panne, consigne)
var _relire: int = 0            # images avant de relire le délai après un changement de régime
var _quai: bool = false
var _annonces: Array = []            # arrêt en cours, à quai : [t, secondes annoncées, texte]
var _pire_quai: float = 0.0
var _arrets_quai: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--duree="):
			_duree = int(a.trim_prefix("--duree="))
		elif a == "--a-bord":
			_a_bord = true
		elif a == "--quai":
			_quai = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _poses(n: Node) -> int:
	var k: int = 0
	for c in n.get_children():
		if String(c.name).begins_with("P") and String(c.name).substr(1).is_valid_int():
			k += 1
	return k


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_PULSE " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		if _a_faire.size() != _seules.size():
			print("[ECHEC] lignes trouvées : %d sur %d" % [_a_faire.size(), _seules.size()])
			_ok = false
		_suivante()
		return
	if _lg == null:
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 300000:
			print("[ECHEC] %s : pas prête après 300 s" % _lg.name)
			_ok = false
			_suivante()
		return
	if _t_mes == 0:
		_t_mes = _f
		print("%s : %d véhicules, boucle %.0f m, pas %.0f m, pulsée %s, appuis %s" % [_lg.name, (_lg.get("_vehicules") as Array).size(),
			float(_lg.get("longueur_boucle")), float(_lg.call("_pas_pulse")), str(_lg.call("pulsee")), str(_lg.get("_pulse_appuis"))])
		for p in (_lg.get("pylones") as Array):
			var d: float = float(p["d"])
			var q: Vector3 = (_lg as Node3D).global_transform * Vector3(0.0, float(_lg.call("y_cable", d)), -d)
			print("  pylône à %.0f m : câble en %s (monde), sol de la ligne %.1f" % [d, str(q), float(_lg.call("terrain", d))])
		for pn in _lg.find_children("P*", "PyloneRemontee", false, false):
			print("  %s posé en %s (monde), cap %.1f°" % [pn.name, str((pn as Node3D).global_position.round()), rad_to_deg((pn as Node3D).rotation.y)])
		var vs: Array = _lg.get("_vehicules")
		if not vs.is_empty():
			var v0: Node = vs[0][0]
			print("  véhicule 0 : teinte « %s », sans_tige %s, échelle caisse %s" % [str(v0.get("teinte")), str(v0.get("sans_tige")),
				str((v0.get_node_or_null("Caisse") as Node3D).scale if v0.get_node_or_null("Caisse") != null else "?")])
		print("  groupe de sons : « %s »" % String(_lg.call("reglage", "groupe_son", "")))
		var k: float = float(_lg.call("reglage", "k_tracteur", 0.0))
		var pq: Dictionary = _lg.call("reglage", "piques", {})
		print("  tracteur : k = %.6f /m (surplus de flèche à mi-écart de 825 m : %.1f m) ; piques : %s" % [k, k * 412.5 * 412.5 * 0.5,
			str(pq.keys().map(func(e): return "%s×%d" % [e, (pq[e] as Array).size()]))])
		if not pq.is_empty():
			print("  pique PULSE tirée : " + str(PiquesRemontees.pique_paire("PULSE", _lg)[0]))
		_controler_places()
	var v: float = float(_lg.get("vitesse_reelle"))
	_vmax = maxf(_vmax, v)
	if v <= 0.0 and _v_prec > 0.0:
		_arrets += 1
		var s0: float = float((_lg.get("_vehicules") as Array)[0][1])
		print("arrêt %d à t=%.1f s : reste %.2f m ; trajet mesuré %.1f s" % [_arrets, (_f - _t_mes) / 60.0,
			float(_lg.call("_pas_pulse")) - fposmod(s0 - float(_lg.get("_pulse_ref")), float(_lg.call("_pas_pulse"))),
			float(_lg.get("_pulse_duree_trajet"))])
		if not _estime.is_empty():
			# (prochain arrêt annoncé 30 s après un départ, contre l'arrêt réel)
			var reel: float = (_f - int(_estime[0])) / 60.0
			print("  prochain arrêt annoncé %.1f s à l'avance, arrivé en %.1f s (écart %+.1f s)" % [float(_estime[1]), reel, reel - float(_estime[1])])
			if absf(reel - float(_estime[1])) > 2.0:
				print("[ECHEC] annonce du prochain arrêt fausse de plus de 2 s")
				_ok = false
			_estime = []
	# (une panne — cabines qui se balancent : 40 % de la vitesse — ou sa fin change le régime en route : personne ne pouvait
	# l'annoncer, mais le délai doit redevenir juste aussitôt)
	var regime: float = float(_lg.call("_cible_regime"))
	if absf(regime - _regime) > 0.001:
		if not _estime.is_empty():
			print("  régime %.2f → %.2f en route : délai relu" % [_regime, regime])
			_estime = []
			_relire = 5
		_regime = regime
	if _relire > 0 and v > 0.0:
		_relire -= 1
		if _relire == 0:
			_estime = [_f, float(_lg.call("pulse_prochain_arret"))]
	if _estime.is_empty() and float(_lg.call("pulse_prochain_arret")) >= 0.0 and float(_lg.get("_pulse_t_trajet")) > 30.0 \
			and float(_lg.get("_pulse_t_trajet")) < 30.1:
		_estime = [_f, float(_lg.call("pulse_prochain_arret"))]
	_v_prec = v
	if _a_bord:
		if _f - _t_mes > 60 * _duree:
			print("[ECHEC] %s : trajet à bord pas fini en %d s" % [_lg.name, _duree])
			_ok = false
			_lg = null
			_suivante()
			return
		_suivre_a_bord()
		if not _bord.is_empty() and bool(_bord.get("fini", false)):
			_ok = _ok and _arrets >= 2 and _vmax > 6.5 and bool(_bord.get("ok", false))
			print("%s %s : trajet à bord fini, %d arrêts, vitesse maxi %.2f m/s" % ["[OK]  " if _ok else "[ECHEC]", _lg.name, _arrets, _vmax])
			_lg = null
			_suivante()
		return
	if _quai:
		_suivre_quai(v)
	if (_f - _t_mes) % 600 == 0:
		print("t=%.0f s  v=%.2f m/s" % [(_f - _t_mes) / 60.0, v])
		if bool(_lg.get("axe_coude")):
			# (ligne coudée : véhicules près du coude, écart à l'axe décalé — doit rester ±voie/2)
			for e in (_lg.get("_vehicules") as Array):
				var vq: Vector3 = (e[0] as Node3D).position
				if absf(-vq.z - 3290.0) < 400.0:
					print("    véhicule à d=%.0f : x=%.1f, axe %.1f, côté %+.0f" % [-vq.z, vq.x, float(_lg.call("decalage_axe", -vq.z)), float(_lg.call("_cote", vq))])
		if _lg.has_method("tracteur_libre") and bool(_lg.call("tracteur_libre")):
			_mesurer_tracteur()
	if _f - _t_mes > 60 * _duree:
		# (à quai, chaque arrêt dure ARRET_PULSE_MAX s : un arrêt compté suffit)
		_ok = _ok and _arrets >= (1 if _quai else 2) and _vmax > minf(6.5, 0.9 * float(_lg.vitesse))
		if _quai:
			var bon: bool = _arrets_quai > 0 and _pire_quai <= 1.5
			print("%s à quai : %d arrêts suivis, écart maxi annonce − départ réel %.2f s" % ["[OK]  " if bon else "[ECHEC]", _arrets_quai, _pire_quai])
			_ok = _ok and bon
		print("%s %s : %d arrêts en %d s, vitesse maxi %.2f m/s" % ["[OK]  " if _ok else "[ECHEC]", _lg.name, _arrets, _duree, _vmax])
		_lg = null
		_suivante()


## Téléphérique à tracteur libre : par voie, la cabine, l'écart maxi sous le porteur et la garde au sol mini.
func _mesurer_tracteur() -> void:
	# (le tracteur libre est courbé par son nuanceur : sa hauteur dessinée est y_tracteur_libre, pas les sommets du tube)
	var L: float = float(_lg.call("longueur_h"))
	for montee in [true, false]:
		var x: float = float(_lg.call("_x_brin", montee))
		var ecart: float = 0.0
		var d_e: float = 0.0
		var garde: float = INF
		var d_g: float = 0.0
		var d: float = 0.0
		while d <= L:
			var y: float = float(_lg.call("y_tracteur_libre", d, montee))
			var e: float = float(_lg.call("y_cable", d, montee)) - y
			if e > ecart:
				ecart = e
				d_e = d
			var g: float = y - float(_lg.call("_sol", x, -d))
			if g < garde:
				garde = g
				d_g = d
			d += 8.0
		var vh: Array = _lg.get("_vehicules")
		print("  tracteur %s : cabines à %.0f / %.0f m ; jusqu'à %.1f m sous le porteur (d = %.0f m) ; garde au sol mini %.1f m (d = %.0f m)" % [
			"montée" if montee else "descente", float(vh[0][1]), float(vh[1][1]), ecart, d_e, garde, d_g])


## Petites cabines du pulsé : 4 places (ligne et véhicule), 4 passagers dessinés au plus, intérieur réduit.
func _controler_places() -> void:
	var vs: Array = _lg.get("_vehicules")
	var v0: VehiculeRemontee = vs[0][0]
	v0.poser_passagers(50, 3)
	var pax: int = int(v0.get("_pax_places"))
	var ok: bool = v0.places == 4 and int(_lg.call("places_vehicule")) == 4 and pax == 4 and (v0.petite_cabine() or String(v0.modele_cabine) == "cabine_ouverte")
	print("  places : véhicule %d, ligne %d, passagers dessinés %d, par banquette %d, petite cabine %s, intérieur %s — %s" % [
		v0.places, int(_lg.call("places_vehicule")), pax, v0.places_banquette(), str(v0.petite_cabine()),
		str(_lg.call("demi_interieur")), "OK" if ok else "ECHEC"])
	if not ok and bool(_lg.call("pulsee")):
		_ok = false


## Trajet à bord : le skieur s'assoit dans la cabine du milieu du premier train arrêté en gare aval, place 0.
func _suivre_a_bord() -> void:
	var rd: RemonteesDomaine = _main.remontees
	var vs: Array = _lg.get("_vehicules")
	var t: float = (_f - _t_mes) / 60.0
	if _bord.is_empty():
		var txt0: String = rd.texte_pulse()
		if txt0 != _txt_prec:
			print("  t=%.1f s, à pied à %.0f m de la gare aval : « %s »" % [t, rd.skieur.global_position.distance_to(_lg.global_position), txt0])
			_txt_prec = txt0
		if float(_lg.call("pulse_reprise")) <= 1.0:
			return
		for i in range(vs.size()):
			if _lg.zone_vehicule(i) == "gare_aval" and absf(float(vs[i][1]) - float(vs[0][1]) - float((_lg.get("_pulse_decalages") as PackedFloat64Array)[i])) < 1.0:
				var zv: Array = _lg.zone(float(vs[i][1]))
				if absf(float(zv[1]) - float(zv[2]) * 0.5) < 1.0:
					rd._asseoir_cabine(_lg, i, 0, "gare_aval", false)
					_bord = {"i": i, "ok": true, "hors": 0, "mesures": 0, "pire": 0.0}
					print("  t=%.1f s : assis dans la cabine %d (x = %.1f m de la gare de %.1f m), place 0" % [t, i, float(zv[1]), float(zv[2])])
					return
		return
	if bool(_bord.get("fini", false)):
		return
	var i2: int = int(_bord["i"])
	var v: VehiculeRemontee = vs[i2][0]
	var txt: String = rd.texte_pulse()
	if txt != _txt_prec:
		print("  t=%.1f s, cabine en %s, câble %.2f m/s : « %s »" % [t, _lg.zone_vehicule(i2), float(_lg.get("vitesse_reelle")), txt])
		_txt_prec = txt
	if rd.a_bord.is_empty():
		var zv2: Array = _lg.zone(float(vs[i2][1]))
		print("  t=%.1f s : sorti en %s (x = %.1f m de %.1f), câble à %.2f m/s, %d mesures à bord, %d hors de la caisse, écart maxi à la place %.3f m" % [
			t, String(zv2[0]), float(zv2[1]), float(zv2[2]), float(_lg.get("vitesse_reelle")), int(_bord["mesures"]), int(_bord["hors"]), float(_bord["pire"])])
		if float(_lg.get("vitesse_reelle")) > 1.0:
			print("[ECHEC] sorti d'une cabine qui roule à plus de 1 m/s")
			_bord["ok"] = false
		_bord["ok"] = bool(_bord["ok"]) and int(_bord["hors"]) == 0 and int(_bord["mesures"]) > 0
		_bord["fini"] = true
		return
	# bassin du joueur assis (son visuel) dans le repère du véhicule au repos, contre la place attendue et la caisse
	var sk: SkieurJoueur = rd.skieur
	var q: Vector3 = (v.get("_susp") as Node3D).global_transform.affine_inverse() * sk._visuel.global_position + v.pivot
	var att: Vector3 = v.place_assise(int(rd.a_bord[2]), bool(rd.a_bord[4])) + (Basis(Vector3.UP, PI) if bool(rd.a_bord[4]) else Basis.IDENTITY) * Vector3(0.0, 0.0, SkieurJoueur.RECUL_ASSIS)
	var e: Vector3 = v.echelle_caisse()
	var yb: float = -VehiculeRemontee.H_SUSP_CABINE - 0.10
	var dedans: bool = absf(q.x) < 1.23 * e.x - 0.25 and absf(q.z) < 0.84 * e.z - 0.10 and q.y > yb - 2.25 and q.y < yb
	_bord["mesures"] = int(_bord["mesures"]) + 1
	_bord["pire"] = maxf(float(_bord["pire"]), q.distance_to(att))
	if not dedans:
		_bord["hors"] = int(_bord["hors"]) + 1
	if (_f - _t_mes) % 600 == 0 or not dedans and int(_bord["hors"]) < 4:
		print("    bassin du joueur (repère du véhicule) %s, attendu %s, %s" % [str(q.snapped(Vector3.ONE * 0.01)), str(att.snapped(Vector3.ONE * 0.01)), "dans la caisse" if dedans else "HORS DE LA CAISSE"])


## À pied sur le quai, sans monter : texte de la ligne d'état chaque seconde d'arrêt ; au départ, chaque délai annoncé
## (« dans N s », arrondi à la seconde au-dessus) contre le temps réellement écoulé jusqu'au départ.
func _suivre_quai(v: float) -> void:
	var rd: RemonteesDomaine = _main.remontees
	var t: float = (_f - _t_mes) / 60.0
	if v <= 0.0:
		if (_f - _t_mes) % 60 == 0:
			var txt: String = rd.texte_pulse()
			var m: RegExMatch = RegEx.create_from_string("dans (\\d+) s").search(txt)
			print("  t=%.0f s, arrêt depuis %.1f s, joueur sur le quai %s : « %s »" % [t, float(_lg.get("_pulse_t_arret")),
				str(_lg.call("_joueur_quai_pulse")), txt])
			if m != null:
				_annonces.append([t, int(m.get_string(1)), txt])
		return
	if _annonces.is_empty():
		return
	# (départ : le train roule depuis cette image) ; annoncé N : départ attendu entre N − 1 et N s plus tard
	var pire: float = 0.0
	for a in _annonces:
		var reel: float = t - float(a[0])
		pire = maxf(pire, maxf(reel - float(a[1]), float(a[1]) - 1.0 - reel))
	print("  départ à t=%.1f s : %d annonces pendant l'arrêt, première « %s » à t=%.0f s ; écart maxi %.2f s" % [t, _annonces.size(),
		String(_annonces[0][2]), float(_annonces[0][0]), pire])
	_pire_quai = maxf(_pire_quai, pire)
	_arrets_quai += 1
	_annonces = []
