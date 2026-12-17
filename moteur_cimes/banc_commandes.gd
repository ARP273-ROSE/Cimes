## Banc des commandes de gare (chantier « mécanismes réels », étapes 3 et 4), sans écran :
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_commandes.gd [-- --famille-ligne=F]
## 1. Cinématique (CommandesGare) : portes déboîtées puis coulissées, continues, fermées à t = 0.
## 2. Véhicules : le galet du levier des portes et celui de la manivelle du garde-corps, pris sur les pièces posées,
##    suivent CommandesGare.galet_portes / galet_gc ; pinces fixes et cabines sans suspente du moteur : pas de commande.
## 3. Une ligne courte (600 m, télécabine par défaut) : marche, arrêt normal, reprise, ARRÊT D'URGENCE, reprise ; à
##    chaque image, pour chaque véhicule en gare, galet (pose réelle, balancement compris) − came dessinée
##    (CommandesGare.fers) : le galet ne traverse jamais la came (écart > −1 cm) et, s'il suit la consigne, il reste au
##    contact (|écart| < 1,5 cm). Code de sortie 1 sinon.
extends SceneTree

var _ok: bool = true
var _f: int = 0
var _vs: Array = []
var _ll: LigneRemontee = null
var _phase: String = "construction"
var _tp: int = 0
var _fers: Array = []
var _pire_contact: float = 0.0
var _pire_traverse: float = 0.0
var _n_mesures: int = 0
var _ou: String = ""
const TOL_CONTACT: float = 0.015
const TOL_TRAVERSE: float = 0.010


func _initialize() -> void:
	_cinematique()
	var fams: Array = ["cabine_diamond", "cabine_omega4", "cabine_ancienne", "siege_doppelmayr_e98_4_bulle",
		"siege_poma_ocr6", "siege_leitner_4", "siege_fixe_4"]
	var x: float = 0.0
	for fam in fams:
		var v: VehiculeRemontee = VehiculeRemontee.new()
		v.famille = fam
		v.cabine = fam.begins_with("cabine")
		v.position = Vector3(x, 0, 0)
		x += 6.0
		get_root().add_child(v)
		_vs.append(v)
	var ll: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 15.0, k * 15.0 * 0.25))
	ll.profil = prof
	ll.pylones = [{"d": 150.0}, {"d": 300.0}, {"d": 450.0}]
	ll.famille = "cabine_diamond"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--famille-ligne="):
			ll.famille = a.trim_prefix("--famille-ligne=")
	ll.voie = 5.0
	ll.vitesse = 5.0
	ll.espacement = 12.0 if not ll.famille.begins_with("cabine") else 30.0
	ll.sens_droite = true
	ll.nom_ligne = "Banc"
	ll.diametre_cable = 47.0
	ll.position = Vector3(0, 0, 50)
	get_root().add_child(ll)
	ll.construire()
	_ll = ll


func _echec(msg: String) -> void:
	print("[ECHEC] ", msg)
	_ok = false


func _cinematique() -> void:
	var prec: Vector2 = Vector2.ZERO
	for k in range(201):
		var t: float = float(k) / 100.0 if k <= 100 else float(200 - k) / 100.0
		var q: Vector2 = Vector2(CommandesGare.deboite(t), CommandesGare.coulisse(t))
		if k > 0 and (q - prec).length() > 0.1:
			_echec("saut de la cinématique des portes à t = %.2f" % t)
		prec = q
	var cmd: Dictionary = {"portes": [CommandesGare.PORTE_PIVOT, CommandesGare.PORTE_L, CommandesGare.PORTE_A]}
	var course: float = CommandesGare.galet_portes(cmd, 0.0).distance_to(CommandesGare.galet_portes(cmd, 1.0))
	print("CINEMATIQUE portes : déboîtées à t = %.2f, coulissement %.2f à t = 0,5 ; galet du levier %.0f mm (levier %.0f°)" % [
		CommandesGare.T_DEBOITE, CommandesGare.coulisse(0.5), course * 1000.0, rad_to_deg(CommandesGare.PORTE_A)])
	if CommandesGare.deboite(0.0) != 0.0 or CommandesGare.coulisse(0.0) != 0.0 or CommandesGare.coulisse(CommandesGare.T_DEBOITE) != 0.0 \
			or CommandesGare.deboite(1.0) != 1.0 or CommandesGare.coulisse(1.0) != 1.0:
		_echec("portes : bornes de la cinématique")


