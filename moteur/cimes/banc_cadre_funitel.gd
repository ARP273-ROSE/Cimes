## Cadre des cabines de funitel : la cabine pend d'aplomb à son axe, le cadre suit la pente des câbles, et rien du cadre
## n'entre dans la cabine (défaut signalé le 29/12/2026 : « des barres horizontales rentrent dans la cabine selon la pente »).
##   godot --headless --fixed-fps 60 --path moteur -s cimes/banc_cadre_funitel.gd -- [--pente=0.55]
##       chaque dessin de cabine (CabineFunitel.FORMES et la caisse commune), pentes de −p à +p, tangage à ±0,25 et roulis à
##       ±0,08 rad (relevés les plus forts, sur les neuf funitels : 0,20 et 0,01)
##   … -- --mode=normal --station=X.cimes [--duree=S] : chaque funitel de la station ; pente et balancement les plus forts
##       relevés sur toutes ses cabines pendant S secondes, puis les mêmes contrôles à ces valeurs, 20 % de marge.
## Contrôles : 1. surfaces du cadre échantillonnées tous les 4 cm, hors du volume de la caisse (JEU de tolérance) ;
## 2. l'axe de la cabine et celui du cadre au même point ; 3. les quatre pinces sur leur câble (droite de pente donnée) ;
## 4. la suspente à plus de 8 cm des câbles.
extends SceneTree

const JEU: float = 0.01
const PAS: float = 0.04
const TOL: float = 0.002
var _ok: bool = true
var _pente: float = 0.55
var _duree: float = 90.0
var _main: Node = null


func _initialize() -> void:
	var station: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pente="):
			_pente = float(a.trim_prefix("--pente="))
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
		elif a.begins_with("--station="):
			station = true
	if station:
		_main = load("res://scenes/main.tscn").instantiate()
		get_root().add_child(_main)
		_en_station()
	else:
		_formes()


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _formes() -> void:
	for f in CabineFunitel.FORMES + [""]:
		await _controler("dessin « %s »" % (f if f != "" else "commun"), "/" + f if f != "" else "", Vector2.ZERO, atan(_pente), 0.25, 0.08)
	print("BANC_CADRE_FUNITEL %s" % ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)


## Demi-largeur et demi-longueur de la caisse à la hauteur h sous le toit (h < 0), ou zéro hors d'elle.
func _coupe(teinte: String, h: float) -> Vector2:
	var c: Dictionary = CabineFunitel.COQUES.get(CabineFunitel.forme(teinte), {})
	if c.is_empty():
		return Vector2(1.25, 1.25) if h < 0.0 and h > -2.3 else Vector2.ZERO
	var an: Array = c["anneaux"]
	for i in range(an.size() - 1):
		var a: Array = an[i]
		var b: Array = an[i + 1]
		if h <= float(a[0]) and h >= float(b[0]):
			var u: float = (float(a[0]) - h) / maxf(float(a[0]) - float(b[0]), 1e-4)
			return Vector2(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u))
	return Vector2.ZERO


