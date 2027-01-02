## D'où tombe-t-on en marchant ? À chaque gare de téléphérique, tout le sol qu'un piéton atteint depuis le quai est parcouru de
## proche en proche (pas de 0,4 m, gabarit d'un corps) ; un bord sans rien pour arrêter, avec plus de H_CHUTE m de vide derrière,
## est signalé. Repère du rapport : x à droite en montant, d depuis le nez (vers la ligne > 0), profondeur, cases touchées.
##   godot --headless --script res://cimes/banc_bords_chute.gd -- --station=… [--ligne=a,b] [--rayon=35]
extends SceneTree
const PAS: float = 0.4
const H_CHUTE: float = 1.5
const H_GARE: float = 7.0
var _main: Node
var _f: int = 0
var _part: Vector2i = Vector2i(0, 1)        # --part=i/n : une remontée sur n
var _noms: Array = []
var _rayon: float = 35.0
var _l: Array = []
var _e: int = 0
var _t: float = 0.0
var _total: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			_part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)) - 1, int(a.get_slice("/", 1)))
		if a.begins_with("--ligne="):
			_noms = Array(a.trim_prefix("--ligne=").split(","))
		elif a.begins_with("--rayon="):
			_rayon = float(a.trim_prefix("--rayon="))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	if _main.relief == null or not _main.relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _l.is_empty():
		for e in _main.remontees.lignes:
			if e[0] is Telepherique and not (e[0] is Funival) and (_noms.is_empty() or String(e[0].name) in _noms):
				_l.append(e[0])
		_l = _l.filter(func(x: Node) -> bool: return _l.find(x) % _part.y == _part.x)
		if _l.is_empty():
			quit()
			return
		_main.aller_a_remontee(_l[0])
		return
	var lg: Telepherique = _l[0]
	if not lg.pret or not lg.roule:
		return
	_t += root.get_process_delta_time()
	var aval: bool = _e == 0
	var L: float = lg.longueur_h()
	if _t < 0.3:
		_main.skieur.global_position = lg.to_global(Vector3(0, lg.terrain(0.0 if aval else L) + 1.0, 6.0 if aval else -L - 6.0))
		lg.regler_portes_manu(true)          # (cabine à quai portes ouvertes : on en sort de partout)
	if lg._phase == "quai" and lg._porte_cible < 0.5:
		lg.cycler_portes(true)
	if _t < 6.0:
		_main.skieur.velocity = Vector3.ZERO
		return
	_parcourir(lg, aval)
	_t = 0.0
	_e += 1
	if _e > 1:
		_e = 0
		_l.pop_front()
		if _l.is_empty():
			print("BC FIN %d bord(s)" % _total)
			quit(1 if _total > 0 else 0)
			return
		_main.aller_a_remontee(_l[0])


