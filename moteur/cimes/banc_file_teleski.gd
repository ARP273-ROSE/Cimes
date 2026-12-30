## Départ des téléskis (retour d'essai du 30/12/2026) : « la file d'attente est mal placée, ils sont dans le réservoir à
## perches » ; « si toutes les perches sont en ligne, montée + descente, le réservoir doit être aux 3/4 vide ».
##   FILE : un corps (cylindre de 0,28 m, 1,8 m de haut) à chaque place de la file, et entre deux places, contre toutes les
##   perches de la gare aval (au magasin, dans la boucle, en marche) et les boîtes de collision de la gare. Le premier,
##   au point de prise, n'est jugé que contre les perches du magasin (celle qui arrive sur lui est la sienne).
##   MAGASIN (TKD) : parc conservé, jamais vide ni plus que ses places, taux de remplissage à l'affluence du moment.
##   PASSAGE : le tracé unique (ParcoursDepart.chemin), de l'entrée évasée à la prise : jour de part et d'autre contre TOUT ce qui est
##   dessiné entre 0,3 et 1,9 m du sol (guides, cabane, poteaux, panneaux, jalons de piste) : 1,2 m de large au moins ; borne au bord.
##   JOUEUR (--joueur) : posé dans la file, il va au départ et prend sa perche.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_file_teleski.gd -- --mode=normal --station=X.cimes
##       [--lignes=a,b] [--duree=20] [--rangs=10] [--joueur] [--heure-jeu=…]
extends SceneTree

const R_CORPS: float = 0.28
const H_CORPS: float = 1.8
const R_PERCHE: float = 0.03

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _ok: bool = true
var _noms: PackedStringArray = PackedStringArray()
var _duree: float = 20.0
var _rangs: int = 10
var _joueur: bool = false
var _occupe: bool = false
var _mauvaises: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_noms = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
		elif a.begins_with("--rangs="):
			_rangs = int(a.trim_prefix("--rangs="))
		elif a == "--joueur":
			_joueur = true
	_debut = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _occupe or _f < 30:
		return
	var relief: Object = _main.get("relief")
	var pret: bool = relief != null and relief.pret and (_t0 == 0 or (_main.remontees != null and _main.remontees.pret))
	if not pret:
		if Time.get_ticks_msec() - _debut > 400000:
			print("[ECHEC] station pas chargée")
			_ok = false
			_finir()
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur:
		return
	_occupe = true
	var n: int = 0
	for e in _main.remontees.lignes.duplicate():
		var lg: LigneRemontee = e[0]
		if not lg.teleski() or not (_noms.is_empty() or String(lg.name) in _noms):
			continue
		_main.aller_a_remontee(lg)
		var t: int = Time.get_ticks_msec()
		while not lg.pret and Time.get_ticks_msec() - t < 180000:
			await process_frame
		if not lg.pret:
			print("[ECHEC] %s pas construite" % lg.name)
			_ok = false
			continue
		await _ligne(lg)
		n += 1
	print("BILAN %d téléskis, %d en défaut" % [n, _mauvaises])
	_ok = _ok and _mauvaises == 0 and n > 0
	_finir()


func _finir() -> void:
	print("BANC_FILE_TELESKI " + ("OK" if _ok else "ECHEC"))
	process_frame.disconnect(_tick)
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _places(lg: LigneRemontee) -> Array:
	var r: Array = []
	for k in range(_rangs * 4 + 1):
		var rg: float = k / 4.0
		var q: Vector3 = lg.global_transform * TeleskiGare.place_file(lg, rg)
		q.y = _main.relief.hauteur_sol(q.x, q.z)
		r.append([rg, q])
	return r


