## Banc des effets physiques du vent (27/12/2026, demande d'utilisateur : « on peut ajouter ignorer le vent, mais faut que
## les effets du vent sur tout soient calculés réalistes et présents »). Sans écran. Deux parties.
##
## 1. Sans station (toujours) — pour 0, 10, 20 et 30 m/s de vent de travers puis de face, air à 1,0 kg/m³ :
##   - angle de balancement d'un siège de 6 places vide et chargé, d'une télécabine de 10 places vide et chargée, d'une
##     cabine de 3S et d'une benne de téléphérique de 80 places : le vrai pendule du jeu (VehiculeRemontee.balancer,
##     véhicule arrêté en ligne, vent monté en 20 s, moyenne des 60 dernières secondes de 150), comparé à l'équilibre
##     statique θ = atan(½·ρ·Cx·S·W² / (m·g)) et aux valeurs de référence calculées à la main (REFS, à 3 % près) ;
##     monotonie avec le vent ; ordre de grandeur (moins de 15° à 30 m/s) ; même résultat à pas de temps variable ;
##   - skieur de 80 kg debout : force du vent à l'arrêt (SkieurJoueur.acc_air, vent à 1 m du sol = 0,72 × relevé) et
##     vitesse d'équilibre droit dans une pente de 10°, lancé à 10 m/s — le pas de glisse du jeu rejoué (pesanteur, carres, air, neige),
##     comparée à la solution de g·(sin α − μ·cos α) = k·|u|·u_long ; vent de face : freine ; de dos : pousse ; de
##     travers : freine un peu et fait dériver ;
##   - le champ de vent (Meteo.vent_monde) : moyenne, maximum et direction sur 10 min de jeu pour un vent de 10 m/s à
##     rafales de 16 ; masse volumique de l'air (Meteo.rho) au niveau de la mer et à 2 000 m ;
##   - spectre des rafales : large bande (Kaimal), pas de raie, et balancement d'un siège vide sous rafales ;
##   - noyau C++ contre script, véhicule par véhicule (vide, chargé, brin montant et descendant) : mêmes angles à 3 % ;
##   - « ignorer le vent » (Meteo.ignorer_vent) : tout ce qui précède redonne les mêmes nombres, et le tirage des
##     pannes au hasard (PannesRemontees.au_hasard) ne sort plus ni « vent_fort » ni « tempete ».
## 2. Avec --station=X.cimes --ligne=CLÉ (ligne à mouvement continu, comme banc_vent_derogation) : rafales au-dessus
##   du seuil d'arrêt du groupe → la tempête arrête la ligne ; « ignorer le vent » mis → la consigne est levée, la ligne
##   repart seule et tient sa vitesse 60 s sans aucune panne de vent, alors que le vent de la ligne et la prise au vent
##   des véhicules n'ont pas changé ; réglage ôté → la tempête revient.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_vent_effets.gd -- [--mode=normal --meteo=beau
##       --station=X.cimes --ligne=CLÉ]
## Sortie : « EFFETS [OK] / [ECHEC] … », le tableau, puis BANC_VENT_EFFETS OK / ECHEC (code de sortie 1).
extends SceneTree

const VENTS: Array = [0.0, 10.0, 20.0, 30.0]
const RHO: float = 1.0
## Valeurs de référence calculées à la main (degrés), θ = atan(½·ρ·Cx·S·W²/(m·g)), ρ = 1,0, g = 9,81 :
## [travers 10, 20, 30 m/s, face 10, 20, 30 m/s]. Masses et Cx·S : VehiculeRemontee (construire, cxs_vent).
##   siège 6 vide    : 650 kg ; Cx·S 0,60 de travers, 0,30 + 6 × 0,28 = 1,98 de face
##   siège 6 chargé  : 650 + 6 × 80 = 1 130 kg ; 0,60 + 0,50 = 1,10 ; 1,98 + 6 × 0,35 = 4,08
##   télécabine 10   : 850 kg vide, 1 650 kg chargée ; 2,4 + 10 × 0,2 = 4,4 des deux côtés
##   cabine de 3S    : 2 950 kg ; 9,0 ; 7,5
##   benne 80 places : 4 500 kg ; longueur √(80/6 × 2) = 5,164 m → 5,164 × 2,5 × 1,1 + 2 = 16,20 ; 2,582 × 2,5 × 1,1 + 1 = 8,10
const REFS: Dictionary = {
	"siège 6 vide": [0.27, 1.08, 2.42, 0.89, 3.55, 7.95],
	"siège 6 chargé": [0.28, 1.14, 2.56, 1.05, 4.21, 9.40],
	"télécabine 10 vide": [1.51, 6.02, 13.36, 1.51, 6.02, 13.36],
	"télécabine 10 chargée": [0.78, 3.11, 6.97, 0.78, 3.11, 6.97],
	"cabine 3S vide": [0.89, 3.56, 7.97, 0.74, 2.97, 6.65],
	"benne 80 vide": [1.05, 4.20, 9.38, 0.53, 2.10, 4.72]}