func _parcourir(lg: Telepherique, aval: bool) -> void:
	var esp: PhysicsDirectSpaceState3D = lg.get_world_3d().direct_space_state
	var L: float = lg.longueur_h()
	var z0: float = 0.0 if aval else -L
	var y0: float = lg.terrain(0.0 if aval else L)
	var corps: CapsuleShape3D = CapsuleShape3D.new()
	corps.radius = 0.24
	corps.height = 1.15
	var qs: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	qs.shape = corps
	qs.collision_mask = CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_VEHICULE
	var qr: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	qr.collision_mask = CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF | CollisionsJeu.COUCHE_VEHICULE
	qs.exclude = [_main.skieur.get_rid()]
	qr.exclude = [_main.skieur.get_rid()]
	var sol: Callable = func(c: Vector2i, y: float) -> Array:
		var haut: Array = [-1000.0, false]
		for e in [Vector3.ZERO, Vector3(0.13, 0, 0.13), Vector3(-0.13, 0, -0.13)]:          # (un pied ne passe pas dans une fente)
			var p: Vector3 = Vector3(c.x * PAS, y, z0 + c.y * PAS) + e
			qr.from = lg.to_global(p + Vector3(0, 0.55, 0))
			qr.to = lg.to_global(p + Vector3(0, -40.0, 0))
			var h: Dictionary = esp.intersect_ray(qr)
			if not h.is_empty() and lg.to_local(h["position"]).y > float(haut[0]):
				haut = [lg.to_local(h["position"]).y, (int((h["collider"] as CollisionObject3D).collision_layer) & CollisionsJeu.COUCHE_DECOR) != 0]
		return haut
	var vus: Dictionary = {}
	var file: Array = []
	# (départ : le quai derrière le nez, près de l'axe, là où un corps tient debout — pas les rebords derrière les barrières)
	for x in range(-3, 4):
		for z in range(3, 19):
			var c0: Vector2i = Vector2i(x, z if aval else -z)
			var s0: Array = sol.call(c0, y0 + 0.3)
			qs.transform = Transform3D(Basis.IDENTITY, lg.to_global(Vector3(c0.x * PAS, float(s0[0]) + 1.08, z0 + c0.y * PAS)))
			if absf(float(s0[0]) - y0) < 0.35 and bool(s0[1]) and esp.intersect_shape(qs, 1).is_empty():
				vus[c0] = s0
				file.append(c0)
	if file.is_empty():
		# (rien derrière le nez près de l'axe — quai central entre deux voies, fosse longue : un endroit dégagé sur 1,2 m, plus loin)
		for z in range(0, 75):
			for x in range(-22, 23):
				var c1: Vector2i = Vector2i(x, z if aval else -z)
				var bon: bool = true
				var s1: Array = []
				for e1 in [Vector2i.ZERO, Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var s2: Array = sol.call(c1 + e1, y0 + 0.3)
					qs.transform = Transform3D(Basis.IDENTITY, lg.to_global(Vector3((c1 + e1).x * PAS, float(s2[0]) + 1.08, z0 + (c1 + e1).y * PAS)))
					if absf(float(s2[0]) - y0) > 0.15 or not bool(s2[1]) or not esp.intersect_shape(qs, 1).is_empty():
						bon = false
						break
					if s1.is_empty():
						s1 = s2
				if bon:
					vus[c1] = s1
					file.append(c1)
	var bords: Dictionary = {}
	var n: int = 0
	var k: int = 0
	while k < file.size():
		var c: Vector2i = file[k]
		k += 1
		var ya: float = vus[c][0]
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = c + dv
			if vus.has(b) or Vector2(b).length() * PAS > _rayon:
				continue
			var s: Array = sol.call(b, ya)
			var dh: float = float(s[0]) - ya
			if dh > 0.5 or float(s[0]) < -999.0:
				continue
			qs.transform = Transform3D(Basis.IDENTITY, lg.to_global(Vector3(b.x * PAS, maxf(ya, ya + dh) + 0.5 + 0.58, z0 + b.y * PAS)))
			if not esp.intersect_shape(qs, 1).is_empty():
				continue
			if dh < -H_CHUTE:
				if bool(vus[c][1]) and absf(ya - y0) < H_GARE:          # (plus bas : la montagne)
					n += 1
					var cle: Vector2i = Vector2i(floori(c.x * PAS / 3.0), floori(c.y * PAS / 3.0))
					var v: Array = bords.get(cle, [0.0, 0.0, 0.0, 0, 0.0, Vector2i.ZERO, 99.0, -99.0, 99.0, -99.0])
					bords[cle] = [v[0] + b.x * PAS, v[1] + b.y * PAS, maxf(v[2], -dh), int(v[3]) + 1, ya - y0, (v[5] as Vector2i) + dv,
						minf(v[6], b.x * PAS), maxf(v[7], b.x * PAS), minf(v[8], b.y * PAS), maxf(v[9], b.y * PAS)]
				continue
			vus[b] = s
			file.append(b)
	print("BC %s %s %s : %d cases atteintes, %d bords" % ["OK" if n == 0 and file.size() > 200 else "ECHEC", lg.name, "aval" if aval else "amont", file.size(), n])
	_total += n + (1 if file.size() <= 200 else 0)          # (presque rien parcouru : rien de prouvé)
	for cle2 in bords:
		var v2: Array = bords[cle2]
		var sd: float = -1.0 if aval else 1.0
		print("BC    x %.1f  d %.1f  sol %+.1f  vide %.1f m  (%d)  vers x%+d d%+d, de x %.1f d %.1f à x %.1f d %.1f" % [float(v2[0]) / int(v2[3]), -float(v2[1]) / int(v2[3]) * (1.0 if aval else -1.0), v2[4], v2[2], v2[3],
			(v2[5] as Vector2i).x, int((v2[5] as Vector2i).y * sd), v2[6], float(v2[8]) * sd, v2[7], float(v2[9]) * sd])
