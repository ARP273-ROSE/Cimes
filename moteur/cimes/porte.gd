extends Node
## Porte d'entrée de Cimes dans le moteur 3D : avant toute scène, la station demandée
## (--station=fichier.cimes) est vérifiée par le cœur Rust — signature, empreintes, décodage.
## Refusée, le moteur s'arrête (code 3) sans rien charger. Sans --station, le moteur ne démarre
## que depuis les sources (bancs, essais) et lit les données de son dossier ; un moteur exporté
## exige une station.
##
## La station est ouverte dès la création de ce nœud (_init), premier chargement automatique du
## projet : aucun script n'a encore lu de fichier de station. Elle reste disponible ici
## (CimesPorte.station) et ses données destinées au moteur passent par DonneesStation.

const OuvertureJeu: GDScript = preload("res://scripts/ouverture_jeu.gd")
const CLES_PUBLIQUES: PackedStringArray = [
	"7f6231ad1b135a0273e3acb33de94e4ce88f0cdeb074fef600ec2b52b7d587a2",
]

## Taille jusqu'à laquelle un fichier de station est aussi gardé en mémoire (octets).
const MEMOIRE_MAX: int = 2 * 1024 * 1024

var station: Object = null
var profil: Dictionary = {}
var code_refus: String = ""
## Ce que le moteur 3D exige d'une station pour la dessiner. Une station qui passe la porte sans cela est
## authentique, mais faite pour le cœur seul : le jeu ne se lance pas dessus (code 4), voir manques_3d.
const ENTREES_3D: PackedStringArray = ["domaine.json", "lignes.bin", "relief_hauteurs.png", "relief_lointain_hauteurs.png"]
var manques_3d: PackedStringArray = PackedStringArray()
## Verdict du pack haute définition ({} s'il n'y en a pas) : ok, code, durée de la vérification (ms).
var pack_hd: Dictionary = {}
var _verdict: Dictionary = {}


func _init() -> void:
	code_refus = _ouvrir()
	if not code_refus.is_empty():
		_verdict = {"ok": false, "code": code_refus}
		return
	# première lecture des lignes ici, sur le fil principal : les fils de construction du relief les demandent
	# ensuite, et deux premières lectures en même temps se marcheraient dessus
	RemonteesDonnees.LIGNES.size()
	PistesDonnees.PISTES.size()
	FantomesDonnees.DESCENTES.size()
	DonneesStation.porte_passee = true


func _ouvrir() -> String:
	var chemin: String = ""
	var developpement: bool = false
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--station="):
			chemin = mot.trim_prefix("--station=")
		elif mot == "--dev":
			developpement = true
	var exporte: bool = OS.has_feature("template")
	# (jeu exporté : --dev est ignoré — seule une station signée ouvre un jeu publié ; audit du 14/12/2026, I8)
	developpement = developpement and not exporte
	# Page web : pas de liaison native dans le navigateur. La station y arrive « cuite » dans la page par
	# cimes/cuire_web.gd, qui l'a ouverte et authentifiée avec la liaison au moment de fabriquer la page ; ici on
	# recontrôle l'empreinte de chaque fichier. Hors du web, ce chemin ne sert qu'aux essais (--station-cuite=),
	# jamais dans un jeu exporté : sur un ordinateur, seule une station signée ouvre le jeu.
	if OS.has_feature("web"):
		return _ouvrir_cuite(STATION_CUITE)
	if not exporte:
		for mot in OS.get_cmdline_user_args():
			if mot.begins_with("--station-cuite="):
				return _ouvrir_cuite(mot.trim_prefix("--station-cuite="))
	if not ClassDB.class_exists(&"CimesStation"):
		return "extension" if exporte or not chemin.is_empty() else ""
	var memoire: int = int(OS.get_memory_info().get("physical", 0)) / 1048576
	profil = ClassDB.class_call_static(&"CimesHote", &"profil", memoire)
	profil["fils_en_vigueur"] = ClassDB.class_call_static(&"CimesHote", &"configurer_fils", int(profil["fils_calcul"]))
	if chemin.is_empty():
		return "aucune_station" if exporte else ""
	var ouverte: Object = ClassDB.instantiate(&"CimesStation")
	var code: String = ouverte.ouvrir(chemin, CLES_PUBLIQUES, developpement)
	if not code.is_empty():
		return code
	# (un fichier de station déjà lu dans le dossier du moteur : on ne mélange pas deux lieux)
	for nom in DonneesStation.lus_du_dossier:
		if nom != "domaine.json":
			push_error("Cimes : %s lu avant l'ouverture de la station" % nom)
			return "ordre_chargement"
	# fichiers de la station : les petits gardés en mémoire, tous déposés dans un dossier propre à ce lancement pour
	# les lecteurs qui ouvrent un fichier (relief fin, décor…). Déposés à chaque lancement depuis le paquet qui vient
	# d'être vérifié : rien n'est relu d'un lancement précédent. Contenus tirés du paquet ici, sur ce fil ; l'écriture
	# sur le disque part en fond pendant la déduction qui suit (_deposer), reprise avant d'aller plus loin.
	var dossier: String = _dossier_de_pose()
	var a_poser: Array = []
	for nom_p in ouverte.noms_moteur():
		if String(nom_p).is_valid_filename() and nom_p != TEMOIN:
			a_poser.append([nom_p, ouverte.donnees_moteur(nom_p)])
	var pose: Array = _en_fond(_deposer.bind(dossier, a_poser)) if not dossier.is_empty() else [-1, [false]]
	# (avant la déduction, qui lit le choix « anciennes / actuelles », gardé par station)
	var id_choix: String = String((ouverte.call("descripteur") as Dictionary).get("id", "")).to_lower()
	VersionsRemontees.station = id_choix if RegEx.create_from_string("^[a-z0-9-]{1,48}$").search(id_choix) != null else ""
	var domaine: PackedByteArray = ouverte.donnees_moteur("domaine.json")
	var deduites: Dictionary = {}
	if domaine.is_empty():
		DonneesStation.vider()       # (station sans exception : les données d'un autre lieu ne lui servent pas)
		# station faite pour le cœur seul : ce que le moteur 3D exige est déduit de son relief et de ses lignes
		var debut_d: int = Time.get_ticks_msec()
		deduites = _deduire_3d(ouverte)
		deduction_ms = Time.get_ticks_msec() - debut_d
		if not deduites.is_empty() and not DonneesStation.charger_texte(
				(deduites["domaine.json"] as PackedByteArray).get_string_from_utf8(), "données déduites du paquet"):
			_attendre_pose(pose)
			return "donnees_moteur"
	elif not DonneesStation.charger_texte(domaine.get_string_from_utf8(), "moteur/domaine.json du paquet"):
		# (données refusées par leur schéma : la station est refusée, on ne lance pas un lieu à moitié décrit)
		_attendre_pose(pose)
		return "donnees_moteur"
	# (l'emprise du relief suit les données qui viennent d'être chargées)
	ReliefDonnees.prendre()
	ReliefLointainDonnees.prendre()
	ReliefFin.caler()
	station = ouverte
	# (salons du jeu en réseau : liés à la station)
	var id_station: String = String((ouverte.call("descripteur") as Dictionary).get("id", "")).to_lower()
	var re_id: RegEx = RegEx.create_from_string("^[a-z0-9-]{1,48}$")
	ReseauClient.station_jeu = id_station if re_id.search(id_station) != null else ""
	DonneesStation.id_station = ReseauClient.station_jeu
	DonneesStation.nom_station = String((ouverte.call("descripteur") as Dictionary).get("nom_fr", "")).left(80)
	if not _attendre_pose(pose):
		return "es"
	var fichiers: Dictionary = {}
	var noms: PackedStringArray = PackedStringArray()
	for e_p in a_poser:
		noms.append(e_p[0])
		if (e_p[1] as PackedByteArray).size() <= MEMOIRE_MAX:
			fichiers[e_p[0]] = e_p[1]
	# pack haute définition : gros fichiers à côté du paquet, admis seulement si leur bordereau signé (pack_hd.cimes,
	# dans le même dossier) les reconnaît un par un. Refusé : le jeu tourne sans le pack.
	ReliefFin.station_pack = String(station.descripteur().get("id", ""))
	var pack: String = ReliefFin.dossier_pack()
	if FileAccess.file_exists(pack.path_join("relief.pnhd")):
		var debut: int = Time.get_ticks_msec()
		var code_pack: String = ouverte.verifier_pack(pack.path_join("pack_hd.cimes"), ProjectSettings.globalize_path(pack),
				CLES_PUBLIQUES, developpement)
		pack_hd = {"ok": code_pack.is_empty(), "code": code_pack, "ms": Time.get_ticks_msec() - debut}
		if not code_pack.is_empty():
			DonneesStation.pack_hd_refuse = true
			push_error("Cimes : pack haute définition refusé (%s), le jeu continue sans lui" % code_pack)
	for nom_d in deduites:
		fichiers[nom_d] = deduites[nom_d]
	for requis in ENTREES_3D:
		# (anneau à deux mailles : l'anneau fin vient en flottants, sans image de hauteurs)
		if requis == "relief_lointain_hauteurs.png" and deduites.has("relief_lointain_hauteurs.f32"):
			continue
		if not noms.has(requis) and not deduites.has(requis) and requis != "domaine.json" \
				or (requis == "domaine.json" and domaine.is_empty() and deduites.is_empty()):
			manques_3d.append(requis)
	DonneesStation.dossier_pose = dossier
	DonneesStation.noms_poses = noms
	DonneesStation.fichiers = fichiers
	_verdict = {"ok": true, "station": station.descripteur().get("id", ""), "signe": station.est_signe(),
			"lignes": station.nombre_lignes(), "fils": profil["fils_en_vigueur"]}
	if not pack_hd.is_empty():
		_verdict["pack_hd"] = pack_hd
	_verdict["moteur_3d"] = manques_3d.is_empty()
	if not deduites.is_empty():
		_verdict["donnees_3d_deduites"] = true
		_verdict["lignes_3d"] = lignes_deduites
		_verdict["deduction_ms"] = deduction_ms
		if not lointain_net.is_empty():
			_verdict["lointain"] = lointain_net
	return ""


# --- station cuite pour le web ------------------------------------------------------------------------------------
## Fichier : « CIMW », version (u32), longueur du sommaire (u32), SHA-256 du sommaire (32 octets), sommaire JSON {station, signe, lignes, deduites,
## lignes_3d, fichiers: [{nom, taille, sha256}]}, puis les fichiers bout à bout dans l'ordre du sommaire.
const STATION_CUITE: String = "res://station_web.cuit"
const MAGIE_CUITE: String = "CIMW"
const VERSION_CUITE: int = 2                # 2 : empreinte du sommaire (31/12/2026)
const ENTETE_CUITE: int = 44
const SOMMAIRE_MAX: int = 256 * 1024
const FICHIERS_MAX: int = 256


static func sha256(octets: PackedByteArray) -> PackedByteArray:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(octets)
	return h.finish()


func _ouvrir_cuite(chemin: String) -> String:
	var f: FileAccess = FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		return "station_cuite_absente"
	var total: int = f.get_length()
	if total < ENTETE_CUITE or f.get_buffer(4).get_string_from_ascii() != MAGIE_CUITE or f.get_32() != VERSION_CUITE:
		return "station_cuite_format"
	var n_sommaire: int = f.get_32()
	if n_sommaire <= 0 or n_sommaire > SOMMAIRE_MAX or ENTETE_CUITE + n_sommaire > total:
		return "station_cuite_format"
	var empreinte: PackedByteArray = f.get_buffer(32)
	var octets_sommaire: PackedByteArray = f.get_buffer(n_sommaire)
	if sha256(octets_sommaire) != empreinte:
		return "empreinte"
	var sommaire: Variant = JSON.parse_string(octets_sommaire.get_string_from_utf8())
	if not (sommaire is Dictionary) or not ((sommaire as Dictionary).get("fichiers") is Array) \
			or ((sommaire as Dictionary)["fichiers"] as Array).size() > FICHIERS_MAX:
		return "station_cuite_format"
	# (une station cuite sans signature ne vient que d'un essai : jamais admise dans une page)
	if not bool((sommaire as Dictionary).get("signe", false)) and (OS.has_feature("web") or not "--dev" in OS.get_cmdline_user_args()):
		return "non_signe"
	for nom_lu in DonneesStation.lus_du_dossier:
		if nom_lu != "domaine.json":
			push_error("Cimes : %s lu avant l'ouverture de la station" % nom_lu)
			return "ordre_chargement"
	var dossier: String = _dossier_de_pose()
	if dossier.is_empty():
		return "es"
	var fichiers: Dictionary = {}
	var noms: PackedStringArray = PackedStringArray()
	var reste: int = total - ENTETE_CUITE - n_sommaire
	for e in (sommaire as Dictionary)["fichiers"]:
		if not (e is Dictionary) or not (e.get("nom") is String) or not (e.get("sha256") is String) \
				or not (e.get("taille") is float or e.get("taille") is int):
			return "station_cuite_format"
		var nom: String = e["nom"]
		var taille: int = int(e["taille"])
		if not nom.is_valid_filename() or nom == TEMOIN or noms.has(nom) or taille < 0 or taille > reste:
			return "station_cuite_format"
		reste -= taille
		var contenu: PackedByteArray = f.get_buffer(taille)
		var h: HashingContext = HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(contenu)
		if contenu.size() != taille or h.finish().hex_encode() != String(e["sha256"]):
			return "empreinte"
		var g: FileAccess = FileAccess.open(dossier.path_join(nom), FileAccess.WRITE)
		if g == null or (taille > 0 and not g.store_buffer(contenu)):
			return "es"
		g.close()
		noms.append(nom)
		if taille <= MEMOIRE_MAX:
			fichiers[nom] = contenu
	if reste != 0:
		return "station_cuite_format"
	if not fichiers.has("domaine.json"):
		return "donnees_moteur"
	# (avant de lire le choix : il est gardé par station)
	var id_v: String = String((sommaire as Dictionary).get("station", "")).to_lower()
	DonneesStation.id_station = id_v if RegEx.create_from_string("^[a-z0-9-]{1,48}$").search(id_v) != null else ""
	VersionsRemontees.station = DonneesStation.id_station
	# (salons du jeu à plusieurs, liés à la station : la page web ne la disait pas, et ne voyait pas ceux du PC ; 31/12/2026)
	ReseauClient.station_jeu = DonneesStation.id_station
	_versions_cuites((sommaire as Dictionary).get("versions"), fichiers, noms, dossier)
	DonneesStation.vider()
	if not DonneesStation.charger_texte((fichiers["domaine.json"] as PackedByteArray).get_string_from_utf8(), "station cuite"):
		return "donnees_moteur"
	# (identifiant et nom affiché, pour les panneaux de piste ; une station cuite avant le nom : son identifiant)
	var id_c: String = String((sommaire as Dictionary).get("station", "")).to_lower()
	DonneesStation.id_station = id_c if RegEx.create_from_string("^[a-z0-9-]{1,48}$").search(id_c) != null else ""
	var nom_c: Variant = (sommaire as Dictionary).get("nom", "")
	DonneesStation.nom_station = (nom_c as String).left(80) if nom_c is String else ""
	ReliefDonnees.prendre()
	ReliefLointainDonnees.prendre()
	ReliefFin.caler()
	for requis in ENTREES_3D:
		if not noms.has(requis):
			manques_3d.append(requis)
	DonneesStation.dossier_pose = dossier
	DonneesStation.noms_poses = noms
	DonneesStation.fichiers = fichiers
	_verdict = {"ok": true, "station": String((sommaire as Dictionary).get("station", "")), "cuite": true,
			"signe": bool((sommaire as Dictionary).get("signe", false)), "lignes": int((sommaire as Dictionary).get("lignes", 0)),
			"moteur_3d": manques_3d.is_empty()}
	return ""


## Lignes d'une station déduite que le moteur 3D sait dessiner sans réglage propre au lieu, et celles qu'il laisse
## (« clé : raison »).
var lignes_deduites: int = 0
var lignes_laissees: PackedStringArray = PackedStringArray()
## Marge de relief lointain autour du relief d'une station déduite (m) et sa maille (m).
const MARGE_LOINTAIN: float = 8000.0
const PAS_LOINTAIN: float = 200.0
## Avec un relief lointain relevé (outils/relief_lointain.py, 30 km autour) : jusqu'à son bord, maille 250 m.
const MARGE_LOINTAIN_RELEVE: float = 30000.0
const PAS_LOINTAIN_RELEVE: float = 250.0
## Relief lointain relevé « net » (outils/relief_lointain.py --net : « pas_moteur » dans son .json) : l'anneau prend
## ce pas, borné ici, et va jusqu'au bord du relevé ; avec « photo », sa photo aérienne remplace la teinte.
const PAS_LOINTAIN_NET_MIN: float = 50.0
const COTE_LOINTAIN_NET_MAX: float = 160000.0
## Durée de la déduction des données 3D (ms) et anneau net retenu ({n, pas, photo}) : rendus dans le verdict.
var deduction_ms: int = 0
var lointain_net: Dictionary = {}


## Modèle du moteur pour une famille du cœur ("" : pas dessinée sans réglages propres au lieu — téléphérique, 3S,
## funiculaire, funitel… demandent une loi de marche, des câbles porteurs, une voie).
const ANNEE_CABINES_RECENTES: int = 1992    # ESTIMÉ (voir _modele)
const ANNEE_DIAMOND: int = 2003             # POMA, page « The Diamond cabin »
## Places d'une caisse de télécabine dessinée (VehiculeRemontee.echelle_places).
const PLACES_TC_MINI: int = 4
const PLACES_TC_MAXI: int = 16


## Ligne à cabines « œuf » du modèle acheté (mêmes conditions que LigneRemontee._ajouter_vehicule), modèle présent.
static func _oeuf(f: Dictionary) -> bool:
	if not Modeles3D.existe("telecabine_oeuf"):
		return false
	return String(f.get("cle", "")) in VehiculeRemontee.OEUF_LIGNES or (int(f.get("annee", 0)) < 1980 and int(f.get("places", 0)) <= 4
		and String(f.get("constructeur", "")).to_lower().contains("poma"))


static func _modele(famille: String, places: int, constructeur: String = "", annee: int = 0) -> String:
	match famille:
		"telesiege_debrayable":
			# (4 places Leitner : siège d'après le modèle 3D du siège Leitner, VehiculeRemontee._siege_glb)
			if places == 4 and constructeur.to_lower().contains("leitner"):
				return "siege_leitner_4"
			return "siege_doppelmayr_e98_8" if places >= 8 else ("siege_doppelmayr_e98_6" if places >= 5 else "siege_doppelmayr_e98_4")
		"telesiege_fixe":
			return "siege_fixe_2" if places <= 2 else ("siege_fixe_3" if places <= 3 else "siege_fixe_4")
		"telecabine":
			# (retour d'utilisateur du 15/12/2026 : « les cabines Poma, c'est pas le même design », « leur capacité
			# n'est pas toujours la même ») : formes propres aux stations de la porte (Tignes garde les siennes), caisse
			# à la taille des places de la fiche (réglage places_cabine). Seuils ESTIMÉS :
			# - petite cabine ancienne (4-6 places, toutes marques) avant 1992 : les Symphony de Sigma arrivent au
			#   début des années 1990 (date d'apparition ESTIMÉE, pas de source datée trouvée) ;
			# - Poma : Sigma Diamond à partir de 2003 (POMA : « plus de 13 000 cabines Diamond depuis 2003 »),
			#   Symphony avant ;
			# - Doppelmayr, Garaventa, Leitner et les autres : CWA Omega (Leitner pose aussi des Diamond et des
			#   cabines Sigma : rien de plus fin dans les relevés pour les distinguer).
			if annee > 0 and annee < ANNEE_CABINES_RECENTES and places > 0 and places <= 6:
				return "cabine_ancienne"
			if constructeur.to_lower().find("poma") >= 0:
				return "cabine_sigma_diamond" if annee >= ANNEE_DIAMOND else "cabine_sigma_symphony"
			return "cabine_omega4"
		"trois_s":
			return "cabine_3s"
		"funitel":
			return "cabine_funitel"
		"telepherique":
			return "cabine_tph"
		"teleski":
			return "perche_tbar" if places >= 2 else "perche_debrayable"
	return ""


