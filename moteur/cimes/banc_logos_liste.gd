extends SceneTree
## Modèle de véhicule de chaque ligne d'une station et logos qu'il doit porter (aucune construction, quelques secondes).
##   godot --headless --path moteur -s cimes/banc_logos_liste.gd -- --mode=normal [--station=X.cimes]
const LOGOS: GDScript = preload("res://scripts/logos_remontees.gd")
var _f: int = 0


func _initialize() -> void:
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	var paquet: bool = " ".join(OS.get_cmdline_user_args()).contains("--station=")
	if (paquet and DonneesStation.fichiers == null and _f < 20000) or _f < 5:
		return
	process_frame.disconnect(_attendre)
	for D in RemonteesDonnees.LIGNES:
		var l: LigneRemontee = LigneRemontee.new()
		l.name = String(D["cle"])
		l.famille = String(D["famille"])
		l.prendre_reglages(D)
		l.constructeur = String(D.get("constructeur", ""))
		l.annee = int(str(D.get("annee", "0")))
		var genre: String = "cabine" if l.famille.begins_with("cabine") else "siege"
		var cons: String = l.constructeur.to_lower()
		var fam: String = l.famille
		var mod: String = l._modele_siege()
		var places: int = l.places_tc()
		if fam == "cabine_omega4" and (cons.contains("doppelmayr") or cons.contains("garaventa")) and l.annee >= 2018 and places in [0, 10]:
			mod = "telecabine_omega5"
		if String(l.reglage("caisse", "")) == "annees70":
			mod = VehiculeRemontee.Cabine1974.NOM
		if l.GareTcdModerne.ligne(l):
			mod = l.GareTcdModerne.Cab.cle(places)
		if fam == "cabine_ancienne" and cons.contains("poma") and l.annee > 0 and l.annee < 1980 and places <= 4:
			mod = "telecabine_oeuf"
		if String(l.name) in VehiculeRemontee.OEUF_LIGNES:
			fam = "cabine_ancienne"
			places = 4
			mod = "telecabine_oeuf"
		var q: String = String(D.get("quartier", ""))
		var lo: Array = LOGOS.liste(genre, l.name, q)
		print("LIGNE|%s|%s|%s|%d|%s|%s|%s|%s|%d|%s" % [DonneesStation.id_station, l.name, fam, places, q, l.livree_ligne(), mod, l.constructeur, l.annee,
			" ".join(lo.map(func(p: Array) -> String: return "%s@%s:%s" % p))])
		l.free()
	quit(0)
