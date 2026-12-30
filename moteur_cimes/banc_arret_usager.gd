## Bouton d'arrêt d'urgence des usagers (21/12/2026) : un téléski à enrouleurs et un à perches débrayables du domaine, seuls, sans écran.
## Appui → arrêt, une minute, redémarrage tout seul ; nouvel appui → une minute de plus ; pupitre en manuel → la ligne
## attend ; panne en cours → la ligne attend les deux ; réseau : la panne passe aux autres, l'ordre « urgence » de cran
## K_USAGER aussi ; portée du bouton. Code 1 et « ÉCART » par défaut trouvé.
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_arret_usager.gd
extends SceneTree

const Usager: GDScript = preload("res://scripts/arret_usager.gd")
const DT: float = 0.05
var _ecarts: int = 0


func _initialize() -> void:
	# (root n'est dans l'arbre qu'à la première image)
	process_frame.connect(_essais, CONNECT_ONE_SHOT)


func _essais() -> void:
	for f in ["perche_enrouleur", "perche_tbar", "perche_debrayable"]:
		for D in RemonteesDonnees.LIGNES:
			if String(D["famille"]).begins_with(f):
				_essai(D)
				break
	print("BANC_ARRET_USAGER %d écarts" % _ecarts)
	quit(1 if _ecarts > 0 else 0)


func _verif(quoi: String, ok: bool, detail: String = "") -> void:
	print(("[OK] " if ok else "ÉCART ") + quoi + (" : " + detail if detail != "" else ""))
	if not ok:
		_ecarts += 1


## Avance la ligne de t s ; renvoie [t de l'arrêt complet, t de la remise en marche], NAN si rien.
func _avancer(lg: LigneRemontee, t: float) -> Array:
	var r: Array = [NAN, NAN]
	var k: int = 0
	while k * DT < t:
		lg._process(DT)
		k += 1
		if is_nan(r[0]) and lg.vitesse_reelle <= 0.0:
			r[0] = k * DT
		if not is_nan(r[0]) and is_nan(r[1]) and lg.vitesse_reelle > 0.01:
			r[1] = k * DT
	return r


func _essai(D: Dictionary) -> void:
	var lg: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for e in D["profil"]:
		prof.append(Vector2(float(e[0]), float(e[1]) - float(D["profil"][0][1])))
	lg.profil = prof
	lg.pylones = (D["pylones"] as Array).duplicate(true)
	lg.famille = D["famille"]
	lg.constructeur = String(D.get("constructeur", ""))
	lg.voie = float(D["voie"])
	lg.vitesse = float(D["vitesse"])
	lg.espacement = float(D["espacement"])
	lg.sens_droite = bool(D["sens_droite"])
	lg.nom_ligne = String(D["nom"])
	root.add_child(lg)
	lg.construire()
	# (le traitement de la ligne reste actif, sans lui pas de sonnerie de remise en route : LigneRemontee.demarrer ; tout
	# l'essai tient dans une image, le temps n'avance que par _avancer)
	var n: String = "%s (%s)" % [lg.nom_ligne, lg.famille]
	var ex: ExploitationRemontee = lg.exploitation()
	ex.hasard = false
	Meteo.actif = false
	_avancer(lg, 20.0)
	var v0: float = lg.vitesse_reelle
	_verif(n + " en marche avant l'essai", v0 > 0.5, "%.2f m/s" % v0)
	# 1. un appui
	Usager.appuyer(lg)
	_verif(n + " : décélération d'arrêt d'urgence, mode auto gardé", lg.etat == "urgence" and ex.mode == "auto")
	_verif(n + " : départ refusé pendant la minute", ex.refus_depart() != "", ex.refus_depart())
	ex.suivie = true
	var dites: Array = []
	ex.sur_pique = func(e: String) -> void: dites.append(e)
	var r: Array = _avancer(lg, 100.0)
	_verif(n + " : pique au redémarrage", dites == ["STOP_REPRISE"], str(dites))
	_verif(n + " s'arrête", r[0] < 15.0, "%.1f s" % r[0])
	_verif(n + " repart seule à la minute", absf(r[1] - 60.0) < 1.5, "%.1f s" % r[1])
	_verif(n + " retrouve sa vitesse", lg.vitesse_reelle > v0 * 0.95 and ex.pannes.is_empty(), "%.2f m/s" % lg.vitesse_reelle)
	# 2. nouvel appui à 40 s
	Usager.appuyer(lg)
	_avancer(lg, 40.0)
	Usager.appuyer(lg)
	r = _avancer(lg, 100.0)
	_verif(n + " : un nouvel appui relance la minute", absf(r[1] - 60.0) < 1.5, "%.1f s après le second" % r[1])
	# 3. appui pendant la sonnerie de remise en route
	Usager.appuyer(lg)
	_avancer(lg, 57.0)
	var sonne: bool = lg.sonnerie_t >= 0.0
	Usager.appuyer(lg)
	r = _avancer(lg, 100.0)
	_verif(n + " : appui pendant la sonnerie", sonne and absf(r[1] - 60.0) < 1.5, "%.1f s" % r[1])
	# 4. panne en cours, plus longue : la ligne attend sa fin
	ex.declencher("coupure_reseau")
	_avancer(lg, 5.0)
	Usager.appuyer(lg)
	r = _avancer(lg, 50.0)
	_verif(n + " : panne en cours, pas de départ avant la minute (secours pris à 20 s)", is_nan(r[1]))
	r = _avancer(lg, 200.0)
	_verif(n + " : repart une fois les deux réglées", not is_nan(r[1]) and lg.etat == "marche")
	# 5. les autres joueurs reçoivent la panne
	var ex2: ExploitationRemontee = ExploitationRemontee.new(lg)
	Usager.appuyer(lg)
	ex2.recevoir_pannes(ex.pannes_reseau())
	_verif(n + " : la panne passe aux autres joueurs", ex2.pannes.any(func(p: Dictionary) -> bool: return p["id"] == "arret_usager"))
	_avancer(lg, 100.0)
	# 6. pupitre en manuel : la ligne attend l'exploitant
	ex.commande("cran", 2)
	Usager.appuyer(lg)
	_verif(n + " : le pupitre ne démarre pas pendant la minute", _avancer(lg, 10.0).size() == 2 and ex.commande("demarrer") != "")
	r = _avancer(lg, 100.0)
	_verif(n + " : en manuel, elle ne repart pas seule", is_nan(r[1]) and lg.etat == "urgence")
	_verif(n + " : réarmée et démarrée au pupitre", ex.commande("rearmer") == "" and ex.commande("demarrer") == "" and not is_nan(_avancer(lg, 20.0)[1] if lg.vitesse_reelle <= 0.0 else 0.0))
	ex.commande("mode", "auto")
	_avancer(lg, 60.0)
	_piques(lg, n)
	# 7. portée
	var rm: RemonteesDomaine = RemonteesDomaine.new()
	rm.lignes = [[lg]]
	var S: PackedVector3Array = lg.panneaux[3]
	_verif(n + " : un seul bouton, en haut", S.size() == 1 and -S[0].z > lg.longueur_h() * 0.8, str(S))
	for q in S:
		_verif(n + " : bouton à portée jusqu'à 3,5 m, pas à 5 m", Usager.a_portee(rm, lg.to_global(q + Vector3(0, 0, 1.0))) == lg
				and Usager.a_portee(rm, lg.to_global(q + Vector3(0, 0, 3.5))) == lg
				and Usager.a_portee(rm, lg.to_global(q + Vector3(0, 0, 5.0))) == null)
	rm.free()
	lg.free()


