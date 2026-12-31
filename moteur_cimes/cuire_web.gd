## Cuit une station pour la page web : la porte vient de l'ouvrir et de l'authentifier avec la liaison native ; tout
## ce qu'elle a remis au moteur (fichiers du paquet, ou données déduites du cœur) est rangé dans un seul fichier, avec
## l'empreinte SHA-256 de chacun, que la porte recontrôle dans le navigateur (porte.gd, _ouvrir_cuite).
##   godot --headless --path moteur -s res://cimes/cuire_web.gd -- --station=X.cimes [--sortie=res://station_web.cuit]
## Refuse une station non signée, sauf avec --dev (essais).
extends SceneTree


func _process(_duree: float) -> bool:
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	if porte == null or not porte.code_refus.is_empty() or porte.station == null:
		printerr("CUIRE_WEB refus : ", "porte absente" if porte == null else porte.code_refus)
		quit(3)
		return true
	var sortie: String = porte.STATION_CUITE
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--sortie="):
			sortie = mot.trim_prefix("--sortie=")
	if not porte.manques_3d.is_empty():
		printerr("CUIRE_WEB refus : il manque au moteur 3D ", ", ".join(porte.manques_3d))
		quit(4)
		return true
	var noms: PackedStringArray = DonneesStation.noms_poses.duplicate()
	for nom in (DonneesStation.fichiers as Dictionary):
		if not noms.has(nom):
			noms.append(nom)           # (données déduites du cœur : en mémoire seulement)
	noms.sort()
	var contenus: Dictionary = {}
	for nom in noms:
		contenus[nom] = DonneesStation.octets(nom, "")
	# remontées en plusieurs versions : le navigateur ne sait pas déduire une station, chaque choix est donc déduit ici,
	# et seuls les fichiers qui diffèrent de la version par défaut entrent dans la page
	var versions: Dictionary = {}
	if not VersionsRemontees.combinaisons().slice(1).is_empty():
		var defaut: String = VersionsRemontees.signature(VersionsRemontees.posees)
		var groupes: Dictionary = VersionsRemontees.groupes.duplicate(true)
		var autres: Dictionary = {}
		var rang: int = 0
		for choix in VersionsRemontees.combinaisons():
			var s: String = VersionsRemontees.signature(choix)
			if s == defaut:
				continue
			rang += 1
			VersionsRemontees.forcees = choix
			DonneesStation.vider()
			var ded: Dictionary = porte._deduire_3d(porte.station)
			autres[s] = {}
			for nom in ded:
				if not contenus.has(nom) or contenus[nom] != ded[nom]:
					var n_v: String = "version%d.%s" % [rang, nom]
					contenus[n_v] = ded[nom]
					noms.append(n_v)
					autres[s][nom] = n_v
		VersionsRemontees.forcees = {}
		versions = {"groupes": groupes, "autres": autres}
		print("CUIRE_WEB_VERSIONS ", JSON.stringify(autres))
	var entrees: Array = []
	var corps: Array = []
	var total: int = 0
	for nom in noms:
		var contenu: PackedByteArray = contenus[nom]
		var h: HashingContext = HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(contenu)
		entrees.append({"nom": nom, "taille": contenu.size(), "sha256": h.finish().hex_encode()})
		corps.append(contenu)
		total += contenu.size()
	var sommaire: PackedByteArray = JSON.stringify({"station": porte.station.descripteur().get("id", ""),
			"nom": porte.station.descripteur().get("nom_fr", ""),
			"signe": porte.station.est_signe(), "lignes": porte.station.nombre_lignes(), "versions": versions, "fichiers": entrees}, "", false).to_utf8_buffer()     # (ordre du paquet gardé : le premier groupe donne le départ)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sortie.get_base_dir()))
	var f: FileAccess = FileAccess.open(sortie, FileAccess.WRITE)
	if f == null:
		printerr("CUIRE_WEB : impossible d'écrire ", sortie)
		quit(5)
		return true
	f.store_buffer(porte.MAGIE_CUITE.to_ascii_buffer())
	f.store_32(porte.VERSION_CUITE)
	f.store_32(sommaire.size())
	f.store_buffer(porte.sha256(sommaire))
	f.store_buffer(sommaire)
	for c in corps:
		f.store_buffer(c)
	f.close()
	print("CUIRE_WEB ", JSON.stringify({"sortie": sortie.get_file(), "fichiers": entrees.size(), "octets": total,
			"signe": porte.station.est_signe()}))
	quit(0)
	return true
