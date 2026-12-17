## Banc du balancement des véhicules (chantier « mécanismes réels », 0014b). Par ligne (--lignes), sans le vent puis
## avec : pleine marche, arrêt d'urgence, arrêt de 60 s, reprise. Véhicules en ligne posés (pas les guidés en gare) :
##   - marche sans vent : balancement maxi longitudinal (phi) et latéral (psi), loin et près des pylônes (±12 m) ;
##   - marche avec le vent du jeu (LigneRemontee.vent_monde) : psi moyen et maxi, comparés à l'équilibre statique
##     atan(k·v²/(m·g)) au vent moyen de travers ; phi moyen (vent de face et vitesse propre) ;
##   - arrêt d'urgence sans vent : balancement maxi au freinage puis, câble arrêté, lâcher libre du véhicule qui
##     balance le plus : période mesurée (attendue 2π·√(L/g)) et amortissement réduit ζ par le décrément logarithmique
##     des crêtes successives (ζ = ln(A0/An) / (2π·n)), comparé au ζ propre du véhicule ;
##   - passage en gare : balancement maxi des véhicules guidés (zone de gare) pendant la marche sans vent.
## Échec : valeur non finie, période à plus de 15 % de la théorie, butée de ±0,6 rad atteinte en ligne en marche ou à la
## reprise (au freinage d'urgence, relevée seulement).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_balancement.gd -- --mode=normal --station=X.cimes
##       --lignes=clé1,clé2 [--sans-noyau]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _phase: String = ""
var _tp: int = 0
var _debut: int = 0
var _m: Dictionary = {}               # mesures de la phase
var _suivi: int = -1                  # véhicule suivi au lâcher
var _serie: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _suivante() -> void:
	LigneRemontee.vent_actif = false
	if _a_faire.is_empty():
		print("BANC_BALANCEMENT " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		_lg = null
		return
	_lg = _a_faire.pop_front()
	_phase = "attente"
	_tp = 0
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _changer(p: String) -> void:
	_phase = p
	_tp = 0
	_prec = {}
	_m = {"phi": 0.0, "psi": 0.0, "phi_pyl": 0.0, "psi_pyl": 0.0, "gare": 0.0, "n": 0, "s_psi": 0.0, "s_phi": 0.0,
		"s_vent": 0.0, "butee": 0, "nan": 0}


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
			_verif("lignes trouvées", false, "%d sur %d" % [_a_faire.size(), _seules.size()])
		_suivante()
		return
	if _lg == null:
		return
	if not _lg.pret:
		if Time.get_ticks_msec() - _debut > 300000:
			_verif("%s prête" % _lg.name, false, "pas prête après 300 s")
			_lg = null
			_suivante()
		return
	_tp += 1
	var v: float = _lg.vitesse_reelle
	match _phase:
		"attente":
			if _tp == 1:
				LigneRemontee.vent_actif = false
				var v0: VehiculeRemontee = _lg._vehicules[0][0]
				print("%s : %d véhicules, famille %s, pendule %.2f m (période théorique %.2f s), masse %.0f kg, ζ propre %.4f, noyau %s" % [
					_lg.name, _lg._vehicules.size(), v0.famille, v0.longueur_pendule, _periode(v0), v0.masse,
					float(v0.call("zeta_propre")) if v0.has_method("zeta_propre") else clampf(v0.amortissement() / v0.masse, 0.02, 0.30),
					str(_lg._noyau != null and _lg._noyau_valide())])
				if _lg.etat != "marche":
					_lg.etat = "marche"
			var lance: bool = v >= 0.9 * _lg.vitesse
			if _lg.pulsee():
				lance = lance and _lg._pulse_t_trajet > 15.0
			if lance and _tp > 60 * 20:
				_changer("calme")
			elif _tp > 60 * 400:
				_verif("%s lancée" % _lg.name, false, "jamais à pleine vitesse")
				_suivante()
		"calme":
			_mesurer()
			if _tp >= 60 * 40:
				print("  marche sans vent (40 s) : phi maxi %.2f° (près des pylônes %.2f°, à moins de 25 m des gares %.2f°), psi maxi %.2f° (près des pylônes %.2f°) ; en gare (guidés) maxi %.2f°" % [
					_m["phi"], _m["phi_pyl"], float(_m.get("phi_bout", 0.0)), _m["psi"], _m["psi_pyl"], _m["gare"]])
				var np: int = int(_m.get("n_pince", 0))
				print("  passages gare / ligne : %d ; saut de dphi au passage moyen %.4f rad/s, maxi %.4f rad/s (sans noyau seulement)" % [
					np, float(_m.get("s_saut", 0.0)) / maxi(np, 1), float(_m.get("saut_pince", 0.0))])
				_bornes("marche sans vent")
				LigneRemontee.vent_actif = true
				_changer("vent")
		"vent":
			_mesurer()
			# (pulsée : l'arrêt d'urgence attend que le convoi roule à pleine vitesse, pas son arrêt en gare)
			var roule: bool = v >= 0.9 * _lg.vitesse and (not _lg.pulsee() or _lg._pulse_t_trajet > 10.0)
			if _tp >= 60 * 60 and (roule or _tp > 60 * 400):
				var n: int = maxi(int(_m["n"]), 1)
				var vt: float = float(_m["s_vent"]) / n
				var v0: VehiculeRemontee = _lg._vehicules[0][0]
				var k: float = _lg._aire_vent()
				var eq: float = rad_to_deg(atan(k * vt * absf(vt) / (v0.masse * 9.81)))
				print("  marche avec vent (60 s) : vent de travers moyen %.1f m/s → psi moyen %.2f° (équilibre statique au vent moyen, véhicule vide : %.2f°), maxi %.2f° ; phi moyen %.2f°, maxi %.2f°" % [
					vt, float(_m["s_psi"]) / n, eq, _m["psi"], float(_m["s_phi"]) / n, _m["phi"]])
				_bornes("marche avec vent")
				LigneRemontee.vent_actif = false
				print("  t=%.1f s : ARRÊT D'URGENCE à %.2f m/s" % [_f / 60.0, v])
				_lg.arret_urgence()
				_changer("urgence")
		"urgence":
			_mesurer()
			if v <= 0.0 and _suivi < 0:
				# câble arrêté : le véhicule en ligne qui balance le plus, suivi en lâcher libre
				var best: float = -1.0
				for i in range(_lg._vehicules.size()):
					var vh: VehiculeRemontee = _lg._vehicules[i][0]
					if String(_lg.zone(float(_lg._vehicules[i][1]))[0]) == "ligne" and absf(vh.phi) + absf(vh._dphi) > best:
						best = absf(vh.phi) + absf(vh._dphi)
						_suivi = i
				print("  arrêté en %.2f s : phi maxi au freinage %.2f°, psi %.2f° ; véhicule suivi %d" % [_tp / 60.0, _m["phi"], _m["psi"], _suivi])
				# (au freinage, la butée de calcul est relevée sans échec : l'à-coup vient du mode élastique du câble)
				print("  freinage : %d images en butée de calcul (±0,6 rad) en ligne" % int(_m["butee"]))
				_serie = PackedFloat32Array()
				_changer("lacher")
		"lacher":
			if _suivi >= 0:
				var vh: VehiculeRemontee = _lg._vehicules[_suivi][0]
				_serie.append(vh.phi)
			if _tp >= 60 * 60:
				_analyser()
				_suivi = -1
				_lg.rearmer()
				_lg.demarrer()
				_changer("reprise")
		"reprise":
			_mesurer()
			if _tp >= 60 * 25:
				print("  reprise : v = %.2f m/s, phi maxi %.2f°" % [v, _m["phi"]])
				_bornes("reprise")
				_suivante()


func _periode(vh: VehiculeRemontee) -> float:
	return TAU * sqrt(vh.longueur_pendule / 9.81)


var _prec: Dictionary = {}


func _mesurer() -> void:
	var pyl: PackedFloat32Array = PackedFloat32Array()      # (distances horizontales des pylônes depuis la gare aval)
	for p in _lg.pylones:
		pyl.append(float(p["d"]))
	for i in range(_lg._vehicules.size()):
		var vh: VehiculeRemontee = _lg._vehicules[i][0]
		if not vh.visible:
			continue
		var s: float = float(_lg._vehicules[i][1])
		if not (is_finite(vh.phi) and is_finite(vh.psi)):
			_m["nan"] = int(_m["nan"]) + 1
			continue
		var ph: float = rad_to_deg(absf(vh.phi))
		var ps: float = rad_to_deg(absf(vh.psi))
		# (sans noyau C++ : saut de la vitesse angulaire du pendule au passage gare / ligne — secousse de la pince)
		var zg: bool = String(_lg.zone(s)[0]) != "ligne"
		var dp: float = float(vh.get("_dphi"))
		if _prec.has(i) and bool(_prec[i][0]) != zg:
			var saut: float = absf(dp - float(_prec[i][1]))
			_m["n_pince"] = int(_m.get("n_pince", 0)) + 1
			_m["saut_pince"] = maxf(float(_m.get("saut_pince", 0.0)), saut)
			_m["s_saut"] = float(_m.get("s_saut", 0.0)) + saut
		_prec[i] = [zg, dp]
		if zg:
			_m["gare"] = maxf(float(_m["gare"]), maxf(ph, ps))
			continue
		if absf(vh.phi) >= 0.599 or absf(vh.psi) >= 0.599:
			_m["butee"] = int(_m["butee"]) + 1
		var pres: bool = false
		for a in pyl:
			if absf(-vh.position.z - a) < 12.0:
				pres = true
				break
		# (sortie et entrée de gare, à moins de 25 m du bout de la ligne : secousse de la pince)
		var dz: float = -vh.position.z
		if dz < 25.0 or dz > _lg.longueur_h() - 25.0:
			_m["phi_bout"] = maxf(float(_m.get("phi_bout", 0.0)), ph)
		if pres:
			_m["phi_pyl"] = maxf(float(_m["phi_pyl"]), ph)
			_m["psi_pyl"] = maxf(float(_m["psi_pyl"]), ps)
		_m["phi"] = maxf(float(_m["phi"]), ph)
		_m["psi"] = maxf(float(_m["psi"]), ps)
		_m["n"] = int(_m["n"]) + 1
		_m["s_psi"] = float(_m["s_psi"]) + rad_to_deg(vh.psi)
		_m["s_phi"] = float(_m["s_phi"]) + rad_to_deg(vh.phi)
		_m["s_vent"] = float(_m["s_vent"]) + absf((vh.transform.basis.inverse() * _lg._vent_local).x)


func _bornes(quoi: String) -> void:
	_verif("%s %s : angles finis, pas en butée en ligne" % [_lg.name, quoi], int(_m["nan"]) == 0 and int(_m["butee"]) == 0,
		"%d non finis, %d images en butée" % [int(_m["nan"]), int(_m["butee"])])


## Crêtes de phi (maxima locaux de |phi| entre deux passages par zéro) → période et ζ.
func _analyser() -> void:
	if _suivi < 0 or _serie.size() < 120:
		_verif("%s lâcher libre" % _lg.name, false, "pas de véhicule en ligne suivi")
		return
	var vh: VehiculeRemontee = _lg._vehicules[_suivi][0]
	var cretes: Array = []          # [image, amplitude]
	var zeros: Array = []
	var deb: int = 0
	for k in range(1, _serie.size()):
		if signf(_serie[k]) != signf(_serie[k - 1]) and _serie[k - 1] != 0.0:
			zeros.append(k)
			var a: float = 0.0
			var ka: int = deb
			for j in range(deb, k):
				if absf(_serie[j]) > a:
					a = absf(_serie[j])
					ka = j
			if deb > 0:
				cretes.append([ka, a])
			deb = k
	var t_th: float = _periode(vh)
	if zeros.size() < 5 or cretes.size() < 4:
		_verif("%s lâcher libre : oscillation mesurable" % _lg.name, false, "%d passages par zéro en 60 s, amplitude de départ %.2f°" % [
			zeros.size(), rad_to_deg(absf(_serie[0]))])
		return
	var t_mes: float = 2.0 * float(int(zeros[-1]) - int(zeros[0])) / (zeros.size() - 1) / 60.0
	var n: int = cretes.size() - 1
	var a0: float = float(cretes[0][1])
	var an: float = float(cretes[-1][1])
	# (crêtes d'une demi-période : n demi-périodes → ln(A0/An) = ζ·π·n)
	var zeta: float = log(a0 / maxf(an, 1e-6)) / (PI * n)
	print("  lâcher libre (60 s, câble arrêté, sans vent) : amplitude %.2f° → %.2f° en %d demi-périodes ; période %.2f s (théorie %.2f s) ; ζ mesuré %.4f (ζ propre %.4f, le reste : l'air)" % [
		rad_to_deg(a0), rad_to_deg(an), n, t_mes, t_th, zeta,
		float(vh.call("zeta_propre")) if vh.has_method("zeta_propre") else clampf(vh.amortissement() / vh.masse, 0.02, 0.30)])
	_verif("%s période du balancement" % _lg.name, absf(t_mes - t_th) < 0.15 * t_th, "%.2f s pour %.2f s" % [t_mes, t_th])