## Skieur, pente de 10°, debout, ρ = 1 : vitesse d'équilibre (m/s) pour 0, 10, 20, 30 m/s de vent relevé (× 0,72 au sol).
##   moteur : g·(sin 10° − 0,05·cos 10°) = 1,2204 m/s² ; sans vent : √(1,2204 / 0,0032) = 19,53 m/s
##   le vent est horizontal : sur la pente il se partage en u·cos 10° le long de la ligne de pente et u·sin 10° normal
##   (u = 0,72·W) ; équilibre : k·√((v ± u·cos)² + (u·sin)²)·(v ± u·cos) = 1,2204
##   face : 12,42 ; 5,27 ; à 30 m/s, 1,47 m/s² de vent contre 1,70 de pente : sous la tenue à l'arrêt, il reste arrêté, 0
##   dos : 26,60 ; 33,63 et 40,62 plafonnés à V_MAX_SKI = 30
##   travers : v·√(v² + u²) = 381,4 → 18,88 ; 17,07 ; 14,62
const REF_SKI: Dictionary = {"face": [19.53, 12.42, 5.27, 0.0], "dos": [19.53, 26.60, 30.0, 30.0], "travers": [19.53, 18.88, 17.07, 14.62]}
## Force du vent sur le skieur à l'arrêt (N, 80 kg) : 80 × 0,0032 × (0,72·W)² = 0 ; 13,3 ; 53,1 ; 119,4
const REF_FORCE: Array = [0.0, 13.3, 53.1, 119.4]

var _ok: bool = true
var _main: Node = null
var _cle: String = ""
var _station: bool = false
var _f: int = 0
var _t0: int = 0
var _depart_ms: int = 0
var _attente: int = 0
var _lg: LigneRemontee = null
var _ex: ExploitationRemontee = null
var _etape: String = "calme"
var _t: float = 0.0
var _rafales: float = 4.5
var _seuils: Vector2 = Vector2(14.0, 19.0)
var _v0: float = 0.0
var _t_tempete: float = -1.0
var _vent_avant: float = 0.0
var _k_avant: Vector2 = Vector2.ZERO
var _panne_vue: bool = false
var _v_min: float = INF


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		elif a.begins_with("--station="):
			_station = true
	_partie_1.call_deferred()


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("EFFETS %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_VENT_EFFETS %s" % ("OK" if _ok else "ECHEC"))
	if _main != null:
		FinBanc.quitter(self, _main, 0 if _ok else 1)
	else:
		quit(0 if _ok else 1)


# --- partie 1 ---------------------------------------------------------------------------------------------------

func _vehicule(famille: String, places_benne: int = 0) -> VehiculeRemontee:
	var v: VehiculeRemontee = VehiculeRemontee.new()
	v.famille = famille
	v.places_benne = places_benne
	get_root().add_child(v)
	return v


## Angle d'équilibre (degrés, moyenne des 60 dernières secondes) : [travers (psi), face (phi)] pour un vent `w` (m/s,
## repère du véhicule : x en travers, z le long de la ligne). `pas_variable` : pas tirés entre 1/120 et 1/20 s.
func _angles(v: VehiculeRemontee, pax: int, w: Vector3, pas_variable: bool = false) -> Vector2:
	var m0: float = v.masse
	v.masse = m0 + OccupationRemontees.PAX_KG * pax
	v.pendule_repos()
	var t: float = 0.0
	var s: Vector2 = Vector2.ZERO
	var n: float = 0.0
	var graine: RandomNumberGenerator = RandomNumberGenerator.new()
	graine.seed = 12345
	while t < 150.0:
		var dt: float = graine.randf_range(1.0 / 120.0, 1.0 / 20.0) if pas_variable else 1.0 / 60.0
		v.poser_air(w * minf(t / 20.0, 1.0), RHO, pax, false)
		v.balancer(dt, false)
		t += dt
		if t >= 90.0:
			s += Vector2(v.psi, v.phi) * dt
			n += dt
	v.masse = m0
	return Vector2(rad_to_deg(s.x / n), rad_to_deg(s.y / n))