## Réglage des porteurs d'un téléphérique va-et-vient déduit : {clé → {tension (N), marge (m), releves (m), manque (m)}}.
var portees_tph: Dictionary = {}
const TENSION_TPH_MINI: float = 1100000.0
const TENSION_TPH_MAXI: float = 3000000.0
const GARDE_TPH: float = 18.0               # du porteur au sol sous la cabine chargée, loin des gares (m)
const GARDE_NACELLE: float = 6.0            # ligne de service (nacelle) : ESTIMÉ
const PRES_GARE_TPH: float = 150.0          # la garde croît de 0 à GARDE_TPH sur cette distance depuis chaque gare
const H_PYLONE_TPH_MAXI: float = 95.0


## Tension la plus faible qui tient la cabine chargée à `garde` m du sol sur chaque portée (corde entre appuis moins
## la flèche du câble et de la charge ponctuelle), et le plus grand manque là où la corde elle-même passe trop bas.
static func _tension_requise(profil: Array, appuis: Array, masse_kg: float, poids_lin: float, garde_loin: float = GARDE_TPH) -> Vector2:
	var L: float = float(profil[profil.size() - 1][0])
	var requis: float = 0.0
	var manque: float = 0.0
	var k: int = 0
	for i in range(appuis.size() - 1):
		var a: Vector2 = appuis[i]
		var b: Vector2 = appuis[i + 1]
		var l: float = b.x - a.x
		if l < 20.0:
			continue
		var x: float = a.x + 5.0
		while x < b.x - 5.0:
			while k < profil.size() - 2 and float(profil[k + 1][0]) < x:
				k += 1
			var t: float = clampf((x - float(profil[k][0])) / maxf(float(profil[k + 1][0]) - float(profil[k][0]), 0.001), 0.0, 1.0)
			var sol: float = lerpf(float(profil[k][1]), float(profil[k + 1][1]), t)
			var garde: float = garde_loin * minf(1.0, minf(x, L - x) / PRES_GARE_TPH)
			var marge: float = a.y + (b.y - a.y) * (x - a.x) / l - sol - garde
			var u: float = x - a.x
			if marge <= 1.0:
				manque = maxf(manque, 1.0 - marge)
			else:
				requis = maxf(requis, (poids_lin * u * (l - u) * 0.5 + masse_kg * 9.81 * u * (l - u) / l) / marge)
			x += 10.0
	return Vector2(requis, manque)


## Porteurs d'un va-et-vient déduit : tension réglée pour que la cabine ne touche pas le sol, pylônes relevés (par
## pas de 5 m) quand la tension ne suffit pas. Rend {tension, pylones} ; note le résultat dans `portees_tph`.
func _regler_tph(cle: String, profil: Array, pylones: Array, places: int) -> Dictionary:
	var h_gare: float = VehiculeRemontee.hauteur_cable_gare("cabine_tph")
	var L: float = float(profil[profil.size() - 1][0])
	var masse: float = 4500.0 + 80.0 * float(places)
	var garde_loin: float = GARDE_TPH
	if places > 0 and places <= 6:
		# nacelle de service (Telepherique.places_cabine() <= 6) : courte suspente, portiques bas — garde réduite à la
		# nacelle (3,6 m de suspente + 2,4 m sous son plancher) et masse d'une nacelle (ESTIMÉES)
		h_gare = VehiculeRemontee.H_CABLE_NACELLE
		masse = 600.0 + 80.0 * float(places)
		garde_loin = GARDE_NACELLE
	var poids_lin: float = 2.0 * 0.0056 * 50.0 * 50.0 * 9.81
	var sols: Array = []
	for p in pylones:
		var d: float = float(p["d"])
		var y: float = float(profil[profil.size() - 1][1])
		for k in range(profil.size() - 1):
			if float(profil[k + 1][0]) >= d:
				y = lerpf(float(profil[k][1]), float(profil[k + 1][1]),
					clampf((d - float(profil[k][0])) / maxf(float(profil[k + 1][0]) - float(profil[k][0]), 0.001), 0.0, 1.0))
				break
		sols.append(y)
	var releves: float = 0.0
	var res: Vector2 = Vector2.ZERO
	for tour in range(18):
		var appuis: Array = [Vector2(0.0, float(profil[0][1]) + h_gare)]
		for k in range(pylones.size()):
			appuis.append(Vector2(float(pylones[k]["d"]), float(sols[k]) + float(pylones[k]["h"])))
		appuis.append(Vector2(L, float(profil[profil.size() - 1][1]) + h_gare))
		res = _tension_requise(profil, appuis, masse, poids_lin, garde_loin)
		if (res.y <= 0.0 and res.x <= TENSION_TPH_MAXI) or pylones.is_empty():
			break
		var monte: bool = false
		for p in pylones:
			if float(p["h"]) + 5.0 <= H_PYLONE_TPH_MAXI:
				p["h"] = float(p["h"]) + 5.0
				monte = true
		if not monte:
			break
		releves += 5.0
	var tension: float = clampf(res.x, TENSION_TPH_MINI, TENSION_TPH_MAXI)
	portees_tph[cle] = {"tension": tension, "requise": res.x, "manque": res.y, "releves": releves, "pylones": pylones.size()}
	return {"tension": tension, "pylones": pylones}


## Livrées des cabines d'une station (annexe `livrees.json`, écrite par outils/completer_station.py d'après photos) :
## {"cabines": {clé de ligne: "#caisse#liseré#toit"}}, couleurs en hexadécimal, les deux dernières facultatives ;
## suivies de « /ronde » pour une cabine ronde qui tourne sur elle-même pendant le trajet, de « /bas » pour un liseré
## en bas de caisse au lieu du haut.
## Rend la table des teintes ; une entrée mal formée est écartée.
## (à partir de « diamant » : cabines de funitel, CabineFunitel.FORMES)
const FORME_LIVREE: String = "^#[0-9a-fA-F]{6}(#[0-9a-fA-F]{6}){0,3}(/ronde|/trapeze|/bas|/lames|/rivetee|/courte|/diamant|/bandeau|/galbee|/bulle|/bulle_haute|/anguleux|/dmc|/arcs70)?$"


static func _livrees(brut: PackedByteArray) -> Dictionary:
	var out: Dictionary = {}
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get("cabines") is Dictionary):
		return out
	var forme: RegEx = RegEx.create_from_string(FORME_LIVREE)
	for cle in (lu["cabines"] as Dictionary):
		var v: Variant = lu["cabines"][cle]
		if out.size() < 256 and cle is String and (cle as String).length() <= 80 and v is String and forme.search(v) != null:
			out[cle] = v
	return out


## Câbles des téléphériques (même annexe, clé « cables ») : {clé: {"porteurs": 1 ou 2, "cavaliers": vrai ou faux, "voie": m}}.
## Gares décalées sur leur axe (moteur/gares.json : « avances_aval », « reculs_amont » → {clé: mètres}) ; valeurs
## hors de 0 à 80 m écartées (recul amont négatif, jusqu'à −24 m : la ligne finit plus loin, nez de la gare rentré dans sa halle).
static func _gares_decalees(brut: PackedByteArray) -> Dictionary:
	var sortie: Dictionary = {}
	if brut.is_empty() or brut.size() > 65536:
		return sortie
	var j: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not j is Dictionary:
		return sortie
	for sorte in [["avances_aval", "AVANCES_AVAL"], ["reculs_amont", "RECULS_AMONT"]]:
		var t: Variant = (j as Dictionary).get(sorte[0], {})
		if not t is Dictionary:
			continue
		var propre: Dictionary = {}
		for cle in t:
			if cle is String and _nombre_dans(t[cle], -24.0 if sorte[0] == "reculs_amont" else 0.001, 80.0):
				propre[cle] = float(t[cle])
		if not propre.is_empty():
			sortie[sorte[1]] = propre
	return sortie


## Paliers communs de gares voisines (moteur/gares.json : « paliers ») au format de la table PALIERS ; une entrée
## mal formée est écartée (le schéma de DonneesStation revérifie tout).
static func _paliers(brut: PackedByteArray) -> Array:
	var sortie: Array = []
	if brut.is_empty() or brut.size() > 65536:
		return sortie
	var j: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (j is Dictionary and (j as Dictionary).get("paliers") is Array):
		return sortie
	for pl in j["paliers"]:
		if not (pl is Array and (pl as Array).size() == 4 and pl[0] is Array and _nombre_dans(pl[1], -500.0, 9000.0)
				and _nombre_dans(pl[2], 0.0, 50.0) and _nombre_dans(pl[3], 0.0, 200.0)):
			continue
		var gs: Array = []
		for g in pl[0]:
			if g is Array and (g as Array).size() == 4 and g[0] is String and g[1] is bool and _nombre_dans(g[2], 0.0, 200.0) \
					and g[3] is bool:
				gs.append([g[0], g[1], float(g[2]), g[3]])
		if gs.size() == (pl[0] as Array).size():
			sortie.append([gs, float(pl[1]), float(pl[2]), float(pl[3])])
	return sortie


## Couloirs sous le câble (moteur/gares.json : « couloirs_cable ») au format de la table COULOIRS_CABLE : [clé, aval ?,
## longueur, pente, profondeur] ; une entrée hors bornes est ignorée.
static func _couloirs_cable(brut: PackedByteArray) -> Array:
	var sortie: Array = []
	if brut.is_empty() or brut.size() > 65536:
		return sortie
	var j: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (j is Dictionary and (j as Dictionary).get("couloirs_cable") is Array):
		return sortie
	for c in j["couloirs_cable"]:
		if c is Array and (c as Array).size() == 5 and c[0] is String and c[1] is bool and _nombre_dans(c[2], 5.0, 200.0) \
				and _nombre_dans(c[3], -2.0, 2.0) and _nombre_dans(c[4], 0.0, 30.0):
			sortie.append([c[0], c[1], float(c[2]), float(c[3]), float(c[4])])
	return sortie


## Croisements de deux lignes (moteur/gares.json « croisements », imposés, ou « croisements_candidats », pylône posé
## si les câbles sont trop près, outils/completer_station.py) au format des tables CROISEMENTS / CROISEMENTS_CANDIDATS :
## [clé du dessus, clé du dessous] ; une paire mal formée ou une ligne croisée deux fois avec elle-même est ignorée.
static func _croisements(brut: PackedByteArray, cle: String = "croisements") -> Array:
	var out: Array = []
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get(cle) is Array):
		return out
	for c in lu[cle]:
		if c is Array and (c as Array).size() == 2 and c[0] is String and c[1] is String and c[0] != c[1] \
				and (c[0] as String).length() <= 80 and (c[1] as String).length() <= 80 and out.size() < 256:
			out.append([String(c[0]), String(c[1])])
	return out


## Hauteurs bornées des pylônes voisins d'un croisement sans pylône à deux étages (moteur/gares.json
## « hauteurs_croisement », outils/completer_station.py : [[clé, rang, h_min, h_max]]) au format de la table
## HAUTEURS_CROISEMENT : clé → {rang: [h_min, h_max]} ; une entrée mal formée est ignorée.
static func _hauteurs_croisement(brut: PackedByteArray) -> Dictionary:
	var out: Dictionary = {}
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get("hauteurs_croisement") is Array):
		return out
	for h in lu["hauteurs_croisement"]:
		if h is Array and (h as Array).size() == 4 and h[0] is String and (h[0] as String).length() <= 80 \
				and _nombre_dans(h[1], 0.0, 999.0) and _nombre_dans(h[2], 0.0, 120.0) and _nombre_dans(h[3], 0.0, 120.0) \
				and float(h[2]) < float(h[3]) and out.size() < 256:
			if not out.has(h[0]):
				out[h[0]] = {}
			out[h[0]][int(h[1])] = [float(h[2]), float(h[3])]
	return out


## Gares accrochées au versant (moteur/gares.json, outils/completer_station.py) : « clé:aval » ou « clé:amont ».
static func _gares_accrochees(brut: PackedByteArray) -> Array:
	var out: Array = []
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get("accrochees") is Array):
		return out
	for g in lu["accrochees"]:
		if g is Array and (g as Array).size() == 2 and g[0] is String and String(g[1]) in ["aval", "amont"]:
			out.append("%s:%s" % [g[0], g[1]])
	return out


## Lignes à plusieurs tronçons (moteur/gares.json « jumelages », outils/completer_station.py) : [bas, haut, "continu"],
## suivi de "arret" quand la paire est aussi dans « arrets » (gare intermédiaire où les cabines s'arrêtent vraiment :
## on y descend et on y monte, Jardin Alpin), ou de "angle" quand elle est dans « angles » (gare d'angle : le câble
## tourne, ni montée ni descente, les véhicules débrayés passent sans s'arrêter : Grand Paradis).
static func _jumelages(brut: PackedByteArray) -> Array:
	var out: Array = []
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get("jumelages") is Array):
		return out
	var sortes: Dictionary = {}
	for sorte in [["arrets", "arret"], ["angles", "angle"]]:
		if (lu as Dictionary).get(sorte[0]) is Array:
			for a in lu[sorte[0]]:
				if a is Array and (a as Array).size() == 2 and a[0] is String and a[1] is String:
					sortes["%s|%s" % [a[0], a[1]]] = sorte[1]
	for j in lu["jumelages"]:
		if j is Array and (j as Array).size() == 3 and j[0] is String and j[1] is String and String(j[2]) == "continu":
			var e: Array = [String(j[0]), String(j[1]), "continu"]
			if sortes.has("%s|%s" % [j[0], j[1]]):
				e.append(sortes["%s|%s" % [j[0], j[1]]])
			out.append(e)
	return out


