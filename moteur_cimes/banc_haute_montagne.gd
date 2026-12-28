## Itinéraires de haute montagne et anciennes pistes : carte dézoomée (montrés, cachés), départ d'un itinéraire vu du
## skieur, et relevé du sol le long de chaque tracé (marches infranchissables, bouts hors du relief).
##   godot --path moteur -s cimes/banc_haute_montagne.gd -- --mode=normal --station=X.cimes --nom=Vallée [--remontee=clé] --capture=DOSSIER
## --panneau : seulement le panneau du départ (rendu sans carte graphique : une seule vue).
## --nom : début du nom du tracé regardé (défaut : le plus long) ; --recul=M : distance de la vue d'ensemble (300 m).
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _etape: int = 0
var _t_etape: int = 0
var _sortie: String = ""
var _nom: String = ""
var _recul: float = 300.0
var _k: int = -1
var _panneau: bool = false
var _cam: Camera3D = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_sortie = a.trim_prefix("--capture=")
		elif a.begins_with("--nom="):
			_nom = a.trim_prefix("--nom=").to_lower()
		elif a == "--panneau":
			_panneau = true
		elif a.begins_with("--recul="):
			_recul = float(a.trim_prefix("--recul="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _photo(nom: String) -> void:
	if _sortie != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_sortie)
		get_root().get_texture().get_image().save_png(_sortie.path_join(nom + ".png"))
		print("capture : " + nom)


func _attente() -> bool:
	for n in get_root().find_children("*", "Control", true, false):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("ecran_attente.gd") and (n as Control).is_visible_in_tree():
			return true
	return false


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 120 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _f % 30 != 0 or _f < _t_etape or (_etape == 0 and _attente() and _f < _t0 + 60 * 900):
		return
	var c: CartePistes = _main.commandes_skieur.carte
	match _etape:
		0:
			_bilan(relief)
			if _panneau:
				_cam = Camera3D.new()
				_cam.far = 40000.0
				get_root().add_child(_cam)
				_cam.make_current()
				_etape = 5
			c.visible = true
			c.montrer_haute_montagne(1)
			for i in range(40):
				c.zoomer(1.0 / 1.4)
			if _k >= 0:
				var a: PackedVector2Array = PistesDonnees.axe(_k)
				c.decalage += a[a.size() / 2] - c._centre()
				c._borner()
		1:
			_photo("carte_loin")
			c.montrer_haute_montagne(2)
			c.queue_redraw()
		2:
			_photo("carte_tous")
			c.montrer_haute_montagne(1)
			c.zoomer(4.0)
			if _k >= 0:
				var a: PackedVector2Array = PistesDonnees.axe(_k)
				c.decalage += a[a.size() / 2] - c._centre()
				c._borner()
			c.queue_redraw()
		3:
			_photo("carte_pres")
			c.montrer_haute_montagne(0)
		4:
			_photo("carte_sans")
			c.montrer_haute_montagne(1)
			for etat in [0, 1, 2, 1]:
				c.montrer_haute_montagne(etat)
				var t_us: int = Time.get_ticks_usec()
				c._refaire_fond(c._remontees())
				print("HM carte redessinée, état %d : %.1f ms" % [etat, (Time.get_ticks_usec() - t_us) / 1000.0])
			c.visible = false
			if _k >= 0:
				var a: PackedVector2Array = PistesDonnees.axe(_k)
				_cam = Camera3D.new()
				_cam.far = 40000.0
				get_root().add_child(_cam)
				_vue(relief, a, false)
		5:
			_photo("vue_haut")
			if _k >= 0:
				_vue(relief, PistesDonnees.axe(_k), true)
		6:
			if _panneau:
				c.visible = false
			else:
				_photo("vue_ensemble")
			var dom: Node = _main.domaine
			print("HM panneaux : ", dom.get("n_panneaux_securite"))
			# (triangle DANGER d'une barre s'il y en a un ; sinon le panneau hors-piste le plus proche du départ regardé)
			var pann: Array = dom.get_meta("securite", []).filter(func(e: Array) -> bool: return e[0] == "danger")
			if pann.is_empty() and _k >= 0:
				pann = dom.get_meta("securite", []).filter(func(e: Array) -> bool: return e[0] == "hors_piste")
				var ax: PackedVector2Array = PistesDonnees.axe(_k)
				var loin_de := func(e: Array) -> float: return minf((e[3] as Vector2).distance_to(ax[0]), (e[3] as Vector2).distance_to(ax[ax.size() - 1]))
				pann.sort_custom(func(e: Array, f: Array) -> bool: return loin_de.call(e) < loin_de.call(f))
			if not pann.is_empty() and _cam != null:
				var e: Array = pann[0]
				print("HM panneau ", e[0], " en ", e[1], ", pour ", e[3])
				_cam.look_at_from_position((e[1] as Vector3) - Vector3(e[2].x, 0, e[2].y) * 7.0 + Vector3(0, 1.5, 0), e[1])
		7:
			_photo("danger")
			print("BANC_HAUTE_MONTAGNE OK")
			FinBanc.quitter(self, _main, 0)
			_f = -1000000
			return
	_etape += 1
	_t_etape = _f + (30 if _panneau else 240)


## Vue à hauteur d'yeux au départ (vers le bas), ou de recul au-dessus du bas (vers le haut).
func _vue(relief: Node, a: PackedVector2Array, loin: bool) -> void:
	var haut: Vector2 = a[0]
	var bas: Vector2 = a[a.size() - 1]
	if relief.hauteur_sol(haut.x, haut.y) < relief.hauteur_sol(bas.x, bas.y):
		haut = a[a.size() - 1]
		bas = a[0]
	var vers: Vector2 = a[mini(2, a.size() - 1)] if haut == a[0] else a[maxi(a.size() - 3, 0)]
	if loin:
		var d: Vector2 = (bas - haut).normalized()
		var q: Vector2 = bas + d * _recul
		_cam.look_at_from_position(Vector3(q.x, maxf(relief.hauteur_sol(q.x, q.y), relief.hauteur_sol(bas.x, bas.y)) + _recul * 0.6, q.y),
			Vector3((haut.x + bas.x) * 0.5, (relief.hauteur_sol(haut.x, haut.y) + relief.hauteur_sol(bas.x, bas.y)) * 0.5, (haut.y + bas.y) * 0.5))
	else:
		_cam.look_at_from_position(Vector3(haut.x, relief.hauteur_sol(haut.x, haut.y) + 4.0, haut.y),
			Vector3(vers.x, relief.hauteur_sol(vers.x, vers.y) + 1.0, vers.y))
	_cam.make_current()


func _bilan(relief: Node) -> void:
	var n: int = 0
	var long: float = 0.0
	var marches: int = 0
	var dehors: int = 0
	var l_max: float = 0.0
	var noms: Dictionary = {}
	for k in range(PistesDonnees.PISTES.size()):
		var c: int = PistesDonnees.PISTES[k][1]
		if c != PistesDonnees.HAUTE_MONTAGNE and not PistesPlus.anciennes.has(k):
			continue
		n += 1
		var a: PackedVector2Array = PistesDonnees.axe(k)
		var l: float = 0.0
		var h0: float = relief.hauteur_sol(a[0].x, a[0].y)
		var pire: float = 0.0
		for i in range(a.size() - 1):
			var d: float = a[i].distance_to(a[i + 1])
			l += d
			for u in range(1, maxi(1, int(d / 4.0)) + 1):
				var q: Vector2 = a[i].lerp(a[i + 1], float(u) / maxi(1, int(d / 4.0)))
				if not relief.dans_le_bloc(q.x, q.y):
					dehors += 1
					continue
				var h: float = relief.hauteur_sol(q.x, q.y)
				pire = maxf(pire, h - h0)
				if absf(h - h0) > 12.0:      # (plus de 71° sur 4 m)
					marches += 1
				h0 = h
		long += l
		var nom: String = PistesDonnees.PISTES[k][0]
		noms[nom] = true
		if (_nom != "" and nom.to_lower().begins_with(_nom) or _nom == "") and l > l_max:
			l_max = l
			_k = k
	print("HM tracés %d, noms %d, %.1f km, marches de plus de 12 m sur 4 m : %d, points hors relief : %d, glaciers %d, anciennes %d" % [n,
		noms.size(), long / 1000.0, marches, dehors, PistesPlus.glaciers().size(), PistesPlus.anciennes.size()])
	if _k >= 0:
		print("HM regardé : « %s » %.0f m" % [PistesDonnees.PISTES[_k][0], l_max])
