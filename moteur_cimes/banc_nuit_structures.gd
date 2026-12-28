## Nuit : une structure non éclairée (bâtiment, pylône, gare, édifice) ne doit pas être plus lumineuse que le relief
## (retour d'essai du 27/12/2026 : « dans la nuit la structure de tes bâtiments est plus lumineuse que le relief comme
## le pylône du Gros Rognon »). Deux contrôles :
## 1. matériaux (sans écran possible) : aucun matériau de structure sans ombrage ou émissif sans être déclaré lumineux
##    (ClarteNuit) ou teinté par l'heure ;
## 2. sur image (carte graphique) : pour chaque vue, l'image, la même lampes éteintes (lumière de la nuit seule), puis
##    deux images d'étiquettes (une couleur par matériau, puis sa complémentaire) qui disent à quel matériau appartient
##    chaque pixel. La nuit, lampes éteintes, un matériau non déclaré lumineux ne doit pas être plus clair que la neige
##    bien éclairée du cadre (neuvième décile de sa clarté linéaire) ; TOLERANCE.
##   godot --path moteur -s cimes/banc_nuit_structures.gd -- [DOSSIER] --mode=normal --depart=domaine --station=X.cimes \
##       --meteo=beau --heure-jeu=2026-02-15T21:30 --vues=VUE;VUE… [--heures=nuit:2026-02-15T21:30,jour:2026-02-15T12:00]
## VUE : nom=ed:CLÉ[:azimut[:recul]]            édifice de la station (recul en tailles de l'édifice)
##       nom=gare:LIGNE:aval|amont:x,y,z        œil dans le repère de la gare (x de côté, y au-dessus du câble, z vers la ligne)
##       nom=pyl:LIGNE:N:x,y,z                  œil autour du pylône N (y au-dessus de sa tête)
##       nom=monde:x,h,z,x,h,z                  œil et point visé (h au-dessus du sol)
##       nom=bord:LIGNE:ed_CLÉ|pyl_N:DMIN,DMAX  le joueur à bord d'un véhicule de la ligne qui passe entre ces distances de
##                                              la cible, caméra devant la cabine, tournée vers elle (la lumière de la cabine
##                                              ne doit pas éclairer le dehors) ; « dedans » au lieu de « bord » : les yeux
##                                              du passager, dans la cabine
## --temoin : remet à bord l'ambiante d'avant le 27/12/2026 (la lumière de l'abri pour le monde entier) ; le banc doit échouer.
extends "res://cimes/banc_capture.gd"

const NIVEAUX: int = 12                    # étiquettes : 12 valeurs par composante, de 40 à 216
const PORTEE_ETIQUETTES: float = 4000.0
const TOLERANCE: float = 1.05
const PIXELS_MIN: int = 150                # (sur un pixel sur quatre : en dessous, bords mêlés au fond)
var _vues_n: Array = []
var _heures: Array = [["nuit", "2026-02-15T21:30"], ["lune", "2026-03-03T23:00"], ["jour", "2026-02-15T12:00"]]
var _dedans: Array = []                    # vues dans la cabine : mesurées, non jugées (le premier plan y est éclairé)
var _mesures: Dictionary = {}              # vue → heure → {"neige": [n, L], "mats": {clé: [n, L]}}
var _rapport: bool = false
var _bord: Array = []                      # vue « bord » : [véhicule, point visé]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vues="):
			for v in a.trim_prefix("--vues=").split(";", false):
				_vues_n.append([v.get_slice("=", 0), v.get_slice("=", 1)])
		elif a.begins_with("--heures="):
			_heures.clear()
			for h in a.trim_prefix("--heures=").split(",", false):
				_heures.append([h.get_slice(":", 0), h.trim_prefix(h.get_slice(":", 0) + ":")])
	super._initialize()
	if "--temoin" in OS.get_cmdline_user_args():
		RenderingServer.frame_pre_draw.connect(func() -> void:
			if _main.lieu_lumiere == 1 and _main._env != null and float(_main.etat_jour.get("eclairage", 0.0)) > 0.5:
				_main._env.ambient_light_color = _main.AMBIANCE_ABRI
				_main._env.ambient_light_energy = _main.AMBIENT_ABRI_NUIT * 3.0
				_main._env.ambient_light_sky_contribution = 0.3)
	process_frame.disconnect(_tick)
	_derouler()


