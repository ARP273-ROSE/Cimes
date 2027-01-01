## Gares à tapis roulants et rampes (GareTapis, réglage « trainage ») : contrôle de ce que le joueur voit.
## Pendant --duree secondes de marche, à chaque image et pour chaque cabine des deux gares :
##   appui       écart entre le dessous de la caisse et la bande, tous les 5 cm du plat (moins de 3 mm, ni vide ni traversée) ;
##               galets enfoncés sous elle, effort de leurs ressorts ; bande remontée derrière ; pente de l'entrée
##   vitesse     distance parcourue / temps, comparée au tapis (0,6 m/s), au contour, au bas du lanceur
##   balancement angle de la caisse posée ; écart entre deux cabines voisines (jamais l'une dans l'autre)
##   énergie     dans la descente : v² / 2 + g h constant (gravité seule), à 2 % près
##   gestes      chaîne anti-retour en marche après un débrayage, chaîne du lanceur toujours arrêtée
## et le coût : triangles des pièces, temps de la mise en marche des tapis.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_trainage.gd -- --mode=normal --station=X.cimes --version=CLÉ --ligne=CLÉ [--duree=90]
extends SceneTree

const G: float = 9.81
var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _duree: float = 90.0
var _delai: float = 1200.0
var _f: int = 0
var _debut: int = -1
var _attente: int = 0
var _ok: bool = true
var _avant: Dictionary = {}
var _n_appui: int = 0
var _n_caisse: int = 0
var _pire_vide: float = -1.0
var _pire_traverse: float = -1.0
var _pire_angle: float = 0.0
var _enfonce: Vector2 = Vector2(99.0, -99.0)     # course des galets sous la caisse (m)
var _effort: Vector2 = Vector2(1.0e9, 0.0)       # N sous une caisse
var _galets_n: Vector2i = Vector2i(99, 0)
var _pire_pente: float = 0.0
var _pire_saut: float = 0.0                      # vitesse d'enfoncement d'un galet (m/s)
var _total: Vector2 = Vector2(1.0e9, 0.0)        # N, tous tronçons ensemble, jonctions comprises
var _total_avant: Dictionary = {}
var _pire_a_coup: float = 0.0                    # N d'une image à la suivante
var _doubles: int = 0                            # images où la caisse porte sur deux tronçons à la fois
var _par_lieu: Dictionary = {}                    # cabines par lieu, cumulées sur les images
var _n_images: int = 0
var _trous: int = 0                              # images où la caisse, entre deux bandes, ne touche rien
var _h_avant: Dictionary = {}
var _pire_v_tapis: float = 0.0
var _v_contour: Array = [99.0, 0.0]
var _v_bas: Array = [99.0, 0.0]
var _pire_energie: float = 0.0
var _n_energie: int = 0
var _ecart_min: float = 1.0e9
var _chaine: Array = [0, 0]              # images [en marche, arrêtée]
var _lanceur0: Array = []
var _us: int = 0
var _appels: int = 0
var _cran: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.get_slice("=", 1)
		elif a.begins_with("--duree="):
			_duree = float(a.get_slice("=", 1))
		elif a.begins_with("--cran="):
			_cran = int(a.get_slice("=", 1))       # (appareil à deux marches : 2 = grande vitesse ; 2 min de jeu pour refaire les écarts)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, bon: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]   " if bon else "[ECHEC]", nom, detail])
	_ok = _ok and bon


