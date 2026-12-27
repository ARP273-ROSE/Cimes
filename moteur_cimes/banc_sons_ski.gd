## Banc des sons de ski (demande du 21/12/2026) : on ne peut pas écouter, il fait skier le skieur du jeu et relève ce que
## SonsSki mélange (niveau de chaque prise, hauteur, vent) contre le mouvement.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sons_ski.gd -- --mode=normal --station=X
## À plat de 0 à pleine vitesse, virages, chasse-neige tenu, freinage jusqu'à l'arrêt, dérapage, saut, à bord d'une
## remontée. Une ligne « S … » toutes les deux images : de quoi refaire le mélange hors du jeu (outils/ecoute_ski.py).
extends SceneTree

const PHASES: Array = ["plat", "virages", "chasse", "freinage", "derapage", "saut", "bord"]
const V0: Dictionary = {"plat": 0.0, "virages": 11.0, "chasse": 2.5, "freinage": 15.0, "derapage": 12.0, "saut": 14.0, "bord": 12.0}
const DUREE: Dictionary = {"plat": 26.0, "virages": 16.0, "chasse": 10.0, "freinage": 22.0, "derapage": 5.0, "saut": 5.0, "bord": 4.0}
const CHARGE_MAX_MS: int = 75 * 1000     # station pas chargée d'ici là : échec, sans attendre la fin du délai
const PAS_MAX_DB: float = 6.0            # saut de niveau permis d'une image à l'autre quand le son est audible