static func _cables(brut: PackedByteArray) -> Dictionary:
	var out: Dictionary = {}
	if brut.is_empty() or brut.size() > 65536:
		return out
	var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
	if not (lu is Dictionary and (lu as Dictionary).get("cables") is Dictionary):
		return out
	for cle in (lu["cables"] as Dictionary):
		var v: Variant = lu["cables"][cle]
		if out.size() >= 256 or not (cle is String) or (cle as String).length() > 80 or not (v is Dictionary):
			continue
		var e: Dictionary = {}
		var np: Variant = (v as Dictionary).get("porteurs")
		if (np is float or np is int) and (int(np) == 1 or int(np) == 2):
			e["porteurs"] = int(np)
		var nt: Variant = (v as Dictionary).get("tracteurs")            # (câbles tracteurs par voie)
		if (nt is float or nt is int) and (int(nt) == 1 or int(nt) == 2):
			e["tracteurs"] = int(nt)
		var vo: Variant = (v as Dictionary).get("voie")                 # (écart des deux voies, m)
		if (vo is float or vo is int) and float(vo) >= 3.0 and float(vo) <= 40.0:
			e["voie_porteurs"] = float(vo)
		# (monocâble : masse d'un véhicule vide, pince comprise (kg), tension d'un brin (N), et pylônes au plus bas —
		# LigneRemonteeTrace.masse_vehicule, tension_h, pylones_bas)
		if _nombre_dans((v as Dictionary).get("masse_vehicule"), 20.0, 5000.0):
			e["masse_vehicule"] = float(v["masse_vehicule"])
		if _nombre_dans((v as Dictionary).get("tension_cable"), 20000.0, 1500000.0):
			e["tension_cable"] = float(v["tension_cable"])
		if (v as Dictionary).get("pylones_bas") is bool:
			e["pylones_bas"] = v["pylones_bas"]
		# (pourquoi un pylône de la ligne est à la hauteur maximale de son type : banc_audit_pylones --strict)
		if (v as Dictionary).get("raison_plafond") is String:
			e["raison_plafond"] = String(v["raison_plafond"]).left(300)
		# (voies d'un va-et-vient plus écartées à une gare qu'à l'autre : entraxe à chaque nez, m ; Telepherique.dx_voie)
		for cvo in ["voie_aval", "voie_amont"]:
			if _nombre_dans((v as Dictionary).get(cvo), 3.0, 40.0):
				e[cvo] = float(v[cvo])
		# téléphérique à cabine à deux niveaux (CabineDeuxEtages) ; à voie unique, une seule cabine en va-et-vient
		# (Telepherique.voie_unique), ligne voisine à `jumelle_*` m (x signé) qui partage le quai du milieu ; porteurs
		# (diamètre en mm, tension horizontale d'une voie en N) donnés par la fiche de l'appareil
		if (v as Dictionary).get("cabine") is String and String(v["cabine"]) in ["deux_etages"]:
			e["cabine"] = String(v["cabine"])
		# plusieurs versions d'une remontée au même endroit, une seule posée (VersionsRemontees)
		var ve: Variant = (v as Dictionary).get("version")
		if ve is Dictionary and (ve as Dictionary).get("groupe") is String and (ve as Dictionary).get("nom") is String \
				and String(ve["groupe"]).length() in range(1, 41) and String(ve["nom"]).length() in range(1, 61):
			e["version"] = {"groupe": String(ve["groupe"]), "nom": String(ve["nom"]), "defaut": ve.get("defaut") is bool and ve["defaut"]}
			for k_ve in ["nom_en", "sans", "sans_en"]:
				if (ve as Dictionary).get(k_ve) is String and String(ve[k_ve]).length() in range(1, 61):
					e["version"][k_ve] = String(ve[k_ve])
		if (v as Dictionary).get("voie_unique") is bool:
			e["voie_unique"] = v["voie_unique"]
		for k_j in ["jumelle_aval", "jumelle_amont"]:
			if _nombre_dans((v as Dictionary).get(k_j), -40.0, 40.0):
				e[k_j] = float(v[k_j])
		if _nombre_dans((v as Dictionary).get("diametre_porteur"), 20.0, 100.0):
			e["diametre_porteur"] = float(v["diametre_porteur"])
		if _nombre_dans((v as Dictionary).get("tension_h"), 1.0e5, 1.0e7):
			e["tension_h"] = float(v["tension_h"])
		# porteurs ancrés aux deux bouts, sans contrepoids (Telepherique.porteurs_ancres) : tension_h est alors celle à vide
		if (v as Dictionary).get("porteurs_ancres") is bool:
			e["porteurs_ancres"] = v["porteurs_ancres"]
		if _nombre_dans((v as Dictionary).get("masse_porteur"), 2.0, 80.0):
			e["masse_porteur"] = float(v["masse_porteur"])
		if (v as Dictionary).get("chariot") is String and String(v["chariot"]) in ["rouge", "gris"]:
			e["chariot"] = String(v["chariot"]) if String(v["chariot"]) == "rouge" else ""
		if (v as Dictionary).get("cavaliers") is bool:
			e["cavaliers"] = v["cavaliers"]
		if (v as Dictionary).get("gare_batie") is String and String(v["gare_batie"]) in ["amont", "aval", "les_deux"]:
			e["gare_batie"] = String(v["gare_batie"])
		# allure des gares d'un 3S (Habillage3S) : liste fermée ; sans réglage, chalet en bas, volume sombre en haut
		if (v as Dictionary).get("style_gare") is String and String(v["style_gare"]) in Habillage3S.STYLES:
			e["style_gare"] = String(v["style_gare"])
		# bout du tracteur d'un va-et-vient derrière le quai : hauteur (m, depuis le quai) où il file après sa poulie de
		# renvoi — au-dessus du câble, il monte vers une machinerie à l'étage (sans réglage : il plonge sous le quai)
		for cr in ["renvoi_tracteur_aval", "renvoi_tracteur_amont"]:
			if _nombre_dans((v as Dictionary).get(cr), -30.0, 60.0):
				e[cr] = float(v[cr])
		# gare dont l'édifice porte quais, fosses, garde-corps et collisions (Telepherique.quai_bati) : liste fermée ; bouts
		# des câbles derrière la cabine à quai (_points_fond) : [recul], puis [recul, hauteur sur le quai(, écart vers l'axe)]
		if (v as Dictionary).get("quai_bati") is String and String(v["quai_bati"]) in ["amont", "aval", "les_deux"]:
			e["quai_bati"] = String(v["quai_bati"])
		# téléski débrayable : gare motrice à mât unique, poulie de retour flottante, pylônes (rangs) qui ne portent pas le
		# brin descendant
		if (v as Dictionary).get("gare_tkd") is String and String(v["gare_tkd"]) in GareMatTeleski.STYLES:
			e["gare_tkd"] = String(v["gare_tkd"])
		if (v as Dictionary).get("poulie_flottante") is bool:
			e["poulie_flottante"] = v["poulie_flottante"]
		var rs: Variant = (v as Dictionary).get("retour_sans")
		if rs is Array and (rs as Array).size() <= 40 and (rs as Array).all(func(x_s: Variant) -> bool: return _nombre_dans(x_s, 0.0, 99.0) and float(x_s) == floorf(float(x_s))):
			e["retour_sans"] = (rs as Array).map(func(x_s: Variant) -> int: return int(x_s))
		# guides d'entrée d'un va-et-vient (GuidesGare) : allure et matières dans des listes fermées, cotes bornées
		for paire in [["guide_aval", "guide_aval_cotes"], ["guide_amont", "guide_amont_cotes"]]:
			var cg: String = paire[0]
			if (v as Dictionary).get(cg) is String and String(v[cg]) in GuidesGare.STYLES:
				e[cg] = String(v[cg])
			var lc: Variant = (v as Dictionary).get(paire[1])
			if lc is Array and (lc as Array).size() == 5 and _nombre_dans(lc[0], -12.0, 12.0) and _nombre_dans(lc[1], 0.8, 12.0) \
					and _nombre_dans(lc[2], 0.0, 3.0) and _nombre_dans(lc[3], 0.2, 4.0) and _nombre_dans(lc[4], -2.0, 3.0):
				e[String(paire[1])] = (lc as Array).map(func(x_g: Variant) -> float: return float(x_g))
		for cm in ["guide_matiere", "guide_acier"]:
			if (v as Dictionary).get(cm) is String and String(v[cm]) in GuidesGare.MATIERES:
				e[cm] = String(v[cm])
		for cf in ["fond_porteur_aval", "fond_porteur_amont", "fond_tracteur_aval", "fond_tracteur_amont"]:
			var lf: Variant = (v as Dictionary).get(cf)
			if not (lf is Array) or (lf as Array).is_empty() or (lf as Array).size() > 32:
				continue
			var pts_f: Array = []
			for q in lf:
				if not (q is Array) or (q as Array).size() < 1 or (q as Array).size() > 3 or not _nombre_dans(q[0], 2.5, 60.0):
					break
				if ((q as Array).size() > 1) != (not pts_f.is_empty()):
					break
				if (q as Array).size() > 1 and not _nombre_dans(q[1], -40.0, 40.0) or (q as Array).size() > 2 and not _nombre_dans(q[2], -10.0, 10.0):
					break
				pts_f.append((q as Array).map(func(x_f: Variant) -> float: return float(x_f)))
			if pts_f.size() == (lf as Array).size():
				e[cf] = pts_f
		# poulie motrice du tracteur d'un va-et-vient : en gare amont (défaut) ou en gare aval (faux) — longueur de
		# câble élastique entre la motrice et chaque cabine
		if (v as Dictionary).get("motrice_amont") is bool:
			e["motrice_amont"] = v["motrice_amont"]
		# poulie motrice portée par le chariot de tension, arbre vertical à cardans (outils/completer_station.py) : liste fermée
		if (v as Dictionary).get("entrainement") is String and String(v["entrainement"]) in ["cardan_aval", "cardan_amont"]:
			e["entrainement"] = String(v["entrainement"])
		# téléphérique qui entre en gare à la pente de son câble, sans sabot cintré ni quai à plat (gare en porte-à-faux
		# au-dessus du vide : Aiguille du Midi, retour d'utilisateur du 11/12/2026)
		if (v as Dictionary).get("arrivee_pente") is String and String(v["arrivee_pente"]) in ["amont", "aval", "les_deux"]:
			e["arrivee_pente"] = String(v["arrivee_pente"])
		# garde-corps ajoutés là où l'on tomberait : [0 aval / 1 amont, x, d, x, d, hauteur du sol sur le quai]
		var gcs: Variant = (v as Dictionary).get("garde_corps")
		if gcs is Array and (gcs as Array).size() <= 40 and (gcs as Array).all(func(g_c: Variant) -> bool: return g_c is Array and (g_c as Array).size() == 6 \
				and _nombre_dans(g_c[0], 0.0, 1.0) and range(1, 5).all(func(k_g: int) -> bool: return _nombre_dans(g_c[k_g], -60.0, 60.0)) and _nombre_dans(g_c[5], -12.0, 12.0)):
			e["garde_corps"] = (gcs as Array).map(func(g_c: Variant) -> Array: return (g_c as Array).map(func(x_g: Variant) -> float: return float(x_g)))
		# quai amont sans garde-corps du côté d'une gare voisine de plain-pied (gauche ou droite en montant) : liste fermée
		if (v as Dictionary).get("quai_ouvert_amont") is String and String(v["quai_ouvert_amont"]) in ["gauche", "droite"]:
			e["quai_ouvert_amont"] = String(v["quai_ouvert_amont"])
		# altitude du quai de la gare amont, quand une gare bâtie par un édifice est plus haut (ou plus bas) que le relief
		# affiché au bout de la ligne (Aiguille du Midi : le relief à 25 m y est 40 m sous la gare, le relief au mètre
		# sur le toit de la halle ; banc_porte_a_faux du 12/12/2026) — le profil de la ligne y prend cette altitude
		var qa: Variant = (v as Dictionary).get("quai_amont")
		if (qa is float or qa is int) and float(qa) > -500.0 and float(qa) < 9000.0:
			e["quai_amont"] = float(qa)
		# de même à l'aval : quai à l'étage d'une gare bâtie par un édifice, au-dessus du terrain (le profil de la ligne
		# y part de cette altitude)
		var qv: Variant = (v as Dictionary).get("quai_aval")
		if (qv is float or qv is int) and float(qv) > -500.0 and float(qv) < 9000.0:
			e["quai_aval"] = float(qv)
		# gare d'angle portée au-dessus du terrain, sans quai ni remblai (GareHaute) : liste fermée
		if (v as Dictionary).get("gare_haute") is String and String(v["gare_haute"]) in ["amont", "aval", "les_deux"]:
			e["gare_haute"] = String(v["gare_haute"])
		# prises de son propres à l'appareil (moteur/sounds/remontees/<groupe>_*.wav) : liste fermée
		if (v as Dictionary).get("groupe_son") is String and String(v["groupe_son"]) in ["pano", "p74"]:
			e["groupe_son"] = String(v["groupe_son"])
		# modèle des gares d'un télésiège fixe (GareCarenage._fixe) : liste fermée
		if (v as Dictionary).get("modele_gares") is String and String(v["modele_gares"]) in ["delta_estacade", "delta_amont"]:
			e["modele_gares"] = String(v["modele_gares"])
		# siège d'un télésiège fixe 4 places relevé en photo (LigneRemontee._modele_siege) : liste fermée
		if (v as Dictionary).get("siege") is String and String(v["siege"]) in ["fixe_4b", "fixe_2_cintre"]:
			e["siege"] = String(v["siege"])
		# tapis roulant d'embarquement d'un télésiège fixe (outils/tapis_embarquement.json, TapisTsf)
		if (v as Dictionary).get("tapis_embarquement") is bool:
			e["tapis_embarquement"] = v["tapis_embarquement"]
		# télécabine sans arche d'accueil à ses entrées (« arche_accueil » : false) : table SANS_ARCHE_ACCUEIL
		if (v as Dictionary).get("arche_accueil") is bool:
			e["arche_accueil"] = v["arche_accueil"]
		# rangement des véhicules à la fermeture (outils/rangement_vehicules.py, rangement_ligne.gd) : table RANGEMENT
		var rg: Dictionary = _rangement((v as Dictionary).get("rangement"))
		if not rg.is_empty():
			e["rangement"] = rg
		# télésiège fixe à un seul câble par-dessus une crête (outils/cretes_remontees.py, TelesiegeCrete) : sommet, m depuis
		# la gare aval ; gare motrice et tension sur un même chariot (GareAlpha)
		if _nombre_dans((v as Dictionary).get("crete"), 30.0, 5000.0):
			e["crete"] = float(v["crete"])
		if (v as Dictionary).get("gare_alpha") is String and String(v["gare_alpha"]) in ["aval", "amont"]:
			e["gare_alpha"] = String(v["gare_alpha"])
		# supports d'un téléphérique : portiques bas à deux poteaux (ligne de service de l'Aiguille du Midi) : liste fermée
		if (v as Dictionary).get("pylones") is String and String(v["pylones"]) in ["portiques"]:
			e["pylones"] = String(v["pylones"])
		# véhicule d'une télécabine imposé (retour d'essai du 16/12/2026 : les cabines d'avant pour Planpraz) : liste fermée
		if (v as Dictionary).get("vehicule") is String and String(v["vehicule"]) in ["cabine_omega4", "cabine_sigma_diamond", "perche_enrouleur", "perche_tbar", "perche_debrayable", "cabine_funi"]:
			e["vehicule"] = String(v["vehicule"])
		# funiculaire à la rame du Funival (FuniSouterrain) : tout souterrain, rails sous le relief aux deux bouts (m),
		# forme du profil [[d, pente]…], galerie amont (+1 à droite, −1 à gauche, 0 dans l'axe), livrée, écartement (m)
		if (v as Dictionary).get("souterrain") is bool:
			e["souterrain"] = v["souterrain"]
		for k_p in ["profondeur_aval", "profondeur_amont"]:
			if _nombre_dans((v as Dictionary).get(k_p), 0.0, 80.0):
				e[k_p] = float(v[k_p])
		if _nombre_dans((v as Dictionary).get("sortie_amont"), -1.0, 1.0):
			e["sortie_amont"] = float(v["sortie_amont"])
		if _nombre_dans((v as Dictionary).get("ecartement"), 0.6, 1.6):
			e["ecartement"] = float(v["ecartement"])
		if (v as Dictionary).get("livree") is String and String(v["livree"]) in ["facettes"]:
			e["livree"] = String(v["livree"])
		# salle des machines du funiculaire souterrain (gare qui porte l'entraînement) : liste fermée
		if (v as Dictionary).get("machinerie") is String and String(v["machinerie"]) in ["amont"]:
			e["machinerie"] = String(v["machinerie"])
		var pf: Variant = (v as Dictionary).get("pentes")
		if pf is Array and (pf as Array).size() >= 2 and (pf as Array).size() <= 64:
			var np_f: Array = []
			for q in pf:
				if q is Array and (q as Array).size() == 2 and _nombre_dans(q[0], 0.0, 20000.0) and _nombre_dans(q[1], 0.05, 0.7):
					np_f.append([float(q[0]), float(q[1])])
			if np_f.size() == (pf as Array).size():
				e["pentes"] = np_f
		# funiculaire à l'air libre sur tracé courbe (FuniAirLibre) : tracé en plan [[est, sud]…] (m depuis la gare aval),
		# évitement [début, fin] et arrêts [[distance, côté du quai, nom]…] (m en plan le long de la voie), entraxe des
		# voies de l'évitement, masse d'une rame à vide (kg), câbles (mm, N)
		if (v as Dictionary).get("air_libre") is bool:
			e["air_libre"] = v["air_libre"]
		if (v as Dictionary).get("arrets_a_la_demande") is bool:
			e["arrets_a_la_demande"] = v["arrets_a_la_demande"]
		# funiculaire ancien (FuniHistorique) : voitures de bois, gares et salle des machines d'époque ; ponts de pierre
		# au-dessus de la voie (m en plan le long de la voie)
		if (v as Dictionary).get("historique") is bool:
			e["historique"] = v["historique"]
		var po_f: Variant = (v as Dictionary).get("ponts")
		if po_f is Array and (po_f as Array).size() <= 8:
			var npo_f: Array = []
			for q in po_f:
				if _nombre_dans(q, 0.0, 20000.0):
					npo_f.append(float(q))
			if npo_f.size() == (po_f as Array).size():
				e["ponts"] = npo_f
		var tr_f: Variant = (v as Dictionary).get("trace")
		if tr_f is Array and (tr_f as Array).size() >= 2 and (tr_f as Array).size() <= 400:
			var nt_f: Array = []
			for q in tr_f:
				if q is Array and (q as Array).size() == 2 and _nombre_dans(q[0], -20000.0, 20000.0) and _nombre_dans(q[1], -20000.0, 20000.0):
					nt_f.append([float(q[0]), float(q[1])])
			if nt_f.size() == (tr_f as Array).size():
				e["trace"] = nt_f
		var ev_f: Variant = (v as Dictionary).get("evitement")
		if ev_f is Array and (ev_f as Array).size() == 2 and _nombre_dans(ev_f[0], 0.0, 20000.0) and _nombre_dans(ev_f[1], 0.0, 20000.0) \
				and float(ev_f[1]) > float(ev_f[0]):
			e["evitement"] = [float(ev_f[0]), float(ev_f[1])]
		# profil des rails relevé au laser : [m en plan depuis l'aval, altitude des rails, altitude du sol], abscisses croissantes
		var pr_f: Variant = (v as Dictionary).get("profil_rails")
		if pr_f is Array and (pr_f as Array).size() >= 2 and (pr_f as Array).size() <= 2000:
			var npr_f: Array = []
			for q in pr_f:
				if q is Array and (q as Array).size() == 3 and _nombre_dans(q[0], 0.0, 20000.0) and _nombre_dans(q[1], -500.0, 9000.0) \
						and _nombre_dans(q[2], -500.0, 9000.0) and (npr_f.is_empty() or float(q[0]) > float(npr_f[npr_f.size() - 1][0])):
					npr_f.append([float(q[0]), float(q[1]), float(q[2])])
			if npr_f.size() == (pr_f as Array).size():
				e["profil_rails"] = npr_f
		var ar_f: Variant = (v as Dictionary).get("arrets")
		if ar_f is Array and (ar_f as Array).size() <= 8:
			var na_f: Array = []
			for q in ar_f:
				if q is Array and (q as Array).size() == 3 and _nombre_dans(q[0], 0.0, 20000.0) and _nombre_dans(q[1], -1.0, 1.0) \
						and q[2] is String and (q[2] as String).length() <= 40:
					na_f.append([float(q[0]), float(q[1]), String(q[2])])
			if na_f.size() == (ar_f as Array).size():
				e["arrets"] = na_f
		var bornes_f: Dictionary = {"entraxe": [2.0, 8.0], "masse_rame": [2000.0, 100000.0], "pente_max": [0.05, 0.7],
			"diametre_cable": [10.0, 100.0], "diametre_inferieur": [10.0, 100.0], "ea_retour": [0.0, 1.0e10],
			"vitesse_evitement": [0.0, 15.0], "raccord": [5.0, 80.0], "garde_sol": [0.1, 3.0],
			"cadence": [60.0, 7200.0], "duree_trajet": [10.0, 7200.0]}
		for k_f in bornes_f:
			if _nombre_dans((v as Dictionary).get(k_f), bornes_f[k_f][0], bornes_f[k_f][1]):
				e[k_f] = float(v[k_f])
		# marche pulsée (trains de cabines à pince fixe, arrêts en gare) : {"groupe", "trains", "ecart", "arret", "lent", "acc" (m/s²)}
		var pu: Variant = (v as Dictionary).get("pulse")
		if pu is Dictionary:
			var bornes: Dictionary = {"groupe": [1, 6], "trains": [1, 40], "ecart": [1.5, 40.0], "arret": [0.0, 600.0], "lent": [0.5, 10.0], "acc": [0.1, 1.5], "apres_roue": [0.0, 16.0]}
			var p_ok: Dictionary = {}
			for k in bornes:
				var x: Variant = (pu as Dictionary).get(k)
				if (x is float or x is int) and float(x) >= float(bornes[k][0]) and float(x) <= float(bornes[k][1]):
					p_ok[k] = int(x) if k in ["groupe", "trains"] else float(x)
			# « monocable » : cabines à pinces serrées sur l'unique câble (ni porteur, ni chariot, ni rail en gare), taille de la fiche ;
			# funitel ou monocâble à va-et-vient (FunitelMarche) : deux trains, un par voie ; « lie » : barres entre les cabines d'un train
			for k in ["va_et_vient", "lie", "monocable"]:
				if (pu as Dictionary).get(k) is bool:
					p_ok[k] = pu[k]
			if p_ok.has("trains") and p_ok.has("groupe"):
				e["pulse"] = p_ok
		# livrée du second train d'un va-et-vient, quand les deux n'ont pas la même couleur
		if (v as Dictionary).get("livree_b") is String and RegEx.create_from_string(FORME_LIVREE).search(String(v["livree_b"])) != null:
			e["livree_b"] = String(v["livree_b"])
		# ([[rang du pylône, altitude du câble (m)(, vrai : place mesurée, jamais rapprochée de la gare)]…] publiées)
		var ac: Variant = (v as Dictionary).get("alt_cables")
		if ac is Array and (ac as Array).size() <= 64:
			var alts: Dictionary = {}
			var fixes: Array = []
			for r in ac:
				if r is Array and ((r as Array).size() == 2 or ((r as Array).size() == 3 and r[2] is bool)) \
						and (r[0] is float or r[0] is int) and (r[1] is float or r[1] is int) \
						and int(r[0]) >= 0 and int(r[0]) < 200 and float(r[1]) > -500.0 and float(r[1]) < 9000.0:
					alts[int(r[0])] = float(r[1])
					if (r as Array).size() == 3 and r[2]:
						fixes.append(int(r[0]))
			e["alt_cables"] = alts
			e["pylones_fixes"] = fixes
		# axe coudé : [[lat, lon]…] de CHAQUE pylône, dans l'ordre (Panoramic : pylône de déviation du Gros Rognon, 174 m
		# hors de la droite des deux gares, retour d'utilisateur du 10/12/2026) → décalage latéral « x » des pylônes
		var ap: Variant = (v as Dictionary).get("axe_pylones")
		if ap is Array and (ap as Array).size() >= 1 and (ap as Array).size() <= 64:
			var pts: Array = []
			for q in ap:
				if q is Array and (q as Array).size() == 2 and _nombre_dans(q[0], -90.0, 90.0) and _nombre_dans(q[1], -180.0, 180.0):
					pts.append([float(q[0]), float(q[1])])
			if pts.size() == (ap as Array).size():
				e["axe_pylones"] = pts
		var pb: Variant = (v as Dictionary).get("pylones_batis")          # (rangs des pylônes dessinés par un édifice)
		if pb is Array and (pb as Array).size() <= 64:
			var rangs: Array = []
			for r in pb:
				if (r is float or r is int) and int(r) >= 0 and int(r) < 200:
					rangs.append(int(r))
			e["pylones_batis"] = rangs
		# appui tenu autrement que par un pylône droit (câbles tendus entre deux rochers…), par rang de pylône :
		# « denivele_voies » : hauteur (m) de la voie de gauche au-dessus de celle de droite, vues vers l'amont ;
		# « largeurs_voie » : écart des deux voies (m) à cet appui, raccordé tout droit aux appuis voisins ;
		# « decalages_voies » : la voie de droite porte à tant de mètres plus loin vers l'amont que celle de gauche ;
		# « sabots_batis » : longueur (m) du sabot dessiné par l'édifice, que le câble suit
		for q_a in [["denivele_voies", -8.0, 8.0], ["largeurs_voie", 2.0, 14.0], ["decalages_voies", -12.0, 12.0],
				["sabots_batis", 1.0, 24.0]]:
			var par_rang: Dictionary = _par_rang((v as Dictionary).get(q_a[0]), q_a[1], q_a[2])
			if not par_rang.is_empty():
				e[q_a[0]] = par_rang
		if (v as Dictionary).get("pylones") is String and String(v["pylones"]) in ["sombres", "rivete_1936", "chevalet_1975", "treillis_1976_brun", "treillis_1976_blanc"]:
			e["pylones"] = String(v["pylones"])
		# trains de cabines (« pulse ») : du nez des gares à l'axe de la roue (m)
		if _nombre_dans((v as Dictionary).get("longueur_gare"), 8.0, 24.0):
			e["longueur_gare"] = float(v["longueur_gare"])
		# (quai entre les deux voies : les portes des cabines s'ouvrent vers l'intérieur de la boucle)
		if (v as Dictionary).get("quai_central") is bool:
			e["quai_central"] = v["quai_central"]
		# (va-et-vient : pente du quai de la gare aval, le câble la suit)
		if _nombre_dans((v as Dictionary).get("pente_quai_aval"), 0.0, 0.35):
			e["pente_quai_aval"] = float(v["pente_quai_aval"])
		# (va-et-vient : motrice dans un abri derrière la gare amont, [recul depuis le nez, hauteur, diamètre] en m)
		var m_d: Variant = (v as Dictionary).get("motrice_deportee")
		if m_d is Array and (m_d as Array).size() == 3 and _nombre_dans(m_d[0], 12.0, 90.0) and _nombre_dans(m_d[1], -20.0, 20.0) \
				and _nombre_dans(m_d[2], 0.8, 6.0):
			e["motrice_deportee"] = [float(m_d[0]), float(m_d[1]), float(m_d[2])]
		# (ligne pulsée à câble porteur : roue et charpente du rail dessinées par la gare bâtie)
		if (v as Dictionary).get("machines_baties") is bool:
			e["machines_baties"] = v["machines_baties"]
		# pinces fixes : roues des deux gares, [diamètre aval, entraxe aval, diamètre amont, entraxe amont] (m ; entraxe 0 : une
		# seule roue) ; numéros peints sur les pylônes, de l'aval vers l'amont
		var r_g: Variant = (v as Dictionary).get("roues_gare")
		if r_g is Array and (r_g as Array).size() == 4 and _nombre_dans(r_g[0], 1.0, 8.0) and _nombre_dans(r_g[1], 0.0, 6.0) \
				and _nombre_dans(r_g[2], 1.0, 8.0) and _nombre_dans(r_g[3], 0.0, 6.0):
			e["roues_gare"] = [float(r_g[0]), float(r_g[1]), float(r_g[2]), float(r_g[3])]
		var n_peints: Variant = (v as Dictionary).get("numeros_pylones")
		if n_peints is Array and (n_peints as Array).size() in range(1, 65) and (n_peints as Array).all(func(q: Variant) -> bool: return _nombre_dans(q, 0.0, 199.0)):
			e["numeros_pylones"] = (n_peints as Array).map(func(q: Variant) -> int: return int(q))
		# (téléphérique : longueur des sabots de pylône, m ; pied de chaque pylône : [altitude, pente en travers, pente vers l'aval])
		var sp: Variant = (v as Dictionary).get("sabot_pylone")
		if (sp is float or sp is int) and float(sp) >= 3.0 and float(sp) <= 24.0:
			e["sabot_pylone"] = float(sp)
		var so: Variant = (v as Dictionary).get("sols_pylones")
		if so is Array and (so as Array).size() <= 30:
			var sols: Array = []
			for q in (so as Array):
				if not (q is Array) or (q as Array).size() != 3 or not (q as Array).all(func(w: Variant) -> bool: return (w is float or w is int) and is_finite(float(w))) \
						or absf(float(q[0])) > 9000.0 or absf(float(q[1])) > 1.5 or absf(float(q[2])) > 1.5:
					break
				sols.append([float(q[0]), float(q[1]), float(q[2])])
			if not sols.is_empty() and sols.size() == (so as Array).size():
				e["sols_pylones"] = sols
		# tête de chaque pylône d'un va-et-vient, depuis la gare aval (PyloneTreillis.tete_midi) : liste fermée
		var tp: Variant = (v as Dictionary).get("tetes_pylones")
		if tp is Array and (tp as Array).size() <= 64:
			var tetes: Array = []
			for t in tp:
				if t is String and String(t) in ["", "console", "table", "portique"]:
					tetes.append(String(t))
			if tetes.size() == (tp as Array).size():
				e["tetes_pylones"] = tetes
		if (v as Dictionary).get("caisse") is String and String(v["caisse"]) in ["annees70", "annees70_vtt", "annees70_marine", "evo6", "ouverte"]:      # (cabine d'époque : Cabine1974)
			e["caisse"] = String(v["caisse"])
		# trains de cabines en dégradé (LigneRemontee._teinte_du_train) : « #caisse#liseré#toit » par cabine
		var tt: Variant = (v as Dictionary).get("teintes_train")
		var teinte_ok: RegEx = RegEx.create_from_string("^#[0-9a-fA-F]{6}#[0-9a-fA-F]{6}#[0-9a-fA-F]{6}$")
		if tt is Array and (tt as Array).size() in range(1, 7) and (tt as Array).all(func(x: Variant) -> bool: return x is String and teinte_ok.search(x) != null):
			e["teintes_train"] = (tt as Array).duplicate()
			if (v as Dictionary).get("teinte_dernier") is String and teinte_ok.search(String(v["teinte_dernier"])) != null:
				e["teinte_dernier"] = String(v["teinte_dernier"])
		var tn: Dictionary = _trainage((v as Dictionary).get("trainage"))
		if not tn.is_empty():
			e["trainage"] = tn
			# appareil à deux marches (LigneRemontee.marches) : [petite, grande] en m/s, secours, vent d'arrêt de chacune
			var ma: Variant = (v as Dictionary).get("marches")
			if ma is Dictionary:
				var paire: Callable = func(x: Variant, a: float, b: float) -> bool:
					return x is Array and (x as Array).size() == 2 and _nombre_dans(x[0], a, b) and _nombre_dans(x[1], float(x[0]), b)
				if paire.call(ma.get("vitesses"), 0.5, 8.0):
					e["marches"] = {"vitesses": [float(ma["vitesses"][0]), float(ma["vitesses"][1])]}
					if _nombre_dans(ma.get("secours"), 0.1, 8.0):
						e["marches"]["secours"] = float(ma["secours"])
					if paire.call(ma.get("vent"), 5.0, 40.0):
						e["marches"]["vent"] = [float(ma["vent"][0]), float(ma["vent"][1])]
		if (v as Dictionary).get("chalet_oppose") is String and String(v["chalet_oppose"]) in ["aval", "amont"]:
			e["chalet_oppose"] = String(v["chalet_oppose"])
		var ha: Dictionary = _halles((v as Dictionary).get("halles"))
		if not ha.is_empty():
			e["halles"] = ha
		var bt: Dictionary = _beffrois((v as Dictionary).get("beffrois"))
		if not bt.is_empty():
			e["beffrois"] = bt
		var dp: Dictionary = _dessin_pylone((v as Dictionary).get("dessin_pylones"), true)
		if not dp.is_empty():
			e["dessin_pylones"] = dp
		var fu: Variant = (v as Dictionary).get("fut_pylone")           # ([côté en tête (m), fruit (m/m)])
		if fu is Array and (fu as Array).size() == 2 and (fu[0] is float or fu[0] is int) and (fu[1] is float or fu[1] is int) \
				and float(fu[0]) >= 2.0 and float(fu[0]) <= 12.0 and float(fu[1]) >= 0.0 and float(fu[1]) <= 0.4:
			e["fut_pylone"] = [float(fu[0]), float(fu[1])]
		# tracteur du pulsé : [écart des trains (m), flèche du tracteur (m), flèche du porteur (m)] publiés → surplus de
		# courbure du tracteur k = 8·(f_tracteur − f_porteur) / écart² (1/m)
		var ft: Variant = (v as Dictionary).get("fleche_tracteur")
		if ft is Array and (ft as Array).size() == 3 and (ft[0] is float or ft[0] is int) and (ft[1] is float or ft[1] is int) \
				and (ft[2] is float or ft[2] is int) and float(ft[0]) >= 50.0 and float(ft[0]) <= 5000.0 \
				and float(ft[1]) > float(ft[2]) and float(ft[2]) >= 0.0 and float(ft[1]) <= 200.0:
			e["k_tracteur"] = 8.0 * (float(ft[1]) - float(ft[2])) / (float(ft[0]) * float(ft[0]))
		# tracteur libre d'un téléphérique va-et-vient : {"diametre": mm, "tension": kN (horizontale), "rouleaux": [[d, h]…]}
		# → paramètre de chaînette a = H / w, w = 0,0039·d²·g N/m (câble à torons, ~3,9 g/m par mm²)
		var tl: Variant = (v as Dictionary).get("tracteur")
		if tl is Dictionary and _nombre_dans(tl.get("diametre"), 10.0, 80.0) and _nombre_dans(tl.get("tension"), 5.0, 2000.0):
			var dm: float = float(tl["diametre"])
			e["a_tracteur"] = float(tl["tension"]) * 1000.0 / (0.0039 * dm * dm * 9.81)
			e["r_tracteur"] = dm * 0.0005
			var ro: Array = []
			for q in (tl.get("rouleaux", []) if tl.get("rouleaux", []) is Array else []):
				if ro.size() < 8 and q is Array and (q as Array).size() == 2 and _nombre_dans(q[0], 0.0, 20000.0) \
						and _nombre_dans(q[1], 0.0, 60.0):
					ro.append([float(q[0]), float(q[1])])
			if not ro.is_empty():
				e["rouleaux_tracteur"] = ro
		# piques propres à la ligne : {évènement: [[fr, en]…]} (histoire de l'appareil, retour d'utilisateur du 10/12/2026)
		var pq: Variant = (v as Dictionary).get("piques")
		if pq is Dictionary and (pq as Dictionary).size() <= 8:
			var piques: Dictionary = {}
			for evt in pq:
				if not (evt is String and String(evt) in EVTS_PIQUES_LIGNE) or not (pq[evt] is Array):
					continue
				var l: Array = []
				for t in pq[evt]:
					if l.size() < 40 and t is Array and (t as Array).size() == 2 and t[0] is String and t[1] is String \
							and String(t[0]).length() <= 300 and String(t[1]).length() <= 300:
						l.append([String(t[0]), String(t[1])])
				if not l.is_empty():
					piques[String(evt)] = l
			if not piques.is_empty():
				e["piques"] = piques
		for k_r in _reglages_refuses(v, e):
			push_warning("STATION : réglage « %s » de %s refusé (clé inconnue ou valeur hors bornes), sans effet" % [k_r, cle])
		if not e.is_empty():
			out[cle] = e
	return out


