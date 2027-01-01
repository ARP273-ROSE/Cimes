## Orages, réels ou réglés (demande d'utilisateur du 01/01/2027) : éclairs, lueurs, tonnerre et alertes, selon Meteo.orage (0..1).
##   - la cellule dérive au-dessus du domaine ; un tirage toutes les PAS_S secondes de l'heure commune (Meteo.horloge) : les joueurs
##     d'un salon voient les mêmes éclairs au même endroit ;
##   - éclair au sol : tracé brisé et ramifié, du nuage au relief, vu s'il est en deçà de ce que la pluie et le brouillard laissent
##     passer ; sinon, comme les éclairs dans le nuage, une lueur diffuse ;
##   - tonnerre : arrive à la vitesse du son (331 + 0,6 T m/s) — claquement sec de près, roulement sourd de loin (l'air absorbe les
##     aigus), rien au-delà de PORTEE_SON ;
##   - alerte : à moins de D_ALERTE, et la règle des 30 s (moins de 30 s entre l'éclair et le bruit : à moins de 10 km, on s'abrite).
## Lueurs bornées : deux par éclair au plus, jamais plus de trois par seconde, sans écran blanc (personnes photosensibles).
## Fréquence, tailles, niveaux : ESTIMÉS. Le bruit de la pluie est ici aussi.
class_name MeteoOrage
extends Node3D

const PAS_S: float = 4.0
const PART_MAX: float = 0.42            # chance d'un éclair par tirage, au plus fort
const PORTEE_SON: float = 16000.0
const D_ALERTE: float = 10000.0
const MIX: int = 22050

var main: Node = null
var _cran: int = -1
var _lumiere: DirectionalLight3D = null
var _voile: ColorRect = null
var _trait: MeshInstance3D = null
var _mat: StandardMaterial3D = null
var _eclairs: Array = []                 # [instant de chaque lueur, force]
var _force: float = 0.0
var _a_entendre: Array = []              # [instant d'arrivée, distance]
var _sons: Array = []                    # [de près, de loin] : AudioStreamWAV
var _voix: Array = []
var _pluie: AudioStreamPlayer = null
var _t_alerte: float = -1.0e9
var _bruit: PackedByteArray = PackedByteArray()
var _fab: int = 0
var _b1: float = 0.0
var _b2: float = 0.0
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()
var _t_vu: float = -1.0
var _clarte: float = 0.0


func _ready() -> void:
	name = "MeteoOrage"
	_lumiere = DirectionalLight3D.new()
	_lumiere.light_color = Color(0.80, 0.86, 1.0)
	_lumiere.light_energy = 0.0
	_lumiere.shadow_enabled = false
	_lumiere.visible = false
	_lumiere.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_lumiere)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	_voile = ColorRect.new()
	_voile.color = Color(0.86, 0.90, 1.0, 0.0)
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voile.visible = false
	cl.add_child(_voile)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.disable_fog = true
	_trait = MeshInstance3D.new()
	_trait.material_override = _mat
	_trait.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trait.visible = false
	add_child(_trait)
	_pluie = AudioStreamPlayer.new()
	_pluie.volume_db = -60.0
	add_child(_pluie)


func _process(delta: float) -> void:
	if not Meteo.actif:
		return
	_maj_pluie(delta)
	var k: float = Meteo.orage()
	if k > 0.02 and _sons.size() < 2:
		_fabriquer()
	var t: float = Meteo.horloge()
	var c: int = floori(t / PAS_S)
	if c != _cran:
		_cran = c
		if k > 0.02:
			_tirer(c, k, t)
	_jouer_lueurs(t)
	for i in range(_a_entendre.size() - 1, -1, -1):
		if t >= float(_a_entendre[i][0]) or t < float(_a_entendre[i][0]) - 100.0:
			_tonner(float(_a_entendre[i][1]))
			_a_entendre.remove_at(i)