func _tick() -> void:
	_f += 1
	if _attente == 0:
		_attente = Time.get_ticks_msec()
	if _debut < 0 and Time.get_ticks_msec() - _attente > _delai * 1000.0:
		_verif("ligne construite", false, "pas prête après %d s" % int(_delai))
		_finir()
		return
	var relief = _main.get("relief")
	if _f < 60 or relief == null or not relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees._ligne_nommee(_cle)
		if _lg == null:
			_verif("ligne trouvée", false, _cle)
			_finir()
			return
		_main.aller_a_remontee(_lg)
	if not _lg.pret:
		return
	if _debut < 0:
		_debut = _f
		if _lg.trainage == null:
			_verif("réglage « trainage » lu", false, "absent")
			_finir()
			return
		for c in _lg.trainage.chaines:
			if not c.arrivee:
				_lanceur0.append(c.avance)
		_cout()
		if _cran > 0:
			_lg.regler_cran(_cran)
			_debut += 7200
	if _f < _debut + 300:
		return
	_mesurer(1.0 / 60.0)
	if _f > _debut + 300 + int(_duree * 60.0):
		_bilan()


func _cout() -> void:
	var tri: int = 0
	var objets: int = 0
	for n in _lg.find_children("Trainage*", "Node3D", true, false):
		if not String(n.name) in ["TrainageAval", "TrainageAmont"]:
			continue
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			var me: Mesh = (m as MultiMeshInstance3D).multimesh.mesh if m is MultiMeshInstance3D else ((m as MeshInstance3D).mesh if m is MeshInstance3D else null)
			if me == null:
				continue
			objets += me.get_surface_count()
			tri += int(me.get_faces().size() / 3.0) * ((m as MultiMeshInstance3D).multimesh.instance_count if m is MultiMeshInstance3D else 1)
	print("COUT tapis, rails, rampes, massifs des deux gares : %d triangles, %d surfaces" % [tri, objets])
	for n in _lg.find_children("Garage*", "Node3D", true, false):
		var tg: int = 0
		var so: int = 0
		for m in n.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null:
				so += (m as MeshInstance3D).mesh.get_surface_count()
				tg += int((m as MeshInstance3D).mesh.get_faces().size() / 3.0)
		if tg > 0:
			print("COUT garage : %d triangles, %d surfaces" % [tg, so])


