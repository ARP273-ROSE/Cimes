extends PanelContainer
## Pupitre des trains d'une station (retour d'essai du 13/12/2026 : « faut que tu rajoutes des pupitres pour les trains
## aussi ») : même panneau, mêmes boutons que le poste d'une remontée (PosteRemontee) — vitesse, état, prochain arrêt,
## référence de vitesse, DÉPART, ARRÊT.
##
## Il commande la LIGNE, comme le poste d'une remontée commande son câble : toutes ses rames ralentissent, s'arrêtent et
## repartent ensemble (TrainsDomaine.commander). Une rame seule retenue ne croiserait plus les autres sur les
## évitements de la voie unique. L'horaire prend le retard ; les portes s'ouvrent aux arrêts, et par PORTES quand la
## ligne est arrêtée, hors des tunnels.

var trains: Node = null                  # TrainsDomaine
var ligne: Dictionary = {}               # ligne commandée ({} : aucune)
var skieur: Node3D = null
var _titre: Label
var _sous_titre: Label
var _vitesse: Label
var _jauge: ProgressBar
var _etat: Label
var _consigne: Label
var _arret: Label
var _crans: Array = []
var b_depart: Button
var b_arret: Button
var b_portes: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", PosteRemontee.fond_poste())
	custom_minimum_size = Vector2(430, 0)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	_titre = PosteRemontee._texte(col, 24, Color(1, 1, 1), true)
	_sous_titre = PosteRemontee._texte(col, 16, Color(0.75, 0.82, 0.92), true)
	var l_v: HBoxContainer = HBoxContainer.new()
	col.add_child(l_v)
	_vitesse = PosteRemontee._texte(l_v, 40, Color(0.55, 1.0, 0.65))
	_vitesse.custom_minimum_size = Vector2(190, 0)
	var droite: VBoxContainer = VBoxContainer.new()
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_v.add_child(droite)
	_etat = PosteRemontee._texte(droite, 20, Color(1, 1, 1))
	_consigne = PosteRemontee._texte(droite, 16, Color(0.85, 0.88, 0.95))
	_jauge = ProgressBar.new()
	_jauge.min_value = 0.0
	_jauge.max_value = 1.0
	_jauge.show_percentage = false
	_jauge.custom_minimum_size = Vector2(0, 14)
	col.add_child(_jauge)
	_arret = PosteRemontee._texte(col, 18, Color(1.0, 0.92, 0.55), true)
	var l_c: HBoxContainer = HBoxContainer.new()
	l_c.add_theme_constant_override("separation", 8)
	col.add_child(l_c)
	for k in range(LigneRemontee.CRANS.size()):
		var b: Button = PosteRemontee._bouton(l_c, LigneRemontee.NOMS_CRANS[k], Color(0.20, 0.45, 0.75))
		b.toggle_mode = true
		var kk: int = k
		b.pressed.connect(func() -> void:
			commande("cran", kk))
		_crans.append(b)
	var l_m: HBoxContainer = HBoxContainer.new()
	l_m.add_theme_constant_override("separation", 8)
	col.add_child(l_m)
	b_depart = PosteRemontee._bouton(l_m, "DÉPART", Color(0.15, 0.55, 0.25))
	b_depart.pressed.connect(func() -> void:
		commande("demarrer"))
	b_arret = PosteRemontee._bouton(l_m, "ARRÊT", Color(0.75, 0.50, 0.05))
	b_arret.pressed.connect(func() -> void:
		commande("arreter"))
	b_portes = PosteRemontee._bouton(l_m, "PORTES", Color(0.30, 0.36, 0.56))
	b_portes.pressed.connect(func() -> void:
		commande("portes"))


func commande(nom: String, arg: Variant = null) -> void:
	if trains != null and is_instance_valid(trains) and not ligne.is_empty():
		trains.call("commander", ligne, nom, arg)


## Ce que le pupitre montre : {vitesse (m/s), etat, arret (texte du prochain arrêt), a_bord} — lu aussi par les bancs.
func lecture() -> Dictionary:
	if trains == null or not is_instance_valid(trains) or ligne.is_empty():
		return {}
	var r: Dictionary = trains.call("rame_de", skieur) if skieur != null else {}
	var a_bord: bool = not r.is_empty()
	if not a_bord and skieur != null:
		r = trains.call("rame_proche", ligne, skieur.global_position)
	var e: Dictionary = r.get("etat", {}) if not r.is_empty() else {}
	var v: float = absf(float(e.get("v", 0.0)))
	var regime: float = ligne["regime"]
	var etat: String = "EN MARCHE"
	if not bool(ligne["marche"]):
		etat = "ARRÊT EN COURS" if regime > 0.0 else "ARRÊTÉE"
	elif regime < float(LigneRemontee.CRANS[int(ligne["cran"])]) - 0.001:
		etat = "DÉPART EN COURS"
	if float(e.get("portes", 0.0)) > 0.5:
		etat += " · PORTES OUVERTES" if float(ligne.get("ouv_voie", 0.0)) > 0.0 else " · À QUAI, PORTES OUVERTES"
	var arret: String = ""
	var pa: Dictionary = trains.call("prochain_arret", r) if not r.is_empty() else {}
	if not pa.is_empty():
		var d: float = pa["distance"]
		arret = "%s : %s · %s · %d m d'altitude" % ["Prochain arrêt" if a_bord else "Rame la plus proche, prochain arrêt", pa["nom"],
			("%d m" % roundi(d)) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ","), roundi(float(pa["altitude"]))]
	return {"vitesse": v, "etat": etat, "arret": arret, "a_bord": a_bord,
		"tunnel": not e.is_empty() and bool(trains.call("en_tunnel", ligne, float(e["s"])))}


func _process(_delta: float) -> void:
	if not visible or ligne.is_empty():
		return
	var lu: Dictionary = lecture()
	if lu.is_empty():
		return
	var v_ligne: float = ligne["v_ligne"]
	_titre.text = "Pupitre — %s" % String(ligne["nom"])
	_sous_titre.text = "%s · %d km/h en ligne · %d rames · %d arrêts" % ["Crémaillère" if bool(ligne["cremaillere"]) else "Adhérence",
		roundi(v_ligne * 3.6), int(ligne["n_rames"]), (ligne["stops"] as Array).size()]
	_vitesse.text = "%d km/h" % roundi(float(lu["vitesse"]) * 3.6)
	_jauge.value = float(lu["vitesse"]) / maxf(v_ligne, 0.01)
	_etat.text = lu["etat"]
	_etat.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65) if bool(ligne["marche"]) else Color(1.0, 0.75, 0.25))
	_consigne.text = "Consigne %s (%d km/h)\nRetard sur l'horaire : %d s" % [LigneRemontee.NOMS_CRANS[int(ligne["cran"])],
		roundi(v_ligne * float(LigneRemontee.CRANS[int(ligne["cran"])]) * 3.6), roundi(float(ligne["retard"]))]
	_arret.text = lu["arret"]
	var ouvertes: bool = bool(ligne.get("portes_voie", false))
	b_portes.disabled = not ouvertes and (bool(ligne["marche"]) or float(ligne["regime"]) > 0.0 or bool(lu["tunnel"]))
	b_portes.text = "FERMER LES PORTES" if ouvertes else ("PORTES (tunnel)" if bool(lu["tunnel"]) and not bool(ligne["marche"]) else "OUVRIR LES PORTES")
	for k in range(_crans.size()):
		(_crans[k] as Button).set_pressed_no_signal(k == int(ligne["cran"]))
