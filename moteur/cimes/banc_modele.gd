## Vue d'un modèle seul (rame, édifice), sans la scène du jeu : pour le mettre au point d'après photos, en quelques
## secondes par image même sans carte graphique.
##   xvfb-run -a godot --rendering-driver opengl3 --path moteur -s cimes/banc_modele.gd -- SORTIE.png \
##       --modele=rame|edifice|voie|cabine|cabine_pulse|funitel|faune [--teinte=LIVRÉE] [--tour=DEGRÉS] [--porteur-unique] [--nacelle] [--deux-etages] [--lieu=NOM (funitel)] [--pente=P (funitel)] [--annexe=trains.json] [--ligne=N] [--vue=AZIMUT,SITE,DISTANCE] [--vise=X,Y,Z]
##   --modele=ligne [--famille=F] [--constructeur=C] : une ligne courte (gares, pylônes) de la famille F.
##   --modele=glb --fichier=CHEMIN.glb : un modèle 3D brut (sol à y = 0), nombre de triangles.
##   --modele=dameuse : la dameuse de nuit (corps, chenilles, flèche du treuil ; --tour : angle de la flèche).
##       Avec --etat (et le modèle articulé, DameuseArticulee) : pièces mobiles posées —
##       --etat=lame:H,fraise:H,ailes:0|1 (en marche),porte:T,av:M (avance des chenilles),lacet:RAD/S,devers:RAD,cable:M
##   --etat=pince:T,portes:T,gc:T,bulle:T,rouler:M,phi:RAD,psi:RAD : état du véhicule (cabine, telecabine, funitel…)
##       appliqué avant la capture (sans --etat : rendu inchangé).
##   --modele=pince [--famille=F] : la pince seule, en gros plan (véhicule de la famille F ; --etat=pince:T l'ouvre).
##   [--allege] : modèles 3D légers (page web, iPad), comme PerfManager.allege en jeu.
##   --modele=skis : skis chaussés du skieur jouable, dessin et détail (modèle 3D) côte à côte.
##   --modele=pylone_3s : deux pylônes du 3S (12 et 24 m) sur un sol en pente, une silhouette de 1,80 m à côté.
##   --modele=panneau : un poteau de flèches indicatrices de pistes (PanneauxDirections).
##       [--fov=DEGRÉS]   (angle de la caméra, 32° par défaut ; vue intérieure d'une rame : --fov=70 --vue=180,4,11
##                         --vise=0.3,1.2,-13, la caméra dans la première caisse, regard vers son nez)
##       [--s=ABSCISSE|rame]   (voie : la ligne N de l'annexe, vue autour de cette abscisse ; --vise est relatif à ce point)
##       [--passagers]   (cabine_pulse, telecabine : toutes les places occupées, et contrôle que chaque occupant — passager
##                        dessiné, ou joueur assis à chaque place — reste dans la caisse ; code de sortie 1 sinon)
##   --modele=telecabine : la télécabine ordinaire de la même famille (témoin du contrôle des occupants).
##       [--famille=FAMILLE] (cabine_omega4 par défaut : cabine_sigma_diamond, cabine_ancienne…) [--places=N] [--livree=Tignes|Val d'Isère] [--lieu=NOM] [--modele-cabine=telecabine_oeuf] (places de la
##       fiche, VehiculeRemontee.places_cabine : 4 à 16 ; caisse à la taille) ; --famille=siege_… : un siège de télésiège
##       ([--places=N] [--modele-siege=siege_goutte_3] ; --etat=gc:T)
##   --modele=gare_funitel : une ligne de funitel courte (voie 7,2 m, trois pylônes), en marche ; --vise dans le repère
##                           de la ligne (gare aval : z de 0 au fond) ; [--fiche=COMPLÉMENT.json:CLÉ] à la capture, l'angle de chaque poulie de gare.
extends SceneTree
const Rame: GDScript = preload("res://cimes/trains_rame.gd")
const TrainsDonnees: GDScript = preload("res://cimes/trains_donnees.gd")
const F: GDScript = preload("res://cimes/formes.gd")
var _sortie: String = ""
var _f: int = 0
var _attente: int = 8
var _trains: Node = null
var _cam: Camera3D = null
var _vue: Vector3
var _vise: Vector3
var _s: float = 500.0
var _ligne: int = 0
var _veh: VehiculeRemontee = null
var _passagers: bool = false
var _lf: LigneRemontee = null
var _etat: Dictionary = {}                 # --etat=clé:valeur,…
var _art: Dictionary = {}                  # dameuse articulée (--modele=dameuse --etat=…)
var _pince_seule: bool = false
var _vue_pince: Vector3 = Vector3(35.0, 10.0, 1.6)


