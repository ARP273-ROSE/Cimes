## Joueur du banc du jeu à plusieurs sur une station (lancé par outils/banc_reseau_stations.py, pas seul) :
##   godot --headless --path moteur -s cimes/banc_reseau_joueur.gd -- --station=X.cimes --role=A|B --url=ws://127.0.0.1:P
##   --sortie=DOSSIER [--code=…] [--lignes=clé,clé] [--duree=s]
## A crée le salon (écrit son code), B le rejoint. Tous deux relèvent, sur une grille de temps commun (½ s), la place de
## chaque véhicule des lignes suivies et de chaque rame de train ; le lanceur compare. Pendant le relevé :
##   - A s'assied dans un véhicule de la première ligne suivie, puis monte dans une rame de train ; il note sa vraie
##     place, B note où il le dessine ;
##   - B arrête puis redémarre la deuxième ligne (il en demande la main) ; A arrête puis redémarre un téléphérique ;
##   - B arrête un train au pupitre (TrainsDomaine.commander) puis le remet en marche.
## Avec --navette (banc_navette_reseau.gd) : funitel à va-et-vient, A monte dans un train à quai, B tient le pupitre.
## Aucun nom de ligne ici : elles viennent de la ligne de commande.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _role: String = "A"
var _url: String = ""
var _sortie: String = "/tmp/banc_reseau"
var _code: String = ""
var _suivies: PackedStringArray = PackedStringArray()
var _duree: float = 90.0
var _rc: ReseauClient = null
var _phase: String = "charge"
var _t: float = 0.0
var _t_total: float = 0.0
var _k_prec: int = -1
var _releves: Array = []         # [clé ½ s, {ligne : […], "trains" : […]}]
var _vrai: Array = []            # (A) [tc, x, y, z, "siege"|"train"]
var _vu: Array = []              # (B) [tc, x, y, z, à bord ?, retard d'affichage, x, y, z attendus (rame chez B)]
var _evts: Dictionary = {}
var _refus: String = ""
var _t_lignes: float = 0.0
var _rame: int = -1
var _navette: bool = false
const OFFSET_TRAIN: Vector3 = Vector3(0.3, 1.2, 1.5)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.trim_prefix("--role=")
		elif a.begins_with("--url="):
			_url = a.trim_prefix("--url=")
		elif a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
		elif a.begins_with("--code="):
			_code = a.trim_prefix("--code=")
		elif a.begins_with("--lignes="):
			_suivies = a.trim_prefix("--lignes=").split(",", false)
		elif a == "--navette":
			_navette = true
		elif a == "--funi":
			_funi = true
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	RemonteesDomaine.forcees = _suivies
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _ecrire(nom: String, contenu: String) -> void:
	var f := FileAccess.open(_sortie.path_join(nom), FileAccess.WRITE)
	if f != null:
		f.store_string(contenu)
		f.close()


func _fin(ok: bool) -> void:
	_ecrire("%s.json" % _role, JSON.stringify({"ok": ok, "station": ReseauClient.station_jeu, "releves": _releves,
		"vrai": _vrai, "vu": _vu, "evts": _evts, "refus": _refus, "calages": _rc.calages if _rc != null else 0,
		"decalage": _rc.decalage if _rc != null else 0.0, "id": _rc.mon_id if _rc != null else -1}))
	print("BANC_RESEAU_JOUEUR %s fini (%d relevés)" % [_role, _releves.size()])
	if _rc != null:
		_rc.quitter()
	quit(0)


func _trains() -> Node:
	var tr: Node = _main.get_node_or_null("Trains")
	return tr if tr != null and bool(tr.get("pret")) else null


