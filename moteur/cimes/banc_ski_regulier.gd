## Régularité du défilement à ski : descentes tenues à 30, 60 et 90 km/h, tout droit puis en virages, à la 3e et à la
## 1re personne, et à plusieurs cadences. Bilan par descente (Regularite) et relevé image par image.
##   godot --path moteur -s cimes/banc_ski_regulier.gd -- --mode=normal --depart=domaine --station=X.cimes
##       [--axe=x,z;x,z…  descente imposée, une seule vitesse, tout droit] [--releve  relevé complet du régulateur (F10)] [--plein-ecran]
##       [--csv=dossier] [--cadences=ecran,60,libre] [--vues=3,1] [--kmh=30,60,90] [--duree=8] [--attente=20]
extends SceneTree

const Mesure = preload("res://scripts/regularite.gd")


class Meneur extends Node:
	var banc: SceneTree
	func _process(delta: float) -> void:
		banc.call("_mener", delta)


class Temoin extends Node:
	var banc: SceneTree
	func _process(delta: float) -> void:
		banc.call("_temoin", delta)


var _main: Node = null
var _reg: RefCounted = Mesure.new()
var _cas: Array = []
var _k: int = -1
var _t: float = 0.0
var _calme: float = 0.0
var _axe: PackedVector2Array = PackedVector2Array()
var _csv: String = ""
var _lignes: PackedStringArray = PackedStringArray()
var _duree: float = 8.0
var _attente: float = 20.0
var _n_im: float = 0.0


func _option(nom: String, defaut: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % nom):
			return a.trim_prefix("--%s=" % nom)
	return defaut


func _initialize() -> void:
	_csv = _option("csv", "")
	_duree = float(_option("duree", "8"))
	_attente = float(_option("attente", "20"))
	for cad in _option("cadences", "ecran").split(","):
		for vue in _option("vues", "3,1").split(","):
			for kmh in _option("kmh", "30,60,90").split(","):
				for virage in ([false] if _option("axe", "") != "" else [false, true]):
					_cas.append({"cad": cad, "vue": int(vue), "kmh": float(kmh), "virage": virage})
	if "--plein-ecran" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(_main)
	var m: Meneur = Meneur.new()
	m.banc = self
	m.process_priority = 99            # juste avant le skieur (100)
	get_root().add_child(m)
	var w: Temoin = Temoin.new()
	w.banc = self
	w.process_priority = 4000          # après tout ce qui bouge la caméra
	get_root().add_child(w)


## Bout de piste le plus droit de `long` m, de pente 14 à 45 %.
func _choisir(long: float) -> void:
	var relief: Object = _main.get("relief")
	var mieux: float = INF
	for p in PistesDonnees.PISTES:
		var a: Variant = p[2]
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(0, a.size() - 1, 2):
			pts.append(Vector2(a[i], a[i + 1]))
		for i in range(pts.size() - 1):
			var l: float = 0.0
			var j: int = i
			while j < pts.size() - 1 and l < long:
				l += pts[j].distance_to(pts[j + 1])
				j += 1
			if l < long:
				break
			var h0: float = relief.call("hauteur_sol", pts[i].x, pts[i].y)
			var h1: float = relief.call("hauteur_sol", pts[j].x, pts[j].y)
			var pente: float = (h0 - h1) / l
			if absf(pente) < 0.14 or absf(pente) > 0.45:
				continue
			var tordu: float = l / maxf(pts[i].distance_to(pts[j]), 1.0)
			if tordu < mieux:
				mieux = tordu
				_axe = pts.slice(i, j + 1)
				if pente < 0.0:
					_axe.reverse()
				print("BANC_SKI piste %s, %.0f m, pente %.0f %%, sinuosité %.4f" % [p[0], l, absf(pente) * 100.0, tordu])


