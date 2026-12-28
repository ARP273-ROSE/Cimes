## Gares à tapis roulants et rampes (GareTapis, réglage « trainage ») : contrôle de ce que le joueur voit.
## Pendant --duree secondes de marche, à chaque image et pour chaque cabine des deux gares :
##   appui       écart entre le dessous de la caisse et le dessus du tapis (posée : moins de 1 cm, ni vide ni traversée)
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
var _pire_vide: float = -1.0
var _pire_traverse: float = -1.0
var _pire_angle: float = 0.0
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


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.get_slice("=", 1)
		elif a.begins_with("--duree="):
			_duree = float(a.get_slice("=", 1))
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
		for e in _lg.trainage._rubans:
			if e[8] == "lanceur":
				_lanceur0.append(e[6])
		_cout()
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
	for i in range(_lg._vehicules.size()):
		var s: float = _lg._vehicules[i][1]
		var z: Array = _lg.zone(s)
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
			for e in tr._rubans:
				if e[8] != "tapis":
					continue
				var q: Vector3 = (e[0] as Node3D).global_transform.affine_inverse() * bas
				if absf(q.x) < 0.5 and q.z > 0.0 and q.z < float(e[2]) and absf(q.y) < 1.5:
					_n_appui += 1
					_pire_vide = maxf(_pire_vide, q.y)
					_pire_traverse = maxf(_pire_traverse, -q.y)
					_pire_angle = maxf(_pire_angle, rad_to_deg(maxf(absf(v.phi), absf(v.psi))))
	for g in par_gare:
		var xs: Array = par_gare[g]
		xs.sort()
		for k in range(1, xs.size()):
			_ecart_min = minf(_ecart_min, float(xs[k]) - float(xs[k - 1]))
	for g in [0, 1]:
		_chaine[0 if float(tr._t_chaine[g]) > 0.0 else 1] += 1
	var t0: int = Time.get_ticks_usec()
	tr.avancer(0.0, _lg.regime(), true, false)
	_us += Time.get_ticks_usec() - t0
	_appels += 1


func _bilan() -> void:
	var tr: RefCounted = _lg.trainage
	_verif("cabine posée sur le tapis", _n_appui > 100 and _pire_vide < 0.01 and _pire_traverse < 0.01, "%d mesures, vide au pire %.1f mm, traversée au pire %.1f mm" % [_n_appui, _pire_vide * 1000.0, _pire_traverse * 1000.0])
	_verif("cabine stable sur le tapis", _pire_angle < 0.3, "angle au pire %.2f°" % _pire_angle)
	_verif("vitesse sur le tapis", _pire_v_tapis < 0.02, "écart au pire %.3f m/s de %.2f" % [_pire_v_tapis, tr.v_tapis])
	_verif("vitesse dans le contour", _v_contour[1] < tr.v_contour + 0.05 and _v_contour[0] > tr.v_tapis - 0.05, "%.2f à %.2f m/s" % _v_contour)
	_verif("lanceur par gravité", _n_energie > 50 and _pire_energie < 0.02, "énergie à %.2f %% près sur %d mesures, %.2f à %.2f m/s en bas" % [_pire_energie * 100.0, _n_energie, _v_bas[0], _v_bas[1]])
	_verif("cabines séparées en gare", _ecart_min > 1.9, "au plus près %.2f m d'axe en axe" % _ecart_min)
	_verif("chaîne anti-retour", _chaine[0] > 0, "en marche %d images sur %d" % [_chaine[0], int(_chaine[0]) + int(_chaine[1])])
	var arret: bool = true
	var k: int = 0
	for e in tr._rubans:
		if e[8] == "lanceur":
			arret = arret and is_equal_approx(float(e[6]), float(_lanceur0[k]))
			k += 1
	_verif("chaîne du lanceur éteinte", arret and k == 2, "%d chaînes, aucune n'a bougé" % k)
	_verif("vitesse de ligne inchangée", _lg.vitesse >= 2.499, "%.2f m/s, %d cabines" % [_lg.vitesse, _lg._vehicules.size()])
	print("COUT mise en marche des tapis d'une gare : %.0f µs par image" % (float(_us) / maxf(_appels, 1)))
	_finir()


func _finir() -> void:
	print("BANC_TRAINAGE " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
