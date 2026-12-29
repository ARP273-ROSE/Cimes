## Skie un ou plusieurs tracés de bout en bout (haute montagne, anciennes pistes), au pilote automatique du jeu, et
## relève les marches du terrain le long de tous les tracés de couleur 5.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_ski_itineraire.gd -- --mode=normal --station=X.cimes \
##       [--pack-hd=DOSSIER] --nom=Vallée Blanche --nom=Autre [--marches]
## Réussi si le skieur arrive à moins de 30 m du bas sans blocage (60 s sans avancer), sans passer sous le relief et sans
## être reposé ailleurs. Contre-pente ou obstacle : après 8 s sans avancer il déchausse, marche 40 m et rechausse (mètres à
## pied comptés) ; arrêté à pied devant un ressaut, il le contourne de 8 à 32 m, comme le ferait un joueur (détours comptés).
## Un tracé qui remonte après son point bas (retour d'une randonnée) est skié jusqu'au point bas. « --allure=9 » : vitesse visée, m/s. « --depuis=1000 » : départ à cette abscisse (m). « --grille=x0,z0,x1,z1 » : hauteurs du
## sol du jeu tous les 4 m, pour retracer un passage hors du jeu. « --marches » : chaque marche de plus de 12 m sur 4 m, sa place, et la plus petite marche trouvée
## en décalant le tracé de 60 m au plus en travers (petite : tracé décalé ; grande partout : barre du relief).
extends SceneTree

