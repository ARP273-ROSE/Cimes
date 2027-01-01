## Banc de la dameuse pilotée à plusieurs, sur un vrai relais (16/12/2026) : deux joueurs sans affichage, dans un salon
## de test à part (station « banc-dameuse » : il n'apparaît dans la liste d'aucune vraie station).
## Relais LOCAL par défaut (outils/banc_dameuse_reseau.sh lance reseau/relais/relais.py sur 127.0.0.1) : une adresse
## qui n'est pas locale (127.0.0.1, localhost) est refusée sans --relais-public — jamais le relais public par défaut.
##   A crée le salon (écrit son code dans DOSSIER/code.txt), monte dans la dameuse garée la plus proche du départ,
##     roule 8 s, s'arrête, reste au poste 30 s, descend, quitte.
##   B rejoint (--code=…), se poste à 20 m de la même place : il voit la dameuse de A (sa place garée cachée chez
##     lui), la voit bouger, puis, à côté d'elle, y monte PASSAGER (22/12/2026 : place à côté du conducteur, sans les
##     commandes) ; A le voit assis dans SA cabine ; quand A descend, B prend le poste (elle n'est plus dessinée comme
##     pilotée par A).
## Chacun écrit DOSSIER/A.json ou B.json ; tous deux quittent le relais à la fin (ou meurent du délai : la connexion
## tombe avec eux). Lancé par outils/banc_dameuse_reseau.sh :
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_dameuse_reseau.gd -- --role=A|B --url=ws://127.0.0.1:PORT
##   --sortie=DOSSIER [--code=…] [--relais-public (avec --url=wss://… : relais public, choix explicite)]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _role: String = "A"
var _url: String = ""
var _public: bool = false
var _sortie: String = "/tmp/banc_dameuse_reseau"
var _code: String = ""
var _rc: ReseauClient = null
var _pil: DameusePilote = null
var _phase: String = "charge"
var _t: float = 0.0
var _t_total: float = 0.0
var _k: int = -1
var _ok: bool = true
var _verifs: Array = []
var _p_vu: Vector3 = Vector3.INF
var _vu_bouger: float = 0.0
var _id_a: int = -1
var _p_place: Vector3 = Vector3.ZERO
var _passager_vu: bool = false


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
		elif a == "--relais-public":
			_public = true
	ReseauClient.station_jeu = "banc-dameuse"
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	var l: String = "%s %s %s%s" % ["[OK]  " if cond else "[ECHEC]", _role, label, (" — " + detail) if detail != "" else ""]
	print(l)
	_verifs.append(l)
	_ok = _ok and cond


func _ecrire(nom: String, contenu: String) -> void:
	DirAccess.make_dir_recursive_absolute(_sortie)
	var f := FileAccess.open(_sortie.path_join(nom), FileAccess.WRITE)
	if f != null:
		f.store_string(contenu)
		f.close()


## Adresse du relais admise pour le banc : locale (127.0.0.1, localhost) ; une autre seulement avec --relais-public.
static func url_admise(u: String, public: bool) -> bool:
	if u == "":
		return false
	var h: String = u.get_slice("://", 1).get_slice("/", 0).get_slice(":", 0)
	return h in ["127.0.0.1", "localhost"] or public


func _fin() -> void:
	if _rc != null:
		_rc.quitter()
	_ecrire("%s.json" % _role, JSON.stringify({"ok": _ok, "verifs": _verifs}))
	print("BANC_DAMEUSE_RESEAU %s %s" % [_role, "OK" if _ok else "ECHEC"])
	FinBanc.quitter(self, _main, 0 if _ok else 1)


## Place garée la plus proche du départ (la même chez A et B : même station, même départ).
func _place_proche() -> int:
	var c0: Vector3 = _main.skieur.global_position
	var kb: int = -1
	for k in range(_pil.n_places()):
		if kb < 0 or _pil.place(k).distance_to(c0) < _pil.place(kb).distance_to(c0):
			kb = k
	return kb


func _garee(k: int) -> Dictionary:
	for g in (_main.dameuses as Dameuses).garees:
		if int(g.get("garee", -1)) == k:
			return g
	return {}


