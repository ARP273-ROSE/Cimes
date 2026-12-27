## Banc des perches « en ligne » (retour d'essai du 27/12/2026 : « les perches des tkd sautent dans tous les sens en
## ligne »). Pendant un tour complet de la boucle, un observateur va et vient le long de la ligne ; à chaque image et pour
## chaque perche dessinée : place de la pince, articulation (relative à la pince), bout (relatif à l'articulation).
## SAUT : variation de vitesse d'une image à l'autre, exprimée en mètres (différence seconde) — un mouvement, même
## rapide, l'a petite ; une pose refaite d'un coup l'a grande. Avec cela, l'angle des perches vides avec la verticale et leur
## vitesse angulaire. Relevé par état (vide, tenue), brin et distance de l'observateur ; plus grands sauts en détail.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_perches_saccades.gd -- --mode=normal --station=X.cimes
##       --lignes=a,b [--vents=0,10,20] [--duree=300] [--pas-variable] [--trace=N [--suivre=I]] [--liste] [--sans-noyau] [--capture=DOSSIER [--ou=0.5]]
## --vents : vent moyen (m/s) ; rafales 1,5 fois plus fortes, en travers de la ligne et le long (cap à 45° de l'axe).
## --pas-variable : images de 1/120 à 1/15 s tirées au sort (graine fixe). --capture : suite de 12 images rapprochées, à
## chaque vent, d'une file de perches vue de côté.
extends SceneTree

const SAUT_MAX: float = 0.07            # m : à 60 images/s, 4 m/s gagnés en une image (sur la jante d'une poulie de virage,
                                        # l'articulation, à 0,45 m du câble, en prend vraiment autant)
const ANGLE_MAX: float = 60.0           # degrés, perche vide en ligne
const PORTEE: float = 700.0

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _debut: int = 0
var _ok: bool = true
var _noms: PackedStringArray = PackedStringArray()
var _vents: Array = [0.0, 10.0, 20.0]
var _duree: float = 0.0
var _variable: bool = false
var _capture: String = ""
var _lg: LigneRemontee = null
var _cam: Camera3D = null
var _iv: int = -1
var _t: float = 0.0
var _fin_t: float = 0.0
var _etat: Dictionary = {}               # i → [P1, P2, J1, J2, B1, B2, tenue, images vues]
var _rel: Dictionary = {}
var _tops: Array = []
var _alea: RandomNumberGenerator = RandomNumberGenerator.new()
var _k_cap: int = -1
var _trace: int = 0                      # --trace=N : N images de la première perche qui saute à moins de 60 m
var _suivi: int = -1
var _ou_cap: float = 0.5                  # --ou=F : place de la vue de capture, part de la longueur
var _cout: int = 0                       # µs passées dans la ligne, et nombre de pas
var _nb_pas: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_noms = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--vents="):
			_vents = Array(a.trim_prefix("--vents=").split(",", false)).map(func(x: String) -> float: return float(x))
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
		elif a.begins_with("--ou="):
			_ou_cap = float(a.trim_prefix("--ou="))
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
		elif a.begins_with("--suivre="):
			_suivi = int(a.trim_prefix("--suivre="))
		elif a.begins_with("--trace="):
			_trace = int(a.trim_prefix("--trace="))
		elif a == "--pas-variable":
			_variable = true
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_debut = Time.get_ticks_msec()
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _finir() -> void:
	print("BANC_PERCHES_SACCADES " + ("OK" if _ok else "ECHEC"))
	_f = -100000000
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _ligne_suivante() -> void:
	_lg = null
	_iv = -1
	if _noms.is_empty():
		_finir()
		return
	var n: String = _noms[0]
	_noms.remove_at(0)
	_main.remontees.set_process(true)
	_lg = _main.remontees._ligne_nommee(n)
	if _lg == null:
		print("[ECHEC] ligne %s absente" % n)
		_ok = false
		_ligne_suivante.call_deferred()
		return
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	if _f < 30:
		return
	var relief: Object = _main.get("relief")
	if relief == null or not relief.pret or (_t0 > 0 and (_main.remontees == null or not _main.remontees.pret)):
		if Time.get_ticks_msec() - _debut > 240000:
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
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 6000.0
		get_root().add_child(_cam)
		_alea.seed = 20261227
		if "--liste" in OS.get_cmdline_user_args():
			for D in RemonteesDonnees.LIGNES:
				if String(D["famille"]).begins_with("perche"):
					print("SACCADES liste %s %s%s" % [D["cle"], D["famille"], " coudé" if bool(D.get("axe_coude", false)) else ""])
		_ligne_suivante()
		return
	if _lg == null:
		return
	if not _lg.pret or not _lg.roule:
		if Time.get_ticks_msec() - _debut > 240000:
			print("[ECHEC] %s : pas prête" % _lg.name)
			_ok = false
			_ligne_suivante()
		return
	if _iv < 0:
		_main.remontees.set_process(false)          # (le banc tient le point de vue et avance la ligne)
		_lg.set_process(false)
		# (qualité figée : l'ajustement automatique changeait de cran en cours de mesure ; --cran=N pour l'imposer)
		_main.perf_manager.set_process(false)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--cran="):
				_main.perf_manager._appliquer(int(a.trim_prefix("--cran=")), "banc")
		_lg.exploitation().hasard = false
		Meteo.actif = true
		Meteo.ignorer_vent = true
		if _lg.etat != "marche":
			_lg.demarrer()
		var tkd: bool = _lg.famille == "perche_debrayable"
		print("SACCADES %s (%s) : %.0f m, %.1f m/s, %d perches, noyau %s, %d pylônes%s" % [_lg.name, _lg.famille, _lg.longueur_h(),
			_lg.vitesse, _lg._vehicules.size(), "non" if tkd or _lg._noyau == null else "oui", _lg.pylones.size(),
			", axe coudé" if _lg.axe_coude else ""])
		_vent_suivant()
		return
	_pas()


