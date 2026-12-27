## Banc des téléskis (chantier « mécanismes réels », étape 6) : une ligne courte de la famille --famille (600 m à
## 25 %, trois pylônes, comme banc_modele --modele=ligne), skieurs tirés dessinés, marche puis ARRÊT D'URGENCE.
## À chaque image, pour chaque perche : bout de la perche (rondelle, archet ou assiette) relativement à son
## articulation — saut d'une image à l'autre (perche qui se replie d'un coup au lâcher, par exemple), angle d'une
## perche libre avec la verticale (en marche, pendant l'arrêt d'urgence), longueur revenue au repos après un lâcher.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_teleski.gd -- --famille=perche_tbar [--strict]
##   godot --fixed-fps 60 --path moteur -s cimes/banc_teleski.gd -- --famille=F --capture=DOSSIER
##       (captures : perche à vide, perche tenue en montée — comme par le joueur, de T_PRISE à T_LACHER —, la même
##       0,8 s après le lâcher, gare amont, arrêt d'urgence)
##   ... -- --famille=F --camera=aval|amont [--capture=DOSSIER] : caméra fixe sur le départ (prise de la perche par les
##       skieurs tirés) ou sur l'arrivée (rail de décrochage) ; avec --capture, une série d'images (une toutes les 0,4 s).
##       (et l'attache de près, de côté et de dessous, à vide et tirée)
## Relevé « saut max par endroit » : prise (2·recul de course depuis le nez aval), ligne, gare amont.
## --strict : code de sortie 1 si un saut dépasse SAUT_MAX ou si une perche libre dépasse ANGLE_MAX (sinon relevé).
extends SceneTree
const F: GDScript = preload("res://cimes/formes.gd")
const SAUT_MAX: float = 0.15          # m par image (9 m/s) : au-delà, la perche « téléporte »
const ANGLE_MAX: float = 60.0         # degrés : perche libre au-delà, physiquement impossible ici
const T_URGENCE: float = 32.0
const T_FIN: float = 46.0
var _ll: LigneRemontee
var _cam: Camera3D
var _f: int = 0
var _capture: String = ""
var _strict: bool = false
var _prec: Dictionary = {}            # i → [bout relatif, tendue]
var _lacher: Dictionary = {}          # i → temps du lâcher
var _sauts: int = 0
var _saut_max: float = 0.0
var _saut_ou: String = ""
var _ang_ou: String = ""
var _types: Dictionary = {}          # sauts par zone et état (T : tenue, L : libre)
var _ang_marche: float = 0.0
var _ang_urgence: float = 0.0
var _nan: int = 0
var _lachers: int = 0
var _repos_ok: int = 0
var _repos_ko: int = 0
var _l_repos: Dictionary = {}         # i → longueur pivot-bout au repos (relevée à la première image libre au départ)
var _cible: int = -1
var _vue_fixe: String = ""             # "", "aval", "amont"
var _saut_endroit: Dictionary = {}     # endroit → saut max (m)
var _pose_cam: Array = []