func _ligne(lg: LigneRemontee) -> void:
	var places: Array = _places(lg)
	var tkd: bool = lg.famille == "perche_debrayable"
	# boîtes de la gare
	var pire: float = INF
	var ou: String = ""
	var inv: Transform3D = lg.global_transform.affine_inverse()
	for e in TeleskiGare.new(lg).collisions(true):
		var t: Vector3 = e[0]
		var c: Vector3 = e[1]
		for pl in places:
			var p: Vector3 = inv * (pl[1] as Vector3)
			if p.y > c.y + t.y * 0.5 or p.y + H_CORPS < c.y - t.y * 0.5:
				continue
			var d: float = Vector2(maxf(absf(p.x - c.x) - t.x * 0.5, 0.0), maxf(absf(p.z - c.z) - t.z * 0.5, 0.0)).length() - R_CORPS
			if d < pire:
				pire = d
				ou = "boîte %s, rang %.2f" % [c, pl[0]]
	var libre_boites: float = pire
	pire = INF
	var n0: int = lg._vehicules.size()
	var m_min: int = 100000
	var m_max: int = 0
	var t_ecoule: float = 0.0
	var ou_p: String = ""
	while t_ecoule < _duree:
		await process_frame
		t_ecoule += 1.0 / 60.0
		if tkd:
			var m: int = lg._nb_au_magasin()
			m_min = mini(m_min, m)
			m_max = maxi(m_max, m)
		if int(t_ecoule * 60.0) % 3 != 0:
			continue
		for i in range(lg._vehicules.size()):
			var v: VehiculeRemontee = lg._vehicules[i][0]
			if not is_instance_valid(v) or not v.visible or lg._tires_tendues.has(i):
				continue
			var au_rail: bool = tkd and lg._au_magasin[i] >= 0.0
			if not au_rail and String(lg.zone(lg._vehicules[i][1])[0]) != "gare_aval":
				continue
			var a: Vector3 = v.global_transform * v._bras.position
			var b: Vector3 = v.global_transform * v.bout_perche()
			for pl in places:
				if pl[0] < 1.0 and not au_rail:
					continue
				var q: Vector3 = pl[1]
				var d: float = _ecart(a, b, q)
				if d < pire:
					pire = d
					ou_p = "perche %d %s, rang %.2f" % [i, "au magasin" if au_rail else "dans la boucle", pl[0]]
	var pas: Array = _passage(lg)
	var bon: bool = libre_boites > 0.0 and pire > 0.0 and bool(pas[0])
	var txt: String = ""
	if tkd:
		var cap: int = lg.capacite_magasin()
		var charge: float = LigneRemontee.charge_tkd(OccupationRemontees.taux(lg, true))
		bon = bon and lg._vehicules.size() == n0 and n0 == lg.parc_tkd() and m_min > 0 and m_max <= cap + 1
		txt = " ; magasin %d à %d sur %d places (%.0f %%), parc %d, %d par brin tous les %.1f m, charge %.0f %%, %d à vide" % [m_min, m_max, cap,
			100.0 * m_max / cap, n0, lg.perches_par_brin(), lg.espacement_tkd(), 100.0 * charge, lg._vides_tk.size()]
	if _joueur:
		bon = await _prendre(lg) and bon
	if not bon:
		_mauvaises += 1
	print("LIGNE %-26s %-18s file : %.2f m des boîtes (%s), %.2f m des perches (%s)%s ; %s%s" % [lg.name, lg.famille, libre_boites, ou, pire, ou_p, txt, pas[1], "" if bon else "  <<<"])


## Jour entre un corps debout en q et la perche a → b (négatif : elle le traverse).
func _ecart(a: Vector3, b: Vector3, q: Vector3) -> float:
	var r: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a, b, q + Vector3.UP * R_CORPS, q + Vector3.UP * (H_CORPS - R_CORPS))
	return r[0].distance_to(r[1]) - R_CORPS - R_PERCHE


## Le joueur, posé au troisième rang de la file, monte au départ et prend sa perche.
func _prendre(lg: LigneRemontee) -> bool:
	var rd: RemonteesDomaine = _main.remontees
	var q: Vector3 = lg.global_transform * TeleskiGare.place_file(lg, 1.0)
	q.y = _main.relief.hauteur_sol(q.x, q.z) + 0.1
	_main.skieur.activer(q, 0.0)
	await process_frame
	if not rd._prendre_perche(lg, _main.skieur.global_position):
		print("  JOUEUR %s : le départ ne le prend pas (régime %.2f)" % [lg.name, lg.regime()])
		return false
	var t: float = 0.0
	var saut: float = 0.0
	var t_saut: float = 0.0
	var av: Vector3 = _main.skieur.global_position
	while t < 60.0:
		await process_frame
		t += 1.0 / 60.0
		var p: Vector3 = _main.skieur.global_position
		if p.distance_to(av) > saut:
			saut = p.distance_to(av)
			t_saut = t
		av = p
		if rd.sur_perche() and float(rd._perche_u) > 12.0:
			break
	var ok: bool = rd.sur_perche() and saut < 0.5
	print("  JOUEUR %s : %s en %.1f s, plus grand pas %.2f m par image (à %.2f s)" % [lg.name, "perche prise" if rd.sur_perche() else "PAS DE PERCHE", t, saut, t_saut])
	rd.lacher_perche()
	return ok


