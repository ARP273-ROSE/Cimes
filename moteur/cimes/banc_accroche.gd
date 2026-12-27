## Banc de l'accroche des véhicules à leurs câbles pendant un arrêt d'urgence (retour d'essai du 16/12/2026, Panoramic
## Mont-Blanc sur la page web : après l'arrêt d'urgence, le tracteur traversait les cabines en diagonale, loin des
## pinces). Par ligne : pleine marche, ARRÊT D'URGENCE en ligne, arrêt, reprise ; à chaque image, véhicule par véhicule
## en ligne, l'écart entre ce qui tient le véhicule et le câble dessiné :
##   - marche pulsée : pince − tracteur dessiné (flèche + chute du tracteur entre pinces, comme le nuanceur), galets −
##     dessus du porteur dessiné (vertical et latéral) ;
##   - 3S : demi-chariots articulés − leur place nominale sous le véhicule (le long du porteur) ;
##   - autres boucles : pince − câble dessiné (flèche du câble à l'abscisse du véhicule) ;
##   - va-et-vient : véhicule − porteur dessiné (variation depuis la marche).
## Échec au-delà de SEUIL m (après soustraction de l'écart déjà présent en marche pour les va-et-vient).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_accroche.gd -- --mode=normal --station=X.cimes
##       --lignes=clé1,clé2 [--sans-noyau] [--capture=dossier]   (capture : vue de côté d'une cabine pendant l'arrêt)
##       [--portees-reduites[=marche|urgence|reprise]]   (dernier cran du régulateur imposé, dès le départ ou au début
##       de la phase : la bascule en cours de passage montrait une image les véhicules lointains à leur ancienne place)
##       [--capture-quai=dossier]   (en marche, gare aval : vues de côté d'un véhicule au passage de quatre places — pince
##       qui s'ouvre, portes ou garde-corps qui bougent, quai, sortie —, vues depuis le quai, côté portes)
##
## Ligne à œufs (GareOeuf) : en plus, à chaque image et sur chaque pince de près, en gare — jeu des six galets sur leur fer
## (sous le galet, et débord latéral), jeu du galet de chaque levier sous sa came, mors contre câble à la séparation.
extends SceneTree