func _attendre(images: int, secondes: float = 0.0) -> void:
	var t0: int = Time.get_ticks_msec()
	var k: int = 0
	while k < images or Time.get_ticks_msec() - t0 < int(secondes * 1000.0):
		k += 1
		_f += 1
		await process_frame


func _derouler() -> void:
	var t0: int = Time.get_ticks_msec()
	while not (_main.mode_skieur and _main.skieur != null and _main.skieur.actif and _annexes_pretes() and not _voile_pose()):
		_entre = _f
		await _attendre(1)
		if Time.get_ticks_msec() - t0 > 900000:
			print("NUIT_STRUCT ÉCHEC : station pas chargée")
			print("BANC_NUIT_STRUCTURES ECHEC")
			quit(1)
			return
	var ed: Node = _main.get_node_or_null("Edifices")
	if ed != null:
		for e in ed.edifices:
			print("NUIT_EDIFICE %s %s" % [e["cle"], str((e["noeud"] as Node3D).global_position)])
	if "--materiaux" in OS.get_cmdline_user_args():
		await _controler_materiaux()
	var cam: Camera3D = Camera3D.new()
	get_root().add_child(cam)
	cam.far = 250000.0
	_cam_forcee = cam
	if not _sortie.is_empty():
		DirAccess.make_dir_recursive_absolute(_sortie)
	for v in _vues_n:
		if String(v[1]).begins_with("dedans:"):
			_dedans.append(String(v[0]))
		HeureJeu.regler_texte(_heures[0][1], 1.0, false)
		if not await _poser(cam, String(v[1])):
			print("NUIT_VUE %s ÉCHEC : vue impossible (%s)" % [v[0], v[1]])
			_rapport = true
			continue
		await _attendre(150 if _bord.is_empty() else 60, 6.0 if _bord.is_empty() else 2.0)
		for h in _heures:
			HeureJeu.regler_texte(h[1], 1.0, false)
			await _attendre(60, 3.0)
			await _mesurer(cam, String(v[0]), String(h[0]))
		_bilan(String(v[0]))
	print("BANC_NUIT_STRUCTURES " + ("ECHEC" if _rapport else "OK"))
	quit(1 if _rapport else 0)


# --- 1. matériaux ---------------------------------------------------------------------------------------------------

## Parties réellement éclairées (elles émettent), par motif trouvé dans « nom | description | chemin » du matériau.
const LUMINEUX: Array = [
	# édifices et trains (nom de la matière) : luminaires, feux, écrans, intérieurs éclairés en permanence
	"« eclairage »", "« feu »", "« clair »", "« sy_vitre »", "« sy_lampe »", "« sy_cadran »", "« sy_plan »", "« ruban »", "« galerie_",
	"« halle_", "« plafonnier »", "« fenetre »", "« lumiere »", "« asc_lum »", "« asc_vert »", "« lampe »", "« feu_allume »",
	"« phare »", "« ecran »", "« ipv »", "« vitre_nuit »", "« caverne_", "Trains/AffichageGares/",
	# remontées, pistes, dameuses : vitres d'un intérieur éclairé, lampes, halos, écrans, chronomètres
	"« remontee_vitre", "« remontee_vitrage", "Reglette", "TetesCandelabres", "« texte_lumineux »", "« frontale_lentille »",
	"« plan_pistes_ecran »", "StadeNocturne/", "Dameuses/", "skieur.gdshader", "« facade_vitre »", "halo_village.gdshader", "guirlande.gdshader", "LampeGalerie",
	# halls souterrains du funiculaire : éclairés à toute heure
	"StationHalls/",
	# rames et tunnel du funiculaire souterrain (pupitres, phares, issues de secours) ; vitres des trains éclairés
	"Cabin/", "Tunnel/", "« vitrage » | Trains/"]