const LIBRE: float = 1.2
const Y_BAS: float = 0.3
const Y_HAUT: float = 1.9


## [assez large ?, texte]. Repère de la ligne ; le dernier tronçon (portillon → prise) longe le magasin : 0,3 m de chaque côté.
func _passage(lg: LigneRemontee) -> Array:
	if not ResourceLoader.exists("res://scripts/parcours_depart.gd"):
		return [true, "pas de tracé"]
	var pc: RefCounted = load("res://scripts/parcours_depart.gd").de(lg)
	var ch: PackedVector2Array = PackedVector2Array()
	for q in pc.chemin():
		var w: Vector3 = lg.vers_ligne_aval(Vector3(q.x, 0, q.y))
		ch.append(Vector2(w.x, w.z))
	var inv: Transform3D = lg.global_transform.affine_inverse()
	var cadre: Rect2 = Rect2(ch[0], Vector2.ZERO)
	for q2 in ch:
		cadre = cadre.expand(q2)
	cadre = cadre.grow(3.0)
	var gene: Array = [[INF, "rien", Vector2.ZERO], [INF, "rien", Vector2.ZERO]]
	var y0: Callable = func(p: Vector2) -> float:
		var m: Vector3 = lg.global_transform * Vector3(p.x, 0, p.y)
		return (inv * Vector3(m.x, _main.relief.hauteur_sol(m.x, m.z), m.z)).y
	var pile: Array = [lg]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		if n is VehiculeRemontee or String(n.name).to_lower().contains("cable"):
			continue
		pile.append_array(n.get_children())
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var x: Transform3D = inv * mi.global_transform
		var bb: AABB = x * mi.mesh.get_aabb()
		if not cadre.intersects(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)):
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k in range(0, f.size(), 3):
			_gener(gene, ch, cadre, [x * f[k], x * f[k + 1], x * f[k + 2]], y0, String(n.name))
	# jalons des pistes
	for ip in _main.domaine._piquets if _main.get("domaine") != null else {}:
		for cote in _main.domaine._piquets[ip]:
			for e in cote:
				var j: Vector3 = inv * (e[0] as Vector3)
				_gener(gene, ch, cadre, [j, j + Vector3.UP, j + Vector3(0.02, 2, 0)], y0, "jalon de piste")
	var b: Vector2 = pc.borne()
	var bw: Vector3 = lg.vers_ligne_aval(Vector3(b.x, 0, b.y))
	var d_b: float = Geometry2D.get_closest_point_to_segment(Vector2(bw.x, bw.z), ch[1], ch[2]).distance_to(Vector2(bw.x, bw.z))
	var large: float = 2.0 * float(gene[0][0])
	return [large >= LIBRE and float(gene[1][0]) > 0.28 and d_b < 1.3, "passage de %.2f m (%s en %s), prise à %.2f m (%s en %s), borne à %.2f m du chemin" % [
		large, gene[0][1], (gene[0][2] as Vector2).snappedf(0.1), gene[1][0], gene[1][1], (gene[1][2] as Vector2).snappedf(0.1), d_b]]


## Le plus proche du chemin : [file et entrée, dernier tronçon].
func _gener(gene: Array, ch: PackedVector2Array, cadre: Rect2, t: Array, y0: Callable, nom: String) -> void:
	var c: Vector3 = (t[0] + t[1] + t[2]) / 3.0
	var p: Vector2 = Vector2(c.x, c.z)
	if not cadre.grow(3.0).has_point(p):
		return
	var y: float = y0.call(p)
	if maxf(t[0].y, maxf(t[1].y, t[2].y)) < y + Y_BAS or minf(t[0].y, minf(t[1].y, t[2].y)) > y + Y_HAUT:
		return
	for a in range(3):
		var u: Vector2 = Vector2(t[a].x, t[a].z)
		var v: Vector2 = Vector2(t[(a + 1) % 3].x, t[(a + 1) % 3].z)
		for s in range(3):
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(u, v, ch[s], ch[s + 1])
			var d: float = q[0].distance_to(q[1])
			var g: Array = gene[1 if s == 2 else 0]
			if d < float(g[0]):
				g[0] = d
				g[1] = nom
				g[2] = q[0]
