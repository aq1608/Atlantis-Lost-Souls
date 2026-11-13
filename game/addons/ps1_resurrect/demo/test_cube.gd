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

@onready var _cube: MeshInstance3D = $Cube
@onready var _camera: Camera3D = $Camera3D
@onready var _light: DirectionalLight3D = $DirectionalLight3D


func _ready() -> void:
	_check_cube_present()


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