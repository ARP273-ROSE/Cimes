## Mesures de vraies stations météo près du domaine (demande d'utilisateur du 01/01/2027 : « si tu peux récup les valeurs mesurées à des
## pts particuliers ») : réseau automatique de MétéoSuisse, toutes les 10 min, données libres avec mention de la source (« Source :
## MétéoSuisse »), sans compte ni clé ; accord de l'utilisateur pour ce second serveur le 02/01/2027. Un seul fichier pour tout le pays :
## rien du joueur n'y est envoyé, et rien n'est demandé si aucune station n'est à moins de PORTEE m d'un point du domaine.
class_name MeteoMesures
extends RefCounted

const SERVICE: String = "https://data.geo.admin.ch/ch.meteoschweiz.messwerte-aktuell/VQHA80.csv"
const PORTEE: float = 6000.0
const AGE_MAX: float = 2700.0            # s : au-delà, la mesure est écartée
const POIDS: float = 3.0                 # face à un point du modèle au même endroit (ESTIMÉ)
## Sigle, latitude, longitude, altitude (m).
const STATIONS: Array = [
	["ABO", 46.4917, 7.5607, 1321], ["AEG", 47.1336, 8.6082, 724], ["AIG", 46.3266, 6.9245, 381], ["ALT", 46.8871, 8.6219, 438], ["AND", 46.6101, 9.4320, 987],
	["ANT", 46.6309, 8.5806, 1435], ["ARH", 47.4836, 9.5669, 398], ["ARO", 46.7927, 9.6790, 1878], ["ATT", 46.0991, 7.2687, 2734], ["BAN", 46.9778, 7.5287, 942],
	["BAS", 47.5411, 7.5835, 316], ["BEH", 46.4092, 10.0196, 2260], ["BER", 46.9907, 7.4641, 553], ["BEZ", 47.5573, 8.2333, 326], ["BIA", 46.3361, 8.9782, 278],
	["BIE", 46.5249, 6.3424, 684], ["BIN", 46.3677, 8.1923, 1479], ["BIV", 46.4625, 9.6686, 1856], ["BIZ", 47.5088, 9.2668, 507], ["BLA", 46.4223, 7.8259, 1548],
	["BOL", 46.6235, 7.3842, 820], ["BOU", 46.3934, 6.8570, 374], ["BRL", 46.9838, 6.6103, 1050], ["BRZ", 46.7407, 8.0609, 567], ["BUF", 46.6484, 10.2672, 1971],
	["BUS", 47.3844, 8.0795, 387], ["CDF", 47.0829, 6.7923, 1017], ["CDM", 46.3915, 7.0982, 1412], ["CEV", 46.3205, 8.6032, 417], ["CGI", 46.4011, 6.2277, 458],
	["CHA", 47.1318, 7.0544, 1594], ["CHB", 46.6701, 6.3124, 1045], ["CHD", 46.4798, 7.1397, 1028], ["CHM", 47.0492, 6.9788, 1136], ["CHU", 46.8706, 9.5308, 556],
	["CHZ", 47.1883, 8.4646, 443], ["CIM", 46.2005, 8.7917, 1661], ["CMA", 46.8423, 9.1800, 2468], ["COM", 46.4595, 8.9355, 575], ["COV", 46.4180, 9.8213, 3294],
	["COY", 47.1808, 7.0907, 695], ["CRM", 47.0476, 7.0591, 430], ["DAV", 46.8130, 9.8436, 1594], ["DEM", 47.3517, 7.3496, 439], ["DIA", 46.3267, 7.2038, 2964],
	["DIS", 46.7066, 8.8535, 1197], ["DOL", 46.4248, 6.0995, 1670], ["EBK", 47.2734, 9.1085, 623], ["EGH", 46.4265, 8.0927, 2892], ["EGO", 47.1794, 8.0048, 522],
	["EIN", 47.1330, 8.7566, 911], ["ELM", 46.9237, 9.1753, 958], ["ENG", 46.8216, 8.4105, 1036], ["EVI", 46.1830, 7.0267, 482], ["EVO", 46.1122, 7.5086, 1825],
	["FAH", 47.4238, 6.9412, 596], ["FLU", 46.8894, 8.0203, 940], ["FRE", 46.8406, 6.5764, 1205], ["FRU", 46.5990, 7.6575, 756], ["GEN", 45.9276, 9.0179, 1600],
	["GES", 46.9961, 8.5234, 521], ["GIH", 46.8494, 8.1902, 471], ["GLA", 47.0346, 9.0670, 517], ["GOE", 47.3631, 7.9737, 380], ["GOR", 45.9836, 7.7859, 3129],
	["GOS", 46.6927, 8.5954, 950], ["GRA", 46.7714, 7.1137, 651], ["GRC", 46.1953, 7.8368, 1605], ["GRE", 47.1791, 7.4151, 428], ["GRH", 46.5717, 8.3333, 1980],
	["GRO", 46.2551, 9.1638, 324], ["GSB", 45.8691, 7.1707, 2472], ["GUE", 46.6525, 8.6155, 2286], ["GUT", 47.6017, 9.2794, 440], ["GVE", 46.2475, 6.1277, 411],
	["HAI", 47.6512, 9.0239, 719], ["HLL", 47.6973, 8.4705, 419], ["HOE", 47.3709, 8.9416, 1133], ["ILZ", 46.7750, 9.2154, 698], ["INT", 46.6720, 7.8704, 578],
	["JUN", 46.5476, 7.9854, 3571], ["KLO", 47.4796, 8.5360, 426], ["KOP", 47.1189, 7.6055, 485], ["LAC", 47.1792, 8.8587, 468], ["LAE", 47.4819, 8.3972, 845],
	["LAG", 46.9396, 7.8064, 744], ["LAT", 46.6273, 9.7537, 1408], ["LEI", 47.5974, 8.1882, 341], ["LUG", 46.0042, 8.9603, 273], ["LUZ", 47.0364, 8.3010, 454],
	["MAG", 46.1600, 8.9337, 203], ["MAH", 46.7370, 6.5680, 435], ["MAR", 46.1189, 7.0166, 990], ["MAS", 46.6565, 7.0697, 715], ["MER", 46.7322, 8.1692, 589],
	["MLS", 46.5462, 7.0178, 1974], ["MOA", 47.2438, 8.2328, 453], ["MOB", 46.0710, 7.2253, 839], ["MOE", 47.5722, 7.8779, 343], ["MTE", 46.1479, 7.6240, 1580],
	["MTR", 46.4101, 8.9247, 2171], ["MUB", 46.9733, 7.2782, 480], ["MVE", 46.2988, 7.4608, 1423], ["NAP", 47.0047, 7.9401, 1404], ["NAS", 46.8172, 10.2614, 2380],
	["NEU", 47.0001, 6.9533, 485], ["OBR", 47.3766, 9.6127, 409], ["ORO", 46.5723, 6.8582, 828], ["OTL", 46.1723, 8.7875, 367], ["PAY", 46.8116, 6.9425, 490],
	["PFA", 47.3768, 8.7549, 537], ["PIL", 46.9789, 8.2523, 2105], ["PIO", 46.5148, 8.6880, 990], ["PLF", 46.7477, 7.2663, 1042], ["PMA", 46.5772, 9.5295, 2668],
	["PRE", 46.4837, 6.4430, 425], ["PSI", 47.5365, 8.2269, 334], ["PUY", 46.5123, 6.6675, 456], ["QUI", 47.1287, 9.2160, 419], ["RAG", 47.0166, 9.5026, 497],
	["REH", 47.4277, 8.5180, 444], ["ROB", 46.3472, 10.0630, 1078], ["ROE", 46.4431, 8.5134, 1898], ["RUE", 47.4346, 7.8794, 611], ["SAE", 47.2494, 9.3435, 2501],
	["SAG", 47.0811, 8.6370, 790], ["SAM", 46.5262, 9.8795, 1709], ["SBE", 46.4635, 9.1847, 1639], ["SBO", 45.8434, 8.9324, 351], ["SCM", 47.2249, 8.9403, 408],
	["SCU", 46.7933, 10.2833, 1304], ["SHA", 47.6898, 8.6201, 438], ["SIA", 46.4323, 9.7623, 1804], ["SIM", 46.1968, 8.0563, 1465], ["SIO", 46.2186, 7.3302, 482],
	["SMA", 47.3810, 8.5672, 604], ["SMM", 46.6023, 10.4263, 1386], ["SPF", 46.9470, 8.0124, 744], ["SRS", 46.9755, 9.6681, 626], ["STC", 47.5718, 7.6871, 493],
	["STG", 47.4255, 9.3985, 776], ["STK", 47.6686, 8.9814, 397], ["TAE", 47.4799, 8.9049, 539], ["THU", 46.7499, 7.5852, 570], ["TIT", 46.7706, 8.4260, 3045],
	["UEB", 47.3514, 8.4902, 854], ["ULR", 46.5049, 8.3082, 1346], ["VAB", 46.7550, 9.5544, 1568], ["VAD", 47.1275, 9.5176, 457], ["VEV", 46.4712, 6.8151, 405],
	["VIO", 46.3530, 9.6278, 1089], ["VIS", 46.3029, 7.8430, 639], ["VIT", 46.6218, 6.7101, 859], ["VLS", 46.6278, 9.1887, 1242], ["WAE", 47.2210, 8.6777, 485],
	["WFJ", 46.8333, 9.8064, 2691], ["WYN", 47.2550, 7.7875, 422], ["ZER", 46.0293, 7.7524, 1638],
]


