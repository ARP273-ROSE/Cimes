## Dégagement des lignes : arbres relevés du décor haute définition qui entrent dans le passage des véhicules.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_degagement.gd -- --mode=normal --station=X.cimes
##     --pack-hd=DOSSIER --foret [--lignes=a,b] [--sans-degager : la forêt telle que relevée]
## Une ligne construite à la fois (comme banc_audit_pylones). Sortie : par ligne, arbres dans le gabarit et le pire.
## Et, sur chaque ligne construite, pinces en ligne à moins de 1 cm du câble dessiné (cable_dessine.gd) : ce banc ne
## regardait que ce qui entoure la ligne, pas la ligne elle-même (30/12/2026 ; situations : banc_pince_cable.gd).
extends SceneTree

const CableDessine = preload("res://cimes/cable_dessine.gd")
var _pose: int = 0
var _hors_cable: int = 0

var _main: Node = null
var _f: int = 0
var _a_faire: Array = []
var _lg: Node3D = null
var _debut: int = 0
var _t0: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _lance: bool = false
var _total: int = 0
var _nl: int = 0
var _bats: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _suivante() -> void:
	if _a_faire.is_empty():
		print("BANC_DEGAGEMENT %s : %d arbre(s) dans le passage de %d ligne(s), %d bâtiment(s), %d ligne(s) aux pinces hors du câble" % ["OK" if _total + _hors_cable == 0 else "ECHEC", _total, _nl, _bats, _hors_cable])
		var fo: Node = _main.relief.fin.foret
		for q in [["gabarit d'une ligne", fo.us_degager], ["une case d'arbres", fo.us_pas]]:
			var l: Array = Array(q[1])
			if not l.is_empty():
				l.sort()
				print("COUT %s : %d fois, médiane %.2f ms, pire %.2f ms, total %.0f ms" % [q[0], l.size(), l[l.size() / 2] / 1000.0, l[-1] / 1000.0, l.reduce(func(a: int, b: int) -> int: return a + b, 0) / 1000.0])
		print("ARBRES ôtés : %d sur %d" % [fo.nb_otes, fo.nb_arbres])
		FinBanc.quitter(self, _main, 0 if _total + _hors_cable == 0 else 1)
		_lance = false
		_f = -1000000
		return
	_lg = _a_faire.pop_front()
	_debut = Time.get_ticks_msec()
	_main.aller_a_remontee(_lg)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret:
		if _f > 0 and Time.get_ticks_msec() > 900000:
			_echec("station pas chargée après 900 s")
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if not _lance:
		if relief.fin == null or relief.fin.foret == null:
			_echec("pas de forêt relevée (--pack-hd, --foret)")
			return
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
			_echec("%s : pas prête après 300 s" % _lg.name)
		return
	if not relief.fin.foret.degagee():
		return
	_pose += 1
	if _pose < 40:
		return                                # (véhicules et charges du câble posés par la ligne)
	_pose = 0
	if not String(_lg.get("famille")) == "cabine_funi":
		_mesurer()
		_pinces_cable()
	_lg = null
	_suivante()


## Pinces hors du câble dessiné (monocâbles : une pince par véhicule).
func _pinces_cable() -> void:
	var l: LigneRemontee = _lg as LigneRemontee
	if l == null or l._mat_cable == null or l.vaetvient() or l.tricable() or l.funitel():
		return
	var cd: RefCounted = CableDessine.new(l, [l._mat_cable])
	cd.relire()
	var pire: float = 0.0
	for i in range(l._vehicules.size()):
		var v: VehiculeRemontee = l._vehicules[i][0]
		if v._pince == null or not v.is_visible_in_tree() or String(l.zone(l._vehicules[i][1])[0]) != "ligne" \
				or v.global_position.distance_to(l.global_transform * l.point_vue) > 200.0:
			continue
		pire = maxf(pire, (cd.ecart(v._pince.global_position) as Vector3).length())
	if pire > 0.01:
		_hors_cable += 1
		print("  ! %-34s pince à %.1f cm du câble dessiné" % [l.name, pire * 100.0])


