## Banc du télésiège fixe qui passe par-dessus une crête (TelesiegeCrete) et de sa gare alpha (GareAlpha).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_crete.gd -- --mode=normal --station=X --ligne=CLÉ [--ancienne=CLÉ2]
## 1. tracé : une ligne, câble à hauteur de quai au sommet, pylônes au bord du replat ; 2. un tour et demi de câble : assis
## seulement entre chaque gare et le sommet, vide ensuite, une seule vitesse, arrêt et reprise communs ; 3. le joueur, depuis
## chaque gare : levé au quai du sommet ; s'il se retient : arrêt de la ligne, puis descente, et la ligne repart ; 4. carte,
## panneaux ; 5. nœuds et triangles. `--ancienne` : station d'avant (deux lignes) : les deux doivent s'ouvrir et marcher.
## `--temoin` : ligne ordinaire, relevé du pas de chaque siège sur un tour ; `--allege` : version allégée.
extends SceneTree

var _main: Node = null
var _lg: LigneRemontee = null
var _cle: String = ""
var _ancienne: String = ""
var _temoin: bool = false
var _f: int = 0
var _f0: int = 0
var _etape: int = 0
var _t: float = 0.0
var _ok: bool = true
var _essais: Array = []
var _e: int = -1
var _x_max: float = -INF
var _arret_vu: bool = false
var _retenu: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ligne="):
			_cle = a.trim_prefix("--ligne=")
		if a.begins_with("--ancienne="):
			_ancienne = a.trim_prefix("--ancienne=")
		if a == "--temoin":
			_temoin = true
		if a == "--allege":
			PerfManager.allege = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK]    " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _fin() -> void:
	_etape = 99
	print("BANC_CRETE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _compter(n: Node) -> Array:
	var out: Array = [0, 0, 0]
	for c in [n] + n.find_children("*", "", true, false):
		out[0] += 1
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var m: Mesh = (c as MeshInstance3D).mesh
			out[1] += m.get_surface_count()
			out[2] += m.get_faces().size() / 3
	return out


func _nommee(cle: String) -> LigneRemontee:
	for e in _main.remontees.lignes:
		if String(e[0].name) == cle:
			return e[0]
	return null


func _tick() -> void:
	_f += 1
	if _etape == 99:
		return
	if Time.get_ticks_msec() > 40 * 60 * 1000:
		_verif("banc fini dans le temps", false, "étape %d, essai %d" % [_etape, _e])
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if Time.get_ticks_msec() > 10 * 60 * 1000:
			_verif("station chargée", false, "pas prête en 10 min réelles")
			_fin()
		return
	if _etape == 0:
		if not _main.mode_skieur:
			_main.basculer_skieur()
		_etape = 1
		_f0 = _f
		return
	if _f < _f0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _etape == 1:
		_lg = _nommee(_cle)
		_verif("ligne trouvée", _lg != null, _cle)
		if _lg == null:
			_fin()
			return
		_main.aller_a_remontee(_lg)
		_etape = 2
		return
	_t += 1.0 / 60.0
	if _etape == 2:
		if not _lg.pret or _t < 12.0:
			return
		if _temoin:
			_temoin_vitesse()
			return
		if _ancienne != "":
			_deux_lignes()
			return
		_trace()
		_tour()
		_noms()
		_couts()
		_essais = [[true, false, true], [false, false, true], [true, true, false], [false, true, false]]
		_suivant()
		_etape = 3
		return
	if _etape == 3:
		_joueur()


# --- station d'avant ---------------------------------------------------------------------------------------------------------

func _deux_lignes() -> void:
	var l2: LigneRemontee = _nommee(_ancienne)
	_verif("station d'avant : les deux lignes sont là", l2 != null)
	_verif("station d'avant : ni crête ni gare alpha", _lg.d_crete < 0.0 and _lg.crete == null and _lg.alpha == null)
	var s0: float = float(_lg._vehicules[0][1])
	_lg._process_corps(0.1)
	_verif("station d'avant : la ligne marche", float(_lg._vehicules[0][1]) != s0 and _lg.etat == "marche")
	print("  carte : %d télésièges à ce nom" % _traits(_lg.nom_ligne))
	_couts()
	_lg = l2
	_couts()
	_fin()


# --- 1. tracé ----------------------------------------------------------------------------------------------------------------

func _trace() -> void:
	var C: GDScript = LigneRemontee.TelesiegeCrete
	print("  %s : %.0f m, sommet à %.1f m, %.2f m/s, %d sièges de %d, boucle %.0f m, dénivelé des deux versants %.0f m" % [_cle, _lg.longueur_h(),
		_lg.d_crete, _lg.vitesse, _lg.nombre_vehicules(), _lg.places_vehicule(), _lg.longueur_boucle, _lg.crete.denivele() if _lg.crete != null else NAN])
	_verif("ligne à crête", _lg.crete != null and _lg.d_crete > 0.0)
	_verif("une seule ligne", _nommee(_cle + "_2") == null)
	_verif("2,3 m/s", absf(_lg.vitesse - 2.3) < 0.001)
	print("  H_CABLE_GARE %.3f ; câble aux gares : %.3f et %.3f au-dessus de l'axe" % [_lg.H_CABLE_GARE, _lg.y_cable(0.0) - _lg.terrain(0.0), _lg.y_cable(_lg.longueur_h()) - _lg.terrain(_lg.longueur_h())])
	_verif("montée à gauche", not _lg.sens_droite)
	_verif("gare alpha en aval, motrice en aval", _lg.alpha != null and _lg.alpha.aval and _lg.motrice_aval())
	for montee in [true, false]:
		var pire: float = 0.0
		var t: String = ""
		for dd in [-8.0, -4.0, 0.0, 4.0, 8.0]:
			var d: float = _lg.d_crete + dd
			var h: float = _lg.y_cable(d, montee) - _lg.terrain(d)
			var p: Vector3 = _lg.global_transform * Vector3(_lg._x_brin(montee), 0.0, -d)
			var hr: float = _lg.global_position.y + _lg.y_cable(d, montee) - _main.relief.hauteur_sol(p.x, p.z)
			t += " %+.0f m : %.2f (%.2f)" % [dd, h, hr]
			pire = maxf(pire, absf(hr - _lg.H_CABLE_GARE))
		_verif("câble à hauteur de quai au sommet, brin %s" % ("sud" if montee else "nord"), pire < 0.35, "au-dessus de l'axe (de la neige posée) :" + t)
	var bord: Array = []
	for p in _lg.pylones:
		if absf(float(p["d"]) - _lg.d_crete) < C.BORD_MAX:
			bord.append(snappedf(float(p["d"]) - _lg.d_crete, 0.1))
	_verif("un pylône à chaque bord du replat", bord.size() == 2 and bord[0] < 0.0 and bord[1] > 0.0, str(bord))
	var garde: float = INF
	var d_g: float = 0.0
	var d: float = 45.0
	while d < _lg.longueur_h() - 45.0:
		if absf(d - _lg.d_crete) > 45.0:
			var g: float = minf(_lg.y_cable(d, true), _lg.y_cable(d, false)) - _lg.terrain(d)
			if g < garde:
				garde = g
				d_g = d
		d += 2.0
	_verif("câble au-dessus du sol sur les deux versants", garde > 4.5, "au plus bas %.1f m, à %.0f m" % [garde, d_g])


## Écart au pas médian ; `hors` : zone → [nombre, pire, s le plus petit, s le plus grand, siège].
func _ecart_pas(s0: Array, hors: Dictionary) -> float:
	var pas: Array = []
	for i in range(s0.size()):
		pas.append(fposmod(float(_lg._vehicules[i][1]) - float(s0[i]), _lg.longueur_boucle))
	var tri: Array = pas.duplicate()
	tri.sort()
	var med: float = tri[tri.size() / 2]
	var pire: float = 0.0
	for i in range(s0.size()):
		var e: float = absf(float(pas[i]) - med)
		pire = maxf(pire, e)
		if e > 0.005:
			var s: float = float(s0[i])
			var z: String = "%s (s vers %d m)" % [_lg.zone(s)[0], int(s / 10.0) * 10]
			var h: Array = hors.get(z, [0, 0.0, INF, -INF, i])
			hors[z] = [int(h[0]) + 1, maxf(h[1], e), minf(h[2], s), maxf(h[3], s), i if e > float(h[1]) else h[4]]
	return pire


func _dire_ecarts(hors: Dictionary) -> void:
	for z in hors:
		print("    écart de pas : %s, %d fois, pire %.4f m, s de %.2f à %.2f sur %.2f, siège %d" % [z, hors[z][0], hors[z][1], hors[z][2], hors[z][3], _lg.longueur_boucle, hors[z][4]])


## Témoin (ligne ordinaire, --temoin) : même relevé du pas, coûts.
func _temoin_vitesse() -> void:
	_verif("ligne ordinaire : ni crête ni gare alpha", _lg.d_crete < 0.0 and _lg.crete == null and _lg.alpha == null)
	_lg.set_process(false)
	var hors: Dictionary = {}
	var pire: float = 0.0
	for k in range(int(_lg.longueur_boucle / _lg.vitesse / 0.1 * 1.2)):
		var s0: Array = _lg._vehicules.map(func(e: Array) -> float: return float(e[1]))
		_lg._process_corps(0.1)
		pire = maxf(pire, _ecart_pas(s0, hors))
	print("  témoin %s : écart de pas au plus %.4f m" % [_cle, pire])
	_dire_ecarts(hors)
	_couts()
	_fin()


# --- 2. un tour et demi --------------------------------------------------------------------------------------------------------

func _tour() -> void:
	_lg.set_process(false)
	var dt: float = 0.1
	var tt: float = 0.0
	var duree: float = _lg.longueur_boucle / _lg.vitesse * 1.5
	var assis_apres: int = 0
	var vides_avant: int = 0
	var charges: Array = [0, 0]
	var vus: Array = [0, 0]
	var passes: Dictionary = {}
	var ecart_v: float = 0.0
	var hors: Dictionary = {}
	var gc_faux: int = 0
	var k: int = 0
	while tt < duree:
		var s0: Array = _lg._vehicules.map(func(e: Array) -> float: return float(e[1]))
		_lg._process_corps(dt)
		tt += dt
		k += 1
		ecart_v = maxf(ecart_v, _ecart_pas(s0, hors))
		if k % 10 != 0:
			continue
		for i in range(_lg.nombre_vehicules()):
			var s: float = float(_lg._vehicules[i][1])
			if _lg.zone(s)[0] != "ligne":
				continue
			var p: Vector3 = _lg.point(s)[0]
			var montee: bool = signf(p.x) == signf(_lg._x_brin(true))
			var d: float = -p.z
			var n: int = _lg.passagers(i, montee)
			var apres: bool = d > _lg.d_crete - 8.0 + 0.5 if montee else d < _lg.d_crete + 8.0 - 0.5
			var avant: bool = d < _lg.d_crete - 8.0 - 0.5 if montee else d > _lg.d_crete + 8.0 + 0.5
			if apres:
				passes[i] = true
				if n > 0:
					assis_apres += 1
			elif avant:
				vus[0 if montee else 1] += 1
				charges[0 if montee else 1] += n
	_verif("aucun passager au-delà du sommet, des deux côtés", assis_apres == 0 and passes.size() == _lg.nombre_vehicules(), "%d sièges passés, %d relevés faux" % [passes.size(), assis_apres])
	_verif("des passagers sur les deux versants", charges[0] > 0 and charges[1] > 0, "par siège : sud %.2f, nord %.2f (taux %.2f)" % [charges[0] / maxf(vus[0], 1.0), charges[1] / maxf(vus[1], 1.0), OccupationRemontees.taux(_lg, true)])
	_verif("une seule vitesse pour tous les sièges", ecart_v < 0.005, "écart au plus %.4f m par pas" % ecart_v)
	_dire_ecarts(hors)
	print("  puissance de la motrice : %.0f kW ; course du chariot de tension : %+.3f m" % [_lg.puissance_kw(), _lg.alpha.course if _lg.alpha != null else NAN])
	_lg.arreter()
	tt = 0.0
	while _lg.regime() > 0.0 and tt < 60.0:
		_lg._process_corps(dt)
		tt += dt
	var s1: Array = _lg._vehicules.map(func(e: Array) -> float: return float(e[1]))
	_lg._process_corps(dt)
	var bouge: int = 0
	for i in range(_lg.nombre_vehicules()):
		bouge += 1 if absf(float(_lg._vehicules[i][1]) - float(s1[i])) > 1e-4 else 0
	_verif("arrêt : les deux versants immobiles", _lg.regime() <= 0.0 and bouge == 0, "en %.1f s" % tt)
	_lg.rearmer()
	_lg.demarrer()
	for q in range(600):
		_lg._process_corps(dt)
	_verif("reprise commune", _lg.etat == "marche" and _lg.regime() > 0.95, "régime %.2f après 60 s" % _lg.regime())
	_lg.set_process(true)


# --- 4. carte, panneaux ; 5. coûts ----------------------------------------------------------------------------------------------

func _traits(nom: String) -> int:
	var n: int = 0
	for c in _main.find_children("*", "", true, false):
		if c.has_method("_remontees") and c.has_method("emprise"):
			n = maxi(n, c._remontees().filter(func(r: Array) -> bool: return (r[0] as LigneRemontee).nom_ligne == nom and (r[0] as LigneRemontee).famille.begins_with("siege")).size())
	return n


func _noms() -> void:
	_verif("carte : une seule ligne à ce nom", _traits(_lg.nom_ligne) == 1, "%s : %d télésiège(s) (le téléski voisin porte le même nom)" % [_lg.nom_ligne, _traits(_lg.nom_ligne)])
	var dep: Array = load("res://scripts/panneaux_directions.gd").remontees().filter(func(r: Array) -> bool: return String(r[0]) == _lg.nom_ligne and String(r[1]) == "siege")
	var ok: bool = dep.size() == 2
	if ok:
		var som: Vector3 = _lg.global_transform * Vector3(0, 0, -_lg.d_crete)
		for r in dep:
			ok = ok and (r[3] as Vector2).distance_to(Vector2(som.x, som.z)) < 6.0
	_verif("panneaux de direction : deux départs, une arrivée au sommet", ok, "%d" % dep.size())


func _couts() -> void:
	print("  ligne entière : nœuds %d, surfaces %d, triangles %d" % _compter(_lg))
	for n in ["GareAval", "GareAmont", "GareSommet"]:
		var g: Node = _lg.find_child(n, true, false)
		if g != null:
			print("    %s : nœuds %d, surfaces %d, triangles %d" % ([n] + _compter(g)))
	if _lg.alpha != null:
		print("    dont chariot alpha : nœuds %d, surfaces %d, triangles %d" % _compter(_lg.alpha.chariot))
	print("    version allégée active : %s" % ("oui" if PerfManager.allege else "non"))


# --- 3. le joueur ------------------------------------------------------------------------------------------------------------------

## Essai suivant : [brin montée ?, se retient ?, depuis la gare ?].
func _suivant() -> void:
	_e += 1
	var rd: RemonteesDomaine = _main.remontees
	if _e >= _essais.size():
		_fin()
		return
	var e: Array = _essais[_e]
	if rd.skieur.embarque:
		rd.quitter()
	rd.skieur.entree = Vector2.ZERO
	# siège juste à l'embarquement, ou à 60 m du quai du sommet
	var mieux: int = 0
	var dm: float = INF
	for i in range(_lg.nombre_vehicules()):
		var c: float
		if bool(e[2]):
			c = absf(_lg.vehicule(i).position.z - (_lg.point_embarquement(bool(e[0])) as Vector3).z) + absf(_lg.vehicule(i).position.x - _lg._x_brin(bool(e[0]))) * 4.0
		else:
			c = absf(_lg.crete.avance(i, bool(e[0])) + 60.0)
		if c < dm:
			dm = c
			mieux = i
	var v: Vector3 = _lg.vehicule(mieux).global_position
	rd.skieur.activer(v, 0.0)
	rd._asseoir_siege(_lg, mieux, 1, bool(e[0]))
	_x_max = -INF
	_arret_vu = false
	_retenu = false
	_t = 0.0


func _joueur() -> void:
	var rd: RemonteesDomaine = _main.remontees
	var sk: SkieurJoueur = rd.skieur
	var e: Array = _essais[_e]
	var nom: String = "%s, %s" % ["versant sud" if e[0] else "versant nord", "se retient" if e[1] else "descend"]
	if not rd.a_bord.is_empty():
		var x: float = _lg.crete.avance(int(rd.a_bord[1]), bool(e[0]))
		_x_max = maxf(_x_max, x)
		sk.entree = Vector2(0, -0.9) if bool(e[1]) and x > -20.0 else Vector2.ZERO
		_retenu = _retenu or (bool(e[1]) and x > 0.5)
		if x > 0.0 and _lg.etat != "marche":
			_arret_vu = true
		if _t > 420.0:
			_verif("joueur, %s" % nom, false, "toujours assis après 420 s, à %+.1f m du quai" % x)
			_suivant()
		return
	if _arret_vu or bool(e[1]):
		# descendu après l'arrêt : la ligne doit repartir seule
		if _t < 10000.0:
			sk.entree = Vector2.ZERO
			var pl: Vector3 = _lg.to_local(sk.global_position)
			_verif("joueur, %s : portique franchi, ligne arrêtée, puis descente au sommet" % nom, _arret_vu and _retenu and absf(-pl.z - _lg.d_crete) < 14.0, "levé à %+.1f m du quai, %+.1f m du sommet" % [_x_max, -pl.z - _lg.d_crete])
			_t = 10000.0
		if _lg.etat == "marche" and _lg.regime() > 0.95 or _t > 10180.0:
			_verif("la ligne repart", _lg.etat == "marche", "%.0f s après la descente" % (_t - 10000.0))
			_suivant()
		return
	var p: Vector3 = _lg.to_local(sk.global_position)
	_verif("joueur, %s : debout au quai du sommet, ligne en marche" % nom, absf(-p.z - _lg.d_crete) < 12.0 and _lg.etat == "marche" and _x_max > -1.0, "%.0f s de trajet, %+.1f m du sommet, %.1f m de l'axe" % [_t, -p.z - _lg.d_crete, absf(p.x)])
	_suivant()