var _main: Node = null
var _f: int = 0
var _f0: int = -1
var _k: int = -1
var _t: float = 0.0
var _ok: bool = true
var _fini: bool = false
var _dep: Vector3 = Vector3.ZERO
var _cap: float = 0.0
var _r: Dictionary = {}                  # phase → [[t, v, a_virage, a_neige, biais, air, vent_db, niveau, amp, en_vol], …]
var _us: PackedFloat32Array = PackedFloat32Array()
var _dormir: int = 0
var _sauts: Array = []


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK]    " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _fin() -> void:
	_fini = true
	Prof.actif = false
	print("BANC_SONS_SKI " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## Une pente droite et régulière, sur une piste : 500 m dans la ligne de pente, entre 9 et 24°.
func _chercher(relief: ReliefBuilder) -> bool:
	var mieux: float = INF
	for ax in _main.domaine._axes:
		for i in range(0, ax.size(), 3):
			var q: Vector2 = ax[i]
			if not relief.dans_le_bloc(q.x, q.y):
				continue
			var e: float = 15.0
			var g: Vector2 = Vector2(relief.hauteur_sol(q.x + e, q.y) - relief.hauteur_sol(q.x - e, q.y),
				relief.hauteur_sol(q.x, q.y + e) - relief.hauteur_sol(q.x, q.y - e)) / (2.0 * e)
			if g.length() < 0.2 or g.length() > 0.4:
				continue
			var d: Vector2 = -g.normalized()
			var y: float = relief.hauteur_sol(q.x, q.y)
			var pire: float = 0.0
			for j in range(1, 34):
				var p2: Vector2 = q + d * 15.0 * j
				if not relief.dans_le_bloc(p2.x, p2.y):
					pire = INF
					break
				var y2: float = relief.hauteur_sol(p2.x, p2.y)
				pire = maxf(pire, absf((y - y2) / 15.0 - 0.27))
				y = y2
			if pire < mieux:
				mieux = pire
				_dep = Vector3(q.x, relief.hauteur_sol(q.x, q.y), q.y)
				_cap = atan2(-d.x, -d.y)
	print("  pente de départ : écart à 15° d'au plus %.0f %% de pente sur 500 m" % (mieux * 100.0))
	return mieux < 0.2


func _tick() -> void:
	_f += 1
	if _fini:
		return
	if Time.get_ticks_msec() > 20 * 60 * 1000:
		_verif("banc fini dans le temps", false, "phase %d" % _k)
		_fin()
		return
	var relief = _main.get("relief")
	if _f0 < 0 and Time.get_ticks_msec() > CHARGE_MAX_MS:
		_fini = true
		print("[ECHEC] station chargée en moins de %d s" % (CHARGE_MAX_MS / 1000))
		print("BANC_SONS_SKI ECHEC")
		# (sortie directe : les scripts du jeu peuvent être ceux qui ne se chargent pas)
		quit(1)
		return
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.domaine == null or _main.domaine._axes.is_empty() or _main.sons_ski == null:
		return
	var sk: SkieurJoueur = _main.skieur
	var so: SonsSki = _main.sons_ski
	if _f0 < 0:
		_f0 = _f
		if not _chercher(relief):
			_verif("une pente régulière dans la station", false)
			_fin()
			return
		sk.activer(_dep + Vector3(0, 0.3, 0), _cap)
		return
	if _f < _f0 + 240:
		return
	if _k < 0 or _t >= float(DUREE[PHASES[_k]]):
		_k += 1
		if _k >= PHASES.size():
			_bilan()
			return
		_partir(sk)
		return
	_t += 1.0 / 60.0
	var ph: String = PHASES[_k]
	var a: Array = [_t, so.v, absf(so.a_virage), so.a_neige, rad_to_deg(so.biais), so.air, SonsSkieur.vent_db, so.niveau(), so.amp.duplicate(), sk.en_vol]
	if not _r.has(ph):
		_r[ph] = []
	(_r[ph] as Array).append(a)
	if _f % 2 == 0:
		var l: String = "S %s %.3f %.2f %.2f %.2f %.1f %.1f %.1f" % [ph, _t, so.v, so.a_virage, so.a_neige, rad_to_deg(so.biais), so.air, SonsSkieur.vent_db]
		for i in range(so.amp.size()):
			l += " %.4f/%.3f" % [so.amp[i], so.hauteurs[i]]
		print(l)
	Prof.actif = true
	_us.append(float(Prof.image.get("sons_ski", 0)))
	Prof.image.clear()
	_commander(sk, ph)


func _partir(sk: SkieurJoueur) -> void:
	_t = 0.0
	var ph: String = PHASES[_k]
	sk.embarque = false
	sk.activer(_dep, _cap)
	if not sk.chausse:
		var refus: String = sk.basculer_ski(true)
		if refus != "":
			_verif("skis chaussés", false, refus)
			_fin()
			return
	sk.entree = Vector2.ZERO
	sk.chemin.clear()
	sk.en_vol = false
	sk._carre = 0.0
	sk._cap_ski = _cap
	sk._cap = _cap
	var d: Vector3 = Vector3(-sin(_cap), 0.0, -cos(_cap))
	var n: Vector3 = sk._sol_ski(_dep.x, _dep.z, _dep.y)[1]
	sk.global_position.y = float(sk._sol_ski(_dep.x, _dep.z, _dep.y)[0])
	sk._v_ski = (d - n * d.dot(n)).normalized() * float(V0[ph])
	sk.velocity = sk._v_ski


func _commander(sk: SkieurJoueur, ph: String) -> void:
	match ph:
		"virages":
			sk.entree = Vector2(0.75 * signf(sin(TAU * _t / 5.0)), 0.0)
		"chasse":
			sk.entree = Vector2(0.0, -0.69)
		"freinage":
			# (à fond, puis skis tournés vers le travers de la pente : l'arrêt)
			sk.entree = Vector2(0.45 if _t > 3.0 and absf(angle_difference(sk._cap_ski, _cap)) < 1.45 else 0.0, -0.85)
		"derapage":
			sk.entree = Vector2(0.75 * signf(sin(TAU * _t / 2.4)), -0.4)
		"saut":
			sk.entree = Vector2.ZERO
			if _t > 1.5 and _t < 1.5 + 1.0 / 50.0:
				sk.en_vol = true
				sk._vy = 4.0
				sk._v_ski = Vector3(sk._v_ski.x, 0.0, sk._v_ski.z)
		"bord":
			sk.entree = Vector2.ZERO
			sk.embarque = _t > 1.5


func _moy(ph: String, t0: float, t1: float, i: int) -> float:
	var s: float = 0.0
	var n: int = 0
	for a in _r[ph]:
		if a[0] >= t0 and a[0] < t1:
			s += float(a[i])
			n += 1
	return s / maxf(n, 1.0)


func _bilan() -> void:
	var dom: Dictionary = {}
	var part_der: float = 0.0
	for ph in PHASES:
		var pire: float = 0.0
		var pire_v: float = -99.0
		var prec: float = -99.0
		var somme: PackedFloat32Array = PackedFloat32Array()
		somme.resize(SonsSki.PRISES.size())
		for a in _r[ph]:
			var nv: float = float(a[7])
			if a[0] > 0.1 and prec > -55.0 and nv > -55.0 and not a[9]:
				pire = maxf(pire, absf(nv - prec))
			prec = nv
			if float(a[1]) > 1.0 and not a[9] and nv > -60.0:
				pire_v = maxf(pire_v, float(a[6]) + SonsSki.DB_FICHIER_VENT - nv)
			for i in range(somme.size()):
				somme[i] += a[8][i] * a[8][i]
		var parts: String = ""
		var tot: float = 1e-9
		for x in somme:
			tot += x
		var g: int = 0
		# (neige en grains : même geste, autre neige — comptée avec sa prise du matin)
		var gestes: PackedFloat32Array = somme.duplicate()
		for k in [SonsSki.PLAT_GRAINS, SonsSki.PLAT_LENT, SonsSki.PLAT_RAINURES]:
			gestes[SonsSki.PLAT] += gestes[k]
			gestes[k] = 0.0
		gestes[SonsSki.VIRAGE] += gestes[SonsSki.VIRAGE_GRAINS]
		gestes[SonsSki.VIRAGE_GRAINS] = 0.0
		for i in range(somme.size()):
			parts += " %s %.0f %%" % [String(SonsSki.PRISES[i][0]).trim_prefix("ski_"), 100.0 * somme[i] / tot]
			if gestes[i] > gestes[g]:
				g = i
		dom[ph] = g
		if ph == "derapage":
			part_der = (somme[SonsSki.DERAPE] + somme[SonsSki.FREIN]) / tot
		print("  %-9s v %.1f m/s, virage %.1f, neige %.1f m/s², skis en travers %.0f°, skis %.1f dBFS ; énergie :%s" % [ph,
			_moy(ph, 0, 99, 1), _moy(ph, 0, 99, 2), _moy(ph, 0, 99, 3), _moy(ph, 0, 99, 4), _moy(ph, 0, 99, 7), parts])
		_verif("%s : pas de saut de niveau" % ph, pire < PAS_MAX_DB, "au plus %.1f dB par image" % pire)
		if ph != "bord":
			_verif("%s : le vent reste sous les skis" % ph, pire_v < 0.0, "vent au plus à %.1f dB des skis (v > 1 m/s)" % pire_v)
	# à plat : niveau contre vitesse
	print("  à plat, par vitesse (m/s : dBFS skis, vent) :")
	var niv: Dictionary = {}
	for vv in [1, 2, 3, 5, 8, 12, 16, 20, 24]:
		for a in _r["plat"]:
			if float(a[1]) >= vv:
				niv[vv] = a[7]
				print("    %2d : %.1f, %.1f" % [vv, a[7], float(a[6]) + SonsSki.DB_FICHIER_VENT])
				break
	_verif("à plat : le niveau monte avec la vitesse", niv.has(2) and niv.has(5) and niv.has(12) and float(niv[2]) < float(niv[5]) and float(niv[5]) < float(niv[12]))
	_verif("à plat : la prise à plat domine", dom["plat"] == SonsSki.PLAT)
	_verif("virages : la prise de virage domine", dom["virages"] == SonsSki.VIRAGE)
	_verif("chasse-neige : sa prise domine", dom["chasse"] in [SonsSki.CHASSE_LISSE, SonsSki.CHASSE_MEUBLE])
	_verif("dérapage : dérapage et freinage dominent ensemble", part_der > 0.5, "%.0f %% de l'énergie" % (part_der * 100.0))
	var fmax: float = 0.0
	for a in _r["freinage"]:
		fmax = maxf(fmax, a[8][SonsSki.FREIN] / maxf(sqrt(maxf(pow(10.0, (float(a[7]) - SonsSki.DB_PRISES) / 10.0), 1e-9)), 1e-6))
	_verif("freinage : la prise de freinage s'entend", fmax > 0.5, "jusqu'à %.0f %% de l'amplitude" % (fmax * 100.0))
	var fr: Array = _r["freinage"][-1]
	_verif("arrêté : skis muets", float(fr[1]) < 0.25 and float(fr[7]) < -100.0, "v %.2f m/s, %.0f dBFS" % [fr[1], fr[7]])
	var vol: Array = (_r["saut"] as Array).filter(func(a: Array) -> bool: return a[9])
	_verif("en l'air : skis muets", vol.size() > 20 and float(vol[-1][7]) < -70.0, "%.2f s de vol, %.0f dBFS à la fin ; muet (< −60 dBFS) en %.2f s" % [vol.size() / 60.0,
		vol[-1][7] if not vol.is_empty() else 0.0, _duree_muet(vol)])
	_verif("retombé : les skis reprennent", float(_r["saut"][-1][7]) > -45.0, "%.1f dBFS" % float(_r["saut"][-1][7]))
	_verif("à bord : skis muets", float(_r["bord"][-1][7]) < -70.0, "%.0f dBFS" % float(_r["bord"][-1][7]))
	var joue: int = 0
	for p in _main.sons_ski._joueurs:
		joue += int(p.playing)
	_verif("à bord : aucun lecteur ne tourne", joue == 0, "%d" % joue)
	_us.sort()
	print("  coût de SonsSki : %.0f µs par image en médiane, %.0f au 99e centile" % [_us[_us.size() / 2], _us[int(_us.size() * 0.99)]])
	_fin()


func _duree_muet(vol: Array) -> float:
	for i in range(vol.size()):
		if float(vol[i][7]) < -60.0:
			return i / 60.0
	return 99.0
