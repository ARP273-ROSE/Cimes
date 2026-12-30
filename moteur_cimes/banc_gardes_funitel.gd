## Garde au sol des cabines de funitel aux deux gares : du nez (d = 0) à 80 m en ligne, dessous de la cabine moins neige (GARDE_MINI
## au moins). Puis les galets de chaque pylône : le câble doit appuyer du bon côté (support : il passe dessus et redescend ;
## compression : il passe dessous et remonte ; mixte : l'un puis l'autre).
##   godot --headless --path moteur -s cimes/banc_gardes_funitel.gd -- --mode=normal --depart=domaine --station=STATION.cimes
extends SceneTree
const GARDE_MINI: float = 0.4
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
				if int(d * 2) in [0, 2, 4, 8, 12, 16, 20, 26, 32, 40, 50, 60, 80, 100, 120, 160]:
					print("  d=%5.1f dessous %8.2f neige %8.2f garde %6.2f  relief brut %8.2f" % [d, bas_c, haut, bas_c - haut, lg.terrain(dd)])
			print("GARDE %s %s : au moins %.2f m, à %.1f m du nez" % [lg.nom_ligne, "aval" if aval else "amont", pire, ou])
			if pire < GARDE_MINI:
				_echecs += 1
				print("[ECHEC] %s %s : garde au sol de %.2f m" % [lg.nom_ligne, "aval" if aval else "amont", pire])
		_galets(lg)
	print("BANC_GARDES_FUNITEL %s" % ("OK" if _echecs == 0 else "ECHEC"))
	FinBanc.quitter(self, _m, 0 if _echecs == 0 else 1)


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
