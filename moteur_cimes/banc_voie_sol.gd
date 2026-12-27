## Voies des trains d'une station contre le relief : chaque ligne parcourue de bout en bout, tous les 5 m.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_voie_sol.gd -- --mode=normal --depart=domaine --station=X.cimes
##       [--ligne=CLÉ] [--cran=4 --relief-fenetre=800]   (comme la page web : maille à 50 m, fenêtre à 25 m)
## Hors tunnel : hauteur du relief AFFICHÉ (hauteur_sol : c'est aussi le sol qui porte le piéton) et du relief à 25 m
## (celui de la fenêtre fine qui suit la caméra, maille à 50 m) au-dessus du dessus du rail, sur l'axe et aux deux
## bords de la caisse ; sol des collisions au mètre (couche du relief) s'il existe ; décor (couche du décor) dans le
## gabarit de la caisse. En tunnel : mètres où le relief coupe le tube (entre la plateforme et la clé de voûte) et où
## il passe dessous (tube à l'air libre).
## Quai en tranchée (volume où le relief n'est ni dessiné ni porteur, ReliefBuilder.volumes_sans_sol) : hauteur_sol y donne
## encore le terrain d'origine, qu'on ne voit pas ; ces mètres sont comptés à part, seul le sol des collisions y compte.
## Sortie : « VOIE clé … » par ligne, « TRONCON … » par tronçon fautif, puis BANC_VOIE_SOL OK / ECHEC (OK : 0 m de voie
## hors tunnel avec le relief au-dessus du rail).
extends SceneTree
const PAS_S: float = 5.0
const TOL: float = 0.02
const CLE_VOUTE: float = 5.0
var _main: Node
var _f: int = 0
var _ok: bool = true


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _arg(nom: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nom + "="):
			return a.substr(nom.length() + 3)
	return ""