## Réglages d'une ligne écrits dans l'annexe et non retenus : un réglage refusé sans bruit laisse croire qu'il agit
## (« porteurs_ancres », 30/12/2026). Clés de service des outils et clés gardées sous un autre nom mises à part.
static func _reglages_refuses(v: Dictionary, e: Dictionary) -> Array:
	var renommes: Dictionary = {"voie": "voie_porteurs", "fleche_tracteur": "k_tracteur", "tracteur": "a_tracteur"}
	var out: Array = []
	for k in v:
		if out.size() < 20 and k is String and not (k in ["axe_carte", "source_dessin"]) and not e.has(renommes.get(k, k)):
			out.append((k as String).left(40))
	return out


## [[rang de pylône, valeur]…] → {rang: valeur} ; vide au moindre écart.
static func _par_rang(x: Variant, mini_v: float, maxi_v: float) -> Dictionary:
	var out: Dictionary = {}
	if not (x is Array) or (x as Array).size() > 64:
		return out
	for r in x:
		if not (r is Array) or (r as Array).size() != 2 or not _nombre_dans(r[0], 0.0, 199.0) or not _nombre_dans(r[1], mini_v, maxi_v):
			return {}
		out[int(r[0])] = float(r[1])
	return out


## Rangement des véhicules d'une ligne : listes fermées, nombre borné ; vide si le type est inconnu.
static func _rangement(x: Variant) -> Dictionary:
	if not (x is Dictionary and (x as Dictionary).get("type") is String and String(x["type"]) in ["contour", "accole", "souterrain", "mixte"]):
		return {}
	var ou: Array = []
	if (x as Dictionary).get("ou") is Array:
		for lieu in ["aval", "amont"]:
			if lieu in (x["ou"] as Array):
				ou.append(lieu)
	var e: Dictionary = {"type": String(x["type"]), "ou": ou}
	if (x as Dictionary).get("part") is String and String(x["part"]) in ["tout", "partie"]:
		e["part"] = String(x["part"])
	if _nombre_dans((x as Dictionary).get("nombre"), 1.0, 299.0):
		e["nombre"] = int(x["nombre"])
	# (places du garage du bas et du haut ; véhicules laissés dans le contour de chaque gare)
	for k in ["repartition", "contour"]:
		var c: Variant = (x as Dictionary).get(k)
		if c is Array and (c as Array).size() == 2 and _nombre_dans(c[0], 0.0, 299.0) and _nombre_dans(c[1], 0.0, 299.0):
			e[k] = [int(c[0]), int(c[1])]
	return e


## Évènements qui admettent des piques propres à une ligne (PiquesRemontees ; PULSE : train de cabines pulsé à
## l'arrêt en ligne, marche normale).
const EVTS_PIQUES_LIGNE: Array = ["ARRET", "PULSE", "RESTE", "ARRIVEE", "ARRIVEE_BAS"]


## Remontées en plusieurs versions d'une station cuite : la page porte les fichiers de la version par défaut, et ceux
## qui changent avec chaque autre choix ({"groupes": …, "autres": {choix: {fichier: nom dans la page}}}, cuire_web.gd).
func _versions_cuites(v: Variant, fichiers: Dictionary, noms: PackedStringArray, dossier: String) -> void:
	VersionsRemontees.groupes = {}
	VersionsRemontees.posees = {}
	if not v is Dictionary or not v.get("groupes") is Dictionary or not v.get("autres") is Dictionary:
		return
	for g in v["groupes"]:
		var l: Variant = v["groupes"][g]
		if g is String and l is Array and (l as Array).size() in range(2, 9) and (l as Array).all(func(e: Variant) -> bool:
				return e is Dictionary and e.get("cle") is String and e.get("nom") is String and e.get("defaut") is bool):
			VersionsRemontees.groupes[g] = l
	VersionsRemontees.poser_choix()
	var autres: Variant = v["autres"].get(VersionsRemontees.signature(VersionsRemontees.posees), {})
	if autres is Dictionary:
		for nom in autres:
			if not fichiers.has(autres[nom]):
				push_error("Cimes : version cuite incomplète (%s)" % nom)
				continue
			fichiers[nom] = fichiers[autres[nom]]
			var g2: FileAccess = FileAccess.open(dossier.path_join(nom), FileAccess.WRITE)
			if g2 != null:
				g2.store_buffer(fichiers[nom])
				g2.close()
			if not noms.has(nom):
				noms.append(nom)