func _initialize() -> void:
	var fam: String = "perche_tbar"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--famille="):
			fam = a.trim_prefix("--famille=")
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
		elif a.begins_with("--camera="):
			_vue_fixe = a.trim_prefix("--camera=")
	_strict = "--strict" in OS.get_cmdline_user_args()
	if _capture != "":
		DirAccess.make_dir_recursive_absolute(_capture)
	# relief de la pente (25 %, z < 0 vers l'amont) pour les skieurs tirés : sans lui, les skieurs des TKD restaient à la
	# hauteur de la pince (LigneRemontee._maj_skieurs_perches lit `relief` sur le parent de la ligne)
	var rel_src := GDScript.new()
	rel_src.source_code = "extends ReliefBuilder\nfunc hauteur_sol(x: float, z: float) -> float:\n\treturn maxf(-z, 0.0) * 0.25\n"
	rel_src.reload()
	var rac_src := GDScript.new()
	rac_src.source_code = "extends Node3D\nvar relief: ReliefBuilder = null\n"
	rac_src.reload()
	var racine: Node3D = rac_src.new()
	get_root().add_child(racine)
	racine.set("relief", rel_src.new())
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.70, 0.90)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.environment.ambient_light_energy = 0.7
	racine.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-42.0, 55.0, 0.0)
	soleil.light_energy = 1.3
	racine.add_child(soleil)
	# pente de neige sous la ligne (25 %)
	var sol := MeshInstance3D.new()
	var plan := PlaneMesh.new()
	plan.size = Vector2(80.0, 700.0)
	sol.mesh = plan
	sol.material_override = F.matiere(Color(0.90, 0.92, 0.95), 0.9)
	sol.rotation.x = atan(0.25)
	sol.position = Vector3(0.0, 300.0 * 0.25 - 0.06, -300.0)
	racine.add_child(sol)
	var ll := LigneRemontee.new()
	var prof := PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
	ll.profil = prof
	ll.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
	ll.famille = fam
	ll.voie = 3.0
	ll.vitesse = 3.0
	ll.espacement = 12.0
	ll.sens_droite = true
	ll.nom_ligne = "Banc"
	ll.diametre_cable = 16.0
	racine.add_child(ll)
	ll.construire()
	_ll = ll
	_cam = Camera3D.new()
	_cam.fov = 40.0
	racine.add_child(_cam)
	_cam.look_at_from_position(Vector3(14.0, 300.0 * 0.25 + 6.0, -290.0), Vector3(0.0, 300.0 * 0.25 + 2.0, -300.0))
	var xm: float = ll._x_brin(true)
	if _vue_fixe == "aval":
		var vis: Vector3 = Vector3(xm, ll.terrain(3.0) + 1.6, -3.0)
		_cam.look_at_from_position(vis + Vector3(signf(xm) * 7.0, 1.5, 3.5), vis)
	elif _vue_fixe == "amont":
		var lh: float = ll.longueur_h()
		var vis2: Vector3 = Vector3(xm, ll.terrain(lh) + 1.8, -(lh + 1.0))
		_cam.look_at_from_position(vis2 + Vector3(signf(xm) * 7.0, 1.2, 4.5), vis2)
	_cam.current = true
	if "--vues" in OS.get_cmdline_user_args():
		_photos.call_deferred()
	var v0: VehiculeRemontee = ll.get("_vehicules")[0][0]
	var tri: int = 0
	for mi in v0.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh != null:
			tri += (mi as MeshInstance3D).mesh.get_faces().size() / 3
	print("TELESKI %s : %d triangles par perche" % [fam, tri])


## --vues : gares et pylône, plusieurs angles, puis fin.
func _photos() -> void:
	var xm: float = _ll._x_brin(true)
	var sm: float = signf(xm)
	var lh: float = _ll.longueur_h()
	var ya: float = _ll.terrain(0.0)
	var yb: float = _ll.terrain(lh)
	var vues: Dictionary = {
		"depart_profil": [Vector3(xm + sm * 11.0, ya + 2.6, 2.5), Vector3(xm, ya + 3.0, 3.2)],
		"depart_avant": [Vector3(xm + sm * 5.0, ya + 2.4, -5.5), Vector3(xm, ya + 3.2, 2.0)],
		"depart_lacheur": [Vector3(xm + sm * 2.4, ya + 4.6, -0.6), Vector3(xm + sm * 0.1, ya + 4.6, 1.3)],
		"depart_arriere": [Vector3(xm + sm * 6.0, ya + 6.5, 13.0), Vector3(xm, ya + 4.2, 5.0)],
		"retour_profil": [Vector3(xm + sm * 13.0, yb + 3.0, -(lh + 6.0)), Vector3(0, yb + 3.0, -(lh + 6.0))],
		"retour_avant": [Vector3(xm + sm * 5.0, yb + 2.5, -(lh - 6.0)), Vector3(0, yb + 3.4, -(lh + 5.0))],
		"retour_arriere": [Vector3(-sm * 6.0, yb + 5.5, -(lh + 18.0)), Vector3(0, yb + 3.4, -(lh + 6.0))],
		"pylone": [Vector3(xm + sm * 5.5, _ll.terrain(150.0) + 2.6, -141.0), Vector3(0, _ll.terrain(150.0) + 3.6, -150.0)],
	}
	for k in range(400):
		await process_frame
	for nom in vues:
		_cam.fov = 58.0
		_cam.look_at_from_position(vues[nom][0], vues[nom][1])
		for k in range(4):
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [_capture, _ll.famille, nom])
	print("TELESKI vues : %d images" % vues.size())
	quit(0)