## Stations utiles au domaine : celles qui sont près d'un de ses points ([latitude, longitude, altitude]).
static func proches(points: Array) -> Array:
	var out: Array = []
	for s in STATIONS:
		for p in points:
			var dx: float = (float(s[2]) - float(p[1])) * 111320.0 * cos(deg_to_rad(float(p[0])))
			var dz: float = (float(s[1]) - float(p[0])) * 111320.0
			if dx * dx + dz * dz < PORTEE * PORTEE:
				out.append(s)
				break
	return out


## Lit le fichier : sigle → {temp, hr, vent, rafales, dir, precip}, seulement ce qui est mesuré, plausible et récent (`unix` : maintenant).
static func lire(texte: String, utiles: Array, unix: float) -> Dictionary:
	var lignes: PackedStringArray = texte.split("\n", false)
	if lignes.size() < 2:
		return {}
	var col: Dictionary = {}
	var tete: PackedStringArray = lignes[0].strip_edges().split(";")
	for i in tete.size():
		col[tete[i]] = i
	var sigles: Array = utiles.map(func(s: Array) -> String: return s[0])
	var out: Dictionary = {}
	for k in range(1, mini(lignes.size(), 400)):
		var c: PackedStringArray = lignes[k].strip_edges().split(";")
		if c.size() < 2 or not c[0] in sigles or c[1].length() != 12 or not c[1].is_valid_int():
			continue
		var d: String = c[1]
		var t: float = Time.get_unix_time_from_datetime_string("%s-%s-%sT%s:%s:00" % [d.substr(0, 4), d.substr(4, 2), d.substr(6, 2), d.substr(8, 2), d.substr(10, 2)])
		if absf(unix - t) > AGE_MAX:
			continue
		var m: Dictionary = {}
		# (vent et rafales en km/h ; pluie ou neige fondue en mm sur 10 min)
		for e in [["temp", "tre200s0", -60.0, 50.0, 1.0], ["hr", "ure200s0", 1.0, 100.0, 1.0], ["vent", "fu3010z0", 0.0, 300.0, 1.0 / 3.6],
				["rafales", "fu3010z1", 0.0, 400.0, 1.0 / 3.6], ["dir", "dkl010z0", 0.0, 360.0, 1.0], ["precip", "rre150z0", 0.0, 60.0, 6.0]]:
			var i2: int = int(col.get(e[1], -1))
			if i2 >= 0 and i2 < c.size() and c[i2].is_valid_float():
				var v: float = c[i2].to_float()
				if v >= float(e[2]) and v <= float(e[3]):
					m[e[0]] = v * float(e[4])
		if m.has("temp"):
			out[c[0]] = m
	return out
