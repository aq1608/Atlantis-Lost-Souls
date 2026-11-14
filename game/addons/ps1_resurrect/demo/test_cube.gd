extends Node3D
## Demo driver for the PS1 surface shader test cube.
##
## Scene-local script (see tech.md): only test_cube.tscn uses it and nothing
## references it by type, so it intentionally declares no class_name.
##
## The ShaderMaterial is authored in test_cube.tscn (inspector-visible and
## data-driven), so this script does NOT rebuild it. It only verifies the
## geometry is present for diagnosis (Req 7.5) and slowly rotates the cube so
## the PS1 vertex jitter visibly wobbles as the cube turns.

## Cube spin speed. Slow, so the vertex-snap wobble reads clearly.
const SPIN_DEGREES_PER_SECOND := 10.0

## Live settings driving the scene. Its defaults mirror the [shader_globals] defaults, so applying
## a fresh instance leaves the look unchanged but now routes the quirks through PS1Settings.
##
## Exactly one PS1Settings may own the twelve global shader uniforms at a time. When this cube is
## embedded under a PS1Viewport (the post demo), that demo is the owner: this script yields and
## neither applies its own settings nor grabs input, so the two instances never fight. Standalone
## (test_cube.tscn) this cube is the sole owner and behaves exactly as before.
var _settings: PS1Settings = PS1Settings.new()

@onready var _cube: MeshInstance3D = $Cube
@onready var _camera: Camera3D = $Camera3D
@onready var _light: DirectionalLight3D = $DirectionalLight3D


func _ready() -> void:
	_check_cube_present()
	# Start from the settings defaults so the quirks are driven through PS1Settings (Req 6.3, 7.4).
	# When embedded under a PS1Viewport, the post demo owns the globals, so this cube yields.
	if not _is_embedded():
		_settings.apply()


## True when this cube is parented (at any depth) under a PS1Viewport, i.e. the post demo owns
## the global uniforms and input. Standalone (test_cube.tscn) this returns false and the cube
## keeps its original behavior.
func _is_embedded() -> bool:
	var n := get_parent()
	while n != null:
		if n is PS1Viewport:
			return true
		n = n.get_parent()
	return false


## Keeps the Req 7.5 contract: the cube geometry must stay visible even if the
## material is missing or failed, so a problem is diagnosable. We only report
## here; we never free, hide, or rebuild the cube.
func _check_cube_present() -> void:
	if _cube == null or _cube.mesh == null:
		push_error("PS1 test cube: Cube mesh is missing; nothing to show.")
		return
	if _cube.material_override == null:
		push_warning("PS1 test cube: no material_override; cube renders untextured.")


func _process(delta: float) -> void:
	if _cube == null:
		return
	# Rotate about Y so every side face passes the camera and the snap wobbles.
	_cube.rotate_y(deg_to_rad(SPIN_DEGREES_PER_SECOND) * delta)


## Live PS1 quirk toggles, read through the Input Map (never hardcoded keys; see tech.md).
## Key bindings live in project.godot [input]:
##   ps1_toggle_snap -> 1, ps1_toggle_affine -> 2, ps1_toggle_fog -> 3 (physical keycodes).
## Flipping a boolean then calling apply() pushes the new value to the global uniforms, so the
## cube's look changes within one rendered frame with no scene reload (Req 6.3, 7.4).
func _unhandled_input(event: InputEvent) -> void:
	# Embedded under a PS1Viewport the post demo owns input; yield so the two owners don't fight.
	if _is_embedded():
		return
	if event.is_action_pressed("ps1_toggle_snap"):
		_settings.snap_enabled = not _settings.snap_enabled
	elif event.is_action_pressed("ps1_toggle_affine"):
		_settings.affine_enabled = not _settings.affine_enabled
	elif event.is_action_pressed("ps1_toggle_fog"):
		_settings.fog_enabled = not _settings.fog_enabled
	else:
		return
	_settings.apply()
