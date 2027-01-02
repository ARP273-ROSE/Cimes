class_name ContrepoidsMobile
extends Node3D
## Contrepoids de tension qui vit (demande d'utilisateur du 30/12/2026 : « si les contrepoids sont mobiles on doit voir tout
## bouger ») : câble en marche et chargé, les portées se creusent, la poulie de tension est tirée vers la ligne et le bloc
## monte ; à l'arrêt il redescend. Le bloc et sa poulie sont les enfants de ce nœud ; les câbles et les guides restent fixes.
## Course ESTIMÉE (les cotes des blocs le sont aussi).

const COURSE: float = 0.22            # m, de part et d'autre de la position dessinée — ESTIMÉ
const T_SUIVI: float = 3.0            # s
const PORTEE: float = 120.0           # m du regard au-delà desquels il ne bouge plus

var lg: WeakRef
var _x: float = -COURSE
var _y0: float = NAN
var _t: float = 0.0


static func poser(g: Node3D, l: Node, nom: String = "ContrepoidsMobile") -> ContrepoidsMobile:
	var n: ContrepoidsMobile = ContrepoidsMobile.new()
	n.name = nom
	n.lg = weakref(l)
	n.set_meta(MeshMerge.SANS_FUSION, true)
	g.add_child(n)
	return n


func _process(delta: float) -> void:
	var l: LigneRemontee = lg.get_ref() as LigneRemontee if lg != null else null
	if l == null or not is_visible_in_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > PORTEE * PORTEE:
		return
	if is_nan(_y0):
		_y0 = position.y
	_t += delta
	var regime: float = clampf(absf(l.vitesse_reelle) / maxf(l.vitesse, 0.1), 0.0, 1.0)
	# (en marche, il danse de quelques millimètres au passage des véhicules sur les pylônes)
	var but: float = COURSE * (2.0 * regime - 1.0) + 0.006 * regime * sin(_t * 2.3) * sin(_t * 0.7)
	_x = lerpf(_x, but, 1.0 - exp(-delta / T_SUIVI))
	position.y = _y0 + _x
