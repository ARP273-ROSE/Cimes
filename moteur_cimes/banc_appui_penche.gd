## Appui penché d'une ligne à deux voies (réglages « denivele_voies », « largeurs_voie », « decalages_voies », « sabots_batis » : câbles tendus
## entre deux rochers, une voie plus basse que l'autre). La ligne tourne `--duree` s (170 par défaut : un train au moins passe
## sur chaque voie), le skieur posé sous l'appui. Contrôles : écart de hauteur et de largeur des deux voies à l'appui ; pente du
## câble sans cassure à moins de 30 m ; aucun véhicule qui saute (accélération d'une image à l'autre) ; flèche nulle sur le
## sabot ; avec --edifice et --pieces (complément de la station, pour ses pièces « galets_rouges »), jeu entre le dessus de
## chaque galet et le câble tracteur. Sortie en plus : profil du câble (--profil) et gabarit des véhicules, tranche par tranche,
## autour du tracteur (« dehors » : du côté opposé à l'autre voie).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_appui_penche.gd -- --mode=normal --station=X.cimes \
##       --ligne=CLÉ [--rang=0] [--ecart=M] [--edifice=CLÉ --pieces=FICHIER.json] [--profil[=PAS, 0.25]] [--portee] [--image=PRÉFIXE]
extends SceneTree

var _main: Node = null
var _lg: LigneRemontee = null
var _a: Dictionary = {}
var _f: int = 0
var _t0: int = 0
var _deb: int = 0
var _ok: bool = true
var _d0: float = 0.0
var _da: Dictionary = {true: 0.0, false: 0.0}     # abscisse où chaque brin porte
var _prec: Dictionary = {}                 # véhicule → [position, vitesse]
var _pire: Array = [0.0, ""]
var _passes: Dictionary = {true: 0, false: 0}
var _fl: float = 0.0
var _gab: Dictionary = {}                  # tranche de 0,1 m → [dedans, dehors]
var _sommets: Dictionary = {}
var _cam: Camera3D = null
var _photos: Dictionary = {}
var _vue_depuis: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_a[k[0]] = k[1] if k.size() > 1 else "1"
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _fin() -> void:
	print("BANC_APPUI_PENCHE " + ("OK" if _ok else "ECHEC"))
	_f = -1000000
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _tick() -> void:
	_f += 1
	if _f < 30 or _main.get("relief") == null or not _main.relief.pret:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		for e in _main.remontees.lignes:
			if String(e[0].name) == String(_a.get("ligne", "")):
				_lg = e[0]
		if _lg == null:
			_verif("ligne trouvée", false, String(_a.get("ligne", "")))
			_fin()
			return
		_main.aller_a_remontee(_lg)
		return
	if not bool(_lg.get("pret")):
		if _f > _t0 + 60 * 600:
			_verif("ligne construite", false, "600 s")
			_fin()
		return
	if _deb == 0:
		_deb = _f
		_statique()
	if (_f - _deb) % 60 == 0:
		var w: Vector3 = _lg.global_transform * Vector3(_lg.decalage_axe(_d0), 0.0, -_d0)
		_main.skieur.global_position = Vector3(w.x + 12.0, float(_main.relief.hauteur_sol(w.x + 12.0, w.z)) + 1.0, w.z)
	if _f > _deb + 120:
		_mesurer()
		if _a.has("image"):
			_photographier()
	if _f - _deb > 60 * int(_a.get("duree", "170")):
		_bilan()


## --image=PRÉFIXE (avec carte graphique) : une image par voie, prise du dehors, quand une cabine est sur le sabot.
func _photographier() -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 20000.0
		_cam.fov = 50.0
		get_root().add_child(_cam)
	var m: bool = not _photos.has(true)
	if _photos.size() == 2:
		return
	var c: Vector3 = _lg._point_brin(float(_da[m]), m)
	var dehors: float = _lg._cote(c)
	_cam.global_transform = _lg.global_transform * Transform3D(Basis.IDENTITY, c + Vector3(dehors * 7.5, -1.2, 6.5)).looking_at(c + Vector3(0.0, -0.6, 0.0), Vector3.UP)
	_cam.current = true
	for v in _prec:
		var p: Vector3 = (v as Node3D).position
		if (_lg._cote(p) == signf(_lg._x_brin(true))) == m and absf(-p.z - float(_da[m])) < 0.6 and _f - _vue_depuis > 60:
			get_root().get_texture().get_image().save_png("%s_%s.png" % [String(_a["image"]), "montee" if m else "descente"])
			_photos[m] = true
			_vue_depuis = _f
			return