## Vitesse d'équilibre droit dans une pente de `pente` rad : le pas de glisse de SkieurJoueur._skier rejoué dans le
## même ordre (pesanteur, carres, air, neige, tenue à l'arrêt), sans virage ni neige fraîche. Renvoie [vitesse le long
## de la pente (m/s), dérive en travers (m/s)].
func _glisse(pente: float, vent: Vector3, k: float) -> Vector2:
	var n: Vector3 = Vector3(0.0, cos(pente), -sin(pente))             # pente qui descend vers −z
	var d: Vector3 = Vector3(0.0, -sin(pente), -cos(pente))            # skis dans la ligne de pente
	var v: Vector3 = d * 10.0                                           # (lancé : sinon il peut rester tenu à l'arrêt)
	var dt: float = 1.0 / 60.0
	for i in range(60 * 240):
		var g_t: Vector3 = Vector3.DOWN * SkieurJoueur.G + n * (SkieurJoueur.G * n.y)
		v += g_t * dt
		var lat: Vector3 = v - d * v.dot(d)
		v -= lat * minf(1.0, SkieurJoueur.ADHERENCE * dt)
		var a_air: Vector3 = SkieurJoueur.acc_air(v, vent, k)
		a_air -= n * a_air.dot(n)
		v += a_air * dt
		var vit: float = v.length()
		var dec: float = SkieurJoueur.MU_NEIGE * SkieurJoueur.G * n.y
		if vit > 1e-3:
			v *= maxf(0.0, vit - dec * dt) / vit
		if v.length() < 0.3 and (g_t + a_air).length() < SkieurJoueur.MU_ARRET * SkieurJoueur.G:
			v = Vector3.ZERO
		v = v.limit_length(SkieurJoueur.V_MAX_SKI)
	return Vector2(v.dot(d), v.x)


func _table(marque: String) -> String:
	var sortie: String = ""
	var cas: Array = [["siège 6 vide", "siege_doppelmayr_e98_6", 0, 0], ["siège 6 chargé", "siege_doppelmayr_e98_6", 6, 0],
		["télécabine 10 vide", "cabine_omega4", 0, 0], ["télécabine 10 chargée", "cabine_omega4", 10, 0],
		["cabine 3S vide", "cabine_3s", 0, 0], ["benne 80 vide", "cabine_tph", 0, 80], ["benne 80 chargée", "cabine_tph", 80, 80]]
	print("EFFETS %s balancement (degrés ; mesuré / équilibre statique) — vent de travers 0, 10, 20, 30 m/s puis de face" % marque)
	for c in cas:
		var v: VehiculeRemontee = _vehicule(String(c[1]), int(c[3]))
		var pax: int = int(c[2])
		var cx: Vector2 = v.cxs_vent(pax)
		var m: float = v.masse + OccupationRemontees.PAX_KG * pax
		var l: String = "  %-22s m=%5.0f kg L=%.2f m CxS=%.2f/%.2f m² |" % [c[0], m, v.longueur_pendule, cx.x, cx.y]
		var mes: Array = []
		for face in [false, true]:
			var prec: float = -1.0
			for w in VENTS:
				var a: Vector2 = _angles(v, pax, Vector3(0.0, 0.0, float(w)) if face else Vector3(float(w), 0.0, 0.0))
				var ang: float = absf(a.y) if face else absf(a.x)
				var autre: float = absf(a.x) if face else absf(a.y)
				var th: float = rad_to_deg(atan(0.5 * RHO * (cx.y if face else cx.x) * float(w) * float(w) / (m * 9.81)))
				l += " %5.2f/%5.2f" % [ang, th]
				if float(w) > 0.0:
					mes.append(ang)
				if marque == "":
					_verif("%s, %s %.0f m/s : équilibre statique tenu" % [c[0], "face" if face else "travers", w],
						absf(ang - th) <= maxf(0.03 * th, 0.02) and autre < 0.05 and ang > prec and ang < 15.0,
						"%.2f° pour %.2f° ; autre axe %.3f° ; vent précédent %.2f°" % [ang, th, autre, prec])
				prec = ang
			l += " |"
		print(l)
		sortie += l + "\n"
		if marque == "" and REFS.has(c[0]):
			var pire: float = 0.0
			for i in range(6):
				pire = maxf(pire, absf(float(mes[i]) - float(REFS[c[0]][i])) / float(REFS[c[0]][i]))
			_verif("%s : valeurs de référence calculées à la main" % c[0], pire <= 0.03, "écart au plus %.1f %%" % (pire * 100.0))
		if marque == "" and String(c[0]) == "télécabine 10 vide":
			var av: Vector2 = _angles(v, 0, Vector3(20.0, 0.0, 0.0), true)
			_verif("télécabine, travers 20 m/s, pas de temps variable (1/120 à 1/20 s) : même équilibre",
				absf(absf(av.x) - float(REFS[c[0]][1])) <= 0.03 * float(REFS[c[0]][1]), "%.2f°" % absf(av.x))
			# sens : le vent pousse la caisse vers où il souffle (psi > 0 : vers +x ; phi > 0 : vers −z)
			var sx: Vector2 = _angles(v, 0, Vector3(10.0, 0.0, 0.0))
			var sz: Vector2 = _angles(v, 0, Vector3(0.0, 0.0, -10.0))
			_verif("sens : vent vers +x → psi > 0 ; vent vers −z → phi > 0", sx.x > 0.5 and sz.y > 0.5, "psi %.2f°, phi %.2f°" % [sx.x, sz.y])
		v.free()
	# skieur
	var pente: float = deg_to_rad(10.0)
	print("EFFETS %s skieur de 80 kg debout, pente de 10°, vent relevé 0, 10, 20, 30 m/s (au sol × %.2f)" % [marque, Meteo.K_SOL])
	var lf: String = "  force du vent à l'arrêt (N) :"
	for i in range(VENTS.size()):
		var f: float = 80.0 * SkieurJoueur.acc_air(Vector3.ZERO, Vector3(float(VENTS[i]) * Meteo.K_SOL, 0, 0), SkieurJoueur.K_AIR).length()
		lf += " %6.1f" % f
		if marque == "":
			_verif("skieur : force à l'arrêt par %.0f m/s" % VENTS[i], absf(f - float(REF_FORCE[i])) <= 0.5, "%.1f N pour %.1f" % [f, REF_FORCE[i]])
	print(lf)
	sortie += lf + "\n"
	for sens in ["face", "dos", "travers"]:
		var ls: String = "  vitesse d'équilibre, vent de %-8s (m/s) :" % sens
		var prec: float = NAN
		for i in range(VENTS.size()):
			var u: float = float(VENTS[i]) * Meteo.K_SOL
			# (la pente descend vers −z : vent de face = il souffle vers +z, il remonte la pente)
			var w: Vector3 = Vector3(0, 0, u) if sens == "face" else (Vector3(0, 0, -u) if sens == "dos" else Vector3(u, 0, 0))
			var r: Vector2 = _glisse(pente, w, SkieurJoueur.K_AIR)
			ls += " %5.2f" % r.x + (" (dérive %.2f)" % r.y if sens == "travers" else "")
			if marque == "":
				var ref: float = float(REF_SKI[sens][i])
				var mono: bool = is_nan(prec) or (r.x >= prec - 1e-3 if sens == "dos" else r.x < prec)
				_verif("skieur, vent de %s %.0f m/s : vitesse d'équilibre" % [sens, VENTS[i]], absf(r.x - ref) <= maxf(0.02 * ref, 0.15) and mono,
					"%.2f m/s pour %.2f ; vent précédent %.2f" % [r.x, ref, prec])
				if sens == "travers" and i > 0:
					_verif("skieur, vent de travers %.0f m/s : dérive du côté où il souffle, tenue par les carres" % VENTS[i],
						r.y > 0.0 and r.y < 0.5, "%.3f m/s" % r.y)
			prec = r.x
		print(ls)
		sortie += ls + "\n"
	return sortie