func _mesurer(dt: float) -> void:
	var tr: RefCounted = _lg.trainage
	var par_gare: Dictionary = {}
	_n_images += 1
	for i in range(_lg._vehicules.size()):
		var s: float = _lg._vehicules[i][1]
		var z: Array = _lg.zone(s)
		_par_lieu[z[0]] = int(_par_lieu.get(z[0], 0)) + 1
		var cle: String = str(i)
		if z[0] == "ligne":
			_avant.erase(cle)
			continue
		var x: float = z[1]
		var l: float = z[2]
		if not par_gare.has(z[0]):
			par_gare[z[0]] = []
		(par_gare[z[0]] as Array).append(x)
		var v: Node3D = _lg._vehicules[i][0]
		var vit: float = -1.0
		if _avant.has(cle) and x > float(_avant[cle]):
			vit = (x - float(_avant[cle])) / dt
		_avant[cle] = x
		var u: float = minf(x, l - x)
		if vit >= 0.0 and _lg.regime() > 0.999:
			if u > tr.X_TAPIS + 2.5 and u < _lg.l_gare:
				_pire_v_tapis = maxf(_pire_v_tapis, absf(vit - tr.v_tapis))
			elif u > _lg.l_gare + 1.5:
				_v_contour = [minf(_v_contour[0], vit), maxf(_v_contour[1], vit)]
			elif x > l * 0.5 and u > tr.X_PLAT + 0.3 and u < tr.X_RAMPE - 0.5:
				var e: float = vit * vit * 0.5 + G * tr.hauteur(u + vit * dt * 0.5)
				var e0: float = tr.v_tapis * tr.v_tapis * 0.5 + G * tr.rampe
				_pire_energie = maxf(_pire_energie, absf(e / e0 - 1.0))
				_n_energie += 1
				if u < tr.X_PLAT + 0.45:
					_v_bas = [minf(_v_bas[0], vit), maxf(_v_bas[1], vit)]
		if u > tr.X_TAPIS + 1.5 and u < _lg.l_gare - 1.0 and v.is_visible_in_tree():
			var caisse: Node3D = v.find_child("Caisse", true, false)
			if caisse == null:
				continue
			var bas: Vector3 = caisse.global_transform * Vector3(0, -2.17, 0)
			var touche: bool = false
			var f_tot: float = 0.0
			var troncons: int = 0
			for e in tr._bandes:
				var q: Vector3 = (e[0] as Node3D).global_transform.affine_inverse() * bas
				var l_b: float = e[3]
				if absf(q.x) > 0.5 or absf(q.y) > 1.5 or q.z < -tr.DEMI_FOND or q.z > l_b + tr.DEMI_FOND:
					continue
				var touche_b: bool = false
				for k in range((e[1] as MultiMeshInstance3D).multimesh.instance_count / int(e[12])):
					var zf: float = tr.PAS + k * float(e[4])
					if absf(zf - q.z) < tr.DEMI_FOND + tr.RACCORD:
						f_tot += maxf(tr.hauteur_libre(zf, l_b, e[4], e[11]) - tr.hauteur_bande(zf, l_b, e[4], e[8], e[11]), 0.0) * tr.RAIDEUR
				for k in range(24):
					var zz: float = q.z + lerpf(-tr.DEMI_FOND, tr.DEMI_FOND, k / 23.0)
					if zz < 0.0 or zz > l_b:
						continue
					var h: float = tr.hauteur_bande(zz, l_b, e[4], e[8], e[11])
					_pire_traverse = maxf(_pire_traverse, h - q.y)
					if tr.hauteur_libre(zz, l_b, e[4], e[11]) >= 0.0:
						touche = true
						touche_b = true
						_n_appui += 1
						_pire_vide = maxf(_pire_vide, q.y - h)
				troncons += int(touche_b)
				if q.z > 1.3 and q.z < l_b - 1.3:
					var f: float = 0.0
					var ng: int = 0
					for k in range((e[1] as MultiMeshInstance3D).multimesh.instance_count / int(e[12])):
						var zg: float = tr.PAS + k * float(e[4])
						var c: float = tr.hauteur_libre(zg, l_b, e[4], e[11]) - tr.hauteur_bande(zg, l_b, e[4], e[8], e[11])
						if absf(zg - q.z) < tr.DEMI_FOND:
							ng += 1
							_enfonce = Vector2(minf(_enfonce.x, c), maxf(_enfonce.y, c))
						if absf(zg - q.z) < tr.DEMI_FOND + tr.RACCORD:
							f += c * tr.RAIDEUR
					_effort = Vector2(minf(_effort.x, f), maxf(_effort.y, f))
					_galets_n = Vector2i(mini(_galets_n.x, ng), maxi(_galets_n.y, ng))
			_n_caisse += 1
			_doubles += int(troncons > 1)
			_total = Vector2(minf(_total.x, f_tot), maxf(_total.y, f_tot))
			if _total_avant.has(i) and vit >= 0.0:
				_pire_a_coup = maxf(_pire_a_coup, absf(f_tot - float(_total_avant[i])))
			_total_avant[i] = f_tot
			if not touche:
				_trous += 1
			_pire_angle = maxf(_pire_angle, rad_to_deg(maxf(absf(v.phi), absf(v.psi))))
	for e in tr._bandes:
		var cle_b: int = (e[0] as Object).get_instance_id()
		var l_e: float = e[3]
		var hs: PackedFloat64Array = []
		for k in range(int(l_e / 0.05)):
			hs.append(tr.hauteur_bande(k * 0.05, l_e, e[4], e[8], e[11]))
			if k > 0:
				_pire_pente = maxf(_pire_pente, absf(hs[k] - hs[k - 1]) / 0.05)
		if _h_avant.has(cle_b):
			for k in range(hs.size()):
				_pire_saut = maxf(_pire_saut, absf(hs[k] - _h_avant[cle_b][k]) / dt)
		_h_avant[cle_b] = hs
	for g in par_gare:
		var xs: Array = par_gare[g]
		xs.sort()
		for k in range(1, xs.size()):
			_ecart_min = minf(_ecart_min, float(xs[k]) - float(xs[k - 1]))
	for c in tr.chaines:
		if c.arrivee and c.suivie:
			_mesurer_chaine(c)
	var t0: int = Time.get_ticks_usec()
	tr.avancer(0.0, _lg.regime(), true, false)
	_us += Time.get_ticks_usec() - t0
	_appels += 1


