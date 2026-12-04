extends Node3D
## Scène principale de Cimes.
##
## Le moteur n'affiche que ce que le cœur Rust lui donne : le paquet de station est ouvert,
## authentifié et décodé par le cœur ; ce script crée les objets d'affichage et rien d'autre.
##
## Arguments (après « -- ») :
##   --station=CHEMIN   paquet de station à charger
##   --dev              accepte un paquet non signé (développement)
##   --langue=fr|en     langue de l'interface (défaut : celle du système)
##   --banc             charge tout, mesure, écrit une ligne « CIMES_BANC {json} » et quitte
##   --capture=CHEMIN   enregistre une image de la vue une fois la station affichée, puis quitte

## Clés publiques qui signent les paquets de station (Ed25519, hexadécimal).
const CLES_PUBLIQUES: PackedStringArray = ["7f6231ad1b135a0273e3acb33de94e4ce88f0cdeb074fef600ec2b52b7d587a2"]
const MAILLES: int = 64
const IMAGES_DU_BANC: int = 300

var station: RefCounted
var _arguments: Dictionary = {}
var _profil: Dictionary = {}
var _centre: Vector3 = Vector3.ZERO
var _saut: int = 1
var _file_tuiles: Array[PackedInt32Array] = []
var _tuiles_total: int = 0
var _tuiles_posees: int = 0
var _par_image: int = 2
var _materiau_relief: ShaderMaterial
var _relief: Node3D
var _vehicules: MultiMesh
var _temps: float = 0.0
var _camera: Camera3D
var _lacet: float = 0.0
var _tangage: float = -0.35
var _texte: Label
var _aide: Label
var _erreur: String = ""
var _mesures: Dictionary = {}
var _images_banc: int = 0
var _ms_pose: float = 0.0
var _images_apres: int = 0


func _ready() -> void:
	_arguments = _lire_arguments(OS.get_cmdline_user_args())
	Textes.choisir(_arguments.get("langue", ""))
	_installer_decor()
	_installer_interface()
	if not ClassDB.class_exists(&"CimesStation"):
		_erreur = "ERREUR_EXTENSION"
		_fin_de_banc()
		return
	var memoire: int = int(OS.get_memory_info().get("physical", 0)) / 1048576
	_profil = ClassDB.class_call_static(&"CimesHote", &"profil", memoire)
	_profil["fils_en_vigueur"] = ClassDB.class_call_static(&"CimesHote", &"configurer_fils", int(_profil["fils_calcul"]))
	_par_image = maxi(1, int(_profil["tuiles_en_parallele"]))
	_saut = [4, 2, 1][clampi(int(_profil["classe"]), 0, 2)]
	if _arguments.has("saut"):
		_saut = clampi(int(_arguments["saut"]), 1, 16)
	var chemin: String = _arguments.get("station", "")
	if chemin.is_empty():
		_erreur = "AUCUNE_STATION"
		_fin_de_banc()
		return
	_charger(chemin)


func _lire_arguments(brut: PackedStringArray) -> Dictionary:
	var lus: Dictionary = {}
	for mot in brut:
		if not mot.begins_with("--"):
			continue
		var coupe: int = mot.find("=")
		if coupe < 0:
			lus[mot.substr(2)] = "1"
		else:
			lus[mot.substr(2, coupe - 2)] = mot.substr(coupe + 1)
	return lus


func _charger(chemin: String) -> void:
	var debut: int = Time.get_ticks_usec()
	station = ClassDB.instantiate(&"CimesStation")
	var code: String = station.ouvrir(chemin, CLES_PUBLIQUES, _arguments.has("dev"))
	_mesures["ouvrir_ms"] = (Time.get_ticks_usec() - debut) / 1000.0
	if not code.is_empty():
		push_warning("Cimes : %s" % station.derniere_erreur())
		_erreur = "ERREUR_" + code.to_upper()
		station = null
		_fin_de_banc()
		return
	var relief: PackedFloat64Array = station.relief()
	var premiere: Dictionary = station.ligne(0)
	if relief.size() == 9:
		_centre = Vector3((relief[0] + relief[2]) / 2.0, (relief[4] + relief[5]) / 2.0, (relief[1] + relief[3]) / 2.0)
	station.definir_centre(_centre.x, _centre.y, _centre.z)
	_materiau_relief.set_shader_parameter("altitude_centre", _centre.y)
	if relief.size() == 9:
		_preparer_tuiles(int(relief[7]), int(relief[8]))
	debut = Time.get_ticks_usec()
	_poser_lignes()
	_mesures["lignes_ms"] = (Time.get_ticks_usec() - debut) / 1000.0
	_placer_camera(station.ligne(0) if not premiere.is_empty() else {})


