## Audit des pylônes d'une station : pour chaque ligne (toutes, ou --lignes=a,b), une fois construite par le jeu,
## chaque pylône — distance, hauteur sol → câble, nature (S/C), nombre de galets, déviation par galet sur les deux
## brins — et chaque portée — plus petite garde sous le véhicule chargé (sol sous les deux brins), plus grand survol.
## Les écarts au canevas (outils/canevas_remontees.json) sont marqués « ! ».
## --croisements : à la fin, pour chaque paire de lignes auditées qui se croisent en plan entre leurs gares, altitude des
## deux câbles au point de croisement (brins de montée et de descente, véhicule chargé), écart vertical entre le plus bas
## câble du dessus et le plus haut du dessous, et pylône à deux étages (posé par RemonteesDomaine._croisements) s'il y en a un.
## --strict : le banc échoue (code 1) au premier défaut, et contrôle en plus, véhicule chargé ET balancé
## (DegagementLignes.BALANCE) : la garde au sol sur toute la portée et les deux brins, les bâtiments, les autres lignes
## auditées ; et tout pylône à la hauteur maximale de son type sans raison écrite (réglage `raison_plafond` de la ligne ;
## une hauteur mesurée en est une). Les arbres : banc_degagement.gd (forêt relevée du paquet haute définition).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_audit_pylones.gd -- --mode=normal --station=X.cimes [--lignes=a,b] [--croisements] [--strict]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _a_faire: Array = []
var _lg: Node = null
var _debut: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false
var _defauts: int = 0
var _faites: Array = []
var _strict: bool = "--strict" in OS.get_cmdline_user_args()
var _batiments_vus: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		if "--croisements" in OS.get_cmdline_user_args():
			_croisements()
		if _strict:
			_lignes_voisines()
			var nb: int = 0
			for dec in _main.find_children("*", "DecorPC", true, false):
				for l in (dec.get("_cases_det") as Dictionary).values():
					nb += (l as Array).size()
			print("BANC_AUDIT_PYLONES : %d bâtiment(s) de la carte essayé(s), %d dans un gabarit (gares comprises)" % [nb, _batiments_vus])
			if _faites.is_empty():
				_defaut("aucune ligne auditée")
		print("BANC_AUDIT_PYLONES fini : %d défaut(s)" % _defauts)
		FinBanc.quitter(self, _main, 1 if _strict and _defauts > 0 else 0)
		_lance = false
		_f = -1000000
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _sol(lg: Node, d: float) -> float:
	var v: float = float(lg.get("voie"))
	return maxf(lg.terrain(d), maxf(lg._sol_ligne(v * 0.5 + lg.decalage_axe(d), -d), lg._sol_ligne(-v * 0.5 + lg.decalage_axe(d), -d)))


## Les deux brins passent-ils, à l'abscisse d (altitude y du câble chargé, repère de la ligne), dans un volume où le
## relief de la station n'est pas dessiné (ReliefBuilder.percer_volume : tranchée sous le rocher fin d'un édifice) ?
## Là, la garde se lit sur le décor (banc_gabarit_cabines), pas sur ce relief.
func _percee(lg: Node, d: float, y: float) -> bool:
	var vols: Variant = _main.relief.get("_volumes")
	if not (vols is Dictionary) or (vols as Dictionary).is_empty():
		return false
	var v: float = float(lg.get("voie"))
	for s in [-1.0, 1.0]:
		var w: Vector3 = (lg as Node3D).global_transform * Vector3(s * v * 0.5 + float(lg.decalage_axe(d)), y, -d)
		var dedans: bool = false
		for l in (vols as Dictionary).values():
			for xf in l:
				var q: Vector3 = (xf as Transform3D).affine_inverse() * w
				dedans = dedans or (absf(q.x) <= 1.0 and absf(q.y) <= 1.0 and absf(q.z) <= 1.0)
		if not dedans:
			return false
	return true


