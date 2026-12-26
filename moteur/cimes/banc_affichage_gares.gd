## Affichage voyageurs des gares de train (affichage_gares.gd) : écran des départs et plaques au nom de la gare.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_affichage_gares.gd -- --mode=normal --depart=domaine \
##       --heure-jeu=2026-02-15T11:00 --station=X.cimes [--gare=MOT] [--capture=DOSSIER]
## Contrôles : chaque arrêt nommé a son écran et au moins une plaque ; chaque écran a des départs ; aucun texte de marque
## ou d'exploitant ; le tableau change quand le premier train part ; coût par image du script (moyen, pire).
## --capture (avec rendu) : la gare dont le nom contient MOT, trois vues (écran, plaque, quai) → DOSSIER/*.png.
## Sortie : « [OK] / [ECHEC] … », « BANC_AFFICHAGE_GARES … » puis « BANC_AFFICHAGE_GARES_OK » ou « … ECHEC ».
extends SceneTree

const INTERDITS: Array = ["SNCF", "TER ", "COTEP", "MBC", "CFF", "SBB", "BVZ", "MGB", "GORNERGRAT BAHN", " GGB", "TMR", "INOUI"]
const GENERIQUES: Array = ["sommet", "gare", "aval", "amont", "haut", "bas", "terminus", "station", "arrêt", "gare haute",
	"gare basse", "gare amont", "gare aval", "départ", "arrivée", ""]
var _main: Node
var _trains: Node = null
var _aff: Node = null
var _ok: bool = true
var _f: int = 0
var _etape: int = 0
var _gare_mot: String = "chamonix"
var _capture: String = ""
var _cam: Camera3D = null
var _i: int = -1
var _vues: Array = []
var _attente: int = 0
var _premier: Array = []
var _sk_pos: Vector3 = Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gare="):
			_gare_mot = a.trim_prefix("--gare=").to_lower()
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_AFFICHAGE_GARES_" + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _textes() -> Array:
	var out: Array = []
	var pile: Array = [_aff]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		if n is Label3D:
			out.append((n as Label3D).text)
		pile.append_array(n.get_children())
	return out


