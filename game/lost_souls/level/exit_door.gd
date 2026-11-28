class_name ExitDoor
extends Node3D
## Day 1 exit door. Starts open (the slab is raised out of sight above the ceiling). close() marks
## it closed at once, drops the slab over 0.4 s, and emits closed when the slab lands. A closed
## door stays closed. No collision on purpose: the stalker has none, the player is already on the
## chamber side, and the ending disables the player, so a collider could only block the run.

## Emitted when the slab has landed. For the visual and for observers only: the door sounds are
## driven by the Day1Scene door clock, because a tween runs on engine time and a test driving
## delta by hand would never see this signal.
signal closed

const OPEN_LIFT_M: float = 3.1
const CLOSED_Y: float = 1.5
const CLOSE_SECONDS: float = 0.4

var _closed: bool = false
var _tween: Tween

@onready var _slab: MeshInstance3D = $Slab


func _ready() -> void:
	_slab.position = Vector3(0.0, CLOSED_Y + OPEN_LIFT_M, 0.0)


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


## Idempotent and one-way: a second call does nothing.
func close() -> void:
	if _closed:
		return
	_closed = true
	_tween = create_tween()
	_tween.tween_property(_slab, "position:y", CLOSED_Y, CLOSE_SECONDS).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN)
	_tween.tween_callback(closed.emit)


func is_closed() -> bool:
	return _closed


## World point used for the interact cone: the centre of the closed slab.
func interact_point() -> Vector3:
	return global_position + Vector3(0.0, CLOSED_Y, 0.0)
