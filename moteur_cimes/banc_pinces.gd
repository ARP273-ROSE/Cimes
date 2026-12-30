## Banc des pinces (chantier « mécanismes réels », étapes 1 et 2), sans écran :
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pinces.gd [-- --famille-ligne=F]
## 1. Cinématique (PinceCable) : t = 0 → 1 → 0, continuité (aucun saut > 2 cm par pas de 0,05), mors fermé à t = 0,
##    ouverture du mors, course du galet, compression des ressorts dans les ordres de grandeur (§ 2 du plan).
## 2. Véhicules (télésièges, télécabines, funitel, pinces fixes) : la pose réelle des pièces suit la cinématique
##    (galet de came, ressorts), rien sous la génératrice basse du câble au droit du câble (|x| < 3 cm), pince fixe
##    immobile ; triangles de la pince.
## 3. Une ligne courte débrayable (600 m) : marche, arrêt normal, reprise, ARRÊT D'URGENCE, reprise ; à chaque image,
##    pour chaque véhicule en gare, centre du galet de came (pose réelle du véhicule) − rail d'ouverture dessiné : le
##    rail doit rester posé sur le galet (écart au contact < 1 cm) ; en ligne, pince fermée. Code de sortie 1 sinon.
## 4. À chaque situation, puis pendant la FERMETURE (véhicules rangés un à un pendant que la ligne tourne) : pinces en ligne
##    à moins de 1 cm du câble DESSINÉ (cable_dessine.gd). Ce banc ne regardait que la pince elle-même et son rail : 58 cm
##    d'écart au câble pendant la fermeture lui échappaient (30/12/2026 ; toutes les lignes : banc_pince_cable.gd).
extends SceneTree

const CableDessine = preload("res://cimes/cable_dessine.gd")
var _cd: RefCounted = null
var _cable_prec: Dictionary = {}
var _err_cable: float = 0.0
var _ou_cable: String = ""
var _n_cable: int = 0
var _n_ranges: int = 0

var _ok: bool = true
var _f: int = 0
var _vs: Array = []
var _ll: LigneRemontee = null
var _phase: String = "construction"
var _tp: int = 0
var _err_rail: float = 0.0
var _n_mesures: int = 0
var _n_ouvertes_en_ligne: int = 0
var _ou: String = ""


func _initialize() -> void:
	_cinematique()
	var fams: Array = ["siege_doppelmayr_e98_6", "siege_poma_ocr6", "siege_leitner_4", "cabine_omega4", "cabine_diamond",
		"cabine_ancienne", "siege_fixe_4", "siege_fixe_2"]
	if Modeles3D.existe("telecabine_oeuf"):
		fams.append("cabine_ancienne:telecabine_oeuf")       # (pince de son kit, pince_d)
	# accroche du bras à la pince (BRAS) : chaque modèle de caisse et de suspente — famille:modèle:places
	fams.append_array(["cabine_diamond:cabine_moderne_10:10", "cabine_sigma_diamond:cabine_moderne_8:8",
		"cabine_diamond::10", "cabine_sigma_diamond::8", "cabine_omega4:telecabine_omega5:10", "siege_poma_ocr6",
		"siege_doppelmayr_e98_4", "siege_fixe_3", "siege_fixe_4:siege_fixe_4b"])
	var x: float = 0.0
	for f_m in fams:
		var fam: String = String(f_m).get_slice(":", 0)
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = fam
		if ":" in String(f_m) and not fam.begins_with("cabine"):
			v.modele_siege = String(f_m).get_slice(":", 1)          # (siège d'un modèle : famille:modèle)
		elif ":" in String(f_m):
			v.modele_cabine = String(f_m).get_slice(":", 1)
			v.places_cabine = 4 if String(f_m).get_slice_count(":") < 3 else int(String(f_m).get_slice(":", 2))
		v.cabine = fam.begins_with("cabine")
		v.position = Vector3(x, 0, 0)
		x += 6.0
		get_root().add_child(v)
		_vs.append(v)
	var vf: VehiculeRemontee = VehiculeRemontee.new()
	vf.famille = "cabine_3s"
	vf.ecart_funitel = LigneRemontee.E_FUNITEL
	vf.position = Vector3(x, 0, 0)
	get_root().add_child(vf)
	_vs.append(vf)
	var ll: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
	ll.profil = prof
	ll.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
	ll.famille = "siege_doppelmayr_e98_6"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--famille-ligne="):
			ll.famille = a.trim_prefix("--famille-ligne=")
	ll.voie = 5.0
	ll.vitesse = 5.0
	ll.espacement = 12.0
	ll.sens_droite = true
	ll.nom_ligne = "Banc"
	ll.diametre_cable = 47.0
	ll.position = Vector3(0, 0, 50)
	get_root().add_child(ll)
	ll.construire()
	_ll = ll