## Articulation et bout de la perche du véhicule (monde), longueur articulation-bout.
func _perche(v: VehiculeRemontee) -> Array:
	var bras: Node3D = v.get("_bras")
	var tige: Node3D = v.get("_perche_tige")
	if bras == null or tige == null:
		return []
	var bout: Vector3 = v.assiette_monde() if v.famille == "perche_debrayable" else tige.global_transform * Vector3(0.0, -1.15, 0.0)
	return [bras.global_position, bout]


func _process(dt: float) -> bool:
	_f += 1
	var t: float = _f / 60.0
	if _ll == null or not is_instance_valid(_ll):
		return false
	if absf(t - T_URGENCE) < 0.5 / 60.0:
		_ll.arret_urgence()
		print("TELESKI arrêt d'urgence à %.1f s (vitesse %.2f m/s)" % [t, _ll.vitesse_reelle])
	var veh: Array = _ll.get("_vehicules")
	var tendues: Dictionary = _ll.get("_tires_tendues")
	var magasin: Array = _ll.get("_au_magasin")
	for i in range(veh.size()):
		var v: VehiculeRemontee = veh[i][0]
		if v == null or not is_instance_valid(v):
			continue
		var p: Array = _perche(v)
		if p.is_empty():
			continue
		var rel: Vector3 = (p[1] as Vector3) - (p[0] as Vector3)
		if not rel.is_finite():
			_nan += 1
			continue
		var tendue: bool = tendues.has(i) or i == _ll.perche_joueur
		var au_rail: bool = not magasin.is_empty() and float(magasin[i]) >= 0.0
		if not _l_repos.has(i) and not tendue and t > 1.0 and t < 4.0:
			_l_repos[i] = rel.length()
		if t > 5.0 and _prec.has(i) and not au_rail:
			var d: float = (rel - (_prec[i][0] as Vector3)).length()
			var s_i: float = float(veh[i][1])
			var endroit: String = String(_ll.zone(s_i)[0])
			if endroit == "ligne" and _ll.course_prise(s_i) < 2.0 * RemonteesDomaine.RECUL_PERCHE + 1.0:
				endroit = "prise"
			_saut_endroit[endroit] = maxf(float(_saut_endroit.get(endroit, 0.0)), d)
			if d > _saut_max:
				_saut_max = d
				_saut_ou = "perche %d à %.1f s, %s, %s → %s" % [i, t, String(_ll.zone(float(veh[i][1]))[0]),
					"tendue" if bool(_prec[i][1]) else "libre", "tendue" if tendue else "libre"]
			if d > SAUT_MAX:
				_sauts += 1
				var cle: String = "%s %s→%s" % [String(_ll.zone(float(veh[i][1]))[0]), "T" if bool(_prec[i][1]) else "L", "T" if tendue else "L"]
				_types[cle] = int(_types.get(cle, 0)) + 1
				if _sauts <= 5 or d > 1.0:
					print("TELESKI saut %.2f m (perche %d, %.1f s, %s, %s)" % [d, i, t, String(_ll.zone(float(veh[i][1]))[0]), "lâcher" if bool(_prec[i][1]) and not tendue else "—"])
			if bool(_prec[i][1]) and not tendue:
				_lachers += 1
				_lacher[i] = t
		if not tendue and not au_rail and t > 5.0 and String(_ll.zone(float(veh[i][1]))[0]) == "ligne":
			var ang: float = rad_to_deg(acos(clampf(-rel.normalized().y, -1.0, 1.0)))
			if t < T_URGENCE:
				if ang > _ang_marche:
					_ang_ou = "perche %d à %.1f s, %s, %s" % [i, t, "montée" if (_ll._point_cable(float(veh[i][1]))[1] as Vector3).z < 0.0 else "descente",
						"lâchée à %.1f s" % float(_lacher[i]) if _lacher.has(i) else "jamais tenue ici"]
				_ang_marche = maxf(_ang_marche, ang)
			else:
				_ang_urgence = maxf(_ang_urgence, ang)
		if _lacher.has(i) and t - float(_lacher[i]) > 6.0:
			# 6 s après le lâcher : revenue au repos (longueur et aplomb) ?
			_lacher.erase(i)
			if not tendue:
				var ok: bool = absf(rel.length() - float(_l_repos.get(i, rel.length()))) < 0.10
				if ok:
					_repos_ok += 1
				else:
					_repos_ko += 1
		_prec[i] = [rel, tendue]
	_tenir(t, veh)
	if _capture != "":
		_captures(t, veh, tendues)
	if t >= T_FIN:
		var echec: bool = _nan > 0 or (_strict and (_sauts > 0 or _ang_marche > ANGLE_MAX or _ang_urgence > ANGLE_MAX))
		print("TELESKI %s : %d perches, sauts > %.2f m : %d (max %.2f m), lâchers %d, revenues au repos 6 s après : %d / %d, angle libre max en marche %.1f°, pendant l'arrêt d'urgence %.1f°, NaN %d" % [
			_ll.famille, veh.size(), SAUT_MAX, _sauts, _saut_max, _lachers, _repos_ok, _repos_ok + _repos_ko, _ang_marche, _ang_urgence, _nan])
		print("TELESKI sauts par zone et état : %s" % str(_types))
		var se: Array = []
		for k in _saut_endroit:
			se.append("%s %.3f m" % [k, float(_saut_endroit[k])])
		print("TELESKI saut max par endroit : %s" % ", ".join(se))
		print("TELESKI plus grand saut : %s ; plus grand angle libre en marche : %s" % [_saut_ou, _ang_ou])
		print("BANC_TELESKI %s" % ("ECHEC" if echec else "OK"))
		quit(1 if echec else 0)
	return false


