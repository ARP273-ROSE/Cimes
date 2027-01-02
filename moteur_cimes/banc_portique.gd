## Portiques à rouleaux du câble tracteur (PortiqueTracteur) : sur un aller-retour, le câble de chaque voie s'y pose et s'en relève ;
## posé, il est sur le dessus des rouleaux (± 2 cm), qui tournent à sa vitesse et dans son sens ; relevé, ils s'arrêtent.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_portique.gd -- --mode=normal --station=X.cimes [--photo=DOSSIER/pre]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _ok: bool = true
var _a_faire: Array = []
var _n: int = 0
var _photo: String = ""
var _occupe: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photo="):
			_photo = a.trim_prefix("--photo=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _tick() -> void:
	_f += 1
	if _occupe or _f < 30 or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	_occupe = true
	for e in _main.remontees.lignes:
		if e[0] is Telepherique and not (e[0].reglage("rouleaux_tracteur", []) as Array).is_empty():
			_main.aller_a_remontee(e[0])
			while not e[0].pret:
				await process_frame
			await _mesurer(e[0])
			_n += 1
	_verif("lignes à portique", _n > 0, str(_n))
	print("BANC_PORTIQUE ", "OK" if _ok else "ECHEC")
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _mesurer(lg: Telepherique) -> void:
	_verif("%s : rouleaux posés" % lg.name, lg._rouleaux_tr.size() == 4, str(lg._rouleaux_tr.size()))
	var d: float = float(lg._rouleaux_tr[0][1])
	var cam: Camera3D = Camera3D.new()
	_main.add_child(cam)
	_main.skieur.visible = false
	cam.make_current()
	cam.global_position = lg.to_global(Vector3(5.0, lg.terrain(d - 17.0) + 5.0, -d + 17.0))
	cam.look_at(lg.to_global(Vector3(0, lg.terrain(d) + 3.5, -d)))
	for k in range(120):
		await process_frame
	lg.details_visibles = true
	for montee in [true, false]:
		var i0: int = 0 if montee else 1
		var poses: int = 0
		var leves: int = 0
		var ecart: float = 0.0
		var rate: float = 0.0
		var x0: float = lg._x_quai(true)
		var x1: float = lg._x_quai(false)
		for j in range(61):
			var s: float = lerpf(x0 + 5.0, x1 - 5.0, j / 60.0)
			lg._s = s
			lg._s_cab1 = lg._en_face(s)
			lg._sens = 1.0
			lg._v = 5.0
			lg._dt = 1.0 / 60.0
			lg._maj_positions()
			var q: Array = lg._rouleaux_tr.filter(func(e: Array) -> bool: return e[2] == montee)[0]
			var av: Basis = (q[0] as Node3D).global_basis
			lg._tourner_rouleaux(1.0 / 60.0)
			var haut: float = lg.to_local((q[0] as Node3D).global_position).y + PortiqueTracteur.R + lg.reglage("r_tracteur", 0.02)
			var y: float = lg.y_tracteur_libre(d, montee)
			var xv: float = float(lg._vehicules[i0][1])
			if j % 6 == 0:
				print("    cabine %.0f m : câble à %.2f m au-dessus des rouleaux" % [xv, y - haut])
			if y < haut + 0.02:
				poses += 1
				ecart = maxf(ecart, absf(y - haut))
				# dessus du rouleau : il doit aller comme le câble (amont : −z)
				var rot: Basis = (q[0] as Node3D).global_basis * av.inverse()
				var p: Vector3 = lg.global_basis.inverse() * (rot * (lg.global_basis * Vector3(0, PortiqueTracteur.R, 0)))
				rate = maxf(rate, absf(asin(clampf(-p.z / PortiqueTracteur.R, -1.0, 1.0)) * PortiqueTracteur.R * 60.0 - (5.0 if montee else -5.0)))
				if poses == 3 and _photo != "" and DisplayServer.get_name() != "headless":
					for k in range(90):
						lg.etat = "arret"
						await process_frame
					get_root().get_texture().get_image().save_png("%s_%s.png" % [_photo, "m" if montee else "d"])
			else:
				leves += 1
		_verif("%s, voie %s : le câble se pose puis se relève" % [lg.name, "montée" if montee else "descente"], poses > 0 and leves > 0, "%d poses, %d levées sur 61 places de la cabine" % [poses, leves])
		_verif("  posé sur le dessus des rouleaux", ecart < 0.02, "%.1f mm" % (ecart * 1000.0))
		_verif("  rouleaux à la vitesse et dans le sens du câble", rate < 0.05, "%.3f m/s d'écart pour 5 m/s" % rate)
	lg._v = 0.0
	for k in range(600):
		lg._tourner_rouleaux(1.0 / 60.0)
		for e in lg._rouleaux_tr:
			if k == 599 and absf(float(e[3])) > 0.01:
				_verif("câble arrêté : rouleaux arrêtés", false, "%.2f m/s" % e[3])
	cam.queue_free()
