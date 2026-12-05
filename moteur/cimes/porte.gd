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
	var domaine: PackedByteArray = ouverte.donnees_moteur("domaine.json")
	if domaine.is_empty():
		DonneesStation.vider()       # (station sans exception : les données d'un autre lieu ne lui servent pas)
	elif not DonneesStation.charger_texte(domaine.get_string_from_utf8(), "moteur/domaine.json du paquet"):
		# (données refusées par leur schéma : la station est refusée, on ne lance pas un lieu à moitié décrit)
		return "donnees_moteur"
	# (l'emprise du relief suit les données qui viennent d'être chargées)
	ReliefDonnees.prendre()
	ReliefLointainDonnees.prendre()
	ReliefFin.caler()
	station = ouverte
	# fichiers de la station : les petits gardés en mémoire, tous déposés dans un dossier propre à ce lancement pour
	# les lecteurs qui ouvrent un fichier (relief fin, décor…). Déposés à chaque lancement depuis le paquet qui vient
	# d'être vérifié : rien n'est relu d'un lancement précédent.
	var dossier: String = _dossier_de_pose()
	if dossier.is_empty():
		return "es"
	var fichiers: Dictionary = {}
	var noms: PackedStringArray = PackedStringArray()
	for nom in ouverte.noms_moteur():
		var contenu: PackedByteArray = ouverte.donnees_moteur(nom)
		if not String(nom).is_valid_filename():
			continue
		var f: FileAccess = FileAccess.open(dossier.path_join(nom), FileAccess.WRITE)
		if f == null or not f.store_buffer(contenu):
			return "es"
		f.close()
		noms.append(nom)
		if contenu.size() <= MEMOIRE_MAX:
			fichiers[nom] = contenu
	# pack haute définition : gros fichiers à côté du paquet, admis seulement si leur bordereau signé (pack_hd.cimes,
	# dans le même dossier) les reconnaît un par un. Refusé : le jeu tourne sans le pack.
	var pack: String = ReliefFin.dossier_pack()
	if FileAccess.file_exists(pack.path_join("relief.pnhd")):
		var debut: int = Time.get_ticks_msec()
		var code_pack: String = ouverte.verifier_pack(pack.path_join("pack_hd.cimes"), ProjectSettings.globalize_path(pack),
				CLES_PUBLIQUES, developpement)
		pack_hd = {"ok": code_pack.is_empty(), "code": code_pack, "ms": Time.get_ticks_msec() - debut}
		if not code_pack.is_empty():
			DonneesStation.pack_hd_refuse = true
			push_error("Cimes : pack haute définition refusé (%s), le jeu continue sans lui" % code_pack)
	for requis in ENTREES_3D:
		if not noms.has(requis) and requis != "domaine.json" or (requis == "domaine.json" and domaine.is_empty()):
			manques_3d.append(requis)
	DonneesStation.dossier_pose = dossier
	DonneesStation.noms_poses = noms
	DonneesStation.fichiers = fichiers
	_verdict = {"ok": true, "station": station.descripteur().get("id", ""), "signe": station.est_signe(),
			"lignes": station.nombre_lignes(), "fils": profil["fils_en_vigueur"]}
	if not pack_hd.is_empty():
		_verdict["pack_hd"] = pack_hd
	_verdict["moteur_3d"] = manques_3d.is_empty()
	return ""


## Dossier vide pour les fichiers de ce lancement (user://station/<processus>) ; ceux des lancements finis sont
## supprimés. "" si le dossier ne peut pas être créé.
func _dossier_de_pose() -> String:
	var base: String = "user://station"
	DirAccess.make_dir_recursive_absolute(base)
	for ancien in DirAccess.get_directories_at(base):
		if not ancien.is_valid_int() or not OS.is_process_running(ancien.to_int()):
			for f in DirAccess.get_files_at(base.path_join(ancien)):
				DirAccess.remove_absolute(base.path_join(ancien).path_join(f))
			DirAccess.remove_absolute(base.path_join(ancien))
	var dossier: String = base.path_join(str(OS.get_process_id()))
	if DirAccess.make_dir_recursive_absolute(dossier) != OK:
		return ""
	for f in DirAccess.get_files_at(dossier):
		DirAccess.remove_absolute(dossier.path_join(f))
	return dossier


func _enter_tree() -> void:
	if not _verdict.is_empty():
		print("CIMES_PORTE ", JSON.stringify(_verdict))
	if not code_refus.is_empty():
		push_error("Cimes : station refusée (%s)" % code_refus)
		get_tree().quit(3)
