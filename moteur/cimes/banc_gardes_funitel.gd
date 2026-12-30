## Garde au sol des cabines de funitel aux deux gares : du nez (d = 0) à 80 m en ligne, dessous de la cabine moins neige (GARDE_MINI
## au moins). Puis les galets de chaque pylône : le câble doit appuyer du bon côté (support : il passe dessus et redescend ;
## compression : il passe dessous et remonte ; mixte : l'un puis l'autre).
##   godot --headless --path moteur -s cimes/banc_gardes_funitel.gd -- --mode=normal --depart=domaine --station=STATION.cimes
extends SceneTree
const GARDE_MINI: float = 0.4             # m, à moins de 3 m du quai (cabine vide)
const GARDE_LIGNE: float = 1.0            # m, au-delà (cabine vide)
const GARDE_CHARGE: float = 0.5           # m, au-delà de 3 m, cabine pleine et balancée de BALANCE
const BALANCE: float = 0.20               # rad : le plus fort tangage relevé (banc_cadre_funitel)
const PENTE_MAX: float = 1.0              # talus près de la tranchée : 45° au plus
var _echecs: int = 0
var _m: Node
func _initialize() -> void:
	_m = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_m)
	_go()
func _go() -> void:
	while _m.get("relief") == null or not _m.relief.pret or _m.remontees == null or not _m.remontees.pret:
		await process_frame
	for k in range(60):
		await process_frame
	if not _m.mode_skieur:
		_m.basculer_skieur()
	var cles: Array = []
	for lg0 in _m.remontees.find_children("*", "Node3D", true, false):
		if lg0 is LigneRemontee and lg0.funitel():
			cles.append(String(lg0.name))
	for cle in cles:
		var lg: LigneRemontee = _m.remontees._ligne_nommee(cle)
		if lg == null:
			continue
		for aval in [true, false]:
			_m.aller_a_remontee(lg)
			for k in range(300):
				await process_frame
			var L: float = lg.longueur_h()
			var bas: float = lg.H_CABLE_GARE - CabineFunitel.suspente(lg.livree_ligne()) - 0.08 - 2.30
			print("GARE %s %s L=%.1f H_CABLE_GARE=%.2f plancher sous cable, y0 terrain=%.2f, voie %.1f" % [lg.nom_ligne, "aval" if aval else "amont", L, lg.H_CABLE_GARE, lg.terrain(0.0 if aval else L), lg.voie])
			var pire: float = INF
			var pire_l: float = INF
			var pire_c: float = INF
			var ou_l: float = 0.0
			var ou_c: float = 0.0
			var ou: float = 0.0
			var hp: float = CabineFunitel.suspente(lg.livree_ligne()) + 0.08 + 2.30
			for dd2 in range(0, 161):
				var d: float = dd2 * 0.5
				var dd: float = d if aval else L - d
				var bas_c: float = INF
				var haut: float = -INF
				for i in range(1, lg._boucle.size()):
					var q0: Vector3 = lg._boucle[i - 1]
					var q1: Vector3 = lg._boucle[i]
					if (-q0.z - dd) * (-q1.z - dd) > 0.0 or absf(q1.z - q0.z) < 1e-4:
						continue
					var c: Vector3 = q0.lerp(q1, (-dd - q0.z) / (q1.z - q0.z))
					var am: float = atan(absf(q1.y - q0.y) / maxf(absf(q1.z - q0.z), 1e-3))
					var sol: float = -INF
					for zx in [-1.3, 0.0, 1.3]:
						for x in [-1.4, 0.0, 1.4]:
							var p: Vector3 = lg.global_transform * Vector3(c.x + x, 0, -dd + zx)
							sol = maxf(sol, _m.relief.hauteur_sol(p.x, p.z) - lg.global_position.y)
					var fl: float = lg._fleche(dd, lg._cote(c) == signf(lg._x_brin(true))) if lg._n_appuis > 1 else 0.0
					if c.y - fl - hp - sol < bas_c - haut:
						bas_c = c.y - fl - hp
						haut = sol
				if is_inf(bas_c):
					continue
				if bas_c - haut < pire and d > 0.6:
					pire = bas_c - haut
					ou = d
				if d >= 3.0 and bas_c - haut < pire_l:
					pire_l = bas_c - haut
					ou_l = d
				# pleine : flèche en plus sous sa charge (P·a·b / H·l) ; balancée : le bas du bout de la caisse descend
				var ap: PackedFloat32Array = lg._appuis
				var kp: int = clampi(ap.bsearch(dd), 1, ap.size() - 1)
				var plus: float = OccupationRemontees.PAX_KG * lg.places_vehicule() * 9.81 / lg._tension \
						* maxf(dd - ap[kp - 1], 0.0) * maxf(ap[kp] - dd, 0.0) / (ap[kp] - ap[kp - 1]) if dd > ap[0] and dd < ap[ap.size() - 1] else 0.0
				plus += 1.3 * sin(BALANCE) - hp * (1.0 - cos(BALANCE))
				if d >= 3.0 and bas_c - haut - plus < pire_c:
					pire_c = bas_c - haut - plus
					ou_c = d
				if int(d * 2) in [0, 2, 4, 8, 12, 16, 20, 26, 32, 40, 50, 60, 80, 100, 120, 160]:
					print("  d=%5.1f dessous %8.2f neige %8.2f garde %6.2f  relief brut %8.2f" % [d, bas_c, haut, bas_c - haut, lg.terrain(dd)])
			print("GARDE %s %s : au moins %.2f m, à %.1f m du nez" % [lg.nom_ligne, "aval" if aval else "amont", pire, ou])
			print("GARDE %s %s, hors du quai : vide %.2f m à %.1f m du nez ; pleine et balancée %.2f m à %.1f m" % [lg.nom_ligne, "aval" if aval else "amont", pire_l, ou_l, pire_c, ou_c])
			_talus(lg, aval, L)
			_bout(lg, aval, L)
			if pire < GARDE_MINI or pire_l < GARDE_LIGNE or pire_c < GARDE_CHARGE:
				_echecs += 1
				print("[ECHEC] %s %s : garde au sol de %.2f m" % [lg.nom_ligne, "aval" if aval else "amont", pire])
		_galets(lg)
	print("BANC_GARDES_FUNITEL %s" % ("OK" if _echecs == 0 else "ECHEC"))
	FinBanc.quitter(self, _m, 0 if _echecs == 0 else 1)