## Un éclair, ou pas, pour ce cran de l'heure commune.
func _tirer(c: int, k: float, t: float) -> void:
	_hasard.seed = hash([c, "orage"])
	if _hasard.randf() > PART_MAX * k:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# la cellule : tourne en 40 min autour du point météo de la station, de 1 à 8 km de lui ; l'éclair tombe à quelques km autour
	var pts: Array = Meteo.cond.get("points", [])
	var centre: Vector2 = Vector2(float(pts[0]["x"]), float(pts[0]["z"])) if not pts.is_empty() else Vector2.ZERO
	var cellule: Vector2 = centre + Vector2.from_angle(TAU * t / 2400.0) * (4500.0 + 3500.0 * sin(TAU * t / 1700.0))
	var p: Vector2 = cellule + Vector2.from_angle(_hasard.randf() * TAU) * 3500.0 * sqrt(_hasard.randf())
	var au_sol: bool = _hasard.randf() < 0.45
	var vue: Vector3 = cam.global_position
	var sol: float = main.relief.hauteur(p.x, p.y) if main != null and main.relief != null and main.relief.pret else 1500.0
	var d: float = Vector3(p.x, sol + 300.0, p.y).distance_to(vue)
	var debut: float = (c + _hasard.randf_range(0.05, 0.6)) * PAS_S
	debut = maxf(debut, t)
	# ce que l'air laisse passer (1 % à la visibilité ; un éclair perce deux fois plus loin qu'un objet, ESTIMÉ)
	var vis: float = Meteo.visibilite()
	var net: float = exp(-2.3 * d / vis)
	_force = clampf(1.0 / (1.0 + pow(d / 3500.0, 2.0)), 0.06, 1.0)
	_clarte = net
	_eclairs = [debut, debut + _hasard.randf_range(0.34, 0.5)] if _hasard.randf() < 0.6 else [debut]
	var vers: Vector3 = (Vector3(p.x, sol + 1500.0, p.y) - vue).normalized()
	_lumiere.look_at_from_position(Vector3.ZERO, -vers if absf(vers.y) < 0.99 else Vector3.DOWN, Vector3.UP if absf(vers.y) < 0.99 else Vector3.RIGHT)
	_trait.mesh = _dessiner(Vector3(p.x, sol, p.y), vue, d) if au_sol and net > 0.03 else null
	var v_son: float = 331.3 + 0.606 * Meteo.temperature_a(vue.y)
	if d < PORTEE_SON:
		_a_entendre.append([debut + d / v_son, d])
	if d < D_ALERTE and t - _t_alerte > 240.0 or t < _t_alerte:
		_t_alerte = t
		_alerter(d, v_son)


func _alerter(d: float, v_son: float) -> void:
	var cs: Variant = main.get("commandes_skieur") if main != null else null
	if cs == null or not (cs as Object).has_method("message"):
		return
	if "--langue=en" in OS.get_cmdline_user_args():
		cs.message("STORM ALERT: lightning %.0f km away (%.0f s before the thunder). Leave ridges and summits, get inside." % [maxf(d / 1000.0, 1.0), d / v_son], 9.0)
	else:
		cs.message("ALERTE ORAGE : éclair à %.0f km (%.0f s avant le tonnerre). Quittez crêtes et sommets, abritez-vous." % [maxf(d / 1000.0, 1.0), d / v_son], 9.0)