func _vent_suivant() -> void:
	_iv += 1
	if _iv >= _vents.size():
		_ligne_suivante()
		return
	var v: float = float(_vents[_iv])
	var z: Vector3 = -_lg.global_transform.basis.z
	var cap: float = rad_to_deg(atan2(z.x, -z.z)) + 45.0
	Meteo.cond.erase("etages")
	Meteo.cond["vent"] = v
	Meteo.cond["rafales"] = 1.5 * v
	Meteo.cond["dir"] = fposmod(cap + 180.0, 360.0)
	_t = 0.0
	_fin_t = _duree if _duree > 0.0 else _lg.longueur_boucle / maxf(_lg.vitesse, 0.5) + 20.0
	_etat.clear()
	_rel = {"img": 0, "nb": {}, "max": {}, "ang": 0.0, "ang_t": 0.0, "dang": 0.0, "pmax": {}, "jmax": 0.0, "ang_l": ""}
	_tops.clear()
	_k_cap = -1


## Observateur : va et vient le long de la ligne à 6 m/s, à 14 m de la montée ; en capture, posté de côté.
func _observateur() -> void:
	var L: float = _lg.longueur_h()
	var d: float = pingpong(_t * 6.0, L)
	if _capture != "":
		d = L * 0.5
	var x: float = _lg._x_brin(true) + _lg.decalage_montee(d)
	var p: Vector3 = _lg.global_transform * Vector3(x + signf(_lg._x_brin(true)) * 14.0, _lg.y_cable(d, true) - 1.0, -d)
	var vise: Vector3 = _lg.global_transform * Vector3(x, _lg.y_cable(minf(d + 18.0, L), true) - 2.0, -minf(d + 18.0, L))
	if _capture != "":
		# (de côté, face à la file : 13 m dehors de la descente, au tiers haut des perches)
		var dc: float = _ou_cap * L
		var xd: float = _lg._x_brin(false) + _lg.decalage_axe(dc)
		var cote: float = signf(_lg._x_brin(false))
		p = _lg.global_transform * Vector3(xd + cote * 13.0, _lg.y_cable(dc, false) - 1.5, -dc)
		p.y = maxf(p.y, (_main.get("relief") as ReliefBuilder).hauteur_sol(p.x, p.z) + 1.7)
		vise = _lg.global_transform * Vector3(xd, _lg.y_cable(dc, false) - 1.5, -dc)
		for c in _main.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	_cam.global_position = p
	_cam.look_at(vise, Vector3.UP)
	if not _cam.current:
		_cam.make_current()
	_lg.point_vue = _lg.global_transform.affine_inverse() * p
	_lg.vue_active = true
	_lg.pas_lod = 1