## Talus le plus raide autour de la sortie, mesuré sur un mètre, comparé au relief d'origine de la station.
func _talus(lg: LigneRemontee, aval: bool, L: float) -> void:
	var pire: float = 0.0
	var ou: String = ""
	var demi: float = lg.voie * 0.5 + 14.0
	for k in range(1, 36):
		var dd: float = float(k) if aval else L - k
		var x: float = -demi
		while x <= demi:
			var h: Array = []
			var h0: Array = []
			for e in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]:
				var p: Vector3 = lg.global_transform * Vector3(x + e.x, 0, -dd + e.y)
				h.append(_m.relief.hauteur_sol(p.x, p.z))
				h0.append(_m.relief._hauteur_tri(p.x, p.z))
			var s: float = Vector2(h[1] - h[0], h[2] - h[0]).length()
			if s > pire:
				pire = s
				ou = "x %.0f, à %.0f m du nez, terrain d'origine %.0f %%" % [x, float(k), Vector2(h0[1] - h0[0], h0[2] - h0[0]).length() * 100.0]
			x += 1.0
	if "--carte" in OS.get_cmdline_user_args():
		_carte(lg, aval, L)
	print("TALUS %s %s : %.0f %% au plus (%s)" % [lg.nom_ligne, "aval" if aval else "amont", pire * 100.0, ou])
	if pire > PENTE_MAX:
		_echecs += 1
		print("[ECHEC] %s %s : talus de %.0f %%" % [lg.nom_ligne, "aval" if aval else "amont", pire * 100.0])