## Données que le moteur 3D exige (ENTREES_3D), déduites du relief et des lignes du cœur pour une station qui n'en
## porte aucune : nom → octets, dans les formats mêmes des fichiers de station. {} si la station n'a pas de relief.
## Rien d'inventé sur le lieu : pas de photo aérienne, pas de pistes, pas de décor ; relief lointain = le bord du
## relief prolongé à plat.
func _deduire_3d(ouverte: Object) -> Dictionary:
	var e: PackedFloat64Array = ouverte.relief()
	if e.size() < 9:
		return {}
	var d: Dictionary = ouverte.descripteur()
	var nx: int = int(e[7])
	var nz: int = int(e[8])
	var h_base: float = floorf(e[4]) - 1.0
	var h_ech: float = maxf(0.1, (e[5] - h_base) / 65000.0)
	var h_relief: PackedFloat32Array = ouverte.grille_hauteurs(e[0], e[1], e[6], nx, nz)
	# (encodages PNG et JPEG du relief, dans le moteur de Godot sur un seul fil : partis en fond pendant la suite de la
	# déduction, repris à la fin — _en_fond / _attendre)
	var oct_relief: PackedByteArray = _octets_hauteurs(h_relief, nx, nz, h_base, h_ech)
	var f_relief: Array = _en_fond(_encoder.bind(oct_relief, nx, nz, false))
	var f_ortho: Array = _en_fond(_encoder.bind(_octets_teinte(h_relief, nx, nz, e[6]), nx, nz, true))
	# (relief lointain relevé : l'anneau va jusqu'à son bord, plus loin que le bord prolongé à plat)
	var releve_l: bool = not ouverte.donnees_moteur("relief_lointain.f32").is_empty()
	var pas_l: float = PAS_LOINTAIN_RELEVE if releve_l else PAS_LOINTAIN
	var cote: float = maxf(e[2] - e[0], e[3] - e[1]) + 2.0 * (MARGE_LOINTAIN_RELEVE if releve_l else MARGE_LOINTAIN)
	var n: int = int(ceil(cote / pas_l)) + 1
	var tete_l: Dictionary = _tete_lointain(ouverte) if releve_l else {}
	var couronne: Dictionary = {}
	if tete_l.has("pas_moteur"):
		# (carré centré sur le relief détaillé, tout entier dans le relevé lointain)
		var cx: float = (e[0] + e[2]) * 0.5
		var cz: float = (e[1] + e[3]) * 0.5
		var x0_l: float = float(tete_l["x0"])
		var z0_l: float = float(tete_l["z0"])
		var p_l: float = float(tete_l["pas"])
		var demi: float = minf(minf(cx - x0_l, x0_l + (int(tete_l["nx"]) - 1) * p_l - cx),
			minf(cz - z0_l, z0_l + (int(tete_l["nz"]) - 1) * p_l - cz))
		var pas_n: float = clampf(float(tete_l["pas_moteur"]), PAS_LOINTAIN_NET_MIN, PAS_LOINTAIN_RELEVE)
		var cote_n: float = minf(2.0 * demi, COTE_LOINTAIN_NET_MAX)
		if cote_n > maxf(e[2] - e[0], e[3] - e[1]) + 2000.0:
			pas_l = pas_n
			n = int(floor(cote_n / pas_l)) + 1
			lointain_net = {"n": n, "pas": pas_l}
			# anneau à deux mailles (relief_lointain.py --fin) : celui-ci devient la couronne grossière, l'anneau fin
			# (relief_lointain_fin.*) le remplace près du relief détaillé
			couronne = _deux_mailles(ouverte, e, tete_l, n, pas_l)
			if not couronne.is_empty():
				tete_l = couronne["tete_f"]
				pas_l = couronne["pas_f"]
				n = couronne["n_f"]
				lointain_net = {"n": n, "pas": pas_l}
	var xo: float = (e[0] + e[2]) * 0.5 - (n - 1) * pas_l * 0.5
	var zn: float = (e[1] + e[3]) * 0.5 - (n - 1) * pas_l * 0.5
	if not couronne.is_empty():
		xo = couronne["xo_f"]
		zn = couronne["zn_f"]
	var h_ech_l: float = maxf(0.25, e[5] / 65000.0)
	var h_loin: PackedFloat32Array = ouverte.grille_hauteurs(xo, zn, pas_l, n, n)
	h_loin = _lointain_releve(ouverte, h_loin, xo, zn, n, e, pas_l, "relief_lointain_fin" if not couronne.is_empty() else "relief_lointain")
	if not couronne.is_empty():
		h_loin = _raccorder_couronne(couronne, h_loin)
	# (anneau à deux mailles : 0,25 m suffit jusqu'à 16 250 m, au-delà de tout relief terrestre — sans le parcours
	# d'un million de nœuds)
	if couronne.is_empty():
		for v_l in h_loin:
			h_ech_l = maxf(h_ech_l, v_l / 65000.0)
	# (anneau à deux mailles : hauteurs de l'anneau fin en flottants, relief_lointain_hauteurs.f32 — ni image 16 bits
	# à encoder ici et à décoder par le relief, ni arrondi au raccord avec la couronne)
	var oct_loin: PackedByteArray = _octets_hauteurs(h_loin, n, n, 0.0, h_ech_l) if couronne.is_empty() else PackedByteArray()
	var f_loin: Array = _en_fond(_encoder.bind(oct_loin, n, n, false))
	if oct_relief.is_empty() or (oct_loin.is_empty() and couronne.is_empty()):
		_attendre(f_relief)
		_attendre(f_ortho)
		_attendre(f_loin)
		return {}
	var lignes: Array = []
	var reglages: Dictionary = {}
	var cables: Dictionary = _cables(ouverte.donnees_moteur("livrees.json"))
	var presentes: Array = []
	for rang in range(int(ouverte.nombre_lignes())):
		presentes.append(String((ouverte.ligne(rang) as Dictionary).get("cle", "")))
	VersionsRemontees.preparer(cables, presentes)
	for cle_v in cables:
		(cables[cle_v] as Dictionary).erase("version")       # (choix fait : ce n'est pas un réglage de la ligne)
	for rang in range(int(ouverte.nombre_lignes())):
		var f: Dictionary = ouverte.ligne(rang)
		if VersionsRemontees.ecartee(String(f.get("cle", ""))):
			continue
		var t: Dictionary = ouverte.trace_ligne(rang)
		var modele: String = _modele(String(f.get("famille", "")), int(f.get("places", 0)), String(f.get("constructeur", "")),
			int(f.get("annee", 0)))
		# petite cabine ancienne : gardée où le modèle « œuf » la dessine (lignes choisies, ou Poma d'avant 1980 à
		# 4 places) ; ailleurs, la cabine rouge du moteur à la taille de la fiche (retour d'essai du 21/12/2026 :
		# « des cabines moches bleues faites maison, tu les enlèves »)
		if modele == "cabine_ancienne" and not _oeuf(f):
			modele = "cabine_omega4"
		# marche pulsée : petites cabines (CWA Omega, 4 places) en trains sur une boucle, quelle que soit la famille du relevé
		# (funitel : sa propre cabine, FunitelMarche)
		# (monocâble : la cabine et les places de sa fiche)
		var r_pulse: Dictionary = (cables.get(String(f.get("cle", "")), {}) as Dictionary).get("pulse", {})
		var pulsee: bool = not r_pulse.is_empty() and String(f.get("famille", "")) != "funitel" and not bool(r_pulse.get("monocable", false))
		var impose: String = String((cables.get(String(f.get("cle", "")), {}) as Dictionary).get("vehicule", ""))
		if String(f.get("famille", "")) == "telecabine" and impose.begins_with("cabine_") and not pulsee:
			# cabine d'avant le choix par constructeur et année (CWA Omega à sa taille d'origine, sans places_cabine)
			modele = impose
			if impose != "cabine_omega4" and int(f.get("places", 0)) > 0:
				reglages[String(f["cle"])] = {"places_cabine": clampi(int(f.get("places", 0)), PLACES_TC_MINI, PLACES_TC_MAXI)}
		elif String(f.get("famille", "")) == "teleski" and impose in ["perche_enrouleur", "perche_tbar", "perche_debrayable"]:
			# téléski à enrouleurs ou à perches débrayables : dit par la fiche (TKE, TKD), les places ne suffisent pas
			modele = impose
		elif String(f.get("famille", "")) == "funiculaire" and impose == "cabine_funi":
			# funiculaire à la rame du Funival, réglé par les compléments de la station (souterrain, gares, pentes,
			# livrée, écartement : FuniSouterrain), sinon pas dessiné
			modele = impose
			reglages[String(f["cle"])] = {}
		elif pulsee:
			modele = "cabine_omega4"
			reglages[String(f["cle"])] = {"places": 4}
		elif String(f.get("famille", "")) == "telecabine" and int(f.get("places", 0)) > 0:
			# (caisse à la taille des places de la fiche : VehiculeRemontee.places_cabine)
			reglages[String(f["cle"])] = {"places_cabine": clampi(int(f.get("places", 0)), PLACES_TC_MINI, PLACES_TC_MAXI)}
		var profil: Array = []
		var brut: PackedFloat32Array = t.get("profil", PackedFloat32Array())
		for k in range(0, brut.size() - 1, 2):
			profil.append([float(brut[k]), float(brut[k + 1])])
		if modele.is_empty() or profil.size() < 2:
			lignes_laissees.append("%s : %s" % [f.get("cle", "?"), "famille sans modèle commun" if modele.is_empty() else "profil vide"])
			continue
		var pylones: Array = []
		var alts_c: Dictionary = (cables.get(String(f.get("cle", "")), {}) as Dictionary).get("alt_cables", {})
		for p in (t["pylones"] as Array):
			pylones.append({"d": p["d"], "h": p["h"], "montee": _face_a_face(p["montee"], modele), "descente": _face_a_face(p["descente"], modele)})
			if alts_c.has(pylones.size() - 1):
				pylones[pylones.size() - 1]["alt_cable"] = alts_c[pylones.size() - 1]
				if (pylones.size() - 1) in ((cables.get(String(f.get("cle", "")), {}) as Dictionary).get("pylones_fixes", []) as Array):
					pylones[pylones.size() - 1]["fixe"] = true
		for q_a in [["denivele_voies", "dy_voies"], ["largeurs_voie", "l_voie"], ["decalages_voies", "dd_voies"],
				["sabots_batis", "l_sabot"]]:
			var par_rang: Dictionary = (cables.get(String(f.get("cle", "")), {}) as Dictionary).get(q_a[0], {})
			for r_a in par_rang:
				if int(r_a) < pylones.size():
					pylones[int(r_a)][q_a[1]] = par_rang[r_a]
		var axe_p: Array = (cables.get(String(f.get("cle", "")), {}) as Dictionary).get("axe_pylones", [])
		var coudee: bool = not axe_p.is_empty() and axe_p.size() == pylones.size()
		if coudee:
			var la: float = float(t["aval"][0])
			var lo: float = float(t["aval"][1])
			var m_lon: float = 111320.0 * cos(deg_to_rad(la))
			var b: Vector2 = Vector2((float(t["amont"][1]) - lo) * m_lon, -(float(t["amont"][0]) - la) * 111320.0)
			var u: Vector2 = b.normalized()
			var lat_m: Vector2 = Vector2(-u.y, u.x)                # +X du repère de la ligne (RemonteesDomaine._poser)
			for k in range(pylones.size()):
				var w: Vector2 = Vector2((float(axe_p[k][1]) - lo) * m_lon, -(float(axe_p[k][0]) - la) * 111320.0)
				pylones[k]["x"] = w.dot(lat_m)
		if modele == "cabine_tph" and not pulsee:
			reglages[String(f["cle"])] = {"tension_h": _regler_tph(String(f["cle"]), profil, pylones, int(f.get("places", 0)))["tension"],
				"modele_gares": "grande_motte"}       # (gares de la Grande Motte pour tous les téléphériques, 11/12/2026)
			# (la marche par défaut du moteur plafonne à 10 m/s : une ligne plus rapide porte sa propre marche)
			var v_ligne: float = minf(float(f.get("vitesse", 0.0)), 12.5)
			if v_ligne > 10.0:
				(reglages[String(f["cle"])] as Dictionary)["marche"] = {"pts": [[0.0, v_ligne], [1.0, v_ligne]]}
		else:
			# hauteur inconnue (10 m posés par défaut à l'importation) : le moteur la calcule lui-même — garde au sol,
			# compressions, capacité des galets, bornes du type d'appareil (LigneRemontee._calculer_tetes). Avec les 10 m
			# partout, il croyait les hauteurs connues et sautait ce calcul : pylône nain au-dessus d'un rocher, pylône
			# géant avant l'arrivée (retour d'utilisateur du 11/12/2026, télésièges des 3 Vallées)
			for k in range(pylones.size()):
				if bool((t["pylones"] as Array)[k].get("h_estimee", false)) and not pulsee:
					(pylones[k] as Dictionary).erase("h")
					(pylones[k] as Dictionary)["h_calcul"] = true
				# balanciers par défaut de l'importation (pas de fiche pylône par pylône) : le moteur les compose
				# d'après l'angle du câble (LigneRemontee._composer_estimee) ; ceux d'une fiche restent tels quels
				var pk: Dictionary = pylones[k]
				if not pulsee and str(pk.get("montee", [])) == str([[8, "S"]]) and str(pk.get("descente", [])) == str([[6, "S"]]):
					pk["compo_estimee"] = true
		lignes.append({"cle": f["cle"], "nom": f["nom"], "type": f["type"], "constructeur": f["constructeur"],
			"annee": f["annee"], "station": f["secteur"], "quartier": t["quartier"], "vitesse": f["vitesse"],
			"places": f["places"], "debit": t["debit"], "espacement": t["espacement"], "voie": t["voie"],
			"sens_droite": t["sens_droite"], "diametre_cable": t["diametre_cable"], "famille": modele,
			"aval": Array(t["aval"]), "amont": Array(t["amont"]), "altitude_aval": t["altitude_aval"],
			"profil": profil, "pylones": pylones, "balanciers": "estimés", "gps": [], "axe_coude": coudee})
	lignes_deduites = lignes.size()
	var clair: PackedByteArray = var_to_bytes(lignes)
	var lignes_bin: PackedByteArray = PackedByteArray()
	lignes_bin.resize(4)
	lignes_bin.encode_u32(0, clair.size())
	lignes_bin.append_array(clair.compress(FileAccess.COMPRESSION_ZSTD))
	var tables: Dictionary = {
		"LIEU": {"latitude": d["latitude"], "longitude": d["longitude"], "meteo_latitude": d["latitude"],
			"meteo_longitude": d["longitude"], "meteo_altitude": (e[4] + e[5]) * 0.5, "fuseau": d["fuseau"]},
		"RELIEF": {"nx": nx, "nz": nz, "x_ouest": e[0], "x_est": e[2], "z_nord": e[1], "z_sud": e[3],
			"h_base": h_base, "h_echelle": h_ech},
		# (rien ne dit où s'arrête la neige d'une station déduite : elle est enneigée de bas en haut)
		"ENNEIGEMENT": {"bas": h_base - 200.0, "haut": h_base - 100.0},
		"RELIEF_LOINTAIN": {"n": n, "x_ouest": xo, "z_nord": zn, "pas": pas_l, "h_echelle": h_ech_l},
		# (gares sur un versant : quai au relief d'origine au nez, terrassement borné — Relief.TERRASSE_MAX)
		"TERRASSEMENT_GARES": {"quai_au_releve": true},
	}
	var rangements: Dictionary = {}
	for cle_r in cables:
		if cables[cle_r].has("rangement"):
			rangements[cle_r] = cables[cle_r]["rangement"]
			cables[cle_r].erase("rangement")
	if not rangements.is_empty():
		tables["RANGEMENT"] = rangements
	# (table à part et non champ de REGLAGES : une version d'avant l'ignore au lieu de refuser tous les réglages)
	var sans_arche: Array = []
	for cle_a in cables:
		if cables[cle_a].has("arche_accueil"):
			if not bool(cables[cle_a]["arche_accueil"]):
				sans_arche.append(cle_a)
			cables[cle_a].erase("arche_accueil")
	if not sans_arche.is_empty():
		tables["SANS_ARCHE_ACCUEIL"] = sans_arche
	for cle_c in cables:
		cables[cle_c].erase("alt_cables")         # (posées sur les pylônes, pas un réglage)
		cables[cle_c].erase("pylones_fixes")
		for q_a in ["denivele_voies", "largeurs_voie", "decalages_voies", "sabots_batis"]:
			cables[cle_c].erase(q_a)
		cables[cle_c].erase("axe_pylones")
		cables[cle_c].erase("vehicule")            # (choisi plus haut, pas un réglage)
		if reglages.has(cle_c):                   # (les téléphériques et les lignes pulsées seulement)
			(reglages[cle_c] as Dictionary).merge(cables[cle_c], true)
		else:
			# modèle des gares d'un télésiège fixe (Bossons), entraînement à cardans d'un débrayable, siège d'un télésiège
			# (completer_station.py)
			var r: Dictionary = {}
			for k in ["modele_gares", "entrainement", "tapis_embarquement", "crete", "gare_alpha", "siege", "style_gare", "halles", "dessin_pylones", "chalet_oppose", "pulse", "livree_b", "quai_aval", "quai_amont", "gare_haute", "caisse", "trainage",
					"masse_vehicule", "tension_cable", "pylones_bas", "raison_plafond", "numeros_pylones", "gare_tkd", "poulie_flottante", "retour_sans"]:
				if (cables[cle_c] as Dictionary).has(k):
					r[k] = cables[cle_c][k]
			if not r.is_empty():
				reglages[cle_c] = r
	if not reglages.is_empty():
		tables["REGLAGES"] = reglages
	var accrochees: Array = _gares_accrochees(ouverte.donnees_moteur("gares.json"))
	if not accrochees.is_empty():
		tables["GARES_ACCROCHEES"] = accrochees
	# gares avancées (aval) ou reculées (amont) sur leur axe, quand deux gares voisines se chevauchent
	var decalees: Dictionary = _gares_decalees(ouverte.donnees_moteur("gares.json"))
	for sorte in decalees:
		tables[sorte] = decalees[sorte]
	var jumelages: Array = _jumelages(ouverte.donnees_moteur("gares.json"))
	if not jumelages.is_empty():
		tables["JUMELAGES"] = jumelages
	var paliers: Array = _paliers(ouverte.donnees_moteur("gares.json"))
	if not paliers.is_empty():
		tables["PALIERS"] = paliers
	var couloirs: Array = _couloirs_cable(ouverte.donnees_moteur("gares.json"))
	if not couloirs.is_empty():
		tables["COULOIRS_CABLE"] = couloirs
	# croisements en plan de deux lignes : pylône à deux étages (RemonteesDomaine._croisements)
	var croisements: Array = _croisements(ouverte.donnees_moteur("gares.json"))
	if not croisements.is_empty():
		tables["CROISEMENTS"] = croisements
	var candidats: Array = _croisements(ouverte.donnees_moteur("gares.json"), "croisements_candidats")
	if not candidats.is_empty():
		tables["CROISEMENTS_CANDIDATS"] = candidats
	var hauteurs_crois: Dictionary = _hauteurs_croisement(ouverte.donnees_moteur("gares.json"))
	if not hauteurs_crois.is_empty():
		tables["HAUTEURS_CROISEMENT"] = hauteurs_crois
	var teintes: Dictionary = _livrees(ouverte.donnees_moteur("livrees.json"))
	if not teintes.is_empty():
		tables["TEINTES_CABINES"] = teintes
	var photo_l: PackedByteArray = PackedByteArray()
	if not lointain_net.is_empty() and bool(tete_l.get("photo", false)):
		photo_l = _photo_lointain(ouverte, tete_l, xo, zn, (n - 1) * pas_l,
			"relief_lointain_fin_photo.jpg" if not couronne.is_empty() else "relief_lointain_photo.jpg")
		lointain_net["photo"] = not photo_l.is_empty()
	var sortie: Dictionary = {"domaine.json": PackedByteArray(), "lignes.bin": lignes_bin,
		"relief_hauteurs.png": _attendre(f_relief), "relief_lointain_hauteurs.png": _attendre(f_loin),
		"relief_ortho.jpg": _attendre(f_ortho),
		"relief_lointain.jpg": photo_l if not photo_l.is_empty() else _image_teinte(h_loin, n, n, pas_l)}
	if not couronne.is_empty():
		sortie.erase("relief_lointain_hauteurs.png")
		sortie["relief_lointain_hauteurs.f32"] = h_loin.to_byte_array()
		var n_c: int = couronne["n"]
		var tete_c: Dictionary = couronne["tete_c"]
		# photo du relevé grossier telle quelle (bords = bords du relevé) : la couronne y prend le cadre « uv », sans
		# recadrer ni réencoder ici ; sans photo, la teinte selon l'altitude, cadre entier
		var photo_c: PackedByteArray = ouverte.donnees_moteur("relief_lointain_photo.jpg") \
			if bool(tete_c.get("photo", false)) else PackedByteArray()
		var lx: float = (int(tete_c["nx"]) - 1) * float(tete_c["pas"])
		var lz: float = (int(tete_c["nz"]) - 1) * float(tete_c["pas"])
		var cote_c: float = (n_c - 1) * float(couronne["pas"])
		var u0: float = (float(couronne["xo"]) - float(tete_c["x0"])) / lx
		var v0: float = (float(couronne["zn"]) - float(tete_c["z0"])) / lz
		var uv: Array = [u0, v0, u0 + cote_c / lx, v0 + cote_c / lz] if not photo_c.is_empty() else [0.0, 0.0, 1.0, 1.0]
		tables["RELIEF_COURONNE"] = {"n": n_c, "x_ouest": couronne["xo"], "z_nord": couronne["zn"], "pas": couronne["pas"],
			"trou": [couronne["a"], int(couronne["a"]) + int(couronne["m"])], "uv": uv}
		sortie["relief_couronne.f32"] = (couronne["h"] as PackedFloat32Array).to_byte_array()
		sortie["relief_couronne.jpg"] = photo_c if not photo_c.is_empty() \
			else _image_teinte(couronne["h"], n_c, n_c, couronne["pas"])
		lointain_net["couronne"] = {"n": n_c, "pas": couronne["pas"], "photo": not photo_c.is_empty()}
	sortie["domaine.json"] = JSON.stringify({"tables": tables}).to_utf8_buffer()
	return sortie


## En-tête du relief lointain relevé (moteur/relief_lointain.json, ou relief_lointain_fin.json) ; {} s'il manque ou ne
## se lit pas.
func _tete_lointain(ouverte: Object, nom: String = "relief_lointain") -> Dictionary:
	var brut_t: PackedByteArray = ouverte.donnees_moteur(nom + ".json")
	if brut_t.is_empty():
		return {}
	var tete: Variant = JSON.parse_string(brut_t.get_string_from_utf8())
	if not (tete is Dictionary):
		return {}
	for cle in ["nx", "nz", "x0", "z0", "pas"]:
		if not ((tete as Dictionary).get(cle) is float):
			return {}
	if (tete as Dictionary).has("pas_moteur") and not ((tete as Dictionary)["pas_moteur"] is float):
		(tete as Dictionary).erase("pas_moteur")
	return tete