func _tick() -> void:
	_f += 1
	var dt: float = get_root().get_process_delta_time() if get_root() != null else 0.016
	_t_total += dt
	if _t_total > 1500.0:
		_fin(false)
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	var tr: Node = _trains()
	var attente: String = ""
	# (station sans train : pas de nœud des trains, ou des lignes vides — on ne l'attend que 60 s)
	if (tr == null or not bool(tr.get("pret"))) and _t_total < 60.0 + _t_lignes:
		attente = "trains"
	for n in _suivies:
		var lg0: LigneRemontee = _main.remontees._ligne_nommee(n)
		# (ligne absente de cette station — essai de deux stations : pas attendue)
		if lg0 != null and not lg0.pret:
			attente += " " + n
	if attente.strip_edges() == "trains" and _t_lignes == 0.0:
		_t_lignes = _t_total
	if attente != "":
		if _f % 600 == 0:
			print("BANC_RESEAU_JOUEUR %s attend : %s" % [_role, attente])
		return
	_relever()
	var sk: SkieurJoueur = _main.skieur
	match _phase:
		"charge":
			_rc = _main.reseau_client()
			_rc.url = _url
			_rc.nom = "Banc" + _role
			if _role == "A":
				_rc.creer()
			else:
				_rc.rejoindre(_code)
			_phase = "salon"
		"salon":
			if _rc.statut.begins_with("Refusé"):
				_refus = _rc.statut
				_fin(true)
				return
			if not _rc.connecte:
				return
			if _role == "A":
				_ecrire("code.txt", _rc.code)
			if _rc.pairs.is_empty():
				return
			_t = 0.0
			_phase = "jeu"
		"jeu":
			_t += dt
			if _funi:
				_jouer_funi()
			if _navette:
				_jouer_navette(sk)
			elif _role == "A":
				_jouer_a(sk)
			else:
				_jouer_b()
			if _t > _duree or (_t > 10.0 and _rc.pairs.is_empty()):
				_fin(true)


## Funiculaire à deux : B l'arrête et le relance à son pupitre ; A, dans la minute, appuie sur l'urgence : refusé, et dit.
var _funi: bool = false
var _releves_funi: Array = []


func _jouer_funi() -> void:
	var pf: Node = _main.pupitre_funi
	var ph: TrainPhysics = _main.physics
	if _role == "B":
		if _t > 60.0 and not _evts.has("funi_urgence_B"):
			pf._b_urgence.pressed.emit()
			_evt("funi_urgence_B")
		if _t > 85.0 and not _evts.has("funi_leve_B"):
			pf._b_urgence.pressed.emit()
			_evt("funi_leve_B")
	else:
		if _t > 70.0 and not _evts.has("funi_urgence_A"):
			pf._b_urgence.pressed.emit()
			_evt("funi_urgence_A")
		if _t > 74.0 and not _evts.has("funi_dit_A"):
			_evt("funi_dit_A")
			print("BANC_RESEAU_FUNI A : ", pf._info.text)
	var k: int = int(_rc.maintenant() / 4.0)
	if _releves_funi.is_empty() or _releves_funi[-1] != k:
		_releves_funi = [k]
		print("BANC_RESEAU_FUNI %s %d s=%.1f v=%.2f urgence=%s auto=%s" % [_role, k * 4, ph.s, ph.v, ph.emergency, _main.auto_operator.enabled])


func _evt(nom: String) -> void:
	if not _evts.has(nom):
		_evts[nom] = _rc.maintenant()
		print("BANC_RESEAU_JOUEUR %s %s" % [_role, nom])


## Funitel à va-et-vient. A monte à la première ouverture des portes et reste à bord. B : arrêt en route, reprise 15 s après,
## départ donné au premier arrêt à quai (tenu en manuel 12 s), retour à l'automatique à l'arrêt suivant.
var _t_nav: float = 0.0


func _jouer_navette(sk: SkieurJoueur) -> void:
	var rd: RemonteesDomaine = _main.remontees
	var lg: LigneRemontee = rd._ligne_nommee(_suivies[0])
	if lg == null or not lg.navette():
		return
	var quai: bool = LigneRemontee.FunitelMarche.a_quai(lg)
	if _role == "A":
		if _t > 8.0 and not _evts.has("assis") and quai and LigneRemontee.FunitelMarche.porte(lg) >= 1.0:
			for i in range(lg.nombre_vehicules()):
				if lg.zone_vehicule(i) == "gare_aval":
					var v: VehiculeRemontee = lg.vehicule(i)
					sk.activer(v.vers_monde(v.place_assise(1)) + Vector3(0, 0.05, 0), 0.0)
					rd._asseoir_cabine(lg, i, 0, "gare_aval", false)
					break
			if not rd.a_bord.is_empty():
				_evt("assis")
		elif not rd.a_bord.is_empty():
			_vrai.append([_rc.maintenant(), sk.global_position.x, sk.global_position.y, sk.global_position.z, "siege", lg.nav["u"]])
		return
	for id in _rc.pairs:
		var e: Dictionary = _rc.pairs[id]["rendu"]
		if not e.is_empty():
			var p: Vector3 = e["p"]
			_vu.append([_rc.maintenant(), p.x, p.y, p.z, bool(e.get("bord", false)), lg.nav["u"]])
	_t_nav += get_root().get_process_delta_time()
	if not _evts.has("arret_B"):
		if quai or _t < 30.0:
			_t_nav = 0.0
		elif _t_nav > 25.0:
			lg.exploitation().commande("arreter")
			_evt("arret_B")
			_t_nav = 0.0
	elif not _evts.has("marche_B"):
		if _t_nav > 15.0:
			lg.exploitation().commande("demarrer")
			_evt("marche_B")
	elif not _evts.has("depart_B"):
		if not quai:
			_t_nav = 0.0
		elif _t_nav > 25.0:
			lg.exploitation().commande("demarrer")
			_evt("depart_B")
			_t_nav = 0.0
	elif not _evts.has("auto_B") and _t_nav > 20.0:
		lg.exploitation().commande("mode", "auto")
		_evt("auto_B")


