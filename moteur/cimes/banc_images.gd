## Où passe chaque image : physique, scripts, fin d'arbre (transformations envoyées, appels différés), dessin (fil
## principal, attente de la carte comprise), hors image (son, entrées, plafond d'images). Sans synchronisation d'écran,
## pour séparer le travail de l'attente. Puis les mêmes images avec une partie du jeu figée ou cachée, et le coût de
## chaque fonction des remontées actives.
##   godot [--headless] --fixed-fps 60 --path moteur -s cimes/banc_images.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --cran=1 --station=X.cimes [--a=ligne] [--images=300] [--etats=tout,lignes_figees] \
##       [--fonctions] [--capture=dossier]
## Sortie : une ligne « IMAGES_ETAT {…} » par état (médiane et 99e centile en ms ; « alternance » : écart médian d'une
## image à la suivante), « LIGNE … » par remontée active, « FONCTIONS … » le coût médian de chaque étape de la ligne.
extends SceneTree

const PARTS: Array = ["image", "physique", "scripts", "fin_arbre", "dessin", "hors_image", "ligne_remontee", "rendu_cpu", "prepa", "gpu"]
var _main: Node
var _f: int = 0
var _e: int = 0
var _n: int = 300
var _attente: int = 1800
var _a: String = ""
var _fonctions: bool = false
var _capture: String = ""
var _etats: PackedStringArray = ["tout", "lignes_figees", "remontees_cachees", "sans_ombres", "tout"]
var _k: int = -1
var _f_etat: int = 0
var _mes: Dictionary = {}
var _cache: Array = []
var _t_phys: int = 0
var _t_debut: int = 0
var _t_fin: int = 0
var _t_avant: int = 0
var _t_apres: int = 0
var _prec: int = 0
var _lr0: int = 0
var _ecran: bool = false


class Fin extends Node:
	var banc: SceneTree
	func _process(_d: float) -> void:
		banc._t_fin = Time.get_ticks_usec()


func _initialize() -> void:
	seed(28)
	_ecran = DisplayServer.get_name() != "headless"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			_n = maxi(30, int(a.trim_prefix("--images=")))
		elif a.begins_with("--attente="):
			_attente = int(a.trim_prefix("--attente="))
		elif a.begins_with("--a-bord="):
			_a_bord = a.trim_prefix("--a-bord=")
			_a = _a_bord
		elif a.begins_with("--a="):
			_a = a.trim_prefix("--a=")
		elif a.begins_with("--etats="):
			_etats = a.trim_prefix("--etats=").split(",")
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
		elif a == "--fonctions":
			_fonctions = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	if _ecran:
		RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
		if not "--avec-synchro" in OS.get_cmdline_user_args():
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var fin: Fin = Fin.new()
	fin.banc = self
	fin.process_priority = 2000000
	get_root().add_child(fin)
	RenderingServer.frame_pre_draw.connect(func() -> void: _t_avant = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _t_apres = Time.get_ticks_usec())
	physics_frame.connect(func() -> void:
		if _t_phys == 0:
			_t_phys = Time.get_ticks_usec())
	process_frame.connect(_tick)


## Début des scripts de l'image : l'image précédente est finie, on la note.
func _tick() -> void:
	var t: int = Time.get_ticks_usec()
	_f += 1
	var debut: int = _t_phys if _t_phys != 0 else t
	if _k >= 0 and _f - _f_etat > 61 and _prec != 0:
		var avant: int = _t_avant if _t_avant > _t_fin else _t_fin
		var apres: int = _t_apres if _t_apres > avant else avant
		var vp: RID = get_root().get_viewport_rid()
		var lr: int = int(Prof.t.get("ligne_remontee", 0))
		_note("image", debut - _prec)
		_note("physique", _t_debut - _prec)
		_note("scripts", _t_fin - _t_debut)
		_note("fin_arbre", avant - _t_fin)
		_note("dessin", apres - avant)
		_note("hors_image", debut - apres)
		_note("ligne_remontee", lr - _lr0)
		if _ecran:
			_note("rendu_cpu", int(1000.0 * RenderingServer.viewport_get_measured_render_time_cpu(vp)))
			_note("prepa", int(1000.0 * RenderingServer.get_frame_setup_time_cpu()))
			_note("gpu", int(1000.0 * RenderingServer.viewport_get_measured_render_time_gpu(vp)))
	_lr0 = int(Prof.t.get("ligne_remontee", 0))
	_prec = debut
	_t_phys = 0
	_t_debut = t
	_suite()
	_t_debut = Time.get_ticks_usec()