## Anneau à deux mailles (relief_lointain.py --fin) : l'anneau « net » de pas pas_c et n_c nœuds devient une couronne
## grossière, et un anneau fin (relief_lointain_fin.*, pas pas_c / k) la remplace près du relief détaillé, sur un carré
## de m mailles grossières entières posé sur les nœuds de la couronne (raccord sans fente : _raccorder_couronne).
## {} sans relevé fin lisible ou si le carré fin ne déborde pas du relief détaillé : l'anneau net reste seul.
func _deux_mailles(ouverte: Object, e: PackedFloat64Array, tete_c: Dictionary, n_c: int, pas_c: float) -> Dictionary:
	var tete_f: Dictionary = _tete_lointain(ouverte, "relief_lointain_fin")
	if tete_f.is_empty():
		return {}
	var brut_c: PackedByteArray = ouverte.donnees_moteur("relief_lointain.f32")
	var nx_r: int = int(tete_c["nx"])
	var nz_r: int = int(tete_c["nz"])
	var p_r: float = float(tete_c["pas"])
	var x0_r: float = float(tete_c["x0"])
	var z0_r: float = float(tete_c["z0"])
	if nx_r < 2 or nz_r < 2 or nx_r * nz_r > 4_000_000 or brut_c.size() != nx_r * nz_r * 4:
		return {}
	var k: int = maxi(2, int(round(pas_c / maxf(float(tete_f["pas"]), PAS_LOINTAIN_NET_MIN))))
	var cx: float = (e[0] + e[2]) * 0.5
	var cz: float = (e[1] + e[3]) * 0.5
	var xo_c: float = cx - (n_c - 1) * pas_c * 0.5
	var zn_c: float = cz - (n_c - 1) * pas_c * 0.5
	# (couronne au pas du relevé : posée sur ses nœuds, ses hauteurs se recopient rangée par rangée)
	var cale: bool = is_equal_approx(pas_c, p_r)
	if cale:
		var i0: int = int(round((xo_c - x0_r) / p_r))
		var j0: int = int(round((zn_c - z0_r) / p_r))
		n_c = mini(n_c, mini(nx_r - i0, nz_r - j0))
		xo_c = x0_r + i0 * p_r
		zn_c = z0_r + j0 * p_r
	# carré fin : le plus grand carré de mailles grossières entières centré dans le relevé fin
	var p_f: float = float(tete_f["pas"])
	var x0_f: float = float(tete_f["x0"])
	var z0_f: float = float(tete_f["z0"])
	var demi_f: float = minf(minf(cx - x0_f, x0_f + (int(tete_f["nx"]) - 1) * p_f - cx),
		minf(cz - z0_f, z0_f + (int(tete_f["nz"]) - 1) * p_f - cz))
	var m: int = int(floor(2.0 * demi_f / pas_c))
	if (n_c - 1 - m) % 2 != 0:
		m -= 1
	var a: int = (n_c - 1 - m) / 2
	# (couronne calée à une demi-maille près du centre : le carré fin reste tout entier dans son relevé)
	var x1_f: float = x0_f + (int(tete_f["nx"]) - 1) * p_f
	var z1_f: float = z0_f + (int(tete_f["nz"]) - 1) * p_f
	while m > 0 and (xo_c + a * pas_c < x0_f - 0.01 or zn_c + a * pas_c < z0_f - 0.01
			or xo_c + (a + m) * pas_c > x1_f + 0.01 or zn_c + (a + m) * pas_c > z1_f + 0.01):
		m -= 2
		a += 1
	var n_f: int = m * k + 1
	if m * pas_c < maxf(e[2] - e[0], e[3] - e[1]) + 2000.0 or a < 2 or n_f > 16384:
		return {}
	var h_c: PackedFloat32Array = PackedFloat32Array()
	var g: PackedFloat32Array = brut_c.to_float32_array()
	if cale:
		var i0_c: int = int(round((xo_c - x0_r) / p_r))
		var j0_c: int = int(round((zn_c - z0_r) / p_r))
		for j in range(n_c):
			h_c.append_array(g.slice((j0_c + j) * nx_r + i0_c, (j0_c + j) * nx_r + i0_c + n_c))
	else:
		h_c.resize(n_c * n_c)
		for j in range(n_c):
			var fz: float = clampf((zn_c + j * pas_c - z0_r) / p_r, 0.0, nz_r - 1.001)
			for i in range(n_c):
				var fx: float = clampf((xo_c + i * pas_c - x0_r) / p_r, 0.0, nx_r - 1.001)
				var ix: int = int(fx)
				var iz: int = int(fz)
				h_c[j * n_c + i] = lerpf(lerpf(g[iz * nx_r + ix], g[iz * nx_r + ix + 1], fx - ix),
					lerpf(g[(iz + 1) * nx_r + ix], g[(iz + 1) * nx_r + ix + 1], fx - ix), fz - iz)
	# (valeurs non finies : mises à 0 par le relief, dans le fil de la couronne — ReliefBuilder._couronne_preparer)
	return {"tete_c": tete_c, "tete_f": tete_f, "n": n_c, "pas": pas_c, "xo": xo_c, "zn": zn_c, "a": a, "m": m, "k": k,
		"h": h_c, "n_f": n_f, "pas_f": pas_c / k, "xo_f": xo_c + a * pas_c, "zn_f": zn_c + a * pas_c}


## Raccord de l'anneau fin et de la couronne : sur le bord du carré fin, les nœuds de la couronne prennent l'altitude
## de l'anneau fin, et les nœuds fins entre deux d'entre eux la droite qui les joint — bords confondus, sans fente (la
## couronne porte en plus une jupe de garde, ReliefBuilder.JUPE_COURONNE).
static func _raccorder_couronne(c: Dictionary, h_f: PackedFloat32Array) -> PackedFloat32Array:
	var h_c: PackedFloat32Array = c["h"]
	var n_c: int = c["n"]
	var a: int = c["a"]
	var m: int = c["m"]
	var k: int = c["k"]
	var n_f: int = m * k + 1
	# quatre côtés : (rangée ou colonne fine fixe, sens) ; t le long du côté, en mailles grossières
	for cote in range(4):
		var fixe_f: int = 0 if cote % 2 == 0 else n_f - 1
		var fixe_c: int = a if cote % 2 == 0 else a + m
		var rangee: bool = cote < 2
		for t in range(m + 1):
			var i_f: int = fixe_f * n_f + t * k if rangee else (t * k) * n_f + fixe_f
			var i_c: int = fixe_c * n_c + a + t if rangee else (a + t) * n_c + fixe_c
			h_c[i_c] = h_f[i_f]
		for t in range(m):
			var c0: float = h_c[fixe_c * n_c + a + t] if rangee else h_c[(a + t) * n_c + fixe_c]
			var c1: float = h_c[fixe_c * n_c + a + t + 1] if rangee else h_c[(a + t + 1) * n_c + fixe_c]
			for s in range(1, k):
				var i_f2: int = fixe_f * n_f + t * k + s if rangee else (t * k + s) * n_f + fixe_f
				h_f[i_f2] = lerpf(c0, c1, float(s) / k)
	c["h"] = h_c
	return h_f


## Photo aérienne de l'anneau (moteur/relief_lointain_photo.jpg : bords = bords du relevé lointain, ligne 0 au nord),
## recadrée sur le carré de l'anneau [xo, xo + cote] × [zn, zn + cote]. Vide si elle manque ou ne couvre pas le carré.
func _photo_lointain(ouverte: Object, tete: Dictionary, xo: float, zn: float, cote: float,
		nom: String = "relief_lointain_photo.jpg") -> PackedByteArray:
	var brut: PackedByteArray = ouverte.donnees_moteur(nom)
	if brut.is_empty():
		return PackedByteArray()
	var img: Image = Image.new()
	if img.load_jpg_from_buffer(brut) != OK or img.get_width() < 2 or img.get_height() < 2 or img.get_width() > 8192 \
			or img.get_height() > 8192:
		push_warning("Cimes : photo du relief lointain illisible, teinte à la place")
		return PackedByteArray()
	var p: float = float(tete["pas"])
	var lx: float = (int(tete["nx"]) - 1) * p
	var lz: float = (int(tete["nz"]) - 1) * p
	var r: Rect2i = Rect2i(int(round((xo - float(tete["x0"])) / lx * img.get_width())),
		int(round((zn - float(tete["z0"])) / lz * img.get_height())),
		int(round(cote / lx * img.get_width())), int(round(cote / lz * img.get_height())))
	if r.position.x < 0 or r.position.y < 0 or r.end.x > img.get_width() or r.end.y > img.get_height() or r.size.x < 2:
		push_warning("Cimes : photo du relief lointain hors de l'anneau, teinte à la place")
		return PackedByteArray()
	return img.get_region(r).save_jpg_to_buffer(0.9)


## Relief lointain relevé (moteur/relief_lointain.f32 + .json, outils/relief_lointain.py) : hors du relief détaillé,
## il remplace le bord prolongé à plat — sans lui, une plaine blanche à l'horizon derrière les sommets du bord (essai à
## l'écran du 09/12/2026, Aiguilles d'Argentière et du Chardonnet). Dedans, le relief détaillé reste seul juge.
func _lointain_releve(ouverte: Object, h: PackedFloat32Array, xo: float, zn: float, n: int, e: PackedFloat64Array,
		pas_l: float, nom: String = "relief_lointain") -> PackedFloat32Array:
	# (station sans relief lointain : rien à lire — JSON.parse_string d'un texte vide écrivait une ERREUR au journal)
	var brut_t: PackedByteArray = ouverte.donnees_moteur(nom + ".json")
	if brut_t.is_empty():
		return h
	var tete: Variant = JSON.parse_string(brut_t.get_string_from_utf8())
	var brut: PackedByteArray = ouverte.donnees_moteur(nom + ".f32")
	if not (tete is Dictionary) or brut.is_empty():
		return h
	var t: Dictionary = tete
	var nx: int = int(t.get("nx", 0))
	var nz: int = int(t.get("nz", 0))
	var pas: float = float(t.get("pas", 0.0))
	var x0: float = float(t.get("x0", 0.0))
	var z0: float = float(t.get("z0", 0.0))
	if nx < 2 or nz < 2 or nx * nz > 4_000_000 or brut.size() != nx * nz * 4 or not (pas >= 10.0 and pas <= 1000.0):
		push_warning("Cimes : relief lointain du paquet illisible, bord prolongé à la place")
		return h
	var g: PackedFloat32Array = brut.to_float32_array()
	if nom == "relief_lointain_fin":
		var cale: PackedFloat32Array = _lointain_cale(h, g, nx, nz, x0, z0, pas, xo, zn, n, e, pas_l)
		if not cale.is_empty():
			return cale
	# (fondu sur RACCORD_LOINTAIN m autour du relief détaillé : pas de marche au bord)
	for k in range(n):
		var z: float = zn + k * pas_l
		for i in range(n):
			var x: float = xo + i * pas_l
			var dehors: float = maxf(maxf(e[0] - x, x - e[2]), maxf(e[1] - z, z - e[3]))
			if dehors <= 0.0:
				continue
			var fx: float = (x - x0) / pas
			var fz: float = (z - z0) / pas
			if fx < 0.0 or fz < 0.0 or fx > nx - 1.001 or fz > nz - 1.001:
				continue
			var ix: int = int(fx)
			var iz: int = int(fz)
			var ax: float = fx - ix
			var az: float = fz - iz
			var v: float = lerpf(lerpf(g[iz * nx + ix], g[iz * nx + ix + 1], ax),
				lerpf(g[(iz + 1) * nx + ix], g[(iz + 1) * nx + ix + 1], ax), az)
			if is_finite(v):
				h[k * n + i] = lerpf(h[k * n + i], v, clampf(dehors / RACCORD_LOINTAIN, 0.0, 1.0))
	return h
const RACCORD_LOINTAIN: float = 400.0


## _lointain_releve pour un anneau posé sur les nœuds de son relevé, au même pas (anneau fin à deux mailles) : mêmes
## hauteurs, mais rangées recopiées d'un bloc ; seuls les nœuds à moins de RACCORD_LOINTAIN du relief détaillé sont
## calculés un à un (fondu), ceux du dedans gardent le relief détaillé. Vide si l'anneau n'est pas calé : la boucle
## générale s'en charge. (Mesure du 12/12/2026 : la boucle générale, nœud par nœud en GDScript, coûtait ~1 s.)
static func _lointain_cale(h: PackedFloat32Array, g: PackedFloat32Array, nx: int, nz: int, x0: float, z0: float,
		pas: float, xo: float, zn: float, n: int, e: PackedFloat64Array, pas_l: float) -> PackedFloat32Array:
	var vide: PackedFloat32Array = PackedFloat32Array()
	var fi: float = (xo - x0) / pas
	var fj: float = (zn - z0) / pas
	var i0: int = int(round(fi))
	var j0: int = int(round(fj))
	if not is_equal_approx(pas, pas_l) or absf(fi - i0) > 1e-4 or absf(fj - j0) > 1e-4 or i0 < 0 or j0 < 0 \
			or i0 + n > nx or j0 + n > nz:
		return vide
	# colonnes à traiter une à une : [ia, ja) à l'ouest et [jb, ib) à l'est du relief détaillé (fondu), [ja, jb) dedans
	var ia: int = n
	var ja: int = n
	var jb: int = n
	var ib: int = n
	for i in range(n):
		var dx: float = maxf(e[0] - (xo + i * pas_l), (xo + i * pas_l) - e[2])
		if dx < RACCORD_LOINTAIN and ia == n:
			ia = i
		if dx <= 0.0 and ja == n:
			ja = i
		if dx > 0.0 and ja < n and jb == n:
			jb = i
		if dx >= RACCORD_LOINTAIN and ia < n and ib == n:
			ib = i
	if ja == n:
		ja = ia
		jb = ia
	if jb == n:
		jb = mini(ib, n)
	var r: PackedFloat32Array = PackedFloat32Array()
	for k in range(n):
		var z: float = zn + k * pas_l
		var dz: float = maxf(e[1] - z, z - e[3])
		var deb: int = (j0 + k) * nx + i0
		if dz >= RACCORD_LOINTAIN or ia >= n:
			r.append_array(g.slice(deb, deb + n))
			continue
		r.append_array(g.slice(deb, deb + ia))
		if dz > 0.0:
			for i in range(ia, ib):
				r.append(_fondu_cale(h[k * n + i], g[deb + i], maxf(maxf(e[0] - (xo + i * pas_l), (xo + i * pas_l) - e[2]), dz)))
		else:
			for i in range(ia, ja):
				r.append(_fondu_cale(h[k * n + i], g[deb + i], maxf(e[0] - (xo + i * pas_l), (xo + i * pas_l) - e[2])))
			r.append_array(h.slice(k * n + ja, k * n + jb))
			for i in range(jb, ib):
				r.append(_fondu_cale(h[k * n + i], g[deb + i], maxf(e[0] - (xo + i * pas_l), (xo + i * pas_l) - e[2])))
		r.append_array(g.slice(deb + ib, deb + n))
	return r if r.size() == n * n else vide


## Fondu d'un nœud de l'anneau calé : relief détaillé dedans, relevé au-delà de RACCORD_LOINTAIN, entre les deux comme
## _lointain_releve ; un relevé non fini laisse le relief détaillé.
static func _fondu_cale(h_d: float, v: float, dehors: float) -> float:
	if dehors <= 0.0 or not is_finite(v):
		return h_d
	return lerpf(h_d, v, clampf(dehors / RACCORD_LOINTAIN, 0.0, 1.0))


## Direction du soleil de la teinte déduite (x est, y haut, z sud).
const SOLEIL_TEINTE: Vector3 = Vector3(0.5, 0.7071, 0.5)


## Teinte du sol d'une station sans photo aérienne (JPEG) : neige, et roche là où la pente dépasse ce que la neige
## tient (fondu de 35° à 50°). Aucune prétention de ressemblance : c'est une lecture du relief.
static func _image_teinte(h: PackedFloat32Array, nx: int, nz: int, pas: float) -> PackedByteArray:
	return _encoder(_octets_teinte(h, nx, nz, pas), nx, nz, true)


## Teinte selon la pente et l'ombrage (RGB, 3 octets par nœud), avant encodage ; vide si la grille est mal formée.
static func _octets_teinte(h: PackedFloat32Array, nx: int, nz: int, pas: float) -> PackedByteArray:
	if nx < 2 or nz < 2 or h.size() != nx * nz:
		return PackedByteArray()
	return _par_bandes(func(j0: int, j1: int) -> PackedByteArray:
		return _teinte_rangs(h, nx, nz, pas, j0, j1), nz)


## Teinte des rangs j0 à j1 - 1 (RGB, 3 octets par nœud) : chaque nœud ne dépend que de ses voisins dans `h`, lue
## seulement — mêmes octets quel que soit le découpage en bandes.
static func _teinte_rangs(h: PackedFloat32Array, nx: int, nz: int, pas: float, ja: int, jb: int) -> PackedByteArray:
	var octets: PackedByteArray = PackedByteArray()
	octets.resize(nx * (jb - ja) * 3)
	var t35: float = tan(deg_to_rad(35.0))
	var t50: float = tan(deg_to_rad(50.0))
	for j in range(ja, jb):
		var j0: int = maxi(j - 1, 0)
		var j1: int = mini(j + 1, nz - 1)
		for i in range(nx):
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, nx - 1)
			var px: float = (h[j * nx + i1] - h[j * nx + i0]) / (pas * (i1 - i0))
			var pz: float = (h[j1 * nx + i] - h[j0 * nx + i]) / (pas * (j1 - j0))
			var roche: float = smoothstep(t35, t50, sqrt(px * px + pz * pz))
			# ombrage du relief (soleil au sud-est, 45° de haut) : sans lui une neige uniforme se lit comme un plan
			# (essai Windows du 05/12/2026 : « sol gris uniforme, sans horizon, les quais flottent »). 1 à plat.
			var eclat: float = Vector3(-px, 1.0, -pz).normalized().dot(SOLEIL_TEINTE) / SOLEIL_TEINTE.y
			eclat = clampf(0.30 + 0.70 * eclat, 0.38, 1.12)
			var k: int = 3 * ((j - ja) * nx + i)
			octets[k] = clampi(int(lerpf(222.0, 112.0, roche) * eclat), 0, 255)
			octets[k + 1] = clampi(int(lerpf(228.0, 106.0, roche) * eclat), 0, 255)
			octets[k + 2] = clampi(int(lerpf(238.0, 100.0, roche) * eclat), 0, 255)
	return octets


## Image de hauteurs au format des fichiers de station (PNG, altitude = base + (256·R + G) × échelle), ligne 0 au nord.
static func _image_hauteurs(h: PackedFloat32Array, nx: int, nz: int, base: float, echelle: float) -> PackedByteArray:
	return _encoder(_octets_hauteurs(h, nx, nz, base, echelle), nx, nz, false)


static func _octets_hauteurs(h: PackedFloat32Array, nx: int, nz: int, base: float, echelle: float) -> PackedByteArray:
	if nx < 2 or nz < 2 or h.size() != nx * nz:
		return PackedByteArray()
	return _par_bandes(func(j0: int, j1: int) -> PackedByteArray:
		return _hauteurs_rangs(h, nx, base, echelle, j0, j1), nz)


## Octets RGB encodés en JPEG (qualité 0,9) ou en PNG ; vide reste vide.
static func _encoder(octets: PackedByteArray, nx: int, nz: int, jpeg: bool) -> PackedByteArray:
	if octets.is_empty():
		return PackedByteArray()
	var im: Image = Image.create_from_data(nx, nz, false, Image.FORMAT_RGB8, octets)
	return im.save_jpg_to_buffer(0.9) if jpeg else im.save_png_to_buffer()


## Calcul lancé en fond (un seul fil : fait tout de suite, sur le fil appelant) ; son résultat se reprend par
## _attendre, qui attend la fin de la tâche (c'est cette attente qui rend le résultat lisible ici). La tâche ne touche
## qu'aux données qu'on lui passe, jamais à l'arbre de scène. Chaque tâche lancée est attendue.
static func _en_fond(f: Callable) -> Array:
	if fils_porte() <= 1:
		return [-1, [f.call()]]
	var boite: Array = [null]
	var tache: int = WorkerThreadPool.add_task(func() -> void:
		boite[0] = f.call(), true, "porte : encodage d'une image")
	return [tache, boite]


static func _attendre(p: Array) -> PackedByteArray:
	if int(p[0]) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(p[0]))
		p[0] = -1
	return p[1][0]


static func _hauteurs_rangs(h: PackedFloat32Array, nx: int, base: float, echelle: float, ja: int, jb: int) -> PackedByteArray:
	var octets: PackedByteArray = PackedByteArray()
	octets.resize(nx * (jb - ja) * 3)
	var i0: int = ja * nx
	for i in range(nx * (jb - ja)):
		var v: int = clampi(int(round((h[i0 + i] - base) / echelle)), 0, 65535)
		octets[3 * i] = v >> 8
		octets[3 * i + 1] = v & 255
	return octets


