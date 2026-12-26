## Temps de chargement d'une station, étape par étape, sans écran.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_chargement.gd -- --mode=normal --depart=domaine \
##       --station=X.cimes [--pack-hd=dossier --hd-niveau=2 --hd-complet]
## --hd-complet : les calculs du décor haute définition réservés à l'affichage (pyramide, normales, photo, forêt) sont
## faits quand même, pour les chronométrer. Machine à 4 fils : `taskset -c 0-3` devant godot.
## --empreinte : condensats du sol (grille à 25 m, grille fine sur 256 rangées, mailles fines), des normales, de la
## photo et de la forêt, pour vérifier qu'un changement du chargement ne change rien au résultat.
## Sortie : « ETAPE … » à chaque changement d'étape du relief, « GEL … » pour toute image de plus de 2 s (écran d'attente
## figé), « RELIEF_PRET … » avec le détail des temps du relief, « CHARGEMENT … » à la pose du skieur, puis BANC_CHARGEMENT_OK.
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
func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_t = _t0
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)
func _tick() -> void:
	_f += 1
	var t: int = Time.get_ticks_msec()
	if t - _t > 2000:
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
			# (couches de textures : avant leur départ vers la carte graphique, à la création des maillages)
			if e == 1 and "--empreinte" in OS.get_cmdline_user_args() and r.get("fin") != null:
				var fin: Object = r.get("fin")
				print("EMPREINTE normales %d %s" % [(fin.get("_couches_normales") as Array).size(), _md5(fin.get("_couches_normales"))])
				var ortho: Array = (fin.get("_couches_ortho") as Array).slice(2)
				print("EMPREINTE photo %d %s" % [ortho.size(), _md5(ortho)])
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
	if _main.get("mode_skieur") == true and _main.get("skieur") != null and _main.get("skieur").get("actif") == true:
		print("CHARGEMENT %d ms jusqu'au skieur actif (image %d), %d gels de plus de 2 s, pire image %d ms, mémoire %d Mo" % [
			t - _t0, _f, _gels, _pire, int(OS.get_static_memory_peak_usage() / 1048576)])
		print("BANC_CHARGEMENT_OK")
		quit(0)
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
	var hn: PackedFloat32Array = fin.get("_hn")
	var nj: int = ReliefFin.NJ
	var ni: int = ReliefFin.NI
	var rangs: Array = []
	for q in range(256):
		var i: int = int(float(q) * (ni - 1) / 255.0)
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