## Perche tenue comme par le joueur (RemonteesDomaine : perche_joueur, tendre_perche à chaque image vers ses hanches,
## puis longueur_perche(0) au lâcher), de T_PRISE à T_LACHER : prise en montée près du milieu de la ligne.
const T_PRISE: float = 21.0
const T_LACHER: float = 25.0
var _tenu: int = -1


func _tenir(t: float, veh: Array) -> void:
	if absf(t - T_PRISE) < 0.5 / 60.0:
		_tenu = _choisir(veh, {}, false, true)
		if _tenu < 0:
			# (TKD : en montée, chaque perche a déjà son skieur tiré ; on prend l'une d'elles)
			_tenu = _choisir(veh, _ll._tires_tendues, true)
		if _tenu < 0:
			_tenu = _choisir(veh, {}, true, false, true)
		_ll.perche_joueur = _tenu
	if _tenu < 0:
		return
	var v: VehiculeRemontee = veh[_tenu][0]
	if t >= T_LACHER:
		v.longueur_perche(0.0)
		_ll.perche_joueur = -1
		print("TELESKI perche %d lâchée à %.1f s (tenue depuis %.1f s)" % [_tenu, t, T_PRISE])
		_lache = _tenu
		_tenu = -1
		return
	var arriere: Vector3 = v.global_transform.basis.z
	arriere.y = 0.0
	arriere = arriere.normalized()
	var tr: TractionTeleski = PercheMeca.suivre_traction(_ll, v, float(veh[_tenu][1]), null, 1, INF)
	var pos: Vector3 = v.global_position + arriere * tr.x
	pos.y = maxf(-_ll.to_local(pos).z, 0.0) * 0.25 + 0.02
	v.tendre_perche(v.to_local(pos + arriere * TractionTeleski.RETRAIT + Vector3.UP * TractionTeleski.HAUTEUR))


var _lache: int = -1


