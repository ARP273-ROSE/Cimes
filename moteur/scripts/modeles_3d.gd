class_name Modeles3D
## Modèles 3D importés (res://modeles/, GLB allégés, sans texture, sans marque ni logo ni inscription), en deux variantes
## du même nom de fichier :
##   res://modeles/complet/NOM.glb — PC : détail d'origine ou presque (seul l'inutile retiré : logos, intérieurs cachés,
##       débris), niveaux de détail automatiques à l'import pour la distance ;
##   res://modeles/leger/NOM.glb — page web et iPad (et PC allégé) : allègement pièce par pièce selon la surface.
## La page web n'embarque pas les versions complètes (filtre d'export « modeles/complet/* » du préréglage Web).
## Chaque surface porte le nom d'une matière du moteur (« caisse », « vitre », « acier »…), remplacée au chargement.

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


## Variante à charger : la légère sur la page web et en mode allégé, sinon la complète si elle est là.
static func chemin(nom: String) -> String:
	var leger: String = "res://modeles/leger/%s.glb" % nom
	if OS.has_feature("web") or PerfManager.allege:
		return leger
	var complet: String = "res://modeles/complet/%s.glb" % nom
	return complet if ResourceLoader.exists(complet) else leger


## Maillages du modèle, par nom de nœud (partagés ; chargés une fois, sous verrou : les lignes se bâtissent sur des fils).
static func maillages(nom: String) -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _cache.get(nom, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var sc: PackedScene = load(chemin(nom))
	if sc != null:
		var inst: Node = sc.instantiate()
		var pile: Array = [inst]
		while not pile.is_empty():
			var n: Node = pile.pop_back()
			pile.append_array(n.get_children())
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				res[String(n.name)] = (n as MeshInstance3D).mesh
		inst.free()
	_verrou.lock()
	if not _cache.has(nom):
		_cache[nom] = res
	res = _cache[nom]
	_verrou.unlock()
	return res


## Copie d'un maillage dont chaque surface reçoit la matière `matiere.call(nom_de_surface)` (nom de la matière du GLB).
static func habiller(m: Mesh, matiere: Callable) -> ArrayMesh:
	var am: ArrayMesh = (m as ArrayMesh).duplicate() as ArrayMesh
	for k in range(am.get_surface_count()):
		var m0: Material = am.surface_get_material(k)
		am.surface_set_material(k, matiere.call(m0.resource_name if m0 != null else ""))
	return am