var _avance_avant: Dictionary = {}
var _dents: Array = [0, 0, 0]            # dents repliées par une cabine, prises, dents basculées
var _arrivees: int = 0
var _pire_prise: float = 0.0
var _pire_dent: float = 0.0
var _brins: Vector2i = Vector2i(999, 999)


## Chaîne d'arrivée : ce que la dernière image a dessiné. La plaque (épaisse de 12 mm) ne traverse aucune dent, la dent qui
## pousse la touche.
func _mesurer_chaine(c: RefCounted) -> void:
	var av: Array = _avance_avant.get(c, [c.avance, c.cabine, c.comptes])
	_chaine[0 if absf(float(c.avance) - float(av[0])) > 1e-5 else 1] += 1
	if c.cabine != int(av[1]) and c.cabine >= 0:
		_arrivees += 1
	_avance_avant[c] = [c.avance, c.cabine, c.comptes.duplicate()]
	for k in range(3):
		_dents[k] += int(c.comptes[k]) - int(av[2][k])
	var dessous: int = 0
	var dessus: int = 0
	var z: float = INF
	var u: float = 0.0
	if c.cabine >= 0:
		u = float(_lg._vehicules[c.cabine][1]) - _lg.s_gare(c.aval, 0.0)
		z = (c._inv * c._plaque(u)).z
	var pres: float = INF
	for k in range(c._n):
		var t: Transform3D = c.poses[k]
		dessous += int(absf(t.origin.y) < 0.01)
		dessus += int(absf(t.origin.y - 2.0 * c.R) < 0.01)
		if absf(t.origin.y) > 0.01 or absf(t.origin.z - z) > 0.4:
			continue
		if u > c.U0 + 0.1 and u < c.U1 - 0.1:
			pres = minf(pres, absf(z - c.EP - t.origin.z))
			# lame de la dent, en coupe : de l'axe à la pointe, contre le haut de la plaque
			for q in range(20):
				var p: Vector3 = t * Vector3(0, -c.DENT * q / 19.0, 0)
				if p.y < -c._haut(z):
					_pire_dent = maxf(_pire_dent, minf(0.5 * VehiculeRemontee.Cabine1974.EP_PLAQUE + 0.008 - absf(p.z - z), -c._haut(z) - p.y))
	_brins = Vector2i(mini(_brins.x, dessous), mini(_brins.y, dessus))
	var pr: Array = _lg.trainage.prise(_lg.vitesse)
	if u > float(pr[1]) + 0.05 and u < c.U1 - 0.3:
		_pire_prise = maxf(_pire_prise, pres)