func _auditer(lg: Node) -> void:
	var fam: String = String(lg.get("famille"))
	var py: Array = lg.get("pylones")
	var tetes: Array = lg.get("_tetes")
	var dessous: float = VehiculeRemontee.hauteur_cable_gare(fam)
	if fam.begins_with("cabine") and fam not in ["cabine_3s", "cabine_tph", "cabine_funitel"]:
		# (suspente propre à la caisse ou à la ligne : le plancher pend d'autant plus bas)
		dessous += VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), fam, lg.call("places_tc")) - VehiculeRemontee.H_SUSP_CABINE
	var ouvert: bool = fam.begins_with("siege")
	var survol_max: float = 15.0 if ouvert else 60.0
	var bornes: Vector2 = LigneRemontee.bornes_hauteur(fam)
	var L: float = lg.longueur_h()
	print("LIGNE %s (%s) L=%.0f m, %d pylônes, %d véhicules, temps de construction %.1f s" % [lg.name, fam, L, py.size(), lg.nombre_vehicules(), (Time.get_ticks_msec() - _debut) / 1000.0])
	if "--bouts" in OS.get_cmdline_user_args():
		# (--bouts : câble chargé et sol sous les deux brins sur les 60 premiers et derniers mètres)
		for t in [0.0, 10.0, 20.0, 30.0, 40.0, 60.0]:
			for x in [t, L - t]:
				print("  bout d=%6.0f câble %8.2f sol %8.2f terrain %8.2f" % [x, lg._y_chainette(x, true), _sol(lg, x), lg.terrain(x)])
	if "--nez" in OS.get_cmdline_user_args() and not (lg.teleski() or lg.tricable() or lg.vaetvient()):
		for r in lg.get("sorties_retouchees"):
			print("  RETOUCHE ", r)
		_sorties_gare(lg)
		if "--nez-seul" in OS.get_cmdline_user_args():
			return
	if lg.teleski() or lg.tricable() or lg.vaetvient():
		for i in range(py.size()):
			var d0: float = float(py[i]["d"])
			# (ligne coudée : écart latéral du pylône à la droite des deux gares)
			print("  P%-2d d=%6.0f h=%5.1f%s" % [i + 1, d0, float(tetes[i]) - lg.terrain(d0), (" x=%7.1f" % float(py[i]["x"])) if (py[i] as Dictionary).has("x") else ""])
		return
	var prec: float = 0.0
	for i in range(py.size()):
		var d: float = float(py[i]["d"])
		var h: float = float(tetes[i]) - lg.terrain(d)
		var dm: float = rad_to_deg(lg.deviation_pylone(i, true))
		var dd: float = rad_to_deg(lg.deviation_pylone(i, false))
		var notes: PackedStringArray = PackedStringArray()
		var compos: PackedStringArray = PackedStringArray()
		var par_galet: float = 0.0
		for sens in [["montee", dm], ["descente", dd]]:
			var n_s: int = 0
			var n_c: int = 0
			for g in py[i].get(sens[0], []):
				var n: int = int(g[0]) if g[0] != null else 2
				if String(g[1]) == "C":
					n_c += n
				elif String(g[1]) == "S":
					n_s += n
				else:
					n_s += n / 2
					n_c += n / 2
			var dv: float = sens[1]
			# support : galets sous le câble, ligne saillante (déviation > 0) ; compression : creuse (< 0) ; mixte : les deux
			if n_c == 0 and dv < -0.05:
				notes.append("! support où le câble décolle (%s)" % sens[0])
			if n_s == 0 and dv > 0.05:
				notes.append("! compression où le câble décolle (%s)" % sens[0])
			var n_g: int = maxi(n_c if dv < 0.0 else n_s, 1)
			par_galet = maxf(par_galet, absf(dv) / float(n_g))
			compos.append(("%dC" % n_c if n_s == 0 else ("%dS" % n_s if n_c == 0 else "%dSC" % (n_s + n_c))))
		var nature: String = "/".join(compos)
		if lg.pylone_ancien():
			# (téléphérique pulsé : les porteurs glissent sur un sabot courbe, sans galets — c'est son rayon qui se contrôle ;
			# 300 fois le diamètre du porteur : ESTIMÉ)
			var rayon: float = float(lg.sabot_vv()) / maxf(deg_to_rad(maxf(absf(dm), absf(dd))), 0.01)
			var dp: float = maxf(float(lg.reglage("diametre_porteur", 0.0)), 40.5) * 0.001
			nature = "sabot %.1f m, rayon %.1f m" % [float(lg.sabot_vv()), rayon]
			par_galet = 0.0
			if rayon < 300.0 * dp:
				notes.append("! sabot trop court : rayon %.1f m < %.1f m" % [rayon, 300.0 * dp])
		if par_galet > 2.1:
			notes.append("! %.2f°/galet > 2,1°" % par_galet)
		if h > bornes.y + 0.5:
			notes.append("! trop haut (> %.0f m)" % bornes.y)
		if d - prec < (5.0 if i == 0 else 8.0):
			notes.append("! %.0f m du précédent" % (d - prec))
		prec = d
		# garde et survol de la portée qui suit
		var d1: float = float(py[i + 1]["d"]) if i + 1 < py.size() else L
		var garde: float = INF
		var x_garde: float = 0.0
		var survol: float = 0.0
		var au_dessus: float = 0.0            # longueur continue au-dessus du survol courant (15 m, siège)
		var long_max: float = 0.0
		var x: float = d
		var perce: Vector2 = Vector2(INF, -INF)
		while x < d1:
			var y: float = lg._y_chainette(x, true) - dessous
			if _percee(lg, x, y):
				perce = Vector2(minf(perce.x, x), maxf(perce.y, x))
			elif minf(x, L - x) > 30.0 and y - _sol(lg, x) < garde:
				garde = y - _sol(lg, x)
				x_garde = x
			survol = maxf(survol, y - lg.terrain(x))
			au_dessus = au_dessus + 2.0 if y - lg.terrain(x) > survol_max else 0.0
			long_max = maxf(long_max, au_dessus)
			x += 2.0
		if garde < 2.0:
			notes.append("! garde %.1f m à d=%.0f" % [garde, x_garde])
		if perce.x < INF:
			notes.append("(relief de la station percé de d=%.0f à %.0f : garde au banc_gabarit_cabines)" % [perce.x, perce.y])
		# EN 12929-1 § 8.3 : siège à 15 m au plus, 25 m sur une courte dépression (100 m au plus d'un tenant)
		if ouvert and (survol > 25.0 or long_max > 100.0):
			notes.append("! survol %.0f m (%.0f m au-dessus de 15 m)" % [survol, long_max])
		elif not ouvert and survol > survol_max:
			notes.append("! survol %.0f m" % survol)
		for n in notes:
			_defauts += 1 if String(n).begins_with("!") else 0
		# (--origine : h = hauteur calculée par le moteur, g = galets composés d'après l'angle, n = pylône de nez posé
		# ou converti par le moteur, + = pylône intercalé ; sans lettre : hauteur et galets des données)
		var origine: String = ""
		if "--origine" in OS.get_cmdline_user_args():
			origine = " [%s%s%s%s]" % ["h" if bool(py[i].get("h_calcul", false)) else "", "g" if bool(py[i].get("compo_estimee", false)) else "",
				"n" if bool(py[i].get("galets_nez", false)) else "", "+" if bool(py[i].get("reconstitue", false)) else ""]
		print("  P%-2d d=%6.0f h=%5.1f %-9s dev %+5.2f°/%+5.2f° (%.2f°/galet)  portée suiv. garde %5.1f survol %5.1f  %s%s" % [
			i + 1, d, h, nature, dm, dd, par_galet, garde, survol, " ".join(notes), origine])