## Découpe le relief en tuiles et les range de la plus proche du centre à la plus lointaine.
func _preparer_tuiles(nx: int, nz: int) -> void:
	var cote: int = MAILLES * _saut
	var j: int = 0
	while j + _saut < nz:
		var mz: int = mini(MAILLES, (nz - 1 - j) / _saut)
		var i: int = 0
		while i + _saut < nx and mz > 0:
			var mx: int = mini(MAILLES, (nx - 1 - i) / _saut)
			if mx > 0:
				_file_tuiles.append(PackedInt32Array([i, j, mx, mz, _saut]))
			i += cote
		j += cote
	var milieu := Vector2(nx / 2.0, nz / 2.0)
	_file_tuiles.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool:
		return Vector2(a[0] + cote / 2.0, a[1] + cote / 2.0).distance_squared_to(milieu) \
			< Vector2(b[0] + cote / 2.0, b[1] + cote / 2.0).distance_squared_to(milieu))
	_tuiles_total = _file_tuiles.size()


func _maillage(tableaux: Array) -> ArrayMesh:
	if tableaux.size() != 3 or (tableaux[0] as PackedVector3Array).is_empty():
		return null
	var surfaces: Array = []
	surfaces.resize(Mesh.ARRAY_MAX)
	surfaces[Mesh.ARRAY_VERTEX] = tableaux[0]
	surfaces[Mesh.ARRAY_NORMAL] = tableaux[1]
	surfaces[Mesh.ARRAY_INDEX] = tableaux[2]
	var maillage := ArrayMesh.new()
	maillage.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces)
	return maillage


func _objet(maillage: ArrayMesh, materiau: Material, parent: Node, ombre: bool) -> void:
	if maillage == null:
		return
	var objet := MeshInstance3D.new()
	objet.mesh = maillage
	objet.material_override = materiau
	objet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(objet)


## Pose les prochaines tuiles : le cœur calcule le lot sur tous ses fils, on crée les objets.
func _avancer_tuiles(combien: int) -> void:
	if _file_tuiles.is_empty():
		return
	var demandes := PackedInt32Array()
	for k in mini(combien, _file_tuiles.size()):
		demandes.append_array(_file_tuiles.pop_front())
	var debut: int = Time.get_ticks_usec()
	var lot: Array = station.tuiles(demandes)
	_mesures["tuiles_calcul_ms"] = _mesures.get("tuiles_calcul_ms", 0.0) + (Time.get_ticks_usec() - debut) / 1000.0
	for tableaux: Array in lot:
		_objet(_maillage(tableaux), _materiau_relief, _relief, false)
		_tuiles_posees += 1


## Câbles et pylônes : un seul maillage chacun pour toute la station ; véhicules : un seul
## MultiMesh, mis à jour par un appel au cœur à chaque image.
func _poser_lignes() -> void:
	var acier := StandardMaterial3D.new()
	acier.albedo_color = Color(0.55, 0.57, 0.6)
	acier.metallic = 0.6
	acier.roughness = 0.5
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(0.12, 0.12, 0.13)
	_objet(_maillage(station.maillage_cables(0.05, 6.0, 5)), cable, self, false)
	_objet(_maillage(station.maillage_pylones(0.45, 10)), acier, self, true)
	var combien: int = station.nombre_vehicules()
	if combien == 0:
		return
	_vehicules = MultiMesh.new()
	_vehicules.transform_format = MultiMesh.TRANSFORM_3D
	_vehicules.mesh = _maillage_vehicule()
	_vehicules.instance_count = combien
	# la boîte englobante couvre tout le domaine : un seul objet pour tous les véhicules
	_vehicules.custom_aabb = AABB(Vector3(-40000, -3000, -40000), Vector3(80000, 6000, 80000))
	var objet := MultiMeshInstance3D.new()
	objet.multimesh = _vehicules
	var teinte := StandardMaterial3D.new()
	teinte.albedo_color = Color(0.85, 0.2, 0.15)
	objet.material_override = teinte
	add_child(objet)
	_vehicules.buffer = station.poser_vehicules(0.0)


