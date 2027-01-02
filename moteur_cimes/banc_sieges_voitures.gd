## S'asseoir et se lever dans les trains et les funiculaires : godot --script res://cimes/banc_sieges_voitures.gd -- --station=… [--image=chemin_]
## Dans une voiture de chaque type : une place assise est à portée, il s'y assied, y reste 3 s (en marche ou à quai) à 3 cm près (rang du train et du joueur dans l'image) dans la
## voiture, se lève et se retrouve où il était. Avec --image : une photo par voiture, assis, vue extérieure.
extends SceneTree
var _main: Node
var _f: int = 0
var _l: Array = []
var _prep: bool = false
var _t: float = 0.0
var _phase: int = 0
var _faux: int = 0
var _image: String = ""
var _loc: Vector3
var _ou: Vector3
var _pire: float = 0.0
var _lignes: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--image="):
			_image = a.trim_prefix("--image=")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	process_frame.connect(_tick)


func _dire(ok: bool, t: String) -> void:
	_faux += int(not ok)
	print("SV %s %s" % ["OK" if ok else "ECHEC", t])


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.relief == null or not _main.relief.pret:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	_t += root.get_process_delta_time()
	if not _prep:
		for e in _main.remontees.lignes:
			if e[0] is Funival:
				_lignes.append(e[0])
		_prep = true
		_t = 0.0
		if not _lignes.is_empty():
			_main.aller_a_remontee(_lignes[0])
		return
	if _phase == 0:
		# les voitures : d'abord les funiculaires (un par ligne), puis une par ligne de train
		if not _lignes.is_empty():
			var lg: Funival = _lignes[0]
			if not lg.pret or _t < 4.0 or lg._corps.is_empty() or lg._corps[0] == null:
				if _t > 60.0:
					_dire(false, "%s jamais prête" % lg.name)
					_suite()
				return
			_entrer(sk, lg._corps[0][0], String(lg.name))
			return
		if _l.is_empty() and _f > 0:
			# (lancé sans l'accueil du jeu : c'est lui qui pose les trains)
			var tr: Node = _main.get_node_or_null("Trains")
			if tr == null:
				var nv: Node3D = load("res://cimes/trains_domaine.gd").new()
				nv.name = "Trains"
				_main.add_child(nv)
				nv.preparer(_main)
				_t = 0.0
				return
			if tr.get("pret") != true and _t < 60.0 or _t < 3.0:
				return
			var vues: Dictionary = {}
			for r in (tr.get("rames") if tr != null and tr.get("rames") != null else []):
				var n: String = String(r["ligne"]["cle"])
				if not vues.has(n) and not (r["voitures"] as Array).is_empty():
					vues[n] = true
					_l.append([r["voitures"][0]["noeud"], n])
			_l.append(null)
		var x: Variant = _l[0]
		if x == null:
			print("SV FIN %d défaut(s)" % _faux)
			quit(int(_faux > 0))
			return
		_entrer(sk, x[0], x[1])
		return
	var xf: Transform3D = sk.support.global_transform if sk.support != null else Transform3D.IDENTITY
	if _phase == 1:
		if sk.support == null:
			_dire(false, "assis mais plus porté")
			_suite()
			return
		if _t > 0.2:
			_pire = maxf(_pire, (xf.affine_inverse() * sk.global_position).distance_to(_loc))
		if _t < 3.0:
			return
		_dire(sk.assis and _pire < 0.03, "%s assis 3 s, bouge de %.0f mm dans la voiture" % [_nom, _pire * 1000.0])
		if _image != "":
			root.get_texture().get_image().save_png(_image + _nom + ".png")
		sk.basculer_siege()
		var d: float = (xf.affine_inverse() * sk.global_position).distance_to(_ou)
		_dire(not sk.assis and d < 0.05, "%s levé, à %.0f mm d'où il était" % [_nom, d * 1000.0])
		_suite()


var _nom: String = ""
func _entrer(sk: SkieurJoueur, n: Node3D, nom: String) -> void:
	_nom = nom
	sk.support = n
	sk._support_xf = n.global_transform
	sk.assis = false
	var p: Array = sk._places_support()
	if p.is_empty():
		_dire(false, "%s : aucune place assise" % nom)
		_suite()
		return
	var t: Transform3D = p[p.size() / 2]
	sk.global_position = t.origin - t.basis.z * 0.6
	_ou = n.global_transform.affine_inverse() * sk.global_position
	_dire(_main.assise_possible(), "%s : %d places assises, bouton offert" % [nom, p.size()])
	_main.basculer_assise()
	if not sk.assis:
		_dire(false, "%s : ne s'assied pas" % nom)
		_suite()
		return
	_loc = n.global_transform.affine_inverse() * sk.global_position
	_pire = 0.0
	_t = 0.0
	_phase = 1


func _suite() -> void:
	_phase = 0
	_t = 0.0
	if not _lignes.is_empty():
		_lignes.pop_front()
		if not _lignes.is_empty():
			_main.aller_a_remontee(_lignes[0])
	else:
		_l.pop_front()
