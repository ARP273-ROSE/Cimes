## Altitude posée de chaque gare (aval, amont) comparée au profil relevé : une ligne par gare, sans construire les lignes.
##   jeu     : quai posé par le domaine (origine de la ligne + profil au nez), après déblais et pièces de plain-pied ;
##   rel_nez : profil relevé (altitude aval + profil des données) au nez tel que posé (gare avancée, reculée, jumelée) ;
##   rel_osm : profil relevé au point de la carte ;
##   g25_*   : relief à 25 m de la station avant tout terrassement, au nez posé et au point de la carte ;
##   décal   : distance du nez posé au point de la carte ;
##   e25     : relief à 25 m d'origine le plus bas / le plus haut sous l'emprise de la gare (quai et poulie, du nez vers
##             l'extérieur de la ligne) ; nez, sortie : position du nez (repère du jeu) et sens vers l'extérieur.
## « ! » : écart jeu − rel_nez de plus de --seuil m (5 par défaut). Gare posée sur un palier des données (table PALIERS,
##   altitude imposée, nez souvent déplacé sur son axe : le profil relevé au nez posé n'est plus sa référence — Lognan
##   amont, reculée de 18 m sur un versant, +5,3 m au nez pour −0,3 m au point de la carte) : jugée sur jeu − palier,
##   et la ligne finit par « palier A (écart) ».
## --coupe : en plus, par gare, le sol des lignes (après terrassements) puis le relief à 25 m d'origine, tous les 6 m sur
##   l'axe de −36 m (côté ligne) à +36 m (derrière la gare) : « COUPE clé bout sol … | g25 … ».
## --liste-deblais (option du relief, comme --liste-plain-pied) : par gare creusée, « DEBLAI clé bout nez0 … emprise … à …
##   vise … sol … par … » — relief au nez et sous l'emprise avant tout déblai, niveau visé (commun aux gares au même
##   point), sol au nez après les déblais et gare dont le déblai l'atteint le plus bas (elle-même ou une voisine liée).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_altitude_gares.gd -- --mode=normal --station=X.cimes [--lignes=a,b] [--seuil=5] [--coupe] [--liste-deblais] [--liste-plain-pied]
extends SceneTree

var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _seules: PackedStringArray = PackedStringArray()
var _seuil: float = 5.0
var _brut: PackedByteArray = PackedByteArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lignes="):
			_seules = a.trim_prefix("--lignes=").split(",", false)
		elif a.begins_with("--seuil="):
			_seuil = float(a.trim_prefix("--seuil="))
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


## Relief à 25 m d'origine (image des hauteurs de la station), bilinéaire.
func _g25(p: Vector2) -> float:
	var nx: int = ReliefDonnees.NX
	var nz: int = ReliefDonnees.NZ
	if _brut.size() < 3 * nx * nz:
		return NAN
	var dx: float = (ReliefDonnees.X_EST - ReliefDonnees.X_OUEST) / float(nx - 1)
	var dz: float = (ReliefDonnees.Z_SUD - ReliefDonnees.Z_NORD) / float(nz - 1)
	var fx: float = (p.x - ReliefDonnees.X_OUEST) / dx
	var fz: float = (p.y - ReliefDonnees.Z_NORD) / dz
	var j: int = clampi(int(floor(fx)), 0, nx - 2)
	var i: int = clampi(int(floor(fz)), 0, nz - 2)
	var tx: float = clampf(fx - j, 0.0, 1.0)
	var tz: float = clampf(fz - i, 0.0, 1.0)
	var h: Array = []
	for k in [[i, j], [i, j + 1], [i + 1, j], [i + 1, j + 1]]:
		var o: int = 3 * (int(k[0]) * nx + int(k[1]))
		h.append(ReliefDonnees.H_BASE + float(int(_brut[o]) * 256 + int(_brut[o + 1])) * ReliefDonnees.H_ECHELLE)
	return lerpf(lerpf(h[0], h[1], tx), lerpf(h[2], h[3], tx), tz)


static func _profil_en(prof: Array, d: float) -> float:
	if d <= float(prof[0][0]):
		return float(prof[0][1])
	for k in range(1, prof.size()):
		if d <= float(prof[k][0]):
			var a: Array = prof[k - 1]
			var b: Array = prof[k]
			return lerpf(float(a[1]), float(b[1]), (d - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001))
	return float(prof[prof.size() - 1][1])


