## Météo selon l'altitude et piques du temps : la température suit le gradient depuis l'altitude du relevé, le ressenti
## baisse avec l'air qui passe, et chaque pique du temps ne porte que des valeurs connues, dans les deux langues.
##   godot --headless --path moteur -s res://cimes/banc_meteo.gd
extends SceneTree

var _ok: bool = true


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ÉCHEC]", nom, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	DonneesStation.table("LIEU")
	DonneesStation._tables["LIEU"] = {"meteo_altitude": 2000.0}
	Meteo.choisir("beau")
	var t0: float = float(Meteo.cond["temp"])
	_verif("à l'altitude du relevé, la température du relevé", is_equal_approx(Meteo.temperature_a(2000.0), t0))
	_verif("beau temps : 6,5 °C de moins par kilomètre", is_equal_approx(Meteo.temperature_a(3000.0), t0 - 6.5),
			"%.2f" % Meteo.temperature_a(3000.0))
	_verif("plus chaud en bas", is_equal_approx(Meteo.temperature_a(1000.0), t0 + 6.5))
	_verif("altitude inconnue : température du relevé", is_equal_approx(Meteo.temperature_a(NAN), t0))
	_verif("écart d'altitude borné", is_equal_approx(Meteo.temperature_a(1.0e9), t0 - 19.5))
	Meteo.choisir("neige")
	_verif("neige : 5,5 °C de moins par kilomètre", is_equal_approx(Meteo.temperature_a(3000.0), float(Meteo.cond["temp"]) - 5.5))
	_verif("le bandeau donne la température de la vue", Meteo.bandeau().contains("%+.0f C" % Meteo.temperature_a(3400.0)) == false)
	Meteo.altitude_vue = 3400.0
	_verif("bandeau à 3 400 m", Meteo.bandeau().contains("%+.0f C" % Meteo.temperature_a(3400.0)), Meteo.bandeau())
	_verif("sans air, le ressenti est la température", is_equal_approx(Meteo.ressenti(-10.0, 0.0), -10.0))
	# (table de l'indice de refroidissement éolien : −10 °C et 30 km/h → −20 °C)
	_verif("ressenti à −10 °C et 30 km/h : −20 °C", absf(Meteo.ressenti(-10.0, 30.0 / 3.6) + 19.5) < 0.6, "%.1f" % Meteo.ressenti(-10.0, 30.0 / 3.6))
	_verif("plus d'air, plus froid", Meteo.ressenti(-10.0, 25.0) < Meteo.ressenti(-10.0, 5.0))
	_verif("au-dessus de 10 °C : pas de ressenti", is_equal_approx(Meteo.ressenti(15.0, 20.0), 15.0))
	# (depuis la 0.2.43, chaque altitude reçoit une moyenne des relevés pesée par leur proximité : à peu près, non plus au plus juste)
	# relevés à trois altitudes (bas, milieu, sommet), inversion en vallée ; valeurs d'un vrai relevé du 25/12/2026
	var rep: Array = []
	for r in [[2000.0, 8.4, 2.0, 5.0, 350.0, 10.0], [3883.0, -7.5, 17.0, 38.7, 10.0, 100.0], [1000.0, 3.0, 0.5, 2.0, 270.0, 0.0]]:
		rep.append({"elevation": r[0], "current": {"time": "2026-12-25T10:30", "temperature_2m": r[1], "wind_speed_10m": r[2],
			"wind_gusts_10m": r[3], "wind_direction_10m": r[4], "cloud_cover": r[5], "visibility": 30000.0}})
	_verif("trois relevés lus", Meteo.lire(rep))
	Meteo.choisir("reelle")
	_verif("sommet : la température relevée", is_equal_approx(Meteo.temperature_a(3883.0), -7.5), "%.1f" % Meteo.temperature_a(3883.0))
	_verif("inversion : plus froid en bas qu'au milieu", Meteo.temperature_a(1000.0) < Meteo.temperature_a(2000.0))
	_verif("rafales du sommet au sommet, de la vallée en vallée", absf(Meteo.a_altitude("rafales", 3883.0) - 38.7) < 1.0 \
		and absf(Meteo.a_altitude("rafales", 1000.0) - 2.0) < 1.0, "%.2f et %.2f" % [Meteo.a_altitude("rafales", 3883.0), Meteo.a_altitude("rafales", 1000.0)])
	_verif("entre deux relevés, à proportion", Meteo.a_altitude("vent", 1500.0) > 0.5 and Meteo.a_altitude("vent", 1500.0) < 2.0, "%.2f" % Meteo.a_altitude("vent", 1500.0))
	_verif("direction par le plus court (350° vers 10°)", absf(angle_difference(deg_to_rad(Meteo.a_altitude("dir", 2941.5)), 0.0)) < deg_to_rad(10.0), "%.1f" % Meteo.a_altitude("dir", 2941.5))
	_verif("au-delà du sommet : le gradient", Meteo.temperature_a(4383.0) < -7.5 - 2.0)
	_verif("réponse à un seul point : comprise", Meteo.lire(rep[0]))
	_verif("réponse illisible : refusée", not Meteo.lire([{"x": 1}]) and not Meteo.lire(null) and not Meteo.lire([]))
	Meteo.choisir("beau")
	_verif("grand beau : le vent est le même partout", is_equal_approx(Meteo.a_altitude("vent", 1000.0), Meteo.a_altitude("vent", 3883.0)))
	var piques: Dictionary = load("res://scripts/piques_meteo.gd").BONUS
	var mauvaises: Array = []
	var total: int = 0
	var motif: RegEx = RegEx.create_from_string("[{}]")
	for cle in piques:
		for paire in piques[cle]:
			total += 1
			for texte in paire:
				var rempli: String = load("res://scripts/main.gd").texte_meteo(String(texte), -7.4, -15.6, 12.3, 2687.0)
				if motif.search(rempli) != null or String(texte).length() < 20 or (paire as Array).size() != 2:
					mauvaises.append(texte)
		if PiquesSkieurs.pique(cle).is_empty():
			mauvaises.append(cle)
	_verif("piques du temps : %d, valeurs toutes remplies" % total, mauvaises.is_empty() and total >= 60, str(mauvaises).left(200))
	_verif("valeurs écrites", load("res://scripts/main.gd").texte_meteo("{t} {r} {v} {a}", -7.4, -15.6, 12.3, 2687.0) == "-7 -16 44 2687")
	print("BANC_METEO " + ("OK" if _ok else "ÉCHEC"))
	quit(0 if _ok else 1)