func _tri(n: Node) -> int:
	var tot: int = 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for k in range(m.get_surface_count()):
			var ar: Array = m.surface_get_arrays(k)
			tot += (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if ar[Mesh.ARRAY_INDEX] != null else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tot


## Boîte des maillages sous `n` (dans le repère `xf`).
static func _boite(n: Node, xf: Transform3D) -> AABB:
	var bb: AABB = AABB()
	var vide: bool = true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if mi.mesh == null:
			continue
		var b: AABB = (xf * mi.global_transform) * mi.mesh.get_aabb()
		bb = b if vide else bb.merge(b)
		vide = false
	return bb


## Galet réel (repère global) du véhicule, et ce que donnerait sa consigne (repère global, balancement compris) ;
## [] sans commande.
static func galet_reel(v: VehiculeRemontee) -> Array:
	var out: Array = []
	if v.commande.has("portes"):
		for c in v._commandes:
			if String((c as Node3D).get_meta("cmd", "")) == "portes_rz":
				out.append(["portes", (c as Node3D).global_transform * Vector3(CommandesGare.PORTE_L, 0, 0)])
	if v.commande.has("gc"):
		for c in v._commandes:
			if String((c as Node3D).get_meta("cmd", "")) == "gc_rz":
				out.append(["gc", (c as Node3D).global_transform * Vector3(CommandesGare.GC_L, 0, 0)])
	return out


func _vehicules() -> void:
	for v in _vs:
		var vh: VehiculeRemontee = v
		var attendu: bool = vh.constructeur() != "fixe"
		var e_max: float = 0.0
		for k in range(21):
			var t: float = float(k) / 20.0
			vh.portes(t)
			vh.garde_corps(t)
			# repère du véhicule, balancement nul : le pivot de la partie suspendue est à `pivot`
			for g in galet_reel(vh):
				var loc: Vector3 = vh.global_transform.affine_inverse() * (g[1] as Vector3)
				var att: Vector3 = CommandesGare.galet_portes(vh.commande, t) if g[0] == "portes" else CommandesGare.galet_gc(vh.commande, t)
				e_max = maxf(e_max, loc.distance_to(att))
		vh.portes(0.0)
		vh.garde_corps(1.0)
		var n_tri: int = 0
		for c in vh._commandes:
			n_tri += _tri(c)
		print("VEHICULE %-30s commande %-14s galet − consigne %.1f mm, pièces mobiles %d (%d triangles)" % [vh.famille,
			",".join(vh.commande.keys()), e_max * 1000.0, vh._commandes.size(), n_tri])
		# garde-corps : pièces et boîte (repère du véhicule), pour voir qu'il est là
		if vh._gc != null:
			var bb: AABB = _boite(vh._gc, vh.global_transform.affine_inverse())
			print("    garde-corps %s : boîte %s" % [vh.famille, str(bb)])
		if attendu != not vh.commande.is_empty() or e_max > 0.001:
			_echec("%s : pose des commandes" % vh.famille)


## Distance d'un point à une polyligne.
static func _dist(p: Vector3, pts: PackedVector3Array) -> float:
	var d: float = INF
	for k in range(pts.size() - 1):
		var a: Vector3 = pts[k]
		var ab: Vector3 = pts[k + 1] - a
		var u: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		d = minf(d, p.distance_to(a + ab * u))
	return d


func _mesurer() -> void:
	if _fers.is_empty():
		_fers = CommandesGare.fers(_ll)
		if _fers.is_empty():
			_echec("aucune came sur la ligne")
			return
	var xf: Transform3D = _ll.global_transform
	var lf: float = LigneRemontee.L_FREIN
	for i in range(_ll._vehicules.size()):
		var v: VehiculeRemontee = _ll._vehicules[i][0]
		var s: float = float(_ll._vehicules[i][1])
		var z: Array = _ll.zone(s)
		if String(z[0]) == "ligne" or not v.visible:
			continue
		var aval: bool = String(z[0]) == "gare_aval"
		var x: float = float(z[1])
		var l: float = float(z[2])
		for g in galet_reel(v):
			# consigne à cette place (mêmes formules que _placer), galet qu'elle donne (balancement nul)
			var t: float
			var dans: bool
			var coeur: bool        # (hors des bouts écartés de 2 cm qui cueillent le galet)
			if g[0] == "portes":
				t = clampf((minf(x, l - x) - lf) / 2.0, 0.0, 1.0)
				dans = x > lf - 0.3 and x < l - lf + 0.3
				coeur = x > lf and x < l - lf
			else:
				t = 1.0 - clampf((x - (lf - 2.0)) / 2.0, 0.0, 1.0) * clampf((l - lf - x) / 2.0, 0.0, 1.0)
				dans = (x > lf - 2.3 and x < lf + 0.2) or (v._bulle != null and x > l - lf - 2.2 and x < l - lf + 0.3)
				coeur = (x > lf - 2.0 and x < lf) or (v._bulle != null and x > l - lf - 2.0 and x < l - lf)
			if not dans:
				continue
			var d: float = INF
			for f in _fers:
				if bool(f[0]) == aval:
					var pts: PackedVector3Array = PackedVector3Array()
					for q in (f[1] as PackedVector3Array):
						pts.append(xf * q)
					d = minf(d, _dist(g[1], pts))
			var ecart: float = d - (CommandesGare.R_GALET + CommandesGare.R_FER)
			# suit-il la consigne ? (sièges vides sans bulle : garde-corps déjà relevé, la rampe ne le touche pas)
			var suit: bool = coeur and (g[0] == "portes" or v._bulle != null or absf(v._gc.rotation.x - lerpf(v._gc_releve, 0.0, t)) < 1e-3)
			if -ecart > _pire_traverse:
				_pire_traverse = -ecart
				var s0: float = _ll.s_gare(aval, 0.0)
				var att: Vector3 = xf * CommandesGare._monde(_ll, s0, x, CommandesGare.galet_portes(v.commande, t) if g[0] == "portes" else CommandesGare.galet_gc(v.commande, t))
				_ou = "%s %s x=%.2f/%.2f t=%.2f écart %.1f mm φ=%.3f ψ=%.3f ; galet − consigne %.1f mm %s" % [g[0], z[0], x, l, t, ecart * 1000.0, v.phi, v.psi,
					(g[1] as Vector3).distance_to(att) * 1000.0, str((g[1] as Vector3) - att)]
			if suit and absf(ecart) > _pire_contact:
				_pire_contact = absf(ecart)
				if -ecart <= _pire_traverse:
					_ou = "%s %s x=%.2f/%.2f t=%.2f écart %.1f mm φ=%.3f ψ=%.3f" % [g[0], z[0], x, l, t, ecart * 1000.0, v.phi, v.psi]
			_n_mesures += 1


func _process(_d: float) -> bool:
	_f += 1
	_tp += 1
	if _f == 90:
		_vehicules()
	match _phase:
		"construction":
			if _tp > 60 and _ll._vehicules.size() > 0 and _ll.vitesse_reelle > 0.5 * _ll.vitesse:
				_changer("marche")
			elif _tp > 60 * 200:
				_echec("ligne jamais lancée")
				return _fin()
		"marche":
			_mesurer()
			if _tp >= 60 * 20:
				print("  t=%.0f s : arrêt normal" % (_f / 60.0))
				_ll.arreter()
				_changer("arret")
		"arret":
			_mesurer()
			if _tp >= 60 * 12:
				_ll.demarrer()
				_changer("reprise")
		"reprise":
			_mesurer()
			if _tp >= 60 * 15:
				print("  t=%.0f s : ARRÊT D'URGENCE à %.2f m/s" % [_f / 60.0, _ll.vitesse_reelle])
				_ll.arret_urgence()
				_changer("urgence")
		"urgence":
			_mesurer()
			if _tp >= 60 * 10:
				_ll.rearmer()
				_ll.demarrer()
				_changer("reprise2")
		"reprise2":
			_mesurer()
			if _tp >= 60 * 15:
				return _fin()
	return false


func _changer(p: String) -> void:
	_phase = p
	_tp = 0


func _fin() -> bool:
	print("LIGNE %s : %d mesures en gare, galet − came : au contact à %.1f mm près (galets qui suivent la consigne), traverse au pire de %.1f mm" % [
		_ll.famille, _n_mesures, _pire_contact * 1000.0, _pire_traverse * 1000.0])
	print("  pire : ", _ou)
	if _n_mesures < 100 or _pire_contact > TOL_CONTACT or _pire_traverse > TOL_TRAVERSE:
		_echec("galets et cames de gare")
	print("BANC_COMMANDES ", "OK" if _ok else "ECHEC")
	quit(0 if _ok else 1)
	return true