func _fin() -> void:
	print("BANC_VOIE_SOL " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	var trains: Node = _main.get_node_or_null("Trains")
	var relief: Object = _main.get("relief")
	if relief == null or not relief.pret:
		if Time.get_ticks_msec() > 60 * 1000 and relief == null:
			print("[ECHEC] station non chargée après une minute")
			_ok = false
			_fin()
		return
	if trains == null or not trains.pret or _main.skieur == null or not _main.skieur.actif:
		if Time.get_ticks_msec() > 6 * 60 * 1000:
			print("[ECHEC] trains non posés après 6 minutes")
			_ok = false
			_fin()
		return
	if _arg("vues") != "":
		var porte: Node = get_root().get_node_or_null("CimesPorte")
		if porte != null and porte.get("_voile") != null:
			return
		_vues_pas(trains)
		return
	process_frame.disconnect(_tick)
	var total: float = 0.0
	for l in trains.lignes:
		if _arg("ligne") != "" and _arg("ligne") != String(l["cle"]):
			continue
		total += _mesurer(trains, relief, l)
	print("TOTAL hors tunnel, relief au-dessus du rail : %.0f m" % total)
	_ok = total < 0.5
	_fin()


## --vues=s:sens:h,… avec --ligne et --sorties : une capture par vue depuis la voie (œil à h m du rail — 2,3 par défaut,
## un voyageur assis —, regard 30 m plus loin dans le sens +1 / −1), nommée vue_<s>.png. Le piéton est tenu sous la
## caméra (le monde se charge autour de lui), la fenêtre fine du relief centrée là.
var _cam: Camera3D = null
var _k_vue: int = -1
var _attente: int = 0


func _vues_pas(trains: Node) -> void:
	var l: Dictionary = {}
	for li in trains.lignes:
		if String(li["cle"]) == _arg("ligne"):
			l = li
	var vues: PackedStringArray = _arg("vues").split(",", false)
	if l.is_empty():
		print("[ECHEC] ligne inconnue")
		_ok = false
		process_frame.disconnect(_tick)
		_fin()
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70.0
		_cam.near = 0.05
		_cam.far = 20000.0
		_main.add_child(_cam)
		_k_vue = 0
		_attente = 0
	var v: PackedStringArray = vues[_k_vue].split(":")
	var sv: float = float(v[0])
	var sens: float = float(v[1]) if v.size() > 1 else 1.0
	var h: float = float(v[2]) if v.size() > 2 else 2.3
	var oeil: Vector3 = trains.point_voie(l, sv, false) + Vector3(0.0, h, 0.0)
	_cam.global_position = oeil
	_cam.look_at(trains.point_voie(l, sv + sens * 30.0, false) + Vector3(0.0, minf(h, 2.3) - 0.3, 0.0), Vector3.UP)
	_cam.make_current()
	ReliefBuilder.cible_fenetre = oeil
	var sk: Node3D = _main.skieur
	sk.global_position = oeil - Vector3(0.0, 1.9, 0.0) + _cam.global_transform.basis.z * 3.0
	sk.set("velocity", Vector3.ZERO)
	_attente += 1
	if _attente < 420:
		return
	DirAccess.make_dir_recursive_absolute(_arg("sorties"))
	get_root().get_texture().get_image().save_png(_arg("sorties").path_join("vue_%d.png" % int(sv)))
	print("VUE %s s = %.0f : percées en place %s" % [l["cle"], sv, str(trains.get("_percees_en_place"))])
	_attente = 0
	_k_vue += 1
	if _k_vue >= vues.size():
		process_frame.disconnect(_tick)
		_fin()


## Tronçons (abscisses fusionnées à 10 m près) d'une liste [s, excès].
func _dire(cle: String, quoi: String, liste: Array) -> float:
	var metres: float = liste.size() * PAS_S
	var k: int = 0
	while k < liste.size():
		var j: int = k
		var pire: float = float(liste[k][1])
		while j + 1 < liste.size() and float(liste[j + 1][0]) - float(liste[j][0]) <= 10.01:
			j += 1
			pire = maxf(pire, float(liste[j][1]))
		print("TRONCON %s, %s : %.0f à %.0f m, jusqu'à %.2f m" % [cle, quoi, liste[k][0], liste[j][0], pire])
		k = j + 1
	return metres


## Le relief n'est-il ni dessiné ni porteur dans tout le gabarit de la voie en `x` (axe et bords, du rail à 2 m) ?
func _perce(trous: Array, x: Transform3D, demi: float) -> bool:
	for u in [-demi, 0.0, demi]:
		for h in [0.05, 2.0]:
			var q: Vector3 = x * Vector3(u, h, 0.0)
			var dedans: bool = false
			for inv in trous:
				var a: Vector3 = ((inv as Transform3D) * q).abs()
				dedans = dedans or (a.x <= 1.0 and a.y <= 1.0 and a.z <= 1.0)
			if not dedans:
				return false
	return true


func _mesurer(trains: Node, relief: Object, l: Dictionary) -> float:
	var ouvr: PackedByteArray = l["ouvr"]
	var demi: float = float(l["desc"]["largeur"]) * 0.5
	var plancher: float = float(l["plancher"])
	var espace: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var boite: BoxShape3D = BoxShape3D.new()
	boite.size = Vector3(demi * 2.0 - 0.2, 2.25, PAS_S)
	var req: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	req.shape = boite
	req.collision_mask = CollisionsJeu.COUCHE_DECOR
	var axe: Array = []          # relief affiché au-dessus du rail, sur l'axe
	var bords: Array = []        # … aux bords de la caisse
	var haut: Array = []         # … au-dessus du plancher de la caisse
	var axe25: Array = []        # relief à 25 m (fenêtre fine) au-dessus du rail
	var bords25: Array = []
	var corps: Array = []        # sol des collisions au mètre au-dessus du rail
	var coupe: Array = []        # tunnel : le relief coupe le tube
	var dessous: Array = []      # tunnel : le relief passe sous la plateforme
	var decor: Dictionary = {}
	var hors: float = 0.0
	var tranchee: Array = []     # le relief d'origine est au-dessus du rail, mais percé là
	var trous: Array = relief.volumes_sans_sol() if relief.has_method("volumes_sans_sol") else []
	var s: float = 0.0
	while s <= float(l["L"]):
		var x: Transform3D = trains._repere_pente(l, s, false)
		var p: Vector3 = x.origin
		var genre: int = ouvr[clampi(int(round(s / trains.PAS)), 0, ouvr.size() - 1)]
		# (seuil d'une tête de tunnel : entre un point sous voûte et le premier point dehors, c'est encore le portail)
		if genre == 0 and (ouvr[clampi(int(floor(s / trains.PAS)), 0, ouvr.size() - 1)] == 1 or ouvr[clampi(int(ceil(s / trains.PAS)), 0, ouvr.size() - 1)] == 1):
			genre = 1
		var e_axe: float = float(relief.hauteur_sol(p.x, p.z)) - p.y
		var e25: float = float(relief.hauteur_ligne(p.x, p.z)) - p.y
		var e_bord: float = -INF
		var e_bord25: float = -INF
		for cote in [-1.0, 1.0]:
			var q: Vector3 = x * Vector3(cote * demi, 0.0, 0.0)
			e_bord = maxf(e_bord, float(relief.hauteur_sol(q.x, q.z)) - q.y)
			e_bord25 = maxf(e_bord25, float(relief.hauteur_ligne(q.x, q.z)) - q.y)
		if genre == 1:
			var e_max: float = maxf(maxf(e_axe, e_bord), maxf(e25, e_bord25))
			var e_min: float = minf(minf(e_axe, e_bord), minf(e25, e_bord25))
			if e_max > -0.17 and e_min < CLE_VOUTE:
				coupe.append([s, e_max])
			elif e_max <= -0.17:
				dessous.append([s, -e_max])
		elif genre == 0:
			hors += PAS_S
			if maxf(maxf(e_axe, e_bord), maxf(e25, e_bord25)) > TOL and _perce(trous, x, demi):
				tranchee.append([s, maxf(e_axe, e_bord)])
				e_axe = -INF
				e_bord = -INF
				e25 = -INF
				e_bord25 = -INF
			if e_axe > TOL:
				axe.append([s, e_axe])
			if e_bord > TOL:
				bords.append([s, e_bord])
			if maxf(e_axe, e_bord) > plancher:
				haut.append([s, maxf(e_axe, e_bord)])
			if e25 > TOL:
				axe25.append([s, e25])
			if e_bord25 > TOL:
				bords25.append([s, e_bord25])
			var r: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 40.0, 0.0), p + Vector3(0.0, 0.03, 0.0), CollisionsJeu.COUCHE_RELIEF)
			var t: Dictionary = espace.intersect_ray(r)
			if not t.is_empty():
				corps.append([s, (t["position"] as Vector3).y - p.y])
		if genre != 1:
			req.transform = x * Transform3D(Basis.IDENTITY, Vector3(0.0, plancher + 1.175, 0.0))
			for h in espace.intersect_shape(req, 8):
				var co: Node = h["collider"] as Node
				if co == null or trains.is_ancestor_of(co):
					continue
				var id: String = String(co.get_path())
				if decor.has(id):
					decor[id][1] = s
				else:
					decor[id] = [s, s]
		s += PAS_S
	print("VOIE %s : %.0f m, dont %.0f m hors tunnel et pont ; relief affiché au-dessus du rail %.0f m sur l'axe, %.0f m aux bords, au-dessus du plancher %.0f m ; relief à 25 m au-dessus du rail %.0f m sur l'axe, %.0f m aux bords ; sol des collisions au mètre au-dessus du rail %.0f m ; tunnel coupé par le relief %.0f m, à l'air libre %.0f m" % [
		l["cle"], l["L"], hors, axe.size() * PAS_S, bords.size() * PAS_S, haut.size() * PAS_S, axe25.size() * PAS_S,
		bords25.size() * PAS_S, corps.size() * PAS_S, coupe.size() * PAS_S, dessous.size() * PAS_S])
	_dire(l["cle"], "relief affiché au-dessus du rail (bords)", bords)
	_dire(l["cle"], "relief à 25 m au-dessus du rail (bords)", bords25)
	_dire(l["cle"], "en tranchée (relief percé, ni dessiné ni porteur)", tranchee)
	_dire(l["cle"], "sol des collisions au-dessus du rail", corps)
	_dire(l["cle"], "tunnel coupé par le relief", coupe)
	_dire(l["cle"], "tunnel à l'air libre, plateforme au-dessus du relief", dessous)
	for id in decor:
		print("DECOR %s, %.0f à %.0f m : %s" % [l["cle"], decor[id][0], decor[id][1], id])
	return maxf(bords.size(), bords25.size()) * PAS_S