func _echec(msg: String) -> void:
	print("[ECHEC] ", msg)
	_ok = false


func _cinematique() -> void:
	# gabarit du moteur, puis celui de chaque famille du modèle privé (s'il est là)
	var gs: Array = [["moteur", {}]]
	for c in ["doppelmayr", "leitner", "poma", "oeuf"]:
		var g0: Dictionary = PinceCable.geo(c)
		if not g0.is_empty():
			gs.append([PinceCable.nom_glb(c), g0])
	for e in gs:
		var g: Dictionary = e[1]
		var g_prec: Vector2 = PinceCable.galet(0.0, g)
		var l_prec: float = PinceCable.longueur_ressort(0.0, g)
		var t: float = 0.0
		for k in range(41):
			t = float(k) / 20.0 if k <= 20 else float(40 - k) / 20.0
			var gl: Vector2 = PinceCable.galet(t, g)
			var l: float = PinceCable.longueur_ressort(t, g)
			if (gl - g_prec).length() > 0.02 or absf(l - l_prec) > 0.02:
				_echec("%s : saut de la cinématique à t = %.2f" % [e[0], t])
			g_prec = gl
			l_prec = l
		var ouv: float = PinceCable.ouverture_mors(1.0, g)
		var course: float = (PinceCable.galet(1.0, g) - PinceCable.galet(0.0, g)).length()
		var comp: float = 1.0 - PinceCable.longueur_ressort(1.0, g) / PinceCable.longueur_ressort(0.0, g)
		# physique du ressort : effort au mors = raideur × écrasement × rapport de levier ; tenue au glissement sur le
		# câble, frottement acier sur câble graissé MU (ESTIMÉ), deux faces de mors, pour le véhicule chargé le plus lourd
		# (cabine de 10 places, 1 900 kg ESTIMÉ) sur une pente de 100 % (45°) en arrêt d'urgence (1,5 m/s²)
		var f_mors: float = PinceCable.effort_ressorts(0.0, g) * PinceCable.rapport_levier(g)
		var tenue: float = 2.0 * MU * f_mors
		var besoin: float = 1900.0 * (9.81 * sin(PI / 4.0) + 1.5)
		print("CINEMATIQUE %-10s mors %.1f mm (t=1), galet %.0f mm, ressorts −%.1f %%, angle %.1f°, mors à t=0 : %.2f mm ; levier %.2f, raideur %.0f kN/m, ressorts %.1f → %.1f kN, serrage %.1f kN, tenue %.1f kN pour %.1f kN (×%.1f)" % [
			e[0], ouv * 1000.0, course * 1000.0, comp * 100.0, rad_to_deg(PinceCable.angle(1.0, g)), PinceCable.ouverture_mors(0.0, g) * 1000.0,
			PinceCable.rapport_levier(g), PinceCable.raideur(g) / 1000.0, PinceCable.effort_ressorts(0.0, g) / 1000.0,
			PinceCable.effort_ressorts(1.0, g) / 1000.0, f_mors / 1000.0, tenue / 1000.0, besoin / 1000.0, tenue / besoin])
		var c_min: float = 0.04 if not g.is_empty() else 0.12
		# (pince_d, l'œuf : galet de came sur un levier plus court, course relevée 46 mm — le plancher de 50 mm était celui
		# de la pince Diamond, ESTIMÉ)
		if ouv < 0.010 or ouv > 0.016 or course < (0.04 if g.has("course_mors") else 0.05) or course > 0.15 or comp < c_min or comp > 0.25 or PinceCable.ouverture_mors(0.0, g) > 1e-6:
			_echec("%s : cinématique hors des ordres de grandeur" % e[0])
		if tenue < 3.0 * besoin:
			_echec("%s : tenue au glissement insuffisante" % e[0])