## Perche visée : libre sur le brin de descente (montee = false) ou tendue en montée, au plus près du milieu de ligne.
func _choisir(veh: Array, tendues: Dictionary, montee: bool, libre_montee: bool = false, toute: bool = false) -> int:
	if libre_montee:
		montee = true
	var best: int = -1
	var bd: float = INF
	for i in range(veh.size()):
		var v: VehiculeRemontee = veh[i][0]
		if v == null or String(_ll.zone(float(veh[i][1]))[0]) != "ligne":
			continue
		var tg: Vector3 = _ll._point_cable(float(veh[i][1]))[1]
		var desc: bool = tg.z > 0.0
		if montee == desc or (tendues.has(i) != montee and not libre_montee and not toute) or (libre_montee and _ll._tires_tendues.has(i)):
			continue
		var d: float = absf(_ll.to_local(v.global_position).z + 330.0)
		if d < bd:
			bd = d
			best = i
	return best


func _captures(t: float, veh: Array, tendues: Dictionary) -> void:
	if _vue_fixe != "":
		# caméra fixe : une image toutes les 0,4 s, de 8 à 20 s (plusieurs perches prises ou lâchées)
		var n: int = int(round((t - 8.0) / 0.4))
		if t >= 8.0 - 0.5 / 60.0 and t <= 20.0 and absf(t - (8.0 + n * 0.4)) < 0.5 / 60.0:
			var chemin0: String = _capture.path_join("%s_%s_%02d.png" % [_ll.famille, _vue_fixe, n])
			get_root().get_texture().get_image().save_png(chemin0)
			print("CAPTURE %s (%.1f s)" % [chemin0, t])
		return
	# [instant, nom, perche en montée ?] ; la caméra est posée 3 images avant la prise
	for c in [[20.0, "vide", false], [24.0, "chargee", true], [T_LACHER + 0.8, "lacher", true], [28.0, "amont", false],
			[T_URGENCE + 1.2, "urgence", false],
			[20.4, "vide_pres", false], [24.4, "chargee_pres", true], [20.8, "vide_dessous", false], [24.8, "chargee_dessous", true]]:
		var t0: float = float(c[0])
		var avance: float = 3.0 / 60.0
		if absf(t - (t0 - avance)) < 0.5 / 60.0:
			if c[1] == "amont":
				var lh: float = _ll.longueur_h()
				var vis: Vector3 = _ll.global_transform * Vector3(0.0, _ll.terrain(lh - 6.0) + 2.5, -(lh - 6.0))
				_cam.look_at_from_position(vis + Vector3(16.0, 7.0, 14.0), vis)
			elif String(c[1]).begins_with("chargee"):
				_cible = _tenu
			elif c[1] == "lacher":
				_cible = _lache
			else:
				_cible = _choisir(veh, tendues, bool(c[2]))
		if _cible >= 0 and c[1] != "amont" and t > t0 - avance - 1.0 / 60.0 and t < t0 + 0.5 / 60.0:
			var v: VehiculeRemontee = veh[_cible][0]
			var p: Array = _perche(v)
			if not p.is_empty():
				var mil: Vector3 = ((p[0] as Vector3) + (p[1] as Vector3)) * 0.5
				var cote: Vector3 = Vector3(9.0, -1.0, 3.0) if c[1] in ["chargee", "lacher"] else Vector3(6.5, -0.5, 2.5)
				_cam.look_at_from_position(mil + cote, mil)
				if String(c[1]).ends_with("_pres") or String(c[1]).ends_with("_dessous"):
					# l'attache de près (de côté, en contrebas) ; du point de vue du skieur tiré
					var att: Vector3 = v.global_position + Vector3(0, -0.45 if String(c[1]).ends_with("_pres") else -0.35, 0.05)
					_cam.look_at_from_position(att + (Vector3(1.9, -0.55, 1.1) if String(c[1]).ends_with("_pres") else Vector3(0.25, -1.5, 1.3)), att)
		if absf(t - t0) < 0.5 / 60.0:
			var chemin: String = _capture.path_join("%s_%s.png" % [_ll.famille, c[1]])
			get_root().get_texture().get_image().save_png(chemin)
			print("CAPTURE %s (perche %d%s)" % [chemin, _cible, ", tendue" if tendues.has(_cible) else ""])
			_cible = -1
