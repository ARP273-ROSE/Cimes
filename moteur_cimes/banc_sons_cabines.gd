## Banc des sons d'une télécabine débrayable moderne (demande du 21/12/2026) : on ne peut pas écouter, il vérifie QUAND
## chaque prise part et de quelle hauteur, contre les cabines du jeu.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sons_cabines.gd -- --mode=normal --station=X --ligne=CLÉ
## 1. À pied, au pied de la gare aval : une prise par cabine qui entre, une par cabine qui sort, portes comprises, et le
##    claquement à l'instant où les portes finissent de se fermer. 2. Arrêt commandé puis reprise : la note de la gare
##    descend et remonte avec le câble. 3. À bord : ouverture, fermeture, lanceur, ligne.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _f0: int = 0
var _cle: String = ""
var _ok: bool = true
var _etape: int = 0
var _t: float = 0.0
var _lg: LigneRemontee = null
var _av: Dictionary = {}
var _vrais: Dictionary = {"entre": 0, "sort": 0, "ferme": 0, "ouvre": 0}
var _claq: Array = []
var _notes: Array = []
var _effort: float = 0.0
var _cab: int = -1
var _prises: Array = []
var _nid: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK]    " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _fin() -> void:
	_etape = 99
	print("BANC_SONS_CABINES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _nb(son: String) -> int:
	return SonsRemontees.journal.filter(func(e: Array) -> bool: return e[1] == son and e[2] == String(_lg.name)).size()


func _tick() -> void:
	_f += 1
	if _etape == 99:
		return
	if Time.get_ticks_msec() > 9 * 60 * 1000:
		_verif("banc fini dans le temps", false, "étape %d" % _etape)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _etape == 0:
		if not _main.mode_skieur:
			_main.basculer_skieur()
		_etape = 1
		_f0 = _f
		return
	if _f < _f0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var rd: RemonteesDomaine = _main.remontees
	var so: SonsRemontees = rd.sons
	if _etape == 1:
		for e in rd.lignes:
			if String(e[0].name) == _cle:
				_lg = e[0]
		_verif("ligne trouvée", _lg != null, _cle)
		if _lg == null:
			_fin()
			return
		_main.aller_a_remontee(_lg)
		_etape = 2
		return
	if _etape == 2:
		if not _lg.pret:
			return
		print("  %s : %d places, %d, prises « %s », gare %.1f m, contour %.2f m/s" % [_cle, _lg.places_tc(), _lg.annee, so._prises(_lg), _lg.l_gare, _lg.v_embarquement])
		_verif("prises faites depuis le quai", so._prises(_lg) in SonsRemontees.PREFS_QUAI)
		_etape = 3
		_t = 0.0
		return
	_t += 1.0 / 60.0
	if _etape == 3:
		# (le temps que la dépose finisse et que la gare soit choisie)
		if _t < 12.0:
			return
		SonsRemontees.journal.clear()
		SonsRemontees.journaliser = true
		_etape = 4
		_t = 0.0
		_av.clear()
		return
	if _etape == 4:
		_compter(so)
		if _t >= 60.0:
			_bilan_dehors()
			_lg.arret_urgence()
			_etape = 5
			_t = 0.0
		return
	if _etape == 5:
		_relever(so)
		if _lg.vitesse_reelle <= 0.0 and _t > 3.0 and _t < 100.0:
			print("  arrêt en %.1f s ; réarmement puis remise en route" % _t)
			_lg.rearmer()
			_lg.demarrer()
			_t = 100.0
		if (_t > 103.0 and _lg.regime() > 0.98) or _t > 260.0:
			_bilan_notes()
			_etape = 6
			_t = 0.0
			SonsRemontees.journal.clear()
		return
	if _etape == 6:
		if _cab < 0:
			for i in range(_lg.nombre_vehicules()):
				var z: Array = _lg.zone(_lg._vehicules[i][1])
				if z[0] == "gare_aval" and float(z[1]) > LigneRemontee.L_FREIN + 3.0 and float(z[1]) < float(z[2]) * 0.5:
					rd._asseoir_cabine(_lg, i, 0, "gare_aval", false)
					_cab = i
					_t = 0.0
					break
			if _t > 60.0:
				_verif("assis dans une cabine en gare", false)
				_fin()
			return
		var pg: String = so._prises(_lg)
		var nom: String = "(gare, portes ouvertes)" if so._portes_bord > 0.5 and so._ligne.volume_db < -45.0 else ""
		for k in so._sons:
			if nom == "" and so._ligne.playing and so._ligne.volume_db > -45.0 and so._ligne.stream == so._sons[k]:
				nom = k
		if nom != "" and (_prises.is_empty() or _prises[-1] != nom):
			_prises.append(nom)
			print("  %6.1f s, à bord : %s, gare étouffée de %.0f dB" % [_t, nom, so._etouffe()])
		for c in [so._coup3s, so._coup3s_b]:
			for k in [pg + "_portes_ferme", pg + "_lanceur_acc"]:
				if so._sons.has(k) and c.playing and c.stream == so._sons[k] and not (k in _prises):
					_prises.insert(maxi(_prises.size() - 1, 0), k)
					print("  %6.1f s, à bord : coup %s, x %.2f, portes %.2f" % [_t, k, _lg.zone(_lg._vehicules[_cab][1])[1], so._portes_bord])
		if (pg + "_ligne") in _prises or _t > 240.0:
			for k in ["(gare, portes ouvertes)", pg + "_gare", pg + "_lanceur_acc", pg + "_ligne"] + (["tcdm_portes_ferme"] if pg == "tcdm" else []):
				_verif("à bord : " + k, k in _prises)
			_verif("en ligne, la gare est étouffée", so._etouffe() > 10.0)
			# annonce de bord au départ : sur les seules lignes qui en ont une (SonsRemontees.ANNONCES_DEPART)
			var an: String = SonsRemontees.annonce_de(_lg.nom_ligne)
			var joue: bool = so._annonce != null and so._annonce.playing
			if an != "" and ResourceLoader.exists(SonsRemontees.DOSSIER + an + ".ogg"):
				_verif("annonce de bord « %s » lancée à la sortie de la gare aval" % an, joue and so._annonce.volume_db == SonsRemontees.VOLUME_ANNONCE,
						"%.1f s de %.1f, %.0f dB" % [so._annonce.get_playback_position() if joue else -1.0, so._annonce.stream.get_length() if joue else 0.0, SonsRemontees.VOLUME_ANNONCE])
			else:
				_verif("pas d'annonce de bord sur cette ligne (« %s »)" % _lg.nom_ligne, not joue)
			_fin()


func _compter(so: SonsRemontees) -> void:
	for i in range(_lg.nombre_vehicules()):
		var z: Array = _lg.zone(_lg._vehicules[i][1])
		var po: float = 0.0 if z[0] == "ligne" else SonsRemontees.ouverture_portes(z[1], z[2])
		var xs: float = float(z[2]) - LigneRemontee.L_FREIN - _lg.avance_lanceur(String(z[0]), z[2])
		if _av.has(i):
			var a: Array = _av[i]
			if a[0] == "ligne" and z[0] != "ligne":
				_vrais["entre"] += 1
			elif z[0] != "ligne" and float(a[1]) < xs and float(z[1]) >= xs:
				_vrais["sort"] += 1
			if float(a[2]) <= 0.0 and po > 0.0:
				_vrais["ouvre"] += 1
			if float(a[2]) > 0.0 and po <= 0.0:
				_vrais["ferme"] += 1
				# instant du claquement : départ de la prise + T_CLAQUEMENT
				for e in SonsRemontees.journal:
					if e[1] == "ferme" and int(e[3]) == i:
						_claq.append(float(e[0]) + SonsRemontees.T_CLAQUEMENT - so._t)
		_av[i] = [z[0], z[1], po]


func _bilan_dehors() -> void:
	print("  60 s à pied, deux gares confondues, cabines du jeu : %s" % str(_vrais))
	for k in _vrais:
		if k in ["ferme", "ouvre"] and _main.remontees.sons._prises(_lg) != "tcdm":
			continue
		_verif("dehors, « %s » : une prise par cabine (à une près, bords de la mesure)" % k, int(_vrais[k]) > 0 and absi(int(_vrais[k]) - _nb(k)) <= 1, "%d pour %d" % [_nb(k), int(_vrais[k])])
	if _main.remontees.sons._prises(_lg) != "tcdm":
		return
	var pire: float = 0.0
	for c in _claq:
		pire = maxf(pire, absf(c))
	_verif("claquement des portes à moins de 0,1 s de leur fermeture", not _claq.is_empty() and pire < 0.1, "%d fermetures, écart au plus %.3f s" % [_claq.size(), pire])


func _relever(so: SonsRemontees) -> void:
	for k in range(so._gares.size()):
		if so._gares[k][1] == _lg:
			var p: AudioStreamPlayer3D = so._gares[k][0]
			_effort = maxf(_effort, so._part_effort(k))
			_nid -= 1.0 / 60.0
			if p.playing:
				_notes.append([_lg.regime(), p.pitch_scale, p.volume_db])
				if _nid <= 0.0:
					_nid = 2.0
					print("  câble %.2f, hauteur %.2f, %.1f dB, part en accélération %.2f" % [_lg.regime(), p.pitch_scale, p.volume_db, so._part_effort(k)])
			return


func _bilan_notes() -> void:
	var pire: float = 0.0
	var bas: float = 1.0
	for n in _notes:
		if float(n[0]) > 0.2:
			pire = maxf(pire, absf(float(n[0]) - float(n[1])))
			bas = minf(bas, float(n[1]))
	_verif("arrêt et reprise : la note de la gare suit la vitesse du câble", _notes.size() > 60 and pire < 0.03 and bas < 0.5, "écart au plus %.3f, note la plus basse %.2f" % [pire, bas])
	if _main.remontees.sons._prises(_lg) != "tcdm":
		return
	_verif("arrêt et reprise : prise en accélération entendue", _effort > 0.9, "part au plus %.2f" % _effort)
