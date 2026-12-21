## Banc du masque des traces damées : le relief de base est-il percé partout où une trace creuse, et le nuanceur
## reçoit-il les traces autour du joueur ? (74 téléskis pour 32 places aux Portes du Soleil, 21/12/2026)
##   godot --headless --path moteur -s cimes/banc_masque_traces.gd -- --mode=normal --station=X.cimes
extends SceneTree

const CREUX: float = 0.3              # m : en deçà, le relief recouvert ne se voit pas

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _fini: bool = false


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var relief: ReliefBuilder = _main.get("relief")
	if _f < 30 or relief == null or not relief.pret or _fini:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60:
		return
	_fini = true
	var ok: bool = _mesurer(relief)
	print("BANC_MASQUE_TRACES " + ("OK" if ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _mesurer(relief: ReliefBuilder) -> bool:
	var c: CouloirsTkd = relief.couloirs
	if c == null or c.couloirs.is_empty():
		print("aucune trace")
		return true
	var m: Array = c.masque()
	var img: Image = m[0]
	var n: int = 0
	var perces: int = 0
	var absents: int = 0
	var mal: Dictionary = {}
	for ic in range(c.couloirs.size()):
		var co: Dictionary = c.couloirs[ic]
		var pts: PackedVector2Array = co["pts"]
		for tr in co["troncons"]:
			for i in range(int(tr[0]) + 1, int(tr[1])):
				if is_nan(co["t"][i]) or float(co["dz"][i]) > -CREUX:
					continue
				n += 1
				# comme le nuanceur : une trace la perce-t-elle, parmi celles qu'il reçoit quand on est là ?
				var ici: Array = CouloirsTkd.proches(m[1], m[2], pts[i])
				if not ic in ici:
					absents += 1
				var perce: bool = false
				for k in ici:
					perce = perce or _blanc(img, m[1][k], m[2][k], pts[i])
				if perce:
					perces += 1
				else:
					mal[co["cle"]] = int(mal.get(co["cle"], 0)) + 1
	print("%d traces, atlas %d x %d, %d points creusés de plus de %.1f m, %d percés (%.2f %%), %d hors des %d proches" % [
		c.couloirs.size(), img.get_width(), img.get_height(), n, CREUX, perces, 100.0 * perces / maxf(n, 1.0), absents, CouloirsTkd.MAX_TKD])
	for k in mal:
		print("   non percé : %s, %d points" % [k, mal[k]])
	# au bord du maillage de chaque trace, le relief ne doit PAS être percé par elle (bande vide)
	var bords: int = 0
	var vides: int = 0
	for ic in range(c.couloirs.size()):
		var co: Dictionary = c.couloirs[ic]
		var pts: PackedVector2Array = co["pts"]
		var lat: Vector2 = Vector2(-(co["dir"] as Vector2).y, (co["dir"] as Vector2).x)
		for tr in co["troncons"]:
			for i in range(int(tr[0]) + 1, int(tr[1])):
				for cote in [-1.0, 1.0]:
					bords += 1
					if _blanc(img, m[1][ic], m[2][ic], pts[i] + lat * cote * (CouloirsTkd.DEMI_TRACE + CouloirsTkd.TALUS - 0.05)):
						vides += 1
	print("bords des traces : %d points, %d percés au-delà du maillage" % [bords, vides])
	var ok: bool = vides == 0 and img.get_height() <= CouloirsTkd.HAUT_ATLAS and absents == 0 and perces >= 0.99 * n
	# et dans le jeu : les traces du matériau sont celles qui entourent la caméra
	relief._maj_traces_proches()
	var recus: int = int((relief._mat_terrain as ShaderMaterial).get_shader_parameter("n_tkd"))
	print("nuanceur : %d traces reçues" % recus)
	return ok and recus == mini(c.couloirs.size(), CouloirsTkd.MAX_TKD)


func _blanc(img: Image, ax: Vector4, di: Vector4, p: Vector2) -> bool:
	var o: Vector2 = p - Vector2(ax.x, ax.y)
	var s: float = o.dot(Vector2(ax.z, ax.w))
	var t: float = o.dot(Vector2(-ax.w, ax.z))
	if s <= 0.0 or s >= di.x or absf(t) >= di.y:
		return false
	var v: float = lerpf(di.z, di.w, t / di.y * 0.5 + 0.5)
	return img.get_pixel(clampi(int(s / di.x * img.get_width()), 0, img.get_width() - 1), clampi(int(v * img.get_height()), 0, img.get_height() - 1)).r > 0.5