## Points des surfaces dessinées sous `n`, dans le repère de `base`, un tous les PAS.
func _points(n: Node3D, base: Node3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var inv: Transform3D = base.global_transform.affine_inverse()
	for q in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = q
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var x: Transform3D = inv * mi.global_transform
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k in range(0, f.size(), 3):
			var a: Vector3 = x * f[k]
			var u: Vector3 = x * f[k + 1] - a
			var w: Vector3 = x * f[k + 2] - a
			var nu: int = maxi(1, ceili(maxf(u.length(), w.length()) / PAS))
			for i in range(nu + 1):
				for j in range(nu + 1 - i):
					out.append(a + u * (float(i) / nu) + w * (float(j) / nu))
	return out


func _controler(nom: String, teinte: String, lien: Vector2, a_max: float, phi_max: float, psi_max: float) -> void:
	var v: VehiculeRemontee = VehiculeRemontee.new()
	v.famille = "cabine_3s"
	v.teinte = teinte
	v.ecart_funitel = CabineFunitel.ecart(teinte)
	v.lien = lien
	get_root().add_child(v)
	for k in range(30):
		await process_frame
	v.inclinaison(0.0)
	var cadre: PackedVector3Array = _points(v._pince, v._pince)
	var susp: PackedVector3Array = PackedVector3Array()
	var y_toit: float = -CabineFunitel.suspente(teinte) - 0.08 + (0.10 if CabineFunitel.avec_modele(teinte) else 0.0) - v.pivot.y
	for q0 in _points(v._susp, v._susp):
		if q0.y > y_toit - 0.05:
			susp.append(q0)
	var pinces: Array = []
	for m in v._machoires:
		pinces.append(v._pince.global_transform.affine_inverse() * ((m as Node3D).get_parent() as Node3D).global_transform.origin)
	var pire: float = 0.0
	var ou: String = ""
	var n_dedans: int = 0
	var axe: float = 0.0
	var ecart_p: float = 0.0
	var jeu_c: float = INF
	for ia in range(-6, 7):
		var a: float = a_max * ia / 6.0
		v.inclinaison(a)
		var tp: Transform3D = v._pince.transform
		axe = maxf(axe, v._susp.position.distance_to(tp * v.pivot))
		for q in pinces:
			var w: Vector3 = tp * (q as Vector3)
			# (montée vers −z : câble y = −z·tan a, à ± e/2)
			ecart_p = maxf(ecart_p, maxf(absf(w.y + w.z * tan(a)) * cos(a), absf(absf(w.x) - v.ecart_funitel * 0.5)))
		for ph in [-phi_max, 0.0, phi_max]:
			for ps in [-psi_max, 0.0, psi_max]:
				v._susp.rotation = Vector3(ph, 0, ps)
				var x: Transform3D = v._susp.transform.affine_inverse() * tp
				var dedans: bool = false
				for p in cadre:
					var l: Vector3 = x * p
					if l.y >= y_toit - JEU:
						continue
					var d: Vector2 = _coupe(teinte, l.y - y_toit)
					var e: float = minf(minf(d.x - absf(l.x), d.y - absf(l.z)), y_toit - l.y)
					if d.x > 0.0 and e > JEU:
						dedans = true
						if e > pire:
							pire = e
							ou = "pente %.0f %%, tangage %+.2f, roulis %+.2f, x %.2f, z %.2f, %.2f m sous le toit (point %s du cadre)" % [tan(a) * 100.0, ph, ps, l.x, l.z, y_toit - l.y, str(p.snappedf(0.01))]
				n_dedans += 1 if dedans else 0
				if ph == 0.0:
					var dir: Vector3 = Vector3(0, sin(a), -cos(a))
					for p2 in susp:
						var g: Vector3 = v._susp.transform * p2
						for sx in [-1.0, 1.0]:
							jeu_c = minf(jeu_c, (g - Vector3(sx * v.ecart_funitel * 0.5, 0, 0)).cross(dir).length())
	_verif("%s : cadre hors de la cabine" % nom, n_dedans == 0, "%d points, pentes à ±%.0f %%, balancement ±%.2f / ±%.2f ; %s" % [cadre.size(), tan(a_max) * 100.0, phi_max, psi_max,
		"rien dedans" if n_dedans == 0 else "%d positions sur 117 fautives, au pire %.0f cm : %s" % [n_dedans, pire * 100.0, ou]])
	_verif("%s : axe commun, pinces sur le câble, suspente libre" % nom, axe < TOL and ecart_p < TOL and jeu_c > 0.08,
		"axe à %.1f cm, pinces à %.1f mm, suspente (%d points) à %.0f cm du câble" % [axe * 100.0, ecart_p * 1000.0, susp.size(), jeu_c * 100.0])
	v.queue_free()
	await process_frame


func _en_station() -> void:
	for k in range(60):
		await process_frame
	while _main.get("relief") == null or not _main.relief.pret or _main.remontees == null or not _main.remontees.pret:
		await process_frame
	if not _main.mode_skieur:
		_main.basculer_skieur()
	var lignes: Array = []
	for q in _main.remontees.find_children("*", "Node3D", true, false):
		if q is LigneRemontee and (q as LigneRemontee).funitel():
			lignes.append(q)
	_verif("funitels de la station", not lignes.is_empty(), "%d" % lignes.size())
	for lg in lignes:
		_main.aller_a_remontee(lg)
		var k1: int = 0
		while (not lg.pret or lg._vehicules.is_empty()) and k1 < 6000:
			k1 += 1
			await process_frame
		var am: float = 0.0
		var pm: float = 0.0
		var sm: float = 0.0
		for f in range(int(_duree * 60.0)):
			await process_frame
			if f < 600 or f % 5 != 0:
				continue
			for w in lg._vehicules:
				var v: VehiculeRemontee = w[0]
				if v == null or not v.visible or v._pince == null or v._susp == null:
					continue
				am = maxf(am, absf(v._pince.rotation.x))
				pm = maxf(pm, absf(v._susp.rotation.x))
				sm = maxf(sm, absf(v._susp.rotation.z))
		# (pente du câble entre deux appuis : la plus forte de la boucle, même hors du passage des cabines relevées)
		for i in range(1, lg._boucle.size()):
			var dq: Vector3 = lg._boucle[i] - lg._boucle[i - 1]
			var h: float = Vector2(dq.x, dq.z).length()
			if h > 0.5 and -lg._boucle[i].z > 6.0 and -lg._boucle[i].z < lg.longueur_h() - 6.0:
				am = maxf(am, atan(absf(dq.y) / h))
		var v0: VehiculeRemontee = lg._vehicules[0][0]
		await _controler("%s (relevé : pente %.0f %%, tangage %.3f, roulis %.3f)" % [lg.nom_ligne, tan(am) * 100.0, pm, sm], v0.teinte, v0.lien, minf(am * 1.2, 0.7), pm * 1.2, sm * 1.2)
	print("BANC_CADRE_FUNITEL %s" % ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
