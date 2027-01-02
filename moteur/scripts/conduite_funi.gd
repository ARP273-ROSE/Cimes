class_name ConduiteFuni
extends RefCounted
## Conduite d'un funiculaire comme au Perce-Neige (demande d'utilisateur du 01/01/2027) : rupture du câble tracteur avec ses
## conséquences, frein de service tenu à la main, et mode DÉFI (aucune aide à l'arrivée, survitesse possible, butoir, note).
##
## Rupture (panne « f_rupture ») : le brin de la voiture qui monte casse au-dessus d'elle. Plus rien ne tient les voitures, chacune
## suit sa pente jusqu'à ce que ses pinces saisissent le rail (T_PINCES), puis s'arrête pour son compte : celle qui montait
## beaucoup plus court que celle qui descendait. Le câble se détend, retombe des galets, ses deux bouts se séparent (TrackBuilder,
## le dessin du Perce-Neige). Réparée : les voitures sont remises face à face, celle du joueur ne bouge pas.
## Chaque joueur la calcule chez lui depuis la même panne : rien de plus sur le réseau.

const T_PINCES: float = 0.25            # s, serrage des pinces — ESTIMÉ
const F_PINCES: float = 6.0             # m/s², effort des pinces par kg — ESTIMÉ (jamais moins de 1,3 fois la pente)
const A_FREIN_MAIN: float = 1.1         # m/s², frein de service tenu — ESTIMÉ
const J_FREIN_MAIN: float = 1.5         # m/s³
const A_MOTEUR: float = 0.6             # m/s², retenue par le moteur quand la consigne baisse — ESTIMÉ
const SURCONSIGNE: float = 1.25         # défi : consigne permise au-delà de 100 %
const V_ALARME: float = 1.10            # de la vitesse de la fiche : alarme ; V_CASSE : le câble lâche (seuils du Perce-Neige)
const V_CASSE: float = 1.20
const M_BUTOIR: float = 1.5             # m au-delà du repère d'arrêt — ESTIMÉ
const M_ARRET: float = 6.0              # m du repère : arrêt compté comme une arrivée
const FICHIER: String = "user://defi_funiculaires.cfg"
static var garder_records: bool = true      # (les bancs n'écrivent pas de record)

var _ligne: WeakRef
var rompue: bool = false
var rame: int = 0                       # voiture dont le brin a cassé
var t_rupture: float = 0.0
var w: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])      # vitesses sur le rail, positives en montant
var s: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])
var d_arret: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])      # m parcourus depuis la rupture
var v_poulie: float = 0.0
var s_poulie: float = 0.0
var _tension: float = 0.0
var _a_effacer: bool = false
var _son: AudioStreamPlayer3D = null

var frein: bool = false
var defi: bool = false
var inconfort: float = 0.0
var urgence_vue: bool = false
var panne_vue: bool = false
var aiguillage: bool = false
var alarme: bool = false
var resultat: Dictionary = {}
var _parti: bool = false
var _recale: bool = false


func _init(l: Node) -> void:
	_ligne = weakref(l)


func _lg() -> Funival:
	return _ligne.get_ref() as Funival


## Une image de marche ; vrai si le mouvement des voitures a été fait ici.
func avancer(dt: float) -> bool:
	var l: Funival = _lg()
	var ex: ExploitationRemontee = l._exploit
	if dt <= 0.0 or ex == null or l._s_par_m.is_empty():
		return false
	var casse: bool = ex.a_panne("f_rupture")
	if casse and not rompue:
		_rompre(l)
	elif rompue and not casse:
		_reparer(l)
	if rompue:
		t_rupture += dt
		if l._phase != "quai":
			_rouler_libre(l, dt)
			return true
		return false
	if l._phase == "quai":
		_parti = false
		_recale = false
		return false
	if ex.miroir or ex.mode != "manuel":
		return false
	if defi:
		return _marche_defi(l, ex, dt)
	if frein:
		_freiner(l, dt)
		return true
	return false