## Tracé de l'éclair : du nuage au sol, brisé (déplacement du milieu), trois à cinq branches qui s'éteignent ; deux rubans face à la vue.
func _dessiner(pied: Vector3, vue: Vector3, d: float) -> ArrayMesh:
	var tete: Vector3 = pied + Vector3(_hasard.randf_range(-500.0, 500.0), 1700.0, _hasard.randf_range(-500.0, 500.0))
	var tronc: Array = _briser(tete, pied, 7, 0.26)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l: float = maxf(0.5, d * 0.0010)
	_ruban(st, tronc, vue, l, 1.0, 1.0)
	_ruban(st, tronc, vue, l * 5.0, 0.13, 0.13)
	for b in _hasard.randi_range(3, 5):
		var i: int = _hasard.randi_range(tronc.size() / 8, tronc.size() * 3 / 4)
		var a: Vector3 = tronc[i]
		var fin: Vector3 = a + Vector3(_hasard.randf_range(-1.0, 1.0), _hasard.randf_range(-1.0, -0.35), _hasard.randf_range(-1.0, 1.0)) * _hasard.randf_range(450.0, 1000.0)
		_ruban(st, _briser(a, fin, 5, 0.18), vue, l * 0.6, 0.85, 0.1)
	return st.commit()


func _briser(a: Vector3, b: Vector3, n: int, k: float) -> Array:
	var l: Array = [a, b]
	var e: float = a.distance_to(b) * k
	for q in n:
		var m: Array = []
		for i in l.size() - 1:
			m.append(l[i])
			m.append(((l[i] as Vector3) + (l[i + 1] as Vector3)) * 0.5 + Vector3(_hasard.randf_range(-e, e), _hasard.randf_range(-e, e) * 0.3, _hasard.randf_range(-e, e)) * 0.5)
		m.append(l[l.size() - 1])
		l = m
		e *= 0.55
	return l


func _ruban(st: SurfaceTool, l: Array, vue: Vector3, larg: float, a0: float, a1: float) -> void:
	for i in l.size() - 1:
		var p: Vector3 = l[i]
		var q: Vector3 = l[i + 1]
		var c: Vector3 = (q - p).cross(vue - p).normalized() * larg * 0.5
		var ca: Color = Color(0.85, 0.90, 1.0, lerpf(a0, a1, float(i) / l.size()))
		var cb: Color = Color(0.85, 0.90, 1.0, lerpf(a0, a1, float(i + 1) / l.size()))
		for s in [[p - c, ca], [p + c, ca], [q + c, cb], [p - c, ca], [q + c, cb], [q - c, cb]]:
			st.set_color(s[1])
			st.add_vertex(s[0])


func _jouer_lueurs(t: float) -> void:
	var i_max: float = 0.0
	for e in _eclairs:
		var u: float = t - float(e)
		if u >= 0.0 and u < 0.6:
			i_max = maxf(i_max, minf(u / 0.03, 1.0) * exp(-maxf(u - 0.05, 0.0) / 0.11))
	var vif: bool = i_max > 0.01
	_lumiere.visible = vif
	_trait.visible = vif and _trait.mesh != null
	_voile.visible = vif
	if not vif:
		return
	var dehors: bool = bool(main.get("meteo_dehors")) if main != null else true
	_lumiere.light_energy = 1.6 * _force * i_max
	_mat.albedo_color = Color(1, 1, 1, clampf(_clarte * 4.0, 0.0, 1.0) * sqrt(i_max))
	# lueur diffuse dans la pluie, la neige ou le brouillard : d'autant plus que l'air est chargé
	var diffus: float = 1.0 - clampf(Meteo.visibilite() / 20000.0, 0.0, 0.85)
	_voile.color.a = (0.30 if dehors else 0.08) * sqrt(_force) * diffus * i_max


