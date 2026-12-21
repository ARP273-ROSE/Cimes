## Panneaux de direction et de sécurité dans le jeu (21/12/2026) : le banc de capture, dont les vues sont prises devant les
## mâts et les panneaux que la station ouverte a reçus (une vue par genre, deux mâts parmi les plus garnis) ; vérifie aussi que
## chaque triangle est bien en AMONT du point signalé.
##   … -s cimes/banc_panneaux_jeu.gd -- SORTIE.png --mode=normal --depart=domaine --heure-jeu=2026-02-15T11:00 \
##       [--station=X.cimes] --camera=0,2,0 --vise=0,2,-10 [--images=N]
extends "res://cimes/banc_capture.gd"

var _rempli: bool = false
var _journal: Journal = Journal.new()


## Erreurs du moteur (« caller thread », SCRIPT ERROR) : le banc échoue s'il en passe une, de n'importe quel fil.
class Journal extends Logger:
	var fautes: PackedStringArray = PackedStringArray()
	var verrou: Mutex = Mutex.new()

	func _log_error(_fonction: String, fichier: String, ligne: int, code: String, raison: String, _editeur: bool,
			genre: int, _piles: Array[ScriptBacktrace]) -> void:
		var t: String = raison if raison != "" else code
		if genre == Logger.ERROR_TYPE_SCRIPT or t.contains("caller thread"):
			verrou.lock()
			fautes.append("%s (%s:%d)" % [t, fichier, ligne])
			verrou.unlock()


func _initialize() -> void:
	OS.add_logger(_journal)
	super._initialize()


## Bilan juste avant la dernière capture : « OK » seulement si chaque ligne construite en jeu (sur son fil) a ses plaques et
## qu'aucune erreur du moteur n'est passée.
func _tick() -> void:
	super._tick()
	if _rempli and _n_vue >= _suite.size() and _pose > 1 and _f >= _pose - 1 and not _bilan_fait:
		_bilan_fait = true
		_bilan()
	if _mauvais and _f >= _pose:      # après la dernière capture : le quit(0) du banc de capture ne doit pas l'emporter
		quit(1)


var _bilan_fait: bool = false
var _mauvais: bool = false


func _bilan() -> void:
	var n: int = 0
	var sans: int = 0
	var appels: int = 0
	var tri: int = 0
	var tkd: int = 0
	var raides: int = 0
	var l_raides: int = 0
	for e in _main.remontees.lignes:
		var lg: LigneRemontee = e[0]
		if not lg.pret or lg.tricable() or lg.vaetvient() or lg.funitel() or lg.famille == "cabine_funi":
			continue
		n += 1
		if lg.panneaux.size() != 4 or (lg.panneaux[0] as Array).is_empty():
			sans += 1
			print("ÉCART %s : construite sans ses plaques" % lg.name)
		else:
			appels += int(lg.panneaux[1])
			tri += int(lg.panneaux[2])
			var fp: int = (lg.panneaux[0] as Array).filter(func(e: Dictionary) -> bool: return e["genre"] == "forte_pente").size()
			if lg.famille == "perche_debrayable":
				tkd += 1
				raides += fp
				l_raides += 1 if fp > 0 else 0
	for t in _journal.fautes:
		print("ÉCART erreur du moteur : ", t)
	print("FORTE PENTE %d pylônes sur %d lignes, %d téléskis débrayables construits" % [raides, l_raides, tkd])
	_mauvais = sans > 0 or n == 0 or not _journal.fautes.is_empty()
	print("BANC_PANNEAUX_JEU %d lignes construites, %d sans plaques, %d nœuds, %d triangles, %d erreurs : %s" % [n, sans, appels, tri,
			_journal.fautes.size(), "ÉCHEC" if _mauvais else "OK"])


func _annexes_pretes() -> bool:
	if not super._annexes_pretes():
		return false
	if _rempli:
		return true
	var dom: Node = _main.get("domaine")
	if dom == null or not bool(dom.get("pret")):
		return false
	_rempli = true
	var mats: Array = (dom.get_meta("mats", []) as Array).duplicate()
	mats.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Array).size() > (b[1] as Array).size())
	var tri: int = 0
	var noeuds: int = 0
	for nom in ["PanneauxDirections", "PanneauxSecurite"]:
		for c in dom.get_node(nom).get_children():
			noeuds += 1
			tri += (c as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
	print("PANNEAUX %d mâts, sécurité %s, %d nœuds, %d triangles" % [mats.size(), dom.get("n_panneaux_securite"), noeuds, tri])
	for e in mats.slice(0, 2):
		var p: Vector3 = e[0]
		var d: Vector2 = e[1][0][1]
		_suite.append([Vector3(p.x - d.y * 6.0, 2.6, p.z + d.x * 6.0), Vector3(p.x, 2.7, p.z)])
	var vus: Dictionary = {}
	var faux: int = 0
	for e in dom.get_meta("securite", []):
		var p: Vector3 = e[1]
		var t: Vector2 = e[2]
		if String(e[0]).begins_with("croisement") and ((e[3] as Vector2) - Vector2(p.x, p.z)).dot(t) < 5.0:
			faux += 1
		if vus.has(e[0]):
			continue
		vus[e[0]] = true
		_suite.append([Vector3(p.x - t.x * 9.0 + t.y * 5.0, 1.9, p.z - t.y * 9.0 - t.x * 5.0), Vector3(p.x, 1.6, p.z)])
	print("PANNEAUX %d triangles posés après le point signalé" % faux)
	return true