# --- rupture ---------------------------------------------------------------------------------------------------------

func _rompre(l: Funival) -> void:
	rompue = true
	t_rupture = 0.0
	rame = 0 if l._sens > 0.0 else 1
	var d1: float = l._s_cab1 if is_finite(l._s_cab1) else l._s_cab1_attendu(l._x_quai(true), l._x_quai(false))
	s = PackedFloat64Array([l.s_de_d(l._s), l.s_de_d(d1)])
	w = PackedFloat64Array([l._v, -l._v])
	d_arret = PackedFloat64Array([0.0, 0.0])
	v_poulie = l._v
	s_poulie = l._s_cable_machinerie()
	_tension = l.masse_vehicule() * 9.81 * absf(_sin_pente(l, rame)) / 10.0
	l._a = 0.0
	var v: Node3D = l._vehicules[rame][0]
	if is_instance_valid(v) and v.is_inside_tree():
		if _son == null or not is_instance_valid(_son):
			_son = AudioStreamPlayer3D.new()
			_son.stream = load("res://sounds/crash_impact.wav")
			_son.pitch_scale = 1.5
			_son.unit_size = 25.0
			_son.max_distance = 400.0
			v.add_child(_son)
		_son.play()


func _sin_pente(l: Funival, i: int) -> float:
	var p: float = l.pente_voie(l.d_de_s(s[i]))
	return p / sqrt(1.0 + p * p)


func _rouler_libre(l: Funival, dt: float) -> void:
	var bas: float = l.s_de_d(l._x_quai(true)) - M_BUTOIR
	var haut: float = l.s_de_d(l._x_quai(false)) + M_BUTOIR
	for i in 2:
		if w[i] == 0.0 and t_rupture > T_PINCES:
			continue
		var g: float = 9.81 * _sin_pente(l, i)
		var v: float = w[i] - g * dt
		if t_rupture > T_PINCES:
			# (les pinces s'opposent au mouvement, et tiennent à l'arrêt)
			v = move_toward(v, 0.0, maxf(F_PINCES, absf(g) * 1.3) * dt)
			if v == 0.0 or signf(v) != signf(w[i]):
				v = 0.0
		var n: float = clampf(s[i] + v * dt, bas, haut)
		d_arret[i] += absf(n - s[i])
		if n == bas or n == haut:
			v = 0.0
		s[i] = n
		w[i] = v
	v_poulie = move_toward(v_poulie, 0.0, 1.5 * dt)
	s_poulie += v_poulie * dt
	l._s = l.d_de_s(s[0])
	l._v = w[0]
	l._a = 0.0
	l.vitesse_reelle = maxf(absf(w[0]), absf(w[1]))


func d_cabine1(l: Funival) -> float:
	return l.d_de_s(s[1])


func _reparer(l: Funival) -> void:
	rompue = false
	_a_effacer = true
	# (câble neuf : les deux voitures se refont face ; celle qui est près du regard garde sa place)
	var vp: Viewport = l.get_viewport() if l.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null and l._phase != "quai":
		var p: Vector3 = cam.global_position
		if (l._vehicules[1][0] as Node3D).global_position.distance_to(p) < (l._vehicules[0][0] as Node3D).global_position.distance_to(p):
			l._s = l.d_de_s(l.s_de_d(l._x_quai(true)) + l.s_de_d(l._x_quai(false)) - s[1])
	l._v = 0.0
	if l._entrainement != null:
		l._entrainement.reposer()
	l._v_prec = 0.0


## Abscisses à donner à la voie, [voiture du brin cassé, l'autre] : elle dessine la rupture sur le brin de la première.
func ordre(s0: float, s1: float) -> Array:
	return [s1, s0] if rompue and rame == 1 else [s0, s1]


func dessiner(l: Funival, voie: Node, s0: float, s1: float, dt: float) -> void:
	if not rompue and not _a_effacer:
		return
	var o: Array = ordre(s0, s1)
	voie.update_cable_rupture(rompue, o[0], 1, _tension, dt)
	if not rompue:
		_a_effacer = false