## Fils pour les calculs de la porte (images déduites du relief) : tous les cœurs sauf un, plafonnés ; 1 sur la page
## web (exportée sans fils) ou sur une machine à un seul cœur. --porte-fils=N les impose (bancs : 1 = chemin du web).
const FILS_PORTE_MAX: int = 12
static var fils_porte_imposes: int = -1


static func fils_porte() -> int:
	if fils_porte_imposes > 0:
		return fils_porte_imposes
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--porte-fils="):
			return maxi(1, int(mot.trim_prefix("--porte-fils=")))
	if OS.has_feature("web") or OS.get_processor_count() < 2:
		return 1
	return clampi(OS.get_processor_count() - 1, 1, FILS_PORTE_MAX)


## Rangs 0 à n - 1 traités par bandes, `bande.call(j0, j1)` rendant les octets des rangs j0 à j1 - 1, mis bout à bout
## dans l'ordre. Sur un seul fil : une seule bande, sur le fil appelant (même fonction, mêmes octets). Sinon les bandes
## partent sur les autres cœurs ; chacune écrit son propre tableau (aucun tableau partagé n'est écrit par deux fils),
## rangé sous verrou, et rien ne touche à l'arbre de scène.
static func _par_bandes(bande: Callable, n: int) -> PackedByteArray:
	var fils: int = fils_porte()
	if fils <= 1 or n < 64:
		return bande.call(0, n)
	var nb: int = mini(fils * 4, n)
	var morceaux: Array = []
	morceaux.resize(nb)
	var verrou: Mutex = Mutex.new()
	var tache: int = WorkerThreadPool.add_group_task(func(b: int) -> void:
		var r: PackedByteArray = bande.call(b * n / nb, (b + 1) * n / nb)
		verrou.lock()
		morceaux[b] = r
		verrou.unlock(), nb, fils, true, "porte : images du relief")
	WorkerThreadPool.wait_for_group_task_completion(tache)
	var octets: PackedByteArray = PackedByteArray()
	for m in morceaux:
		octets.append_array(m)
	return octets


## Dossier vide pour les fichiers de ce lancement (user://station/<processus>) ; ceux des lancements finis sont
## supprimés. "" si le dossier ne peut pas être créé.
## Un lancement est tenu pour fini quand son témoin `vivant` n'a pas été rafraîchi depuis un jour (il l'est chaque
## minute, voir _enter_tree). OS.is_process_running ne convient pas : il ne connaît que les processus lancés par
## celui-ci, et répondait « fini » pour un autre jeu en cours — dont les fichiers étaient alors effacés (05/12/2026).
const TEMOIN: String = "vivant"
const PEREMPTION_S: float = 86400.0


func _dossier_de_pose() -> String:
	var base: String = "user://station"
	DirAccess.make_dir_recursive_absolute(base)
	var maintenant: float = Time.get_unix_time_from_system()
	for ancien in DirAccess.get_directories_at(base):
		var temoin: String = base.path_join(ancien).path_join(TEMOIN)
		if ancien == str(OS.get_process_id()) or not FileAccess.file_exists(temoin) \
				or maintenant - float(FileAccess.get_modified_time(temoin)) > PEREMPTION_S:
			for f in DirAccess.get_files_at(base.path_join(ancien)):
				DirAccess.remove_absolute(base.path_join(ancien).path_join(f))
			DirAccess.remove_absolute(base.path_join(ancien))
	var dossier: String = base.path_join(str(OS.get_process_id()))
	if DirAccess.make_dir_recursive_absolute(dossier) != OK or not _temoigner(dossier):
		return ""
	return dossier


## Écrit les fichiers [[nom, octets], …] dans le dossier de pose ; false au premier échec. Sur un fil de travail :
## ne touche qu'au disque et aux données passées.
static func _deposer(dossier: String, a_poser: Array) -> bool:
	for e in a_poser:
		var f: FileAccess = FileAccess.open(dossier.path_join(e[0]), FileAccess.WRITE)
		if f == null or not f.store_buffer(e[1]):
			return false
		f.close()
	return true


static func _attendre_pose(p: Array) -> bool:
	if int(p[0]) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(p[0]))
		p[0] = -1
	return bool(p[1][0])


static func _temoigner(dossier: String) -> bool:
	var f: FileAccess = FileAccess.open(dossier.path_join(TEMOIN), FileAccess.WRITE)
	return f != null and f.store_string(str(Time.get_unix_time_from_system()))


func _enter_tree() -> void:
	if not DonneesStation.dossier_pose.is_empty():
		var minuterie: Timer = Timer.new()
		minuterie.wait_time = 60.0
		minuterie.process_mode = Node.PROCESS_MODE_ALWAYS
		minuterie.timeout.connect(_temoigner.bind(DonneesStation.dossier_pose))
		minuterie.autostart = true
		add_child(minuterie)
	if code_refus.is_empty() and DonneesStation.fichiers != null \
			and not (DonneesStation.octets(TrainsDonnees.FICHIER, "").is_empty() and DonneesStation.octets(EdificesDomaine.FICHIER, "").is_empty()):
		var guet: Timer = Timer.new()
		guet.wait_time = 1.0
		guet.autostart = true
		guet.timeout.connect(_poser_trains.bind(guet))
		add_child(guet)
		_guet_trains = guet
	if code_refus.is_empty() and "--depart=domaine" in OS.get_cmdline_user_args() \
			and (DisplayServer.get_name() != "headless" or "--chargement" in OS.get_cmdline_user_args()) \
			and not "--sans-chargement" in OS.get_cmdline_user_args():       # (captures : rien devant l'image)
		_voiler()
	if not _verdict.is_empty():
		print("CIMES_PORTE ", JSON.stringify(_verdict))
	if not code_refus.is_empty():
		push_error("Cimes : station refusée (%s)" % code_refus)
		get_tree().quit(3)


## Trains et édifices de la station (annexes trains.json, edifices.json) : posés dans la scène du jeu dès que son relief
## et son domaine sont prêts.
const TrainsDonnees: GDScript = preload("res://cimes/trains_donnees.gd")
const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")
const EdificesDomaine: GDScript = preload("res://cimes/edifices_domaine.gd")
const Horizon: GDScript = preload("res://cimes/horizon.gd")


var _guet_trains: Timer = null


func _poser_trains(guet: Timer) -> void:
	for n in get_tree().root.get_children():
		var relief: Variant = n.get("relief")
		var domaine: Variant = n.get("domaine")
		if relief != null and domaine != null and bool(relief.get("pret")) and bool(domaine.get("pret")):
			guet.stop()
			guet.queue_free()
			_guet_trains = null
			var trains: Node3D = TrainsDomaine.new()
			n.add_child(trains)
			trains.preparer(n)
			var edifices: Node3D = EdificesDomaine.new()
			n.add_child(edifices)
			edifices.preparer(n)
			var horizon: Node3D = Horizon.new()
			if horizon.preparer(func(nom: String) -> PackedByteArray: return DonneesStation.octets(nom, "")):
				n.add_child(horizon)
			else:
				horizon.free()
			return


## Départ sur le domaine : tant que la station se prépare, le jeu montrerait l'intérieur du premier appareil (la cabine
## d'un funiculaire, souvent) puis un domaine nu qui se remplit. Un écran d'attente le couvre — un téléphérique qui monte
## avec l'avancement, l'étape en cours — jusqu'à ce que relief, remontées, pistes, bâtiments et trains soient posés.
const EcranAttente: GDScript = preload("res://cimes/ecran_attente.gd")
const ETAPES: Dictionary = {
	"relief": ["Relief", "Terrain"], "relief_hd": ["Relief haute définition", "High-definition terrain"], "sol": ["Sol et obstacles", "Ground and obstacles"],
	"remontees": ["Remontées mécaniques", "Ski lifts"], "pistes": ["Pistes et balisage", "Runs and markers"],
	"decor": ["Bâtiments et routes", "Buildings and roads"], "trains": ["Trains et édifices", "Trains and landmarks"],
	"pret": ["Prêt", "Ready"]}
var _voile: CanvasLayer = null
var _relief_client_t: int = 0          # relief prêt, piloté par le programme PC (ms)
var _ecran: Control = null
var _voile_depuis: int = 0
var _pose_depuis: int = 0
var _place_skieur: Vector3 = Vector3.INF
var _sol_vu: bool = false
var _images_posees: int = 0            # images depuis la pose du skieur, trains et édifices prêts
var _bati_max: int = 0
var _fini_depuis: int = 0


func _voiler() -> void:
	_voile = CanvasLayer.new()
	_voile.layer = 120
	_ecran = EcranAttente.new()
	_voile.add_child(_ecran)
	add_child(_voile)
	_voile_depuis = Time.get_ticks_msec()
	OuvertureJeu.fermer()
	set_process(true)


## Derrière l'écran : le sol sous le skieur se construit tout de suite, et le skieur attend à sa place. Sans relief au mètre
## (page web), ce sol vient par morceaux, au fil des images : à une image par seconde, le skieur tombait dessous et le
## joueur arrivait sous la neige (essais du 28/12/2026). Vrai quand le sol est là.
func _sol_du_skieur(sk: Node3D, collisions: Variant) -> bool:
	if not collisions is CollisionsJeu or sk.get("support") != null or sk.get("embarque") == true:
		return true
	var c: CollisionsJeu = collisions
	if _place_skieur == Vector3.INF:
		_place_skieur = sk.global_position
		c.assurer_autour(_place_skieur)
		# (les morceaux de relief les plus proches de lui d'abord, le reste du carré se finit en jeu)
		var pres: Array = []
		var autres: Array = []
		for t in c._taches:
			var args: Array = (t as Callable).get_bound_arguments()
			if (t as Callable).get_method() == &"_terrain" and args.size() > 1 and args[1] is Rect2:
				var r: Rect2 = args[1]
				var q: Vector2 = Vector2(_place_skieur.x, _place_skieur.z)
				pres.append([q.clamp(r.position, r.end).distance_squared_to(q), pres.size(), t])
			else:
				autres.append(t)
		pres.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
		c._taches = pres.map(func(x: Array) -> Callable: return x[2]) + autres
	if sk.global_position.y < _place_skieur.y - 0.5:
		sk.global_position = _place_skieur
		sk.set("velocity", Vector3.ZERO)
	if c._taches.is_empty() or _sol_vu:
		return true
	var rayon: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_place_skieur + Vector3.UP, _place_skieur + Vector3.DOWN * 3.0)
	rayon.exclude = [(sk as CollisionObject3D).get_rid()]
	_sol_vu = not sk.get_world_3d().direct_space_state.intersect_ray(rayon).is_empty()
	if not _sol_vu:
		c._avancer(Time.get_ticks_usec() + int(_tranche * 1000.0))
	return _sol_vu


func _edifices_prets(n: Node) -> bool:
	var ed: Node = n.get_node_or_null("Edifices")
	return ed != null and ed.get("pret") == true


## Part du décor (et du domaine) à chaque image derrière l'écran opaque : ce qui reste d'une image de IMAGE_ECRAN_MS (la cabine de
## l'écran avance encore vingt fois par seconde) ; machine lente, dont l'image dépasse déjà cette durée : la moitié du
## reste de l'image, pour que le décor ne prenne pas des minutes sans figer l'écran. En jeu : 4 ms (DecorPC.TRANCHE_MS),
## dès que tout est prêt, avant que l'écran se lève.
const IMAGE_ECRAN_MS: float = 50.0
## Trains et décor naissent quelques images après la pose du skieur. Sur une machine à une image par seconde, trois secondes
## passaient avant : l'écran se levait sur une station vide.
const IMAGES_ATTENTE: int = 20
const TRANCHE_ECRAN_MAX_MS: float = 60.0
var _hors_tranche: float = 30.0        # durée lissée de l'image sans la part du décor (ms)
var _tranche: float = 4.0


func _tranche_ecran(duree: float) -> int:
	# (une image longue isolée ne compte que pour 200 ms ; la part peut ne pas avoir servi : le reste est au moins 5 ms)
	var reste: float = clampf(duree * 1000.0 - _tranche, 5.0, 200.0)
	_hors_tranche = lerpf(_hors_tranche, reste, 0.2)
	_tranche = clampf(maxf(IMAGE_ECRAN_MS - _hors_tranche, _hors_tranche * 0.5), float(DecorPC.TRANCHE_MS), TRANCHE_ECRAN_MAX_MS)
	return int(_tranche)


func _process(_duree: float) -> void:
	if _voile == null:
		set_process(false)
		return
	var langue: int = 1 if "--langue=en" in OS.get_cmdline_user_args() else 0
	var maintenant: int = Time.get_ticks_msec()
	var fini: bool = maintenant - _voile_depuis > 600000        # (jamais plus de dix minutes)
	for n in get_tree().root.get_children():
		var relief: Variant = n.get("relief")
		if relief == null or n.get("mode_skieur") == null:
			continue
		# avancement par étapes : relief 45 %, sol 12 %, remontées 13 %, pistes 10 %, décor 15 %, trains 5 %
		var p: float = 0.0
		var cle: String = "relief"
		var e: int = int(relief.get("_etape"))
		var tuiles: float = maxf(float((relief.get("_tuiles") as Array).size()), 1.0)
		var k: float = float(relief.get("_k"))
		if relief.get("pret") == true:
			p = 0.45
		else:
			# la préparation (étape 0) avance par paliers ; avec le décor haute définition elle fait l'essentiel de
			# l'attente et prend les deux tiers de la part du relief (l'écran restait à 4 % tout du long, 26/12/2026)
			var hd: bool = relief.get("prepa_hd") == true
			var f0: float = 0.32 if hd else 0.06
			var reste_relief: float = (0.45 - f0) / 0.39
			if e <= 0:
				p = 0.02 + (f0 - 0.02) * clampf(float(relief.get("avance_prepa")) if relief.get("avance_prepa") != null else 0.5, 0.0, 1.0)
				if hd and int(relief.get("prepa_pas")) > 0:
					cle = "relief_hd"
			elif e == 1:
				p = f0 + reste_relief * 0.12 * clampf(k / tuiles, 0.0, 1.0)
			else:
				p = f0 + reste_relief * (0.12 + 0.05 * clampf(k / tuiles, 0.0, 1.0) + 0.22 * clampf(float(relief.get("_pas_fin")) / 8.0, 0.0, 1.0))
		var sk: Variant = n.get("skieur")
		var pose: bool = n.get("mode_skieur") == true and sk != null and sk.get("actif") == true
		var collisions: Variant = n.get("collisions")
		# piloté par le programme PC (--client) : il fait entrer le skieur dehors, comme les autres stations, et
		# l'écran attend sa pose ; resté en cabine (pas de skieur 20 s après le relief), l'écran se lève quand même
		# — sinon il restait à 45 % (essai du 10/12/2026)
		if n.get("client_mode") == true and relief.get("pret") == true and _relief_client_t == 0:
			_relief_client_t = maintenant
		if n.get("client_mode") == true and relief.get("pret") == true and n.get("mode_skieur") != true \
				and maintenant - _relief_client_t > 20000:
			if _fini_depuis == 0:
				_fini_depuis = maintenant
			fini = fini or maintenant - _fini_depuis > 700
			_ecran.set("avancement", 1.0)
			_ecran.set("etape", ETAPES["pret"][langue])
			if relief.get("budget_us") != null:
				relief.set("budget_us", 3000)
			if collisions != null and collisions.get("budget_us") != null:
				collisions.set("budget_us", CollisionsJeu.BUDGET_US)
			if n.get("decor") is DecorPC:
				(n.get("decor") as DecorPC).tranche_ms = DecorPC.TRANCHE_MS
			continue
		if relief.get("pret") == true:
			cle = "sol"
			if collisions != null:
				p += 0.12 * (1.0 if pose else clampf(float(collisions.call("progres")), 0.0, 1.0))
		var reste: bool = false                # quelque chose se prépare encore après la pose du skieur
		if pose:
			if _pose_depuis == 0:
				_pose_depuis = maintenant
			if not _sol_du_skieur(sk as Node3D, collisions):
				reste = true
			var etapes: Array = [["remontees", n.get("remontees"), 0.13], ["pistes", n.get("domaine"), 0.10]]
			for et in etapes:
				if et[1] != null and (et[1] as Object).get("pret") != true:
					if not reste:
						cle = et[0]
					reste = true
				else:
					p += float(et[2])
			# décor (bâtiments par carrés) : sa part suit les carrés restants ; créé peu après le relief
			var decor: Variant = n.get("decor")
			if decor != null and decor.get("pret") != true:
				var a_faire: int = (decor.get("_bati_a_faire") as Dictionary).size() if decor.get("_bati_a_faire") is Dictionary else 0
				_bati_max = maxi(_bati_max, a_faire)
				p += 0.15 * (1.0 - float(a_faire) / float(_bati_max) if _bati_max > 0 else 0.0) * 0.9
				if not reste:
					cle = "decor"
				reste = true
			elif decor != null or not DecorPC.disponible() or (_images_posees > IMAGES_ATTENTE and maintenant - _pose_depuis > 3000):
				p += 0.15
			else:
				reste = true
			var trains: Node = n.get_node_or_null("Trains")
			var edif: Node = n.get_node_or_null("Edifices")          # (posés par étapes, après les trains)
			if (trains != null and trains.get("pret") != true) or (edif != null and edif.get("pret") != true):
				if not reste:
					cle = "trains"
				reste = true
			elif trains != null or _guet_trains == null or (_images_posees > IMAGES_ATTENTE and maintenant - _pose_depuis > 3000):
				p += 0.05
			else:
				reste = true
			_images_posees += 1
			if (trains != null and trains.get("pret") != true) or (edif != null and edif.get("pret") != true):
				_images_posees = 0
			if not reste:
				cle = "pret"
				p = 1.0
		_ecran.set("avancement", p)
		var suite: String = "…" if cle != "pret" else ""
		if cle == "relief_hd":
			suite = " (%d/%d)…" % [int(relief.get("prepa_pas")), ReliefBuilder.PREPA_PAS_HD]
		_ecran.set("etape", ETAPES[cle][langue] + suite)
		# tout est posé : la cabine finit sa montée (une demi-seconde), puis l'écran s'efface
		if pose and not reste:
			if _fini_depuis == 0:
				_fini_depuis = maintenant
			fini = fini or maintenant - _fini_depuis > 700
		elif pose:
			_fini_depuis = 0           # (une étape créée entre-temps : décor né après les trains)
		# derrière l'écran, la fluidité ne compte pas : la préparation prend presque toute l'image
		if relief.get("budget_us") != null:
			relief.set("budget_us", 3000 if fini else 150000)
		if collisions != null and collisions.get("budget_us") != null:
			collisions.set("budget_us", CollisionsJeu.BUDGET_US if (fini or pose) else 100000)
		if n.get("client_mode") != true:
			var part: int = _tranche_ecran(_duree) if _fini_depuis == 0 else DecorPC.TRANCHE_MS
			if n.get("decor") is DecorPC:
				(n.get("decor") as DecorPC).tranche_ms = part
			elif pose and _edifices_prets(n):
				# (en jeu, le décor attend six secondes que l'entrée se calme ; derrière l'écran, rien à attendre — que les
				# trains et les édifices, qui percent le sol où il se pose)
				n.set("_t_decor", 0.0)
			if n.get("domaine") is DomaineSkiable:
				(n.get("domaine") as DomaineSkiable).tranche_us = part * 1000
			for nom_n in ["Trains", "Edifices"]:
				var annexe: Node = n.get_node_or_null(nom_n)
				if annexe != null:
					annexe.set("tranche_us", part * 1000 if _fini_depuis == 0 else 0)
	if fini:
		OuvertureJeu.ouvrir()
		_voile.queue_free()
		_voile = null
		_ecran = null


## F11 : plein écran ↔ fenêtre (le lanceur ouvre le jeu en plein écran). Le moteur, seul, ne gère F11 qu'en vue
## client du PC ; ici le jeu tourne sans lui.
func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_F11:
		return
	var plein: bool = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if plein else DisplayServer.WINDOW_MODE_FULLSCREEN)
	get_viewport().set_input_as_handled()