func _tick() -> void:
	_f += 1
	if Time.get_ticks_msec() > 110 * 60 * 1000:
		_verif("banc terminé dans le temps", false, "étape %d" % _etape)
		_fin()
		return
	if _etape == 0:
		_trains = _main.get_node_or_null("Trains")
		if _trains == null or not _trains.pret or _main.skieur == null or not _main.skieur.actif or _trains.rames.is_empty():
			if Time.get_ticks_msec() > 90 * 60 * 1000:
				_verif("trains posés", false, "rien après 90 minutes")
				_fin()
			return
		# (captures : après l'écran d'attente de la porte, qui couvre la scène jusqu'à la fin du chargement)
		var porte: Node = get_root().get_node_or_null("CimesPorte")
		if _capture != "" and porte != null and porte.get("_voile") != null:
			return
		_aff = _trains.get_node_or_null("AffichageGares")
		_verif("affichage posé", _aff != null and not _aff.gares.is_empty(), "%d gares" % (_aff.gares.size() if _aff != null else 0))
		if not _ok:
			_fin()
			return
		var sans_ecran: Array = []
		var sans_plaque: Array = []
		var sans_depart: Array = []
		var n_pl: int = 0
		for i in range(_aff.gares.size()):
			var ga: Dictionary = _aff.gares[i]
			if not ga.has("faces"):
				sans_ecran.append(ga["nom"])
			n_pl += (ga["plaques"] as Array).size() / 2
			if (ga["plaques"] as Array).is_empty():
				sans_plaque.append(ga["nom"])
			if _aff.departs_gare(i).is_empty():
				sans_depart.append(ga["nom"])
			if _i < 0 and String(ga["nom"]).to_lower().contains(_gare_mot) and ga.has("faces"):
				_i = i
		_verif("un écran par arrêt nommé", sans_ecran.is_empty(), ", ".join(sans_ecran))
		_verif("des plaques à chaque arrêt nommé", sans_plaque.is_empty(), "%d plaques ; sans : %s" % [n_pl, ", ".join(sans_plaque)])
		# numéro de voie : au moins un panneau par voie (trois faces par panneau), le numéro de l'écran des départs
		var sans_voie: Array = []
		var n_pv: int = 0
		for ga in _aff.gares:
			var vus: Dictionary = {}
			for lb in ga.get("panneaux_voie", []):
				vus[(lb as Label3D).text] = true
				n_pv += 1
			if not vus.has(str(int(ga["voie"]))) or (bool(ga["double"]) and not vus.has(str(int(ga["voie"]) + 1))):
				sans_voie.append(ga["nom"])
		_verif("un numéro de voie sur chaque quai", sans_voie.is_empty(), "%d panneaux ; sans : %s" % [n_pv / 3, ", ".join(sans_voie)])
		_verif("des départs à chaque écran", sans_depart.is_empty(), ", ".join(sans_depart))
		# terminus et gares au nom générique (« sommet », « gare »…) : un nom de lieu à mettre dans les données de la station
		var generiques: Array = []
		for ga3 in _aff.gares:
			var stops3: Array = ga3["l"]["stops"]
			var desc3: Dictionary = ga3["l"]["desc"]
			var b0: String = _aff.nom_public(String(stops3[0]["nom"]))
			var b1: String = _aff.nom_public(String(stops3[stops3.size() - 1]["nom"]))
			for nm in [ga3["nom"], b0 if b0 != "" else String(desc3.get("vers_debut", "")), b1 if b1 != "" else String(desc3.get("vers_fin", ""))]:
				var nl: String = String(nm).to_lower().strip_edges()
				var lu: String = "%s « %s »" % [ga3["l"]["cle"], nm]
				if (GENERIQUES.has(nl) or nl.begins_with("départ") or nl.begins_with("arrivée")) and not generiques.has(lu):
					generiques.append(lu)
		_verif("aucun terminus ni gare au nom générique", generiques.is_empty(), ", ".join(generiques))
		_verif("gare « %s » trouvée" % _gare_mot, _i >= 0)
		if _i < 0:
			_fin()
			return
		var ga2: Dictionary = _aff.gares[_i]
		print("BANC_AFFICHAGE_GARES gare=%s ligne=%s voie=%d plaques=%d" % [ga2["nom"], ga2["l"]["cle"], ga2["voie"], (ga2["plaques"] as Array).size() / 2])
		# caméra : devant la face avant de l'écran de la gare choisie
		var fx: Transform3D = ga2["faces"][0]
		_cam = Camera3D.new()
		_cam.fov = 50.0
		_cam.near = 0.05
		get_root().add_child(_cam)
		var oeil: Vector3 = fx.origin + fx.basis.z * 2.3 - Vector3(0.0, 0.55, 0.0)
		_vues.append([oeil, fx.origin, "ecran"])
		var pl: Label3D = (ga2["plaques"] as Array)[0]
		var px: Transform3D = pl.global_transform
		# (plaque : depuis le quai, 1,3 m devant elle côté voie et 4,5 m plus loin le long du quai)
		_vues.append([px.origin + px.basis.z * 1.3 + px.basis.x * 4.5 - Vector3(0.0, 0.75, 0.0), px.origin, "plaque"])
		_vues.append([px.origin + px.basis.z * 1.5 + px.basis.x * 12.0 - Vector3(0.0, 0.4, 0.0), (px.origin + fx.origin) * 0.5, "quai"])
		# (numéro de voie : depuis le quai, face à la plaque en travers ; puis depuis la voie, face à la plaque tournée vers elle)
		var pv: Array = ga2.get("panneaux_voie", [])
		if pv.size() >= 3:
			var v0: Transform3D = (pv[0] as Label3D).global_transform
			var v2: Transform3D = (pv[2] as Label3D).global_transform
			_vues.append([v0.origin + v0.basis.z * 7.0 - Vector3(0.0, 0.9, 0.0), v0.origin, "voie_quai"])
			_vues.append([v2.origin + v2.basis.z * 3.2 + v2.basis.x * 4.0 - Vector3(0.0, 0.5, 0.0), v2.origin, "voie_train"])
		# tout le quai : en hauteur au-dessus de la voie, à 30 m au-delà du centre, regard vers le centre du quai
		var centre_g: Vector3 = ga2["centre"]
		var le_long: Vector3 = (px.origin - centre_g)
		le_long.y = 0.0
		var dir_l: Vector3 = px.basis.x if px.basis.x.dot(le_long) >= 0.0 else -px.basis.x
		_vues.append([centre_g + dir_l * 30.0 + px.basis.z * 3.0 + Vector3(0.0, 4.5, 0.0), centre_g + Vector3(0.0, 2.0, 0.0) - px.basis.z * 2.0, "quai_long"])
		# le piéton, derrière l'écran (hors des vues)
		_sk_pos = fx.origin - fx.basis.z * 1.5 - Vector3(0.0, 2.2, 0.0)
		_etape = 1
		_aff.vue_banc = _cam
		_poser_vue(0)
		return
	var sk: Node3D = _main.skieur
	sk.global_position = _sk_pos
	sk.set("velocity", Vector3.ZERO)
	_cam.make_current()
	_attente += 1
	if _etape == 1:
		if _attente < 150:
			return
		var rangs: Array = _aff.rangs_affiches
		_verif("écran rempli", not rangs.is_empty(), str(rangs))
		for r in rangs:
			print("  départ : ", " | ".join(PackedStringArray(r.map(func(x: Variant) -> String: return str(x)))))
		var mauvais: Array = []
		for t in _textes():
			for m in INTERDITS:
				if String(t).to_upper().contains(m):
					mauvais.append(t)
		_verif("aucune marque ni exploitant", mauvais.is_empty(), ", ".join(mauvais))
		var n_lb: int = 0
		for t2 in _textes():
			n_lb += 1
		print("BANC_AFFICHAGE_GARES label3d=%d gares=%d cout_moyen_us=%.1f cout_max_us=%d" % [n_lb, _aff.gares.size(), _aff.cout_moyen_us, _aff.cout_max_us])
		if _capture != "":
			DirAccess.make_dir_recursive_absolute(_capture)
			get_root().get_texture().get_image().save_png(_capture.path_join("ecran.png"))
		_premier = _aff.departs_gare(_i)[0]
		# le premier train part : horaire avancé jusqu'à 2 s après son départ
		_trains.instant_fige = _trains.instant() + float(_premier[0]) + 2.0
		_etape = 2
		_attente = 0
		return
	if _etape == 2:
		if _attente < 90:
			return
		var apres: Array = _aff.departs_gare(_i)
		var parti: bool = apres.is_empty() or String(apres[0][3]) != String(_premier[3]) or float(apres[0][0]) > float(_premier[0])
		_verif("le train parti quitte le tableau", parti, "avant %s %s, après %s" % [_premier[3], _premier[4], str(apres[0].slice(2, 5)) if not apres.is_empty() else "rien"])
		var r0: Array = _aff.rangs_affiches[0] if not _aff.rangs_affiches.is_empty() else []
		_verif("l'écran suit", r0.is_empty() or String(r0[2]) != String(_premier[3]) or float(apres[0][0]) > 1.0, str(r0))
		print("BANC_AFFICHAGE_GARES cout_moyen_us=%.1f cout_max_us=%d" % [_aff.cout_moyen_us, _aff.cout_max_us])
		if _capture == "":
			_fin()
			return
		_poser_vue(1)
		_etape = 3
		_attente = 0
		return
	if _etape >= 3:
		if _attente < 40:
			return
		get_root().get_texture().get_image().save_png(_capture.path_join(String(_vues[_etape - 2][2]) + ".png"))
		if _etape - 2 >= _vues.size() - 1:
			_fin()
			return
		_poser_vue(_etape - 1)
		_etape += 1
		_attente = 0


func _poser_vue(j: int) -> void:
	_cam.global_position = _vues[j][0]
	_cam.look_at(_vues[j][1], Vector3.UP)
	_cam.make_current()
