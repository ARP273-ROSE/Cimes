## Arrêt brutal 0xC0000005 du moteur (code -1073741819), réduit à l'essentiel : des fils qui créent et rendent des
## matériaux partageant un même nuanceur. Sans station, ni remontée, ni module de calcul.
## Godot 4.6.2 et 4.6.3 : la liste des matériaux d'un nuanceur (MaterialStorage, « owners ») est écrite sans verrou depuis
## les fils ; abîmée, elle fait tomber le moteur à la libération du nuanceur, le plus souvent à la fermeture. Corrigé
## dans Godot 4.7 (f379b8400, « Fix material_set_shader race condition »).
##   godot --path moteur -s cimes/banc_materiaux_fils.gd [-- --fils=8 --materiaux=4000 --tours=20]      (AVEC écran)
##   --parade : les fils demandent leurs matières au fil principal (FilPrincipal), comme le jeu
## Sortie : « BANC_MATERIAUX_FILS OK », code 0 ; un arrêt brutal avant ou après cette ligne est le défaut.
extends SceneTree


func _initialize() -> void:
	var nf: int = 8
	var nm: int = 4000
	var nt: int = 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fils="):
			nf = int(a.trim_prefix("--fils="))
		elif a.begins_with("--materiaux="):
			nm = int(a.trim_prefix("--materiaux="))
		elif a.begins_with("--tours="):
			nt = int(a.trim_prefix("--tours="))
	if DisplayServer.get_name() == "headless":
		print("BANC_MATERIAUX_FILS ECHEC : sans écran, le stockage des matériaux n'est pas celui du jeu")
		quit(1)
		return
	for t in range(nt):
		var n: Shader = Shader.new()
		n.code = "shader_type spatial;\nuniform float k%d = 0.0;\nvoid fragment() { ALBEDO = vec3(k%d); }\n" % [t, t]
		n.get_rid()
		var fils: Array[Thread] = []
		for f in range(nf):
			var th: Thread = Thread.new()
			th.start(_creer.bind(n, nm))
			fils.append(th)
		while _parade and fils.any(func(x: Thread) -> bool: return x.is_alive()):
			FilPrincipal.pomper()
		for th2 in fils:
			th2.wait_to_finish()
		n = null
		await process_frame
		print("tour %d sur %d" % [t + 1, nt])
	print("BANC_MATERIAUX_FILS OK")
	quit(0)


var _parade: bool = "--parade" in OS.get_cmdline_user_args()


func _neuf(n: Shader) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = n
	m.get_rid()
	return m


func _creer(n: Shader, nm: int) -> void:
	var gardes: Array = []
	for i in range(nm):
		var m: ShaderMaterial = FilPrincipal.demander(_neuf.bind(n)) if _parade else _neuf(n)
		if i % 3 == 0:
			gardes.append(m)
