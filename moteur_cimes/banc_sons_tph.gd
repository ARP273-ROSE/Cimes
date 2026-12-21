## Banc des sons réels d'un téléphérique va-et-vient (prises tph_cabine, tph_quai_marche, tph_quai_effort) : à bord
## d'une cabine posée au quai aval, relève toutes les demi-secondes la vitesse vraie de la cabine, l'ouverture des portes,
## le son de cabine (volume, hauteur) et la gare la plus proche entendue (prise, volume, hauteur, couche d'accélération,
## distance). Déroulé : quai, départ, croisière, arrêt d'urgence, reprise, trajet accéléré (Engine.time_scale) jusqu'à
## ~45 s de l'arrivée, freinage, arrivée à quai. Le relevé (lignes « R ») sert aussi au mélange d'écoute
## (outils/ecoute_tph.py). On ne peut pas écouter : ce banc ne dit que des nombres.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sons_tph.gd -- --mode=normal --station=X.cimes --ligne=CLÉ
extends SceneTree

var _main: Node = null
var _f: int = 0
var _ok: bool = true
var _cle: String = ""
var _lg: Telepherique = null
var _etape: String = "station"
var _t: float = 0.0
var _t_etape: float = 0.0
var _t_ech: float = 0.0
var _t0_ms: int = 0
var _croisiere: float = 0.0
var _rel: Array = []          # [t, étape, v, portes, son cabine, vol, hauteur, son gare, vol, hauteur, effort dB, distance]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
	print("BANC_SONS_TPH : départ (ligne « %s »)" % _cle)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_t0_ms = Time.get_ticks_msec()
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK] " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _fin() -> void:
	Engine.time_scale = 1.0
	_bilan()
	print("BANC_SONS_TPH " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_etape = "fin"


func _aller(e: String) -> void:
	print("  — %s à t=%.1f s —" % [e, _t])
	_etape = e
	_t_etape = 0.0


func _tick() -> void:
	_f += 1
	if _etape == "fin":
		return
	var ms: int = Time.get_ticks_msec() - _t0_ms
	if ms > 40 * 60 * 1000:
		_verif("banc fini dans le temps", false, "étape %s" % _etape)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if ms > 60 * 1000 and _etape == "station":
			_verif("station chargée en moins d'une minute", false)
			_fin()
		return
	if _etape == "station":
		if not _main.mode_skieur:
			_main.basculer_skieur()
		_aller("remontees")
		return
	var rd: RemonteesDomaine = _main.remontees
	if rd == null or not rd.pret:
		return
	if _lg == null:
		var noms: Array = []
		for e in rd.lignes:
			if e[0] is Telepherique:
				noms.append(String(e[0].name))
				if String(e[0].name) == _cle:
					_lg = e[0]
		if _lg == null:
			_verif("ligne %s trouvée" % _cle, false, "téléphériques : %s" % ", ".join(noms))
			_fin()
			return
		_main.aller_a_remontee(_lg)
		_aller("attente")
		return
	var sons: SonsRemontees = rd.sons
	var dt: float = 1.0 / 60.0 * Engine.time_scale
	_t += dt
	_t_etape += dt
	if _etape == "attente":
		if not bool(_lg.get("pret")):
			return
		# cabine au quai aval, portes ouvertes : on y monte ; départ avancé (12 s d'attente au plus)
		if _lg._phase == "quai" and _lg.portes_ouvertes():
			for i in range(_lg.nombre_vehicules()):
				if _lg.zone_vehicule(i) == "gare_aval":
					rd._asseoir_cabine(_lg, i, 2, "gare_aval", false)
					_lg._t_quai = minf(_lg._t_quai, 12.0)
					_aller("quai")
					return
		if _t_etape > 900.0:
			_verif("cabine au quai aval en moins de 15 min", false)
			_fin()
		return
	var v: float = absf(_lg._v)
	match _etape:
		"quai":
			if _lg._phase == "route":
				_aller("depart")
		"depart":
			if v >= _lg.vitesse * 0.97:
				_croisiere += dt
			if _croisiere > 10.0 or _t_etape > 90.0:
				_lg.arret_urgence()
				_aller("urgence")
		"urgence":
			if v < 0.02 and _t_etape > 6.0:
				_releve(sons)
				_lg.etat = "marche"
				_croisiere = 0.0
				_aller("reprise")
		"reprise":
			if v >= _lg.vitesse * 0.97:
				_croisiere += dt
			if _croisiere > 6.0 or _t_etape > 60.0:
				Engine.time_scale = 8.0
				_aller("trajet_accelere")
		"trajet_accelere":
			var reste: float = sons._tph_reste(_lg)
			if (reste > 0.0 and reste < 45.0) or _lg._phase == "quai":
				Engine.time_scale = 1.0
				# (sans carte son, une prise ponctuelle avance au temps de l'horloge, pas à celui du jeu accéléré : le
				# croisement lancé au milieu du trajet jouerait encore ici et baisserait l'ambiance ; on l'arrête)
				sons._coup3s.stop()
				sons._coup3s_b.stop()
				_aller("arrivee")
		"arrivee":
			if _lg._phase == "quai" and _t_etape > 8.0 and _lg.ouverture_portes() > 0.99:
				_releve(sons)
				_fin()
				return
	_t_ech -= dt
	if _t_ech <= 0.0 and Engine.time_scale <= 1.0:
		_t_ech = 0.5
		_releve(sons)


## Nom de la prise jouée (les boucles sont des copies sans chemin : on la cherche parmi les sons chargés).
func _nom(sons: SonsRemontees, st: AudioStream) -> String:
	if st == null:
		return "-"
	for k in sons._sons:
		if sons._sons[k] == st:
			return String(k)
	return st.resource_path.get_file().get_basename()


func _releve(sons: SonsRemontees) -> void:
	var cab: String = _nom(sons, sons._ligne.stream)
	var sk: Vector3 = _main.skieur.global_position
	var best: Array = ["-", -60.0, 1.0, -60.0, 0.0]
	var d_min: float = INF
	for k in range(sons._gares.size()):
		var e: Array = sons._gares[k]
		var p3: AudioStreamPlayer3D = e[0]
		if e[1] == null or not p3.playing:
			continue
		var d: float = p3.global_position.distance_to(sk)
		if d < d_min:
			d_min = d
			var ef: AudioStreamPlayer3D = sons._efforts[k]
			best = [_nom(sons, p3.stream), p3.volume_db,
				p3.pitch_scale, ef.volume_db if ef.playing else -60.0, d]
	var r: Array = [_t, _etape, absf(_lg._v), _lg.ouverture_portes(), cab, sons._ligne.volume_db if sons._ligne.playing else -60.0,
		sons._ligne.pitch_scale] + best
	_rel.append(r)
	# prises ponctuelles en cours (passage de pylône, croisement, arrivée) : nom@position de lecture (s)
	var coups: Array = []
	for c in [sons._coup3s, sons._coup3s_b]:
		if (c as AudioStreamPlayer).playing:
			coups.append("%s@%.2f" % [_nom(sons, c.stream), (c as AudioStreamPlayer).get_playback_position()])
	print(("R %7.2f %-15s v=%5.2f portes=%.2f cab=%s %6.1f dB h=%.3f gare=%s %6.1f dB h=%.3f effort=%6.1f dB d=%6.1f m" % r)
		+ " coups=" + (",".join(coups) if not coups.is_empty() else "-"))


func _bilan() -> void:
	if _rel.is_empty():
		_verif("relevés", false)
		return
	var vmax: float = _lg.vitesse
	var crois: Array = _rel.filter(func(x): return x[1] == "depart" and float(x[2]) > vmax * 0.97)
	var lent: Array = _rel.filter(func(x): return x[1] == "depart" and float(x[2]) > 0.5 and float(x[2]) < vmax * 0.4)
	_verif("cabine : son réel tph_cabine joué", _rel.any(func(x): return x[4] == "tph_cabine"))
	if not crois.is_empty() and not lent.is_empty():
		_verif("départ : en cabine, plus fort et plus aigu en croisière qu'à moins de 40 % de la vitesse",
			float(crois[-1][5]) > float(lent[0][5]) + 3.0 and float(crois[-1][6]) > float(lent[0][6]) + 0.1,
			"%.1f dB / %.2f contre %.1f dB / %.2f" % [float(crois[-1][5]), float(crois[-1][6]), float(lent[0][5]), float(lent[0][6])])
	var mono: bool = true
	var prec: Array = []
	for x in _rel:
		if x[1] != "depart" or float(x[2]) < 0.5:
			continue
		if not prec.is_empty() and float(x[2]) > float(prec[2]) + 0.05 and float(x[6]) < float(prec[6]) - 0.001:
			mono = false
		prec = x
	_verif("départ : la hauteur du son de cabine croît avec la vitesse", mono)
	var urg: Array = _rel.filter(func(x): return x[1] == "urgence")
	if not urg.is_empty():
		_verif("arrêt d'urgence : cabine arrêtée, son de cabine en retrait (≤ −15 dB)", float(urg[-1][2]) < 0.05 and float(urg[-1][5]) <= -15.0,
			"%.2f m/s, %.1f dB" % [float(urg[-1][2]), float(urg[-1][5])])
	var arr: Array = _rel.filter(func(x): return x[1] == "arrivee")
	if arr.size() > 4:
		var a0: Array = arr[mini(4, arr.size() - 1)]      # (après le retour du volume au sortir du trajet accéléré)
		var lentes: Array = arr.filter(func(x): return float(x[2]) > 0.2 and float(x[2]) < float(a0[2]) * 0.5)
		if not lentes.is_empty():
			_verif("arrivée : le son de cabine baisse et descend avec la vitesse", float(lentes[0][5]) < float(a0[5]) - 3.0 and float(lentes[0][6]) < float(a0[6]) - 0.05,
				"%.2f m/s %.1f dB / %.2f → %.2f m/s %.1f dB / %.2f" % [float(a0[2]), float(a0[5]), float(a0[6]), float(lentes[0][2]), float(lentes[0][5]), float(lentes[0][6])])
		var q: Array = _rel.filter(func(x): return String(x[7]) == "tph_quai_marche")
		_verif("gares : prise réelle du quai entendue (tph_quai_marche)", not q.is_empty())
	var dep: Array = _rel.filter(func(x): return x[1] == "depart" and String(x[7]) == "tph_quai_marche" and float(x[2]) > 0.3)
	if dep.size() > 2:
		_verif("départ vu du quai : hauteur de la gare = vitesse vraie (±0,05)", dep.all(func(x): return absf(float(x[9]) - clampf(float(x[2]) / vmax, 0.2, 1.1)) < 0.05))
		_verif("départ : couche d'accélération de la gare entendue", dep.any(func(x): return float(x[10]) > -40.0))
