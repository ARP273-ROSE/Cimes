extends Control
## Écran d'attente du départ sur le domaine : une montagne, une ligne de téléphérique, et une cabine qui monte à mesure
## que la station se prépare ; elle entre en gare du haut quand tout est prêt. Dessous : l'étape en cours et une barre.
## Une photo peut servir de fond : `attente.jpg` (ou .png) à côté de l'exécutable du jeu, ou `res://cimes/attente.jpg`.

var avancement: float = 0.0            # 0 à 1, visé ; l'affichage le rejoint sans jamais reculer
var etape: String = ""
var _montre: float = 0.0
var _photo: Texture2D = null
var _anglais: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_anglais = "--langue=en" in OS.get_cmdline_user_args()
	for chemin in [OS.get_executable_path().get_base_dir().path_join("attente.jpg"),
			OS.get_executable_path().get_base_dir().path_join("attente.png"), "res://cimes/attente.jpg"]:
		if _photo != null:
			break
		if String(chemin).begins_with("res://"):
			if ResourceLoader.exists(chemin):
				_photo = load(chemin) as Texture2D
		elif not OS.has_feature("web") and FileAccess.file_exists(chemin):
			var img: Image = Image.load_from_file(chemin)
			if img != null and not img.is_empty() and img.get_width() <= 8192 and img.get_height() <= 8192:
				_photo = ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	# (sous un calque, pas d'ancrage : l'écran prend la taille de la vue et la suit)
	var vue: Vector2 = get_viewport().get_visible_rect().size
	if size != vue or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vue
		queue_redraw()
	var avant: float = _montre
	_montre = minf(maxf(_montre, lerpf(_montre, clampf(avancement, 0.0, 1.0), 1.0 - exp(-3.0 * delta))), 1.0)
	if absf(_montre - avant) > 0.0002 or Engine.get_process_frames() % 20 == 0:
		queue_redraw()


