## Banc des sons liés à la vitesse (demande du 16/12/2026) : relève volume (dB) et hauteur (pitch_scale) contre la vitesse.
##   --courbes : sans station, profils de vitesse aux constantes du jeu passés par les courbes pures (SonsRemontees.accord,
##       sons_trains.gd), avec le lissage du jeu. Panoramic : démarrage, croisière, arrêt d'urgence ; train à crémaillère :
##       montée, arrêt, descente.
##   --station=X --ligne=CLÉ : à bord d'une cabine (comme banc_pulse --a-bord), joueurs RÉELS de SonsRemontees relevés à
##       chaque demi-seconde ; démarrage, croisière, puis arrêt d'urgence ; coût par image (Prof) et voix jouées.
##   --station=X --train=CLÉ : une rame de la ligne, l'horaire avancé par le banc (0,25 s par pas), sons_trains.gd mené
##       sur cette rame (comme à bord) : montée, arrêt, descente ; gong et annonce ; coût par appel ; voix.
##       --jeu=NOM : le jeu de sons que la ligne doit porter ; --sans-prives : comme dans le jeu public.
## On ne peut pas écouter : ce banc ne dit que des nombres.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_sons_vitesse.gd -- --courbes
extends SceneTree

const SonsTrains: GDScript = preload("res://cimes/sons_trains.gd")

var _ok: bool = true
var _main: Node = null
var _f: int = 0
var _station: bool = false
var _ligne_cle: String = ""
var _train_cle: String = ""
var _jeu_attendu: String = "-"            # (--jeu=NOM : jeu de sons que la ligne doit porter)
var _etape: int = 0
var _lg: Node = null
var _t: float = 0.0
var _t_ech: float = 0.0
var _bord: bool = false
var _urgence_t: float = -1.0
var _croisiere: float = 0.0
var _releves: Array = []
var _voix_max: int = 0
var _f_mes: int = 0
var _t0_ms: int = 0


func _initialize() -> void:
	var courbes: bool = false
	for a in OS.get_cmdline_user_args():
		if a == "--courbes":
			courbes = true
		elif a.begins_with("--ligne="):
			_ligne_cle = a.trim_prefix("--ligne=")
		elif a.begins_with("--train="):
			_train_cle = a.trim_prefix("--train=")
		elif a.begins_with("--jeu="):
			_jeu_attendu = a.trim_prefix("--jeu=")
		elif a == "--sans-prives":
			SonsTrains.regler_sans_prives(true)
		elif a.begins_with("--station="):
			_station = true
	if courbes:
		await process_frame                # (les joueurs ne jouent qu'une fois l'arbre lancé)
		_courbes()
		print("BANC_SONS_VITESSE " + ("OK" if _ok else "ECHEC"))
		quit(0 if _ok else 1)
		return
	print("BANC_SONS_VITESSE : départ (ligne « %s », train « %s »)" % [_ligne_cle, _train_cle])
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK] " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


static func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 1e-6)) / log(10.0)


# --- courbes seules ----------------------------------------------------------------------------------------------------