func _suivant() -> void:
	if _k >= 0:
		var c0: Dictionary = _cas[_k]
		var nom: String = "%s_v%d_%d_%s" % [c0["cad"], c0["vue"], int(c0["kmh"]), "virages" if c0["virage"] else "droit"]
		print("BANC_SKI %s%s" % [nom, _reg.call("texte")])
		var pl: Variant = (load("res://scripts/ligne_remontee.gd") as GDScript).get("PROF_L")
		if pl is Dictionary and not (pl as Dictionary).is_empty():
			var ks: Array = (pl as Dictionary).keys()
			ks.sort_custom(func(a: Variant, b: Variant) -> bool: return int(pl[a]) > int(pl[b]))
			for q in ks.slice(0, 60):
				print("PROF_L %-44s %8.3f ms par image" % [q, float(pl[q]) / 1000.0 / maxf(1.0, _n_im)])
		if _csv != "":
			var f: FileAccess = FileAccess.open(_csv.path_join(nom + ".csv"), FileAccess.WRITE)
			if f != null:
				f.store_string("\n".join(_lignes))
	_k += 1
	if _k >= _cas.size():
		print("BANC_SKI_OK")
		quit()
		return
	var c: Dictionary = _cas[_k]
	var libre: bool = c["cad"] == "libre"
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if libre else DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = int(c["cad"]) if String(c["cad"]).is_valid_int() else 0
	var hz: float = DisplayServer.screen_get_refresh_rate()
	_reg.set("hz", hz if hz > 0.0 else 60.0)
	_reg.set("synchro", not libre)
	var sk: Object = _main.get("skieur")
	var d: Vector2 = (_axe[_axe.size() - 1] - _axe[0]).normalized() if _option("axe", "") == "" else (_axe[1] - _axe[0]).normalized()
	var cap: float = atan2(-d.x, -d.y)
	var y: float = (_main.get("relief") as Object).call("hauteur_sol", _axe[0].x, _axe[0].y)
	sk.call("activer", Vector3(_axe[0].x, y + 0.05, _axe[0].y), cap)
	sk.set("chausse", true)
	sk.set("premiere_personne", c["vue"] == 1)
	sk.set("_cap_ski", cap)
	sk.set("_v_ski", Vector3(d.x, 0.0, d.y) * float(c["kmh"]) / 3.6)
	_t = 0.0
	if "--releve" in OS.get_cmdline_user_args():
		(_main.get("perf_manager") as Object).call("releve")
	_reg.call("vider")
	_lignes = PackedStringArray(["t_us;delta;x;y;z;camx;camy;camz;lacet;tangage;sol;bras;pitch_sol"])


## Avant le skieur : vitesse et cap tenus.
func _mener(delta: float) -> void:
	if _main.get("skieur") == null or not bool((_main.get("skieur") as Object).get("actif")):
		return
	if _k < 0:
		for n in ["decor", "domaine", "remontees"]:
			var o: Object = _main.get(n)
			if o != null and not bool(o.get("pret")):
				return
		_calme += delta
		if _calme < _attente:
			return
		if _option("axe", "") != "":
			for q in _option("axe", "").split(";"):
				_axe.append(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
		else:
			_choisir(330.0)
		if _axe.is_empty():
			print("BANC_SKI aucune piste droite")
			quit(1)
			return
		_suivant()
		return
	_t += delta
	_n_im += 1.0
	if _t > _duree + 1.0:
		_suivant()
		return
	var c: Dictionary = _cas[_k]
	var sk: Node3D = _main.get("skieur")
	var ici: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	# point de l'axe 25 m devant
	var vise: Vector2 = _axe[_axe.size() - 1]
	var l: float = 0.0
	var proche: int = 0
	for i in range(_axe.size()):
		if ici.distance_to(_axe[i]) < ici.distance_to(_axe[proche]):
			proche = i
	for i in range(proche, _axe.size() - 1):
		l += _axe[i].distance_to(_axe[i + 1])
		if l > 25.0:
			vise = _axe[i + 1]
			break
	var d: Vector2 = (_axe[_axe.size() - 1] - _axe[0]).normalized()
	var cap: float = atan2(-d.x, -d.y)
	if _option("axe", "") != "":
		# (descente imposée : cap vers le point visé, tourné doucement)
		if ici.distance_to(vise) < 3.0:
			_suivant()
			return
		var vers: float = atan2(-(vise - ici).x, -(vise - ici).y)
		cap = float(sk.get("_cap_ski"))
		cap += wrapf(vers - cap, -PI, PI) * minf(1.0, delta * 1.5)
	if c["virage"]:
		cap += 0.6 * sin(TAU * _t / 4.0)
	sk.set("_cap_ski", cap)
	var v: Vector3 = sk.get("_v_ski")
	var dir: Vector3 = Vector3(-sin(cap), 0.0, -cos(cap))
	dir.y = v.y / maxf(Vector2(v.x, v.z).length(), 0.1)
	sk.set("_v_ski", dir.normalized() * float(c["kmh"]) / 3.6)


func _temoin(delta: float) -> void:
	if _k < 0 or _k >= _cas.size() or _t < 1.0:
		return
	var sk: Node3D = _main.get("skieur")
	var cam: Camera3D = sk.get("camera")
	var g: Transform3D = cam.global_transform
	var p: Vector3 = sk.global_position
	var t: int = Time.get_ticks_usec() if DisplayServer.get_name() != "headless" else int(_t * 1.0e6)
	_reg.call("noter", g, cam.fov, float(get_root().size.y), p, sk.get("_v_ski"), delta, t)
	var e: Vector3 = g.basis.get_euler()
	_lignes.append("%d;%.6f;%.4f;%.4f;%.4f;%.4f;%.4f;%.4f;%.5f;%.5f;%.4f;%.3f;%.4f" % [t, delta, p.x, p.y, p.z, g.origin.x, g.origin.y, g.origin.z,
		e.y, e.x, (_main.get("relief") as Object).call("hauteur_sol", p.x, p.z), (sk.get("bras") as SpringArm3D).get_hit_length(), sk.get("_pitch_sol")])