## --detail : tous les arbres à moins de 12 m de l'axe, par tranches de 10 m : nombre, le plus haut, son écart à l'axe.
func _detail(g: Dictionary) -> void:
	var inv: Transform3D = g["inv"]
	var tr: Dictionary = {}
	for t in _main.relief.fin.foret.tampons_pres(g):
		for i in range(0, t.size() - 15, 16):
			var l: Vector3 = inv * Vector3(t[i + 3], t[i + 7], t[i + 11])
			if -l.z < 0.0 or -l.z > float(g["L"]) or absf(l.x) > 12.0:
				continue
			var k: int = int(-l.z / 10.0)
			var e: Array = tr.get(k, [0, 0.0, 0.0, 0.0])
			e[0] += 1
			if t[i + 5] > float(e[1]):
				e = [e[0], t[i + 5], l.x, l.y + t[i + 5] - float(g["ys"][k])]
			tr[k] = e
	var ks: Array = tr.keys()
	ks.sort()
	for k in ks:
		print("  DETAIL d=%d : %d arbre(s), le plus haut %.1f m à x=%.1f, cime à %+.1f m du dessous de la cabine" % [k * 10, tr[k][0], tr[k][1], tr[k][2], tr[k][3]])


## Bâtiments de la carte (DecorPC) : murs plus hauts que le dessous des véhicules, dans la bande balayée. Dits, comptés à part.
func _batiments(g: Dictionary) -> void:
	var dec: Array = _main.find_children("*", "DecorPC", true, false)
	if dec.is_empty():
		return
	var inv: Transform3D = g["inv"]
	var cases: Dictionary = dec[0].get("_cases_det")
	for k in cases:
		for b in cases[k]:
			var pts: PackedVector2Array = b[0]
			if pts[0].distance_to(g["c"]) > float(g["r"]) + 60.0:
				continue
			var y: float = float(b[5]) + float(b[2]) - inv.affine_inverse().origin.y
			var pire: float = 0.0
			var ou: float = 0.0
			for i in range(pts.size()):
				var a: Vector2 = pts[i]
				var e: Vector2 = pts[(i + 1) % pts.size()]
				var n: int = maxi(1, int(a.distance_to(e) / 1.0))
				for j in range(n):
					var q: Vector2 = a.lerp(e, float(j) / n)
					var l: Vector3 = inv * Vector3(q.x, inv.affine_inverse().origin.y, q.y)
					var d: float = -l.z
					if d < 0.0 or d > float(g["L"]):
						continue
					var c: int = int(d / DegagementLignes.PAS)
					var x: float = absf(l.x - float(g["xs"][c]))
					if absf(x - float(g["voie"])) < float(g["demi"]) and y - float(g["ys"][c]) > pire:
						pire = y - float(g["ys"][c])
						ou = d
			if pire > 0.0:
				_bats += 1
				print("  ! %-34s bâtiment de %.1f m, %.1f m dans le gabarit à d=%.0f" % [_lg.name, float(b[2]), pire, ou])


func _echec(quoi: String) -> void:
	print("BANC_DEGAGEMENT ECHEC : " + quoi)
	_f = -1000000
	FinBanc.quitter(self, _main, 1)


func _mesurer() -> void:
	var g: Dictionary = DegagementLignes.gabarit(_lg)
	var n: int = 0
	var pire: Array = [0.0, 0.0, 0.0]
	for c in _main.relief.fin.foret.tampons_pres(g):
		var prof: Array = []
		n += DegagementLignes.touches(g, c, prof).size()
		for p in prof:
			if float(p[0]) > float(pire[0]):
				pire = p
	_nl += 1
	_total += n
	_batiments(g)
	if "--detail" in OS.get_cmdline_user_args():
		_detail(g)
	if n > 0:
		print("  ! %-34s %4d arbre(s), au pire %.1f m dans le gabarit à d=%.0f (x=%.1f)" % [_lg.name, n, pire[0], pire[1], pire[2]])