func _courbes() -> void:
	# Panoramic : vitesse 10 m/s, démarrage A_DEMARRAGE_PULSE, arrêt d'urgence au frein de poulie (LigneRemontee.A_URGENCE)
	var vn: float = 10.0
	var v: float = 0.0
	var dt: float = 1.0 / 60.0
	var vol: float = -50.0
	var h: float = 1.0
	var t: float = 0.0
	var phase: String = "démarrage"
	var prec: Array = []
	print("PANORAMIC (pano_ligne, à bord) : t (s), phase, v (m/s), volume (dB), hauteur")
	var mono_ok: bool = true
	var t_urg: float = -1.0
	while t < 75.0:
		if phase == "démarrage" and v >= vn:
			phase = "croisière"
		if phase == "croisière" and t > 45.0:
			phase = "urgence"
			t_urg = t
		if phase == "démarrage":
			v = minf(vn, v + LigneRemontee.A_DEMARRAGE_PULSE * dt)
		elif phase == "urgence":
			v = maxf(0.0, v - LigneRemontee.A_URGENCE * dt)
		var r: float = v / vn
		var ac: Array = SonsRemontees.accord("pano_ligne", r)
		var cible: float = -4.0 + SonsRemontees.GAIN_AMBIANCE + float(ac[0])
		cible = maxf(cible, -32.0 + SonsRemontees.GAIN_AMBIANCE)      # (comme SonsRemontees._a_bord_3s pour le Panoramic)
		vol = move_toward(vol, cible, dt * 20.0)
		h = float(ac[1])
		if fmod(t + 1e-6, 3.0) < dt:
			print("  %5.1f  %-10s %5.2f  %6.1f  %.2f" % [t, phase, v, vol, h])
			if phase == "démarrage" and v > 0.5 and not prec.is_empty() and (vol < float(prec[0]) - 0.01 or h < float(prec[1]) - 0.001):
				mono_ok = false
			prec = [vol, h] if v > 0.5 else []
		t += dt
	var ac_g: Array = SonsRemontees.accord("pano_gare", 0.5)
	_verif("Panoramic : volume et hauteur croissent au démarrage", mono_ok)
	# tableau vitesse → niveau, hauteur (26/12/2026) : monotone, hauteur proportionnelle à la vitesse
	var mono: bool = true
	var prec_p: Array = [[-100.0, 0.0], [-100.0, 0.0]]
	print("  Panoramic, r → ligne dB / hauteur ; gare dB / hauteur")
	for k_r in range(0, 11):
		var a_l: Array = SonsRemontees.accord("pano_ligne", k_r / 10.0)
		var a_g: Array = SonsRemontees.accord("pano_gare", k_r / 10.0)
		print("    %.1f   %6.1f / %.2f   %6.1f / %.2f" % [k_r / 10.0, float(a_l[0]), float(a_l[1]), float(a_g[0]), float(a_g[1])])
		mono = mono and float(a_l[0]) >= float(prec_p[0][0]) and float(a_l[1]) >= float(prec_p[0][1]) and float(a_g[0]) >= float(prec_p[1][0]) and float(a_g[1]) >= float(prec_p[1][1])
		prec_p = [a_l, a_g]
	_verif("Panoramic : niveau et hauteur croissants avec la vitesse (ligne et gare)", mono)
	_verif("Panoramic : hauteur proportionnelle à la vitesse (0,5 à 5 m/s, 1 à 10 m/s)", absf(float(SonsRemontees.accord("pano_ligne", 0.5)[1]) - 0.5) < 0.01
			and absf(float(SonsRemontees.accord("pano_ligne", 1.0)[1]) - 1.0) < 0.01 and absf(float(SonsRemontees.accord("pano_gare", 0.5)[1]) - 0.5) < 0.01)
	_verif("Panoramic : à 5 m/s, au moins 5 dB sous la croisière et hauteur < 0,85", SonsRemontees.accord("pano_ligne", 0.5)[0] <= -5.0
		and SonsRemontees.accord("pano_ligne", 0.5)[1] < 0.85, str(SonsRemontees.accord("pano_ligne", 0.5)))
	_verif("Panoramic : machinerie de gare à mi-vitesse −6 dB, hauteur 0,5", absf(float(ac_g[0]) + 6.02) < 0.1 and absf(float(ac_g[1]) - 0.5) < 0.01, str(ac_g))
	_verif("Panoramic : arrêt d'urgence de 10 m/s en %.1f s, à l'arrêt silence relatif (%.1f dB)" % [vn / LigneRemontee.A_URGENCE, vol],
		vol <= -17.9 and t_urg > 0.0)
	# Téléphériques : plus de prise à vitesse fixe
	_verif("Téléphérique : machinerie de gare et ligne suivent la vitesse", SonsRemontees.accord("tph_quai_marche", 0.3)[0] < -9.0
		and SonsRemontees.accord("tph_cabine", 0.3)[1] < 0.9, "%s %s" % [str(SonsRemontees.accord("tph_quai_marche", 0.3)), str(SonsRemontees.accord("tph_cabine", 0.3))])
	# Train à crémaillère, 30 km/h, 0,6 m/s² : montée à 200 ‰, arrêt, descente à 200 ‰
	print("CRÉMAILLÈRE : t (s), phase, v (m/s), effort, roulement dB / hauteur, traction dB / hauteur")
	var vmax: float = SonsTrains.V_PRISE
	var acc: float = 0.6
	var rv: float = -50.0
	var rh: float = 1.0
	var tv: float = -50.0
	var th: float = 0.35
	t = 0.0
	v = 0.0
	var res: Dictionary = {}
	while t < 100.0:
		var a_c: float = 0.0
		var pente: float = 0.2
		var sgn: float = 1.0
		if t < 14.0:
			a_c = acc
		elif t < 30.0:
			a_c = 0.0
		elif t < 44.0:
			a_c = -acc
		elif t < 56.0:
			a_c = 0.0                # arrêt
		else:
			sgn = -1.0               # descente
			a_c = acc if t < 70.0 else 0.0
		var vabs: float = clampf(absf(v) + a_c * dt, 0.0, vmax) if not (t >= 44.0 and t < 56.0) else 0.0
		if t >= 44.0 and t < 56.0:
			vabs = 0.0
		v = vabs * sgn
		var ef: float = SonsTrains.effort_norme(v, pente, a_c if vabs > 0.0 else 0.0)
		var ro: Array = SonsTrains.courbe_roulement(v, ef, true)
		var tr: Array = SonsTrains.courbe_traction(v, ef)
		rv = move_toward(rv, float(ro[0]), dt * 40.0)
		rh = move_toward(rh, float(ro[1]), dt * 1.5)
		tv = move_toward(tv, float(tr[0]), dt * 40.0)
		th = move_toward(th, float(tr[1]), dt * 1.5)
		if fmod(t + 1e-6, 4.0) < dt:
			var ph: String = "montée" if t < 44.0 else ("arrêt" if t < 56.0 else "descente")
			print("  %5.1f  %-8s %+6.2f  %+5.2f  %6.1f / %.2f   %6.1f / %.2f" % [t, ph, v, ef, rv, rh, tv, th])
		if absf(t - 28.0) < dt * 0.5:
			res["montee"] = [tv, th, rv, rh]
		if absf(t - 54.0) < dt * 0.5:
			res["arret"] = [tv, th, rv, rh]
		if absf(t - 90.0) < dt * 0.5:
			res["descente"] = [tv, th, rv, rh]
		t += dt
	_verif("Crémaillère : traction plus forte en montée qu'en descente (récupération)", float(res["montee"][0]) > float(res["descente"][0]) + 0.5,
		"%.1f contre %.1f dB" % [float(res["montee"][0]), float(res["descente"][0])])
	_verif("Crémaillère : à l'arrêt, roulement coupé et traction aux auxiliaires", float(res["arret"][2]) <= -59.0 and float(res["arret"][0]) <= -29.0,
		"roulement %.1f dB, traction %.1f dB" % [float(res["arret"][2]), float(res["arret"][0])])
	_verif("Crémaillère : hauteur du roulement = vitesse (30 km/h → 1,0)", absf(float(res["montee"][3]) - 1.0) < 0.02 and absf(float(res["descente"][3]) - 1.0) < 0.02)
	print("  écran défilant : « %s »" % SonsTrains.defiler(SonsTrains.texte_annonce("Riffelberg", false), 3000))
	# boucles de roulement à plusieurs vitesses : fondu croisé à puissance constante, hauteur = vitesse vraie
	var rap: Array = [0.70, 0.88, 1.0]
	var ok_m: bool = true
	print("PALIERS (lent 0,70 · moyen 0,88 · plein 1,0) : rapport de vitesse → [poids, hauteur] par boucle")
	for k in range(0, 13):
		var vr: float = 0.1 * k
		var m: Array = SonsTrains.melange_paliers(vr, rap)
		var pw: float = 0.0
		for j in range(3):
			pw += float(m[j][0]) * float(m[j][0])
			if float(m[j][0]) > 0.0 and vr >= 0.15 * float(rap[j]) and vr <= 1.6 * float(rap[j]) and absf(float(m[j][1]) * float(rap[j]) - vr) > 1e-4:
				ok_m = false
		ok_m = ok_m and absf(pw - 1.0) < 1e-4
		print("  %.1f  %s" % [vr, str(m.map(func(e): return [snappedf(float(e[0]), 0.01), snappedf(float(e[1]), 0.01)]))])
	_verif("paliers : puissance constante et hauteur rendant la vitesse vraie", ok_m)
	var seule: Array = SonsTrains.melange_paliers(0.5, [1.0])
	_verif("paliers : une seule boucle → poids 1, hauteur = rapport", absf(float(seule[0][0]) - 1.0) < 1e-6 and absf(float(seule[0][1]) - 0.5) < 1e-6)
	# chargement réel : boucles présentes (prises privées s'il y en a, sinon le son synthétisé)
	var st: Node = SonsTrains.new()
	st._ready()
	var noms: Array = st._a_paliers.map(func(e): return String(e[1]))
	var prive: String = String((st._sons["train_cremaillere"] as Resource).resource_path) if st._sons.has("train_cremaillere") else "?"
	print("  boucles de roulement chargées : %s ; pleine vitesse depuis %s" % [str(noms), prive])
	_verif("roulement chargé (au moins la boucle de pleine vitesse)", "train_cremaillere" in noms)
	st.free()
	# comme dans le jeu public (sans prises privées) : les prises publiques, avec leur boucle très lente
	SonsTrains.regler_sans_prives(true)
	var pu: Node = SonsTrains.new()
	pu._ready()
	SonsTrains.regler_sans_prives(false)
	var noms_pu: Array = pu._a_paliers.map(func(e): return [String(e[1]), float(e[2])])
	var src_pu: String = String((pu._sons["train_cremaillere"] as Resource).resource_path) if pu._sons.has("train_cremaillere") else "?"
	print("  sans prises privées : %s ; pleine vitesse depuis %s" % [str(noms_pu), src_pu])
	_verif("sans prises privées : prise publique de pleine vitesse", src_pu.begins_with(SonsTrains.DOSSIER_PRISES))
	_verif("sans prises privées : boucle très lente en premier palier, rapports croissants",
			noms_pu.size() == 2 and String(noms_pu[0][0]) == "train_cremaillere_tres_lent" and float(noms_pu[0][1]) < float(noms_pu[1][1]))
	# prises publiques du 26/12/2026 : traction, démarrage, freinage, sifflet
	for nom_pu in ["train_traction", "train_demarrage", "train_freinage", "train_sifflet"]:
		var ch_pu: String = String((pu._sons[nom_pu] as Resource).resource_path) if pu._sons.has(nom_pu) else "?"
		_verif("sans prises privées : %s vient des prises publiques" % nom_pu, ch_pu.begins_with(SonsTrains.DOSSIER_PRISES), ch_pu)
	if pu._sons.has("train_freinage"):
		var d_fr: float = (pu._sons["train_freinage"] as AudioStream).get_length()
		_verif("train_freinage : l'arrêt (%.1f s) tombe dans la prise (%.1f s)" % [SonsTrains.T_ARRET_FREINAGE, d_fr], d_fr > SonsTrains.T_ARRET_FREINAGE)
	_verif("signal de départ : le sifflet s'il est chargé", pu._son_depart() == ("train_sifflet" if pu._sons.has("train_sifflet") else "train_depart"))
	pu.free()
	_jeux_de_sons()