const SEUIL: float = 0.08

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _seules: PackedStringArray = PackedStringArray()
var _a_faire: Array = []
var _lg: LigneRemontee = null
var _lance: bool = false
var _phase: String = ""
var _tp: int = 0                     # images dans la phase
var _pire: Dictionary = {}           # phase -> [écart maxi, détail]
var _base_vv: Dictionary = {}        # va-et-vient : écart véhicule − porteur en marche, par véhicule
var _capture: String = ""
var _diag: int = 0
var _capture_gare: String = ""   # dossier : vues des deux gares de la ligne (avant la marche)
var _capture_quai: String = ""   # dossier : vues d'un véhicule à quatre places de la gare aval (en marche)
var _quai_faits: Dictionary = {}
var _quai_occupe: bool = false
var _n_mes: Dictionary = {}          # phase -> nombre de mesures
var _debut: int = 0
var _reduites: bool = false
var _reduites_a: String = ""
## Freinage d'urgence (chantier « mécanismes réels », étape 8) : vitesse au déclenchement, image de l'arrêt, et
## balancement longitudinal maxi des véhicules en ligne (φ, degrés) en marche et pendant l'arrêt — relevés, sans seuil.
var _v_urg: float = 0.0
var _t_arret_urg: float = -1.0
var _phi_max: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--pas-contour="):
			GareOeuf.PAS_CONTOUR = float(a.trim_prefix("--pas-contour="))
		elif a.begins_with("--portees-reduites"):
			# (sans valeur : dès le début ; =urgence ou =reprise : au début de cette phase, comme le régulateur sous charge)
			_reduites = true
			_reduites_a = a.trim_prefix("--portees-reduites").trim_prefix("=")
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
		elif a.begins_with("--capture-quai="):
			_capture_quai = a.trim_prefix("--capture-quai=")
		elif a.begins_with("--capture-gare="):
			_capture_gare = a.trim_prefix("--capture-gare=")
		elif a.begins_with("--capture="):
			_capture = a.trim_prefix("--capture=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _lg != null:
		_bilan()
	_quai_faits.clear()
	if _a_faire.is_empty():
		print("BANC_ACCROCHE " + ("OK" if _ok else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if _ok else 1)
		_lance = false
		_f = -1000000
		_lg = null
		return
	_lg = _a_faire.pop_front()
	_phi_max = {}
	if _reduites and _reduites_a != "":
		_main.remontees.set_portees_reduites(false)    # (une bascule par ligne)
	_phase = "attente"
	_tp = 0
	_pire = {}
	_n_mes = {}
	_base_vv = {}
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		_lance = true
		if _reduites and _reduites_a == "":
			# (dernier cran du régulateur, « remontées proches seulement », imposé : il n'y venait que sous charge)
			var pm = _main.get("perf_manager")
			if pm != null:
				(pm as Node).set_process(false)
			_main.remontees.set_portees_reduites(true)
			print("portées réduites imposées : véhicules jusqu'à %.0f m" % float(_main.remontees.VEHICULES_JUSQUA))
		for e in _main.remontees.lignes:
			if String(e[0].name) in _seules:
				_a_faire.append(e[0])
		if _a_faire.size() != _seules.size():
			print("[ECHEC] lignes trouvées : %d sur %d" % [_a_faire.size(), _seules.size()])
			_ok = false
		_suivante()
		return
	if _lg == null:
		return
	if not _lg.pret:
		if Time.get_ticks_msec() - _debut > 900000:
			print("[ECHEC] %s : pas prête après 900 s" % _lg.name)
			_ok = false
			_lg = null
			_suivante()
		return
	_tp += 1
	var v: float = _lg.vitesse_reelle
	match _phase:
		"attente":
			if _tp == 1:
				print("%s : %d véhicules, %s, noyau %s" % [_lg.name, _lg._vehicules.size(), _genre(), str(_lg._noyau != null and _lg._noyau_valide())])
				if _lg.pulsee() and not _lg.navette():
					var m: ShaderMaterial = _lg._mat_cable
					print("  tracteur : réglage k = %s, nuanceur k = %s, pinces %s / %s, appuis %s" % [str(_lg.reglage("k_tracteur", 0.0)),
						str(m.get_shader_parameter("k_tracteur") if m != null else "?"), str(m.get_shader_parameter("n_pinces_m") if m != null else "?"),
						str(m.get_shader_parameter("n_pinces_d") if m != null else "?"), str(m.get_shader_parameter("n_appuis") if m != null else "?")])
				if _lg.etat != "marche":
					_lg.etat = "marche"
			# pleine marche, véhicules lancés en ligne (pulsé : 15 s après un départ de gare)
			var lance: bool = v >= 0.9 * _lg.vitesse
			if _lg.pulsee():
				lance = lance and _lg._pulse_t_trajet > 15.0
			if _tp == 30 and _capture_gare != "":
				_capturer_gare()
			if lance:
				_changer("marche")
			elif _tp > 60 * 400:
				print("[ECHEC] %s : jamais lancée à pleine vitesse" % _lg.name)
				_ok = false
				_suivante()
				return
		"marche":
			_mesurer()
			if _capture_quai != "" and not _quai_occupe:
				_capturer_quai()
			if _tp >= 120 and (_capture_quai == "" or _quai_faits.size() >= (4 if _lg.gare_oeuf() == null else 8) or _tp > 60 * 120):
				print("  t=%.1f s : ARRÊT D'URGENCE à %.2f m/s (décélération du frein attendue %.2f m/s², charge : montée %.2f, descente %.2f)" % [
					_f / 60.0, v, _a_urg_attendue(), _lg.occupation(true), _lg.occupation(false)])
				_v_urg = v
				_t_arret_urg = -1.0
				_lg.arret_urgence()
				_changer("urgence")
		"urgence":
			_mesurer()
			if _t_arret_urg < 0.0 and v <= 0.0:
				_t_arret_urg = _tp / 60.0
				print("  arrêté en %.2f s : décélération moyenne %.2f m/s² ; balancement longitudinal maxi en marche %.1f°, au freinage %.1f°" % [
					_t_arret_urg, _v_urg / maxf(_t_arret_urg, 0.001), float(_phi_max.get("marche", 0.0)), float(_phi_max.get("urgence", 0.0))])
			if _tp == 60 * 3:
				var nv: int = 0
				var nl: int = 0
				for e in _lg._vehicules:
					nv += 1 if (e[0] as Node3D).visible else 0
					nl += 1 if String(_lg.zone(float(e[1]))[0]) == "ligne" else 0
				print("  pendant l'arrêt : %d véhicules visibles, %d en ligne" % [nv, nl])
			if _tp == 60 * 6 and _capture != "":
				_capturer("urgence")
			if _tp >= 60 * 12:
				print("  à l'arrêt : v = %.2f m/s, écart élastique maxi vu %.3f m" % [v, _lg.ecart_elastique_max()])
				if not _lg.rearmer():
					print("[ECHEC] %s : réarmement refusé (état %s, v = %.2f m/s)" % [_lg.name, _lg.etat, v])
					_ok = false
				_lg.demarrer()
				_changer("reprise")
		"reprise":
			_mesurer()
			if _tp == 60 * 20 and _capture != "":
				_capturer("reprise")
			# (véhicules espacés de plus de 300 m : on attend qu'il en passe à portée, au moins 60 mesures)
			if _tp >= 60 * 25 and (int(_n_mes.get("reprise", 0)) >= 60 or _tp >= 60 * 300):
				print("  reprise : v = %.2f m/s, état %s" % [v, _lg.etat])
				if v < 0.5:
					print("[ECHEC] %s : ne repart pas après l'arrêt d'urgence" % _lg.name)
					_ok = false
				_suivante()


func _changer(p: String) -> void:
	_phase = p
	_tp = 0
	if _reduites and _reduites_a == p:
		var pm = _main.get("perf_manager")
		if pm != null:
			(pm as Node).set_process(false)
		_main.remontees.set_portees_reduites(true)
		print("  portées réduites imposées en %s : véhicules jusqu'à %.0f m" % [p, float(_main.remontees.VEHICULES_JUSQUA)])


func _genre() -> String:
	if _lg.navette():
		return "funitel à va-et-vient"
	if _lg.pulsee():
		return "pulsée"
	if _lg.tricable():
		return "3S"
	if _lg.vaetvient():
		return "va-et-vient"
	return "boucle"


func _noter(ecart: float, detail: String) -> void:
	_n_mes[_phase] = int(_n_mes.get(_phase, 0)) + 1
	var p: Array = _pire.get(_phase, [-1.0, ""])
	if ecart > float(p[0]):
		_pire[_phase] = [ecart, detail]


func _bilan() -> void:
	_bilan_came()
	for ph in ["marche", "urgence", "reprise"]:
		var p: Array = _pire.get(ph, [INF, "(aucune mesure)"])
		var bon: bool = float(p[0]) <= SEUIL
		print("  %s %-8s : %d mesures, écart maxi %.3f m  %s" % ["[OK]   " if bon else "[ECHEC]", ph, int(_n_mes.get(ph, 0)), float(p[0]), String(p[1])])
		_ok = _ok and bon


## Chute du tracteur du pulsé entre deux pinces : même calcul que cable_shader.chute_tracteur, d'après les uniformes
## posés sur le matériau du câble.
func _chute(d: float, montee: bool) -> float:
	var m: ShaderMaterial = _lg._mat_cable
	if m == null:
		return 0.0
	var k: float = float(m.get_shader_parameter("k_tracteur") if m.get_shader_parameter("k_tracteur") != null else 0.0)
	var na: int = int(m.get_shader_parameter("n_appuis") if m.get_shader_parameter("n_appuis") != null else 0)
	if k <= 0.0 or na < 2:
		return 0.0
	var ap: PackedVector4Array = m.get_shader_parameter("appuis")
	var appuis: Array = []
	for j in range(na):
		var c: Vector4 = ap[j / 4]
		appuis.append([c.x, c.y, c.z, c.w][j % 4])
	var x1: float = appuis[0]
	var x2: float = appuis[na - 1]
	if d <= x1 or d >= x2:
		return 0.0
	for i in range(na - 1):
		if d >= float(appuis[i]) and d <= float(appuis[i + 1]):
			x1 = appuis[i]
			x2 = appuis[i + 1]
			break
	var n: int = int(m.get_shader_parameter("n_pinces_m" if montee else "n_pinces_d"))
	var pk: PackedVector4Array = m.get_shader_parameter("pinces_m" if montee else "pinces_d")
	for j in range(n):
		var c2: Vector4 = pk[j / 4]
		var p: float = [c2.x, c2.y, c2.z, c2.w][j % 4]
		if p <= d:
			x1 = maxf(x1, p)
		else:
			x2 = minf(x2, p)
	return k * (d - x1) * (x2 - d) * 0.5


## Décélération que donne le frein d'urgence de la ligne, selon sa charge (LigneRemontee.a_urgence, ou celle du
## va-et-vient), au déclenchement ; la mesurée suit à l'arrêt.
func _a_urg_attendue() -> float:
	return float(_lg.call("a_urgence"))


## Point du tracé `pts` le plus proche de `q` en plan : [hauteur, écart latéral, indice, hors des bouts ?].
func _sur_trace(pts: PackedVector3Array, q: Vector3) -> Array:
	var r: Array = [0.0, INF, 0, true]
	var f: Vector2 = Vector2(q.x, q.z)
	for k in range(pts.size() - 1):
		var a: Vector2 = Vector2(pts[k].x, pts[k].z)
		var b: Vector2 = Vector2(pts[k + 1].x, pts[k + 1].z)
		var t: float = (f - a).dot(b - a) / maxf((b - a).length_squared(), 1e-9)
		var e: float = f.distance_to(a.lerp(b, clampf(t, 0.0, 1.0)))
		if e < float(r[1]):
			r = [lerpf(pts[k].y, pts[k + 1].y, clampf(t, 0.0, 1.0)), e, k, t < -0.001 or t > 1.001]
	return r


## Mesures de la voie des pinces d'œuf : {nom : [mini, maxi, n]} en mm.
var _came: Dictionary = {}
var _came_err: Dictionary = {}


func _releve(nom: String, val: float) -> void:
	var r: Array = _came.get(nom, [INF, -INF, 0])
	_came[nom] = [minf(r[0], val), maxf(r[1], val), int(r[2]) + 1]


func _faute(nom: String, detail: String) -> void:
	if not _came_err.has(nom):
		_came_err[nom] = [0, detail]
	elif int(_came_err[nom][0]) in [1, 5, 19]:
		_came_err[nom][1] += " ; " + detail
	_came_err[nom][0] += 1


func _mesurer_came() -> void:
	var go: GareOeuf = _lg.gare_oeuf()
	if go == null or not _lg._corps_proche:
		return
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	var x0_mors: float = float(go.g["r_cable"]) * sqrt(0.5) - 0.0035       # pointe de lame, mors serré
	var rc: float = float(go.g["r_cable"])
	for e in _lg._vehicules:
		var v: VehiculeRemontee = e[0]
		if v == null or not v.visible or v._pince == null or v._machoires.size() != 1:
			continue
		for zo in _lg._zones:
			var lz: float = float(zo[1]) - float(zo[0])
			var x: float = fposmod(float(e[1]) - float(zo[0]) + 2.0, _lg.longueur_boucle) - 2.0
			if x > lz + 2.0:
				continue
			for gr in v._galets_roul:
				var n: Node3D = gr
				var u: float = x - n.position.z
				if u < 0.05 or u > lz - 0.05:
					continue
				var c: Vector3 = inv * n.global_position
				var best: Array = [0.0, INF, 0, true]
				var dl: float = 0.0
				for ra in go.rails:
					var r: Array = _sur_trace(ra[0], c)
					if float(r[1]) < float(best[1]):
						best = r
						dl = ra[1][mini(int(r[2]) + 1, ra[1].size() - 1)]
				var jeu: float = (c.y - float(n.get_meta("r", go.g["r_galet"])) - float(best[0])) * 1000.0
				var tour: bool = minf(u, lz - u) > _lg.l_gare
				var nom: String = "jeu galet/rail, " + ("contour" if tour else "lanceur")
				if minf(u, lz - u) > GareOeuf.D_POSE:
					_releve(nom, jeu)
				_releve("galet hors du milieu du fer, " + ("contour" if tour else "lanceur"), float(best[1]) * 1000.0)
				# (près du nez, la pince est portée par le câble : les galets sont au-dessus du fer, jamais dedans)
				var pose: bool = minf(u, lz - u) > GareOeuf.D_POSE
				# décollement permis : la plongée du bout de voie à cet endroit, l'inclinaison de la pince (pente du câble × bras
				# du galet) et 2 mm, la tolérance de contact du reste de la voie
				var permis: float = 2.0
				if not pose:
					var tg: Vector3 = _lg.point(float(e[1]))[1]
					var bras: float = absf(n.position.z) * absf(tg.y) / maxf(Vector2(tg.x, tg.z).length(), 0.001)
					permis = (GareOeuf.chute_bout(minf(u, lz - u)) + bras) * 1000.0 + 2.0
					_releve("bouts de voie : galet au-dessus du fer", jeu)
					_releve("bouts de voie : marge sous le décollement calculé", permis - jeu)
					# le câble porte : il est encore dans la gorge du sabot, sous la pince, à l'aplomb de chaque galet
					var dn: float = minf(x, lz - x)
					var fleche: float = GareOeuf.plongee(maxf(dn, 0.0)) * 1000.0
					if jeu > 2.0:
						_releve("bouts de voie : câble sous la gorge, galets levés", fleche)
						if fleche > 0.5:
							_faute("pince portée par rien", "u = %.2f : galet levé de %.1f mm, câble %.1f mm plus bas" % [u, jeu, fleche])
				if jeu < -0.5 or jeu > permis:
					_faute(nom, "u = %.2f / %.2f, x = %.2f : %.1f mm (véhicule %s à %.2f, avant %s, câble %s)" % [u, lz, n.position.x, jeu, v.name, x, v._pince.global_transform.basis.z.normalized(), _lg.point(float(e[1]))[1]])
				if float(best[1]) > dl + 0.001:
					_faute("galet à côté du fer", "u = %.2f / %.2f, x = %.2f : %.0f mm pour %.0f" % [u, lz, n.position.x, float(best[1]) * 1000.0, dl * 1000.0])
			var i: int = 0
			for m in [v._machoire] + v._machoires:
				var mk: Node3D = m
				var u2: float = x - mk.position.z
				var res: Node3D = v._ressorts[i]
				i += 1
				var mors: float = res.position.x - float(go.g["tige"]["attache"][0])
				var gc: Node3D = mk.get_node_or_null("GaletCame")
				var pr: Array = GareOeuf.profil(u2, lz)
				if gc != null and float(pr[0]) > 0.0:
					var cg: Vector3 = inv * gc.global_position
					var bc: Array = [0.0, INF, 0, true]
					for ca in go.cames:
						var rr: Array = _sur_trace(ca, cg)
						if float(rr[1]) < float(bc[1]):
							bc = rr
					var jc: float = (cg.y - go.r_came - float(bc[0])) * 1000.0
					_releve("jeu galet de levier/came", jc)
					_releve("levier (degrés)", rad_to_deg(-mk.rotation.z))
					# (levier au repos : galet libre au-dessus de la rampe ; levier ouvert : contact)
					if jc < -1.0 or (jc > 1.0 and mk.rotation.z < -0.001) or float(bc[1]) > 0.04:
						_faute("galet de levier/came", "u = %.2f : %.2f mm, latéral %.0f mm" % [u2, jc, float(bc[1]) * 1000.0])
				if u2 < 0.0 or u2 > lz:
					continue
				# câble dessiné, dans le repère de la pince, au droit de ce mors
				var ic: Transform3D = v._pince.global_transform.affine_inverse() * _lg.global_transform
				var bout: Vector3 = Vector3.INF
				var or_: Vector3 = _lg.point(float(e[1]))[0]
				for k in range(go.cable.size() - 1):
					if go.cable[k].distance_squared_to(or_) > 9.0:
						continue
					var a: Vector3 = ic * go.cable[k]
					var b: Vector3 = ic * go.cable[k + 1]
					if (a.z - mk.position.z) * (b.z - mk.position.z) <= 0.0 and absf(a.z - b.z) > 1e-6 and absf(a.x) < 0.6:
						bout = a.lerp(b, (mk.position.z - a.z) / (b.z - a.z))
						break
				if bout == Vector3.INF:
					continue
				var bas: float = -bout.y * 1000.0
				if bas < 0.5 and mors < 0.0005:
					_releve("mors serré : câble hors du centre", Vector2(bout.x, bout.y).length() * 1000.0)
				elif bas > 0.5 and bas < 45.0:
					# (le câble franchit la lame : elle doit lui laisser son rayon, et il est encore dans l'axe)
					_releve("séparation : ouverture du mors", mors * 1000.0)
					_releve("séparation : câble hors de l'axe", absf(bout.x) * 1000.0)
					if x0_mors + mors < rc or absf(bout.x) > 0.004:
						_faute("séparation du câble", "u = %.2f : ouvert de %.1f mm, câble %.1f mm plus bas, %.1f mm de côté" % [u2, mors * 1000.0, bas, bout.x * 1000.0])


## Écart le plus petit entre deux cabines voisines, en gare (sommets des coques, bacs et structure ; une image sur 15).
var _ecart_min: Array = [INF, ""]
var _nuages: Dictionary = {}         # maillage -> points


func _points(cab: Node3D) -> PackedVector3Array:
	var r: PackedVector3Array = PackedVector3Array()
	for n in cab.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if not _nuages.has(mi.mesh):
			var pts: PackedVector3Array = PackedVector3Array()
			var vus: Dictionary = {}
			for k in range(mi.mesh.get_surface_count()):
				for q in (mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var c: Vector3i = Vector3i((q * 25.0).round())       # (un point par cube de 4 cm)
					if not vus.has(c):
						vus[c] = true
						pts.append(q)
			_nuages[mi.mesh] = pts
		r.append_array(mi.global_transform * (_nuages[mi.mesh] as PackedVector3Array))
	return r


func _mesurer_voisins() -> void:
	if _lg.gare_oeuf() == null or _tp % 15 != 0:
		return
	var en_gare: Array = []
	for e in _lg._vehicules:
		var v: VehiculeRemontee = e[0]
		if v != null and v.visible and String(_lg.zone(float(e[1]))[0]) != "ligne" and v.find_child("Caisse", true, false) != null:
			en_gare.append([float(e[1]), v])
	en_gare.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in range(en_gare.size() - 1):
		var va: Node3D = en_gare[k][1]
		var vb: Node3D = en_gare[k + 1][1]
		if va.global_position.distance_to(vb.global_position) > 5.0:
			continue
		# (seuls les points tournés l'un vers l'autre comptent)
		var u: Vector3 = (vb.global_position - va.global_position).normalized()
		var m: Vector3 = (va.global_position + vb.global_position) * 0.5
		var A: Array = []
		var B: Array = []
		for q in _points(va.find_child("Caisse", true, false)):
			if (q - m).dot(u) > -0.6:
				A.append(q)
		for q2 in _points(vb.find_child("Caisse", true, false)):
			if (q2 - m).dot(u) < 0.6:
				B.append(q2)
		for a in A:
			for b in B:
				var d: float = (a as Vector3).distance_squared_to(b)
				if d < float(_ecart_min[0]):
					_ecart_min = [d, "x = %.1f m, pas de %.2f m" % [float(_lg.zone(en_gare[k][0])[1]), float(en_gare[k + 1][0]) - float(en_gare[k][0])]]


func _bilan_came() -> void:
	if _lg.gare_oeuf() == null:
		return
	var em: float = sqrt(float(_ecart_min[0]))
	print("  VOISINS contour à %.2f m/s, cadence %.1f s : écart minimal entre deux cabines %.3f m (à 4 cm près ; %s)" % [
		_lg.v_embarquement, _lg.espacement / _lg.vitesse, em, _ecart_min[1]])
	if em < 0.09:            # (5 cm + la maille du relevé)
		print("[ECHEC] VOISINS : cabines trop serrées")
		_ok = false
	_ecart_min = [INF, ""]
	for nom in _came:
		var r: Array = _came[nom]
		print("  CAME %-46s %8.2f à %8.2f (%d mesures)" % [nom, r[0], r[1], r[2]])
	# effort au galet de levier (travaux virtuels) : serrage de 18 kN par mors ESTIMÉ (cabine de 700 kg, 45°, tenue × 3)
	var go: GareOeuf = _lg.gare_oeuf()
	var dy: float = go.bras.y - (go.bras.y * cos(float(go.g["angle_max"])) - go.bras.x * sin(float(go.g["angle_max"])))
	print("  CAME course du galet de levier %.0f mm pour %.0f mm au mors : %.1f kN sur la rampe" % [absf(dy) * 1000.0, float(go.g["course_mors"]) * 1000.0, 18.0 * float(go.g["course_mors"]) / absf(dy)])
	for nom2 in _came_err:
		print("[ECHEC] CAME %s : %d images, d'abord %s" % [nom2, _came_err[nom2][0], _came_err[nom2][1]])
		_ok = false
	if int((_came.get("jeu galet de levier/came", [0, 0, 0]) as Array)[2]) < 100 or not _came.has("séparation : ouverture du mors"):
		print("[ECHEC] CAME : trop peu de mesures")
		_ok = false
	_came = {}
	_came_err = {}


func _mesurer() -> void:
	_mesurer_came()
	_mesurer_voisins()
	var L: float = _lg.longueur_h()
	for e in _lg._vehicules:
		var vh: VehiculeRemontee = e[0]
		if vh != null and (_lg.vaetvient() or String(_lg.zone(float(e[1]))[0]) == "ligne"):
			_phi_max[_phase] = maxf(float(_phi_max.get(_phase, 0.0)), rad_to_deg(absf(vh.phi)))
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	var sm: float = signf(_lg._x_brin(true))
	for i in range(_lg._vehicules.size()):
		var v: VehiculeRemontee = _lg._vehicules[i][0]
		# (véhicules dessinés par nœud seulement : au loin, le nœud est caché et n'est plus posé — chemin GDScript — ou
		# posé sans être vu — noyau : les instances du MultiMesh prennent la même pose)
		if v == null or not v.visible:
			continue
		# (chemin GDScript : au-delà de 250 m du point de vue, posé une image sur quatre)
		if _lg.vue_active and Vector2(v.position.x - _lg.point_vue.x, v.position.z - _lg.point_vue.z).length() > 240.0:
			continue
		var d: float = -v.position.z
		if d < 3.0 or d > L - 3.0:
			continue
		if not _lg.vaetvient() and String(_lg.zone(float(_lg._vehicules[i][1]))[0]) != "ligne":
			continue
		var montee: bool = _lg._cote(v.position) == sm
		if _lg.pulsee() and not _lg.navette():
			var ch: Node3D = v.get_node_or_null("Pince/ChariotPulse")
			if ch == null:
				continue
			var pp: Vector3 = inv * ch.global_position
			var dp: float = -pp.z
			var y_tr: float = _lg.y_cable(dp, montee) - _lg._fleche(dp, montee) - _chute(dp, montee)
			var e_tr: float = absf(pp.y - y_tr)
			_noter(e_tr, "véhicule %d (d = %.0f m) : pince − tracteur %+.3f m" % [i, dp, pp.y - y_tr])
			if e_tr > 1.0 and _diag < 3:
				_diag += 1
				var m: ShaderMaterial = _lg._mat_cable
				var ls: Array = []
				for nom in ["pinces_m", "pinces_d"]:
					var pk: PackedVector4Array = m.get_shader_parameter(nom)
					var l: Array = []
					for c in pk:
						l.append_array([snappedf(c.x, 1), snappedf(c.y, 1), snappedf(c.z, 1), snappedf(c.w, 1)])
					ls.append(l)
				print("  DIAG %s : véhicule %d s %.1f d %.1f, brin %s, x %.2f (x_brin %.2f / %.2f), zone %s, chute %.2f, flèche %.2f ; pinces m %s ; d %s" % [
					_phase, i, float(_lg._vehicules[i][1]), dp, "montée" if montee else "descente", pp.x, _lg._x_brin(true), _lg._x_brin(false),
					str(_lg.zone(float(_lg._vehicules[i][1]))), _chute(dp, montee), _lg._fleche(dp, montee), str(ls[0]), str(ls[1])])
			var yg: float = LigneRemontee.DY_PORTEUR_PULSE + LigneRemontee.R_PORTEUR_PULSE + 0.15
			for zg in [-0.21, 0.21]:
				var g: Vector3 = inv * (ch.global_transform * Vector3(0.0, yg - 0.15, zg))
				var dg: float = -g.z
				var y_top: float = _lg.y_cable(dg, montee) + LigneRemontee.DY_PORTEUR_PULSE - _lg._fleche(dg, montee) + LigneRemontee.R_PORTEUR_PULSE
				var x_p: float = _lg._x_brin(montee) + _lg.decalage_axe(dg)
				var e_g: float = Vector2(g.y - y_top, g.x - x_p).length()
				_noter(e_g, "véhicule %d (d = %.0f m) : galet − porteur %+.3f m vertical, %+.3f m latéral" % [i, dg, g.y - y_top, g.x - x_p])
		elif _lg.tricable():
			# (les demi-chariots sont posés sur le porteur dessiné ; leur milieu doit rester au droit de la pince du
			# véhicule, quel que soit le balancement)
			var dch: Array = v._demi_chariots
			if dch.size() != 2 or not v._chariot_articule or v._pince == null:
				continue
			var tc: Transform3D = v.transform * v._pince.transform
			var dm: float = 0.0
			for k in range(2):
				dm += -(tc * (dch[k] as Node3D).position).z * 0.5
			var dpi: float = -tc.origin.z
			_noter(absf(dm - dpi), "véhicule %d (d = %.0f m) : milieu du chariot − pince %+.3f m le long de la ligne" % [i, d, dm - dpi])
		elif _lg.vaetvient():
			var e_v: float = v.position.y - _lg.y_porteur_dessine(d, montee)
			if _phase == "marche" and not _base_vv.has(i):
				_base_vv[i] = e_v
			if _base_vv.has(i):
				_noter(absf(e_v - float(_base_vv[i])), "véhicule %d (d = %.0f m) : véhicule − porteur %+.3f m (marche %+.3f)" % [i, d, e_v, float(_base_vv[i])])
		else:
			var y_c: float = _lg.y_cable(d, montee) - _lg._fleche(d, montee)
			_noter(absf(v.position.y - y_c), "véhicule %d (d = %.0f m) : pince − câble %+.3f m" % [i, d, v.position.y - y_c])
			# (au-delà du seuil : place du véhicule − place attendue de son abscisse ; non nulle = véhicule montré sans être
			# reposé, cause des échecs au hasard du 17/12/2026 — portée changée par le régulateur en cours de passage)
			if absf(v.position.y - y_c) > SEUIL and _diag < 6:
				_diag += 1
				var sp: float = _lg.s_pose(i)
				var pa: Vector3 = _lg.point(sp)[0]
				var q: Vector3 = _lg._point_cable(float(_lg._vehicules[i][1]))[0]
				var pv: Vector3 = _lg.point_vue
				print("  DIAG %s f=%d v%d d=%.2f s=%.2f s_pose=%.2f | pos−attendu xz %.3f | v→vue %.1f q→vue %.1f jusqua %.0f pas_lod %d lod_k %d cache %s" % [
					_phase, _f, i, d, float(_lg._vehicules[i][1]), sp, Vector2(v.position.x - pa.x, v.position.z - pa.z).length(),
					Vector2(v.position.x - pv.x, v.position.z - pv.z).length(), Vector2(q.x - pv.x, q.z - pv.z).length(),
					_lg._vehicules_jusqua, _lg.pas_lod, _lg._lod_k, str(_lg._caches_loin[i] if i < _lg._caches_loin.size() else -1)])


## Vue de côté, à 9 m, de la cabine en ligne dessinée la plus proche de la gare aval, pendant la phase en cours.
func _capturer(nom: String) -> void:
	var L: float = _lg.longueur_h()
	var best: int = -1
	var bd: float = INF
	for i in range(_lg._vehicules.size()):
		var v: Node3D = _lg._vehicules[i][0]
		var e: float = -v.position.z
		if v.visible and e > 20.0 and e < L - 20.0 and e < bd:
			bd = e
			best = i
	if best < 0:
		return
	var vn: Node3D = _lg._vehicules[best][0]
	var cam: Camera3D = Camera3D.new()
	get_root().add_child(cam)
	var c: Vector3 = vn.global_position + Vector3(0, -1.2, 0)
	cam.global_position = c + vn.global_transform.basis.x.normalized() * 9.0 + Vector3(0, 1.0, 0)
	cam.look_at(c, Vector3.UP)
	cam.fov = 50.0
	cam.make_current()
	await process_frame
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(_capture)
	var img: Image = get_root().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s_%s.png" % [_capture, _lg.name, nom])
		print("  capture %s/%s_%s.png (véhicule %d)" % [_capture, _lg.name, nom, best])
	cam.queue_free()


## Vues des deux gares de la ligne, de trois quarts au-dessus du nez (--capture-gare=dossier).
func _capturer_gare() -> void:
	var L: float = _lg.longueur_h()
	var xf: Transform3D = _lg.global_transform
	DirAccess.make_dir_recursive_absolute(_capture_gare)
	for g in [["amont", L, -1.0], ["aval", 0.0, 1.0]]:
		var d: float = float(g[1])
		var sens: float = float(g[2])     # vers la ligne
		var y: float = _lg.y_cable(d, true)
		var cam: Camera3D = Camera3D.new()
		get_root().add_child(cam)
		cam.global_position = xf * Vector3(28.0, y + 14.0, -(d + sens * 30.0))
		cam.look_at(xf * Vector3(0.0, y - 3.0, -(d - sens * 8.0)), Vector3.UP)
		cam.fov = 60.0
		cam.make_current()
		for k in range(4):
			await process_frame
		var img: Image = get_root().get_texture().get_image()
		if img != null:
			img.save_png("%s/%s_gare_%s.png" % [_capture_gare, _lg.name, String(g[0])])
			print("  capture %s/%s_gare_%s.png" % [_capture_gare, _lg.name, String(g[0])])
		cam.queue_free()


## Vues de côté d'un véhicule de la gare aval au passage de quatre places (--capture-quai=dossier) : « pince » (le
## rail d'ouverture appuie sur le galet), « portes » (fin de la décélération : portes, garde-corps, bulle en mouvement),
## « quai » (portes ouvertes), « sortie » (début du lanceur de sortie). Caméra sur le quai, côté portes (dehors).
func _capturer_quai() -> void:
	# (régulateur de performance figé, détail des remontées au plus haut : la lecture des images fait des saccades,
	# il baissait la portée des véhicules et ceux du bout de la ligne n'étaient plus posés — faux écart pince − câble
	# de 0,1 à 0,2 m, file PC, 17/12/2026)
	var pm = _main.get("perf_manager") if _main != null else null
	if pm != null and (pm as Node).is_processing():
		(pm as Node).set_process(false)
	var rm = _main.get("remontees") if _main != null else null
	if rm != null and int(rm.get("niveau_detail")) > 0:
		rm.call("set_niveau_detail", 0)
	var l_f: float = LigneRemontee.L_FREIN
	for i in range(_lg._vehicules.size()):
		var vn: Node3D = _lg._vehicules[i][0]
		var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
		if not vn.visible or String(z[0]) != "gare_aval":
			continue
		var x: float = float(z[1])
		var l: float = float(z[2])
		var vues: Array = [["pince", 1.2, 0.12], ["portes", l_f + 1.0, 0.05], ["quai", l_f + 5.0, 0.05], ["sortie", l - l_f + 1.0, 0.05]]
		if _lg.gare_oeuf() != null:
			vues.append_array([["came", 1.6, 0.12], ["came_dessous", 2.2, 0.12], ["contour", l * 0.5, 0.1], ["contour_dessous", l * 0.5 + 1.0, 0.1]])
		for c in vues:
			if _quai_faits.has(c[0]) or absf(x - float(c[1])) > float(c[2]):
				continue
			_quai_faits[c[0]] = true
			_quai_occupe = true
			var cab: Node3D = vn.find_child("Caisse", true, false)
			if cab == null:
				cab = vn.find_child("Siege", true, false)
			var pi_: Node3D = vn.get("_pince")
			var cible: Vector3 = (pi_.global_position if c[0] == "pince" and pi_ != null else
				(cab.global_position + Vector3(0, -0.9, 0) if cab != null else vn.global_position + Vector3(0, -2.0, 0)))
			var d: float = 2.4 if c[0] == "pince" else 5.5
			var cam: Camera3D = Camera3D.new()
			get_root().add_child(cam)
			cam.global_position = cible + vn.global_transform.basis.x.normalized() * d + Vector3(0, 0.5 if c[0] == "pince" else 0.9, 0) \
				+ vn.global_transform.basis.z.normalized() * (0.8 if c[0] == "pince" else 1.5)
			if String(c[0]).begins_with("came") or String(c[0]).begins_with("contour"):
				cible = pi_.global_transform * Vector3(0.45, -0.12, 0.0)
				cam.global_position = pi_.global_transform * (Vector3(2.0, -0.75, 1.3) if String(c[0]).ends_with("dessous") else Vector3(1.9, -0.05, 1.5))
			cam.look_at(cible, Vector3.UP)
			cam.fov = 55.0
			cam.make_current()
			for k in range(3):
				await process_frame
			DirAccess.make_dir_recursive_absolute(_capture_quai)
			var img: Image = get_root().get_texture().get_image()
			if img != null:
				img.save_png("%s/%s_quai_%s.png" % [_capture_quai, _lg.name, String(c[0])])
				print("  capture %s/%s_quai_%s.png (véhicule %d, x = %.2f / %.2f)" % [_capture_quai, _lg.name, String(c[0]), i, x, l])
			cam.queue_free()
			_quai_occupe = false
			return