## Sans ombrage, mais teintés par l'heure (main._maj_jour, ou pn_jour dans leur nuanceur).
const TEINTES: Array = ["vehicules_lod", "pylones_lod", "vehicules_ouverts_lod", "pn_jour", "« texte_peint »", "« bleu_de_trace »",
	"« voute_sombre »", "peinture", "Faune/", "TunnelPiste/Sortie/Bache"]


func _controler_materiaux() -> void:
	# (lignes construites : la première de chaque gare couverte le plus tôt prête, ou --lignes=clé,clé)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			for cle in a.trim_prefix("--lignes=").split(",", false):
				var lg: LigneRemontee = _main.remontees.ligne_par_id(cle)
				if lg == null:
					print("NUIT_MATERIAU ligne « %s » absente" % cle)
					continue
				_main.aller_a_remontee(lg)
				var t0: int = Time.get_ticks_msec()
				while not lg.pret and Time.get_ticks_msec() - t0 < 600000:
					await _attendre(1)
				await _attendre(120)
	var vus: Dictionary = {}
	var fautes: int = 0
	for g in _structures(null):
		var gi: GeometryInstance3D = g
		var ms: Mesh = _maillage(gi)
		var l: Array = [gi.material_override] if gi.material_override != null else []
		if l.is_empty() and ms != null:
			for s in range(ms.get_surface_count()):
				var so: Material = (gi as MeshInstance3D).get_surface_override_material(s) if gi is MeshInstance3D else null
				l.append(so if so != null else ms.surface_get_material(s))
		for m in l:
			if m == null or vus.has(m):
				continue
			vus[m] = true
			var non_ombre: bool = false
			var emet: bool = false
			var texte: String = _decrire(m, gi)
			if m is BaseMaterial3D:
				var b: BaseMaterial3D = m
				non_ombre = b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
				emet = b.emission_enabled and b.emission_energy_multiplier * b.emission.srgb_to_linear().get_luminance() > 0.002
			elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				var code: String = (m as ShaderMaterial).shader.code
				non_ombre = "unshaded" in code
				emet = "EMISSION" in code
				if "pn_jour" in code:
					texte += " pn_jour"
			if not (non_ombre or emet):
				continue
			var ed: Node = _main.get_node_or_null("Edifices")
			if ed != null:
				for nom in ed._mats:
					if ed._mats[nom] == m:
						texte = "édifice « %s » %s" % [nom, texte]
			var admis: bool = false
			for mot in LUMINEUX + TEINTES:
				admis = admis or String(mot) in texte
			if not admis:
				fautes += 1
				print("NUIT_MATERIAU [ECHEC] %s" % texte)
			else:
				print("NUIT_MATERIAU admis %s" % texte.left(110))
	print("NUIT_MATERIAUX %d matériaux de structure, %d sans ombrage ou émissifs non déclarés" % [vus.size(), fautes])
	_rapport = _rapport or fautes > 0 or vus.size() < 20


# --- 2. image -------------------------------------------------------------------------------------------------------

func _sol(x: float, z: float) -> float:
	return float(_main.relief.hauteur_sol(x, z))


func _process(_d: float) -> bool:
	if not _bord.is_empty() and is_instance_valid(_bord[0]) and not paused and _cam_forcee != null:
		_oeil_a_bord()
	return false


## Yeux du passager debout au milieu de sa cabine, tournés vers la cible.
func _oeil_a_bord() -> void:
	var v: VehiculeRemontee = _bord[0]
	var o: Vector3 = v.to_global(Vector3(0.0, v.place_assise(1).y + 0.75, 0.0))
	if _bord[2]:
		var vers: Vector3 = Vector3(_bord[1].x - o.x, 0.0, _bord[1].z - o.z).normalized()
		o += vers * 3.2 - Vector3(0.0, 1.2, 0.0)
	_cam_forcee.near = 0.05
	_cam_forcee.look_at_from_position(o, _bord[1])