func _mesurer() -> void:
	var donnees: Dictionary = {}
	for D in RemonteesDonnees.LIGNES:
		donnees[String(D["cle"])] = D
	var n: int = 0
	var hors: int = 0
	var paliers: Dictionary = {}          # [clé, aval?] → altitude imposée par les données
	for pl in DonneesStation.table("PALIERS"):
		for g in pl[0]:
			paliers[[String(g[0]), bool(g[1])]] = float(pl[1])
	print("GARE %-34s %-5s %8s %8s %8s %8s %8s %7s %6s" % ["ligne", "bout", "jeu", "rel_nez", "rel_osm", "g25_nez", "g25_osm", "écart", "décal"])
	for e in _main.remontees.lignes:
		var lg: Node = e[0]
		var cle: String = String(lg.name)
		if not _seules.is_empty() and cle not in _seules:
			continue
		if not donnees.has(cle):
			continue
		var D: Dictionary = donnees[cle]
		var prof: Array = D["profil"]
		if prof.is_empty() or not D.has("altitude_aval"):
			continue
		var alt0: float = float(D["altitude_aval"])
		var a0: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b0: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		var L0: float = maxf((b0 - a0).length(), 1.0)
		var u0: Vector2 = (b0 - a0) / L0
		var Ld: float = float(prof[prof.size() - 1][0])
		var xf: Transform3D = lg.global_transform
		var L: float = lg.longueur_h()
		for aval in [true, false]:
			var d: float = 0.0 if aval else L
			var w: Vector3 = xf * Vector3(0.0, 0.0, -d)
			var nez: Vector2 = Vector2(w.x, w.z)
			var y_jeu: float = xf.origin.y + lg.terrain(d)
			var s: float = (nez - a0).dot(u0) * Ld / L0
			var r_nez: float = alt0 + _profil_en(prof, s)
			var osm: Vector2 = a0 if aval else b0
			var r_osm: float = alt0 + float(prof[0 if aval else prof.size() - 1][1])
			var sortie: Vector2 = Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized() * (-1.0 if aval else 1.0)
			var lat: Vector2 = Vector2(-sortie.y, sortie.x)
			var lgg: float = LigneRemontee.l_gare_pour(String(D["famille"]))
			var demi: float = float(D["voie"]) * 0.5 + 1.5
			var e_mn: float = INF
			var e_mx: float = -INF
			var t: float = -2.0
			while t <= lgg + 2.0:
				for x in [-demi, 0.0, demi]:
					var h: float = _g25(nez + sortie * t + lat * x)
					e_mn = minf(e_mn, h)
					e_mx = maxf(e_mx, h)
				t += 3.0
			var ec: float = y_jeu - r_nez
			var marque: String = "!" if absf(ec) > _seuil else ""
			if paliers.has([cle, aval]):
				var y_pl: float = float(paliers[[cle, aval]])
				marque = "palier %.1f (%+.1f)%s" % [y_pl, y_jeu - y_pl, " !" if absf(y_jeu - y_pl) > _seuil else ""]
			if marque.ends_with("!"):
				hors += 1
			n += 1
			print("GARE %-34s %-5s %8.1f %8.1f %8.1f %8.1f %8.1f %+7.1f %6.1f e25 %7.1f %7.1f nez %8.1f %8.1f sortie %+.4f %+.4f %s" % [
				cle, "aval" if aval else "amont", y_jeu, r_nez, r_osm, _g25(nez), _g25(osm), ec, nez.distance_to(osm), e_mn, e_mx,
				nez.x, nez.y, sortie.x, sortie.y, marque])
			if "--coupe" in OS.get_cmdline_user_args():
				var sol: String = ""
				var g25: String = ""
				for k in range(-6, 7):
					var q: Vector2 = nez + sortie * (6.0 * k)
					sol += " %7.1f" % float(_main.relief.hauteur_ligne(q.x, q.y))
					g25 += " %7.1f" % _g25(q)
				print("COUPE %-34s %-5s sol%s | g25%s" % [cle, "aval" if aval else "amont", sol, g25])
	print("BANC_ALTITUDE_GARES fini : %d gare(s), %d à plus de %.0f m du relevé" % [n, hors, _seuil])


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if _f < 0 or relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		if not _main.mode_skieur:
			_main.basculer_skieur()
		return
	if _f < _t0 + 60 or not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	_f = -1000000
	_brut = relief.call("_octets_png", "res://textures/relief_hauteurs.png")
	_mesurer()
	FinBanc.quitter(self, _main, 0)