func _tick() -> void:
	_f += 1
	var dt: float = 1.0 / 60.0
	_t_total += dt
	_t += dt
	if _t_total > 900.0:
		_verif("délai", false, _phase)
		_fin()
		return
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	match _phase:
		"charge":
			HeureJeu.regler(2026, 2, 15, 11, 0, 1.0, false)
			_main.basculer_skieur()
			_phase = "remontees"
			_t = 0.0
		"remontees":
			if _main.remontees == null or not _main.remontees.pret or not _main.mode_skieur or _t < 2.0:
				return
			_pil = _main.dameuse_pilote
			if _pil == null or _pil.n_places() == 0:
				if _t > 60.0:
					_verif("places de dameuses garées", false)
					_fin()
				return
			_k = _place_proche()
			_p_place = _pil.place(_k)
			# A à côté de la cabine (après la pose de la garée), B à 20 m, en spectateur
			_main.skieur.global_position = _p_place + Vector3(0.0, 1.0, 12.0 if _role == "A" else 20.0)
			_phase = "garee"
			_t = 0.0
		"garee":
			if _t < 2.5:
				return
			var g: Dictionary = _garee(_k)
			if g.is_empty():
				if _t > 30.0:
					_verif("dameuse garée posée", false, "place %d" % _k)
					_fin()
				return
			if _role == "A":
				var gr: Node3D = g["noeud"]
				var pg: Vector3 = gr.global_transform * Vector3(-3.6, 0.0, -1.0)
				pg.y = relief.hauteur_sol(pg.x, pg.z) + 0.05
				_main.skieur.global_position = pg
			if not url_admise(_url, _public):
				_verif("relais du banc", false, "« %s » : relais local seulement (--url=ws://127.0.0.1:PORT, lancé par outils/banc_dameuse_reseau.sh) ; un relais public exige --relais-public" % _url)
				_fin()
				return
			_rc = _main.reseau_client()
			_rc.url = _url
			_rc.nom = "Banc dameuse " + _role
			if _role == "A":
				_rc.creer()
			else:
				_rc.rejoindre(_code)
			_phase = "salon"
			_t = 0.0
		"salon":
			if _rc.statut.begins_with("Refusé") or (_t > 60.0 and not _rc.connecte) or _t > 600.0:
				_verif("entrée dans le salon de test", false, _rc.statut)
				_fin()
				return
			if not _rc.connecte:
				return
			if _role == "A" and _rc.code != "":
				_ecrire("code.txt", _rc.code)
			if _rc.pairs.is_empty():
				return
			_verif("salon de test « %s » : l'autre joueur est là" % ReseauClient.station_jeu, true, "%d pair(s)" % _rc.pairs.size())
			_id_a = int(_rc.pairs.keys()[0])
			_phase = "a_monte" if _role == "A" else "b_guette"
			_t = 0.0
		# --- A : pilote ---
		"a_monte":
			if _t < 3.0:
				return
			_main.agir()
			_verif("monté au poste de la dameuse garée", _pil.a_bord, "place %d" % _k)
			_pil.commande_banc = Vector2(0.0, 0.6)
			_phase = "a_roule"
			_t = 0.0
		"a_roule":
			if _t < 8.0:
				return
			_pil.commande_banc = Vector2(0.0, 0.0)
			var d: float = (_pil.e["noeud"] as Node3D).global_position.distance_to(_p_place)
			_verif("elle a roulé", d > 15.0, "%.1f m de sa place" % d)
			_verif("carte : flèche dans le sens de la dameuse", absf(angle_difference(CartePistes.cap_dameuse,
				DameusePilote._yaw_de((_pil.e["noeud"] as Node3D).global_transform))) < 0.1)
			# treuil : l'ancrage que le jeu trouve, sinon un ancrage posé à 60 m devant
			_pil.basculer_treuil()
			if not bool(_pil.e["treuil"]):
				_pil.e["ancre"] = (_pil.e["noeud"] as Node3D).global_transform * Vector3(0.0, 1.25, -60.0)
				_pil.e["treuil"] = true
				_pil.e["t_cable"] = 0.0
			_phase = "a_attend"
			_t = 0.0
		"a_attend":
			# au poste, à l'arrêt, le temps que B monte passager (ou qu'il parte)
			var pr: Dictionary = _pil.places_prises(_rc.mon_id)
			if not _passager_vu and not pr.is_empty() and _t < 100.0:
				_t = 100.0                              # (une seconde : le dessin suit le dernier état avec le retard du réseau)
			if not _passager_vu and _t > 101.0:
				_passager_vu = true
				if pr.is_empty():
					_verif("A voit B passager, assis dans sa cabine", false, "place vide")
					_t = 25.0
					return
				var idb: int = int(pr.values()[0])
				var eb: Dictionary = _rc.etat_pair(idb, _rc.maintenant() - _rc.delai(idb))
				var lb: Vector3 = (_pil.e["noeud"] as Node3D).global_transform.affine_inverse() * (eb.get("p", Vector3.INF) as Vector3)
				_verif("A voit B passager, assis dans sa cabine", int(eb.get("po", -1)) == 2 and absf(lb.x) < 1.2
					and absf(lb.y - DameusePilote.pieds_passager(0).y) < 0.3, "B à (%.2f, %.2f, %.2f) dans la dameuse" % [lb.x, lb.y, lb.z])
				_t = 25.0
			if (_t < 30.0 or (_t >= 100.0 and not _passager_vu)) and not _rc.pairs.is_empty():
				return
			if not _passager_vu:
				_verif("A voit B passager, assis dans sa cabine", false)
			_main.agir()
			_verif("descendu", not _pil.a_bord)
			_phase = "a_fin"
			_t = 0.0
		"a_fin":
			# B a pris le poste puis est descendu : sa dameuse reste chez A, à l'arrêt, treuil tendu ; A la reprend
			var dl: Dictionary = _pil._distantes.get(_id_a, {})
			if _t < 45.0 and (dl.is_empty() or not bool(dl.get("laissee", false))):
				return
			_verif("B descendu : sa dameuse reste chez A", not dl.is_empty() and bool(dl.get("laissee", false)))
			if dl.is_empty():
				_fin()
				return
			_verif("treuil de la dameuse laissée vu chez A", bool(dl.get("treuil", false)))
			var ga: Vector3 = (dl["noeud"] as Node3D).global_transform * Vector3(-3.6, 0.0, -1.0)
			ga.y = relief.hauteur_sol(ga.x, ga.z) + 0.05
			_main.skieur.global_position = ga
			_main.skieur.velocity = Vector3.ZERO
			_phase = "a_reprend"
			_t = 0.0
		"a_reprend":
			if _t < 1.0:
				return
			if not _pil.a_bord:
				_main.agir()
				_verif("A reprend la dameuse laissée par B", _pil.a_bord and not _pil._distantes.has(_id_a))
			if _t < 5.0:
				return
			_verif("une seule dameuse (pas de double chez A)", _pil.a_bord and _pil._distantes.is_empty())
			_fin()
		# --- B : spectateur ---
		"b_guette":
			var dd: Dictionary = _pil._distantes.get(_id_a, {})
			if dd.is_empty():
				if _t > 40.0:
					_verif("la dameuse pilotée par A est dessinée chez B", false)
					_fin()
				return
			var p: Vector3 = (dd["noeud"] as Node3D).global_position
			if _p_vu == Vector3.INF:
				_p_vu = p
				_verif("la dameuse pilotée par A est dessinée chez B", true, "à %.1f m de la place %d" % [
					Vector2(p.x - _p_place.x, p.z - _p_place.z).length(), _k])
				var g0: Dictionary = _garee(_k)
				_verif("sa place garée est vide chez B (pas de double)", g0.is_empty() or not (g0["noeud"] as Node3D).visible)
				_t = 0.0
				return
			_vu_bouger = maxf(_vu_bouger, Vector2(p.x - _p_vu.x, p.z - _p_vu.z).length())
			if _t < 12.0:
				return
			_verif("B la voit bouger", _vu_bouger > 10.0, "%.1f m parcourus vus de B" % _vu_bouger)
			_verif("B voit son treuil tendu", bool(dd.get("treuil", false)) and (dd["ancre_mi"] as Node3D).visible
				and not (dd.get("pts", PackedVector3Array()) as PackedVector3Array).is_empty())
			# à côté de sa cabine : un seul pilote à la fois
			var sk: SkieurJoueur = _main.skieur
			var pc: Vector3 = (dd["noeud"] as Node3D).global_transform * Vector3(-3.6, 0.0, -1.0)
			pc.y = relief.hauteur_sol(pc.x, pc.z) + 0.05
			sk.global_position = pc
			sk.velocity = Vector3.ZERO
			_phase = "b_essaie"
			_t = 0.0
		"b_essaie":
			if _t < 1.0:
				return
			var pres: String = _pil.pilote_distant_pres(((_pil._distantes.values()[0] as Dictionary)["noeud"] as Node3D).global_position)
			_verif("B à côté : pilotée par « %s »" % pres, pres != "")
			_main.agir()                               # le geste du joueur (E) : place passager
			_verif("E à côté : B passager, sans les commandes", _pil.passager and not _pil.a_bord and _main.skieur.embarque)
			_phase = "b_depart"
			_t = 0.0
		"b_depart":
			# A descend : elle n'est plus pilotée
			if not _pil._distantes.has(_id_a) or _rc.pairs.is_empty():
				_verif("A descendu : plus dessinée comme pilotée chez B", true)
				_verif("A descendu : B, seul passager, prend le poste sans descendre", _pil.a_bord and not _pil.passager)
				if not _pil.a_bord:
					_fin()
					return
				_phase = "b_pose"
				_t = 0.0
				return
			if _t > 60.0:
				_verif("A descendu : plus dessinée comme pilotée chez B", false)
				_fin()
		"b_pose":
			# au poste quelques secondes, puis descendu ; A doit continuer de voir la dameuse, puis la reprendre
			if _pil.a_bord and _t > 4.0:
				_main.agir()
				_verif("B descendu à son tour", not _pil.a_bord and not _pil.etat_laissee().is_empty())
				_t = 100.0
			if _t < 100.0:
				return
			var db: Dictionary = _pil._distantes.get(_id_a, {})
			if not db.is_empty() and not bool(db.get("laissee", false)):
				_verif("reprise par A : B la voit conduite par A, sans double", _pil.etat_laissee().is_empty())
				_fin()
			elif _t > 160.0 or _rc.pairs.is_empty():
				_verif("reprise par A : B la voit conduite par A, sans double", false)
				_fin()