## Jeu de sons par ligne (27/12/2026) : chaque jeu, avec et sans prises privées, prend ses sons où il doit.
func _jeux_de_sons() -> void:
	var prive: String = "res://modeles_prives/"
	var public_j: String = SonsTrains.DOSSIER_PRISES
	for sans in [false, true]:
		SonsTrains.regler_sans_prives(sans)
		var st: Node = SonsTrains.new()
		st._ready()
		for jeu in SonsTrains.JEUX:
			st._charger(jeu)
			st._poser_jeu(jeu)
			var src: Dictionary = st._jeux[jeu]["sources"]
			var sans_txt: String = "sans prises privées" if sans else "avec prises privées"
			print("  jeu « %s », %s : %s ; paliers %s" % [jeu, sans_txt, str(src), str(st._jeux[jeu]["paliers"])])
			var manque: Array = []
			for nom in ["train_cremaillere", "train_traction", "train_gong", "train_portes", "train_depart", "train_arret", "quai_foule",
					"train_demarrage", "train_freinage"]:
				if not st._sons.has(nom) or (st._sons[nom] as AudioStream).get_length() < 0.3:
					manque.append(nom)
			_verif("jeu « %s », %s : aucun son manquant" % [jeu, sans_txt], manque.is_empty(), str(manque))
			var boucles_ok: bool = true
			for nom in st._sons:
				if st._sons[nom] is AudioStreamOggVorbis:
					boucles_ok = boucles_ok and (st._sons[nom] as AudioStreamOggVorbis).loop == (nom in SonsTrains.BOUCLES)
			_verif("jeu « %s », %s : boucles bouclées, sons brefs non" % [jeu, sans_txt], boucles_ok)
			var prives: Array = src.keys().filter(func(n): return String(src[n]).begins_with(prive))
			if sans or jeu == "jungfrau":
				_verif("jeu « %s », %s : aucune prise privée" % [jeu, sans_txt], prives.is_empty(), str(prives))
			if jeu == "jungfrau":
				_verif("jeu « jungfrau », %s : roulement, traction, démarrage, freinage et sifflet de la Jungfrau" % sans_txt,
					["train_cremaillere", "train_cremaillere_tres_lent", "train_traction", "train_demarrage", "train_freinage", "train_sifflet"].all(
						func(n): return String(src.get(n, "")).begins_with(public_j)))
			if jeu == "gornergrat":
				_verif("jeu « gornergrat », %s : pas de sifflet" % sans_txt, not st._sons.has("train_sifflet") and st._son_depart() == "train_depart")
			if jeu == "gornergrat" and not sans and ResourceLoader.exists(prive + "sons/complet/train_gong.ogg"):
				var attendus: Array = SonsTrains.JEUX[jeu]["prives"]
				_verif("jeu « gornergrat » : ses %d prises, toutes privées" % attendus.size(), attendus.all(func(n): return n in prives), str(prives))
				_verif("jeu « gornergrat » : l'arrêt (%.1f s) tombe dans sa prise de freinage" % SonsTrains.T_ARRET_FREINAGE,
					(st._sons["train_freinage"] as AudioStream).get_length() > SonsTrains.T_ARRET_FREINAGE)
			if jeu == "" and not sans:
				_verif("jeu commun : ni carillon, ni traction du Gornergrat", prives.all(func(n): return n in SonsTrains.PRIVES_COMMUNS), str(prives))
		st.free()
	SonsTrains.regler_sans_prives(false)
	# passage d'une ligne à l'autre : les boucles s'éteignent avant l'échange, jamais plus de quatre voix
	var pj: Node = SonsTrains.new()
	get_root().add_child(pj)
	pj.set_process(false)
	pj._jeu_ligne = {"g": "gornergrat", "j": "jungfrau"}
	var voix_max: int = 0
	var pas_max: int = 0
	var saut: float = -60.0
	for cle in ["g", "j", "", "g", "j", "g"]:
		var pas: int = 0
		while not pj._prendre_jeu({"cle": cle}, 1.0 / 60.0):
			pas += 1
			if pas > 120:
				break
		pas_max = maxi(pas_max, pas)
		for e in pj._a_paliers:
			saut = maxf(saut, (e[0] as AudioStreamPlayer).volume_db if not (e[0] as AudioStreamPlayer).playing and (e[0] as AudioStreamPlayer).stream != null else -60.0)
		for k in range(90):
			pj._roulement(-6.0, 0.8, true, 1.0 / 60.0)
			pj._boucle(pj._b, "train_traction", -10.0, 1.0, 1.0 / 60.0)
			voix_max = maxi(voix_max, pj._voix())
		_verif("passage à la ligne « %s » : jeu « %s » posé, ses boucles jouent" % [cle, pj._jeu], pj._jeu == String(pj._jeu_ligne.get(cle, ""))
			and pj._joueurs_boucles().any(func(q): return q.playing) and pj._joueurs_boucles().all(func(q): return not q.playing or q.stream in pj._sons.values()))
	_verif("passage d'un jeu à l'autre : éteint en moins de 0,3 s, à −59 dB au plus", pas_max > 0 and pas_max <= 18 and saut <= -59.0, "%d images, %.1f dB" % [pas_max, saut])
	_verif("passage d'un jeu à l'autre : quatre voix au plus", voix_max <= 4, str(voix_max))
	pj.free()
	var lu: Dictionary = SonsTrains.jeux_de('{"trains":[{"cle":"a","rame":{"sons":"gornergrat"}},{"cle":"b","rame":{"sons":"inconnu"}},{"cle":"c"},{"cle":"d","rame":{"sons":3}}]}')
	_verif("donnée « sons » de l'annexe : lue, inconnue ou mal formée ignorée", lu == {"a": "gornergrat"}, str(lu))
	_verif("annexe mal formée ou vide : jeu commun partout", SonsTrains.jeux_de("[]").is_empty() and SonsTrains.jeux_de("").is_empty())


