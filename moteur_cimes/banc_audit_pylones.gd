## Audit des pylônes d'une station : pour chaque ligne (toutes, ou --lignes=a,b), une fois construite par le jeu,
## chaque pylône — distance, hauteur sol → câble, nature (S/C), nombre de galets, déviation par galet sur les deux
## brins — et chaque portée — plus petite garde sous le véhicule chargé (sol sous les deux brins), plus grand survol.
## Les écarts au canevas (outils/canevas_remontees.json) sont marqués « ! ».
## --croisements : à la fin, pour chaque paire de lignes auditées qui se croisent en plan entre leurs gares, altitude des
## deux câbles au point de croisement (brins de montée et de descente, véhicule chargé), écart vertical entre le plus bas
## câble du dessus et le plus haut du dessous, et pylône à deux étages (posé par RemonteesDomaine._croisements) s'il y en a un.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_audit_pylones.gd -- --mode=normal --station=X.cimes [--lignes=a,b] [--croisements]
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
		print("BANC_AUDIT_PYLONES fini : %d défaut(s)" % _defauts)
		FinBanc.quitter(self, _main, 0)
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
	print("LIGNE %s (%s) L=%.0f m, %d pylônes, temps de construction %.1f s" % [lg.name, fam, L, py.size(), (Time.get_ticks_msec() - _debut) / 1000.0])
	if "--bouts" in OS.get_cmdline_user_args():
		# (--bouts : câble chargé et sol sous les deux brins sur les 60 premiers et derniers mètres)
		for t in [0.0, 10.0, 20.0, 30.0, 40.0, 60.0]:
			for x in [t, L - t]:
				print("  bout d=%6.0f câble %8.2f sol %8.2f terrain %8.2f" % [x, lg._y_chainette(x, true), _sol(lg, x), lg.terrain(x)])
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
			_lg = null
			_suivante()
		return
	_auditer(_lg)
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