## Frottement des mors sur le câble graissé (ESTIMÉ : acier sur câble, 0,2 à 0,3).
const MU: float = 0.25


## Centre du galet de came d'une pièce mobile (repère de la pince) et rayon, d'après son gabarit.
func _roue(m: Node3D) -> Vector2:
	var g: Dictionary = m.get_meta("geo", {})
	var r0: Vector3 = VehiculeRemontee.A108_ROUE
	if g.has("pivot"):
		r0 = Vector3(float(g["roue"][0]) - float(g["pivot"][0]), float(g["roue"][1]) - float(g["pivot"][1]), 0)
	var w: Vector3 = m.transform * r0
	return Vector2(w.x, w.y)


func _tri(n: Node) -> int:
	var tot: int = 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for k in range(m.get_surface_count()):
			var ar: Array = m.surface_get_arrays(k)
			tot += (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if ar[Mesh.ARRAY_INDEX] != null else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tot


## Plus bas sommet de la pince au droit du câble (|x| < 3 cm), repère de la pince.
func _plus_bas(p: Node3D) -> float:
	var y_min: float = 1.0
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or not (mi as Node3D).is_visible_in_tree():
			continue
		var xf: Transform3D = LigneRemontee._relatif(p, mi)
		for k in range(m.get_surface_count()):
			for v in (m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w: Vector3 = xf * v
				if absf(w.x) < 0.03 and absf(w.z) < 0.6:
					y_min = minf(y_min, w.y)
	return y_min


func _vehicules() -> void:
	for v in _vs:
		var vh: VehiculeRemontee = v
		var p: Node3D = vh._pince
		if p == null or vh._machoire == null:
			# funitel : quatre pinces sur le cadre
			var e_f: float = 0.0
			for k2 in range(21):
				vh.ouvrir_pince(float(k2) / 20.0)
				for m in vh._machoires:
					e_f = maxf(e_f, _roue(m).distance_to(PinceCable.galet(float(k2) / 20.0, (m as Node3D).get_meta("geo", {}))))
			vh.ouvrir_pince(0.0)
			print("VEHICULE funitel : %d pinces, galet−cinématique %.1f mm, ressorts %d, galets %d" % [vh._machoires.size(), e_f * 1000.0, vh._ressorts.size(), vh._galets_roul.size()])
			if vh._machoires.size() != 4 or e_f > 0.001:
				_echec("funitel : pose des pinces")
			continue
		var fixe: bool = vh.constructeur() == "fixe"
		var avant: Array = p.find_children("*", "Node3D", true, false).map(func(n: Node3D) -> Transform3D: return n.transform)
		var err_g: float = 0.0
		var err_r: float = 0.0
		var bas: float = 1.0
		for k in range(21):
			var t: float = float(k) / 20.0
			vh.ouvrir_pince(t)
			if not fixe:
				var mach: Node3D = vh._machoire
				var g: Dictionary = mach.get_meta("geo", {})
				err_g = maxf(err_g, _roue(mach).distance_to(PinceCable.galet(t, g)))
				for r in vh._ressorts:
					var l: float = (r as Node3D).basis.y.length() * float(g.get("l_ressort", PinceCable.L_RESSORT))
					if g.has("tige"):
						var at: Vector2 = PinceCable._v2(g["tige"]["attache"])
						l = float(g["l_ressort"]) + (Vector2((r as Node3D).position.x, (r as Node3D).position.y) - at).dot(PinceCable._v2(g["tige"]["axe"]))
					err_r = maxf(err_r, absf(l - PinceCable.longueur_ressort(t, g)))
			if k == 0 or k == 20:
				bas = minf(bas, _plus_bas(p))
		var bouge: bool = false
		if fixe:
			var apres: Array = p.find_children("*", "Node3D", true, false).map(func(n: Node3D) -> Transform3D: return n.transform)
			bouge = apres != avant
		vh.ouvrir_pince(0.0)
		print("VEHICULE %-24s pince %5d triangles, galet−cinématique %.1f mm, ressorts %.1f mm, plus bas au droit du câble %.1f mm (génératrice −23,5), ressorts %d, galets %d%s" % [
			vh.famille + (" (funitel)" if vh.ecart_funitel > 0.0 else ""), _tri(p), err_g * 1000.0, err_r * 1000.0, bas * 1000.0,
			vh._ressorts.size(), vh._galets_roul.size(), ", FIXE immobile" if fixe and not bouge else ""])
		# (génératrice basse d'un câble de 47 mm, 1,5 mm de tolérance : mors des modèles faits pour 42 à 50 mm, allégés)
		# (pince_d, l'œuf : collier qui passe SOUS le câble, 19 mm d'épaisseur)
		var bas_mini: float = -0.045 if vh.cle_pince() == "oeuf" else -0.025
		if err_g > 0.001 or err_r > 0.001 or bas < bas_mini or bouge:
			_echec("%s : pose de la pince" % vh.famille)
		_bras(vh)


## Accroche du bras de suspente à la pince (retour d'utilisateur du 22/12/2026, Lognan : « le trou du haut du bras est
## sous la pièce horizontale de la pince, il doit être dedans »). Repère du véhicule : logement = traversée de la pince
## (triangles) par la verticale de l'axe du bras (pivot) ; haut du bras = plus haut sommet des pièces suspendues à moins
## de 6 cm de cette verticale. Échec si l'axe est à plus de 5 mm du milieu du logement ou si le haut du bras n'atteint
## pas ce milieu.
func _bras(vh: VehiculeRemontee) -> void:
	var p: Node3D = vh._pince
	var piv: Vector3 = vh.pivot
	# haut du bras : plus haut sommet des pièces suspendues près de l'axe (en x à 12 cm, en z à 25 cm : le bras du siège
	# 4 places du modèle monte derrière le câble), sous l'axe + 0,3 m
	var haut: Vector3 = Vector3(0, -INF, 0)
	for mi in vh.find_children("*", "MeshInstance3D", true, false):
		if p.is_ancestor_of(mi):
			continue
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var xf: Transform3D = LigneRemontee._relatif(vh, mi)
		for k in range(m.get_surface_count()):
			for v in (m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w: Vector3 = xf * v
				if absf(w.x - piv.x) < 0.12 and absf(w.z - piv.z) < 0.25 and w.y < piv.y + 0.3 and w.y > piv.y - 0.4 and w.y > haut.y:
					haut = w
	# colonne du logement : l'axe, ou le haut du bras s'il n'est pas à sa verticale (à plus de 6 cm)
	var col: Vector3 = piv
	if is_finite(haut.y) and Vector2(haut.x - piv.x, haut.z - piv.z).length() > 0.06:
		col = Vector3(haut.x, piv.y, haut.z)
	var ys: Array = []
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or String(mi.name).contains("loin"):
			continue
		var xf: Transform3D = LigneRemontee._relatif(vh, mi)
		for k in range(m.get_surface_count()):
			var ar: Array = m.surface_get_arrays(k)
			var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var I: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
			for t in range(0, I.size() - 2, 3):
				var y: float = _verticale(xf * V[I[t]], xf * V[I[t + 1]], xf * V[I[t + 2]], col.x, col.z)
				if not is_nan(y):
					ys.append(y)
	ys.sort()
	var lo: float = NAN
	var hi: float = NAN
	var meilleur: float = INF
	for i in range(ys.size() - 1):
		var d: float = 0.0 if col.y >= ys[i] and col.y <= ys[i + 1] else minf(absf(col.y - ys[i]), absf(col.y - ys[i + 1]))
		if ys[i + 1] - ys[i] > 0.004 and d < meilleur and d < 0.15:
			meilleur = d
			lo = ys[i]
			hi = ys[i + 1]
	var nom: String = vh.famille + (":" + vh.modele_cabine if not vh.modele_cabine.is_empty() else "") + (":%d" % vh.places_cabine if vh.cabine else "")
	var ou: String = "" if col == piv else " (haut du bras en x %.3f z %.3f, colonne du logement)" % [col.x, col.z]
	if is_nan(lo):
		print("BRAS %-40s pince %-10s axe (%.3f ; %.3f)%s, aucun logement de pince à sa verticale, haut du bras %.3f" % [nom, vh.cle_pince(), piv.x, piv.y, ou, haut.y])
		return
	var cm: float = (lo + hi) * 0.5
	print("BRAS %-40s pince %-10s axe (%.3f ; %.3f)%s, logement %.3f à %.3f (milieu %.3f) : axe − milieu %+.0f mm ; haut du bras %+.0f mm au-dessus du bas du logement" % [
		nom, vh.cle_pince(), piv.x, piv.y, ou, lo, hi, cm, (piv.y - cm) * 1000.0, (haut.y - lo) * 1000.0])
	if absf(piv.y - cm) > 0.005 or haut.y < cm:
		_echec("%s : bras hors du logement de la pince" % nom)


## y du point de la verticale (x, z) dans le triangle abc, NAN hors du triangle.
static func _verticale(a: Vector3, b: Vector3, c: Vector3, x: float, z: float) -> float:
	var d1: float = (b.x - a.x) * (z - a.z) - (b.z - a.z) * (x - a.x)
	var d2: float = (c.x - b.x) * (z - b.z) - (c.z - b.z) * (x - b.x)
	var d3: float = (a.x - c.x) * (z - c.z) - (a.z - c.z) * (x - c.x)
	if not ((d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0)):
		return NAN
	var s: float = d1 + d2 + d3
	if absf(s) < 1e-12:
		return NAN
	return (d2 * a.y + d3 * b.y + d1 * c.y) / s


## Distance pince – câble tracé, deux images de suite sur dix.
func _mesurer_cable() -> void:
	if _f % 10 > 1 or _ll._mat_cable == null:
		return
	if _cd == null:
		_cd = CableDessine.new(_ll, [_ll._mat_cable])
	_cd.relire()
	# (les creux du câble entre véhicules ne sont dessinés qu'autour du point de vue : tenu au premier pylône)
	var ici: Vector3 = _ll.point_vue
	_ll.point_vue = Vector3(0, 0, -150.0)
	if ici.z > -149.0:
		return
	for i in range(_ll._vehicules.size()):
		var v: VehiculeRemontee = _ll._vehicules[i][0]
		if not v.visible or v._pince == null or v.position.y < -1500.0 or absf(v.position.z + 150.0) > 100.0 or String(_ll.zone(_ll._vehicules[i][1])[0]) != "ligne":
			continue
		var l: float = (_cd.ecart(v._pince.global_position) as Vector3).length()
		var pr: Array = _cable_prec.get(i, [-9, 0.0])
		_cable_prec[i] = [_f, l]
		if int(pr[0]) != _f - 1:
			continue
		_n_cable += 1
		l = minf(l, float(pr[1]))
		if l > _err_cable:
			_err_cable = l
			_ou_cable = "%s, véhicule %d, d=%.0f m" % [_phase, i, -v.position.z]


func _mesurer() -> void:
	_mesurer_cable()
	var l_tot: int = _ll._vehicules.size()
	for i in range(l_tot):
		var v: VehiculeRemontee = _ll._vehicules[i][0]
		var s: float = float(_ll._vehicules[i][1])
		var z: Array = _ll.zone(s)
		if String(z[0]) == "ligne":
			# (0,1° : le mors suit la place avec une image de retard, 0,034° au plus, 0,05 mm — 28/12/2026)
			if v._machoire != null and absf(v._machoire.rotation.z) > deg_to_rad(0.1):
				_n_ouvertes_en_ligne += 1
			continue
		if v._machoire == null or not v.visible:
			continue
		var aval: bool = String(z[0]) == "gare_aval"
		var x: float = float(z[1])
		var l: float = float(z[2])
		if minf(x, l - x) > LigneRemontee.L_OUVERTURE + LigneRemontee.L_REFERMETURE + 0.4:
			continue           # (pas de rail d'ouverture au milieu de la gare)
		# rail dessiné à cette place (même formule que LigneRemontee._rail_ouverture)
		var s0: float = _ll.s_gare(aval, 0.0)
		var gp: Dictionary = PinceCable.geo_ligne(_ll)
		var rr: float = float(gp.get("r_roue", VehiculeRemontee.A108_R_ROUE))
		var gl: Vector2 = PinceCable.galet(_ll.ouverture_pince(clampf(x, 0.0, l), l), gp)
		var rail: Vector3 = _ll.global_transform * ((_ll.point(s0 + x)[0] as Vector3) + _ll._dehors(s0 + x) * gl.x
			+ Vector3(0, gl.y + rr + 0.024, 0))
		var r2: Vector2 = _roue(v._machoire)
		var roue: Vector3 = v._pince.global_transform * Vector3(r2.x, r2.y, 0)
		var e: float = absf(roue.distance_to(rail) - (rr + 0.024))
		if e > _err_rail:
			_err_rail = e
			_ou = "%s x=%.2f/%.2f t=%.2f roue %s rail %s" % [z[0], x, l, _ll.ouverture_pince(clampf(x, 0.0, l), l), str(roue), str(rail)]
		_n_mesures += 1


func _process(_d: float) -> bool:
	_f += 1
	_tp += 1
	if _f == 90:
		_vehicules()
	match _phase:
		"construction":
			if _tp > 60 and _ll._vehicules.size() > 0 and _ll.vitesse_reelle > 0.5 * _ll.vitesse:
				_changer("marche")
			elif _tp > 60 * 200:
				_echec("ligne jamais lancée")
				return _fin()
		"marche":
			_mesurer()
			if _tp >= 60 * 20:
				print("  t=%.0f s : arrêt normal" % (_f / 60.0))
				_ll.arreter()
				_changer("arret")
		"arret":
			_mesurer()
			if _tp >= 60 * 12:
				_ll.demarrer()
				_changer("reprise")
		"reprise":
			_mesurer()
			if _tp >= 60 * 15:
				print("  t=%.0f s : ARRÊT D'URGENCE à %.2f m/s" % [_f / 60.0, _ll.vitesse_reelle])
				_ll.arret_urgence()
				_changer("urgence")
		"urgence":
			_mesurer()
			if _tp >= 60 * 10:
				_ll.rearmer()
				_ll.demarrer()
				_changer("reprise2")
		"reprise2":
			_mesurer()
			if _tp >= 60 * 15:
				_ll.rangement = load("res://scripts/rangement_ligne.gd").new(_ll,
					{String(_ll.name): {"type": "souterrain", "ou": ["amont"], "part": "tout", "nombre": 0}})
				_ll.rangement.preparer()
				_ll.rangement.fermer()
				_ll.rangement.c.t_charges = 0.0
				_ll.rangement.c.aller(_ll.rangement.Calcul.SE_VIDE)
				OccupationRemontees.heure_forcee = 5.0
				print("  t=%.0f s : fermeture" % (_f / 60.0))
				_changer("fermeture")
		"fermeture":
			_mesurer_cable()
			_n_ranges = maxi(_n_ranges, _ll.rangement.c.ranges())
			if _tp >= 60 * 60:
				return _fin()
	return false


func _changer(p: String) -> void:
	_phase = p
	_tp = 0


func _fin() -> bool:
	print("LIGNE %s : %d mesures en gare, galet − rail d'ouverture : écart au contact maxi %.1f mm ; pinces ouvertes en ligne : %d" % [
		_ll.famille, _n_mesures, _err_rail * 1000.0, _n_ouvertes_en_ligne])
	print("  écart maxi : ", _ou)
	if _n_mesures < 100 or _err_rail > 0.01 or _n_ouvertes_en_ligne > 0:
		_echec("galet et rail d'ouverture")
	print("CABLE : %d mesures en ligne, pince − câble dessiné : %.1f cm au pire (%s) ; %d véhicule(s) rangé(s)" % [
		_n_cable, _err_cable * 100.0, _ou_cable, _n_ranges])
	if _n_cable < 100 or _err_cable > 0.01 or _n_ranges == 0:
		_echec("pince et câble dessiné")
	print("BANC_PINCES ", "OK" if _ok else "ECHEC")
	quit(0 if _ok else 1)
	return true