func _partie_1() -> void:
	Meteo._init_une_fois()
	# air : masse volumique, contre le calcul à la main (au relevé de la station, sinon 2 000 m ; à −3 °C)
	#   2 000 m : 101 325 × (1 − 2,25577e-5 × 2 000)^5,25588 = 79 492 Pa ; / (287,05 × 270,15 K) = 1,025 kg/m³
	#   2 100 m : 78 513 Pa → 1,012 kg/m³
	Meteo.cond = {"temp": -3.0, "vent": 0.0, "rafales": 0.0, "dir": 0.0, "nuages": 0.0, "neige": 0.0}
	var alt: float = Meteo.altitude_reference() if not is_nan(Meteo.altitude_reference()) else 2000.0
	var r2: float = Meteo.rho(alt)
	var attendu: float = 1.025 + (1.012 - 1.025) * (alt - 2000.0) / 100.0
	_verif("air à %.0f m à −3 °C : %.3f kg/m³ attendus" % [alt, attendu], absf(r2 - attendu) < 0.004 or absf(alt - 2050.0) > 300.0, "%.3f" % r2)
	_verif("air en altitude : entre 0,80 et 1,15 kg/m³ ; moins dense plus haut", r2 > 0.80 and r2 < 1.15 and Meteo.rho(alt + 1000.0) < r2 - 0.05,
		"%.3f, et %.3f mille mètres plus haut" % [r2, Meteo.rho(alt + 1000.0)])
	# champ de vent : 10 m/s à rafales de 16, venant de l'ouest (270°) → souffle vers l'est (+x)
	Meteo.cond = {"temp": -3.0, "vent": 10.0, "rafales": 16.0, "dir": 270.0, "nuages": 0.0, "neige": 0.0}
	var s: float = 0.0
	var vmax: float = 0.0
	var vmin: float = INF
	var cap_max: float = 0.0
	var pic3: float = 0.0
	var fen: float = 0.0
	var n_ech: int = roundi(Meteo.T_RAFALES / 0.1)
	for i in range(n_ech):
		var w: Vector3 = Meteo.vent_monde(i * 0.1, 2000.0)
		s += w.length()
		vmax = maxf(vmax, w.length())
		vmin = minf(vmin, w.length())
		cap_max = maxf(cap_max, absf(rad_to_deg(atan2(w.z, w.x))))
		fen += w.length() - (Meteo.vent_monde((i - 30) * 0.1, 2000.0).length() if i >= 30 else 0.0)
		if i >= 30:
			pic3 = maxf(pic3, fen / 30.0)
	_verif("champ de vent 10 m/s, rafales 16 : moyenne 10, plus forte moyenne de 3 s 16, jamais nul, cap à ±15° de l'est",
		absf(s / n_ech - 10.0) < 0.1 and absf(pic3 - 16.0) < 0.3 and vmax < 19.0 and vmin > 1.0 and cap_max <= 15.5,
		"moyenne %.2f, rafale de 3 s %.2f, de %.1f à %.1f m/s, écart de cap au plus %.1f°" % [s / n_ech, pic3, vmin, vmax, cap_max])
	_spectre()
	var sol: Vector3 = Meteo.vent_sol(12.0, 2000.0) if Meteo.actif else Meteo.vent_monde(12.0, 2000.0) * Meteo.K_SOL
	_verif("vent à hauteur d'homme : 0,72 du relevé", absf(sol.length() - 0.72 * Meteo.vent_monde(12.0, 2000.0).length()) < 1e-3)
	_noyau_contre_script()
	# tableau, puis le même avec « ignorer le vent »
	Meteo.ignorer_vent = false
	var t1: String = _table("")
	var vent_1: Vector3 = Meteo.vent_monde(33.0, 2000.0)
	var tirages: Dictionary = _tirages()
	# (une panne de vent ne se tire plus au sort : elle sort du relevé et des rafales, partie 2 et banc_pannes_physique)
	_verif("tirage au hasard, réglage ôté : ni vent fort ni seuil d'arrêt sans vent mesuré", int(tirages["vent"]) == 0 and int(tirages["autres"]) > 0,
		"%d sur %d tirages, %d autres pannes" % [tirages["vent"], tirages["n"], tirages["autres"]])
	Meteo.ignorer_vent = true
	var t2: String = _table("(vent ignoré)")
	_verif("« ignorer le vent » : balancements, force et vitesses du skieur identiques", t1 == t2)
	_verif("« ignorer le vent » : le même champ de vent", Meteo.vent_monde(33.0, 2000.0) == vent_1)
	tirages = _tirages()
	_verif("« ignorer le vent » : plus aucun vent fort ni seuil d'arrêt tiré au hasard", int(tirages["vent"]) == 0 and int(tirages["autres"]) > 0,
		"%d sur %d tirages, %d autres pannes" % [tirages["vent"], tirages["n"], tirages["autres"]])
	Meteo.ignorer_vent = false
	if not _station:
		_fin()
		return
	_depart_ms = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Spectre des rafales : aucune raie ne porte plus de 6 % de la variance ; entre 0,02 et 0,5 Hz, la variance par tiers