# --- frein à main, défi ----------------------------------------------------------------------------------------------

func _freiner(l: Funival, dt: float) -> void:
	_pas(l, 0.0, A_FREIN_MAIN, J_FREIN_MAIN, dt)


## Avance vers la vitesse `vc` : accélération bornée, à-coup borné.
func _pas(l: Funival, vc: float, a_frein: float, j: float, dt: float) -> void:
	var va: float = absf(l._v)
	var a_vise: float = clampf((vc - va) / 0.5, -a_frein, Funival.A_FUNI)
	l._a = move_toward(l._a, a_vise, j * dt)
	va = maxf(va + l._a * dt, 0.0)
	if vc <= 0.0 and va < 0.02:
		va = 0.0
	if va == 0.0:
		l._a = maxf(l._a, 0.0)
	l._v = va * l._sens
	l._s = l.d_de_s(l.s_de_d(l._s) + l._v * dt)
	l.vitesse_reelle = va


func regler_defi(oui: bool) -> void:
	defi = oui
	resultat = {}
	_remise()


func _remise() -> void:
	inconfort = 0.0
	urgence_vue = false
	panne_vue = false
	aiguillage = false
	alarme = false
	_parti = true
	_recale = false


func _marche_defi(l: Funival, ex: ExploitationRemontee, dt: float) -> bool:
	if not _parti:
		_remise()
	var but: float = l._but_marche()
	var s_but: float = l.s_de_d(but)
	var sr: float = l.s_de_d(l._s)
	var reste: float = (s_but - sr) * l._sens
	if _recale:
		# (noté : le machiniste amène la voiture au repère, au pas)
		l._v = signf(s_but - sr) * minf(0.3, absf(s_but - sr) / maxf(dt, 1e-3))
		l._a = 0.0
		l._s = l.d_de_s(sr + l._v * dt)
		l.vitesse_reelle = absf(l._v)
		if absf(s_but - sr) < 0.02:
			l.accoster(but)
			_recale = false
		return true
	var a_avant: float = l._a
	if l.etat == "urgence":
		urgence_vue = true
		var a_u: float = l.a_urgence()
		var vu: float = move_toward(absf(l._v), 0.0, a_u * dt)
		l._a = -a_u if vu > 0.0 else 0.0
		l._v = vu * l._sens
		l._s = l.d_de_s(sr + l._v * dt)
		l.vitesse_reelle = vu
	else:
		# (la consigne au-delà de 100 % passe par `surconsigne` : le reste du jeu ne la voit jamais)
		var vc: float = l.vitesse * LigneRemontee.CRANS[l.cran] * l.cap_exploitation() * ex.surconsigne if l.etat == "marche" else 0.0
		if frein:
			vc = 0.0
		_pas(l, vc, A_FREIN_MAIN if frein else A_MOTEUR, J_FREIN_MAIN if frein else 0.4, dt)
	if l.etat == "arret_normal" and l.vitesse_reelle <= 0.0:
		l.etat = "arret"
	panne_vue = panne_vue or not ex.pannes.is_empty()
	var va: float = l.vitesse_reelle
	# confort : accélération au-delà de 0,9 m/s², à-coup au-delà de 0,8 m/s³ (barème ESTIMÉ)
	inconfort += (maxf(absf(l._a) - 0.9, 0.0) * 12.0 + clampf(absf(l._a - a_avant) / maxf(dt, 1e-3) - 0.8, 0.0, 10.0) * 2.0) * dt
	if va > l.vitesse * V_CASSE:
		_dire(ex, ["SURVITESSE : le câble a lâché", "OVERSPEED: the rope has snapped"])
		ex.declarer("f_rupture")
		_noter_zero(ex, "casse", va)
		return true
	if va > l.vitesse * V_ALARME and not alarme:
		alarme = true
		_dire(ex, ["SURVITESSE : freinez, le câble ne tiendra pas", "OVERSPEED: brake, the rope will not hold"])
	# évitement pris trop vite : la voiture tape sur l'aiguillage
	if reste > 60.0 and not aiguillage and va > l._v_permise(sr, but) * 1.25 / maxf(ex.surconsigne, 1.0) + 0.5 \
			and absf(sr - l.s_de_d(l.centre_evitement())) < Funival.L_EVITEMENT * 0.5 + Funival.L_RACCORD:
		aiguillage = true
		_dire(ex, ["Aiguillage de l'évitement pris trop vite", "Passing loop taken too fast"])
	reste = (s_but - l.s_de_d(l._s)) * l._sens
	if reste < -M_BUTOIR:
		l._v = 0.0
		l._a = 0.0
		l.vitesse_reelle = 0.0
		_choc(l)
		_dire(ex, ["BUTOIR touché à %.0f km/h" % (va * 3.6), "BUFFER hit at %.0f km/h" % (va * 3.6)])
		_noter_zero(ex, "butoir", va)
		_recale = true
	elif va <= 0.0 and absf(reste) <= M_ARRET:
		_noter(l, ex, absf(reste))
		_recale = true
	return true


