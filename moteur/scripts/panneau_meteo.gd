## Météo réglée à la main (demande d'utilisateur du 01/01/2027) : une ligne par grandeur, glissière et valeur en clair. Chaque geste
## s'applique aussitôt (Meteo.regler), s'enregistre, et se transmet au salon. Affiché sous le choix de la météo (PanneauHeure).
class_name PanneauMeteo
extends GridContainer

const _LIGNES: Array = [["temp", "Température", "Temperature"], ["vent", "Vent moyen", "Mean wind"], ["rafales", "Rafales", "Gusts"],
	["dir", "Vient du", "Wind from"], ["nuages", "Nuages", "Clouds"], ["nature", "Il tombe", "Falling"], ["intensite", "Intensité", "Intensity"],
	["vis", "Visibilité", "Visibility"], ["orage", "Orage", "Storm"]]
const _ROSE: Array = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
const _ROSE_EN: Array = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
var _gl: Dictionary = {}
var _val: Dictionary = {}
var _fr: bool = OS.get_locale().to_lower().begins_with("fr")
var _t: float = 0.0


func _init() -> void:
	name = "PanneauMeteo"
	columns = 6
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 4)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for l in _LIGNES:
		var nom: String = l[0]
		var e: Label = PanneauHeure.etiquette(l[1] if _fr else l[2], 15)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(e)
		var s: HSlider = HSlider.new()
		s.min_value = Meteo.BORNES[nom][0]
		s.max_value = Meteo.BORNES[nom][1]
		s.step = Meteo.BORNES[nom][2]
		s.custom_minimum_size = Vector2(190, 36)
		s.focus_mode = Control.FOCUS_NONE
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(v: float) -> void:
			Meteo.regler(nom, v)
			relire())
		add_child(s)
		_gl[nom] = s
		var v2: Label = PanneauHeure.etiquette("", 15)
		v2.custom_minimum_size.x = 104
		v2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_child(v2)
		_val[nom] = v2
	relire()


func _process(delta: float) -> void:
	visible = Meteo.mode == "reglee"
	_t += delta
	if visible and _t > 0.5:          # (réglages venus du salon)
		_t = 0.0
		relire()


func relire() -> void:
	for nom in _gl:
		var v: float = float(Meteo.reglage[nom])
		(_gl[nom] as HSlider).set_value_no_signal(v)
		(_val[nom] as Label).text = _texte(nom, v)


func _texte(nom: String, v: float) -> String:
	match nom:
		"temp":
			return "%+d °C" % int(v)
		"vent", "rafales":
			return "%d km/h" % roundi(v * 3.6)
		"dir":
			return "%s (%d°)" % [(_ROSE if _fr else _ROSE_EN)[posmod(roundi(v / 45.0), 8)], int(v)]
		"nuages":
			return "%d %%" % int(v)
		"nature":
			return (["selon le froid", "neige", "pluie", "grésil"] if _fr else ["by temperature", "snow", "rain", "hail"])[int(v)]
		"intensite":
			return ("rien" if _fr else "none") if v <= 0.0 else "%d mm/h" % int(v)
		"vis":
			var m: int = Meteo.VISIBILITES[int(v)]
			return "%d m" % m if m < 1000 else ("%.1f km" % (m / 1000.0) if m < 2000 else "%d km" % (m / 1000))
	return (["aucun", "lointain", "modéré", "fort", "violent"] if _fr else ["none", "distant", "moderate", "strong", "violent"])[int(v)]
