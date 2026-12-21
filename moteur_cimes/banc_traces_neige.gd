## Banc des traces dans la neige fraîche (TracesNeige).
##   sans écran : godot --headless --fixed-fps 60 --path moteur -s cimes/banc_traces_neige.gd -- --mode=normal --station=X
##     loi de tassement, freinage, descente hors piste avec et sans, rien sur le damé, bornes, dameuse, chute de neige
##   à l'écran : … -- --dossier=DOSSIER --mode=normal --station=X [--traces-legeres]   captures, et coût carte et processeur avec et sans
extends SceneTree

## Attente du chargement ; --patience=20 pour une machine sans carte graphique (les contrôles ne changent pas).
var _charge_max_ms: int = 80 * 1000

## Erreurs de script de la séance (tous fils) : une seule fait échouer le banc.
class Guet extends Logger:
	var n: int = 0
	var premiere: String = ""
	var _m: Mutex = Mutex.new()

	func _log_error(fonction: String, fichier: String, ligne: int, code: String, motif: String, _ed: bool, genre: int, _piles: Array[ScriptBacktrace]) -> void:
		if genre != Logger.ERROR_TYPE_SCRIPT and genre != Logger.ERROR_TYPE_SHADER:
			return
		_m.lock()
		n += 1
		if premiere == "":
			premiere = "%s (%s:%d, %s)" % [motif if motif != "" else code, fichier.get_file(), ligne, fonction]
		_m.unlock()


var _guet: Guet = Guet.new()
var _main: Node = null
var _ok: bool = true
var _dossier: String = ""
var _cam: Camera3D = null
var _lieu: Vector3 = Vector3.ZERO
var _aval: Vector2 = Vector2.ZERO
var _dir: Vector3 = Vector3.ZERO
var _vise: Vector3 = Vector3.ZERO


func _initialize() -> void:
	OS.add_logger(_guet)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--patience="):
			_charge_max_ms = 80000 * maxi(1, int(a.trim_prefix("--patience=")))
		if a.begins_with("--dossier="):
			_dossier = a.trim_prefix("--dossier=")
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if _cam != null:
			_cam.make_current())
	_corps()


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print(("[OK]    " if c else "[ECHEC] ") + txt + ((" — " + detail) if detail != "" else ""))
	_ok = _ok and c


func _images(n: int) -> void:
	for i in range(n):
		await process_frame


func _corps() -> void:
	while _main.relief == null or not _main.relief.pret or not _main.mode_skieur or _main.traces_neige == null \
			or _main.domaine == null or not _main.domaine.pret:
		if Time.get_ticks_msec() > _charge_max_ms:
			print("[ECHEC] station chargée en moins de %d s\nBANC_TRACES_NEIGE ECHEC" % (_charge_max_ms / 1000))
			quit(1)
			return
		if _main.relief != null and _main.relief.pret and not _main.mode_skieur:
			_main.basculer_skieur()
		await process_frame
	var tn: TracesNeige = _main.traces_neige
	await _images(3)
	_verif("le domaine est connu des traces, créé avant ou après le skieur", tn.domaine != null)
	Meteo.actif = true
	HeureJeu.regler_texte("2026-02-15T15:00", 1.0, false)
	Meteo.prendre("beau")
	tn.heures_ski = 8.0
	if not _chercher(tn):
		_verif("une pente hors piste près d'une remontée", false)
		_fin()
		return
	print("  lieu : %.0f, %.0f, altitude %.0f" % [_lieu.x, _lieu.z, _lieu.y])
	await _placer(_lieu)
	await _attendre(tn)
	if _dossier == "":
		await _controles(tn)
	else:
		await _vues(tn)
	_fin()