func _choc(l: Funival) -> void:
	var v: Node3D = l._vehicules[0][0]
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = load("res://sounds/crash_impact.wav")
	p.unit_size = 20.0
	v.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _noter_zero(ex: ExploitationRemontee, sorte: String, va: float) -> void:
	resultat = {"note": 0.0, "sorte": sorte, "v": va}
	ex.consigne = minf(ex.consigne, 1.0)
	ex.surconsigne = 1.0
	if sorte == "butoir":
		ex._pique("RANG_DEFI_BUTOIR")


## Même barème que le défi du Perce-Neige : 40 % confort, 35 % précision de l'arrêt, 25 % régularité.
func _noter(l: Funival, ex: ExploitationRemontee, ecart: float) -> void:
	var confort: float = clampf(100.0 - inconfort, 0.0, 100.0)
	var precision: float = clampf(100.0 * (1.0 - (ecart - 0.10) / 1.90), 0.0, 100.0)
	var regul: float = maxf(100.0 - (60.0 if urgence_vue else 0.0) - (40.0 if panne_vue else 0.0) - (40.0 if aiguillage else 0.0)
		- (20.0 if alarme else 0.0), 0.0)
	var note: float = 0.40 * confort + 0.35 * precision + 0.25 * regul
	var cf: ConfigFile = ConfigFile.new()
	cf.load(FICHIER)
	var avant: float = float(cf.get_value("records", String(l.name), 0.0))
	resultat = {"note": note, "sorte": "arrivee", "confort": confort, "precision": precision, "regularite": regul, "ecart": ecart,
		"record": note > avant}
	if note > avant and garder_records:
		cf.set_value("records", String(l.name), note)
		cf.save(FICHIER)
	_dire(ex, ["DÉFI : %d/100 (confort %d, arrêt à %.2f m, régularité %d)%s" % [roundi(note), roundi(confort), ecart, roundi(regul),
			" — NOUVEAU RECORD" if note > avant else " — record %d" % roundi(avant)],
		"CHALLENGE: %d/100 (comfort %d, stopped %.2f m off, discipline %d)%s" % [roundi(note), roundi(confort), ecart, roundi(regul),
			" — NEW RECORD" if note > avant else " — best %d" % roundi(avant)]])
	ex._pique("RANG_DEFI_REUSSI" if note >= 75.0 else "RANG_DEFI_MOYEN")


func _dire(ex: ExploitationRemontee, t: Array) -> void:
	ex._evt("alerte", ex._tr(t))
	var l: Funival = _lg()
	var rd: RemonteesDomaine = l.get_parent() as RemonteesDomaine
	if rd != null:
		rd.message.emit(ex._tr(t))
