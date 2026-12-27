## Éclairage de nuit des véhicules où l'on monte (22/12/2026, « vérifie que l'éclairage nocturne fonctionne dedans ») :
## télécabines (vieille 4 places, œuf, Diamond récentes, Omega V…), 3S, funitel, téléphériques, pulsé, Funival.
## Pour chaque ligne : (1) de dehors, la nuit, les vitres d'un véhicule en ligne luisent (émission > 0) ; (2) assis
## dedans, la lumière de la cabine est là (plafonnier : une vraie lumière accrochée au véhicule, PC ; ambiante d'abri
## sinon) ; (3) lancé à midi (--heure-jeu=…T12:00), tout éteint (sauf l'intérieur d'un funiculaire tout souterrain). Avec un DOSSIER, une capture de dehors et une de
## dedans (nom : <clé>_dehors.png, <clé>_dedans.png), et le coût de l'image (temps CPU/GPU, appels de dessin).
## Sans liste, une ligne par type de véhicule de la station (catalogue imprimé : « NUIT_TYPE »).
##   godot --path moteur -s cimes/banc_nuit_vehicules.gd -- [DOSSIER] --mode=normal --depart=domaine --station=X.cimes \
##       --heure-jeu=2026-02-15T21:30 --meteo=beau [--lignes=clé,clé] [--max=N] [--images=N]
## Sortie : « NUIT_VEH … » par contrôle, « NUIT_COUT … » par vue, puis BANC_NUIT_VEHICULES OK / ECHEC.
extends SceneTree

const GareTcdModerne: GDScript = preload("res://scripts/gare_tcd_moderne.gd")

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _etape: String = "init"
var _t: float = 0.0
var _dossier: String = ""
var _cles: Array = []
var _auto: bool = true
var _max: int = 8
var _cle: String = ""
var _lg: LigneRemontee = null
var _i: int = -1
var _images: int = 40
var _cam: Camera3D = null
var _vue: String = ""
var _f_vue: int = 0
var _debut: int = 0
var _mesures: Array = []          # [cpu ms, gpu ms, appels de dessin] des dernières images de la vue
var _sans_annexes: int = -1
var _t_passage: float = 0.0      # images d'attente d'un véhicule à portée
var _retente: bool = false
var _avec_train: bool = false
var _train: String = ""               # (--train[=CLÉ] : une voiture de train, le joueur à bord, à quai)
var _rame: Dictionary = {}
var _voiture: Node3D = null
var _attente: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dossier = a
		elif a.begins_with("--lignes="):
			_cles = Array(a.trim_prefix("--lignes=").split(","))
			_auto = false
		elif a.begins_with("--max="):
			_max = int(a.trim_prefix("--max="))
		elif a.begins_with("--train"):
			_train = a.trim_prefix("--train").trim_prefix("=")
			_avec_train = true
		elif a.begins_with("--images="):
			_images = maxi(8, int(a.trim_prefix("--images=")))
	if _dossier != "":
		DirAccess.make_dir_recursive_absolute(_dossier)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam != null and is_instance_valid(_cam) and _vue != "":
			_poser_camera()
			if not _cam.current:
				_cam.make_current())
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("NUIT_VEH %s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_NUIT_VEHICULES " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)


func _aller(e: String) -> void:
	_etape = e
	_t = 0.0


## Type de véhicule d'une ligne, avant sa construction (mêmes règles que LigneRemontee pour la caisse).
static func type_de(lg: LigneRemontee) -> String:
	if lg is Funival:
		return "funival"
	if lg.pulsee():
		return "pulse"
	if lg is Telepherique or lg.vaetvient():
		return "telepherique"
	if lg.tricable():
		return "3s"
	if not lg.famille.begins_with("cabine"):
		return ""
	if lg.famille.contains("funitel"):
		return "funitel"
	if String(lg.name) in VehiculeRemontee.OEUF_LIGNES:
		return "oeuf"
	if GareTcdModerne.ligne(lg):
		return "moderne_%d" % lg.places_tc()
	var cons: String = lg.constructeur.to_lower()
	if lg.famille == "cabine_omega4" and (cons.contains("doppelmayr") or cons.contains("garaventa")) and lg.annee >= 2018 \
			and lg.places_tc() in [0, 10]:
		return "omega5"
	if lg.famille == "cabine_ancienne" and cons.contains("poma") and lg.annee > 0 and lg.annee < 1980 and lg.places_tc() <= 4:
		return "oeuf"
	return "%s_%d" % [lg.famille, lg.places_tc()]