const PAS: float = 12.0
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _noms: Array = []
var _marches: bool = false
var _depuis: float = 0.0
var _derape: bool = false             # en travers de la pente, il freine
var _n_derapes: int = 0
var _cote: float = 1.0
var _trajet: bool = false             # « --trajet » : place du skieur toutes les secondes (x, z), pour juger les écarts hors du jeu
var _places: PackedInt32Array = PackedInt32Array()
var _grille: PackedFloat64Array = PackedFloat64Array()
var _allure: float = 9.0
var _s_pied: float = -1.0           # abscisse où il s'est mis à pied (-1 : à ski)
var _a_pied: float = 0.0
var _pieds: Array = []
var _t_detour: float = 0.0
var _detour: int = 0                # essais de contournement au même endroit
var _detours: Array = []            # [abscisse, écart en travers]
var _coupe: bool = false             # épingle déjà coupée à cet endroit
var _coupes: Array = []
var _rang: int = -1
var _pts: PackedVector2Array = PackedVector2Array()
var _abs: PackedFloat32Array = PackedFloat32Array()
var _i: int = 0
var _t: float = 0.0
var _t_prog: float = 0.0
var _s_max: float = 0.0
var _ecart: float = 0.0
var _dessous: float = 0.0
var _sauts: int = 0
var _v_max: float = 0.0
var _arrets: Array = []
var _avant: Vector3 = Vector3.ZERO
var _echecs: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nom="):
			_noms.append(a.trim_prefix("--nom=").to_lower())
		elif a == "--marches":
			_marches = true
		elif a.begins_with("--grille="):
			_grille = a.trim_prefix("--grille=").split_floats(",")
		elif a.begins_with("--depuis="):
			_depuis = float(a.trim_prefix("--depuis="))
		elif a == "--trajet":
			_trajet = true
		elif a.begins_with("--allure="):
			_allure = float(a.trim_prefix("--allure="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _h(q: Vector2) -> float:
	return _main.relief.hauteur_sol(q.x, q.y)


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
	if _rang < 0:
		if _marches:
			_lister_marches()
		if _grille.size() == 4:
			for iz in range(int((_grille[3] - _grille[1]) / 4.0) + 1):
				var l: PackedStringArray = PackedStringArray()
				for ix in range(int((_grille[2] - _grille[0]) / 4.0) + 1):
					l.append("%.1f" % _h(Vector2(_grille[0] + ix * 4.0, _grille[1] + iz * 4.0)))
				print("GRILLE ", " ".join(l))
		_suivant()
		return
	_suivre()


func _suivant() -> void:
	_rang += 1
	if _rang >= _noms.size():
		print("BANC_SKI_ITINERAIRE %s (%d tracés, %d échecs)" % ["OK" if _echecs == 0 else "ÉCHEC", _noms.size(), _echecs])
		FinBanc.quitter(self, _main, 0 if _echecs == 0 else 1)
		_f = -1000000000
		return
	var mieux: float = 0.0
	var brut: PackedVector2Array = PackedVector2Array()
	for k in range(PistesDonnees.PISTES.size()):
		if String(PistesDonnees.PISTES[k][0]).to_lower().begins_with(_noms[_rang]):
			var a: PackedVector2Array = PistesDonnees.axe(k)
			var l: float = 0.0
			for i in range(a.size() - 1):
				l += a[i].distance_to(a[i + 1])
			if l > mieux:
				mieux = l
				brut = a
	if brut.is_empty():
		print("SKI « %s » : tracé absent" % _noms[_rang])
		_echecs += 1
		_suivant()
		return
	if _h(brut[0]) < _h(brut[brut.size() - 1]):
		brut.reverse()
	var bas: int = 0
	for i in range(brut.size()):
		if _h(brut[i]) < _h(brut[bas]):
			bas = i
	if bas < brut.size() - 1 and _h(brut[-1]) - _h(brut[bas]) > 60.0:
		print("SKI « %s » : skié jusqu'à son point bas, le reste remonte de %.0f m" % [_noms[_rang], _h(brut[-1]) - _h(brut[bas])])
		brut = brut.slice(0, bas + 1)
	_pts = PackedVector2Array([brut[0]])
	_abs = PackedFloat32Array([0.0])
	for i in range(brut.size() - 1):
		var n: int = maxi(1, ceili(brut[i].distance_to(brut[i + 1]) / PAS))
		for u in range(1, n + 1):
			_pts.append(brut[i].lerp(brut[i + 1], float(u) / n))
			_abs.append(_abs[-1] + _pts[-1].distance_to(_pts[-2]))
	while _depuis > 0.0 and _pts.size() > 3 and _abs[1] < _depuis:
		_pts.remove_at(0)
		_abs.remove_at(0)
	var sk: SkieurJoueur = _main.skieur
	if sk.chausse:
		sk.basculer_ski(true)
	var d: Vector2 = _pts[1] - _pts[0]
	sk.activer(Vector3(_pts[0].x, _h(_pts[0]) + 0.05, _pts[0].y), atan2(-d.x, -d.y))
	var refus: String = sk.basculer_ski(true)
	if refus != "":
		print("SKI refus de chausser : " + refus)
	sk.pilote_expert = false
	sk.vitesse_pilote = _allure
	sk.course_auto = true
	_s_pied = -1.0
	_a_pied = 0.0
	_pieds = []
	_detours = []
	_coupes = []
	_coupe = false
	_detour = 0
	_t_detour = 0.0
	_derape = false
	_n_derapes = 0
	_viser(1)
	_i = 0
	_t = 0.0
	_t_prog = 0.0
	_s_max = 0.0
	_ecart = 0.0
	_dessous = 0.0
	_sauts = 0
	_v_max = 0.0
	_arrets = []
	_avant = sk.global_position
	_places = PackedInt32Array()
	print("SKI départ « %s » %.0f m, de %.0f à %.0f (hauteurs du jeu)" % [_noms[_rang], _abs[-1], _h(_pts[0]), _h(_pts[-1])])


## Pente raide prise trop vite : il met les skis en travers et dérape, du côté du tracé, jusqu'à 7 m/s, puis reprend le
## tracé. (Le pilote seul partait à 100 km/h dans un couloir et manquait la suite de 150 à 400 m.)
func _deraper(sk: SkieurJoueur, q: Vector2) -> void:
	if not sk.chausse or _s_pied >= 0.0 or sk.en_vol:
		_derape = false
		return
	var k: int = mini(_i, _pts.size() - 2)
	var axe: Vector2 = (_pts[k + 1] - _pts[k]).normalized()
	var v: float = sk.vitesse_ski()
	if _derape and v < 7.0:
		_derape = false
		_viser(mini(_i + 1, _pts.size() - 1))
	elif not _derape and v > 13.0 and (_h(q - axe * 6.0) - _h(q + axe * 6.0)) / 12.0 > 0.45:
		_derape = true
		_n_derapes += 1
		var trav: Vector2 = axe.orthogonal()
		var e: float = (_pts[k] - q).dot(trav)
		if absf(e) > 3.0:
			_cote = signf(e)
		else:
			_cote = -_cote
		var c: Vector2 = q + trav * _cote * 60.0
		sk.chemin = [Vector3(c.x, 0.0, c.y)]


func _viser(depuis: int) -> void:
	var c: Array = []
	for i in range(depuis, _pts.size()):
		c.append(Vector3(_pts[i].x, 0.0, _pts[i].y))
	_main.skieur.chemin = c


func _suivre() -> void:
	var sk: SkieurJoueur = _main.skieur
	_t += 1.0 / 60.0
	var p: Vector3 = sk.global_position
	var q: Vector2 = Vector2(p.x, p.z)
	# place sur le tracé : le sommet le plus proche, cherché vers l'avant
	var d_min: float = INF
	for i in range(maxi(0, _i - 3), mini(_pts.size(), _i + 12)):
		var d: float = q.distance_to(_pts[i])
		if d < d_min:
			d_min = d
			_i = i
	_ecart = maxf(_ecart, d_min)
	if _trajet and int(_t) != int(_t - 1.0 / 60.0):
		_places.append_array([roundi(q.x), roundi(q.y)])
	sk.vitesse_pilote = _allure if not _epingle(_i) else minf(_allure, 3.5)
	_dessous = maxf(_dessous, _h(q) - p.y)
	_v_max = maxf(_v_max, sk.vitesse_ski())
	if p.distance_to(_avant) > 5.0:
		_sauts += 1
		print("SKI reposé : %s → %s à %.0f m du départ" % [_avant, p, _abs[_i]])
	_avant = p
	_deraper(sk, q)
	if _abs[_i] > _s_max + 2.0:
		_s_max = _abs[_i]
		_t_prog = 0.0
		_t_detour = 0.0
		_detour = 0
		_coupe = false
	else:
		_t_prog += 1.0 / 60.0
		_t_detour += 1.0 / 60.0
	var fini: bool = q.distance_to(_pts[-1]) < 30.0
	if not fini and _t_prog > 150.0:
		_arrets.append([roundf(_abs[_i]), Vector2i(q), snappedf(sk.vitesse_ski(), 0.1), sk.chausse])
	if not fini and _arrets.is_empty() and not sk.a_terre():
		if _s_pied >= 0.0 and sk.chausse:
			sk.basculer_ski(true)       # (déchaussage refusé en glissant : réessayé, sinon il « marche » à ski et repart en arrière)
		var plus_bas: int = mini(_i + 5, _pts.size() - 1)
		if _s_pied < 0.0 and sk.chausse and _t_prog > 8.0 and not _coupe and _h(q) - _h(_pts[plus_bas]) > 6.0:
			# (épingle dans une pente régulière : il la coupe à ski, une fois par endroit, au lieu de descendre à pied)
			_coupe = true
			_t_prog = 0.0
			_coupes.append(roundi(_abs[_i]))
			_viser(plus_bas)
		elif _s_pied < 0.0 and sk.chausse and _t_prog > 8.0:
			_s_pied = _abs[_i]
			_t_detour = 0.0
			sk.basculer_ski(true)
			sk.tolerance_chemin = 2.0
			_viser(mini(_i + 1, _pts.size() - 1))
		elif _s_pied >= 0.0 and (_abs[_i] > _s_pied + 40.0 \
				or (_abs[_i] > _s_pied + 4.0 and _h(q) - _h(_pts[mini(_i + 2, _pts.size() - 1)]) > 6.0)):
			# (40 m plus loin, ou dès que ça redescend franchement : on ne descend pas une pente raide à pied)
			_a_pied += _abs[_i] - _s_pied
			_pieds.append(roundi(_s_pied))
			_s_pied = -1.0
			sk.tolerance_chemin = 0.35
			sk.basculer_ski(true)
			_viser(mini(_i + 1, _pts.size() - 1))
		elif _s_pied >= 0.0 and _t_detour > 14.0 and _detour < 8:
			# (à pied et arrêté : il contourne, à droite puis à gauche, de plus en plus large)
			var e: float = (8.0 + 8.0 * (_detour / 2)) * (1.0 if _detour % 2 == 0 else -1.0)
			var k: int = mini(_i + 2, _pts.size() - 2)
			var cote: Vector2 = (_pts[k + 1] - _pts[k]).normalized().orthogonal() * e
			_detour += 1
			_t_detour = 0.0
			_detours.append([roundi(_abs[_i]), e])
			_viser(mini(_i + 4, _pts.size() - 1))
			sk.chemin.push_front(Vector3(_pts[k].x + cote.x, 0.0, _pts[k].y + cote.y))
			sk.chemin.push_front(Vector3(q.x + cote.x, 0.0, q.y + cote.y))
		elif sk.chemin.is_empty() or (_s_pied < 0.0 and not sk.chausse):
			if _s_pied < 0.0 and not sk.chausse:
				sk.basculer_ski(true)
			_viser(mini(_i + 1, _pts.size() - 1))
	if fini or not _arrets.is_empty() or _t > 5400.0:
		var bon: bool = fini and _dessous < 1.0 and _sauts == 0
		_echecs += 0 if bon else 1
		print("SKI %s « %s » : %.0f m sur %.0f en %.0f s, vitesse au plus %.0f km/h, écart au tracé au plus %.0f m, sous le relief au plus %.2f m, dérapages %d, reposé %d fois, à pied %.0f m (depuis %s), épingles coupées %s, détours %s, blocage %s" % [
			"ARRIVÉ" if bon else "ÉCHEC", _noms[_rang], _abs[_i], _abs[-1], _t, _v_max * 3.6, _ecart, _dessous, _n_derapes, _sauts, _a_pied, _pieds, _coupes, _detours, _arrets])
		if _trajet:
			print("TRAJET « %s » %s" % [_noms[_rang], _places])
		_suivant()


## Virage de plus de 80° dans les 50 m : il freine avant, comme un joueur (lancé, il filait 70 m trop bas).
func _epingle(i0: int) -> bool:
	for i in range(maxi(1, i0 - 1), mini(i0 + 5, _pts.size() - 2)):
		if absf((_pts[i] - _pts[i - 1]).angle_to(_pts[i + 2] - _pts[i + 1])) > 1.4:
			return true
	return false


func _marche_en(a: Vector2, b: Vector2, h_max: float = 0.0) -> float:
	# plus grande marche sur 4 m entre a et b
	var n: int = maxi(1, int(a.distance_to(b) / 4.0))
	for u in range(n):
		h_max = maxf(h_max, absf(_h(a.lerp(b, float(u + 1) / n)) - _h(a.lerp(b, float(u) / n))))
	return h_max


func _lister_marches() -> void:
	for k in range(PistesDonnees.PISTES.size()):
		if int(PistesDonnees.PISTES[k][1]) != PistesDonnees.HAUTE_MONTAGNE:
			continue
		var a: PackedVector2Array = PistesDonnees.axe(k)
		var s: float = 0.0
		var dernier: float = -1000.0
		for i in range(a.size() - 1):
			var l: float = a[i].distance_to(a[i + 1])
			var n: int = maxi(1, int(l / 4.0))
			var dir: Vector2 = (a[i + 1] - a[i]).normalized()
			for u in range(n):
				var q0: Vector2 = a[i].lerp(a[i + 1], float(u) / n)
				var q1: Vector2 = a[i].lerp(a[i + 1], float(u + 1) / n)
				var dh: float = _h(q1) - _h(q0)
				var ici: float = s + l * float(u) / n
				if absf(dh) <= 12.0 or ici - dernier < 40.0:
					continue
				dernier = ici
				var m: Vector2 = (q0 + q1) * 0.5
				var mieux: Array = [INF, 0.0]
				for e in range(-15, 16):
					var c: Vector2 = m + dir.orthogonal() * (e * 4.0)
					var v: float = _marche_en(c - dir * 40.0, c + dir * 40.0)
					if v < mieux[0] - 0.05 * absf(e * 4.0) / 4.0:
						mieux = [v, e * 4.0]
				var prof: PackedStringArray = PackedStringArray()
				for e in range(-5, 6):
					prof.append("%.0f" % _h(m + dir * (e * 8.0)))
				print("MARCHE « %s » n° %d à %.0f m (x %.0f z %.0f) : %+.1f m sur 4 m, pente sur 40 m %.0f°, meilleure place à %+.0f m en travers : %.1f m ; profil tous les 8 m : %s" % [
					PistesDonnees.PISTES[k][0], k, ici, m.x, m.y, dh, rad_to_deg(atan(absf(_h(m + dir * 20.0) - _h(m - dir * 20.0)) / 40.0)),
					mieux[1], mieux[0], " ".join(prof)])
			s += l