## Nez de la gare au bout de la ligne des données (avance, recul et tronçons bout à bout compris) : écart en plan.
func _bout(lg: LigneRemontee, aval: bool, L: float) -> void:
	var cle: String = String(lg.name)
	for D in RemonteesDonnees.LIGNES:
		if String(D["cle"]) != cle:
			continue
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		var u: Vector2 = (b - a).normalized()
		var v: Vector2 = a + u * float(DonneesStation.table("AVANCES_AVAL").get(cle, 0.0)) if aval else b - u * float(DonneesStation.table("RECULS_AMONT").get(cle, 0.0))
		var p: Vector3 = lg.global_transform * Vector3(0, 0, 0.0 if aval else -L)
		var e: Vector2 = Vector2(p.x, p.z) - v
		var j: bool = DonneesStation.table("JUMELAGES").any(func(t: Array) -> bool: return String(t[1 if aval else 0]) == cle)
		print("BOUT %s %s : %.2f m le long, %.2f m en travers%s" % [lg.nom_ligne, "aval" if aval else "amont", e.dot(u), e.dot(Vector2(-u.y, u.x)), " (tronçons bout à bout)" if j else ""])


## `--carte` : écart du sol au relief d'origine, et marches de plus de 0,8 m par mètre, autour de la gare.
func _carte(lg: LigneRemontee, aval: bool, L: float) -> void:
	var nez: String = ""
	for e2 in [-1.0, 0.0, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 10.0]:
		nez += " %.1f:%.2f" % [e2, lg.y_cable(e2 if aval else L - e2, true) - lg.y_cable(0.0 if aval else L, true)]
	print("NEZ %s %s : hauteur du câble depuis le nez%s ; batterie %.2f m" % [lg.nom_ligne, "aval" if aval else "amont", nez, lg._h_nez[0 if aval else 1]])
	var pts: String = ""
	for b in lg._boucle:
		var z: float = (b as Vector3).z if aval else -L - (b as Vector3).z
		if absf(z) < 3.0:
			pts += " %.2f:%.2f" % [-z, (b as Vector3).y - lg.y_cable(0.0 if aval else L, true)]
	print("  boucle dessinée%s" % pts)
	for k in range(-60, 45, 3):
		var dd: float = float(k) if aval else L - k
		var li: String = "%4d " % k
		for ix in range(-45, 46, 3):
			var p: Vector3 = lg.global_transform * Vector3(ix, 0, -dd)
			var h: float = _m.relief.hauteur_sol(p.x, p.z)
			var marche: float = 0.0
			for e in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
				marche = maxf(marche, absf(_m.relief.hauteur_sol(p.x + e.x, p.z + e.y) - h))
			li += "%5.1f%s" % [h - _m.relief._hauteur_tri(p.x, p.z), "!" if marche > 0.8 else " "]
		print(li)


## Pente du câble à vide (m par mètre, montée positive) en d.
func _pente(lg: LigneRemontee, d: float) -> float:
	return (lg.y_cable(d + 0.5, true) - lg.y_cable(d - 0.5, true)) if d > 1.0 and d < lg.longueur_h() - 1.0 else 0.0


func _galets(lg: LigneRemontee) -> void:
	for i in range(lg.pylones.size()):
		var p: Dictionary = lg.pylones[i]
		var d: float = float(p["d"])
		for brin in ["montee", "descente"]:
			var types: String = ""
			var n: int = 0
			for g in p.get(brin, []):
				types += "%s%s " % [g[0], g[1]]
				n += int(g[0]) if g[0] != null else 2
			var demi: float = 0.25 * n + 1.5
			var a: float = rad_to_deg(atan(_pente(lg, d - demi)) - atan(_pente(lg, d + demi)))      # (> 0 : bosse, le câble appuie vers le bas)
			var mixte: bool = types.contains("S") and types.contains("C")
			# (moins de 1,5° : câble presque droit, le sens dépend de la charge, il n'est pas jugé)
			var bon: bool = mixte or absf(a) < 1.5 or (a < 0.0 if types.contains("C") else a > 0.0)
			if not bon:
				_echecs += 1
			print("%s %s P%d à %.0f m, %s : %s— le câble %s de %.1f°" % ["[OK]  " if bon else "[ECHEC]", lg.nom_ligne, i + 1, d, brin, types,
				"passe dessous et remonte" if a < 0.0 else "passe dessus et redescend", absf(a)])