# --- en station --------------------------------------------------------------------------------------------------------

func _tick() -> void:
	_f += 1
	if Time.get_ticks_msec() > 12 * 60 * 1000:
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
		_f_mes = _f
		return
	# (comme banc_pulse : une seconde en skieur avant d'aller à la remontée)
	if _etape == 1 and (_f < _f_mes + 60 or not _main.mode_skieur):
		return
	if _etape == 1:
		_etape = 2
		_t0_ms = Time.get_ticks_msec()
		print("en skieur à l'image %d" % _f)
	if _ligne_cle != "" and not _bord and _etape == 2 and Time.get_ticks_msec() - _t0_ms > 120000:
		_verif("à bord en moins de 120 s après l'entrée en skieur", false, "ligne %s, prête %s" % [_ligne_cle,
			str(_lg.get("pret")) if _lg != null else "introuvable"])
		_fin()
		return
	if _ligne_cle != "":
		_tick_remontee()
	elif _train_cle != "":
		_tick_train()


func _fin() -> void:
	print("BANC_SONS_VITESSE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_etape = 99


func _voix() -> int:
	var n: int = 0
	for p in _main.find_children("*", "AudioStreamPlayer", true, false):
		if (p as AudioStreamPlayer).playing:
			n += 1
	for p3 in _main.find_children("*", "AudioStreamPlayer3D", true, false):
		if (p3 as AudioStreamPlayer3D).playing:
			n += 1
	return n


func _tick_remontee() -> void:
	if _etape == 99:
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	var rd: RemonteesDomaine = _main.remontees
	if _lg == null:
		for e in rd.lignes:
			if String(e[0].name) == _ligne_cle:
				_lg = e[0]
		if _lg == null:
			_verif("ligne %s trouvée" % _ligne_cle, false)
			_fin()
			return
		_main.aller_a_remontee(_lg)
		print("aller à %s" % _ligne_cle)
		return
	if not bool(_lg.get("pret")):
		if _f % 600 == 0:
			print("  (attente : ligne pas prête, image %d)" % _f)
		return
	var sons: SonsRemontees = rd.sons
	var vs: Array = _lg.get("_vehicules")
	if not _bord:
		# (comme banc_pulse --a-bord : une cabine du train arrêté au milieu de la gare aval)
		if _f % 600 == 0:
			print("  (attente d'un train en gare aval : câble %.2f m/s, reprise %.1f s)" % [float(_lg.get("vitesse_reelle")), float(_lg.call("pulse_reprise"))])
		if float(_lg.call("pulse_reprise")) <= 1.0:
			return
		for i in range(vs.size()):
			if _lg.zone_vehicule(i) == "gare_aval":
				var zv: Array = _lg.zone(float(vs[i][1]))
				if absf(float(zv[1]) - float(zv[2]) * 0.5) < 1.0:
					rd._asseoir_cabine(_lg, i, 0, "gare_aval", false)
					_bord = true
					Prof.actif = true
					Prof.t.clear()
					_f_mes = _f
					print("assis dans la cabine %d ; t (s), zone, câble (m/s), cabine (m/s), prise, volume (dB), hauteur, voix" % i)
					return
		return
	_t += 1.0 / 60.0
	var i_b: int = int(rd.a_bord[1]) if not rd.a_bord.is_empty() else 0
	var vc: float = float(_lg.get("vitesse_reelle"))
	var vv: float = sons._v_vehicule(_lg, i_b)
	_voix_max = maxi(_voix_max, _voix())
	if vc > float(_lg.get("vitesse")) * 0.97:
		_croisiere += 1.0 / 60.0
	if _urgence_t < 0.0 and _croisiere > 5.0:
		_urgence_t = _t
		_lg.call("arret_urgence")
		print("  — arrêt d'urgence à t=%.1f s —" % _t)
	_t_ech -= 1.0 / 60.0
	if _t_ech <= 0.0:
		_t_ech = 0.5
		var nom: String = String(sons._ligne.stream.resource_path.get_file().get_basename()) if sons._ligne.stream != null else "-"
		print("  %6.1f  %-10s %5.2f  %5.2f  %-10s %6.1f  %.2f  %d" % [_t, _lg.zone_vehicule(i_b), vc, vv, nom, sons._ligne.volume_db,
			sons._ligne.pitch_scale, _voix()])
		_releves.append([_t, vv, sons._ligne.volume_db, sons._ligne.pitch_scale, nom])
	if _urgence_t > 0.0 and _t - _urgence_t > 12.0:
		var n_img: int = maxi(_f - _f_mes, 1)
		var us: float = float(Prof.t.get("sons_remontees", 0)) / n_img
		print("coût SonsRemontees : %.1f µs par image en moyenne (%d images) ; voix jouées au plus : %d" % [us, n_img, _voix_max])
		# contrôles : en ligne, le volume monte avec la vitesse de la cabine ; après l'urgence, silence relatif
		var lignes: Array = _releves.filter(func(x): return String(x[4]) == "pano_ligne")
		var lent: Array = lignes.filter(func(x): return float(x[1]) > 1.0 and float(x[1]) < 5.0 and float(x[0]) < _urgence_t)
		var vite: Array = lignes.filter(func(x): return float(x[1]) > 9.5 and float(x[0]) < _urgence_t)
		if not lent.is_empty() and not vite.is_empty():
			_verif("en ligne : plus fort et plus aigu à 10 m/s qu'entre 1 et 5 m/s", float(vite[-1][2]) > float(lent[0][2]) + 3.0 and float(vite[-1][3]) > float(lent[0][3]) + 0.1,
				"%.1f dB / %.2f contre %.1f dB / %.2f" % [float(vite[-1][2]), float(vite[-1][3]), float(lent[0][2]), float(lent[0][3])])
		else:
			print("  (pas de relevé en ligne lent et rapide : départ en gare, voir le tableau)")
		var dernier: Array = _releves[-1]
		_verif("arrêt d'urgence : cabine arrêtée, silence relatif", float(dernier[1]) < 0.3 and float(dernier[2]) <= -15.0,
			"%.2f m/s, %.1f dB" % [float(dernier[1]), float(dernier[2])])
		if String(sons._prises(_lg)) == "pano":
			var vn_p: float = maxf(float(_lg.vitesse), 0.1)
			var pire_h: float = 0.0
			for x_p in _releves:
				if String(x_p[4]) in ["pano_ligne", "pano_gare"] and float(x_p[2]) > -45.0 and float(x_p[1]) > 1.0:
					pire_h = maxf(pire_h, absf(float(x_p[3]) - clampf(float(x_p[1]) / vn_p, 0.2, 1.1)))
			_verif("Panoramic : hauteur de la boucle = vitesse de la cabine / vitesse de ligne (à 0,12 près, lissage compris)", pire_h < 0.12, "écart au plus %.2f" % pire_h)
		_fin()


func _tick_train() -> void:
	if _etape == 99:
		return
	var td: Node = _main.get_node_or_null("Trains")
	if td == null or not bool(td.get("pret")) or (td.get("rames") as Array).is_empty():
		return
	var l: Dictionary = {}
	for l0 in td.get("lignes"):
		if String(l0["cle"]) == _train_cle:
			l = l0
	if l.is_empty():
		_verif("ligne de train %s trouvée" % _train_cle, false)
		_fin()
		return
	var r: Dictionary = {}
	for r0 in td.get("rames"):
		if r0["ligne"] == l:
			r = r0
			break
	var sons: Node = null
	for c in td.get_children():
		if c.get_script() == SonsTrains:
			sons = c
	_verif("sons des trains posés", sons != null)
	if sons == null:
		_fin()
		return
	sons.set_process(false)
	var jeu: String = sons._jeu_ligne.get(_train_cle, "")
	print("jeu de sons de la ligne : « %s »" % jeu)
	if _jeu_attendu != "-":
		_verif("jeu de sons attendu : « %s »" % _jeu_attendu, jeu == _jeu_attendu, "« %s »" % jeu)
	var joues: Dictionary = {}             # fichier → pas où il s'entend (boucles) ou est lancé (sons brefs)
	# cycle entier (montée, terminus, descente) à pas de 0,25 s : l'état de la rame à u, la rame passée à sons_trains
	var duree: float = float(l["T"])
	var cycle: float = float(l["C"])
	var dt: float = 0.25
	var u: float = 0.0
	var t_aff: float = 0.0
	var annonces: Array = []
	var us_tot: int = 0
	var n: int = 0
	var voix_max: int = 0
	var par_phase: Dictionary = {}
	var brefs: Dictionary = {}             # son bref → nombre de fois joué
	var u_frein: float = -1.0
	var avances: Array = []                # s entre le lancement de train_freinage et l'arrêt de la rame
	print("%s : %.0f m, montée en %.0f s, %d arrêts ; u (s), s (m), v (m/s), pente, effort, roulement dB / hauteur, traction dB / hauteur, voix" % [
		_train_cle, float(l["L"]), duree, (l["stops"] as Array).size()])
	while u < cycle - 1.0:
		var e: Dictionary = td.etat(l, u)
		e["v"] = float(e["v"]) * float(l["regime"])
		r["etat"] = e
		var t0: int = Time.get_ticks_usec()
		sons._t += dt
		sons._a_bord(dt, r)
		for c_b in sons._file:
			if float(c_b[0]) <= sons._t:
				brefs[c_b[1]] = int(brefs.get(c_b[1], 0)) + 1
				if String(c_b[1]) == "train_freinage":
					u_frein = u
				var f_b: String = (c_b[3] as Resource).resource_path
				joues[f_b] = int(joues.get(f_b, 0)) + 1
		if u_frein >= 0.0 and absf(float(e["v"])) < 0.05:
			avances.append(u - u_frein)
			u_frein = -1.0
		sons._jouer_file()
		us_tot += Time.get_ticks_usec() - t0
		for nom_j in sons._sons:
			for p_j in sons._joueurs_boucles():
				if p_j.playing and p_j.stream == sons._sons[nom_j]:
					var f_j: String = String(sons._jeux[jeu]["sources"][nom_j])
					joues[f_j] = int(joues.get(f_j, 0)) + 1
		n += 1
		var an: String = String(td.get("annonce"))
		if an != "" and (annonces.is_empty() or annonces[-1] != an):
			annonces.append(an)
		var m: Dictionary = sons.mesure
		voix_max = maxi(voix_max, int(m.get("voix", 0)))
		var ph: String = "arret" if absf(float(m["v"])) < 0.05 else ("montee" if float(m["v"]) > 0.0 else "descente")
		if absf(float(m["v"])) > 0.95 * float(l["v_ligne"]) or ph == "arret":
			par_phase[ph] = [float(m["roul_db"]), float(m["roul_h"]), float(m["trac_db"]), float(m["trac_h"]), float(m["pente"]), float(m["effort"])]
		t_aff -= dt
		if t_aff <= 0.0:
			t_aff = 30.0
			print("  %6.0f  %6.0f  %+5.2f  %+.3f  %+5.2f  %6.1f / %.2f  %6.1f / %.2f  %d" % [u, float(e["s"]), float(m["v"]), float(m["pente"]),
				float(m["effort"]), float(m["roul_db"]), float(m["roul_h"]), float(m["trac_db"]), float(m["trac_h"]), int(m["voix"])])
		u += dt
	print("relevés à pleine vitesse et à l'arrêt [roulement dB, hauteur, traction dB, hauteur, pente, effort] : " + str(par_phase))
	print("annonces : %d — %s" % [annonces.size(), " | ".join(annonces)])
	print("coût sons_trains : %.1f µs par appel (%d appels) ; voix au plus : %d" % [float(us_tot) / maxi(n, 1), n, voix_max])
	print("fichiers joués : %s" % str(joues))
	var etrangers: Array = joues.keys().filter(func(f): return not (f in (sons._jeux[jeu]["sources"] as Dictionary).values()))
	_verif("tous les sons joués sont du jeu « %s »" % jeu, etrangers.is_empty() and sons._jeu == jeu, str(etrangers))
	print("sons brefs joués : %s ; train_freinage lancé avant l'arrêt de (s) : %s" % [str(brefs), str(avances)])
	if sons._sons.has("train_freinage"):
		_verif("train_freinage lancé à chaque arrêt, %.1f s avant (à 1,5 s près)" % SonsTrains.T_ARRET_FREINAGE,
				not avances.is_empty() and avances.all(func(a): return absf(float(a) - SonsTrains.T_ARRET_FREINAGE) < 1.5), str(avances))
		_verif("autant de démarrages que de freinages (à un près)", absi(int(brefs.get("train_demarrage", 0)) - int(brefs.get("train_freinage", 0))) <= 1)
	var arrets: int = (l["stops"] as Array).filter(func(st): return String(st["nom"]) != "" and not bool(st.get("garage", false))).size()
	_verif("une annonce par arrêt et par sens (%d arrêts nommés)" % arrets, annonces.size() >= 2 * (arrets - 1), "%d annonces" % annonces.size())
	if par_phase.has("montee") and par_phase.has("descente"):
		_verif("traction plus forte en montée qu'en descente", float(par_phase["montee"][2]) > float(par_phase["descente"][2]))
		_verif("hauteur du roulement = vitesse dans les deux sens", absf(float(par_phase["montee"][1]) - float(par_phase["descente"][1])) < 0.05)
	_verif("à l'arrêt : roulement coupé", par_phase.has("arret") and float(par_phase["arret"][0]) <= -59.0)
	_verif("quatre voix au plus", voix_max <= 4, str(voix_max))
	_fin()