## A : assis 10 → 35 s dans un véhicule de la première ligne suivie ; arrêt d'un téléphérique 25 → 45 s ; dans la
## première rame de train 50 → 75 s.
func _jouer_a(sk: SkieurJoueur) -> void:
	var rd: RemonteesDomaine = _main.remontees
	if _t > 10.0 and not _evts.has("assis") and _suivies.size() > 0:
		var lg: LigneRemontee = rd._ligne_nommee(_suivies[0])
		var best: int = -1
		var smin: float = INF
		for i in range(lg._vehicules.size()):
			var s: float = float(lg._vehicules[i][1])
			if lg.zone_vehicule(i) == "ligne" and s < smin:
				smin = s
				best = i
		if best >= 0:
			var v: VehiculeRemontee = lg.vehicule(best)
			rd.a_bord = [lg, best, 0, true, false]
			sk.support = null
			sk.embarque = true
			sk.asseoir(rd._cap(v), true)
			_evt("assis")
	if _evts.has("assis") and not _evts.has("descendu"):
		if _t > 35.0 or rd.a_bord.is_empty():
			rd.a_bord = []
			sk.embarque = false
			_evt("descendu")
		else:
			_vrai.append([_rc.maintenant(), sk.global_position.x, sk.global_position.y, sk.global_position.z, "siege"])
	for e in rd.lignes:
		var tp: LigneRemontee = e[0]
		if tp is Telepherique and tp.pret and String(tp.name) in _suivies:
			if _t > 25.0 and not _evts.has("tph_arret_A"):
				tp.exploitation().commande("arreter")
				_evt("tph_arret_A")
			if _t > 45.0 and not _evts.has("tph_marche_A"):
				tp.exploitation().commande("demarrer")
				_evt("tph_marche_A")
			break
	var tr: Node = _trains()
	if tr != null and _t > 50.0 and _t < 75.0 and not (tr.rames as Array).is_empty():
		if _rame < 0:
			# la rame la plus proche (elle passe là où l'on est) ; B la retrouve par sa ligne et son rang
			var dmin: float = INF
			for k in range((tr.rames as Array).size()):
				var d: float = (tr.rames[k]["voitures"][0]["noeud"] as Node3D).global_position.distance_to(sk.global_position)
				if d < dmin:
					dmin = d
					_rame = k
			var rang: int = 0
			for k in range(_rame):
				if is_same(tr.rames[k]["ligne"], tr.rames[_rame]["ligne"]):
					rang += 1
			_ecrire("rame.txt", "%s %d" % [ReseauClient.nom_train(String(tr.rames[_rame]["ligne"]["cle"])), rang])
		var noeud: Node3D = tr.rames[_rame]["voitures"][0]["noeud"]
		sk.set_physics_process(false)
		sk.support = noeud
		sk.embarque = true
		var p: Vector3 = noeud.global_transform * OFFSET_TRAIN
		sk.velocity = (p - sk.global_position) / maxf(get_root().get_process_delta_time(), 0.001) if _evts.has("train") else Vector3.ZERO
		sk.global_position = p
		_evt("train")
		_vrai.append([_rc.maintenant(), p.x, p.y, p.z, "train"])
	elif _t >= 75.0 and _evts.has("train") and not _evts.has("train_fin"):
		sk.support = null
		sk.embarque = false
		sk.set_physics_process(true)
		_evt("train_fin")