func _monter(q: PackedStringArray) -> bool:
	var rm: Node = _main.remontees
	var lg: LigneRemontee = rm.ligne_par_id(q[1])
	if lg == null:
		return false
	_main.aller_a_remontee(lg)
	var t0: int = Time.get_ticks_msec()
	while not (lg.pret and lg.roule):
		await _attendre(1)
		if Time.get_ticks_msec() - t0 > 600000:
			return false
	var but: Vector3 = Vector3.INF
	if q[2].begins_with("ed_"):
		for e in _main.get_node("Edifices").edifices:
			if e["cle"] == q[2].trim_prefix("ed_"):
				but = (e["noeud"] as Node3D).global_position
	else:
		var dp: float = float(lg.pylones[int(q[2].trim_prefix("pyl_"))]["d"])
		but = lg.to_global(Vector3(0, float(lg.y_cable(dp, true)) - 4.0, -dp))
	if not but.is_finite():
		return false
	var w: PackedFloat64Array = q[3].split_floats(",")
	t0 = Time.get_ticks_msec()
	var t_dit: int = 0
	while Time.get_ticks_msec() - t0 < 900000:
		var pres: float = INF
		if Time.get_ticks_msec() - t_dit > 60000:
			t_dit = Time.get_ticks_msec()
			for i in range(lg.nombre_vehicules()):
				if (lg._vehicules[i][0] as Node3D).is_inside_tree():
					pres = minf(pres, (lg._vehicules[i][0] as Node3D).global_position.distance_to(but))
			print("NUIT_BORD attente : %d véhicules, le plus proche à %.0f m de %s, vitesse %.2f m/s" % [lg.nombre_vehicules(), pres, but,
				float(lg.get("vitesse")) if lg.get("vitesse") != null else -1.0])
		for i in range(lg.nombre_vehicules()):
			var v: Node3D = lg._vehicules[i][0]
			if not v is VehiculeRemontee or not v.is_inside_tree() or lg.zone_vehicule(i) in ["gare_aval", "gare_amont"]:
				continue
			var d: float = v.global_position.distance_to(but)
			if d > w[0] and d < w[1]:
				var vv: VehiculeRemontee = v
				_main.skieur.activer(vv.vers_monde(vv.place_assise(1)) + Vector3(0, 0.05, 0), 0.0)
				rm._asseoir_cabine(lg, i, mini(1, vv.places_banquette() - 1), "gare_aval", false)
				_bord = [vv, but, q[0] == "bord"]
				print("NUIT_BORD %s : véhicule %d à %.0f m de %s" % [q[1], i, d, q[2]])
				return true
		await _attendre(1)
	return false


