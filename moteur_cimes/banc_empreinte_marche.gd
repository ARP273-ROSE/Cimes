## Empreinte de la marche d'une remontée : mêmes départs, mêmes pas de temps, sans vent ; somme SHA-256 des places et
## rotations de tous les nœuds 3D de la ligne (véhicules, pinces, galets, poulies, portillons, portes…) tous les 50 pas.
## Deux versions du code qui font la même chose donnent la même somme.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_empreinte_marche.gd -- --mode=normal --station=X.cimes \
##       --lignes=a,b [--pas=600] [--sans-noyau]
## Sortie : « DETAIL » (somme par sorte de nœud), « EMPREINTE ligne nœuds somme » ; « BANC_EMPREINTE OK » si toutes les lignes ont été jouées.
extends SceneTree
var _main: Node
var _f: int = 0
var _t0: int = 0
var _lignes: PackedStringArray = []
var _pas: int = 600
var _i: int = 0
var _lg: LigneRemontee = null
var _attente: int = 0
var _ok: bool = true
var _retenues: bool = false


func _retenir(lg: LigneRemontee) -> void:
	lg.roule = false


func _initialize() -> void:
	seed(28)
	PortiqueEntree.HEURE_FIGEE = "12:00"
	VehiculeRemontee.NUMEROS_FIXES = true
	LigneRemontee.vent_actif = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_lignes = a.trim_prefix("--lignes=").split(",")
		elif a.begins_with("--pas="):
			_pas = int(a.trim_prefix("--pas="))
		elif a == "--sans-noyau":
			LigneRemontee.noyau_desactive = true
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var relief: Variant = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		if _f > 60000:
			print("BANC_EMPREINTE ECHEC (station non chargée)")
			quit(1)
		return
	if _main.remontees != null and not _retenues:
		# (chaque ligne retenue dès sa construction : elle n'avance que sous nos pas, pas un temps de construction variable)
		_retenues = true
		for e0 in _main.remontees.lignes:
			(e0[0] as LigneRemontee).construite.connect(_retenir.bind(e0[0]))
			if (e0[0] as LigneRemontee).pret:
				_retenir(e0[0])
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		if _i >= _lignes.size():
			print("BANC_EMPREINTE " + ("OK" if _ok else "ECHEC"))
			_f = -1000000
			FinBanc.quitter(self, _main, 0 if _ok else 1)
			return
		for e in _main.remontees.lignes:
			if String(e[0].name) == _lignes[_i]:
				_lg = e[0]
		if _lg == null:
			print("[ECHEC] ligne absente : ", _lignes[_i])
			_ok = false
			_i += 1
			return
		_main.aller_a_remontee(_lg)
		_attente = 0
		return
	_attente += 1
	if not _lg.pret or _main.remontees.get("_en_cours") != null:
		if _attente > 20000:
			print("[ECHEC] ligne non construite : ", _lg.name)
			_ok = false
			_lg = null
			_i += 1
		return
	if _attente < 600:
		return
	_jouer()
	_lg = null
	_i += 1


func _jouer() -> void:
	# tout ce qui dépend du moment où la ligne a fini d'être construite, remis à zéro
	var jeu: Array = _lg.chaine() if _lg.jumele() else [_lg]
	var proc: bool = _lg.is_processing()
	for lg in jeu:
		lg.set_process(false)
		lg.roule = true
		lg._pax_dessin_t = -1.0e9          # (passagers dessinés : créés au fil du temps réel)
		lg.pas_lod = 1
		lg._lod_k = 0
		lg._lod_acc = 0.0
		lg.vue_active = true
		lg.details_visibles = true
		lg.point_vue = Vector3(3.0, 0.0, -30.0)
		lg._occ_t = 0.0
		lg._air_t = 99.0
		for i in range(lg._vehicules.size()):
			if lg.nav.is_empty() and lg._au_magasin.is_empty() and not lg.jumele() and not lg.pulsee():
				lg._vehicules[i][1] = lg.longueur_boucle * float(i) / float(lg._vehicules.size())
			lg._vehicules[i][0].phi = 0.0
			lg._vehicules[i][0].psi = 0.0
		if lg._noyau != null:
			lg._preparer_noyau()
	if "--etat" in OS.get_cmdline_user_args():
		for lg in jeu:
			for o in [lg, lg._vehicules[0][0], lg._vehicules[lg._vehicules.size() / 2][0], lg._exploit]:
				if o == null:
					continue
				var et: Dictionary = {}
				for p in (o as Object).get_property_list():
					if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
						var v: Variant = (o as Object).get(p["name"])
						if v is float or v is int or v is bool or v is String or v is Vector2 or v is Vector3 or v is Color:
							et[p["name"]] = str(v)
						elif v is Array or v is Dictionary or typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
							et[p["name"]] = v.size()
				print("ETAT %s %s %s" % [lg.name, (o as Object).get_class(), JSON.stringify(et)])
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	var par: Dictionary = {}          # sommes par sorte de nœud, pour trouver ce qui diffère
	var nb: int = 0
	for k in range(_pas):
		for lg in jeu:
			lg._process_corps(1.0 / 60.0)
		if k % 50 == 49:
			for lg in jeu:
				var b: PackedInt32Array = PackedInt32Array()
				for n in lg.find_children("*", "Node3D", true, false):
					var x: Transform3D = (n as Node3D).transform
					for v in [x.origin, x.basis.x, x.basis.y, x.basis.z]:
						b.append(roundi(v.x * 1000.0))
						b.append(roundi(v.y * 1000.0))
						b.append(roundi(v.z * 1000.0))
					var c: String = String(n.name).rstrip("0123456789").get_slice("@", 1) if String(n.name).begins_with("@") else String(n.name).rstrip("0123456789")
					par[c] = hash([par.get(c, 0), b.slice(-12)])
					nb += 1
				h.update(b.to_byte_array())
	print("DETAIL %s %s" % [_lg.name, JSON.stringify(par).replace("\"", "")])
	print("EMPREINTE %s %d %s" % [_lg.name, nb, h.finish().hex_encode().substr(0, 24)])
	for lg in jeu:
		lg.roule = false
		lg.set_process(proc)