## Véhicule provisoire : une boîte suspendue sous le câble (les vrais modèles viendront du moteur).
func _maillage_vehicule() -> ArrayMesh:
	var boite := BoxMesh.new()
	boite.size = Vector3(1.9, 1.5, 1.0)
	var surfaces: Array = boite.get_mesh_arrays()
	var sommets: PackedVector3Array = surfaces[Mesh.ARRAY_VERTEX]
	for k in sommets.size():
		sommets[k].y -= 2.4
	surfaces[Mesh.ARRAY_VERTEX] = sommets
	var maillage := ArrayMesh.new()
	maillage.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces)
	return maillage


func _installer_decor() -> void:
	_materiau_relief = ShaderMaterial.new()
	_materiau_relief.shader = load("res://nuanceurs/relief.gdshader")
	_relief = Node3D.new()
	_relief.name = "Relief"
	add_child(_relief)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-38, -55, 0)
	soleil.light_energy = 1.25
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 900.0
	add_child(soleil)
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.22, 0.42, 0.75)
	ciel.sky_horizon_color = Color(0.72, 0.8, 0.9)
	ciel.ground_horizon_color = Color(0.72, 0.8, 0.9)
	var environnement := Environment.new()
	environnement.background_mode = Environment.BG_SKY
	environnement.sky = Sky.new()
	environnement.sky.sky_material = ciel
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environnement.ambient_light_energy = 0.7
	environnement.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environnement.fog_enabled = true
	environnement.fog_density = 0.00004
	environnement.fog_light_color = Color(0.72, 0.8, 0.9)
	var monde := WorldEnvironment.new()
	monde.environment = environnement
	add_child(monde)
	_camera = Camera3D.new()
	_camera.far = 60000.0
	_camera.near = 0.5
	_camera.position = Vector3(0, 800, 1500)
	add_child(_camera)
	_camera.make_current()


func _installer_interface() -> void:
	var calque := CanvasLayer.new()
	add_child(calque)
	var fond := PanelContainer.new()
	fond.position = Vector2(16, 16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.78)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	fond.add_theme_stylebox_override("panel", style)
	calque.add_child(fond)
	_texte = Label.new()
	_texte.add_theme_font_size_override("font_size", 16)
	fond.add_child(_texte)
	_aide = Label.new()
	_aide.add_theme_font_size_override("font_size", 14)
	_aide.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_aide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_aide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	calque.add_child(_aide)


func _placer_camera(ligne: Dictionary) -> void:
	if ligne.is_empty():
		return
	var aval: Vector3 = ligne["aval"]
	var amont: Vector3 = ligne["amont"]
	var axe: Vector3 = (amont - aval).normalized()
	var cote: Vector3 = axe.cross(Vector3.UP).normalized()
	_camera.position = aval - axe * 260.0 + cote * 150.0 + Vector3.UP * 170.0
	_camera.look_at(aval.lerp(amont, 0.45))
	_lacet = _camera.rotation.y
	_tangage = _camera.rotation.x


func _process(delta: float) -> void:
	_temps += delta
	if station != null:
		_avancer_tuiles(_par_image * (8 if _arguments.has("banc") else 1))
		if _vehicules != null:
			var debut: int = Time.get_ticks_usec()
			_vehicules.buffer = station.poser_vehicules(_temps)
			_ms_pose += (Time.get_ticks_usec() - debut) / 1000.0
			_images_banc += 1
	_deplacer_camera(delta)
	_rafraichir_texte()
	if station != null and _file_tuiles.is_empty():
		_images_apres += 1
		if _arguments.has("capture") and _images_apres == 8:
			_capturer(_arguments["capture"])
		if _arguments.has("banc") and _images_banc >= IMAGES_DU_BANC:
			_fin_de_banc()