func _poser(cam: Camera3D, vue: String) -> bool:
	var q: PackedStringArray = vue.split(":")
	_bord = []
	cam.near = 0.3
	if q[0] in ["bord", "dedans"]:
		return await _monter(q)
	if not _main.remontees.a_bord.is_empty():
		_main.remontees.a_bord = []
		_main.skieur.embarque = false
		_main.skieur.lever()
	var oeil: Vector3
	var cible: Vector3
	if q[0] == "ed":
		var noeud: Node3D = null
		for e in _main.get_node("Edifices").edifices:
			if e["cle"] == q[1]:
				noeud = e["noeud"]
		if noeud == null:
			return false
		var b: AABB = AABB()
		for g in noeud.find_children("*", "MeshInstance3D", true, false):
			var bg: AABB = (g as MeshInstance3D).global_transform * (g as MeshInstance3D).get_aabb()
			b = bg if b.size == Vector3.ZERO else b.merge(bg)
		cible = b.get_center()
		var az: float = deg_to_rad(float(q[2]) if q.size() > 2 else 30.0)
		var r: float = minf(b.size.length(), 160.0) * (float(q[3]) if q.size() > 3 else 1.1)
		oeil = cible + Vector3(sin(az), 0.30, -cos(az)) * r
		oeil.y = maxf(oeil.y, _sol(oeil.x, oeil.z) + 3.0)
	elif q[0] == "monde":
		var w: PackedFloat64Array = q[1].split_floats(",")
		oeil = Vector3(w[0], _sol(w[0], w[2]) + w[1], w[2])
		cible = Vector3(w[3], _sol(w[3], w[5]) + w[4], w[5])
	else:
		_attendre_ligne = q[1]
		_lg_attendue = null
		_ligne_vue = -1
		_fiche_dite = true
		var ici: Vector3 = Vector3.INF
		for e in _main.remontees.lignes:
			if String(e[0].name) == q[1]:
				ici = (e[0] as Node3D).to_global(Vector3(0, 0, -float(e[0].longueur_h()) if q[2] == "amont" else 0.0))
		if not ici.is_finite():
			return false
		var f0: int = _f
		while true:
			if _f % 30 == 0:
				_main.skieur.global_position = Vector3(ici.x, _sol(ici.x, ici.z) + 1.0, ici.z)
			if _ligne_prete():
				break
			if _f - f0 > 11000:
				return false
			await _attendre(1)
		var lg: Node3D = _lg_attendue
		var w2: PackedFloat64Array = q[3].split_floats(",")
		if q[0] == "gare":
			var aval: bool = q[2] == "aval"
			var d: float = 0.0 if aval else float(lg.longueur_h())
			var y: float = float(lg.y_cable(d, true))
			oeil = lg.to_global(Vector3(w2[0], y + w2[1], -(d + (w2[2] if aval else -w2[2]))))
			cible = lg.to_global(Vector3(0, y, -d))
		else:
			var dp: float = float(lg.pylones[int(q[2])]["d"])
			var yp: float = float(lg.y_cable(dp, true))
			oeil = lg.to_global(Vector3(w2[0], yp + w2[1], -(dp + w2[2])))
			cible = lg.to_global(Vector3(0, yp - 4.0, -dp))
		oeil.y = maxf(oeil.y, _sol(oeil.x, oeil.z) + 1.5)
	cam.look_at_from_position(oeil, cible)
	cam.make_current()
	var dos: Vector3 = Vector3(oeil.x - cible.x, 0, oeil.z - cible.z).normalized() * 40.0
	_main.skieur.global_position = Vector3(oeil.x + dos.x, _sol(oeil.x + dos.x, oeil.z + dos.z) + 1.0, oeil.z + dos.z)
	print("NUIT_POSE %s : œil %s, cible %s" % [vue, oeil, cible])
	return true


## Instances visibles du cadre qui ne sont ni le relief, ni l'horizon, ni le ciel, ni le joueur.
func _structures(cam: Camera3D) -> Array:
	var exclus: Array = []
	for nom in ["relief", "horizon", "_voute", "skieur", "_frontale"]:
		var x: Variant = _main.get(nom)
		if x is Node and is_instance_valid(x):
			exclus.append(x)
	var l: Array = []
	var pile: Array = [get_root()]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		if n in exclus or String(n.name) in ["Horizon", "LumieresVillages"] or (n is Node3D and not (n as Node3D).visible) or n is CanvasLayer:
			continue
		if n is MeshInstance3D or n is MultiMeshInstance3D:
			var g: GeometryInstance3D = n
			var b: AABB = g.global_transform * g.get_aabb()
			var p: Vector3 = cam.global_position if cam != null else b.position
			if p.distance_to(p.clamp(b.position, b.end)) < PORTEE_ETIQUETTES:
				l.append(g)
		pile.append_array(n.get_children())
	return l