## d'octave suit la forme de Kaimal (à 35 % près) ; et réponse d'un siège vide (1,8 rad/s) aux rafales : l'oscillation
## (écart type) reste sous le tiers de l'inclinaison moyenne — avec l'ancienne raie à 1,9 rad/s, pour comparaison.
func _spectre() -> void:
	var t: PackedFloat32Array = Meteo.table_rafales()
	var n: int = t.size()
	var var_t: float = 0.0
	for x in t:
		var_t += x * x / n
	var pire_raie: float = 0.0
	var ecart: float = 0.0
	var bandes: Dictionary = {}
	for k in range(1, 700):
		# (Goertzel : puissance de la raie k / T)
		var c: float = 2.0 * cos(TAU * k / n)
		var s0: float = 0.0
		var s1: float = 0.0
		for x in t:
			var s2: float = x + c * s1 - s0
			s0 = s1
			s1 = s2
		var p: float = 2.0 * (s0 * s0 + s1 * s1 - c * s0 * s1) / (float(n) * n)
		pire_raie = maxf(pire_raie, p / var_t)
		var b: int = floori(3.0 * log(k / Meteo.T_RAFALES / 0.02) / log(2.0))
		bandes[b] = float(bandes.get(b, 0.0)) + p / var_t
	var r: Array = []
	for b in range(0, 13):
		var f: float = 0.02 * pow(2.0, (b + 0.5) / 3.0) * 10.0 / Meteo.U_SPECTRE
		r.append(float(bandes.get(b, 0.0)) / (105.0 * f / pow(1.0 + 33.0 * f, 5.0 / 3.0)))
	var moy: float = 0.0
	for x in r:
		moy += x / r.size()
	for x in r:
		ecart = maxf(ecart, absf(x / moy - 1.0))
	_verif("spectre des rafales : large bande, forme de Kaimal", pire_raie < 0.06 and ecart < 0.35,
		"plus forte raie %.1f %% de la variance, écart au plus %.0f %% par tiers d'octave ; écart type %.2f de (rafales − moyen)" % [
			pire_raie * 100.0, ecart * 100.0, sqrt(var_t)])
	var v: VehiculeRemontee = _vehicule("siege_doppelmayr_e98_6")
	var res: Array = []
	for ancien in [true, false]:
		v.pendule_repos()
		var som: Vector2 = Vector2.ZERO
		var maxi: float = 0.0
		var nb: int = 0
		for i in range(60 * 700):
			var ti: float = i / 60.0
			var u: float = 10.0 + 6.0 * Meteo.rafale(ti)
			if ancien:
				u = 10.0 * (1.0 + 0.25 * sin(0.13 * ti)) + 6.0 * (0.55 * maxf(sin(0.71 * ti + 1.0), 0.0) + 0.45 * maxf(sin(1.9 * ti + 2.0), 0.0))
			v.poser_air(Vector3(0, 0, u), RHO, 0, false)
			v.balancer(1.0 / 60.0, false)
			if ti > 100.0:
				var a: float = rad_to_deg(absf(v.phi))
				som += Vector2(a, a * a)
				maxi = maxf(maxi, a)
				nb += 1
		res.append([som.x / nb, sqrt(maxf(som.y / nb - pow(som.x / nb, 2.0), 0.0)), maxi])
	v.free()
	print("EFFETS siège vide, vent de face 10 m/s à rafales de 16 (°) : anciennes rafales moyenne %.2f, écart type %.2f, maxi %.2f ; nouvelles %.2f, %.2f, %.2f" % (res[0] + res[1]))
	_verif("siège vide : plus de résonance entretenue par les rafales", float(res[1][1]) < float(res[0][1]) and float(res[1][2]) < 6.0,
		"écart type %.2f° contre %.2f°" % [res[1][1], res[0][1]])