## Véhicule en ligne, à 40-200 m de la gare aval (le plus proche de 90 m) ; téléphérique : n'importe lequel en ligne.
func _vehicule(lg: LigneRemontee) -> int:
	var best: int = -1
	var dmin: float = INF
	var a: Vector3 = lg.global_transform * Vector3(0, lg.terrain(0.0), 0)
	for i in range(lg.nombre_vehicules()):
		if lg.zone_vehicule(i) != "ligne" or not lg.vehicule_a_jour(i):
			continue
		var v: Node3D = lg._vehicules[i][0]
		var d: float = Vector2(v.global_position.x - a.x, v.global_position.z - a.z).length()
		if lg is Telepherique:
			d = 90.0 + float(i)
		if d > 40.0 and d < 200.0 and absf(d - 90.0) < dmin:
			dmin = absf(d - 90.0)
			best = i
	return best


## Boîte (monde) des maillages d'un véhicule.
static func boite(v: Node3D) -> AABB:
	var bb: AABB = AABB()
	var premier: bool = true
	for n in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.size.length() > 20.0 or b.get_center().distance_to(v.global_position) > 15.0:
			continue          # (câble, voie, pièce lointaine : pas la caisse)
		bb = b if premier else bb.merge(b)
		premier = false
	return bb


## Vitres d'un véhicule : matières transparentes de ses maillages (surfaces, surcharges). [nombre, lueur la plus faible]
static func lueur_vitres(v: Node3D) -> Array:
	var vues: Dictionary = {}
	var peints: Dictionary = {}              # numéros et logos peints : transparents, ombrés la nuit, pas des vitres
	for e2 in RemonteeKit._peintures:
		if int(e2[2]) == RemonteeKit.PEINT_OMBRE:
			peints[(e2[0] as WeakRef).get_ref()] = true
	for n in v.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = n
		if not gi.is_visible_in_tree():
			continue
		var mats: Array = []
		if gi.material_override != null:
			mats.append(gi.material_override)
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = gi
			for k in range(mi.mesh.get_surface_count()):
				var m: Material = mi.get_active_material(k)
				if m != null:
					mats.append(m)
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null \
				and (gi as MultiMeshInstance3D).multimesh.mesh != null:
			var mm: Mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			for k2 in range(mm.get_surface_count()):
				if mm.surface_get_material(k2) != null:
					mats.append(mm.surface_get_material(k2))
		for m2 in mats:
			if m2 is StandardMaterial3D and not peints.has(m2) and (m2 as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
					and (m2 as StandardMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				vues[m2] = true
	var mini_: float = INF
	var maxi_: float = 0.0
	for m3 in vues:
		var sm: StandardMaterial3D = m3
		var e: float = sm.emission_energy_multiplier if sm.emission_enabled else 0.0
		mini_ = minf(mini_, e)
		maxi_ = maxf(maxi_, e)
	return [vues.size(), mini_ if not vues.is_empty() else 0.0, maxi_]


func _poser_camera() -> void:
	if _voiture != null and is_instance_valid(_voiture):
		var pl: float = float(_rame["ligne"]["plancher"])
		if _vue == "dehors":
			_cam.fov = 50.0
			_cam.look_at_from_position(_voiture.to_global(Vector3(7.0, pl + 2.2, 6.0)), _voiture.to_global(Vector3(0, pl + 1.2, 0)),
				Vector3.UP)
		else:
			_cam.fov = 75.0
			_cam.look_at_from_position(_voiture.to_global(Vector3(0.3, pl + 1.55, 1.5)), _voiture.to_global(Vector3(-0.4, pl + 1.2, -4.0)),
				Vector3.UP)
		return
	if _lg == null or not is_instance_valid(_lg) or _i < 0:
		return
	var v: Node3D = _lg._vehicules[_i][0]
	var b: Basis = v.global_transform.basis.orthonormalized()
	var bb: AABB = boite(v)
	var c: Vector3 = bb.get_center()
	if bb.size.length() < 0.5:
		c = v.global_position + Vector3(0, -2.0, 0)   # (rien de détaillé encore : la caisse sous la pince)
		bb = AABB(c - Vector3(1.5, 1.5, 1.5), Vector3(3, 3, 3))
	if _vue == "dehors":
		var r: float = maxf(bb.size.length() * 0.9, 5.0)
		_cam.fov = 45.0
		_cam.look_at_from_position(c + b.x * r + b.z * r * 0.55 + Vector3(0, r * 0.15, 0), c, Vector3.UP)
	else:
		var sk: SkieurJoueur = _main.skieur
		var oeil: Vector3 = sk._visuel.global_transform * Vector3(0, 1.25, 0) if sk.assis or not _main.remontees.a_bord.is_empty() \
			else c
		if v is VehiculeRemontee:
			# (milieu de la caisse à hauteur d'assise : la boîte des maillages comprend la suspente)
			c = v.to_global(Vector3(0.0, (v as VehiculeRemontee).place_assise(1).y + 0.4, 0.0))
		var vers: Vector3 = Vector3(c.x - oeil.x, 0.0, c.z - oeil.z)
		if vers.length() < 0.3:
			vers = -b.z
		vers = vers.normalized()
		_cam.fov = 75.0
		_cam.look_at_from_position(oeil + vers * 0.25, oeil + vers * 3.0 + Vector3(0, -0.35, 0), Vector3.UP)


func _voile_pose() -> bool:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).layer == 120:
			return true
	return false


func _annexes_pretes() -> bool:
	var tr: Node = _main.get_node_or_null("Trains")
	var ed: Node = _main.get_node_or_null("Edifices")
	if tr == null and ed == null:
		if _sans_annexes < 0:
			_sans_annexes = _f
		return _f > _sans_annexes + 180
	return (tr == null or bool(tr.get("pret"))) and (ed == null or bool(ed.get("pret")))


func _mesurer() -> void:
	var vp: RID = get_root().get_viewport_rid()
	_mesures.append([RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if _mesures.size() > 30:
		_mesures.pop_front()


func _cout(nom: String) -> void:
	var s: Array = [0.0, 0.0, 0.0]
	for m in _mesures:
		for k in range(3):
			s[k] += float(m[k])
	var n: float = maxf(1.0, float(_mesures.size()))
	print("NUIT_COUT %s %s : cpu %.2f ms, gpu %.2f ms, appels de dessin %d, temps d'image %.2f ms (%d images)" % [_cle, nom,
		s[0] / n, s[1] / n, int(s[2] / n), 1000.0 / maxf(1.0, Engine.get_frames_per_second()), _mesures.size()])


func _capture(nom: String) -> void:
	_cout(nom)
	if _dossier == "":
		return
	var fichier: String = "%s/%s_%s.png" % [_dossier, _cle, nom]
	var err: int = get_root().get_texture().get_image().save_png(fichier)
	print("NUIT_VEH image %s (erreur %d)" % [fichier, err])


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() > 900000:
			_verif("station chargée", false, "relief pas prêt")
			_fin()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		if _f > _t0 + 7200:
			_verif("remontées posées", false, "rien après deux minutes de jeu")
			_fin()
		return
	var sk: SkieurJoueur = _main.skieur
	var rm: RemonteesDomaine = _main.remontees
	_t += 1.0 / 60.0
	_mesurer()
	match _etape:
		"init":
			if _auto:
				_auto = false
				var vus: Dictionary = {}
				for e in rm.lignes:
					var lg0: LigneRemontee = e[0]
					var ty: String = type_de(lg0)
					if ty != "" and not vus.has(ty):
						vus[ty] = String(lg0.name)
				for ty2 in vus:
					print("NUIT_TYPE %s : %s" % [ty2, vus[ty2]])
					if _cles.size() < _max:
						_cles.append(vus[ty2])
			if _avec_train:
				_avec_train = false
				_aller("train")
				return
			if _cles.is_empty():
				_fin()
				return
			_cle = _cles.pop_front()
			_lg = rm.ligne_par_id(_cle)
			_i = -1
			_vue = ""
			if _lg == null:
				_verif("ligne « %s »" % _cle, false, "absente")
				return
			if not rm.a_bord.is_empty():
				rm.a_bord = []
			sk.embarque = false
			sk.lever()
			_main.aller_a_remontee(_lg)
			_debut = Time.get_ticks_msec()
			_aller("construction")
		"train":
			_etape_train(sk)
		"construction":
			_main.collisions.assurer_autour(_lg.global_transform.origin)
			if _lg.pret and _lg.roule and _t > 3.0 and not _voile_pose() and _annexes_pretes():
				_i = _vehicule(_lg)
				if _i >= 0:
					if _cam == null:
						_cam = Camera3D.new()
						_cam.near = 0.05
						_cam.far = 250000.0
						get_root().add_child(_cam)
					_vue = "dehors"
					_f_vue = _f
					_aller("dehors")
			elif Time.get_ticks_msec() - _debut > 900000:
				_verif("%s construite" % _cle, false, "pas prête après 900 s réelles")
				_aller("init")
		"dehors":
			if _f - _f_vue >= _images:
				var v: Node3D = _lg._vehicules[_i][0]
				var lv: Array = lueur_vitres(v)
				if int(lv[0]) == 0 and not _retente:
					# (véhicule encore dessiné en lointain : le plus proche du joueur, dessiné en détail)
					_retente = true
					var dm: float = INF
					for i2 in range(_lg.nombre_vehicules()):
						var v3: Node3D = _lg._vehicules[i2][0]
						var d3: float = v3.global_position.distance_to(_main.skieur.global_position)
						if _lg.zone_vehicule(i2) == "ligne" and d3 > 12.0 and d3 < dm and int(lueur_vitres(v3)[0]) > 0:
							dm = d3
							_i = i2
					_f_vue = _f
					return
				# (aucun à portée de détail — grandes cabines très espacées : on attend qu'il en passe un, on s'y pose)
				if int(lv[0]) == 0 and _t_passage < 60.0 * 240.0:
					for i3 in range(_lg.nombre_vehicules()):
						var v4: Node3D = _lg._vehicules[i3][0]
						var d4: float = v4.global_position.distance_to(_main.skieur.global_position)
						if _lg.zone_vehicule(i3) == "ligne" and d4 > 8.0 and d4 < 120.0 and int(lueur_vitres(v4)[0]) > 0:
							_i = i3
							_f_vue = _f - _images + 20      # (20 images : la caméra y est, l'éclairage aussi)
							return
					_t_passage += 1.0
					return
				_t_passage = 0.0
				_retente = false
				var nuit: float = float(_main.etat_jour.get("eclairage", 0.0))
				print("NUIT_VEH %s (%s) : éclairage du jour %.2f, %d vitres, lueur %.2f à %.2f" % [_cle, type_de(_lg), nuit,
					lv[0], lv[1], lv[2]])
				if nuit > 0.5:
					_verif("%s (%s) : vitres éclairées vues de dehors" % [_cle, type_de(_lg)], int(lv[0]) > 0 and float(lv[1]) > 0.05,
						"%d vitres, lueur min %.2f" % [lv[0], lv[1]])
				else:
					_verif("%s (%s) : vitres éteintes de jour" % [_cle, type_de(_lg)], float(lv[2]) < 0.01, "lueur max %.2f" % lv[2])
				_capture("dehors")
				# assis dans ce véhicule
				var vr: Node3D = _lg._vehicules[_i][0]
				if vr is VehiculeRemontee and (vr as VehiculeRemontee).cabine:
					var vv: VehiculeRemontee = vr
					sk.activer(vv.vers_monde(vv.place_assise(1)) + Vector3(0, 0.05, 0), 0.0)
					rm._asseoir_cabine(_lg, _i, mini(1, vv.places_banquette() - 1), "gare_aval", false)
				_vue = "dedans"
				_f_vue = _f
				_aller("dedans")
		"dedans":
			if _f - _f_vue >= _images:
				var nuit2: float = float(_main.etat_jour.get("eclairage", 0.0))
				var v2: Node3D = _lg._vehicules[_i][0]
				var en: EclairagesNuit = _main.eclairages_nuit
				var pl: OmniLight3D = en._plafonnier if en != null and is_instance_valid(en._plafonnier) else null
				var a_bord: bool = not rm.a_bord.is_empty()
				var lum_veh: Array = []
				for o in v2.find_children("*", "Light3D", true, false):
					# (phares d'une rame : allumés en tunnel à toute heure, pas l'éclairage de la cabine)
					if (o as Light3D).visible and (o as Light3D).light_energy > 0.05 and not String(o.name).begins_with("Phare"):
						lum_veh.append(o.name)
				var reel: bool = EclairagesNuit.lumieres_max() > 0
				var ambiance: float = _main._env.ambient_light_energy
				print("NUIT_VEH %s lieu : sous Funival %s, Perce-Neige %s, tunnel %s, souterrain %s, cabine %s" % [_cle,
					_main._camera_sous_funival(), _main.skieur_au_perce_neige(), _main._skieur_en_tunnel(),
					_main.camera_souterrain_funival(), _main.cabine_du_skieur() != null])
				if pl != null and "--sonde" in OS.get_cmdline_user_args():
					for n9 in (v2 as Node3D).find_children("*", "MeshInstance3D", true, false):
						var mi9: MeshInstance3D = n9
						if mi9.mesh == null or not mi9.is_visible_in_tree():
							continue
						var ms: Array = []
						for k9 in range(mi9.mesh.get_surface_count()):
							var m9: Material = mi9.get_active_material(k9)
							if m9 is StandardMaterial3D:
								var sm9: StandardMaterial3D = m9
								ms.append("%s a%.2f sh%d cull%d" % [sm9.resource_name, sm9.albedo_color.v, sm9.shading_mode, sm9.cull_mode])
							else:
								ms.append(str(m9))
						print("NUIT_SONDE %s : %s calques %d, à %.2f m du plafonnier, %s" % [mi9.name, mi9.get_path(), mi9.layers,
							(mi9.global_transform * mi9.get_aabb().get_center()).distance_to(pl.global_position), ms])
				if pl != null:
					print("NUIT_VEH %s plafonnier en %s (repère du véhicule), assise en %s" % [_cle, (v2 as Node3D).to_local(pl.global_position).snappedf(0.01),
						(v2 as VehiculeRemontee).place_assise(1).snappedf(0.01) if v2 is VehiculeRemontee else "-"])
				print("NUIT_VEH %s dedans : à bord %s, lieu %d, ambiante %.2f, plafonnier %s, lumières du véhicule %s" % [_cle,
					a_bord, int(_main.lieu_lumiere), ambiance, "oui (%.2f)" % pl.light_energy if pl != null else "non", lum_veh])
				# (funiculaire tout souterrain : dans le tunnel, la rame est éclairée dedans à toute heure, comme la nuit)
				var toujours: bool = _lg is Funival and (_lg as Funival).tout_souterrain
				if nuit2 > 0.5 or toujours:
					if v2 is VehiculeRemontee:
						_verif("%s : à bord" % _cle, a_bord)
					_verif("%s : lumière dans la cabine la nuit" % _cle, (not reel or not lum_veh.is_empty())
						and (int(_main.lieu_lumiere) == 1 or not v2 is VehiculeRemontee
						or _main.camera_souterrain_funival()), "lumières %s, lieu %d" % [lum_veh, int(_main.lieu_lumiere)])
				else:
					_verif("%s : cabine éteinte de jour" % _cle, lum_veh.is_empty(), str(lum_veh))
				_capture("dedans")
				_vue = ""
				if not rm.a_bord.is_empty():
					rm.a_bord = []
				sk.embarque = false
				sk.lever()
				_aller("init")


## Voiture de train, le joueur debout dedans, la rame arrêtée au terminus (comme banc_trains) : vue de dedans et de
## dehors, plafonnier et lieu de lumière.
func _etape_train(sk: SkieurJoueur) -> void:
	var tr: Node = _main.get_node_or_null("Trains")
	if _rame.is_empty():
		if tr == null or not bool(tr.get("pret")):
			if _t > 300.0:
				_verif("trains posés", false)
				_aller("init")
			return
		for r in tr.rames:
			if _train == "" or String(r["ligne"]["cle"]) == _train:
				_rame = r
				break
		if _rame.is_empty():
			_verif("train « %s »" % _train, false, "absent")
			_aller("init")
			return
		_cle = "train_" + String(_rame["ligne"]["cle"])
		_voiture = _rame["voitures"][0]["noeud"]
		var l: Dictionary = _rame["ligne"]
		tr.instant_fige = 2.0 * float(l["T"]) + float(tr.get("TERMINUS_S") if tr.get("TERMINUS_S") != null else 50.0) + 6.0 - float(_rame["phase"]) + float(l["retard"])
		_attente = 0
		return
	var l1: Dictionary = _rame["ligne"]
	var e: Dictionary = _rame["etat"]
	_attente += 1
	if _cam == null:
		_cam = Camera3D.new()
		_cam.near = 0.05
		_cam.far = 250000.0
		get_root().add_child(_cam)
	if _vue == "":
		if sk.chausse:
			sk.chausse = false
		sk.velocity = Vector3.ZERO
		if e.is_empty() or not bool(_rame.get("vue", false)) or (_rame["voitures"][0]["corps"] as StaticBody3D).collision_layer == 0 \
				or float(e["portes"]) < 1.0 or _attente < 30:
			if not e.is_empty():
				sk.global_position = tr_point(l1, e) + Vector3(0.0, 12.0, 0.0)
				sk.support = null
				_main.collisions.assurer_autour(sk.global_position)
			if _attente > 7200:
				_verif("%s : rame posée au terminus" % _cle, false)
				_voiture = null
				_aller("init")
			return
		if _voile_pose():
			return
		sk.global_position = _voiture.to_global(Vector3(0.0, float(l1["plancher"]) + 0.05, 0.0))
		_main.collisions.assurer_autour(sk.global_position)
		_vue = "dedans"
		_f_vue = _f
		return
	if _f - _f_vue < _images + 60:
		return
	var nuit: float = float(_main.etat_jour.get("eclairage", 0.0))
	if _vue == "dedans":
		var lum: Array = []
		for o in _voiture.find_children("*", "Light3D", true, false):
			if (o as Light3D).visible and (o as Light3D).light_energy > 0.05:
				lum.append(o.name)
		print("NUIT_VEH %s dedans : support %s, lieu %d, ambiante %.2f, lumières de la voiture %s" % [_cle,
			sk.support == _voiture, int(_main.lieu_lumiere), _main._env.ambient_light_energy, lum])
		_verif("%s : le joueur à bord" % _cle, sk.support == _voiture)
		if nuit > 0.5:
			_verif("%s : lumière dans la voiture la nuit" % _cle, (EclairagesNuit.lumieres_max() == 0 or not lum.is_empty())
				and int(_main.lieu_lumiere) == 1, "lumières %s, lieu %d" % [lum, int(_main.lieu_lumiere)])
		else:
			_verif("%s : voiture éteinte de jour" % _cle, lum.is_empty(), str(lum))
		_capture("dedans")
		_vue = "dehors"
		_f_vue = _f
		return
	var lv: Array = lueur_vitres(_voiture)
	print("NUIT_VEH %s dehors : %d vitres, lueur %.2f à %.2f" % [_cle, lv[0], lv[1], lv[2]])
	_capture("dehors")
	_vue = ""
	_voiture = null
	_aller("init")


static func tr_point(l: Dictionary, e: Dictionary) -> Vector3:
	var tr: Node = (Engine.get_main_loop() as SceneTree).root.find_child("Trains", true, false)
	return tr.point_voie(l, float(e["s"]), e["evite"])