func _defaut(quoi: String) -> void:
	_defauts += 1
	print("  ! STRICT " + quoi)


const GARDE_MINI: float = 2.0          # (m) sous les skis ou le plancher, véhicule chargé et balancé, en ligne
const GARDE_APPROCHE: float = 1.5      # (m) … à 30 m d'une gare, où le câble descend vers le quai ; plein à 40 m (ESTIMÉ)


## --strict, une ligne : véhicule chargé et balancé sur les deux brins (sol et bâtiments), pylônes au plafond.
func _controler(lg: Node3D) -> void:
	var fam: String = String(lg.get("famille"))
	if lg.teleski() or fam == "cabine_funi":
		return
	var L: float = lg.longueur_h()
	if not (lg.tricable() or lg.vaetvient()):
		var py: Array = lg.get("pylones")
		var tetes: Array = lg.get("_tetes")
		for i in range(py.size()):
			var p: Dictionary = py[i]
			var h: float = float(tetes[i]) - lg.terrain(float(p["d"]))
			var mesure: bool = p.has("h") and not bool(p.get("h_calcul", false)) and absf(h - float(p["h"])) <= 0.6
			if h > LigneRemontee.bornes_hauteur(fam).y - 0.1 and not mesure and String(lg.reglage("raison_plafond", "")) == "":
				_defaut("%s P%d d=%.0f : %.1f m, au plafond de son type sans raison écrite" % [lg.name, i + 1, float(p["d"]), h])
	# (balancé : le bas s'écarte de dessous × sin, remonte de dessous × (1 − cos), et le coin bas descend de la
	# demi-largeur × sin ; sol pris sur toute la largeur balayée)
	var g: Dictionary = DegagementLignes.gabarit(lg)
	var dessous: float = float(g["dessous"]) - DegagementLignes.GARDE
	var demi: float = DegagementLignes.demi_vehicule(fam)
	var v: float = float(lg.get("voie")) * 0.5
	var pire: float = INF
	var ou: float = 0.0
	var manque: float = 0.0
	var ou_m: float = 0.0
	var d: float = 30.0
	while d <= L - 30.0:
		var bas: float = DegagementLignes._y_charge(lg, d, 0.0)
		for cote in [-1.0, 1.0]:
			for b in [-1.0, 0.0, 1.0]:
				var a: float = DegagementLignes.BALANCE * b
				for coin in [-1.0, 1.0]:
					var x: float = cote * v + lg.decalage_axe(d) + dessous * sin(a) + coin * demi * cos(a)
					var y: float = bas - dessous * cos(a) + coin * demi * sin(a)
					var gd: float = y - lg._sol_ligne(x, -d)
					var due: float = lerpf(GARDE_APPROCHE, GARDE_MINI, clampf((minf(d, L - d) - 30.0) / 10.0, 0.0, 1.0))
					if (gd < pire or due - gd > manque) and not _percee(lg, d, y):
						if gd < pire:
							pire = gd
							ou = d
						if due - gd > manque:
							manque = due - gd
							ou_m = d
		d += 2.0
	print("  STRICT %s : garde chargée et balancée %.1f m à d=%.0f" % [lg.name, pire, ou])
	if manque > 0.0:
		_defaut("%s : il manque %.2f m de garde chargée et balancée à d=%.0f" % [lg.name, manque, ou_m])
	for b in DegagementLignes.batiments(g, _main):
		_batiments_vus += 1
		if float(b[1]) > DegagementLignes.GARDE and float(b[2]) > 30.0 and float(b[2]) < L - 30.0:
			_defaut("%s : bâtiment de %.1f m touché de %.1f m à d=%.0f" % [lg.name, b[0], float(b[1]) - DegagementLignes.GARDE, b[2]])


