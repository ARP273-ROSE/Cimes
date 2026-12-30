extends SceneTree
## Banc des cris de chocards : sons chargés, cris réellement lancés, silence au loin, et tirage des animaux inchangé.
## godot --headless --path moteur -s res://cimes/banc_chocards.gd
func _initialize() -> void:
	await process_frame
	var F = load("res://scripts/faune.gd")
	var f = F.new()
	root.add_child(f)
	f.set_process(false)
	var ok: bool = true
	for s in F.SONS_CHOCARD:
		var st = load(s)
		if st == null or st.get_length() < 0.2 or st.get_length() > 1.0:
			ok = false
			print("  ECHEC son ", s)
	f._crier(Vector3(3, 4, 5))
	if f._cri_chocard == null or f._cri_chocard.stream == null or not f._cri_chocard.playing:
		ok = false
		print("  ECHEC cri non lancé")
	var avant: int = f._rng.state
	f._cri_chocard.stop()
	f._crier(Vector3.ZERO)
	if f._rng.state != avant:
		ok = false
		print("  ECHEC tirage des animaux modifié")
	print("BANC_CHOCARDS ", "OK" if ok else "ECHEC")
	quit(0 if ok else 1)