func _note(c: String, us: int) -> void:
	(_mes[c] as Array).append(us / 1000.0)


## --a-bord=ligne : assis dans un véhicule de cette ligne, vers le milieu de la montée. --a-bord-tout : comme avant le
## 28/12/2026, tous les véhicules de la ligne prise en nœuds complets, à toute distance (comparaison).
var _a_bord: String = ""
var _assis: bool = false


class ToutPres extends Node:
	var lg: LigneRemontee = null

	func _process(_d: float) -> void:        # (premier enfant du domaine : après lui, avant les lignes)
		lg.vue_active = false


func _asseoir() -> void:
	var rd: Variant = _main.remontees
	for e in rd.lignes:
		var lg: LigneRemontee = e[0]
		if String(lg.name) != _a_bord:
			continue
		var j: int = -1
		var mieux: float = INF
		for i in range(lg._vehicules.size()):
			var ecart: float = absf(-(lg._vehicules[i][0] as Node3D).position.z - lg.longueur_h() * 0.45)
			if rd._brin_montant(lg, i) and ecart < mieux:
				mieux = ecart
				j = i
		if (lg._vehicules[j][0] as VehiculeRemontee).cabine:
			rd._asseoir_cabine(lg, j, 0, lg.zone_vehicule(j), false)
		else:
			rd._asseoir_siege(lg, j, 0, true)
		if "--a-bord-tout" in OS.get_cmdline_user_args():
			var tp: ToutPres = ToutPres.new()
			tp.lg = lg
			rd.add_child(tp)
			rd.move_child(tp, 0)
		print("A_BORD %s véhicule %d" % [lg.name, j])


func _suite() -> void:
	if _e == 0:
		if _main.mode_skieur and _main.skieur != null and _main.skieur.actif and _main.remontees != null and _main.remontees.pret:
			_e = _f
			if _a != "":
				for e in _main.remontees.lignes:
					if String(e[0].name) == _a:
						_main.aller_a_remontee(e[0])
		elif _f > 60000:
			print("IMAGES_ETAT {\"ok\": false}")
			quit(1)
		return
	if _f < _e + _attente:
		return
	if _a_bord != "" and not _assis:
		_assis = true
		_e = _f
		_asseoir()
		return
	if _k < 0 or _f - _f_etat >= 61 + _n:
		if _k >= 0:
			_rendre()
		_k += 1
		if _k >= _etats.size():
			if _fonctions:
				_couter()
			_k = -1
			_f = -1000000
			FinBanc.quitter(self, _main, 0)
			return
		if _k == 0:
			for e in _main.remontees.lignes:
				var lg: LigneRemontee = e[0]
				if lg.roule and lg.is_processing():
					var vus: int = 0
					for v in lg._vehicules:
						vus += int((v[0] as Node3D).visible)
					print("LIGNE %s %s pas %d noyau %s véhicules %d (nœuds visibles %d) pylônes %d nœuds %d, vue %s, multimaillages %d, visibles à moins de 130 m %d" % [lg.name, lg.famille,
						lg.pas_lod, lg._noyau != null, lg._vehicules.size(), vus, lg._pyl.size(), lg.find_children("*", "", true, false).size(),
						lg.vue_active, lg._rids_loin.size(), lg._vehicules.filter(func(x: Array) -> bool: return (x[0] as Node3D).visible \
							and Vector2((x[0] as Node3D).position.x - lg.point_vue.x, (x[0] as Node3D).position.z - lg.point_vue.z).length() < 130.0).size()])
			if _capture != "" and _ecran:
				get_root().get_texture().get_image().save_png(_capture + ".png")
		Prof.actif = true
		_mettre(_etats[_k])
		_f_etat = _f
		_mes = {}
		for c in PARTS:
			_mes[c] = []