## --strict : véhicules chargés et balancés de deux lignes, l'un contre l'autre ou contre le câble du dessous.
func _lignes_voisines() -> void:
	for i in range(_faites.size()):
		for j in range(_faites.size()):
			var a: Node3D = _faites[i]
			var b: Node3D = _faites[j]
			# (téléski dessus : ses perches traînent au sol, deux téléskis jumeaux vont côte à côte)
			if i == j or a.teleski() or String(a.get("famille")) == "cabine_funi" or String(b.get("famille")) == "cabine_funi":
				continue
			var ga: Dictionary = DegagementLignes.gabarit(a)
			var gb: Dictionary = DegagementLignes.gabarit(b)
			if (ga["c"] as Vector2).distance_to(gb["c"]) > float(ga["r"]) + float(gb["r"]):
				continue
			var pire: float = 0.0
			var ou: Vector2 = Vector2.ZERO
			var d: float = 30.0
			while d < float(ga["L"]) - 30.0:
				var ya: float = DegagementLignes._y_charge(a, d, 0.0)
				for s in [-1.0, 1.0]:
					var w: Vector3 = a.global_transform * Vector3(s * float(ga["voie"]) + a.decalage_axe(d), ya, -d)
					var q: Vector3 = (gb["inv"] as Transform3D) * w
					if -q.z < 30.0 or -q.z > float(gb["L"]) - 30.0:
						continue
					var x: float = absf(q.x - b.decalage_axe(-q.z))
					if absf(x - float(gb["voie"])) > float(ga["demi"]) + float(gb["demi"]):
						continue
					# (a dessus : le bas de ses véhicules contre le câble de b ; b dessus : compté quand les rôles s'échangent)
					var yb: float = maxf(b._y_chainette(-q.z, true), b._y_chainette(-q.z, false)) if not b.has_method("_y_chariot") else DegagementLignes._y_charge(b, -q.z, 0.0)
					if q.y < yb:
						continue
					var m: float = yb - (q.y - (float(ga["dessous"]) - DegagementLignes.GARDE))
					if m > pire:
						pire = m
						ou = Vector2(d, -q.z)
				d += 2.0
			if pire > 0.0:
				_defaut("%s à d=%.0f : véhicule %.1f m sous le câble de %s (d=%.0f)" % [a.name, ou.x, pire, b.name, ou.y])