func _statique() -> void:
	_d0 = float(_lg.pylones[int(_a.get("rang", "0"))]["d"])
	var rang: int = int(_a.get("rang", "0"))
	_da = {true: _lg.d_appui(rang, true), false: _lg.d_appui(rang, false)}
	var g: Vector3 = _lg._point_brin(_da[true], true)
	var r: Vector3 = _lg._point_brin(_da[false], false)
	if g.x > r.x:
		var x: Vector3 = g
		g = r
		r = x
	var est: String = "droite (vers l'amont) à l'est" if (_lg.global_transform.basis.x).x > 0.0 else "droite à l'ouest"
	var voulu: float = float(_a.get("ecart", "0"))
	print("APPUI d = %.2f m ; voie de gauche %.2f m, de droite %.2f m ; %s" % [_d0, _lg.global_position.y + g.y, _lg.global_position.y + r.y, est])
	_verif("écart de hauteur des deux voies", absf(g.y - r.y - voulu) < 0.02, "%.3f m (voulu %.2f), largeur %.3f m, décalage vers l'amont %.3f m" % [g.y - r.y, voulu, r.x - g.x, g.z - r.z])
	for m in [true, false]:
		var pire: float = 0.0
		var ou: float = 0.0
		var pp: float = NAN
		var d: float = _da[m] - 30.0
		while d < float(_da[m]) + 30.0:
			var p: float = atan((_lg.y_cable(d + 0.1, m) - _lg.y_cable(d, m)) / 0.1)
			if not is_nan(pp) and absf(p - pp) > pire:
				pire = absf(p - pp)
				ou = d
			pp = p
			d += 0.1
		_verif("câble sans cassure, brin %s" % ("montant" if m else "descendant"), rad_to_deg(pire) < 1.2, "%.2f° au plus entre deux pas de 10 cm, à %+.1f m de l'appui" % [rad_to_deg(pire), ou - float(_da[m])])
	if _a.has("portee"):
		# (câble au repos, sol sous chaque brin et leur écart, tous les 50 m de la portée d'amont)
		var dp: float = _d0
		while dp < _lg.longueur_h():
			var l: PackedStringArray = PackedStringArray()
			for m in [true, false]:
				var q: Vector3 = _lg.global_transform * _lg._point_brin(dp, m)
				var sol: float = float(_main.relief.hauteur_sol(q.x, q.z))
				l.append("câble %.1f sol %.1f écart %.1f" % [q.y, sol, q.y - sol])
			print("PORTEE d = %.0f : %s" % [dp, " | ".join(l)])
			dp += 50.0
	if _a.has("profil"):
		var pas: float = maxf(float(_a["profil"]) if String(_a["profil"]).contains(".") else 0.25, 0.05)
		for m in [true, false]:
			var t: PackedStringArray = PackedStringArray()
			for k in range(-16, 17):
				var q: Vector3 = _lg.global_transform * _lg._point_brin(float(_da[m]) + k * pas, m)
				t.append("(%.2f, %.3f, %.3f, %.3f)" % [k * pas, q.x, q.y, q.z])
			print("PROFIL %s [%s]" % ["montee" if m else "descente", ", ".join(t)])


