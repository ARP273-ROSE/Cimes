## Banc des trains d'une station dans le jeu à plusieurs (ReseauClient), sans relais ni relief : deux clients, chacun
## avec ses lignes de train (TrainsDomaine sans voie posée), les messages passés à la main.
##   - horloge : dans un salon, l'horaire des rames suit le temps commun, pas l'heure de l'appareil ;
##   godot --headless --path moteur -s cimes/banc_trains_reseau.gd
extends SceneTree

const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")

var _ok: bool = true


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _script(src: String) -> GDScript:
	var g := GDScript.new()
	g.source_code = src
	g.reload()
	return g


func _jeu(id: int) -> Array:
	var m: Node3D = _script("extends Node3D\nvar remontees: Node = null\nvar physics = null\n").new()
	m.remontees = _script("extends Node\nvar lignes: Array = []\nvar a_bord: Array = []\nfunc _ligne_nommee(_n): return null\n").new()
	var tr: Node3D = TrainsDomaine.new()
	tr.name = "Trains"
	tr.lignes = [{"cle": "tram_essai", "marche": true, "cran": 2, "retard": 0.0, "regime": 1.0}]
	m.add_child(tr)
	var rc := ReseauClient.new()
	rc.main = m
	rc.mon_id = id
	rc.hote_id = 1
	rc.connecte = true
	return [m, tr, rc]


func _initialize() -> void:
	var ja: Array = _jeu(1)
	var jb: Array = _jeu(2)
	var tra: Node = ja[1]
	var trb: Node = jb[1]
	var a: ReseauClient = ja[2]
	var b: ReseauClient = jb[2]
	# --- horloge commune : l'appareil de B retarde de 5 s sur le relais
	b.decalage = Time.get_unix_time_from_system() - ReseauClient.temps_local() + 5.0
	b._horloge_trains()
	var t_app: float = Time.get_unix_time_from_system()
	_verif("horaire des rames au temps commun dans un salon", absf(float(trb.instant()) - b.maintenant()) < 0.05
		and absf(float(trb.instant()) - t_app - 5.0) < 0.5, "%.2f s d'avance sur l'heure de l'appareil" % (float(trb.instant()) - t_app))
	b._fin()
	_verif("heure de l'appareil à la sortie du salon", absf(float(trb.instant()) - Time.get_unix_time_from_system()) < 0.5)
	b.connecte = true
	for j in [ja, jb]:
		(j[2] as Node).free()
		(j[0] as Node).free()
	print("BANC_TRAINS_RESEAU " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