func _rendre() -> void:
	var out: Dictionary = {"etat": _etats[_k]}
	for c in PARTS:
		var x: Array = _mes[c]
		if x.is_empty():
			continue
		var alt: Array = []
		for i in range(1, x.size()):
			alt.append(absf(x[i] - x[i - 1]))
		x.sort()
		alt.sort()
		out[c] = [snappedf(x[x.size() / 2], 0.01), snappedf(x[int(x.size() * 0.99)], 0.01), snappedf(alt[alt.size() / 2], 0.01)]
	out["noeuds"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _ecran:
		out["appels"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		out["objets"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		out["triangles"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("IMAGES_ETAT ", JSON.stringify(out))
	for c2 in _cache:
		if is_instance_valid(c2[0]):
			(c2[0] as Object).set(c2[1], c2[2])
	_cache.clear()


func _regler(o: Object, p: String, v: Variant) -> void:
	if o != null:
		_cache.append([o, p, o.get(p)])
		o.set(p, v)


func _mettre(etat: String) -> void:
	match etat:
		"lignes_figees":
			# (« roule » coupé : la ligne ne bouge plus aucun nœud, tout reste dessiné)
			for e in _main.remontees.lignes:
				if (e[0] as LigneRemontee).is_processing():
					_regler(e[0], "roule", false)
		"remontees_cachees":
			_regler(_main.remontees, "visible", false)
		"skieurs_figes":
			for s in _main.find_children("*", "SkieursPistes", true, false):
				_regler(s, "process_mode", Node.PROCESS_MODE_DISABLED)
		"sans_ombres":
			for l in _main.find_children("*", "DirectionalLight3D", true, false):
				_regler(l, "shadow_enabled", false)


## Coût de chaque étape d'une ligne (µs, médiane de 120 pas), dans l'ordre de _process_corps.
func _couter() -> void:
	var d: float = 1.0 / 60.0
	var tot: Dictionary = {}
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		if not lg.roule or not lg.is_processing() or lg.vaetvient():      # (va-et-vient : sa marche est à part, Telepherique)
			continue
		var et: Array = [["vent", lg._maj_vent], ["poids", lg._maj_poids_vehicules.bind(d)], ["sieges_vides", lg._maj_sieges_vides.bind(d)],
			["air", lg._maj_air_vehicules.bind(d)], ["vitesse", lg._regler_vitesse.bind(d)], ["elastique", lg._maj_elastique.bind(d)],
			["onde", lg._maj_onde.bind(d)], ["portillons", lg._maj_portillons.bind(d)],
			["etape", (lg._etape_noyau if lg._noyau != null and lg._noyau_valide() else lg._etape_gdscript).bind(d)],
			["pylones_lod", lg._pyl_maj.bind(d)], ["galets", lg._galets]]
		if lg.tricable():
			et.append_array([["caler_cavaliers", lg._caler_cavaliers], ["tourner_cavaliers", lg._tourner_cavaliers.bind(d)], ["tracteur_3s", lg._lever_tracteur_3s]])
		if lg.pulsee():
			et.append(["pinces_tracteur", lg._pinces_tracteur])
		et.append_array([["pneus", lg._tourner_pneus.bind(d)], ["roues", lg._roues_proches.bind(d)], ["pinces_gare", func() -> void: PinceCable.rouler_en_gare(lg, d)],
			["passagers", lg._maj_passagers_dessines.bind(d)]])
		if lg._exploit != null:
			et.append(["exploitation", lg._exploit.avancer.bind(d)])
		var m: Dictionary = {}
		for k in range(120):
			lg._dt = d
			for x in et:
				var t0: int = Time.get_ticks_usec()
				(x[1] as Callable).call()
				if not m.has(x[0]):
					m[x[0]] = []
				m[x[0]].append(Time.get_ticks_usec() - t0)
		var txt: PackedStringArray = PackedStringArray()
		for c in m:
			var s: int = 0
			var p: Array = [0, 0]
			for j in range(m[c].size()):
				p[j % 2] += int(m[c][j])
			s = (int(p[0]) + int(p[1])) / 120
			tot[c] = int(tot.get(c, 0)) + s
			if s >= 15:
				txt.append("%s %d (%d/%d)" % [c, s, int(p[0]) / 60, int(p[1]) / 60])
		print("FONCTIONS %s (µs par pas, pairs/impairs) : %s" % [lg.name, " · ".join(txt)])
	print("FONCTIONS total ", JSON.stringify(tot))