## Point de la ligne à la fraction t (0 gare du bas, 1 gare du haut) : droite, avec la flèche du câble entre pylônes.
func _ligne(t: float, bas: Vector2, haut: Vector2) -> Vector2:
	var p: Vector2 = bas.lerp(haut, t)
	var portee: float = fposmod(t * 4.0, 1.0)
	p.y += 4.0 * portee * (1.0 - portee) * size.y * 0.022
	return p


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 10.0 or h < 10.0:
		return
	var u: float = minf(w, h) / 100.0                 # unité de dessin
	if _photo != null:
		# photo en fond, recadrée pour couvrir, assombrie sous le texte
		var e: float = maxf(w / _photo.get_width(), h / _photo.get_height())
		var t: Vector2 = Vector2(_photo.get_width(), _photo.get_height()) * e
		draw_texture_rect(_photo, Rect2((size - t) * 0.5, t), false)
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.06, 0.10, 0.35))
	else:
		# ciel du soir, deux chaînes de montagnes, neige
		var n: int = 24
		for k in range(n):
			draw_rect(Rect2(0, h * k / n, w, h / n + 1.0), Color(0.06, 0.10, 0.18).lerp(Color(0.36, 0.52, 0.72), float(k) / (n - 1)))
		var loin: PackedVector2Array = PackedVector2Array([Vector2(0, h)])
		for q in [[0.0, 0.62], [0.10, 0.50], [0.20, 0.58], [0.33, 0.40], [0.45, 0.55], [0.58, 0.36], [0.70, 0.48], [0.82, 0.30], [0.92, 0.42], [1.0, 0.34]]:
			loin.append(Vector2(w * float(q[0]), h * float(q[1])))
		loin.append(Vector2(w, h))
		draw_colored_polygon(loin, Color(0.55, 0.66, 0.80))
		var pres: PackedVector2Array = PackedVector2Array([Vector2(0, h)])
		for q in [[0.0, 0.80], [0.15, 0.74], [0.30, 0.70], [0.48, 0.60], [0.62, 0.52], [0.76, 0.40], [0.88, 0.30], [1.0, 0.36]]:
			pres.append(Vector2(w * float(q[0]), h * float(q[1])))
		pres.append(Vector2(w, h))
		draw_colored_polygon(pres, Color(0.90, 0.93, 0.97))
	var bas: Vector2 = Vector2(w * 0.12, h * 0.66)
	var haut: Vector2 = Vector2(w * 0.88, h * 0.22)
	var acier: Color = Color(0.20, 0.24, 0.30)
	# pylônes (trois, sous la ligne) et gares
	for k in range(1, 4):
		var tp: float = k / 4.0
		var p: Vector2 = bas.lerp(haut, tp)
		draw_line(p, p + Vector2(-1.2 * u, 9.0 * u), acier, 0.5 * u, true)
		draw_line(p, p + Vector2(1.2 * u, 9.0 * u), acier, 0.5 * u, true)
		draw_line(p + Vector2(-2.0 * u, 0), p + Vector2(2.0 * u, 0), acier, 0.7 * u, true)
	for g in [bas, haut]:
		draw_rect(Rect2(g + Vector2(-4.5 * u, -1.0 * u), Vector2(9.0 * u, 6.0 * u)), Color(0.30, 0.25, 0.22))
		draw_rect(Rect2(g + Vector2(-5.2 * u, -2.2 * u), Vector2(10.4 * u, 1.4 * u)), Color(0.94, 0.96, 0.99))
		draw_rect(Rect2(g + Vector2(-2.4 * u, 1.0 * u), Vector2(4.8 * u, 2.4 * u)), Color(0.98, 0.82, 0.45))
	# câble
	var fil: PackedVector2Array = PackedVector2Array()
	for k in range(81):
		fil.append(_ligne(k / 80.0, bas, haut))
	draw_polyline(fil, Color(0.10, 0.12, 0.16), maxf(0.28 * u, 1.5), true)
	# cabine : chariot sur le câble, suspente, caisse rouge à baies
	var c: Vector2 = _ligne(_montre, bas, haut)
	draw_rect(Rect2(c + Vector2(-1.6 * u, -0.5 * u), Vector2(3.2 * u, 1.0 * u)), acier)
	draw_line(c, c + Vector2(0, 3.2 * u), acier, 0.45 * u, true)
	var caisse: Rect2 = Rect2(c + Vector2(-3.0 * u, 3.2 * u), Vector2(6.0 * u, 4.4 * u))
	draw_rect(caisse, Color(0.80, 0.13, 0.12))
	draw_rect(Rect2(caisse.position + Vector2(0.5 * u, 0.7 * u), Vector2(5.0 * u, 1.7 * u)), Color(0.80, 0.90, 0.98))
	draw_line(caisse.position + Vector2(3.0 * u, 0.7 * u), caisse.position + Vector2(3.0 * u, 2.4 * u), Color(0.80, 0.13, 0.12), 0.3 * u)
	draw_rect(Rect2(caisse.position + Vector2(0, 3.0 * u), Vector2(6.0 * u, 0.5 * u)), Color(0.96, 0.96, 0.96))
	# bandeau du bas : titre, étape, barre
	var police: Font = get_theme_default_font()
	draw_rect(Rect2(0, h * 0.80, w, h * 0.20), Color(0.04, 0.07, 0.11, 0.78))
	var t_titre: int = int(5.0 * u)
	var t_texte: int = int(2.7 * u)
	draw_string(police, Vector2(w * 0.06, h * 0.80 + 6.5 * u), "CIMES", HORIZONTAL_ALIGNMENT_LEFT, -1, t_titre, Color(0.96, 0.97, 1.0))
	var pourcent: String = "%d %%" % int(round(_montre * 100.0))
	draw_string(police, Vector2(w * 0.06, h * 0.80 + 11.0 * u), etape, HORIZONTAL_ALIGNMENT_LEFT, w * 0.70, t_texte, Color(0.80, 0.87, 0.94))
	draw_string(police, Vector2(w * 0.74, h * 0.80 + 11.0 * u), pourcent, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.20, t_texte, Color(0.96, 0.97, 1.0))
	var barre: Rect2 = Rect2(w * 0.06, h * 0.80 + 13.2 * u, w * 0.88, maxf(0.9 * u, 4.0))
	draw_rect(barre, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(barre.position, Vector2(barre.size.x * _montre, barre.size.y)), Color(0.86, 0.20, 0.16))