func _pas() -> void:
	var dt: float = _alea.randf_range(1.0 / 120.0, 1.0 / 15.0) if _variable else 1.0 / 60.0
	_t += dt
	PercheMeca.temps_banc = _t
	# (rallumées par le jeu en cours de route, elles avançaient la ligne une seconde fois par image)
	_main.remontees.set_process(false)
	_lg.set_process(false)
	_observateur()
	var us: int = Time.get_ticks_usec()
	_lg._process(dt)
	_cout += Time.get_ticks_usec() - us
	_nb_pas += 1
	if _t > 12.0:
		_relever(dt)
	if _capture != "":
		_capturer()
	if _t >= _fin_t:
		_rapport()
		_vent_suivant()


func _relever(dt: float) -> void:
	_rel["img"] += 1
	var veh: Array = _lg._vehicules
	for i in range(veh.size()):
		var v: VehiculeRemontee = veh[i][0]
		if v == null or not v.visible or v._bras == null:
			_etat.erase(i)
			continue
		if not _lg._au_magasin.is_empty() and float(_lg._au_magasin[i]) >= 0.0:
			_etat.erase(i)
			continue
		var s: float = float(veh[i][1])
		var loc: Vector3 = _lg.global_transform.affine_inverse() * v.global_position
		var dv: float = Vector2(loc.x - _lg.point_vue.x, loc.z - _lg.point_vue.z).length()
		var p: Vector3 = loc
		var j: Vector3 = v._bras.global_position - v.global_position
		var bout: Vector3 = v.assiette_monde() if v.famille == "perche_debrayable" else v._perche_tige.global_transform * Vector3(0, -VehiculeRemontee.TKE_PERCHE, 0)
		var b: Vector3 = bout - v._bras.global_position
		var tenue: bool = i == _lg.perche_joueur or _lg._tires_tendues.has(i)
		var montee: bool = _lg._cote(loc) == signf(_lg._x_brin(true))
		var zone: String = String(_lg.zone(s)[0])
		if _etat.has(i):
			var e: Array = _etat[i]
			# vitesses de l'image, ramenées à 1/60 s
			var k: float = 1.0 / (60.0 * dt)
			var vp: Vector3 = (p - (e[0] as Vector3)) * k
			var vj: Vector3 = (j - (e[2] as Vector3)) * k
			var vb: Vector3 = (b - (e[4] as Vector3)) * k
			if int(e[7]) >= 1:
				var ap: float = (vp - (e[1] as Vector3)).length()
				var aj: float = (vj - (e[3] as Vector3)).length()
				var ab: float = (vb - (e[5] as Vector3)).length()
				var ou: String = "ligne %s" % ("montée" if montee else "descente") if zone == "ligne" else zone
				var cl: String = "%s, %s, %s" % [ou, "tenue" if tenue and bool(e[6]) else ("vide" if not tenue and not bool(e[6]) else "change"),
					"< 60 m" if dv < 60.0 else ("60-250 m" if dv < 250.0 else "> 250 m")]
				var sb: float = maxf(ab, aj)
				_rel["max"][cl] = maxf(float(_rel["max"].get(cl, 0.0)), sb)
				_rel["pmax"][cl] = maxf(float(_rel["pmax"].get(cl, 0.0)), ap)
				# (au loin : ce qui se voit, un pixel et demi en 1080p sous 75° de champ)
				var seuil: float = maxf(SAUT_MAX, 0.0018 * dv)
				if _trace > 0 and dv < 250.0 and (zone == "ligne" or _suivi == i) and ((sb > seuil or ap > seuil) and _suivi < 0 or _suivi == i):
					_trace -= 1
					_suivi = i
					print("TRACE t %.3f perche %d d %.3f j %s écart %.3f φ %.3f θ %.3f pente %.3f lacet %.4f p %s" % [_t, i, -loc.z, str(j.snappedf(0.001)), v.ecart_tkd,
						v._phi_perche, v.meca_perche.theta if v.meca_perche != null else 0.0, v._pente_tkd, v.global_rotation.y, str(p.snappedf(0.001))])
				if sb > seuil or ap > seuil:
					_rel["nb"][cl] = int(_rel["nb"].get(cl, 0)) + 1
					_retenir(maxf(sb, ap), cl, i, -loc.z, dv, ap, aj, ab, b, e[4], v)
			if zone == "ligne":
				var ang: float = b.angle_to(Vector3.DOWN)
				if tenue:
					_rel["ang_t"] = maxf(_rel["ang_t"], ang)
				else:
					if ang > float(_rel["ang"]):
						_rel["ang"] = ang
						_rel["ang_l"] = "perche %d à %.0f m, %s, à %.0f m de la vue, t %.1f s" % [i, -loc.z, "montée" if montee else "descente", dv, _t]
					if dv < 60.0:
						_rel["dang"] = maxf(_rel["dang"], b.angle_to(e[4]) / dt)
			_etat[i] = [p, vp, j, vj, b, vb, tenue, int(e[7]) + 1]
		else:
			_etat[i] = [p, Vector3.ZERO, j, Vector3.ZERO, b, Vector3.ZERO, tenue, 0]


