extends Node
## Post-process demo driver. Scene-local (see tech.md): only ps1_post_demo.tscn uses it
## and nothing references it by type, so it intentionally declares no class_name.
##
## The 3D cube content (reused from test_cube.tscn) is parented under the PS1Viewport's
## content_root() in the scene, so it renders into the internal SubViewport and is shown
## through the low-res + dither + quantize post pass. This script verifies the pieces are
## present for diagnosis (Req 7.5) and drives the live post/quant/dither toggles (keys 4/5/6).

## Live settings instance. Starts from PS1Settings defaults (post/quant/dither on, 320x240)
## and is the single source of truth for the demo's toggles; _unhandled_input flips its
## booleans and re-applies so a change lands within one rendered frame with no scene reload.
##
## Exactly one PS1Settings owns the twelve global shader uniforms: this post demo. The embedded
## cube content (test_cube.gd) detects it is parented under PS1Viewport and yields -- it neither
## pushes its own settings nor grabs input -- so the two owners never fight over the globals.
var _settings: PS1Settings = PS1Settings.new()

@onready var _viewport: PS1Viewport = $PS1Viewport


func _ready() -> void:
	_check_present()
	# Seed the viewport (internal_resolution + post_enabled) and the global shader uniforms
	# from the settings defaults so the demo opens with all three post quirks active.
	_settings.apply_to(_viewport)


## Live toggles via the Input Map (Req 6.3, 7.3), all driven by this single PS1Settings owner:
##   1 = snap, 2 = affine, 3 = fog, 4 = post, 5 = quant, 6 = dither.
## Each key maps to an action in [input] (ps1_toggle_snap / _affine / _fog / _post / _quant /
## _dither); input flows only through these action names -- no KEY_* scancodes are hardcoded.
## The embedded cube does NOT grab input, so all six toggles land here and re-applying pushes
## the change to the global uniforms within one rendered frame with no scene reload. The root
## Node receives window input, so _unhandled_input runs even though the content sits in a
## plain SubViewport.
func _unhandled_input(event: InputEvent) -> void:
	if _flip_for_action(event):
		_settings.apply_to(_viewport)


## Flips the PS1Settings boolean matching the pressed action and returns true if a known toggle
## fired, false otherwise. Keeps _unhandled_input short and under the 40-line rule.
func _flip_for_action(event: InputEvent) -> bool:
	if event.is_action_pressed("ps1_toggle_snap"):
		_settings.snap_enabled = not _settings.snap_enabled
	elif event.is_action_pressed("ps1_toggle_affine"):
		_settings.affine_enabled = not _settings.affine_enabled
	elif event.is_action_pressed("ps1_toggle_fog"):
		_settings.fog_enabled = not _settings.fog_enabled
	elif event.is_action_pressed("ps1_toggle_post"):
		_settings.post_enabled = not _settings.post_enabled
	elif event.is_action_pressed("ps1_toggle_quant"):
		_settings.quant_enabled = not _settings.quant_enabled
	elif event.is_action_pressed("ps1_toggle_dither"):
		_settings.dither_enabled = not _settings.dither_enabled
	else:
		return false
	return true


## Req 7.5: keep the content present and diagnosable. The 3D content is mounted in the
## scene under content_root(); we only report here, never free or hide it, so a post-shader
## compile failure still leaves the cube visible for debugging.
func _check_present() -> void:
	if _viewport == null:
		push_error("PS1 post demo: PS1Viewport missing; nothing to present.")
		return
	var root := _viewport.content_root()
	if root == null or root.get_child_count() == 0:
		push_warning("PS1 post demo: no 3D content mounted under content_root().")