## Le noyau C++ contre le script : boucle droite de 1 000 m sans gare, quatre véhicules à l'arrêt — vide et chargé, brin
## montant et brin descendant —, prise au vent et passagers de chacun (set_air_vehicules). Mêmes angles à 3 % près, et
## ceux de l'équilibre statique ; vent uniforme, puis champ de rafales (set_champ_vent) : mêmes angles à chaque instant.
func _noyau_contre_script() -> void:
	if not ClassDB.class_exists("NoyauRemontee"):
		print("EFFETS (pas de module natif ici : comparaison noyau / script sautée)")
		return
	var essai: RefCounted = ClassDB.instantiate("NoyauRemontee")
	if not essai.has_method("set_air_vehicules"):
		_verif("module natif du jour (set_air_vehicules)", false, "module ancien : à recompiler")
		return
	var boucle: PackedVector3Array = PackedVector3Array([Vector3(3, 0, 0), Vector3(3, 0, -1000), Vector3(-3, 0, -1000), Vector3(-3, 0, 0)])
	var cumul: PackedFloat32Array = PackedFloat32Array([0.0, 1000.0, 1006.0, 2006.0])
	for cas in [["siège 6", "siege_doppelmayr_e98_6", 6], ["télécabine 10", "cabine_omega4", 10]]:
		for w in [Vector3(10, 0, 0), Vector3(20, 0, 0), Vector3(30, 0, 0), Vector3(0, 0, 20), Vector3(0, 0, 40), Vector3(12, 0, 16), Vector3.ZERO]:
			var champ: bool = w == Vector3.ZERO
			var n: RefCounted = ClassDB.instantiate("NoyauRemontee")
			n.set_boucle(boucle, cumul, 2012.0)
			var abs_s: Array = [300.0, 500.0, 1300.0, 1600.0]
			var pax: Array = [0, int(cas[2]), 0, int(cas[2])]
			var vn: Array = []
			var vs: Array = []
			var susp: Array = []
			var ss: PackedFloat64Array = PackedFloat64Array()
			var tr: PackedFloat32Array = PackedFloat32Array()
			var fa: PackedFloat32Array = PackedFloat32Array()
			var ch: PackedFloat32Array = PackedFloat32Array()
			for i in range(4):
				var a: VehiculeRemontee = _vehicule(cas[1])
				var b: VehiculeRemontee = _vehicule(cas[1])
				var montee: bool = i < 2
				b.transform = Transform3D(Basis.looking_at(Vector3.FORWARD if montee else Vector3.BACK, Vector3.UP),
					Vector3(3 if montee else -3, 0, -float(abs_s[i]) if montee else -(2006.0 - float(abs_s[i]))))
				vn.append(a)
				vs.append(b)
				susp.append(a._susp)
				ss.append(abs_s[i])
				var k: Vector2 = a.cxs_vent(pax[i]) * 0.5 * RHO
				tr.append(k.x)
				fa.append(k.y)
				ch.append(OccupationRemontees.PAX_KG * int(pax[i]))
			var v0: VehiculeRemontee = vn[0]
			n.set_constantes({"vitesse": 0.0, "fixe": false, "sens_droite": true, "signe_montee": 1.0, "cabine": v0.cabine,
				"masse": v0.masse, "charge_montee": 0.0, "longueur_pendule": v0.longueur_pendule, "pivot": v0.pivot, "guide_l": 0.0,
				"amort": v0.amortissement(), "zeta_propre": v0.zeta_fixe(), "zeta_marche": v0.zeta_marche(), "dv_pince": 0.0})
			n.set_vehicules(vn, [], susp, [], ss, PackedFloat32Array(), PackedFloat32Array())
			n.set_air_vehicules(tr, fa, ch, VehiculeRemontee.AIR_MAX)
			n.set_rafales(Meteo.table_rafales(), Meteo.PAS_RAFALES)
			var dir: Vector3 = Vector3(0.6, 0.0, -0.8)
			var pire: float = 0.0
			var pire_st: float = 0.0
			var ph: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			var pn: Array = ph.duplicate()
			for j in range(60 * 150):
				var t: float = j / 60.0
				var rampe: float = minf(t / 20.0, 1.0)
				if champ:
					n.set_champ_vent(dir, 12.0 * rampe, 6.0 * rampe, t, dir / 12.0)
				else:
					n.set_vent(w * rampe, 0.0)
				n.etape(1.0 / 60.0, 0.0, Vector3.ZERO, false, false, 0.0, 0.0, 800.0, false)
				for i in range(4):
					var b: VehiculeRemontee = vs[i]
					var u: Vector3 = w * rampe
					if champ:
						u = dir * maxf(12.0 * rampe + 6.0 * rampe * Meteo.rafale(t - b.position.dot(dir) / 12.0), 0.0)
					var m0: float = b.masse
					b.masse = m0 + ch[i]
					b.poser_air(u, RHO, pax[i], false)
					b.balancer(1.0 / 60.0, false)
					b.masse = m0
					if champ and t > 25.0:
						pire = maxf(pire, rad_to_deg(maxf(absf(b.phi - vn[i].phi), absf(b.psi - vn[i].psi))))
					elif t >= 90.0:
						ph[i] += Vector2(b.psi, b.phi) / 3600.0
						pn[i] += Vector2(vn[i].psi, vn[i].phi) / 3600.0
			var detail: String = ""
			if not champ:
				for i in range(4):
					var g: Vector2 = pn[i] * rad_to_deg(1.0)
					detail += " %.2f/%.2f" % [absf(g.x), absf(g.y)]
					var m: float = v0.masse + ch[i]
					for ax in range(2):
						var th: float = atan(float((tr if ax == 0 else fa)[i]) * pow(w.x if ax == 0 else w.z, 2.0) / (m * 9.81))
						# (vent oblique : la borne et l'arctangente se prennent axe par axe)
						if th > 0.0:
							pire = maxf(pire, absf(pn[i][ax] - ph[i][ax]) / th)
							pire_st = maxf(pire_st, absf(absf(pn[i][ax]) - th) / th)
				_verif("noyau = script, %s, vent (%.0f, %.0f) m/s : montée vide, chargé, descente vide, chargé" % [cas[0], w.x, w.z],
					pire <= 0.03 and pire_st <= 0.03, "psi/phi%s ° ; écart au plus %.2f %% entre eux, %.2f %% à l'équilibre" % [detail, pire * 100.0, pire_st * 100.0])
			else:
				_verif("noyau = script, %s, champ de rafales 12 à 18 m/s oblique" % cas[0], pire <= 0.05, "écart instantané au plus %.3f°" % pire)
			for v in vn + vs:
				v.free()


