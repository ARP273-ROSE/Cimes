## Pylônes du 1er tronçon de l'Aiguille du Midi (PyloneTreillis.tete_midi) : liste chaque pylône (distance depuis la gare
## aval, hauteur, tête), puis fait tourner la ligne et mesure la garde des véhicules (chaque pièce dessinée, balancement
## compris, dans le repère du pylône) aux gabarits de la tête et des écrans de guidage. Échec : une tête attendue absente
## (`--tetes=console,table,portique`), un pylône sans écran, ou un contact.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_pylones_midi.gd -- --mode=normal --station=X.cimes \
##       --lignes=clé [--tetes=a,b,c] [--duree=S]
## Sortie : par pylône, garde la plus faible (m) entre une pièce de véhicule et un gabarit, et balancement latéral
## de caisse le plus fort relevé à son passage (degrés). Galets du chariot (GaletChariot, méta r) : écart au porteur
## dessiné (Telepherique._x_porteur, y_porteur_dessine), en hauteur (axe du galet − porteur − rayons, perpendiculaire au
## câble) et en travers, en ligne et à moins de 14 m d'un pylône ; échec au-delà de 0,02 m.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _ok: bool = true
var _cle: String = ""
var _tetes: PackedStringArray = PackedStringArray()
var _duree: float = 600.0
var _lg: Node = null
var _t_jeu: float = 0.0
var _pyl: Array = []
var _garde: Dictionary = {}       # pylône -> garde mini (m)
var _balan: Dictionary = {}       # pylône -> balancement mini/maxi (degrés)
var _contacts: int = 0
var _vus: Dictionary = {}         # pylône -> passages mesurés (images)
var _galets: Dictionary = {}      # "ligne" | "pylône" -> [écart vertical maxi, écart latéral maxi, mesures]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_cle = a.trim_prefix("--lignes=")
		elif a.begins_with("--tetes="):
			_tetes = a.trim_prefix("--tetes=").split(",")
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _fin() -> void:
	for py in _pyl:
		var n: String = String(py.name)
		print("  %s : garde mini %.2f m aux écrans, %.2f m à la tête, sur %d images de passage, balancement de caisse %.1f°" % [n,
			float(_garde.get(n + "|écrans", INF)), float(_garde.get(n + "|tête", INF)), int(_vus.get(n, 0)), float(_balan.get(n, 0.0))])
		if int(_vus.get(n, 0)) == 0:
			print("[ECHEC] %s : aucun véhicule mesuré au passage" % n)
			_ok = false
	for k in _galets:
		var gk: Array = _galets[k]
		print("GALETS %s : galet − porteur dessiné %.4f m en hauteur, %.4f m en travers au pire (%d mesures, seuil 0,02)" % [k, gk[0], gk[1], gk[2]])
		if float(gk[0]) > 0.02 or float(gk[1]) > 0.02:
			print("[ECHEC] galets du chariot hors du porteur (%s)" % k)
			_ok = false
	print("BANC_PYLONES_MIDI " + ("OK" if _ok else "ECHEC"))
	Engine.time_scale = 1.0
	FinBanc.quitter(self, _main, 0 if _ok else 1)
	_f = -1000000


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
	if _lg == null:
		for e in _main.remontees.lignes:
			if String(e[0].name) == _cle:
				_lg = e[0]
		if _lg == null:
			print("[ECHEC] ligne %s absente" % _cle)
			_ok = false
			_fin()
			return
		_main.aller_a_remontee(_lg)
		return
	if not bool(_lg.get("pret")):
		return
	if _pyl.is_empty():
		_pyl = _lg.get("_pyl_treillis")
		var L: float = float(_lg.call("longueur_h"))
		for i in range(_pyl.size()):
			var py: PyloneTreillis = _pyl[i]
			var w: Vector3 = py.global_position
			print("%s : d = %.0f m de la gare aval (sur %.0f), hauteur %.1f m, tête « %s », %d gabarits, monde (%.1f, %.1f, %.1f)" % [
				py.name, -py.position.z, L, py.hauteur, py.tete_midi, py.gabarits.size() + py.gabarits_tete.size(), w.x, w.y, w.z])
			if i < _tetes.size() and py.tete_midi != _tetes[i]:
				print("[ECHEC] %s : tête « %s », attendue « %s »" % [py.name, py.tete_midi, _tetes[i]])
				_ok = false
			if py.tete_midi != "" and (py.gabarits.is_empty() or py.gabarits_tete.is_empty() and py.tete_midi != "table"):
				print("[ECHEC] %s : ni écran ni gabarit" % py.name)
				_ok = false
		_lg.set("etat", "marche")
		Engine.time_scale = 4.0
		return
	_t_jeu += 1.0 / 60.0 * Engine.time_scale
	if _t_jeu > _duree:
		_fin()
		return
	var iv: int = -1
	for e in _lg.get("_vehicules"):
		var v: Node3D = e[0]
		iv += 1
		if not v.visible:
			continue
		_mesurer_galets(v, iv == 0)
		for py in _pyl:
			var p: PyloneTreillis = py
			var inv: Transform3D = p.global_transform.affine_inverse()
			var lp: Vector3 = inv * v.global_position
			if absf(lp.z) > 14.0:
				continue
			var n: String = String(p.name)
			_vus[n] = int(_vus.get(n, 0)) + 1
			var cab: Node3D = v.get_node_or_null("Caisse")
			if cab != null:
				var b: Basis = (inv.basis * cab.global_transform.basis).orthonormalized()
				var ang: float = rad_to_deg(atan2(b.y.x, b.y.y))
				_balan[n] = maxf(float(_balan.get(n, 0.0)), absf(ang))
			var tg: float = tan(p.pente)
			for mi in v.find_children("*", "MeshInstance3D", true, false):
				var m: MeshInstance3D = mi
				if not m.is_visible_in_tree() or m.mesh == null:
					continue
				var bb: AABB = m.get_aabb()
				var xf: Transform3D = inv * m.global_transform
				var lb: AABB = AABB(xf * bb.position, Vector3.ZERO)
				var lt: AABB = AABB(_redresse(xf * bb.position, tg), Vector3.ZERO)
				for k in range(1, 8):
					lb = lb.expand(xf * bb.get_endpoint(k))
					lt = lt.expand(_redresse(xf * bb.get_endpoint(k), tg))
				for paire in [[lb, p.gabarits, "écrans"], [lt, p.gabarits_tete, "tête"]]:
					for g in paire[1]:
						var dmin: float = _ecart(paire[0], g)
						var cle: String = n + "|" + String(paire[2])
						if dmin < float(_garde.get(cle, INF)):
							_garde[cle] = dmin
						if dmin <= 0.0:
							_contacts += 1
							if _contacts <= 5:
								print("[ECHEC] %s : %s touche un gabarit (%s / %s)" % [n, m.name, str(paire[0]), str(g)])
							_ok = false