## Bandes d'un mur, du bas vers le haut (GareFunitel, GareTreillis) ; une bande mal formée est écartée.
static func _bandes_mur(v: Variant) -> Array:
	var l: Array = []
	if not v is Array or (v as Array).size() > 8:
		return l
	for b in v:
		if b is Dictionary and _nombre_dans(b.get("h"), 0.1, 12.0) and (RemonteeKit.COULEURS.has(String(b.get("m", ""))) or String(b.get("m", "")) == "vitre"):
			var q: Dictionary = {"h": float(b["h"]), "m": String(b["m"])}
			if _nombre_dans(b.get("dx"), -3.0, 3.0):
				q["dx"] = float(b["dx"])
			if RemonteeKit.COULEURS.has(String(b.get("cadre", ""))):
				q["cadre"] = String(b["cadre"])
			if _nombre_dans(b.get("pas"), 0.4, 12.0):
				q["pas"] = float(b["pas"])
			if b.get("zig") == true:
				q["zig"] = true
			l.append(q)
	return l


## Beffrois de treillis des gares d'un téléphérique (GareTreillis).
static func _beffrois(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not v is Dictionary:
		return out
	for bout in ["aval", "amont"]:
		var f: Variant = v.get(bout)
		if not f is Dictionary:
			continue
		var e: Dictionary = {}
		for k in ["matiere", "toit_matiere", "sous_toit"]:
			if RemonteeKit.COULEURS.has(String(f.get(k, ""))):
				e[k] = String(f[k])
		for k in ["jambes", "nom"]:
			if f.get(k) is bool:
				e[k] = f[k]
		if _nombre_dans(f.get("couronne"), 0.5, 8.0):
			e["couronne"] = float(f["couronne"])
		if _nombre_dans(f.get("debord"), 0.0, 4.0):
			e["debord"] = float(f["debord"])
		if f.get("casque") is Dictionary:
			var q: Dictionary = {}
			for k in ["mur", "sous_toit", "rive"]:
				if RemonteeKit.COULEURS.has(String(f["casque"].get(k, ""))):
					q[k] = String(f["casque"][k])
			if f["casque"].get("bardage") is bool:
				q["bardage"] = f["casque"]["bardage"]
			e["casque"] = q
		if String(f.get("toit", "")) in GareTreillis.TOITS:
			e["toit"] = String(f["toit"])
		var l: Array = _bandes_mur(f.get("murs"))
		if not l.is_empty():
			e["murs"] = l
		if not e.is_empty():
			out[bout] = e
	return out


## Gares à tapis roulants et rampes (GareTapis) : vitesses bornées, longueurs des tapis, massif, pupitre, pancarte, barre.
static func _trainage(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not v is Dictionary:
		return out
	var bornes: Dictionary = {"convoyage": [0.2, 2.0], "contour": [0.2, 3.0], "bas_lanceur": [1.0, 5.0]}
	for k in bornes:
		if not _nombre_dans(v.get(k), bornes[k][0], bornes[k][1]):
			return {}
		out[k] = float(v[k])
	if float(out["bas_lanceur"]) <= float(out["convoyage"]):
		return {}
	for bout in ["aval", "amont"]:
		var f: Variant = v.get(bout)
		if not f is Dictionary:
			return {}
		var e: Dictionary = {}
		for k in ["montee", "descente"]:
			var l: Array = []
			if f.get(k) is Array and (f[k] as Array).size() <= 6:
				for x in f[k]:
					if _nombre_dans(x, 1.0, 20.0):
						l.append(float(x))
			e[k] = l
		if f.get("massif") is String and String(f["massif"]) in ["moteur", "contrepoids"]:
			e["massif"] = String(f["massif"])
		for q in [["pupitre", 2], ["barre", 3], ["poteaux", 2], ["galets", 2]]:
			var r: Variant = f.get(q[0])
			if r is Array and (r as Array).size() == int(q[1]) and (r as Array).all(func(x: Variant) -> bool: return _nombre_dans(x, -40.0, 60.0)):
				e[q[0]] = (r as Array).map(func(x: Variant) -> float: return float(x))
		var pa: Variant = f.get("panneau")
		if pa is Array and (pa as Array).size() in [2, 3] and (pa as Array).all(func(x: Variant) -> bool: return x is String):
			e["panneau"] = (pa as Array).map(func(x: Variant) -> String: return String(x).left(24))
		out[bout] = e
	return out


## Enveloppes des gares d'un funitel (GareFunitel) : champs connus, bornés, matières du moteur seulement.
static func _halles(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not v is Dictionary:
		return out
	for bout in ["aval", "amont"]:
		var f: Variant = v.get(bout)
		if not f is Dictionary or not String(f.get("forme", "halle")) in GareFunitel.FORMES:
			continue
		var e: Dictionary = {"forme": String(f.get("forme", "halle"))}
		for k in ["murs", "avant", "salle"]:
			var l: Array = _bandes_mur(f.get(k))
			if not l.is_empty():
				e[k] = l
		if e["forme"] == "halle" and not e.has("murs"):
			continue
		for k in ["toit", "charpente", "verriere", "auvent_m", "sol", "sol_voie", "dedans", "quai"]:
			if RemonteeKit.COULEURS.has(String(f.get(k, ""))) or (k == "quai" and String(f.get(k, "")) == "caoutchouc_pastilles"):
				e[k] = String(f[k])
		if String(f.get("interieur", "")) == "beton_1974":
			e["interieur"] = "beton_1974"
		# (funitel : câbles sur des roues dressées, RenvoiFunitel ; halle posée sur la pente ; matières de la fosse)
		if String(f.get("renvoi", "")) == "vertical":
			e["renvoi"] = "vertical"
		for k in ["pied", "sol_fosse", "guide", "rails", "loge_m"]:
			if RemonteeKit.COULEURS.has(String(f.get(k, ""))):
				e[k] = String(f[k])
		for k in ["neige", "porte_cote", "auvent", "coque", "flancs", "vitres", "verriere_ronde"]:
			if f.get(k) is bool:
				e[k] = f[k]
		var bornes: Dictionary = {"debord": [0.0, 3.0], "nom_y": [1.0, 12.0], "nom_px": [0.002, 0.03],
			"faite": [-0.9, 0.9], "fleche": [0.3, 8.0], "salle_haut": [0.0, 8.0]}
		for k in bornes:
			if _nombre_dans(f.get(k), bornes[k][0], bornes[k][1]):
				e[k] = float(f[k])
		if String(f.get("forme_toit", "")) in GareFunitel.FORMES_TOIT:
			e["forme_toit"] = String(f["forme_toit"])
		var dv: Variant = f.get("devant")
		if dv is Dictionary and String(dv.get("forme", "")) in GareFunitel.FORMES_DEVANT and _nombre_dans(dv.get("l"), 2.0, 24.0):
			var d2: Dictionary = {"forme": String(dv["forme"]), "l": float(dv["l"]), "jambes": dv.get("jambes") == true}
			for k in ["m", "poteaux"]:
				if RemonteeKit.COULEURS.has(String(dv.get(k, ""))):
					d2[k] = String(dv[k])
			e["devant"] = d2
		var ailes: Array = _ailes_gare(f.get("ailes"))
		if not ailes.is_empty():
			e["ailes"] = ailes
		# gare portée par des piles en treillis : [haut avant, haut arrière, pied avant, pied arrière, demi-largeur au pied] (m)
		var pt: Variant = f.get("pilotis")
		if pt is Dictionary and pt.get("piles") is Array and (pt["piles"] as Array).size() in range(1, 5):
			var piles: Array = []
			for q in pt["piles"]:
				if q is Array and (q as Array).size() == 5 and (q as Array).all(func(w: Variant) -> bool: return _nombre_dans(w, 0.0, 60.0)):
					piles.append((q as Array).map(func(w: Variant) -> float: return float(w)))
			if not piles.is_empty():
				var mp: String = String(pt.get("m", ""))
				e["pilotis"] = {"piles": piles, "m": mp if RemonteeKit.COULEURS.has(mp) else "blanc_plaque"}
		# gare de départ à l'étage (GareSocle) : rampe [largeur, pente, z du haut], porche [z, z], loge [z, z, saillie],
		# portes de service du socle [z, largeur, hauteur] (m)
		var sc: Variant = f.get("socle")
		if bout == "aval" and sc is Dictionary and _cotes_dans(sc.get("rampe"), [[2.0, 8.0], [0.02, 0.2], [4.0, 40.0]]) \
				and _cotes_dans(sc.get("porche"), [[4.0, 40.0], [6.0, 50.0]]) and float(sc["porche"][0]) >= float(sc["rampe"][2]) and float(sc["porche"][1]) > float(sc["porche"][0]) + 1.0:
			var es: Dictionary = {"m": String(sc.get("m", "")) if RemonteeKit.COULEURS.has(String(sc.get("m", ""))) else "beton", "rampe": _reels(sc["rampe"]), "porche": _reels(sc["porche"])}
			if sc.get("brut") is bool:
				es["brut"] = sc["brut"]
			if _cotes_dans(sc.get("loge"), [[0.0, 40.0], [2.0, 50.0], [1.0, 6.0]]) and float(sc["loge"][1]) > float(sc["loge"][0]) + 1.0:
				es["loge"] = _reels(sc["loge"])
			var ps: Array = []
			if sc.get("portes") is Array and (sc["portes"] as Array).size() <= 8:
				for q in sc["portes"]:
					if _cotes_dans(q, [[0.0, 60.0], [0.6, 8.0], [1.0, 5.0]]):
						ps.append(_reels(q))
			if not ps.is_empty():
				es["portes"] = ps
			e["socle"] = es
		# couloir de tôle devant la halle (GareGalerie) : cotes bornées, matières connues, trois appuis au plus
		var ga: Variant = f.get("galerie")
		if ga is Dictionary and _cotes_dans(ga.get("cotes"), [[6.0, 60.0], [4.0, 9.0], [5.0, 12.0], [0.6, 3.0]]):
			var eg: Dictionary = {"cotes": _reels(ga["cotes"])}
			for k in ["mur", "bout", "dessous", "charpente", "jambes"]:
				eg[k] = String(ga.get(k, "")) if RemonteeKit.COULEURS.has(String(ga.get(k, ""))) else "tole_grise"
			if _nombre_dans(ga.get("ouvert"), 0.0, 20.0):
				eg["ouvert"] = float(ga["ouvert"])
			if ga.get("bandes") is Array and (ga["bandes"] as Array).size() <= 4:
				eg["bandes"] = (ga["bandes"] as Array).filter(func(q: Variant) -> bool: return _cotes_dans(q, [[0.0, 1.0], [0.0, 1.0]]) and float(q[1]) > float(q[0])).map(func(q: Variant) -> Array: return _reels(q))
			for q in ga["etais"] if ga.get("etais") is Array and (ga["etais"] as Array).size() <= 4 else []:
				if _cotes_dans(q, [[0.0, 60.0], [0.0, 60.0]]):
					eg["etais"] = (eg.get("etais", []) as Array) + [_reels(q)]
			for k in ["chevalets", "piles"]:
				var la: Array = []
				if ga.get(k) is Array and (ga[k] as Array).size() <= 3:
					for q in ga[k]:
						if _cotes_dans(q, [[0.0, 60.0], [0.0, 60.0], [0.0, 60.0]]):
							la.append(_reels(q))
				eg[k] = la
			e["galerie"] = eg
		var details: Array = _details_gare(f.get("details"))
		if not details.is_empty():
			e["details"] = details
		var c: Variant = f.get("nom")
		if c is Array and (c as Array).size() == 3 and _nombre_dans(c[0], 0.0, 1.0) and _nombre_dans(c[1], 0.0, 1.0) and _nombre_dans(c[2], 0.0, 1.0):
			e["nom"] = [float(c[0]), float(c[1]), float(c[2])]
		out[bout] = e
	return out


static func _cotes_dans(v: Variant, bornes: Array) -> bool:
	if not v is Array or (v as Array).size() != bornes.size():
		return false
	for i in range(bornes.size()):
		if not _nombre_dans(v[i], bornes[i][0], bornes[i][1]):
			return false
	return true


static func _reels(v: Array) -> Array:
	return v.map(func(w: Variant) -> float: return float(w))


## Équipements de façade d'une gare de funitel : seize au plus, formes et murs connus, cotes bornées.
static func _details_gare(v: Variant) -> Array:
	var out: Array = []
	if not v is Array or (v as Array).size() > 16:
		return out
	var libre: Dictionary = {"y": [0.0, 15.0], "l": [0.3, 40.0], "h": [0.3, 12.0]}
	for a in v:
		if not a is Dictionary or not String(a.get("forme", "")) in GareFunitel.FORMES_DETAIL \
				or not String(a.get("mur", "")) in GareFunitel.MURS_DETAIL or not _nombre_dans(a.get("u"), -1.0, 1.0):
			continue
		var e: Dictionary = {"forme": String(a["forme"]), "mur": String(a["mur"]), "u": float(a["u"])}
		for k in libre:
			if _nombre_dans(a.get(k), libre[k][0], libre[k][1]):
				e[k] = float(a[k])
		if RemonteeKit.COULEURS.has(String(a.get("m", ""))):
			e["m"] = String(a["m"])
		out.append(e)
	return out


## Corps de bâtiment accolés à une gare de funitel : huit au plus, cotes bornées, matières connues.
static func _ailes_gare(v: Variant) -> Array:
	var out: Array = []
	if not v is Array or (v as Array).size() > 8:
		return out
	var oblig: Dictionary = {"x": [-80.0, 80.0], "z": [-80.0, 140.0], "l": [1.0, 60.0], "p": [1.0, 80.0], "h": [1.0, 30.0]}
	var libre: Dictionary = {"angle": [-180.0, 180.0], "y": [-15.0, 10.0], "faite": [-0.9, 0.9], "fleche": [0.3, 8.0], "debord": [0.0, 3.0]}
	for a in v:
		if not a is Dictionary:
			continue
		var e: Dictionary = {"murs": _bandes_mur(a.get("murs"))}
		var bon: bool = not (e["murs"] as Array).is_empty()
		for k in oblig:
			if _nombre_dans(a.get(k), oblig[k][0], oblig[k][1]):
				e[k] = float(a[k])
			else:
				bon = false
		for k in libre:
			if _nombre_dans(a.get(k), libre[k][0], libre[k][1]):
				e[k] = float(a[k])
		if RemonteeKit.COULEURS.has(String(a.get("toit", ""))):
			e["toit"] = String(a["toit"])
		if String(a.get("forme_toit", "")) in GareFunitel.FORMES_TOIT:
			e["forme_toit"] = String(a["forme_toit"])
		for k in ["neige", "ouverte"]:
			if a.get(k) is bool:
				e[k] = a[k]
		# garage de cabines (GareGarage)
		var ga: Variant = a.get("garage")
		if ga is Dictionary and _nombre_dans(ga.get("y"), 0.0, 8.0) and _nombre_dans(ga.get("voies"), 1.0, 6.0) and _nombre_dans(ga.get("cabines"), 0.0, 40.0):
			var eg: Dictionary = {"y": float(ga["y"]), "voies": int(ga["voies"]), "cabines": int(ga["cabines"])}
			if _cotes_dans(ga.get("plein"), [[0.5, 20.0], [1.0, 15.0]]):
				eg["plein"] = _reels(ga["plein"])
				eg["plein_m"] = String(ga.get("plein_m", "")) if RemonteeKit.COULEURS.has(String(ga.get("plein_m", ""))) else "beton"
			e["garage"] = eg
		if bon:
			out.append(e)
	return out


## Fiche de dessin des pylônes d'un funitel (PyloneFunitel) : champs connus et bornés seulement, le reste est écarté.
static func _dessin_pylone(v: Variant, entier: bool) -> Dictionary:
	var e: Dictionary = {}
	if not v is Dictionary:
		return e
	var listes: Dictionary = {"forme": PyloneFunitel.FORMES, "matiere": PyloneFunitel.MATIERES,
		"balcons": ["", "trains", "secours"], "echelle": ["droite", "crinoline", "gainee"], "ferme": ["w", "trapeze"]}
	for k in listes:
		if v.get(k) is String and String(v[k]) in listes[k]:
			e[k] = String(v[k])
	var bornes: Dictionary = {"col": [0.0, 30.0], "rayon": [0.05, 1.2], "panneau": [1.0, 15.0], "poutre": [0.8, 4.0], "debord": [0.0, 3.0], "virole": [1.5, 15.0],
		"pas": [0.3, 1.2], "r_galet": [0.15, 0.40]}
	for k in bornes:
		if _nombre_dans(v.get(k), bornes[k][0], bornes[k][1]):
			e[k] = float(v[k])
	if _nombre_dans(v.get("mailles"), 2.0, 16.0):
		e["mailles"] = int(v["mailles"])
	var mc: Variant = v.get("manchon")
	if mc is Array and (mc as Array).size() == 2 and _nombre_dans(mc[0], 0.1, 2.0) and _nombre_dans(mc[1], 0.5, 15.0):
		e["manchon"] = [float(mc[0]), float(mc[1])]
	for k in ["caisson", "croix", "biais", "matelas", "sans_potence", "plaques", "anemometre", "numero_zero", "bouts", "galets_inclines"]:
		if v.get(k) is bool:
			e[k] = v[k]
	# (grand pylône à cadres : PyloneCadres)
	var jb: Variant = v.get("jambes")
	if jb is Array and (jb as Array).size() == 3 and _nombre_dans(jb[0], 0.4, 2.0) and _nombre_dans(jb[1], 0.5, 15.0) and _nombre_dans(jb[2], 0.5, 15.0):
		e["jambes"] = [float(jb[0]), float(jb[1]), float(jb[2])]
	if v.get("cadres") is Array and (v["cadres"] as Array).size() in [1, 2, 3]:
		var cs: Array = []
		for c0 in v["cadres"]:
			if c0 is Array and (c0 as Array).size() in [4, 5] and (c0 as Array).all(func(q: Variant) -> bool: return _nombre_dans(q, -40.0, 40.0)) \
					and float(c0[1]) > float(c0[3]) + 1.0:
				cs.append((c0 as Array).map(func(q: Variant) -> float: return float(q)))
		if cs.size() == (v["cadres"] as Array).size():
			e["cadres"] = cs
	if e.get("forme", "") == "cadres" and not (e.has("cadres") and e.has("jambes")):
		e.erase("forme")
	for k in ["tete", "fruit"]:
		var c: Variant = v.get(k)
		var lo: float = 0.4 if k == "tete" else 0.0
		var hi: float = 6.0 if k == "tete" else 0.5
		if c is Array and (c as Array).size() == 2 and _nombre_dans(c[0], lo, hi) and _nombre_dans(c[1], lo, hi):
			e[k] = [float(c[0]), float(c[1])]
	if entier and v.get("troncons") is Array and (v["troncons"] as Array).size() <= 32:
		var l: Array = []
		for t in v["troncons"]:
			var f: Dictionary = _dessin_pylone(t, false)
			if f.is_empty():
				continue
			for b in ["de", "a"]:
				if _nombre_dans(t.get(b), 0.0, 20000.0):
					f[b] = float(t[b])
			l.append(f)
		if not l.is_empty():
			e["troncons"] = l
	return e


static func _nombre_dans(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi


## Funitel, train « 8SC » des fiches, écrit [[8, S], [8, C]] dans le paquet (qui ne connaît que S et C) : huit galets sous
## le câble et huit dessus, face à face sur la même longueur (photo du pylône des Marmottes 3), pas l'un après l'autre.
static func _face_a_face(compo: Array, modele: String) -> Array:
	if modele == "cabine_funitel" and compo.size() == 2 and String(compo[0][1]) == "S" and String(compo[1][1]) == "C" \
			and int(compo[0][0]) == int(compo[1][0]):
		return [[2 * int(compo[0][0]), "SC"]]
	return compo
