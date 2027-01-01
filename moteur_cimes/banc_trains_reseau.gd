## Banc des trains d'une station dans le jeu à plusieurs (ReseauClient), sans relais ni relief : deux clients, chacun
## avec ses lignes de train (TrainsDomaine sans voie posée), les messages passés à la main.
##   - horloge : dans un salon, l'horaire des rames suit le temps commun, pas l'heure de l'appareil ;
##   - pupitre : l'ordre d'un joueur (B) est exécuté chez l'hôte (A) ; l'état publié par le pilote (marche, cran,
##     régime, retard sur l'horaire) est repris par l'autre ; un nom de ligne trop long reste au format du relais.
##   godot --headless --path moteur -s cimes/banc_trains_reseau.gd
extends SceneTree

const TrainsDomaine: GDScript = preload("res://cimes/trains_domaine.gd")
const RE_LIGNE: String = "^[a-z0-9_]{1,40}$"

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
	# --- pupitre : B arrête la ligne ; son geste est repéré, l'ordre exécuté chez A
	var n: String = ReseauClient.nom_train("tram_essai")
	b._suivre_trains()                       # (premier passage : état de départ)
	trb.commander(trb.lignes[0], "arreter")
	b._suivre_trains()
	_verif("geste au pupitre repéré (main demandée)", b._trains_vus[n] == [false, 2, false])
	a._executer_ordre({"t": "cmd", "l": n, "a": 2, "o": "arreter", "k": 2, "tc": a.maintenant()})
	_verif("ordre du pupitre de B exécuté chez A", not bool(tra.lignes[0]["marche"]))
	a._executer_ordre({"t": "cmd", "l": n, "a": 2, "o": "cran", "k": 0, "tc": a.maintenant()})
	_verif("cran du pupitre de B pris chez A", int(tra.lignes[0]["cran"]) == 0)
	# --- état publié par le pilote (A, l'hôte) : retard, régime, marche repris par B
	tra.lignes[0]["retard"] = 42.0
	tra.lignes[0]["regime"] = 0.0
	trb.lignes[0]["marche"] = true
	b._trains_vus[n] = [true, 2, false]           # (B a vu son train repartir : aucun geste en attente)
	var pub: Array = a._lignes_a_publier()
	var e: Array = []
	for x in pub:
		if String(x[0]) == n:
			e = x
	_verif("ligne de train publiée par son pilote", e.size() == 8, str(e))
	# (la main demandée par B est retombée : A reste le pilote)
	b._prise.clear()
	if e.size() == 8:
		b._caler(JSON.parse_string(JSON.stringify({"t": "lignes", "id": 1, "tc": b.maintenant(), "d": [e]})), 1)
		_verif("état du pilote repris (arrêt, cran, retard)", not bool(trb.lignes[0]["marche"]) and int(trb.lignes[0]["cran"]) == 0
			and absf(float(trb.lignes[0]["retard"]) - 42.0) < 0.5, str(trb.lignes[0]))
	# un état publié par un autre que le pilote est ignoré
	trb.lignes[0]["retard"] = 0.0
	b._caler({"t": "lignes", "id": 3, "tc": b.maintenant(), "d": [e]}, 3)
	_verif("état d'un joueur qui n'est pas le pilote ignoré", float(trb.lignes[0]["retard"]) == 0.0)
	# --- course : B arrête au pupitre, l'état de l'hôte (en marche) arrive avant que le geste soit relevé
	trb.lignes[0]["marche"] = true
	trb.lignes[0]["cran"] = 2
	b._trains_vus[n] = [true, 2, false]
	b._prise.clear()
	trb.commander(trb.lignes[0], "arreter")
	var e2: Array = e.duplicate()
	e2[4] = 0
	e2[5] = 2
	b._caler({"t": "lignes", "id": 1, "tc": b.maintenant(), "d": [e2]}, 1)
	_verif("geste au pupitre pas effacé par l'état du pilote arrivé avant son relevé", not bool(trb.lignes[0]["marche"]))
	b._suivre_trains()
	_verif("puis relevé (ordre parti, main demandée)", b._trains_vus[n] == [false, 2, false] and b._prise.has(n))
	# --- portes ouvertes en pleine voie par B : publiées, ouvertes chez A
	trb.commander(trb.lignes[0], "portes")
	b.pilotes[n] = 2
	a.pilotes[n] = 2
	a.pairs[2] = {"nom": "B", "snaps": []}
	var e3: Array = b._lignes_a_publier().filter(func(z: Array) -> bool: return z[0] == n)
	a._prise.clear()
	a._suivre_trains()
	a._caler({"t": "lignes", "id": 2, "tc": a.maintenant(), "d": e3}, 2)
	_verif("portes ouvertes en pleine voie chez l'autre aussi", bool(trb.lignes[0].get("portes_voie", false)) and bool(tra.lignes[0].get("portes_voie", false)))
	# --- noms au format du relais
	var re := RegEx.create_from_string(RE_LIGNE)
	var long: String = "tramway_du_mont_blanc_saint_gervais_le_fayet_nid_d_aigle"
	_verif("nom réseau d'une clé longue au format du relais", re.search(ReseauClient.nom_train(long)) != null
		and ReseauClient.nom_train(long) != ReseauClient.nom_train(long + "_2"), ReseauClient.nom_train(long))
	_verif("nom réseau d'une clé courte lisible", ReseauClient.nom_train("tram_essai") == "trn_tram_essai")
	for j in [ja, jb]:
		(j[2] as Node).free()
		(j[0] as Node).free()
	print("BANC_TRAINS_RESEAU " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