func _mesurer_galets(v: Node3D, montee: bool) -> void:
	var lg: Node3D = _lg as Node3D
	var L: float = float(_lg.call("longueur_h"))
	var xp: float = float(_lg.call("_x_porteur", montee)) if _lg.has_method("_x_porteur") else float(_lg.call("_x_brin", montee))
	var r_c: float = PyloneRemontee.R_CABLE
	for g in v.find_children("GaletChariot", "Node3D", true, false):
		var q: Vector3 = lg.to_local((g as Node3D).global_position)
		var d: float = -q.z
		if d < 5.0 or d > L - 5.0:
			continue
		var yd: float = float(_lg.call("y_porteur_dessine", d, montee))
		var pente: float = (float(_lg.call("y_porteur_dessine", d - 0.05, montee)) - float(_lg.call("y_porteur_dessine", d + 0.05, montee))) / 0.1
		var ev: float = absf((q.y - yd) * cos(atan(pente)) - (float(g.get_meta("r", 0.0)) + r_c))
		var el: float = absf(q.x - xp)
		var k: String = "ligne"
		for py in _pyl:
			if absf(-(py as Node3D).position.z - d) < 14.0:
				k = "pylône"
		var a: Array = _galets.get(k, [0.0, 0.0, 0])
		_galets[k] = [maxf(a[0], ev), maxf(a[1], el), int(a[2]) + 1]


## Point du repère du pylône dans celui de la tête sans son inclinaison (PyloneTreillis : th_ inversé).
func _redresse(q: Vector3, tg: float) -> Vector3:
	return Vector3(q.x, q.y + q.z * tg, q.z)


## Distance entre deux boîtes (0 si elles se touchent).
func _ecart(a: AABB, b: AABB) -> float:
	var d: Vector3 = Vector3(
		maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)),
		maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y)),
		maxf(0.0, maxf(a.position.z - b.end.z, b.position.z - a.end.z)))
	return d.length()