func _fin() -> void:
	_verif("aucune erreur de script", _guet.n == 0, "%d ; %s" % [_guet.n, _guet.premiere])
	print("BANC_TRACES_NEIGE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _placer(p: Vector3) -> void:
	var sk: SkieurJoueur = _main.skieur
	sk.embarque = false
	sk.activer(p + Vector3.UP * 0.2, atan2(-_aval.x, -_aval.y))
	await _images(5)
	if not sk.chausse:
		sk.basculer_ski(true)
	sk.entree = Vector2.ZERO
	sk.chemin.clear()
	_lancer_a(p, 0.0)


func _lancer_a(p: Vector3, v: float) -> void:
	var sk: SkieurJoueur = _main.skieur
	sk.en_vol = false
	sk._carre = 0.0
	sk._cap_ski = atan2(-_aval.x, -_aval.y)
	sk._cap = sk._cap_ski
	sk.global_position = Vector3(p.x, _main.relief.hauteur_sol(p.x, p.z), p.z)
	var n: Vector3 = _main.relief.normale_sol(p.x, p.z)
	var d: Vector3 = Vector3(_aval.x, 0.0, _aval.y)
	sk._v_ski = (d - n * d.dot(n)).normalized() * v
	sk.velocity = sk._v_ski


func _attendre(tn: TracesNeige, max_s: float = 90.0) -> void:
	var t0: int = Time.get_ticks_msec()
	await _images(3)
	while not tn.a_jour and Time.get_ticks_msec() - t0 < max_s * 1000.0:
		await process_frame
	_verif("carte du décor prête", tn.a_jour and tn.tuiles_cuites > 0)
	print("  carte du décor : %d carrés en %.1f s ; tranches sur le fil principal %.0f ms ; mémoire %.1f Mo" % [tn.tuiles_cuites,
		(Time.get_ticks_msec() - t0) / 1000.0, tn.cuisson_us / 1000.0, tn.memoire_octets() / 1048576.0])


## Pente hors piste régulière de 12 à 25°, 150 m, à moins de 160 m d'un axe de remontée, sans arbre sur les 60 premiers mètres.
func _chercher(tn: TracesNeige) -> bool:
	var r: ReliefBuilder = _main.relief
	var mieux: float = INF
	var refus: Dictionary = {"hors bloc": 0, "altitude": 0, "pente": 0, "neige": 0}
	var vus: int = 0
	for D in RemonteesDonnees.LIGNES:
		var ax: PackedVector2Array = RemonteesDomaine.axe_de(D)
		for i in range(ax.size() - 1):
			var tr: Vector2 = (ax[i + 1] - ax[i]).normalized().orthogonal()
			for s in range(80, int(ax[i].distance_to(ax[i + 1])) - 60, 60):
				for l in [-130.0, -80.0, 80.0, 130.0]:
					var q: Vector2 = ax[i].move_toward(ax[i + 1], float(s)) + tr * float(l)
					vus += 1
					if not r.dans_le_bloc(q.x, q.y, 400.0):
						refus["hors bloc"] += 1
						continue
					var y: float = r.hauteur_sol(q.x, q.y)
					if y < ReliefDonnees.LIMITE_NEIGE.y + 60.0:
						refus["altitude"] += 1
						continue
					var n: Vector3 = r.normale_sol(q.x, q.y, 15.0)
					if n.y > 0.975 or n.y < 0.91:
						refus["pente"] += 1
						continue
					var d: Vector2 = Vector2(n.x, n.z).normalized()
					var pire: float = 0.0
					for j in range(0, 10):
						var p: Vector2 = q + d * 15.0 * j
						var pv: Vector3 = Vector3(p.x, r.hauteur_sol(p.x, p.y), p.y)
						if tn.neige_meuble(pv) < 0.05:
							refus["neige"] += 1
							pire = INF
							break
						var n2: Vector3 = r.normale_sol(p.x, p.y, 8.0)
						pire = maxf(pire, n2.angle_to(n))
						if pire > mieux:
							break
					if pire < mieux:
						mieux = pire
						_lieu = Vector3(q.x, y, q.y)
						_aval = d
	print("  recherche : %d lignes, %d lieux vus, refus %s" % [RemonteesDonnees.LIGNES.size(), vus, refus])
	print("  pente régulière à %.0f° près" % rad_to_deg(mieux))
	return mieux < 0.35


# --- sans écran ------------------------------------------------------------------------------------------------------------

## Descente libre de `duree` s depuis _lieu, droit dans la pente ; rend [distance, vitesse finale, enfoncement moyen].
func _descente(duree: float, virages: bool = false) -> Array:
	var sk: SkieurJoueur = _main.skieur
	var tn: TracesNeige = _main.traces_neige
	_lancer_a(_lieu, 3.0)
	var z: float = 0.0
	var n: int = 0
	var t: float = 0.0
	while t < duree:
		sk.entree = Vector2(0.7 * signf(sin(TAU * t / 5.0)), 0.0) if virages else Vector2.ZERO
		sk.pilote_expert = false
		await process_frame
		t += 1.0 / 60.0
		z += tn.enfonce
		n += 1
	return [sk.global_position.distance_to(_lieu), sk.velocity.length(), z / n]


func _controles(tn: TracesNeige) -> void:
	var sk: SkieurJoueur = _main.skieur
	# la loi : travail = intégrale de la pression
	var h: float = 0.25
	var z: float = TracesNeige.enfoncement_skis(h, 1.0, 0.0)
	var som: float = 0.0
	for i in range(2000):
		var f: float = (i + 0.5) / 2000.0 * z / h
		som += TracesNeige.P0 * pow(f / (1.0 - f), 2.0) * z / 2000.0
	_verif("le travail de tassement est l'intégrale de la pression", absf(som - TracesNeige.travail(z, h)) < 0.01 * som, "%.1f et %.1f J/m²" % [som, TracesNeige.travail(z, h)])
	print("  neige meuble 25 cm : skis %.1f cm à l'arrêt, %.1f cm à 15 m/s, %.1f cm à 2 g ; à pied %.1f cm ; freinage %.2f m/s² (glisse %.2f)" % [
		z * 100.0, TracesNeige.enfoncement_skis(h, 1.0, 15.0) * 100.0, TracesNeige.enfoncement_skis(h, 2.0, 0.0) * 100.0,
		TracesNeige.enfoncement_pied(h) * 100.0, TracesNeige.freinage(z, h), SkieurJoueur.MU_NEIGE * SkieurJoueur.G])
	var croit: bool = true
	for k in range(1, 40):
		croit = croit and TracesNeige.freinage(k * 0.005, 0.25) > TracesNeige.freinage((k - 1) * 0.005, 0.25)
	_verif("plus la trace est profonde, plus la neige freine", croit)
	# descente droite avec la neige fraîche, puis sans
	var a: Array = await _descente(9.0)
	TracesNeige.actif = false
	await _images(2)
	var b: Array = await _descente(9.0)
	TracesNeige.actif = true
	print("  9 s droit dans la pente depuis 3 m/s : %.0f m et %.1f m/s avec la neige fraîche (%.1f cm), %.0f m et %.1f m/s sans" % [a[0], a[1], a[2] * 100.0, b[0], b[1]])
	_verif("hors piste : la neige fraîche freine, de moins de 15 %", a[1] < b[1] and a[1] > b[1] * 0.85)
	# (secousse d'un passage piste ↔ hors piste : au plus le freinage)
	await _descente(6.0, true)
	_verif("la trace existe derrière le skieur", tn.n_sections() > 20, "%d sections" % tn.n_sections())
	# bornes : 3 km de sections
	var u0: int = Time.get_ticks_usec()
	var q: Vector2 = Vector2(_lieu.x, _lieu.z)
	for i in range(5000):
		q += _aval.rotated(sin(i * 0.02) * 1.5) * 0.61
		if q.distance_to(Vector2(_lieu.x, _lieu.z)) > 250.0:
			q = Vector2(_lieu.x, _lieu.z)
		tn._avancer("essai", Vector3(q.x, _lieu.y, q.y), Vector3.ZERO, 0.24, 0.1, 0.0, 0.0, false, 0.0)
	print("  une section de trace : %.0f µs" % [(Time.get_ticks_usec() - u0) / 5000.0])
	_verif("longueur bornée", tn._blocs.size() <= tn._blocs_max, "%d maillages, %d sections, %.1f Mo en tout" % [tn._blocs.size(), tn.n_sections(), tn.memoire_octets() / 1048576.0])
	# piste damée : aucune trace, aucun freinage
	var piste: Vector3 = Vector3.INF
	for ax in _main.domaine._axes:
		for p in ax:
			if piste == Vector3.INF and _main.relief.dans_le_bloc(p.x, p.y, 300.0) and _main.relief.normale_sol(p.x, p.y).y < 0.985:
				piste = Vector3(p.x, _main.relief.hauteur_sol(p.x, p.y), p.y)
	_verif("piste damée : ni neige meuble ni freinage", tn.neige_meuble(piste) == 0.0)
	var n0: int = tn.n_sections()
	var lieu0: Vector3 = _lieu
	_lancer_a(piste, 6.0)
	var dec: float = 0.0
	for i in range(40):
		await process_frame
		if _main.domaine.hors_piste(sk.global_position):
			break
		dec = maxf(dec, TracesNeige.deceleration)
	_verif("piste damée : le skieur glisse comme avant", dec == 0.0)
	_verif("piste damée : aucune section posée", tn.n_sections() == n0)
	if not RemonteesDonnees.LIGNES.is_empty() and _main.relief.couloirs != null and not _main.relief.couloirs.couloirs.is_empty():
		var pt: Vector2 = _main.relief.couloirs.couloirs[0]["pts"][1]
		_verif("trace d'un téléski : ni neige meuble ni trace", tn.neige_meuble(Vector3(pt.x, _main.relief.hauteur_sol(pt.x, pt.y), pt.y)) == 0.0)
	_verif("ouvrage au-dessus du sol : rien", tn.neige_meuble(lieu0 + Vector3.UP * 0.8) == 0.0)
	# dameuse
	await _placer(lieu0)
	await _attendre(tn)
	await _descente(2.0)
	var dedans: Vector2 = Vector2.INF
	for i in range(4000):
		var c: Vector2 = Vector2(lieu0.x + (i % 80) - 40, lieu0.z + i / 80 - 25)
		if tn.dans_couloir(c.x, c.y):
			dedans = c
			break
	_verif("le décor a des couloirs près d'ici", dedans != Vector2.INF)
	var part: int = 0
	for i in range(10000):
		if tn.dans_couloir(lieu0.x + (i % 100) - 50, lieu0.z + i / 100 - 50):
			part += 1
	print("  part de la pente déjà skiée à 15 h : %.0f %%" % (part / 100.0))
	if dedans != Vector2.INF:
		tn.damer(dedans)
		_verif("la dameuse efface le couloir", not tn.dans_couloir(dedans.x, dedans.y))
	# jour de neige
	Meteo.prendre("neige")
	await _images(3)
	_verif("jour de neige : tout est vierge", tn.prof_decor == 0.0 and tn.n_sections() == 0 and tn.neige_meuble(Vector3(_lieu.x, _main.relief.hauteur_sol(_lieu.x, _lieu.z), _lieu.z)) > 0.3)
	await _descente(3.0)
	# (les sections d'avant ; le skieur, qui glisse encore, en pose de nouvelles)
	var avant: Array = []
	for b2 in tn._blocs:
		avant.append_array(b2[1])
	var n1: int = avant.size()
	HeureJeu.avancer(1800.0)
	await _images(60)
	var reste: int = avant.filter(func(x: Array) -> bool: return float(x[5]) > tn.tombee).size()
	_verif("la neige et le vent comblent la trace", n1 > 0 and reste == 0, "%d sections, %d encore visibles après 30 min de jeu" % [n1, reste])
	Meteo.prendre("beau")
	await _images(5)
	_verif("après la chute, les couloirs reviennent avec les passages", tn.taux() < 0.05, "%.0f %% au retour du beau" % (tn.taux() * 100.0))
	# coût du fil principal, en skiant
	Prof.actif = true
	var us: PackedFloat32Array = PackedFloat32Array()
	tn.heures_ski = 8.0
	await _placer(lieu0)
	_lancer_a(lieu0, 8.0)
	for i in range(900):
		if i % 300 == 0:
			_lancer_a(lieu0, 8.0)
		await process_frame
		us.append(float(Prof.image.get("traces_neige", 0)))
		Prof.image.clear()
	Prof.actif = false
	us.sort()
	var moy: float = 0.0
	for x in us:
		moy += x
	print("  fil principal (%s) : %.0f µs en moyenne, %.0f au 99e centile, %.0f au plus" % ["pleine" if tn.complet else "allégée", moy / us.size(), us[int(us.size() * 0.99)], us[us.size() - 1]])
	_verif("fil principal sous 0,5 ms en moyenne", moy / us.size() < 500.0)


# --- à l'écran ---------------------------------------------------------------------------------------------------------------

func _photo(nom: String) -> void:
	await _images(12)
	get_root().get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("CAPTURE " + nom)


func _sol(q: Vector2, h: float) -> Vector3:
	return Vector3(q.x, _main.relief.hauteur_sol(q.x, q.y) + h, q.y)


func _voir(o: Vector3, v: Vector3) -> void:
	_cam.look_at_from_position(o, v)


func _temps(heure: String, jour_blanc: bool) -> void:
	HeureJeu.regler_texte("2026-02-15T" + heure, 1.0, false)
	Meteo.prendre("beau")
	if jour_blanc:
		Meteo.cond = {"temp": -5.0, "vent": 3.0, "rafales": 5.0, "dir": 300.0, "nuages": 0.95, "neige": 0.0, "visibilite": 2500.0, "code": 3, "source": "jour blanc"}


func _mesure(tn: TracesNeige, nom: String) -> void:
	var vp: RID = get_root().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var r: Array = [[], []]
	# (avec, sans, avec, sans… : la même vue, la dérive de la machine se partage)
	for tour in range(6):
		var avec: bool = tour % 2 == 0
		for m in _main.relief._mats_hiver:
			m.set_shader_parameter("tn_etat", tn._etat_pose if avec else Vector4(0, 0, 1, 0))
		for b in tn._blocs:
			b[0].visible = avec
		await _images(12)
		for i in range(50):
			await process_frame
			r[0 if avec else 1].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	for l in r:
		l.sort()
	print("  COUT carte %s : %.3f ms avec, %.3f sans, écart %.3f ms (médianes, %s, %s)" % [nom, r[0][r[0].size() / 2], r[1][r[1].size() / 2],
		r[0][r[0].size() / 2] - r[1][r[1].size() / 2], "pleine" if tn.complet else "allégée", RenderingServer.get_video_adapter_name()])
	for m in _main.relief._mats_hiver:
		m.set_shader_parameter("tn_etat", tn._etat_pose)
	for b in tn._blocs:
		b[0].visible = true


func _vues(tn: TracesNeige) -> void:
	DirAccess.make_dir_recursive_absolute(_dossier)
	for c in get_root().find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.far = 60000.0
	_cam.fov = 60.0
	get_root().add_child(_cam)
	var o: Vector2 = Vector2(_lieu.x, _lieu.z)
	var tr: Vector2 = _aval.orthogonal()
	var bas: Vector2 = o + _aval * 75.0
	# comme la photo : du bas de la pente, à hauteur d'homme, vers le haut et en biais
	for t in [["blanc", "13:00", true], ["rasant", "16:50", false], ["midi", "12:00", false]]:
		_temps(t[1], t[2])
		await _images(20)
		_voir(_sol(bas, 1.8), _sol(bas - _aval * 30.0 + tr * 16.0, 0.5))
		await _photo("pente_" + t[0])
		_voir(_sol(o + _aval * 130.0 + tr * 40.0, 30.0), _sol(o + _aval * 10.0, 0.0))
		await _photo("loin_" + t[0])
	for m in _main.relief._mats_hiver:
		m.set_shader_parameter("tn_etat", Vector4(0, 0, 1, 0))
	await _photo("loin_sans")
	await _mesure(tn, "pente proche")
	# trace du skieur : descente en virages, puis dérapage
	_temps("11:00", false)
	tn.heures_ski = 0.6
	await _images(5)
	await _attendre(tn)
	await _descente(7.0, true)
	var sk: SkieurJoueur = _main.skieur
	var fin: Vector3 = sk.global_position
	var arr: Vector2 = Vector2(fin.x, fin.z)
	var fr: Vector2 = Vector2(sk.velocity.x, sk.velocity.z).normalized()
	_cam.current = true
	for t in [["midi", "11:00", false], ["blanc", "13:00", true], ["rasant", "16:50", false]]:
		_temps(t[1], t[2])
		sk.entree = Vector2(0.0, -1.0)
		await _images(20)
		var pos: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
		_voir(_sol(pos + fr * 3.0 + fr.orthogonal() * 1.5, 1.9), _sol(pos - fr * 9.0, 0.0))
		await _photo("trace_" + t[0])
	_voir(_sol(arr + _aval * 25.0, 18.0), _sol(arr - _aval * 30.0, 0.0))
	await _photo("trace_loin")
	_voir(_sol(arr - fr * 6.0 + fr.orthogonal() * 0.9, 1.1), _sol(arr - fr * 9.0, 0.0))
	await _photo("trace_pres")
	await _mesure(tn, "trace du skieur")
	# à pied
	sk.basculer_ski(true)
	await _images(5)
	print("  à pied : %s" % str(not sk.chausse))
	var p0: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	for i in range(260):
		sk.entree = Vector2(0.0, 1.0)
		await process_frame
	sk.entree = Vector2.ZERO
	var p1: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var pd: Vector2 = (p1 - p0).normalized()
	_voir(_sol(p1 - pd * 1.0 + pd.orthogonal() * 1.5, 1.7), _sol(p1 - pd * 4.0, 0.0))
	await _photo("pas")
	# bord de piste, la plus proche
	var bord: Vector2 = Vector2.INF
	var d_b: float = 400.0
	for ax in _main.domaine._axes:
		for i in range(ax.size() - 1):
			if (ax[i] as Vector2).distance_to(o) < d_b and _main.relief.normale_sol(ax[i].x, ax[i].y).y < 0.98:
				d_b = (ax[i] as Vector2).distance_to(o)
				bord = ax[i]
				tr = (ax[i + 1] - ax[i]).normalized()
	if bord != Vector2.INF:
		var y0: float = _main.relief.hauteur_sol(bord.x, bord.y)
		if _main.relief.hauteur_sol(bord.x + tr.x * 20.0, bord.y + tr.y * 20.0) > y0:
			tr = -tr
		await _placer(_sol(bord - tr * 60.0, 0.0))
		tn.heures_ski = 8.0
		await _attendre(tn)
		for t in [["blanc", "13:00", true], ["rasant", "16:30", false]]:
			_temps(t[1], t[2])
			_voir(_sol(bord - tr * 30.0, 9.0), _sol(bord + tr * 15.0 + tr.orthogonal() * 22.0, 0.0))
			await _photo("bord_" + t[0])
	# jour de neige : vierge
	_temps("13:00", false)
	Meteo.prendre("neige")
	await _placer(_lieu)
	await _images(30)
	_voir(_sol(bas, 1.8), _sol(bas - _aval * 30.0 + _aval.orthogonal() * 16.0, 0.5))
	await _photo("pente_neige")