func _initialize() -> void:
	PerfManager.allege = "--allege" in OS.get_cmdline_user_args()
	Modeles3D.sans_modeles = "--sans-modeles" in OS.get_cmdline_user_args()      # (le jeu public : rien d'acheté)
	var modele: String = "rame"
	var annexe: String = ""
	var ligne: int = 0
	var teinte: String = ""
	var tour: float = 0.0
	var fov: float = 32.0
	var vue: Vector3 = Vector3(35.0, 12.0, 26.0)
	var vise: Vector3 = Vector3(0.0, 1.8, 0.0)
	_passagers = "--passagers" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_sortie = a
		elif a.begins_with("--modele="):
			modele = a.trim_prefix("--modele=")
		elif a.begins_with("--teinte="):
			teinte = a.trim_prefix("--teinte=")
		elif a.begins_with("--tour="):
			tour = float(a.trim_prefix("--tour="))
		elif a.begins_with("--annexe="):
			annexe = a.trim_prefix("--annexe=")
		elif a.begins_with("--s="):
			_s = -1.0 if a == "--s=rame" else float(a.trim_prefix("--s="))
		elif a.begins_with("--ligne="):
			ligne = int(a.trim_prefix("--ligne="))
		elif a.begins_with("--etat="):
			for kv in a.trim_prefix("--etat=").split(","):
				if kv.contains(":"):
					_etat[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
		elif a.begins_with("--fov="):
			fov = clampf(float(a.trim_prefix("--fov=")), 10.0, 120.0)
		elif a.begins_with("--vue=") or a.begins_with("--vise="):
			var q: PackedStringArray = a.get_slice("=", 1).split(",")
			if q.size() == 3:
				if a.begins_with("--vue="):
					vue = Vector3(float(q[0]), float(q[1]), float(q[2]))
				else:
					vise = Vector3(float(q[0]), float(q[1]), float(q[2]))
	var racine: Node3D = Node3D.new()
	get_root().add_child(racine)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.66, 0.69, 0.72) if "--fond-neutre" in OS.get_cmdline_user_args() else Color(0.55, 0.70, 0.90)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.environment.ambient_light_energy = 0.7
	racine.add_child(env)
	var soleil: DirectionalLight3D = DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-42.0, 55.0, 0.0)
	soleil.light_energy = 1.3
	racine.add_child(soleil)
	var sol: MeshInstance3D = MeshInstance3D.new()
	var plan: PlaneMesh = PlaneMesh.new()
	plan.size = Vector2(400.0, 400.0)
	sol.mesh = plan
	sol.material_override = F.matiere(Color(0.90, 0.92, 0.95), 0.9)
	sol.position.y = -0.45 if modele == "rame" else -4.0
	if modele != "voie" and not "--fond-neutre" in OS.get_cmdline_user_args():
		racine.add_child(sol)
	if annexe != "":
		# (l'annexe des édifices, si elle est à côté de celle des trains)
		DonneesStation.fichiers = {"trains.json": FileAccess.get_file_as_bytes(annexe)}
		var a_cote: String = annexe.get_base_dir().path_join("edifices.json")
		if FileAccess.file_exists(a_cote):
			DonneesStation.fichiers["edifices.json"] = FileAccess.get_file_as_bytes(a_cote)
	if modele == "rame":
		var desc: Dictionary = {}
		var lues: Array = TrainsDonnees.lire() if annexe != "" else []
		if ligne < lues.size():
			desc = lues[ligne].get("rame", {})
		_rame(racine, Rame.description(desc))
	elif modele == "voie":
		_trains = load("res://cimes/trains_domaine.gd").new()
		racine.add_child(_trains)
		_trains.preparer(Node.new())
		# (horaire figé : en rendu logiciel, plusieurs secondes l'image — la rame visée quittait le cadre)
		_trains.instant_fige = Time.get_unix_time_from_system()
		_attente = 100000
		_ligne = ligne
	elif modele == "cabine":
		# cabine de téléphérique va-et-vient, avec la livrée donnée (--teinte=#caisse#liseré#toit[/ronde]) ; --tour=DEGRÉS
		sol.position.y = -14.0
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = "cabine_tph"
		v.teinte = teinte
		v.inscription_tph = false
		v.porteur_unique = "--porteur-unique" in OS.get_cmdline_user_args()
		v.nacelle_service = "--nacelle" in OS.get_cmdline_user_args()
		v.deux_etages = "--deux-etages" in OS.get_cmdline_user_args()      # (cabine à deux niveaux, CabineDeuxEtages)
		v.style_chariot = "rouge" if "--chariot-rouge" in OS.get_cmdline_user_args() else ""
		racine.add_child(v)
		v.tourner_caisse.call_deferred(deg_to_rad(tour))
		_veh = v
		if _passagers:
			# (--passagers : toutes les places debout occupées, puis contrôle des occupants dans la caisse)
			create_timer(1.6).timeout.connect(func() -> void: v.poser_passagers(1000, 7))
			_attente = 140
	elif modele == "faune":
		# les animaux côte à côte (marmotte, marmotte dressée, chamois, dahu, bouquetin, chocard)
		var mat_f := StandardMaterial3D.new()
		mat_f.vertex_color_use_as_albedo = true
		mat_f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_f.cull_mode = BaseMaterial3D.CULL_DISABLED
		var x_f: float = -1.6
		for mf in [Faune._marmotte(false), Faune._marmotte(true), Faune._quadrupede(false), Faune._quadrupede(true), Faune._quadrupede(false, true),
				Faune._oiseau_corps(0.34, Color(0.05, 0.05, 0.06), Color(0.95, 0.80, 0.10))]:
			var mi_f := MeshInstance3D.new()
			mi_f.mesh = mf
			mi_f.material_override = mat_f
			mi_f.position = Vector3(x_f, 0, 0)
			mi_f.rotation.y = -PI * 0.5
			racine.add_child(mi_f)
			x_f += 0.8 if x_f < 0.0 else 1.1
	elif modele == "funitel":
		# cabine de funitel : cadre à quatre pinces débrayables sur deux câbles à l'écart de sa livrée ;
		# --train=N,E[,lie] : N cabines d'un même train à E m (barres de liaison)
		sol.position.y = -6.0
		var vf: VehiculeRemontee = VehiculeRemontee.new()
		vf.famille = "cabine_3s"
		vf.teinte = teinte
		vf.ecart_funitel = CabineFunitel.ecart(teinte)
		vf.livree = "Les 3 Vallées"
		for a2 in OS.get_cmdline_user_args():
			if a2.begins_with("--lieu="):
				vf.lieu = a2.trim_prefix("--lieu=")
			if a2.begins_with("--train="):
				var tn: PackedStringArray = a2.trim_prefix("--train=").split(",")
				var e_t: float = float(tn[1])
				var lie: float = e_t * 0.5 if tn.size() > 2 else 0.0
				vf.lien = Vector2(0.0, lie)
				for kt in range(1, int(tn[0])):
					var vt: VehiculeRemontee = VehiculeRemontee.new()
					vt.famille = "cabine_3s"
					vt.teinte = teinte
					vt.ecart_funitel = CabineFunitel.ecart(teinte)
					vt.lien = Vector2(lie, lie if kt < int(tn[0]) - 1 else 0.0)
					vt.position.z = kt * e_t
					racine.add_child(vt)
		racine.add_child(vf)
		_veh = vf
		_attente = 60
		# --pente=P : câbles inclinés (P m par mètre, montée vers −z), le cadre les suit
		var pf: float = 0.0
		for a6 in OS.get_cmdline_user_args():
			if a6.begins_with("--pente="):
				pf = float(a6.trim_prefix("--pente="))
		if pf != 0.0:
			create_timer(0.3).timeout.connect(func() -> void: vf.inclinaison(atan(pf)))
		for sx in [-0.5, 0.5]:
			RemonteeKit.barre(racine, Vector3(sx * vf.ecart_funitel, 12.0 * pf, -12), Vector3(sx * vf.ecart_funitel, -12.0 * pf, 12), 0.026, "acier_noir", 8)
	elif modele == "gare_funitel":
		sol.position.y = -0.06
		var lf: LigneRemontee = LigneRemontee.new()
		var prof: PackedVector2Array = PackedVector2Array()
		for k in range(41):
			prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
		lf.profil = prof
		lf.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
		lf.voie = 7.2
		lf.vitesse = 6.0
		lf.espacement = 90.0
		lf.famille = "cabine_funitel"
		var regl: Dictionary = {"places": 24}
		# --fiche=COMPLÉMENT.json:CLÉ : bâtiments et réglages d'une vraie ligne
		for a7 in OS.get_cmdline_user_args():
			if a7.begins_with("--fiche="):
				var fi: PackedStringArray = a7.trim_prefix("--fiche=").rsplit(":", true, 1)
				regl = JSON.parse_string(FileAccess.get_file_as_string(fi[0]))["cables"][fi[1]]
		lf.prendre_reglages(regl)
		if regl.has("halles"):
			lf.reglages = regl
			sol.position.y = -1.15                 # (la fosse des cabines est plus bas que le quai)
		lf.voie = float(regl.get("voie", lf.voie))
		lf.sens_droite = true
		lf.nom_ligne = "Banc"
		lf.diametre_cable = 50.0
		racine.add_child(lf)
		lf.construire()
		_lf = lf
		_attente = 400
	elif modele == "ligne":
		# une ligne courte de la famille --famille (siege_fixe_4 par défaut ; perche_debrayable…), constructeur
		# --constructeur (vide par défaut), 600 m à 25 %, trois pylônes : gares et pylônes au point d'après photos sans
		# charger de station ; --vise dans le repère de la ligne (gare aval au nez z = 0, gare amont vers z = −600)
		sol.position.y = -0.06
		# --deux-etages : un téléphérique à voie unique et cabine à deux niveaux, 600 m sans pylône, presque à plat
		# (gares GareDeuxEtages ; --jumelle=X : ligne voisine à X m, quai du milieu commun)
		var deux: bool = "--deux-etages" in OS.get_cmdline_user_args()
		var ll: LigneRemontee = Telepherique.new() if deux else LigneRemontee.new()
		var prof2: PackedVector2Array = PackedVector2Array()
		for k in range(41):
			prof2.append(Vector2(k * 15.0, k * 15.0 * (0.03 if deux else 0.25)))
		ll.profil = prof2
		ll.pylones = [] if deux else [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
		ll.famille = "siege_fixe_4"
		if deux:
			ll.reglages = {"cabine": "deux_etages", "voie_unique": true, "places": 200, "diametre_porteur": 75.0, "tension_h": 3.4e6}
			for a5 in OS.get_cmdline_user_args():
				if a5.begins_with("--jumelle="):
					ll.reglages["jumelle_aval"] = float(a5.trim_prefix("--jumelle="))
					ll.reglages["jumelle_amont"] = float(a5.trim_prefix("--jumelle="))
		for a4 in OS.get_cmdline_user_args():
			if a4.begins_with("--famille="):
				ll.famille = a4.trim_prefix("--famille=")
			elif a4.begins_with("--constructeur="):
				ll.constructeur = a4.trim_prefix("--constructeur=")
			elif a4.begins_with("--annee="):
				ll.annee = int(a4.trim_prefix("--annee="))
			elif a4.begins_with("--places="):
				ll.reglages["places_cabine"] = int(a4.trim_prefix("--places="))
		var perche: bool = ll.famille.begins_with("perche")
		ll.voie = 3.0 if perche else 5.0
		ll.vitesse = 3.0 if perche else 2.3
		ll.espacement = 12.0
		if ll.places_tc() > 0:
			ll.voie = 6.6                       # (télécabine : --famille=cabine_sigma_diamond --places=10 --annee=2018)
			ll.vitesse = 6.0
			ll.espacement = 60.0
		ll.sens_droite = true
		ll.nom_ligne = "Banc"
		ll.diametre_cable = 16.0 if perche else 34.0
		if deux:
			ll.famille = "cabine_tph"
			ll.vitesse = 12.5
			ll.diametre_cable = 45.0
		racine.add_child(ll)
		ll.construire()
		_lf = ll
		_attente = 400
	elif modele == "glb":
		# --fichier=CHEMIN.glb : un modèle 3D brut (mise au point de l'export : repère, taille, pièces), sol à y = 0
		sol.position.y = 0.0
		var chemin_g: String = ""
		for a4 in OS.get_cmdline_user_args():
			if a4.begins_with("--fichier="):
				chemin_g = a4.trim_prefix("--fichier=")
		var doc := GLTFDocument.new()
		var etat := GLTFState.new()
		if doc.append_from_file(chemin_g, etat) == OK:
			var sc_g: Node = doc.generate_scene(etat)
			racine.add_child(sc_g)
			var tri_g: int = 0
			for mi_g in sc_g.find_children("*", "MeshInstance3D", true, false):
				for k_g in range((mi_g as MeshInstance3D).mesh.get_surface_count()):
					var ar_g: Array = (mi_g as MeshInstance3D).mesh.surface_get_arrays(k_g)
					tri_g += (ar_g[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if ar_g[Mesh.ARRAY_INDEX] != null else (ar_g[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			print("GLB %s : %d triangles" % [chemin_g, tri_g])
	elif modele == "dameuse":
		# dameuse de nuit (Dameuses) : corps et flèche du treuil (modèle 3D), chenilles animées ; --tour=DEGRÉS fait
		# tourner la flèche (0 : au repos, bec vers l'arrière)
		sol.position.y = 0.0
		var Dam: GDScript = load("res://scripts/dameuses.gd")
		var n_d := Node3D.new()
		racine.add_child(n_d)
		var tri_d: int = 0
		for mm_d in [Dam.modele(), Dam._train()]:
			var mi_d := MeshInstance3D.new()
			mi_d.mesh = mm_d
			n_d.add_child(mi_d)
			for k_d in range((mm_d as ArrayMesh).get_surface_count()):
				var ar_d: Array = (mm_d as ArrayMesh).surface_get_arrays(k_d)
				tri_d += (ar_d[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if ar_d[Mesh.ARRAY_INDEX] != null else (ar_d[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var piv_d := Node3D.new()
		piv_d.position = Dam.PIVOT_FLECHE
		piv_d.rotation.y = PI + deg_to_rad(tour)
		n_d.add_child(piv_d)
		var mf_d := MeshInstance3D.new()
		mf_d.mesh = Dam._maillage_fleche
		piv_d.add_child(mf_d)
		for k_f in range(Dam._maillage_fleche.get_surface_count()):
			var ar_f: Array = Dam._maillage_fleche.surface_get_arrays(k_f)
			tri_d += (ar_f[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if ar_f[Mesh.ARRAY_INDEX] != null else (ar_f[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		if not _etat.is_empty() and DameuseArticulee.disponible():
			var mi_c: MeshInstance3D = n_d.get_child(0)
			(n_d.get_child(1) as Node3D).visible = false
			_art = DameuseArticulee.construire(n_d, mi_c)
			tri_d = DameuseArticulee.triangles(_art) + tri_d - _tri_maille(Dam._train()) - _tri_maille(Dam.modele())
			var et_d: Dictionary = {"lame_h": _etat.get("lame", 1.0), "fraise_h": _etat.get("fraise", 1.0),
				"en_marche": _etat.get("ailes", 0.0) > 0.5, "porte": _etat.get("porte", 0.0), "av_g": _etat.get("av", 0.0),
				"av_d": _etat.get("av", 0.0), "lacet": _etat.get("lacet", 0.0), "lame_devers": _etat.get("devers", 0.0),
				"fraise_devers": _etat.get("devers", 0.0), "cable": 0.0, "dt": 0.0}
			DameuseArticulee.animer(_art, et_d)
			et_d["cable"] = _etat.get("cable", 0.0)
			DameuseArticulee.animer(_art, et_d)
			print("MODELE dameuse articulée : %d pièces, état %s" % [(_art["n"] as Dictionary).size(), str(_etat)])
		print("MODELE dameuse : %d triangles (corps, chenilles, flèche)" % tri_d)
		_attente = 30
	elif modele == "skis":
		# skis chaussés du skieur jouable : à gauche le dessin, à droite le détail (modèle 3D s'il est là) ; devant,
		# un ski seul chaussé (les deux variantes) ; derrière, la paire en chasse-neige
		sol.position.y = 0.0
		var mats: Material = SkieurMesh.materiau()
		for e in [[false, -0.6], [true, 0.6]]:
			for f2 in [[SkieurMesh.skis_aux_pieds(mats, 0.0, false, false, e[0]), 0.0],
					[SkieurMesh.skis_aux_pieds(mats, 0.0, true, true, e[0]), -2.2],
					[SkieurMesh.skis_aux_pieds(mats, SkieurMesh.CHASSE_ANGLE, false, false, e[0]), 2.2]]:
				var mi2: MeshInstance3D = MeshInstance3D.new()
				mi2.mesh = f2[0]
				mi2.position = Vector3(float(e[1]), 0.0, float(f2[1]))
				racine.add_child(mi2)
				print("SKIS detail=%s triangles %d" % [e[0], (f2[0] as ArrayMesh).surface_get_array_index_len(0) / 3])
		_attente = 30
	elif modele == "pylone_3s":
		# pylônes du 3S hors ouvrage : 12 m (plots bas) et 24 m (plots), sol en pente de 30 % en travers et 20 % le long
		sol.position.y = -40.0
		for e in [[12.0, "plots_bas", -9.0], [24.0, "plots", 9.0]]:
			var py: PyloneTreillis = PyloneTreillis.new()
			py.hauteur = float(e[0])
			py.forme = String(e[1])
			var ox: float = float(e[2])
			py.sol_xz = func(x: float, z: float) -> float: return 0.30 * (x + ox) + 0.20 * z
			py.position = Vector3(float(e[2]), 0, 0)
			racine.add_child(py)
			py.construire()
			# silhouette de 1,80 m sur le sol, à côté
			var hb: MeshInstance3D = MeshInstance3D.new()
			var bx: BoxMesh = BoxMesh.new()
			bx.size = Vector3(0.45, 1.80, 0.25)
			hb.mesh = bx
			hb.position = Vector3(float(e[2]) + 6.5, 0.90 + 0.30 * (float(e[2]) + 6.5), 0)
			racine.add_child(hb)
		# sol en pente (repère de sol)
		var pl: MeshInstance3D = MeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(40, 30)
		pl.mesh = pm
		pl.basis = Basis(Vector3(1, 0.30, 0).normalized(), Vector3(-0.30, 1, -0.20).normalized(), Vector3(0, 0.20, 1).normalized())
		racine.add_child(pl)
		_attente = 30
	elif modele == "panneau":
		# flèches indicatrices d'un départ de pistes (PanneauxDirections), quatre pistes d'essai : bleue, rouge, noire,
		# liaison sans couleur
		sol.position.y = 0.0
		var Pan: GDScript = load("res://scripts/panneaux_directions.gd")
		var pan: RefCounted = Pan.new(null)
		pan._mat_faces = Pan.Atlas.matiere_vide("essai")
		var fl: Array = []
		for e in [["Bleue d'essai", 1, Vector2(1, 0)], ["Rouge d'essai", 2, Vector2(-0.7, 0.7).normalized()], ["Noire", 3, Vector2(0.6, -0.8)], ["Liaison", -1, Vector2(-1, 0)]]:
			fl.append([pan._bande(["piste", "Remontée", "siege", e[0], e[1]]), e[2], -1])
		pan._preparer_atlas()
		pan._poteau(racine, Vector3.ZERO, fl, -1)
		_attente = 30
	elif modele == "pince":
		_pince_seule = true
		_vue_pince = vue if "--vue=" in " ".join(OS.get_cmdline_user_args()) else _vue_pince
		modele = "telecabine"
	if modele == "cabine_pulse" or modele == "telecabine":
		# cabine d'une télécabine pulsée bicâble (Panoramic) : chariot sur le porteur, pince sur le tracteur ;
		# telecabine : la même famille sur une ligne ordinaire (pince débrayable, tige de guidage)
		sol.position.y = -6.0
		var v2: VehiculeRemontee = VehiculeRemontee.new()
		v2.famille = "cabine_omega4"
		for a3 in OS.get_cmdline_user_args():
			if a3.begins_with("--famille="):
				v2.famille = a3.trim_prefix("--famille=")
			elif a3.begins_with("--places=") and "places_cabine" in v2:
				v2.set("places_cabine", int(a3.trim_prefix("--places=")))
			elif a3.begins_with("--livree="):
				v2.livree = a3.trim_prefix("--livree=")
			elif a3 == "--sans-porte-skis":
				v2.sans_porte_skis = true
			elif a3.begins_with("--lieu="):
				v2.lieu = a3.trim_prefix("--lieu=")
			elif a3.begins_with("--modele-cabine="):
				v2.modele_cabine = a3.trim_prefix("--modele-cabine=")
			elif a3.begins_with("--modele-siege="):
				v2.modele_siege = a3.trim_prefix("--modele-siege=")
		# (télésiège : --famille=siege_…, --places=N, --modele-siege=siege_goutte_3 ; passagers sans contrôle de caisse)
		v2.cabine = not v2.famille.begins_with("siege")
		if not v2.cabine:
			for a4 in OS.get_cmdline_user_args():
				if a4.begins_with("--places="):
					v2.places = int(a4.trim_prefix("--places="))
		v2.teinte = teinte
		v2.sans_tige = modele == "cabine_pulse"
		v2.h_susp_cabine = VehiculeRemontee.h_susp_cabine_ligne("", v2.famille, v2.places_cabine)
		racine.add_child(v2)
		_veh = v2
		# (la cabine se construit sur plusieurs images : chariot posé ensuite, capture plus tard)
		if v2.sans_tige:
			create_timer(1.5).timeout.connect(LigneRemontee.chariot_pulse.bind(v2))
		if _passagers:
			create_timer(1.6).timeout.connect(func() -> void: v2.poser_passagers(1000, 7))
		_attente = 140 if _passagers else 60
		for dy in [0.0, LigneRemontee.DY_PORTEUR_PULSE]:
			RemonteeKit.barre(racine, Vector3(0, dy, -12), Vector3(0, dy, 12), 0.025, "acier_noir", 8)
	elif modele == "edifice":
		var Edifices: GDScript = load("res://cimes/edifices_domaine.gd")
		var ed: Node3D = Edifices.new()
		racine.add_child(ed)
		ed.preparer(null, ligne)
	var cam: Camera3D = Camera3D.new()
	racine.add_child(cam)
	cam.far = 2000.0
	cam.fov = fov
	cam.near = 0.05
	var az: float = deg_to_rad(vue.x)
	var si: float = deg_to_rad(vue.y)
	cam.look_at_from_position(vise + Vector3(sin(az) * cos(si), sin(si), -cos(az) * cos(si)) * vue.z, vise)
	cam.make_current()
	_cam = cam
	_vue = vue
	_vise = vise
	process_frame.connect(_tick)


func _rame(racine: Node3D, r: Dictionary) -> void:
	var c: Dictionary = Rame.cotes(r)
	for k in range(2):
		var m: Dictionary = Rame.caisse(r, [2, 1][k] if int(r["pantographes"]) >= 3 else int(r["pantographes"]))
		var n: Node3D = Node3D.new()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = m["mesh"]
		n.add_child(mi)
		for p in m["portes"]:
			var mv: MeshInstance3D = MeshInstance3D.new()
			mv.mesh = m["vantail"]
			# (portes du côté gauche de la première caisse ouvertes, pour voir dedans)
			mv.position = (p[0] as Vector3) + Vector3(0.0, 0.0, float(p[1]) * Rame.L_PORTE * 0.5 * (1.0 if k == 0 and (p[0] as Vector3).x < 0.0 else 0.0))
			n.add_child(mv)
		if not (m["girouette"] as Array).is_empty():
			var lb: Label3D = Label3D.new()
			lb.text = m["girouette"][1]
			lb.pixel_size = float(m["girouette"][2]) * 0.62 / 32.0
			lb.font_size = 32
			lb.modulate = Color(1.0, 0.62, 0.10)
			lb.outline_size = 0
			lb.shaded = false
			lb.transform = m["girouette"][0]
			n.add_child(lb)
		n.position = Vector3(0.0, 0.0, -(Rame.JEU + float(c["milieu"])) * (1.0 if k == 0 else -1.0))
		n.rotation.y = 0.0 if k == 0 else PI
		racine.add_child(n)
		print("MODELE caisse %d : %d triangles" % [k, m["triangles"]])


func _tick() -> void:
	_f += 1
	if _trains != null and _attente == 100000 and _trains.pret:
		# caméra autour du point de la voie demandé ; le temps de cuire les détails de près
		var l: Dictionary = _trains.lignes[_ligne]
		# (--s=rame : autour de la première rame de la ligne, là où son horaire la met)
		if _s < 0.0:
			for rm in _trains.rames:
				if rm["ligne"] == l and not (rm["etat"] as Dictionary).is_empty():
					_s = float(rm["etat"]["s"])
					break
			if _s < 0.0:
				return
		var x: Transform3D = _trains._repere(l, _s, false)
		var az: float = deg_to_rad(_vue.x)
		var si: float = deg_to_rad(_vue.y)
		var cible: Vector3 = x * _vise
		_cam.look_at_from_position(cible + x.basis * (Vector3(sin(az) * cos(si), sin(si), -cos(az) * cos(si)) * _vue.z), cible)
		_attente = _f + 240
		print("MODELE voie : %d lignes, %d rames, %d cellules" % [_trains.lignes.size(), _trains.rames.size(), _trains._cellules.size()])
	if _lf != null and _f == _attente - 5 and "--sans-toit" in OS.get_cmdline_user_args():
		# (gares vues par-dessus : toit, capot et parois hautes cachés ; poulies, câbles, véhicules restent)
		for gn in ["GareAval", "GareAmont"]:
			for c in _lf.get_node(gn).get_children():
				var mi: MeshInstance3D = c as MeshInstance3D
				if mi != null and mi.get_aabb().end.y > _lf.H_CABLE_GARE + 2.0 and not String(c.name).begins_with("Poulie"):
					mi.visible = false
	if _f == _attente - 3 and _veh != null and not _etat.is_empty():
		_appliquer_etat(_veh)
		if _pince_seule and "--gare" in OS.get_cmdline_user_args():
			_decor_gare(_veh, float(_etat.get("pince", 0.0)))
	if _f == _attente - 2 and _pince_seule and _veh != null:
		var pn: Node3D = _veh.get("_pince")
		var c_p: Vector3 = pn.global_position if pn != null else _veh.global_position
		var az_p: float = deg_to_rad(_vue_pince.x)
		var si_p: float = deg_to_rad(_vue_pince.y)
		_cam.look_at_from_position(c_p + Vector3(sin(az_p) * cos(si_p), sin(si_p), -cos(az_p) * cos(si_p)) * _vue_pince.z, c_p)
	if _f == _attente:
		if _lf != null:
			print("GARE H_CABLE_GARE %.2f l_gare %.2f rayon_poulie %.2f rayon_tour %.2f" % [_lf.H_CABLE_GARE, _lf.l_gare, _lf.rayon_poulie(true), _lf.rayon_tour(true)])
			for pl in _lf._poulies:
				print("POULIE %s : angle %.3f rad, %.3f rad/s" % [(pl[0] as Node3D).get_path(), (pl[0] as Node3D).rotation.y, float(pl[1])])
		get_root().get_texture().get_image().save_png(_sortie)
		print("CAPTURE ", _sortie)
		var code: int = 0
		if _passagers and _veh != null and _veh.cabine and not _occupants_dans_la_caisse(_veh):
			code = 1
		quit(code)


## Occupants dans la caisse : chaque sommet du maillage d'un occupant, ramené dans le repère de la coque (non mise à
## l'échelle), doit tenir dans le profil de la coque à sa hauteur (|x| et |z| maxi des sommets de la coque et des vitres dans une
## tranche de 5 cm). Occupants : les passagers dessinés (toutes les places) et, à chaque place assise de la cabine,
## le même passager assis posé comme le joueur (place_assise, tourné vers la banquette d'en face, bassin reculé de
## SkieurJoueur.RECUL_ASSIS). Repère du véhicule au repos (balancement nul).
func _occupants_dans_la_caisse(v: VehiculeRemontee) -> bool:
	var mailles: Dictionary = VehiculeRemontee._maillage_cabine(v.famille, v.teinte)
	var coque: Mesh = mailles["coque"]
	var ech: Vector3 = v.echelle_caisse() if v.has_method("echelle_caisse") else (Vector3(0.78, 1.0, 0.82) if v.sans_tige else Vector3.ONE)
	var o_caisse: Vector3 = Vector3(0.0, -v.h_susp_cabine - 0.10, 0.0)
	var c3s: bool = v._caisse_3s_modele()
	if c3s:
		# (3S : caisse du modèle, déjà à ses cotes, pendue à la suspente du 3S — VehiculeRemontee._caisse_3s_glb)
		ech = Vector3.ONE
		o_caisse = Vector3(0.0, -v._hs3() - 0.08, 0.0)
	var tph: bool = v.famille == "cabine_tph"
	if tph:
		# (téléphérique : caisse sous la suspente du TPH, à ses cotes ; Aiguille du Midi : celle du modèle)
		ech = Vector3.ONE
		o_caisse = Vector3(0.0, -VehiculeRemontee.H_SUSP_TPH - 0.08, 0.0)
	var tr: float = 0.05
	var prof: Dictionary = {}
	# (coque et vitrage : entre deux bandes de cadre, la coque seule n'a de sommets qu'aux arêtes des angles)
	var cv: PackedVector3Array = coque.get_faces()
	cv.append_array((mailles["vitres"] as Mesh).get_faces())
	if c3s:
		cv = (VehiculeRemontee._maillages_glb(VehiculeRemontee.MODELE_CABINE_3S, v.famille, v.teinte)["caisse"] as Mesh).get_faces()
	elif tph and VehiculeRemontee.caisse_midi_modele(v.teinte):
		cv = (VehiculeRemontee._maillages_glb("cabine_midi", v.famille, v.teinte)["caisse"] as Mesh).get_faces()
	elif not v._glb_caisse().is_empty():
		# (caisse d'après un modèle 3D : ses faces, vitrage compris)
		cv = (VehiculeRemontee._maillages_glb(v._glb_caisse(), v.famille, v.teinte)["caisse"] as Mesh).get_faces()
	var bb: AABB = AABB(cv[0], Vector3.ZERO)
	for q in cv:
		bb = bb.expand(q)
		var b: int = int(floor(q.y / tr))
		var e: Vector2 = prof.get(b, Vector2.ZERO)
		prof[b] = Vector2(maxf(e.x, absf(q.x)), maxf(e.y, absf(q.z)))
	if c3s or not v._glb_caisse().is_empty() or (tph and VehiculeRemontee.caisse_midi_modele(v.teinte)):
		# (modèle 3D : grandes vitres sans sommets entre leurs angles — les faces coupées à chaque tranche)
		for k in range(0, cv.size(), 3):
			var tri3: Array = [cv[k], cv[k + 1], cv[k + 2]]
			for j in range(3):
				var qa: Vector3 = tri3[j]
				var qb: Vector3 = tri3[(j + 1) % 3]
				for b2 in range(int(floor(minf(qa.y, qb.y) / tr)) + 1, int(floor(maxf(qa.y, qb.y) / tr)) + 1):
					var u: float = (b2 * tr - qa.y) / (qb.y - qa.y)
					var qi: Vector3 = qa.lerp(qb, u)
					for b3 in [b2 - 1, b2]:
						var e2: Vector2 = prof.get(b3, Vector2.ZERO)
						prof[b3] = Vector2(maxf(e2.x, absf(qi.x)), maxf(e2.y, absf(qi.z)))
	var cles: Array = prof.keys()
	cles.sort()
	print("OCCUPANTS caisse : %s, échelle %s ; coque %s (repère de la coque) ; %d places (%d par banquette)" % [
		"pulsée" if v.sans_tige else "ordinaire", str(ech), str(bb), v.places,
		v.places_banquette() if v.has_method("places_banquette") else 5])
	var assis: Mesh = SkieurMesh.passager("assis", "casque", SkieurMesh.materiau())
	var av: PackedVector3Array = assis.get_faces()
	# (occupants : [nom, transformée du maillage dans le repère du véhicule au repos])
	var occ: Array = []
	for mi in v.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		if not String(mi.name).begins_with("p_"):
			continue
		for k in range(mm.instance_count):
			occ.append(["passager %s #%d" % [mi.name, k], Transform3D(Basis.IDENTITY, v.pivot) * mm.get_instance_transform(k), mm.mesh])
	var n_banc: int = v.places_banquette() if v.has_method("places_banquette") else 5
	# (téléphérique : on y voyage debout, les passagers dessinés suffisent)
	for avant in ([] if tph else [false, true]):
		for k2 in range(n_banc):
			var b2: Basis = Basis(Vector3.UP, PI) if avant else Basis.IDENTITY
			var p: Vector3 = v.place_assise(k2, avant) + b2 * Vector3(0.0, 0.0, SkieurJoueur.RECUL_ASSIS)
			occ.append(["joueur place %d %s" % [k2, "avant" if avant else "arrière"], Transform3D(b2, p), assis])
	var ok: bool = true
	var pire: float = -INF
	for o in occ:
		var xf: Transform3D = o[1]
		var verts: PackedVector3Array = av if o[2] == assis else (o[2] as Mesh).get_faces()
		var depasse: float = -INF
		var ou: Vector3 = Vector3.ZERO
		var lo: Vector3 = Vector3(INF, INF, INF)
		var hi: Vector3 = -lo
		for q2 in verts:
			var c: Vector3 = ((xf * q2) - o_caisse) / ech
			lo = lo.min(c)
			hi = hi.max(c)
			var e2: Vector2 = _profil_a(prof, cles, c.y / tr)
			# (dépassement en mètres réels, caisse à l'échelle : > 0 hors de la coque)
			var d: float = maxf((absf(c.x) - e2.x) * ech.x, (absf(c.z) - e2.y) * ech.z)
			d = maxf(d, maxf(c.y - bb.end.y, bb.position.y - c.y))
			if d > depasse:
				depasse = d
				ou = c
		pire = maxf(pire, depasse)
		var dedans: bool = depasse <= 0.0
		ok = ok and dedans
		print("  %s %s : boîte (caisse) x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f ; dépassement maxi %+.3f m en %s" % [
			"[OK]   " if dedans else "[HORS] ", o[0], lo.x, hi.x, lo.y, hi.y, lo.z, hi.z, depasse, str(ou)])
	print("OCCUPANTS %s : %d occupants contrôlés, dépassement maxi %+.3f m (≤ 0 : dans la caisse)" % ["OK" if ok else "ECHEC", occ.size(), pire])
	return ok



## Demi-largeurs de la coque (|x|, |z| maxi) à la hauteur `yb` (en tranches) : entre deux anneaux du profil, interpolées.
func _profil_a(prof: Dictionary, cles: Array, yb: float) -> Vector2:
	var b: int = int(floor(yb))
	if prof.has(b):
		return prof[b]
	var bas: int = -1000000
	var haut: int = 1000000
	for k in cles:
		if k < b and k > bas:
			bas = k
		elif k > b and k < haut:
			haut = k
	if bas == -1000000 or haut == 1000000:
		return Vector2(-1.0, -1.0)
	return (prof[bas] as Vector2).lerp(prof[haut], (yb - bas) / float(haut - bas))


## --etat appliqué à un véhicule de remontée (pince, portes, garde-corps, bulle, roulement, balancement).
## --modele=pince --gare : câble, et autour de la pince ce que la gare lui oppose, au gabarit du moteur (rail
## d'ouverture au contact du galet de came pour l'ouverture t, rails des galets de roulement, un pneu du lanceur sur
## la plaque de friction). Gabarit par famille (PinceCable.geo) s'il existe, sinon les constantes du moteur.
func _decor_gare(v: VehiculeRemontee, t: float) -> void:
	var p: Node3D = v.get("_pince")
	if p == null:
		return
	var d: Node3D = Node3D.new()
	p.add_child(d)
	var le_long: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var travers: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var g: Dictionary = {}
	var pc: RefCounted = PinceCable.new()
	if pc.has_method("geo"):
		g = pc.call("geo", v.cle_pince())
	var r_c: float = float(g.get("r_cable", 0.0235))
	RemonteeKit.cylindre(d, r_c, r_c, 3.0, Transform3D(le_long, Vector3.ZERO), "acier_noir", 16)
	if v.constructeur() == "fixe":
		return
	var gl: Vector2 = pc.call("galet", t, g) if not g.is_empty() else PinceCable.galet(t)
	var r_r: float = float(g.get("r_roue", VehiculeRemontee.A108_R_ROUE))
	var pts: PackedVector3Array = PackedVector3Array()
	for k in range(13):
		pts.append(Vector3(gl.x, gl.y + r_r + 0.024, -0.6 + 0.1 * k))
	RemonteeKit.tube(d, pts, 0.022, "jaune_securite", 8)
	var gx: float = float(g.get("x_galet", VehiculeRemontee.A108_X_GALET))
	var gy: float = float(g.get("y_galet", VehiculeRemontee.A108_Y_GALET))
	var gr: float = float(g.get("r_galet", VehiculeRemontee.A108_R_GALET))
	RemonteeKit.barre(d, Vector3(gx, gy - gr - 0.047, -0.8), Vector3(gx, gy - gr - 0.047, 0.8), 0.035, "acier", 8)
	var px: float = float(g.get("x_plaque", VehiculeRemontee.A108_X_PATIN))
	var py: float = float(g.get("y_plaque", VehiculeRemontee.A108_Y_PATIN))
	RemonteeKit.cylindre(d, 0.20, 0.20, 0.10, Transform3D(travers, Vector3(px, py + 0.20, 0.0)), "noir_mat", 24)


func _appliquer_etat(v: VehiculeRemontee) -> void:
	if _etat.has("neige"):
		VehiculeRemontee.CabineModerne.maj_temps(1.0, _etat["neige"])     # (température, °C)
	if _etat.has("pince"):
		v.ouvrir_pince(_etat["pince"])
	if _etat.has("portes"):
		v.portes(_etat["portes"])
	if _etat.has("gc"):
		v.garde_corps(_etat["gc"])
	if _etat.has("bulle"):
		v.bulle(_etat["bulle"])
	if _etat.has("rouler"):
		v.rouler(_etat["rouler"])
	if _etat.has("phi") or _etat.has("psi"):
		v.phi = _etat.get("phi", 0.0)
		v.psi = _etat.get("psi", 0.0)
		var su: Node3D = v.get("_susp")
		if su != null:
			su.rotation = Vector3(v.phi, 0.0, v.psi)
	print("ETAT appliqué : ", _etat)


static func _tri_maille(m: Mesh) -> int:
	var t: int = 0
	for k in range(m.get_surface_count()):
		var a: Array = m.surface_get_arrays(k)
		t += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
