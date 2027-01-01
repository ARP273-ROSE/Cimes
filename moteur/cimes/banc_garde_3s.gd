## Garde au sol d'un tricâble (3S) le long de sa ligne : tous les 10 m sur chaque voie, le dessous de la cabine
## (porteur nu, moins la flèche d'une cabine pleine posée là : P·a·b / (H·L) dans sa portée, moins la hauteur du câble
## au-dessus du quai et l'épaisseur du plancher) comparé au sol affiché ET au sol à 25 m de la fenêtre fine (le plus
## haut des deux). Liste les pylônes (abscisse, hauteur de tête au-dessus du sol) et les tronçons sous --garde (3 m).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_garde_3s.gd -- --mode=normal --depart=domaine \
##       --station=X.cimes [--lignes=clé,clé] [--garde=3] [--profil]
## Sortie : BANC_GARDE_3S OK (aucun point sous la garde ; 1 m entre 40 et 100 m d'une gare, rien en deçà) ou ECHEC.
extends SceneTree
const H_CAISSE: float = 0.45          # du plancher au dessous de la caisse — ESTIMÉ
const PAS_D: float = 10.0
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _arg(nom: String, defaut: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nom + "="):
			return a.substr(nom.length() + 3)
	return defaut


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _main.remontees == null or not _main.remontees.pret:
		if Time.get_ticks_msec() > (60 if relief == null else 600) * 1000:
			print("BANC_GARDE_3S ECHEC : station non chargée")
			process_frame.disconnect(_tick)
			FinBanc.quitter(self, _main, 1)
		return
	if _t0 == 0:
		_t0 = _f
	if _f < _t0 + 120:
		return
	# (une ligne se construit à son tour : sans ses têtes, y_cable sort de son tableau — Oisans, Zermatt)
	for e in _main.remontees.lignes:
		var l3: LigneRemontee = e[0]
		if l3.tricable() and not l3.vaetvient() and (l3._tetes.size() != l3.pylones.size() or not l3.pret):
			if _f % 600 == 0 or _f == _t0 + 120:
				_main.aller_a_remontee(l3)
			if _f < _t0 + 30000:
				return
	process_frame.disconnect(_tick)
	var seules: PackedStringArray = _arg("lignes").split(",", false)
	var garde: float = float(_arg("garde", "3"))
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		if lg.tricable() and not lg.vaetvient() and (seules.is_empty() or String(lg.name) in seules):
			_mesurer(lg, relief, garde)
			if "--cables" in OS.get_cmdline_user_args():
				_dire_cables(lg)
	print("BANC_GARDE_3S " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## --cables : ce qui dessine les câbles de la ligne (nœud « Cable ») : visible ? boîte, portée d'affichage, réglages
## du nuanceur qui déplacent les sommets.
func _dire_cables(lg: LigneRemontee) -> void:
	for mi0 in lg.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mi0
		var chemin: String = String(lg.get_path_to(mi))
		if not chemin.to_lower().contains("cable"):
			continue
		var m: Material = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		var regl: String = ""
		if m is ShaderMaterial:
			for nom in ["n_appuis", "n_charges_m", "n_charges_d", "n_levees_m", "n_levees_d", "cut_below_s", "gap_lo", "gap_hi", "slack", "zone_mode", "rayon_tube", "k_tracteur", "w_m", "n_axe"]:
				regl += " %s=%s" % [nom, str((m as ShaderMaterial).get_shader_parameter(nom))]
		print("  CABLE %s : visible %s, couches %d, portée %.0f–%.0f, boîte %s%s" % [chemin, mi.is_visible_in_tree(), mi.layers,
			mi.visibility_range_begin, mi.visibility_range_end, str(mi.get_aabb()) if mi.mesh != null else "sans maillage", regl])


func _sol(lg: LigneRemontee, relief: Object, x: float, d: float) -> float:
	var p: Vector3 = lg.global_transform * Vector3(x, 0.0, -d)
	return maxf(float(relief.hauteur_sol(p.x, p.z)), float(relief.hauteur_ligne(p.x, p.z))) - lg.global_transform.origin.y


func _mesurer(lg: LigneRemontee, relief: Object, garde: float) -> void:
	var L: float = lg.longueur_h()
	var H: float = lg.tension_h()
	var places: int = int(VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 26, ""])[1])
	var poids: float = (lg.masse_vehicule() + 80.0 * places) * 9.81
	var h_bas: float = lg.H_CABLE_GARE + H_CAISSE
	print("%s : %.0f m en plan ; porteurs H = %.0f kN (a = %.0f m) ; cabine pleine %.1f kN ; %d appuis ; dessous de la caisse %.2f m sous le porteur" % [
		lg.name, L, H / 1000.0, lg._a_montee, poids / 1000.0, lg._n_appuis, h_bas])
	for i in range(lg.pylones.size()):
		var dp: float = float(lg.pylones[i]["d"])
		print("  pylône %d : d = %.0f m, porteur à %.1f m du sol" % [i + 1, dp, lg.y_cable(dp, true) - _sol(lg, relief, 0.0, dp)])
	for montee in [true, false]:
		var x: float = lg._x_brin(montee)
		var sous: Array = []
		var pire: float = INF
		var ou: float = 0.0
		var d: float = 40.0
		while d < L - 40.0:
			var fl: float = 0.0
			for k in range(lg._n_appuis - 1):
				var x1: float = lg._appuis[k]
				var x2: float = lg._appuis[k + 1]
				if d > x1 and d < x2:
					fl = poids * (d - x1) * (x2 - d) / (H * (x2 - x1))
			var y_p: float = lg.y_cable(d, montee)
			var g: float = y_p - fl - h_bas - _sol(lg, relief, x, d)
			if "--profil" in OS.get_cmdline_user_args() and montee:
				print("  PROFIL d = %.0f : sol %.1f, porteur nu %.1f, flèche sous cabine %.1f, garde %.1f" % [d, _sol(lg, relief, x, d), y_p, fl, g])
			if g < pire:
				pire = g
				ou = d
			# (à moins de 100 m d'une gare la cabine part du niveau du quai : 1 m suffit)
			if g < (garde if d > 100.0 and d < L - 100.0 else minf(garde, 1.0)):
				sous.append([d, g])
			d += PAS_D
		print("  voie %s : garde la plus faible %.1f m à d = %.0f m ; %.0f m sous %.1f m" % ["montée" if montee else "descente", pire, ou, sous.size() * PAS_D, garde])
		var k2: int = 0
		while k2 < sous.size():
			var j: int = k2
			var bas: float = float(sous[k2][1])
			while j + 1 < sous.size() and float(sous[j + 1][0]) - float(sous[j][0]) <= PAS_D + 0.01:
				j += 1
				bas = minf(bas, float(sous[j][1]))
			print("  TRONCON %s, voie %s : d = %.0f à %.0f m, garde jusqu'à %.1f m" % [lg.name, "montée" if montee else "descente", sous[k2][0], sous[j][0], bas])
			k2 = j + 1
		_ok = _ok and sous.is_empty()
