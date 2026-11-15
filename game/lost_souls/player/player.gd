class_name Player
extends CharacterBody3D
## First-person player: camera-relative walk/sprint, mouse-look (yaw on the body, clamped pitch on
## PitchPivot, no roll), gravity + wall collision via move_and_slide, and a decoupled footstep.
## Pure math lives in PlayerMath; this script owns only scene/physics/Input state.

## Emitted each time accumulated grounded-movement time crosses a footstep_interval.
## No args and no audio/AudioManager reference, so the audio spec can connect it later (Req 6.5).
signal footstep

@export var move_speed: float = 2.5
@export var sprint_speed: float = 4.0
@export var pitch_limit: float = 85.0
@export var footstep_interval: float = 0.5
@export var mouse_sensitivity: float = 0.003  ## radians of rotation per pixel of mouse motion

var _pitch_deg: float = 0.0
var _step_accum: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

@onready var _pitch_pivot: Node3D = $PitchPivot


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta  # Req 5.1 gravity while airborne
	elif velocity.y < 0.0:
		velocity.y = 0.0  # Req 5.5 rest on landing, do not accumulate gravity
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")  # Req 1.1
	var dir := PlayerMath.direction(input, rotation.y)  # camera-relative, yaw on body (Req 1.3, 1.4)
	var speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed  # Req 2.1-2.4
	velocity.x = dir.x * speed  # dir is zero on no input, so the player stops (Req 1.2, 1.5)
	velocity.z = dir.z * speed
	move_and_slide()  # Req 5.2, 5.3, 5.4 collision
	_accumulate_footsteps(delta)


## Called by fp_scene only while the mouse is captured (Req 3.5), with mouse-motion relative.
func apply_look(relative: Vector2) -> void:
	rotation.y -= relative.x * mouse_sensitivity  # yaw on the body (Req 3.1)
	var pitch_delta_deg := rad_to_deg(relative.y * mouse_sensitivity)  # px*rad/px -> rad -> deg
	_pitch_deg = PlayerMath.clamp_pitch(_pitch_deg - pitch_delta_deg, pitch_limit)  # Req 3.2, 3.3
	_pitch_pivot.rotation.x = deg_to_rad(_pitch_deg)  # pitch on the child pivot, no roll (Req 3.4)


## Emit footsteps while grounded and moving; reset the accumulator on stop so the first resumed
## footstep is a full interval away (Req 6.4).
func _accumulate_footsteps(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var moving := is_on_floor() and horizontal_speed > 0.1  # Req 6.1 threshold
	if not moving:
		_step_accum = 0.0  # Req 6.2 idle, 6.3 airborne, 6.4 reset on stop
		return
	var result := PlayerMath.footstep_accumulate(_step_accum, delta, footstep_interval)  # Req 6.6
	_step_accum = result["remainder"]
	for i in result["steps_crossed"]:
		footstep.emit()  # Req 6.1 cadence, 6.5 decoupled signal