func _sommets_de(v: Node3D) -> Array:
	if not _sommets.has(v):
		var l: Array = []
		for n in v.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var pts: PackedVector3Array = PackedVector3Array()
			for s in range(mi.mesh.get_surface_count()):
				pts.append_array(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
			l.append([mi, pts])
		_sommets[v] = l
	return _sommets[v]


func _mesurer() -> void:
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	var sm: float = signf(_lg._x_brin(true))
	for e in _lg._vehicules:
		var v: Node3D = e[0]
		var p: Vector3 = v.position
		var m: bool = _lg._cote(p) == sm
		var dd: float = -p.z - float(_da[m])
		if absf(dd) > 60.0 or String(_lg.zone(float(e[1]))[0]) != "ligne":
			_prec.erase(v)
			continue
		if _prec.has(v):
			var vit: Vector3 = (p - (_prec[v][0] as Vector3)) * 60.0
			if (_prec[v] as Array).size() > 1:
				var dv: float = (vit - (_prec[v][1] as Vector3)).length()
				if dv > float(_pire[0]):
					_pire = [dv, "à %+.1f m de l'appui, brin %s" % [dd, "montant" if m else "descendant"]]
			var avant: float = -(_prec[v][0] as Vector3).z - float(_da[m])
			if avant * dd <= 0.0:
				_passes[m] += 1
			_prec[v] = [p, vit]
		else:
			_prec[v] = [p]
		if absf(dd) < 4.0 and _f % 6 == 0:
			var brin: Vector3 = _lg._point_brin(-p.z, m)
			var cote: float = signf(p.x - _lg.decalage_axe(-p.z))
			for s in _sommets_de(v):
				var x: Transform3D = inv * (s[0] as MeshInstance3D).global_transform
				for q0 in s[1]:
					var q: Vector3 = x * (q0 as Vector3)
					var lat: float = (q.x - brin.x) * cote
					# (hauteur comptée depuis le câble au droit du sommet : la pente du câble ne fausse pas la tranche)
					var k: int = floori((q.y - _lg._point_brin(-q.z, m).y) / 0.1)
					var t: Vector2 = _gab.get(k, Vector2(INF, -INF))
					_gab[k] = Vector2(minf(t.x, lat), maxf(t.y, lat))
	for m in [true, false]:
		for k in range(-5, 6):
			_fl = maxf(_fl, absf(_lg._fleche_affichee(float(_da[m]) + k * 0.5, m)))


func _bilan() -> void:
	_verif("un train est passé sur chaque voie", _passes[true] > 0 and _passes[false] > 0, "%d véhicules en montant, %d en descendant" % [_passes[true], _passes[false]])
	_verif("aucun saut de véhicule", float(_pire[0]) < 1.0, "changement de vitesse d'une image à l'autre : %.2f m/s au plus, %s" % _pire)
	_verif("câble posé sur le sabot, trains compris", _fl < 0.01, "flèche %.1f mm au plus à moins de 2,5 m de l'appui" % (_fl * 1000.0))
	var ks: Array = _gab.keys()
	ks.sort()
	for k in ks:
		print("GABARIT %+.1f m : de %.2f (dedans) à %.2f (dehors)" % [k * 0.1, _gab[k].x, _gab[k].y])
	if _a.has("pieces"):
		_galets()
	_fin()


func _galets() -> void:
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(_a["pieces"])))
	var ed: Dictionary = {}
	for x in (js as Dictionary).get("edifices", []):
		if String(x["cle"]) == String(_a.get("edifice", "")):
			ed = x
	var n: int = 0
	var lo: float = INF
	var hi: float = -INF
	var lat: float = 0.0
	var inv: Transform3D = _lg.global_transform.affine_inverse()
	for p in ed.get("pieces", []):
		if String(p.get("m", "")) != "galets_rouges":
			continue
		var o: Vector3 = Vector3(ed["x"], ed["y"], ed["z"])
		var a: Vector3 = o + Vector3(p["c"][0], p["c"][1], p["c"][2])
		var b: Vector3 = o + Vector3(p["b"][0], p["b"][1], p["b"][2])
		var q: Vector3 = inv * ((a + b) * 0.5)
		var m: bool = _lg._cote(q) == signf(_lg._x_brin(true))
		var d: float = -q.z
		var pente: float = (_lg.y_cable(d + 0.1, m) - _lg.y_cable(d - 0.1, m)) / 0.2
		var jeu: float = (_lg.y_cable(d, m) - q.y) / sqrt(1.0 + pente * pente) - float(p["r"]) - _lg.diametre_cable * 0.0005
		n += 1
		lo = minf(lo, jeu)
		hi = maxf(hi, jeu)
		lat = maxf(lat, absf(q.x - _lg._point_brin(d, m).x))
	_verif("galets sous le tracteur", n > 0 and lo > -0.01 and hi < 0.02, "%d galets, jeu de %.1f à %.1f mm, décalage de côté %.0f mm au plus" % [n, lo * 1000.0, hi * 1000.0, lat * 1000.0])
