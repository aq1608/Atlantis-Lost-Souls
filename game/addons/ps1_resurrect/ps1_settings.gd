class_name PS1Settings
extends Resource
## All PS1 quirk toggles and tuning values. apply() pushes them to the global shader uniforms.
## Defaults mirror the [shader_globals] values in project.godot, so a fresh PS1Settings plus
## apply() reproduces the project's starting look. Clamping lives in each numeric setter so an
## out-of-range assignment (inspector, code, or UI) is corrected the moment it is written.

@export var snap_enabled: bool = true

@export var snap_resolution: Vector2 = Vector2(320, 240):
	set(value):
		snap_resolution = Vector2(clampf(value.x, 1.0, 4096.0), clampf(value.y, 1.0, 4096.0))

@export var affine_enabled: bool = true

@export var fog_enabled: bool = true

@export var fog_color: Color = Color(0.03, 0.035, 0.04, 1.0):
	set(value):
		fog_color = Color(
			clampf(value.r, 0.0, 1.0),
			clampf(value.g, 0.0, 1.0),
			clampf(value.b, 0.0, 1.0),
			clampf(value.a, 0.0, 1.0)
		)

@export var fog_near: float = 2.0:
	set(value):
		fog_near = clampf(value, 0.0, 100000.0)

@export var fog_far: float = 15.0:
	set(value):
		fog_far = clampf(value, 0.0, 100000.0)


## Push all seven clamped values to the matching global shader uniforms. This is the only place
## that touches the GPU; the rendering server hands the new values to every PS1 material on the
## next rendered frame, so live toggling updates the whole scene at once.
func apply() -> void:
	RenderingServer.global_shader_parameter_set("ps1_snap_enabled", snap_enabled)
	RenderingServer.global_shader_parameter_set("ps1_snap_resolution", snap_resolution)
	RenderingServer.global_shader_parameter_set("ps1_affine_enabled", affine_enabled)
	RenderingServer.global_shader_parameter_set("ps1_fog_enabled", fog_enabled)
	RenderingServer.global_shader_parameter_set("ps1_fog_color", fog_color)
	RenderingServer.global_shader_parameter_set("ps1_fog_near", fog_near)
	RenderingServer.global_shader_parameter_set("ps1_fog_far", fog_far)
