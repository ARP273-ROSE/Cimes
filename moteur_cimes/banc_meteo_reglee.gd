## Contrôle de la météo (sans réseau) : points choisis, bulletin lu (cumuls ramenés à l'heure), pluie en bas et neige en haut, profil local,
## réglages transmis en un nombre et bornés. Sort 1 au premier défaut.
extends SceneTree
var _fautes: int = 0


func _dire(ok: bool, t: String) -> void:
	_fautes += int(not ok)
	print("MR %s %s" % ["OK" if ok else "ECHEC", t])


func _initialize() -> void:
	Meteo._init_une_fois()
	Meteo.vent_force = []
	var pts: Array = Meteo.points()
	_dire(pts.size() >= 3 and pts.size() <= Meteo.N_POINTS, "%d points" % pts.size())
	var bas: int = 0
	var haut: int = 0
	for k in pts.size():
		bas = k if pts[k][2] < pts[bas][2] else bas
		haut = k if pts[k][2] > pts[haut][2] else haut
	# bulletin d'essai : 6 °C au plus bas, −6,5 °C par km, 2 mm en 15 min partout, orage au plus haut
	var j: Array = []
	for k in pts.size():
		j.append({"elevation": pts[k][2], "current": {"time": "2027-01-02T10:00", "interval": 900, "temperature_2m": 6.0 - 0.0065 * (pts[k][2] - pts[bas][2]),
			"precipitation": 2.0, "snowfall": 0.0, "weather_code": 95 if k == haut else 63, "cloud_cover": 100, "wind_speed_10m": 5.0 + k, "wind_gusts_10m": 12.0 + k,
			"wind_direction_10m": 270, "relative_humidity_2m": 95, "visibility": 4000}})
	_dire(Meteo.lire(JSON.parse_string(JSON.stringify(j))), "bulletin lu")
	Meteo.prendre("reelle")
	_dire(absf(Meteo._a_altitude("precip", pts[bas][2]) - 8.0) < 0.01, "2 mm en 15 min = %.2f mm/h" % Meteo._a_altitude("precip", pts[bas][2]))
	_dire(absf(Meteo.temperature_a(pts[bas][2]) - 6.0) < 1.0, "température du bas %.1f" % Meteo.temperature_a(pts[bas][2]))
	_dire(Meteo._a_altitude("neige", pts[bas][2]) < 0.1, "pluie en bas")
	_dire(Meteo._a_altitude("neige", pts[bas][2] + 1300.0) > 7.0, "neige 1 300 m plus haut")
	_dire(not Meteo.lire([{"current": {}}]) and not Meteo.lire("x") and not Meteo.lire([]), "bulletins abîmés refusés")
	# mesures : fichier d'essai (une bonne ligne, une périmée, une abîmée), à la place d'une station posée sur le premier point
	var csv: String = "Station/Location;Date;tre200s0;rre150z0;ure200s0;dkl010z0;fu3010z0;fu3010z1\nGOR;202701020420;-11.00;-;89.80;153.00;36.00;72.00\nZER;202701010420;-4;0;90;10;1;2\nJUN;202701020420;abc;;;;;\n"
	var me: Dictionary = MeteoMesures.lire(csv, MeteoMesures.STATIONS, Time.get_unix_time_from_datetime_string("2027-01-02T04:30:00"))
	_dire(me.size() == 1 and absf(me["GOR"]["vent"] - 10.0) < 0.01 and not me["GOR"].has("precip"), "mesures lues : %s" % [me])
	_dire(MeteoMesures.lire("n'importe quoi", MeteoMesures.STATIONS, 0.0).is_empty(), "fichier de mesures abîmé refusé")
	print("MR stations proches : %s" % [MeteoMesures.proches(pts).map(func(x: Array) -> String: return x[0])])
	# réglages : aller et retour par le nombre du réseau, bornes
	for essai in 200:
		for n in Meteo.BORNES:
			Meteo.regler(n, randf_range(Meteo.BORNES[n][0] - 5.0, Meteo.BORNES[n][1] + 5.0))
		var av: Dictionary = Meteo.reglage.duplicate()
		var c: float = float(JSON.parse_string(JSON.stringify([Meteo.code_monde()]))[0])
		Meteo.prendre("beau")
		for n in Meteo.reglage:
			Meteo.reglage[n] = Meteo.BORNES[n][0]
		Meteo.prendre_code(c)
		if Meteo.mode != "reglee" or av != Meteo.reglage:
			_dire(false, "réglages perdus en route : %s → %s" % [av, Meteo.reglage])
			break
	for x in [NAN, INF, -5.0, 1.0e18, 8.9e15]:
		Meteo.prendre_code(x)
	var dans: bool = true
	for n in Meteo.BORNES:
		dans = dans and Meteo.reglage[n] >= Meteo.BORNES[n][0] and Meteo.reglage[n] <= Meteo.BORNES[n][1]
	_dire(dans, "réglages bornés, codes abîmés sans effet")
	print("MR FIN %d défaut(s)" % _fautes)
	quit(int(_fautes > 0))