## B : arrêt de la deuxième ligne suivie 20 → 40 s ; arrêt du premier train au pupitre 55 → 70 s.
func _jouer_b() -> void:
	var rd: RemonteesDomaine = _main.remontees
	if _suivies.size() > 1:
		var lg: LigneRemontee = rd._ligne_nommee(_suivies[1])
		if _t > 20.0 and not _evts.has("arret_B"):
			lg.exploitation().commande("arreter")
			_evt("arret_B")
		if _t > 40.0 and not _evts.has("marche_B"):
			lg.exploitation().commande("demarrer")
			_evt("marche_B")
	var tr: Node = _trains()
	if tr != null and not (tr.lignes as Array).is_empty():
		if _t > 55.0 and not _evts.has("train_arret_B"):
			tr.commander(tr.lignes[0], "arreter")
			_evt("train_arret_B")
		if _t > 70.0 and not _evts.has("train_marche_B"):
			tr.commander(tr.lignes[0], "demarrer")
			_evt("train_marche_B")
	# (place de A dans la même rame chez B : repère de sa voiture, refait depuis l'horaire si la rame est hors de portée)
	var attendu: Vector3 = Vector3.INF
	var fr: String = _sortie.path_join("rame.txt")
	if tr != null and FileAccess.file_exists(fr):
		var mots: PackedStringArray = FileAccess.get_file_as_string(fr).split(" ")
		var xt: Variant = _rc.repere_voiture_train(mots[0], int(mots[1]) * 2) if mots.size() == 2 else null
		if xt != null:
			attendu = (xt as Transform3D) * OFFSET_TRAIN
	for id in _rc.pairs:
		var e: Dictionary = _rc.pairs[id]["rendu"]
		if e.is_empty():
			continue
		var p: Vector3 = e["p"]
		_vu.append([_rc.maintenant(), p.x, p.y, p.z, bool(e.get("bord", false)), _rc.delai(id),
			attendu.x if attendu != Vector3.INF else 0.0, attendu.y if attendu != Vector3.INF else 0.0,
			attendu.z if attendu != Vector3.INF else 0.0])


## Véhicule où est le joueur : le nôtre, ou celui où l'on dessine l'autre (−1 : aucun).
func rd_bord(lg: LigneRemontee) -> int:
	var ab: Array = _main.remontees.a_bord
	if not ab.is_empty() and ab[0] == lg:
		return int(ab[1])
	for id in _rc.pairs:
		if String(_rc.pairs[id].get("ligne", "")) == String(lg.name):
			return int(_rc.pairs[id].get("veh", -1))
	return -1


## Relevé sur la grille de temps commun (½ s) : abscisses de tous les véhicules des lignes suivies (en boucle), état
## complet des va-et-vient, abscisse et voie de chaque rame de train.
func _relever() -> void:
	if _rc == null or not _rc.connecte:
		return
	var k: int = int(_rc.maintenant() * 2.0)
	if k == _k_prec:
		return
	_k_prec = k
	var d: Dictionary = {}
	for n in _suivies:
		var lg: LigneRemontee = _main.remontees._ligne_nommee(n)
		if lg == null or not lg.pret or lg._vehicules.is_empty():
			continue
		if lg is Telepherique:
			var t: Telepherique = lg
			d[n] = {"vv": true, "etat": lg.etat, "s": t._s, "phase": t._phase, "sens": t._sens}
		else:
			var ss: Array = []
			for e in lg._vehicules:
				ss.append(snappedf(fposmod(float(e[1]), lg.longueur_boucle), 0.01))
			var nv: Dictionary = {"u": lg.nav["u"], "sens": lg.nav["sens"], "quai": LigneRemontee.FunitelMarche.a_quai(lg),
				"porte": LigneRemontee.FunitelMarche.porte(lg), "pilote": _rc.pilote_de(n), "mode": lg.exploitation().mode,
				"attente": lg._pulse_attente, "tenu": lg.nav.get("tenu", 0.0), "bord": rd_bord(lg)} if lg.navette() else {}
			d[n] = {"vv": false, "etat": lg.etat, "s": ss, "L": lg.longueur_boucle, "esp": lg.espacement,
				"v": lg.vitesse_reelle, "pulse": lg.pulsee(), "f": lg.facteur_temps}
			(d[n] as Dictionary).merge(nv)
	var tr: Node = _trains()
	var rames: Array = []
	for r in (tr.rames if tr != null else []):
		var e2: Dictionary = r["etat"]
		rames.append([String(r["ligne"]["cle"]), float(e2.get("s", -1.0)), bool(e2.get("evite", false)),
			float(r["ligne"]["retard"])])
	d["trains"] = rames
	_releves.append([k, d])
