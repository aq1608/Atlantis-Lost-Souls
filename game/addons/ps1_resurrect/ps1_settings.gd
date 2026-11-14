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

## Post-process quirks (color banding + dithering) and the low-resolution render target.
## internal_resolution drives the SubViewport size; the rest push to global shader uniforms.
## dither_strength is independent of quant_levels: the 1/31 default is only a starting value.
@export var post_enabled: bool = true

@export var internal_resolution: Vector2i = Vector2i(320, 240):
	set(value):
		internal_resolution = Vector2i(clampi(value.x, 1, 4096), clampi(value.y, 1, 4096))

@export var quant_enabled: bool = true

@export var quant_levels: int = 32:
	set(value):
		quant_levels = clampi(value, 2, 256)

@export var dither_enabled: bool = true

@export var dither_strength: float = 1.0 / 31.0:
	set(value):
		dither_strength = clampf(value, 0.0, 1.0)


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
	RenderingServer.global_shader_parameter_set("ps1_post_enabled", post_enabled)
	RenderingServer.global_shader_parameter_set("ps1_quant_enabled", quant_enabled)
	RenderingServer.global_shader_parameter_set("ps1_quant_levels", float(quant_levels))
	RenderingServer.global_shader_parameter_set("ps1_dither_enabled", dither_enabled)
	RenderingServer.global_shader_parameter_set("ps1_dither_strength", dither_strength)


## Push the viewport-only properties (internal_resolution, post_enabled) onto the given
## PS1Viewport, then apply() so the global shader uniforms match. Referencing only the
## addon-internal PS1Viewport keeps the addon free of game-code dependencies.
func apply_to(viewport: PS1Viewport) -> void:
	viewport.internal_resolution = internal_resolution
	viewport.post_enabled = post_enabled
	apply()