## --nez : sortie du câble de chaque gare (retour d'utilisateur du 22/12/2026, Lognan : « angle fantôme » au nez). Par
## gare et par brin : galets de la batterie du nez (0 : c'est le premier pylône qui fait le raccord), pente du câble en
## quittant le dernier galet de la gare (> 0 : il monte en s'éloignant), pente au bout de la batterie, premier pylône
## (distance au nez, tête − câble en gare, déviation), et la plus forte courbure du câble libre (hors galets) entre le nez
## et ce pylône (chaînette : 1/a, 0,05°/m d'un câble tendu, jusqu'à 0,5°/m d'une portée raide de télésiège peu
## tendue), et la cassure du câble au dernier galet de la batterie. Fautes (« ! ») : câble qui quitte la gare à plus de
## NEZ_TOL sans galet (angle fantôme ; la flèche d'une portée courte entre deux appuis à la même hauteur en donne
## jusqu'à 1,2°), cassure au bout de la batterie de plus de NEZ_TOL, courbure libre de plus de COURBE_TOL (arrondi fantôme).
const NEZ_TOL: float = 1.5          # °
const COURBE_TOL: float = 0.6       # °/m


func _sorties_gare(lg: Node) -> void:
	var L: float = lg.longueur_h()
	var py: Array = lg.get("pylones")
	var tetes: Array = lg.get("_tetes")
	var h_nez: Array = lg.get("_h_nez")
	var npar: Array = lg.get("_nez_par_pylone")
	for aval in [true, false]:
		var k: int = 0 if aval else 1
		var h: float = float(h_nez[k])
		var sg: float = 1.0 if aval else -1.0
		var d_nez: float = 0.0 if aval else L
		var d_bout: float = d_nez + sg * 2.0 * h              # bout de la batterie (= nez sans batterie)
		var y_g: float = lg._y_nez(aval)
		var i: int = 0 if aval else py.size() - 1
		var d_p: float = float(py[i]["d"]) if not py.is_empty() else L - d_nez
		var n_bat: int = lg._galets_batterie(lg._pente_nez(aval, true)) if h > 0.0 else 0
		for montee in [true, false]:
			var e: float = 0.3
			var a_sortie: float = rad_to_deg(atan((lg.y_cable(d_nez + sg * e, montee) - y_g) / e))
			var a_bout: float = rad_to_deg(atan((lg.y_cable(d_bout + sg * e, montee) - lg.y_cable(d_bout, montee)) / e))
			var a_arc: float = rad_to_deg(atan((lg.y_cable(d_bout, montee) - lg.y_cable(d_bout - sg * e, montee)) / e))
			var cassure: float = a_bout - a_arc if h > 0.0 else 0.0
			# courbure du câble libre, du bout de la batterie au premier pylône, hors de son train de galets
			var n_g: int = 0
			if not py.is_empty():
				for g in py[i].get("montee" if montee else "descente", []):
					n_g += int(g[0]) if g[0] != null else 2
			var demi: float = 0.5 * n_g * PyloneRemontee.PAS_GALET + 1.0
			var c_max: float = 0.0
			var x_c: float = 0.0
			var x: float = d_bout + sg * 1.0
			while sg * (d_p - x) > demi + 1.0:
				var p0: float = atan(lg.y_cable(x, montee) - lg.y_cable(x - sg, montee))
				var p1: float = atan(lg.y_cable(x + sg, montee) - lg.y_cable(x, montee))
				var c: float = absf(rad_to_deg(p1 - p0))
				if c > c_max:
					c_max = c
					x_c = absf(x - d_nez)
				x += sg
			var notes: PackedStringArray = PackedStringArray()
			if h <= 0.0 and absf(a_sortie) > NEZ_TOL:
				notes.append("! angle fantôme %.1f° au nez" % a_sortie)
			if absf(cassure) > NEZ_TOL:
				notes.append("! cassure %.1f° au bout de la batterie" % cassure)
			if c_max > COURBE_TOL:
				notes.append("! arrondi fantôme %.2f°/m à %.0f m" % [c_max, x_c])
			for nt in notes:
				_defauts += 1
			if not notes.is_empty() and h > 0.0:
				# (détail de la batterie fautive : demi-longueur, câble de part et d'autre de son bout)
				var pts: PackedStringArray = PackedStringArray()
				for f in [0.0, 0.5, 0.9, 1.0, 1.1, 1.5, 2.0]:
					var xx: float = d_nez + sg * 2.0 * h * f
					pts.append("%.2f:%.3f" % [absf(xx - d_nez), lg.y_cable(xx, montee) - y_g])
				print("    batterie h=%.2f m, câble %s" % [h, " ".join(pts)])
			print("  NEZ %s %s bat=%2d%s sortie %+6.2f° bout %+6.2f° (cassure %+5.2f°)  P%d à %5.1f m tête-gare %+6.2f m dev %+6.2f° %s  courbe %.2f°/m  %s" % [
				"aval " if aval else "amont", "m" if montee else "d", n_bat, " (pyl)" if bool(npar[k]) else "      ", a_sortie, a_bout, cassure,
				i + 1, absf(d_p - d_nez), (float(tetes[i]) if not tetes.is_empty() else y_g) - y_g,
				rad_to_deg(lg.deviation_pylone(i, montee)) if not py.is_empty() else 0.0,
				"C" if (not py.is_empty() and lg._compression(py[i])) else "S", c_max, " ".join(notes)])


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f >= 0 and (relief == null or not relief.pret) and Time.get_ticks_msec() > 60000:
		print("BANC_AUDIT_PYLONES station pas chargée après 60 s : ÉCHEC")
		_f = -1000000
		FinBanc.quitter(self, _main, 1)
		return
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
		for e in _main.remontees.lignes:
			if _seules.is_empty() or String(e[0].name) in _seules:
				_a_faire.append(e[0])
		_suivante()
		return
	if _lg == null:
		return
	if not bool(_lg.get("pret")):
		if Time.get_ticks_msec() - _debut > 300000:
			print("[ECHEC] %s : pas prête après 300 s" % _lg.name)
			_defauts += 1
			_lg = null
			_suivante()
		return
	_auditer(_lg)
	if _strict:
		_controler(_lg)
	_faites.append(_lg)
	_lg = null
	_suivante()


