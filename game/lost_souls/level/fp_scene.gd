extends Control
## Top-level first-person scene. Owns window-level concerns: instances a PS1Viewport, mounts the
## player and gray box room under its public content_root() (never the private SubViewportA path,
## Req 8.5), applies a PS1Settings resource (Req 8.3), owns mouse capture on focus/click/Esc
## (Req 4), and forwards mouse-look plus the 1-6 quirk toggles through _input (Req 3, 8.4).
## Scene-local, so no class_name. Reaches the addon only through PS1Viewport / PS1Settings.

const PLAYER: PackedScene = preload("res://lost_souls/player/player.tscn")
const ROOM: PackedScene = preload("res://lost_souls/level/gray_box_room.tscn")

@export var settings: PS1Settings

var _player: Player

@onready var _viewport: PS1Viewport = $PS1Viewport


func _ready() -> void:
	if settings == null:
		settings = PS1Settings.new()  # default, so the scene never errors on a missing resource
	var root: Node = _viewport.content_root()  # public API, not $PS1Viewport/SubViewportA (Req 8.5)
	root.add_child(ROOM.instantiate())  # gray box room under SubViewport A (Req 8.1)
	_player = PLAYER.instantiate() as Player
	_player.position = Vector3(0.0, 1.0, 0.0)  # spawn above the y=0 floor so the capsule never clips
	root.add_child(_player)
	settings.apply_to(_viewport)  # internal_resolution + post_enabled + 12 global uniforms (Req 8.3)
	_capture_mouse(true)  # Player_Camera is current=true, so SubViewport A renders it (Req 8.2, 4.1)


func _capture_mouse(on: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_capture_mouse(true)  # native: captures now; web: lock engages on first click (Req 4.1, 4.3)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_capture_mouse(false)  # Req 4.2


## _input (not _unhandled_input): the PS1Viewport's full-window Controls consume mouse events first,
## so mouse-look, click-to-capture, and the toggle keys are all reliably handled here.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player.apply_look((event as InputEventMouseMotion).relative)  # Req 3.1, 3.5, 4.4
	elif _handle_capture(event):
		pass  # click-to-capture or Esc release handled (Req 4.3, 4.4)
	else:
		_flip_quirk(event)  # 1-6 live quirk toggles (Req 8.4)


## Click-to-capture (web pointer lock needs a click gesture) and Esc release. Returns true when it
## handled the event so _input does not also treat it as a quirk toggle.
func _handle_capture(event: InputEvent) -> bool:
	if (
		event is InputEventMouseButton
		and (event as InputEventMouseButton).pressed
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	):
		_capture_mouse(true)  # Req 4.3 web pointer-lock needs a click gesture
		return true
	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_capture_mouse(false)  # desktop release; browsers also exit lock on Esc (Req 4.4)
		return true
	return false


## Flip the matching PS1Settings boolean on keys 1-6 and re-apply so the PS1 look updates live
## within a frame without a reload (Req 8.4). Reuses the addon's demo actions; adds no new logic.
func _flip_quirk(event: InputEvent) -> void:
	if event.is_action_pressed("ps1_toggle_snap"):
		settings.snap_enabled = not settings.snap_enabled
	elif event.is_action_pressed("ps1_toggle_affine"):
		settings.affine_enabled = not settings.affine_enabled
	elif event.is_action_pressed("ps1_toggle_fog"):
		settings.fog_enabled = not settings.fog_enabled
	elif event.is_action_pressed("ps1_toggle_post"):
		settings.post_enabled = not settings.post_enabled
	elif event.is_action_pressed("ps1_toggle_quant"):
		settings.quant_enabled = not settings.quant_enabled
	elif event.is_action_pressed("ps1_toggle_dither"):
		settings.dither_enabled = not settings.dither_enabled
	else:
		return
	settings.apply_to(_viewport)