func _deplacer_camera(delta: float) -> void:
	var avance := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		avance.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		avance.z += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		avance.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		avance.x += 1.0
	if Input.is_physical_key_pressed(KEY_E):
		avance.y += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		avance.y -= 1.0
	if avance == Vector3.ZERO:
		return
	var allure: float = 600.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 90.0
	_camera.position += _camera.global_transform.basis * avance.normalized() * allure * delta


func _unhandled_input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var mouvement := evenement as InputEventMouseMotion
		_lacet -= mouvement.relative.x * 0.003
		_tangage = clampf(_tangage - mouvement.relative.y * 0.003, -1.5, 1.5)
		_camera.rotation = Vector3(_tangage, _lacet, 0.0)
	elif evenement is InputEventKey and evenement.pressed and not evenement.echo:
		match (evenement as InputEventKey).physical_keycode:
			KEY_L:
				Textes.basculer()
			KEY_F1:
				_aide.visible = not _aide.visible
			KEY_ESCAPE:
				get_tree().quit()


func _rafraichir_texte() -> void:
	_aide.text = tr("AIDE")
	if not _erreur.is_empty():
		_texte.text = "%s\n%s" % [tr("ERREUR_TITRE") if _erreur.begins_with("ERREUR_") else tr("TITRE"), tr(_erreur)]
		return
	if station == null:
		_texte.text = tr("CHARGEMENT")
		return
	var d: Dictionary = station.descripteur()
	var lignes: PackedStringArray = [
		"%s : %s" % [tr("STATION"), d["nom_" + Textes.langue]],
		"%s : %s · %s" % [tr("DONNEES"), d["version"], tr("SIGNE") if station.est_signe() else tr("NON_SIGNE")],
		"%s : %d   ·   %s : %d" % [tr("LIGNES"), station.nombre_lignes(), tr("VEHICULES"), station.nombre_vehicules()],
		"%s : %d / %d %s" % [tr("RELIEF"), _tuiles_posees, _tuiles_total, tr("TUILES")],
		"%s : %d" % [tr("IMAGES"), int(Engine.get_frames_per_second())],
		"%s : %s %s · %d %s · %s" % [tr("MACHINE"), _profil.get("systeme", ""), _profil.get("architecture", ""),
			int(_profil.get("fils_en_vigueur", 1)), tr("FILS"), _profil.get("niveau", "")],
	]
	var refusees: PackedStringArray = station.lignes_refusees()
	if not refusees.is_empty():
		lignes.append("%s : %d" % [tr("LIGNES_REFUSEES"), refusees.size()])
	_texte.text = "\n".join(lignes)


func _capturer(chemin: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var resultat: Error = image.save_png(chemin)
	print("CIMES_CAPTURE %s %d" % [chemin, resultat])
	get_tree().quit(0 if resultat == OK else 1)


## En mode banc : écrit les mesures sur une ligne et quitte. Hors banc : ne fait rien.
func _fin_de_banc() -> void:
	if not _arguments.has("banc"):
		return
	var bilan: Dictionary = {
		"erreur": _erreur,
		"profil": _profil,
		"mesures": _mesures,
		"tuiles": _tuiles_posees,
		"saut": _saut,
		"langue": Textes.langue,
		"texte": _texte.text if _texte != null else "",
	}
	if station != null:
		_rafraichir_texte()
		bilan["texte"] = _texte.text
		bilan["station"] = station.descripteur().get("id", "")
		bilan["signe"] = station.est_signe()
		bilan["lignes"] = station.nombre_lignes()
		bilan["vehicules"] = station.nombre_vehicules()
		bilan["refusees"] = station.lignes_refusees()
		bilan["pose_ms_par_image"] = _ms_pose / maxf(1.0, _images_banc)
		bilan["premiere_ligne"] = station.ligne(0).get("cle", "")
	else:
		_rafraichir_texte()
		bilan["texte"] = _texte.text
	print("CIMES_BANC " + JSON.stringify(bilan))
	get_tree().quit(0 if _erreur.is_empty() else 3)