func _tirages() -> Dictionary:
	var r: Dictionary = {"n": 0, "vent": 0, "autres": 0}
	for g in ["tsd", "tsf", "tcd", "tph", "3s", "tk", "tkd"]:
		for i in range(3000):
			var id: String = PannesRemontees.au_hasard(g)
			r["n"] = int(r["n"]) + 1
			if id in PannesRemontees.CONSIGNES_VENT:
				r["vent"] = int(r["vent"]) + 1
			elif id != "":
				r["autres"] = int(r["autres"]) + 1
	return r


# --- partie 2 : sur une ligne de la station ----------------------------------------------------------------------

func _a_vent() -> bool:
	for p in _ex.pannes:
		if String(p["id"]) in PannesRemontees.CONSIGNES_VENT and not p["resolue"]:
			return true
	return false


func _passer(e: String) -> void:
	_etape = e
	_t = 0.0
	_v_min = INF
	_panne_vue = false


## Prise au vent d'un véhicule en ligne (½ρCxS de travers et de face) ; ZERO s'il n'y en a pas.
func _prise() -> Vector2:
	for e in _lg._vehicules:
		var v: VehiculeRemontee = e[0]
		if v != null and v.k_aire > 0.0:
			return Vector2(v.k_travers, v.k_aire)
	return _lg._k2_air


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		if Time.get_ticks_msec() - _depart_ms > 60000 and (relief == null or not relief.pret):
			_verif("station chargée", false, "relief pas prêt après une minute")
			_fin()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne « %s » dans la station" % _cle, false)
			_fin()
			return
		_attente = Time.get_ticks_msec()
		_main.aller_a_remontee(_lg)
	if not _lg.pret:
		if Time.get_ticks_msec() - _attente > 300000:
			_verif("ligne « %s » prête" % _cle, false, "rien après 300 s réelles")
			_fin()
		return
	if _ex == null:
		_ex = _lg.exploitation()
		_ex.hasard = false
		_seuils = ExploitationRemontee.SEUILS_VENT.get(_ex.groupe, Vector2(14.0, 19.0))
		Meteo.actif = true
		Meteo.ignorer_vent = false
		print("EFFETS ligne %s (%s, groupe %s) : seuils %.0f / %.0f m/s" % [_cle, _lg.famille, _ex.groupe, _seuils.x, _seuils.y])
	Meteo.cond.erase("etages")
	Meteo.cond["rafales"] = _rafales
	Meteo.cond["vent"] = minf(_rafales, 12.0) if _etape != "calme" else minf(float(Meteo.cond.get("vent", 2.5)), _rafales)
	var dt: float = 1.0 / 60.0
	_t += dt
	var v: float = maxf(_lg.vitesse_reelle, 0.0)
	match _etape:
		"calme":
			if _t >= 40.0:
				_v0 = v
				_verif("par vent faible la ligne roule, sans panne", _v0 > 0.3 and _ex.pannes.is_empty(), "%.2f m/s" % _v0)
				if _v0 <= 0.3:
					_fin()
					return
				_rafales = _seuils.y + 3.0
				_passer("tempete")
		"tempete":
			if _t_tempete < 0.0 and _a_vent():
				_t_tempete = _t
			if _t >= 90.0 or (_t_tempete >= 0.0 and v <= 0.05 and _t >= 5.0):
				_verif("rafales à %.0f m/s, réglage ôté : seuil d'arrêt déclaré, ligne arrêtée" % _rafales,
					_t_tempete >= 0.0 and _t_tempete < 1.0 and v <= 0.05, "déclaré après %.2f s, %.2f m/s après %.0f s" % [_t_tempete, v, _t])
				_vent_avant = _lg.vent_ligne()
				_k_avant = _prise()
				_verif("le vent souffle sur la ligne et les véhicules y donnent prise", _vent_avant > 5.0 and _k_avant.y > 0.0,
					"%.1f m/s, ½ρCxS %.2f de travers, %.2f de face" % [_vent_avant, _k_avant.x, _k_avant.y])
				Meteo.ignorer_vent = true
				_passer("ignore")
		"ignore":
			if _t > 1.0 and _a_vent():
				_panne_vue = true
			if _t >= 120.0:
				_v_min = minf(_v_min, v)
			if _t >= 180.0:
				_verif("« ignorer le vent » : consigne levée, plus aucune panne de vent pendant 180 s à %.0f m/s de rafales" % _rafales,
					not _panne_vue and not _a_vent(), "%d panne(s) en cours" % _ex.pannes.size())
				_verif("la ligne est repartie seule et tient sa vitesse de 120 à 180 s", _v_min >= _v0 * 0.95,
					"au plus bas %.2f m/s pour %.2f" % [_v_min, _v0])
				var k: Vector2 = _prise()
				var moy: float = 0.0
				for i in range(600):
					moy += Meteo.vent_monde(i * 0.1, 2000.0).length() / 600.0
				_verif("le vent n'a pas changé : toujours là sur la ligne, même prise au vent des véhicules",
					_lg.vent_ligne() > 5.0 and moy > 11.0 and k.is_equal_approx(_k_avant),
					"%.1f m/s sur la ligne (moyenne du champ %.1f), ½ρCxS %.2f / %.2f" % [_lg.vent_ligne(), moy, k.x, k.y])
				var bal: float = 0.0
				for e in _lg._vehicules:
					var vh: VehiculeRemontee = e[0]
					if vh != null and vh.k_aire > 0.0:
						bal = maxf(bal, maxf(absf(vh.psi), absf(vh.phi)))
				print("EFFETS balancement maxi des véhicules en ligne à cet instant : %.2f°" % rad_to_deg(bal))
				Meteo.ignorer_vent = false
				_passer("retour")
		"retour":
			if _t >= 2.0:
				_verif("réglage ôté : le seuil d'arrêt est déclaré de nouveau", _a_vent(), "%d panne(s)" % _ex.pannes.size())
				_fin()