## Chaque situation donne sa pique, tirée de sa liste, jamais deux fois de suite la même.
func _piques(lg: LigneRemontee, n: String) -> void:
	var ex: ExploitationRemontee = lg.exploitation()
	var dites: Array = []
	ex.sur_pique = func(e: String) -> void: dites.append(e)
	var bouton: Vector3 = lg.to_global(lg.panneaux[3][0])
	# [situation, instant (s), skieurs sur la ligne, ligne en marche, skieur à terre, pique attendue]
	var t0: float = 1000.0
	ex.appuis.clear()
	ex.n_appuis = 0
	for e in [["skieurs sur la ligne", 0.0, 0.5, true, false, "STOP_SKIEURS"], ["nouvel appui", 20.0, 0.5, false, false, "STOP_ENCORE"],
			["abus à la chaîne", 40.0, 0.5, false, false, "STOP_CHAINE"], ["appui justifié", 60.0, 0.5, false, true, "STOP_JUSTE"],
			["sans danger, ligne vide", 1000.0, 0.0, true, false, "STOP_ABUS"], ["ligne déjà arrêtée", 2000.0, 0.5, false, false, "STOP_DEJA"]]:
		ex.pannes.clear()
		lg._occ = [e[2], 0.0]
		lg.etat = "marche" if e[3] else "arret"
		Usager.regler_temps_banc(t0 + float(e[1]))
		dites.clear()
		Usager.appuyer(lg, [[bouton + Vector3(3, 0, 4)]] if e[4] else [[bouton + Vector3(40, 0, 0)]])
		_verif(n + " : pique, " + String(e[0]), dites == [e[5]], str(dites))
	Usager.regler_temps_banc(-1.0)
	dites.clear()
	ex.pannes.clear()
	ex._pique_a_l_arret = ""
	ex.commande("urgence", "usager_distant")
	_avancer(lg, 10.0)                   # (la pique attend l'arrêt complet, 1,4 à 2 s)
	_verif(n + " : appui d'un autre joueur, pique de ceux qui attendent", dites == ["PANNE_ARRET_USAGER"], str(dites))
	ex.commande("urgence", "usager_distant")
	_verif(n + " : nouvel appui d'un autre joueur, ceux qui attendent le savent", dites == ["PANNE_ARRET_USAGER", "PANNE_ARRET_USAGER"], str(dites))
	for evt in ["STOP_ABUS", "STOP_ENCORE", "STOP_CHAINE", "STOP_SKIEURS", "STOP_DEJA", "STOP_JUSTE", "STOP_REPRISE", "PANNE_ARRET_USAGER"]:
		var avant: String = ""
		var l: Array = PiquesRemontees._liste(evt, "tk")
		var ok: bool = l.size() >= 4 and l.all(func(x: Array) -> bool: return x.size() == 2 and x[0] != "" and x[1] != "")
		for k in range(15):
			var p: String = PiquesRemontees.pique(evt, lg)
			ok = ok and p != "" and p != avant and l.any(func(x: Array) -> bool: return x[0] == p)
			avant = p
		_verif(n + " : phrases de " + evt + ", deux langues, sans répétition", ok, "%d phrases" % l.size())