func _bilan() -> void:
	var tr: RefCounted = _lg.trainage
	_verif("cabine posée sur le tapis", _n_appui > 100 and _pire_vide < 0.003 and _pire_traverse < 0.001, "%d points, vide au pire %.1f mm, traversée au pire %.1f mm" % [_n_appui, _pire_vide * 1000.0, maxf(_pire_traverse, 0.0) * 1000.0])
	_verif("cabine toujours portée d'une bande à l'autre", _trous == 0, "%d images sans contact sur %d" % [_trous, _n_caisse])
	_verif("effort continu aux jonctions", _total.x > 100.0 and _pire_a_coup < 40.0, "%.0f à %.0f N sous une caisse, %.0f N au plus d'une image à l'autre, %d images sur deux tronçons" % [_total.x, _total.y, _pire_a_coup, _doubles])
	_verif("galets enfoncés sous la caisse", _enfonce.x > 0.015 and _galets_n.x >= 2, "%d à %d galets, course %.0f à %.0f mm, effort %.0f à %.0f N" % [_galets_n.x, _galets_n.y, _enfonce.x * 1000.0, _enfonce.y * 1000.0, _effort.x, _effort.y])
	_verif("entrée sans choc", _pire_pente < 0.15 and _pire_saut < 0.15, "pente de la bande %.1f %% au pire, galet à %.0f mm/s au plus" % [_pire_pente * 100.0, _pire_saut * 1000.0])
	_verif("cabine stable sur le tapis", _pire_angle < 0.3, "angle au pire %.2f°" % _pire_angle)
	_verif("vitesse sur le tapis", _pire_v_tapis < 0.02, "écart au pire %.3f m/s de %.2f" % [_pire_v_tapis, tr.v_tapis])
	_verif("vitesse dans le contour", _v_contour[1] < tr.v_contour + 0.05 and _v_contour[0] > tr.v_tapis - 0.05, "%.2f à %.2f m/s" % _v_contour)
	_verif("lanceur par gravité", _n_energie > 50 and _pire_energie < 0.02, "énergie à %.2f %% près sur %d mesures, %.2f à %.2f m/s en bas" % [_pire_energie * 100.0, _n_energie, _v_bas[0], _v_bas[1]])
	_verif("cabines séparées en gare", _ecart_min > 1.9, "au plus près %.2f m d'axe en axe" % _ecart_min)
	_verif("chaîne anti-retour", _chaine[0] > 0 and _chaine[1] > 0, "en marche %d images sur %d" % [_chaine[0], int(_chaine[0]) + int(_chaine[1])])
	_verif("dents passées", _dents[0] >= 3 * _dents[1] and _dents[1] > 0, "%d dents repliées et %d prises pour %d cabines arrivées" % [_dents[0], _dents[1], _arrivees])
	_verif("prise : une par cabine, la dent contre la plaque", absi(_dents[1] - _arrivees) <= 2 and _pire_prise < 0.02, "dent à %.0f mm de la plaque au pire pendant la poussée" % (_pire_prise * 1000.0))
	_verif("aucune dent dans la plaque", _pire_dent < 0.012, "%.0f mm au pire" % (_pire_dent * 1000.0))
	_verif("dents sur les deux brins", _brins.x >= 15 and _brins.y >= 15, "%d au moins dessous, %d dessus" % [_brins.x, _brins.y])
	var arret: bool = true
	var k: int = 0
	for c in tr.chaines:
		if not c.arrivee:
			arret = arret and is_equal_approx(float(c.avance), float(_lanceur0[k]))
			k += 1
	_verif("chaîne du lanceur éteinte", arret and k == 2, "%d chaînes, aucune n'a bougé" % k)
	_verif("vitesse de ligne tenue", _lg.vitesse >= 2.499 and absf(_lg.vitesse_reelle - _lg.vitesse) < 0.05 and (_cran == 0 or _lg.cran == _cran), "%.2f m/s, câble à %.2f, %d cabines" % [_lg.vitesse, _lg.vitesse_reelle, _lg._vehicules.size()])
	var lieux: PackedStringArray = PackedStringArray()
	for z in _par_lieu:
		lieux.append("%s %.1f" % [z, float(_par_lieu[z]) / maxf(_n_images, 1)])
	print("CABINES %d au total, en moyenne : %s ; boucle %.0f m" % [_lg._vehicules.size(), ", ".join(lieux), _lg.longueur_boucle])
	print("COUT mise en marche des tapis d'une gare : %.0f µs par image" % (float(_us) / maxf(_appels, 1)))
	_finir()


func _finir() -> void:
	print("BANC_TRAINAGE " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
