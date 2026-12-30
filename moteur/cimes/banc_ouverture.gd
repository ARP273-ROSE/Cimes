## Banc de l'écran de chargement : tant qu'il couvre le jeu, son coupé, funiculaire et remontées immobiles, aucune panne ;
## à la levée, le son revient et tout prend son service.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_ouverture.gd -- --mode=normal --depart=domaine --station=X.cimes --chargement
extends SceneTree

const OuvertureJeu: GDScript = preload("res://scripts/ouverture_jeu.gd")
var _main: Node = null
var _ok: bool = true


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	_jouer.call_deferred()


func _verif(quoi: String, bon: bool, detail: String = "") -> void:
	_ok = _ok and bon
	print("  %s : %s (%s)" % ["OK" if bon else "ÉCHEC", quoi, detail])


func _places() -> Dictionary:
	var r: Dictionary = {}
	if _main.remontees != null:
		for e in _main.remontees.lignes:
			var lg: LigneRemontee = e[0]
			if lg.roule and not lg._vehicules.is_empty():
				r[lg.name] = float(lg._vehicules[0][1])
	return r


func _jouer() -> void:
	var t0: int = Time.get_ticks_msec()
	var images: int = 0
	var sourdes: int = 0
	var pire: float = 0.0
	var s0: float = NAN
	var bouge_f: float = 0.0
	var prec: Dictionary = {}
	var lignes: Dictionary = {}
	await process_frame
	await process_frame
	_verif("l'écran retient le jeu", OuvertureJeu.fermee)
	while OuvertureJeu.fermee and Time.get_ticks_msec() - t0 < 900000:
		await process_frame
		if not OuvertureJeu.fermee:
			break
		images += 1
		sourdes += 1 if AudioServer.is_bus_mute(0) else 0
		if _main.get("physics") != null:
			if is_nan(s0):
				s0 = _main.physics.s
			bouge_f = maxf(bouge_f, absf(_main.physics.s - s0))
		var pl: Dictionary = _places()
		for k in pl:
			lignes[k] = true
			if prec.has(k):
				pire = maxf(pire, absf(float(pl[k]) - float(prec[k])))
		prec = pl
	_verif("écran levé", not OuvertureJeu.fermee, "%.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_verif("silence pendant tout le chargement", images > 0 and sourdes == images, "%d images sur %d" % [sourdes, images])
	_verif("remontées immobiles", not lignes.is_empty() and pire < 0.01, "%d lignes, %.5f m par image au pire" % [lignes.size(), pire])
	_verif("funiculaire immobile", bouge_f < 0.001, "%.4f m" % bouge_f)
	_verif("le son revient", not AudioServer.is_bus_mute(0))
	var a: Dictionary = _places()
	for i in range(600):
		await process_frame
	var b: Dictionary = _places()
	var n: int = 0
	for k in b:
		n += 1 if a.has(k) and absf(float(b[k]) - float(a[k])) > 1.0 else 0
	_verif("les remontées prennent leur service", n > 0, "%d lignes en marche" % n)
	print("BANC_OUVERTURE " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
