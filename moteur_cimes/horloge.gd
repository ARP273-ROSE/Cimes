## Aiguilles d'une horloge de gare ou de clocher, à l'heure du JEU (HeureJeu : celle du soleil et de l'interface). Demande
## d'utilisateur du 30/12/2026 : « si la pendule de la gare du bas pouvait indiquer la vraie heure, ça serait mieux ».
## Le cadran est fondu dans l'édifice ; seules les deux aiguilles sont des nœuds. Elles sautent d'une minute à la fois, comme
## une horloge mère de gare : un minuteur regarde l'heure deux fois par seconde, rien n'est fait à chaque image.
extends Node3D

const PAS_S: float = 0.5
var _heures: Node3D = null
var _minutes: Node3D = null
var _vue: int = -1


## `r` : rayon du cadran ; `mat` : matière des aiguilles. Repère : +z vers celui qui regarde, y vers midi.
func preparer(r: float, mat: Material) -> void:
	_heures = _aiguille(r * 0.52, r * 0.085, 0.012, mat)
	_minutes = _aiguille(r * 0.80, r * 0.055, 0.026, mat)
	var t: Timer = Timer.new()
	t.wait_time = PAS_S
	t.autostart = true
	t.timeout.connect(mettre_a_l_heure)
	add_child(t)
	mettre_a_l_heure()


func _aiguille(l: float, e: float, z: float, mat: Material) -> Node3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(e, l * 1.18, 0.012)
	bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.position = Vector3(0.0, l * 0.41, z)               # (un contrepoids court derrière l'axe)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 500.0
	var n: Node3D = Node3D.new()
	n.add_child(mi)
	add_child(n)
	return n


## Angles [heures, minutes] des aiguilles (radians, sens horaire depuis midi) à la minute `mn` du jour.
static func angles(mn: int) -> Vector2:
	return Vector2(TAU * fposmod(mn / 720.0, 1.0), TAU * fposmod(mn / 60.0, 1.0))


func mettre_a_l_heure() -> void:
	var mn: int = int(floor(HeureJeu.heure() * 60.0 + 0.0005)) % 1440
	if mn == _vue:
		return
	_vue = mn
	var a: Vector2 = angles(mn)
	_heures.rotation.z = -a.x
	_minutes.rotation.z = -a.y
