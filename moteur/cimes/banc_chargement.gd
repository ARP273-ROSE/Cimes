## Temps de chargement d'une station, étape par étape, sans écran.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_chargement.gd -- --mode=normal --depart=domaine \
##       --station=X.cimes [--pack-hd=dossier --hd-niveau=2 --hd-complet]
## --hd-complet : les calculs du décor haute définition réservés à l'affichage (pyramide, normales, photo, forêt) sont
## faits quand même, pour les chronométrer. Machine à 4 fils : `taskset -c 0-3` devant godot.
## --sans-flux : couches de normales et de photo toutes en mémoire avant l'envoi (ancien chemin, pour comparer).
## --tranches : sans écran, domaine et remontées posés par tranches comme avec un écran (sinon d'un trait : une image
## de plusieurs secondes qui n'existe pas en jeu) ; le banc attend alors qu'ils soient prêts pour compter les gels.
## --capture=dossier : avec écran, écrit dossier/chargement.png 600 images après la pose du skieur.
## --empreinte : condensats du sol (grille à 25 m, grille fine sur 256 rangées ou toutes avec --empreinte-pleine, mailles fines), des normales, de la
## photo et de la forêt, pour vérifier qu'un changement du chargement ne change rien au résultat.
## Sortie : « ETAPE … » à chaque changement d'étape du relief, « GEL … » pour toute image de plus de 1 s (écran d'attente
## figé), « RELIEF_PRET … » avec le détail des temps du relief, « CHARGEMENT … » à la pose du skieur (par tranches : « SKIEUR … » à sa pose, « CHARGEMENT … » quand domaine et remontées sont prêts), puis BANC_CHARGEMENT_OK.
extends SceneTree
var _main: Node
var _t0: int = 0
var _t: int = 0
var _f: int = 0
var _etape: int = -1
var _pas_fin: int = -1
var _pret: bool = false
var _gels: int = 0
var _pire: int = 0
var _capture: String = ""
var _tranches: bool = false
var _skieur_dit: bool = false
var _fini_dit: bool = false
var _image_capture: int = -1
func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_t = _t0
	ReliefFin.garder_couches = "--empreinte" in OS.get_cmdline_user_args()
	_tranches = "--tranches" in OS.get_cmdline_user_args() or DisplayServer.get_name() != "headless"
	ReliefBuilder.tranches_forcees = "--tranches" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
func _tick() -> void:
	_f += 1
	var t: int = Time.get_ticks_msec()
	if t - _t > 1000:
		_gels += 1
		print("GEL %d ms à %d ms (image %d)" % [t - _t, t - _t0, _f])
	_pire = maxi(_pire, t - _t)
	_t = t
	var r: Variant = _main.get("relief")
	if r != null and not _pret:
		var e: int = int(r.get("_etape"))
		var pf: int = int(r.get("_pas_fin"))
		if e != _etape or pf != _pas_fin:
			_etape = e
			_pas_fin = pf
			print("ETAPE relief %d.%d à %d ms" % [e, pf, t - _t0])
		if r.get("pret") == true:
			_pret = true
			var d: Dictionary = r.get("temps_ms")
			var noms: Array = d.keys()
			noms.sort_custom(func(a, b) -> bool: return float(d[a]) > float(d[b]))
			var parts: PackedStringArray = PackedStringArray()
			for nom in noms:
				parts.append("%s %.0f" % [nom, float(d[nom])])
			print("RELIEF_PRET %d ms ; détail (ms) : %s" % [t - _t0, " · ".join(parts)])
			if "--empreinte" in OS.get_cmdline_user_args():
				_empreinte(r)
	if _image_capture >= 0:
		# (avec écran : une vue du décor dix secondes après la pose du skieur, pour le regarder)
		if _f >= _image_capture:
			DirAccess.make_dir_recursive_absolute(_capture)
			var err: int = get_root().get_texture().get_image().save_png(_capture.path_join("chargement.png"))
			print("CAPTURE %s : %d" % [_capture.path_join("chargement.png"), err])
			quit(0)
		return
	if _main.get("mode_skieur") == true and _main.get("skieur") != null and _main.get("skieur").get("actif") == true:
		if _tranches and not _fini_dit:
			# (par tranches, le skieur est posé avant la fin du domaine et des remontées : les gels se comptent jusqu'au bout)
			var d: Variant = _main.get("domaine")
			var rm: Variant = _main.get("remontees")
			if d == null or rm == null or d.get("pret") != true or rm.get("pret") != true:
				if not _skieur_dit:
					_skieur_dit = true
					print("SKIEUR actif à %d ms (image %d)" % [t - _t0, _f])
				if t - _t0 < 1400000:
					return
		_fini_dit = true
		print("CHARGEMENT %d ms jusqu'au %s (image %d), %d gels de plus de 1 s, pire image %d ms, mémoire %d Mo" % [
			t - _t0, "domaine et aux remontées prêts" if _skieur_dit else "skieur actif", _f, _gels, _pire,
			int(OS.get_static_memory_peak_usage() / 1048576)])
		print("BANC_CHARGEMENT_OK")
		if _capture == "" or DisplayServer.get_name() == "headless":
			quit(0)
		_image_capture = _f + 600
	elif t - _t0 > 1400000:
		print("BANC_CHARGEMENT_ECHEC : skieur jamais posé")
		quit(1)



static func _md5(morceaux: Array) -> String:
	var c: HashingContext = HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	for m in morceaux:
		var o: PackedByteArray = m
		var q: int = 0
		while q < o.size():          # (par tranches : un condensat ne prend pas plus de 2 Go d'un coup)
			c.update(o.slice(q, mini(q + 268435456, o.size())))
			q += 268435456
	return c.finish().hex_encode()


func _empreinte(r: Object) -> void:
	print("EMPREINTE sol25 %s" % _md5([(r.get("_h") as PackedFloat32Array).to_byte_array()]))
	var fin: Object = r.get("fin")
	if fin == null:
		return
	# (couches de textures : gardées par ReliefFin.garder_couches au lieu d'être rendues après leur envoi à la carte)
	var gardees: Array = fin.get("couches_gardees")
	print("EMPREINTE normales %d %s" % [(gardees[0] as Array).size(), _md5(gardees[0])])
	print("EMPREINTE photo %d %s" % [(gardees[1] as Array).size(), _md5(gardees[1])])
	var hn: PackedFloat32Array = fin.get("_hn")
	var nj: int = ReliefFin.NJ
	var ni: int = ReliefFin.NI
	var rangs: Array = []
	# (--empreinte-pleine : toutes les rangées, dix secondes de plus sur un grand domaine)
	var nr: int = ni if "--empreinte-pleine" in OS.get_cmdline_user_args() else 256
	for q in range(nr):
		var i: int = int(float(q) * (ni - 1) / float(nr - 1))
		rangs.append(hn.slice(i * nj, (i + 1) * nj).to_byte_array())
	print("EMPREINTE fin %d x %d %s ; mailles %s" % [nj, ni, _md5(rangs), _md5([fin.get("_fine")])])
	var pyr: Array = []
	for o in fin.get("pyramide"):
		pyr.append((o as PackedFloat32Array).to_byte_array())
	print("EMPREINTE pyramide %d %s" % [pyr.size(), _md5(pyr)])
	var arbres: Array = []
	var nb: int = 0
	for c in fin.get("_cases_arbres"):
		arbres.append((c[3] as PackedFloat32Array).to_byte_array())
		nb += int(c[2])
	print("EMPREINTE foret %d cases %d arbres %s" % [arbres.size(), nb, _md5(arbres)])