func _retenir(s: float, cl: String, i: int, d: float, dv: float, ap: float, aj: float, ab: float, b: Vector3, b0: Vector3, v: VehiculeRemontee) -> void:
	# (deux par classe au plus, les plus grands)
	var memes: Array = _tops.filter(func(x: Array) -> bool: return x[1] == cl)
	if memes.size() >= 3:
		memes.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		if float(memes[0][0]) >= s:
			return
		_tops.erase(memes[0])
	var pyl: float = INF
	for q in _lg.pylones:
		if absf(float(q["d"]) - d) < absf(pyl):
			pyl = d - float(q["d"])
	var m: PercheMeca = v.meca_perche
	_tops.append([s, cl, "t %.2f perche %d à %.1f m (pylône à %+.1f), vue à %.0f m : pince %.3f, articulation %.3f, bout %.3f ; angle %.1f° → %.1f°, longueur %.2f → %.2f%s" % [
		_t, i, d, pyl, dv, ap, aj, ab, rad_to_deg(b0.angle_to(Vector3.DOWN)), rad_to_deg(b.angle_to(Vector3.DOWN)), b0.length(), b.length(),
		"" if m == null else " ; θ %.2f φ %.2f/%.2f a %s écart %.2f" % [m.theta, m.phi, v._phi_perche, str(m._acc.snappedf(0.1)), v.ecart_tkd]]])


func _rapport() -> void:
	print("SACCADES %s vent %.0f m/s (rafales %.0f), %.0f s%s : perche vide %.1f° au plus (%.0f°/s à moins de 60 m), tenue %.1f° ; %s" % [_lg.name, _vents[_iv], 1.5 * float(_vents[_iv]),
		_t, ", pas variable" if _variable else "", rad_to_deg(_rel["ang"]), rad_to_deg(_rel["dang"]), rad_to_deg(_rel["ang_t"]), _rel["ang_l"]])
	print("   coût de la ligne : %.0f µs par image" % (float(_cout) / maxi(_nb_pas, 1)))
	_cout = 0
	_nb_pas = 0
	var cles: Array = (_rel["max"] as Dictionary).keys()
	cles.sort()
	for c in cles:
		print("   %-36s perche %.3f m, pince %.3f m, %d sauts" % [c, _rel["max"][c], _rel["pmax"][c], int(_rel["nb"].get(c, 0))])
		if String(c).begins_with("ligne") and int(_rel["nb"].get(c, 0)) > 0:
			_ok = false
	if rad_to_deg(_rel["ang"]) > ANGLE_MAX:
		_ok = false
	_tops.sort_custom(func(x: Array, y: Array) -> bool: return String(x[1]) < String(y[1]) or (x[1] == y[1] and float(x[0]) > float(y[0])))
	for x in _tops:
		print("     %s | %s" % [x[1], x[2]])


func _capturer() -> void:
	if _t < 20.0 or _k_cap >= 12:
		return
	var k: int = int((_t - 20.0) / 0.1)
	if k <= _k_cap:
		return
	_k_cap = k
	if k >= 12:
		_t = _fin_t
		return
	DirAccess.make_dir_recursive_absolute(_capture)
	var img: Image = get_root().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s_v%02d_%02d.png" % [_capture, _lg.name, int(_vents[_iv]), k])