static func _maillage(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D:
		return (g as MeshInstance3D).mesh
	var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
	return mm.mesh if mm != null else null


func _decrire(m: Material, g: Node) -> String:
	var s: String = "?"
	if m is BaseMaterial3D:
		var b: BaseMaterial3D = m
		s = "std c=%s met=%.2f rug=%.2f" % [b.albedo_color.to_html(), b.metallic, b.roughness]
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			s += " NON_OMBRÉ"
		if b.emission_enabled:
			s += " ÉMISSION=%s×%.3f" % [b.emission.to_html(false), b.emission_energy_multiplier]
		if b.vertex_color_use_as_albedo:
			s += " sommets"
	elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		var sh: Shader = (m as ShaderMaterial).shader
		s = "nuanceur %s%s%s" % [sh.resource_path.get_file(), " NON_OMBRÉ" if "unshaded" in sh.code else "",
			" ÉMISSION" if "EMISSION" in sh.code else ""]
	elif m == null:
		s = "sans matériau"
	if m != null and m.resource_name != "":
		s += " « %s »" % m.resource_name
	if not _bord.is_empty() and (_bord[0] as Node).is_ancestor_of(g):
		s = "À BORD " + s
	if m != null and m.has_meta(&"peinture"):
		s += " peinture"
	return s + " | " + String(g.get_path()).get_slice("/Main/", 1).left(90)


static func _couleur(i: int) -> Color:
	return Color8(40 + 16 * (i % NIVEAUX), 40 + 16 * ((i / NIVEAUX) % NIVEAUX), 40 + 16 * ((i / (NIVEAUX * NIVEAUX)) % NIVEAUX))


func _image() -> Image:
	for _i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var im: Image = get_root().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


func _mesurer(cam: Camera3D, vue: String, heure: String) -> void:
	var couches: Array = []
	for c in get_root().find_children("*", "CanvasLayer", true, false):
		if (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			couches.append(c)
	paused = true
	cam.make_current()
	var photo: Image = await _image()
	if _sortie != "":
		photo.save_png("%s/%s_%s.png" % [_sortie, vue, heure])
	var lampes: Array = []
	for lu in get_root().find_children("*", "Light3D", true, false):
		if not lu is DirectionalLight3D and (lu as Light3D).visible:
			(lu as Light3D).visible = false
			lampes.append(lu)
	LampesDecor.publier([])
	var nue: Image = await _image()
	if _sortie != "":
		nue.save_png("%s/%s_%s_sanslampes.png" % [_sortie, vue, heure])
	for lu in lampes:
		(lu as Light3D).visible = true
	var env: Environment = _main._env
	print("NUIT_ENV %s %s : ambiante %s × %.4f, brouillard %s × %.6f, lieu %d, décor %s, lune %.2f, lumière %.3f, reflets %d" % [vue,
		heure, env.ambient_light_color, env.ambient_light_energy, env.fog_light_color, env.fog_density, _main.lieu_lumiere,
		_main.etat_jour["decor"], _main.etat_jour["k_lune"], _main._lumiere_dehors, env.reflected_light_source])
	# étiquettes : un matériau uni par matériau d'origine, posé là où l'original l'est (instance, surface, maillage)
	var rang: Dictionary = {}
	var noms: Array = []
	var uni: Array = []
	var defaire: Array = []
	var vus: Dictionary = {}
	var etiquette: Callable = func(m: Material, g: Node) -> StandardMaterial3D:
		var k: Variant = m if m != null else "sans"
		if not rang.has(k):
			rang[k] = noms.size()
			noms.append(_decrire(m, g))
			var u: StandardMaterial3D = StandardMaterial3D.new()
			u.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			u.disable_fog = true
			u.cull_mode = (m as BaseMaterial3D).cull_mode if m is BaseMaterial3D else BaseMaterial3D.CULL_DISABLED
			uni.append(u)
		return uni[rang[k]]
	for g in _structures(cam):
		var gi: GeometryInstance3D = g
		var ms: Mesh = _maillage(gi)
		if ms == null:
			continue
		if gi.material_overlay != null:
			defaire.append([gi, "material_overlay", gi.material_overlay])
			gi.material_overlay = null
		if gi.material_override != null:
			var o: Material = gi.material_override
			defaire.append([gi, "material_override", o])
			gi.material_override = etiquette.call(o, gi)
			continue
		for s in range(ms.get_surface_count()):
			var so: Material = (gi as MeshInstance3D).get_surface_override_material(s) if gi is MeshInstance3D else null
			if so != null:
				defaire.append([gi, s, so])
				(gi as MeshInstance3D).set_surface_override_material(s, etiquette.call(so, gi))
			elif not vus.has([ms, s]):
				vus[[ms, s]] = true
				var sm: Material = ms.surface_get_material(s)
				defaire.append([ms, s, sm])
				if ms is PrimitiveMesh:
					(ms as PrimitiveMesh).material = etiquette.call(sm, gi)
				else:
					ms.surface_set_material(s, etiquette.call(sm, gi))
	var garde: Dictionary = {}
	for p in ["background_mode", "background_color", "fog_enabled", "volumetric_fog_enabled", "glow_enabled", "adjustment_enabled",
			"tonemap_mode", "ssao_enabled", "ssil_enabled", "ssr_enabled", "sdfgi_enabled"]:
		garde[p] = env.get(p)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 1, 0)
	for p in ["fog_enabled", "volumetric_fog_enabled", "glow_enabled", "adjustment_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled",
			"sdfgi_enabled"]:
		env.set(p, false)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var voute: Variant = _main.get("_voute")
	var voute_vue: bool = voute != null and (voute as Node3D).visible
	if voute_vue:
		(voute as Node3D).visible = false
	# (relief en plein jour sur ces images : la neige s'y reconnaît à sa clarté)
	RenderingServer.global_shader_parameter_set("pn_jour", Vector3.ONE)
	for i in range(uni.size()):
		(uni[i] as StandardMaterial3D).albedo_color = _couleur(i)
	var im_a: Image = await _image()
	for i in range(uni.size()):
		var c: Color = _couleur(i)
		(uni[i] as StandardMaterial3D).albedo_color = Color8(255 - c.r8, 255 - c.g8, 255 - c.b8)
	var im_b: Image = await _image()
	for d in defaire:
		if d[0] is PrimitiveMesh:
			(d[0] as PrimitiveMesh).material = d[2]
		elif d[0] is Mesh:
			(d[0] as Mesh).surface_set_material(d[1], d[2])
		elif d[1] is int:
			(d[0] as MeshInstance3D).set_surface_override_material(d[1], d[2])
		else:
			(d[0] as Object).set(d[1], d[2])
	for p in garde:
		env.set(p, garde[p])
	if voute_vue:
		(voute as Node3D).visible = true
	RenderingServer.global_shader_parameter_set("pn_jour", _main.pn_jour)
	paused = false
	for c in couches:
		if is_instance_valid(c):
			(c as CanvasLayer).visible = true
	# dépouillement (un pixel sur deux dans chaque sens)
	var mats: Dictionary = {}
	var neige: Array = [0, 0.0, 0.0]          # [pixels, somme, somme lampes éteintes] ; de même par matériau
	var clartes: PackedFloat32Array = PackedFloat32Array()
	var roche: Array = [0, 0.0, 0.0]
	for y in range(0, photo.get_height(), 2):
		for x in range(0, photo.get_width(), 2):
			var a: Color = im_a.get_pixel(x, y)
			var b: Color = im_b.get_pixel(x, y)
			var l: Color = photo.get_pixel(x, y).srgb_to_linear()
			var clarte: float = l.r * 0.2126 + l.g * 0.7152 + l.b * 0.0722
			var ln: Color = nue.get_pixel(x, y).srgb_to_linear()
			var clarte_nue: float = ln.r * 0.2126 + ln.g * 0.7152 + ln.b * 0.0722
			if absi(a.r8 + b.r8 - 255) <= 3 and absi(a.g8 + b.g8 - 255) <= 3 and absi(a.b8 + b.b8 - 255) <= 3:
				var ir: int = roundi((a.r8 - 40) / 16.0)
				var iv: int = roundi((a.g8 - 40) / 16.0)
				var ib: int = roundi((a.b8 - 40) / 16.0)
				var i: int = ir + NIVEAUX * iv + NIVEAUX * NIVEAUX * ib
				if i < 0 or i >= noms.size() or absi(a.r8 - 40 - 16 * ir) > 3 or absi(a.g8 - 40 - 16 * iv) > 3:
					continue
				var cle: String = noms[i]
				if not mats.has(cle):
					mats[cle] = [0, 0.0, 0.0]
				mats[cle][0] += 1
				mats[cle][1] += clarte
				mats[cle][2] += clarte_nue
			elif a.is_equal_approx(b) and not (a.g8 > 250 and a.r8 < 5):
				var t: Array = neige if a.get_luminance() > 0.55 and absf(a.r - a.b) < 0.25 else roche
				t[0] += 1
				t[1] += clarte
				t[2] += clarte_nue
				if t == neige:
					clartes.append(clarte_nue)
	clartes.sort()
	neige.append(clartes[int(clartes.size() * 0.9)] if not clartes.is_empty() else 0.0)
	if not _mesures.has(vue):
		_mesures[vue] = {}
	_mesures[vue][heure] = {"neige": neige, "roche": roche, "mats": mats}


static func _moy(e: Array, k: int = 1) -> float:
	return float(e[k]) / maxf(float(e[0]), 1.0)


static func _lumineux(cle: String) -> bool:
	for mot in LUMINEUX:
		if String(mot) in cle:
			return true
	return false


## Par matériau : clarté rapportée à celle de la neige du cadre, lampes allumées et éteintes ; de nuit, le contrôle.
func _bilan(vue: String) -> void:
	var m: Dictionary = _mesures[vue]
	for h in m:
		var nuit: bool = not String(h).begins_with("jour")
		var tot: Array = [0, 0.0, 0.0]
		var ne: Array = m[h]["neige"]
		var trop: Array = []
		for k in m[h]["mats"]:
			var e: Array = m[h]["mats"][k]
			if String(k).begins_with("À BORD") or _lumineux(k):
				continue
			for j in range(3):
				tot[j] += e[j]
			if nuit and not vue in _dedans and int(e[0]) >= PIXELS_MIN and int(ne[0]) >= 2000 and _moy(e, 2) > float(ne[3]) * TOLERANCE:
				trop.append(k)
		print("NUIT_VUE %s %s : neige %.5f (sans lampes %.5f, 9e décile %.5f ; %d px), structures %.5f (sans lampes %.5f ; %d px), rapport %.2f" % [
			vue, h, _moy(ne), _moy(ne, 2), ne[3], ne[0], _moy(tot), _moy(tot, 2), tot[0], _moy(tot, 2) / maxf(_moy(ne, 2), 1e-6)])
		var cles: Array = m[h]["mats"].keys()
		cles.sort_custom(func(a, b) -> bool: return m[h]["mats"][a][0] > m[h]["mats"][b][0])
		for k in cles.slice(0, 14):
			var e: Array = m[h]["mats"][k]
			if e[0] >= 60:
				print("  NUIT_MAT %s %s %6d px  %.5f  sans lampes %.5f ×%.2f  %s" % [vue, h, e[0], _moy(e), _moy(e, 2),
					_moy(e, 2) / maxf(_moy(ne, 2), 1e-6), k])
		if nuit:
			for k in trop:
				print("  NUIT_CLAIR [ECHEC] %s %s : %.5f, neige %.5f — %s" % [vue, h, _moy(m[h]["mats"][k], 2), ne[3], k])
			_rapport = _rapport or not trop.is_empty()