## Câble d'un brin en repère monde, à d m de la gare aval de la ligne (axe).
func _y_monde(lg: Node, d: float, montee: bool) -> float:
	return (lg as Node3D).to_global(Vector3(0.0, lg._y_chainette(d, montee), -d)).y


func _croisements() -> void:
	var etages: Dictionary = {}
	# (posés par le domaine : la table CROISEMENTS, et les CROISEMENTS_CANDIDATS dont les câbles étaient trop près)
	for c in _main.remontees.croisements_poses:
		etages["%s|%s" % [c[0], c[1]]] = true
		etages["%s|%s" % [c[1], c[0]]] = true
	for i in range(_faites.size()):
		for j in range(i + 1, _faites.size()):
			var a: Node3D = _faites[i]
			var b: Node3D = _faites[j]
			# (même point que le jeu : sur l'axe coudé d'une ligne coudée, RemonteesDomaine._point_croisement)
			var pt: Array = RemonteesDomaine._point_croisement(a as LigneRemontee, b as LigneRemontee)
			if pt.is_empty():
				continue
			var t: float = float(pt[0])
			var u: float = float(pt[1])
			if t <= 0.0 or t >= a.longueur_h() or u <= 0.0 or u >= b.longueur_h():
				continue
			var ya: Array = [_y_monde(a, t, true), _y_monde(a, t, false)]
			var yb: Array = [_y_monde(b, u, true), _y_monde(b, u, false)]
			var sa: float = a.to_global(Vector3(0.0, a.terrain(t), -t)).y
			var sb: float = b.to_global(Vector3(0.0, b.terrain(u), -u)).y
			var hi: Node3D = a if minf(ya[0], ya[1]) >= minf(yb[0], yb[1]) else b
			var ecart: float = minf(ya[0], ya[1]) - maxf(yb[0], yb[1]) if hi == a else minf(yb[0], yb[1]) - maxf(ya[0], ya[1])
			print("CROISEMENT %s d=%.0f/%.0f câble %.1f/%.1f (sol %.1f, h %.1f) × %s d=%.0f/%.0f câble %.1f/%.1f (sol %.1f, h %.1f) : dessus %s, écart %.1f m%s" % [
				a.name, t, a.longueur_h(), ya[0], ya[1], sa, minf(ya[0], ya[1]) - sa, b.name, u, b.longueur_h(), yb[0], yb[1], sb,
				minf(yb[0], yb[1]) - sb, hi.name, ecart,
				" (pylône à deux étages)" if etages.has("%s|%s" % [a.name, b.name]) else ""])