# --- sons : calculés une fois, par tranches -------------------------------------------------------------------
## De près : claquements secs puis roulement ; de loin : roulement sourd. Bruit filtré, sans enregistrement.
func _fabriquer() -> void:
	var loin: bool = _sons.size() == 1
	var n: int = MIX * (8 if loin else 6)
	if _fab == 0:
		_bruit.resize(n * 2)
		_b1 = 0.0
		_b2 = 0.0
	var fin: int = mini(_fab + 5000, n)
	for i in range(_fab, fin):
		var t: float = float(i) / MIX
		var b: float = randf() * 2.0 - 1.0
		_b1 += (b - _b1) * (0.035 if loin else 0.09)
		_b2 += (_b1 - _b2) * (0.05 if loin else 0.25)
		var env: float = exp(-t / 2.4) * (0.55 + 0.45 * sin(t * 5.1 + 1.7 * sin(t * 2.3))) * smoothstep(0.0, 0.5 if loin else 0.02, t)
		var x: float = _b2 * env * (9.0 if loin else 5.0)
		if not loin:
			for q in [[0.0, 1.0, 0.05], [0.11, 0.7, 0.07], [0.27, 0.45, 0.12]]:
				if t >= float(q[0]):
					x += b * float(q[1]) * 0.55 * exp(-(t - float(q[0])) / float(q[2]))
		x *= 1.0 - smoothstep(float(n) / MIX - 1.0, float(n) / MIX, t)
		_bruit.encode_s16(i * 2, clampi(int(x * 24000.0), -32000, 32000))
	_fab = fin
	if _fab >= n:
		var w: AudioStreamWAV = AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = MIX
		w.data = _bruit
		_sons.append(w)
		_bruit = PackedByteArray()
		_fab = 0


func _tonner(d: float) -> void:
	if _sons.size() < 2:
		return
	for i in range(_voix.size() - 1, -1, -1):
		if not (_voix[i] as AudioStreamPlayer).playing:
			(_voix[i] as AudioStreamPlayer).queue_free()
			_voix.remove_at(i)
	if _voix.size() >= 5:
		return
	var dedans: float = 0.0 if main == null or bool(main.get("meteo_dehors")) else -9.0
	var pres: float = 1.0 - smoothstep(900.0, 3500.0, d)
	for v in [[_sons[0], pres], [_sons[1], 1.0]]:
		if float(v[1]) < 0.03:
			continue
		var a: AudioStreamPlayer = AudioStreamPlayer.new()
		a.stream = v[0]
		a.pitch_scale = randf_range(0.82, 1.08)
		a.volume_db = clampf(-20.0 * log(maxf(d, 500.0) / 900.0) / log(10.0), -34.0, 2.0) + linear_to_db(float(v[1])) + dedans
		add_child(a)
		a.play()
		_voix.append(a)


## Bruit de la pluie (et du grésil) : un souffle, plus sourd à l'abri.
func _maj_pluie(delta: float) -> void:
	var k: float = clampf(Meteo.pluie() / 20.0 + Meteo.gresil() * 0.6, 0.0, 1.0)
	if k <= 0.005 and not _pluie.playing:
		return
	if _pluie.stream == null:
		var o: PackedByteArray = PackedByteArray()
		var n: int = 16384
		o.resize(n * 2)
		var l: float = 0.0
		var grain: float = 0.0
		for i in n:
			var b: float = randf() * 2.0 - 1.0
			l += (b - l) * 0.45
			grain = grain * 0.9 + (randf_range(-1.0, 1.0) if randf() < 0.004 else 0.0)
			var x: float = (b - l) * 0.35 + grain * 0.4
			# (raccord de la boucle)
			o.encode_s16(i * 2, clampi(int(x * 12000.0 * minf(1.0, 0.5 + 0.5 * minf(i, n - i) / 400.0)), -32000, 32000))
		var w: AudioStreamWAV = AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = MIX
		w.data = o
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
		_pluie.stream = w
	if k > 0.005 and not _pluie.playing:
		_pluie.play()
	var dehors: bool = main == null or bool(main.get("meteo_dehors"))
	var vise: float = linear_to_db(maxf(sqrt(k) * (0.5 if dehors else 0.16), 0.0005))
	_pluie.volume_db = move_toward(_pluie.volume_db, vise, 30.0 * delta)
	_pluie.pitch_scale = 1.0 if dehors else 0.6
	if k <= 0.005 and _pluie.volume_db < -55.0:
		_pluie.stop()
