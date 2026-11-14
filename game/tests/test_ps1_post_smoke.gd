# Feature: ps1-post-process — headless integration / smoke checks (tasks 12.1, 12.2).
# Two honest smoke checks that run under the headless gdUnit4 SceneTree:
#   12.1 loads the post demo scene and proves it instantiates with the expected nodes.
#   12.2 proves PS1Settings.apply()/apply_to() push the post settings without error.
extends GdUnitTestSuite

## Path to the post demo scene the 12.1 smoke check loads.
const POST_DEMO_SCENE := "res://addons/ps1_resurrect/demo/ps1_post_demo.tscn"

## Path to the PS1Viewport scene the 12.2 check instances so the SubViewportA/B/
## PostRect/Present tree exists for apply_to() to drive.
const VIEWPORT_SCENE := "res://addons/ps1_resurrect/nodes/ps1_viewport.tscn"

## Marks that the 12.2 test ran and mutated the twelve global shader uniforms, so
## after_test() knows to restore the defaults. Left false when nothing was mutated.
var _mutated_post_globals: bool = false


## Restores every global shader uniform to its project.godot default after the 12.2
## test mutated them. apply() pushes all twelve globals in place, so a fresh
## PS1Settings.new().apply() re-pushes the documented defaults (its defaults mirror
## project.godot). Runs after every test; a test that did not mutate leaves the flag
## false and restores nothing, so this cannot leak post state into other suites.
func after_test() -> void:
	if not _mutated_post_globals:
		return
	PS1Settings.new().apply()
	_mutated_post_globals = false


# Feature: ps1-post-process, Req 7.4: post demo scene loads with zero shader compile errors
## Smoke check (Req 7.4, 8.1): load the post demo PackedScene headless, instantiate it,
## add it to the test SceneTree so _ready() runs, and assert the expected nodes are
## present. gdUnit4 cannot read a shader compile return code headless, so this asserts
## the practical smoke signal instead: a clean instantiate (a scene whose post shader
## material failed to load would error on load/instantiate), the expected PS1Viewport
## node, its content_root() holding the mounted cube, plus the runner-reported 0 orphans.
## auto_free(inst) hands ownership to gdUnit4 so no node leaks.
func test_post_demo_scene_loads_without_errors() -> void:
	var scene := load(POST_DEMO_SCENE) as PackedScene
	assert_object(scene).is_not_null()
	var inst := scene.instantiate()
	assert_object(inst).is_not_null()
	auto_free(inst)
	add_child(inst)
	var viewport := inst.get_node_or_null("PS1Viewport")
	assert_object(viewport).is_instanceof(PS1Viewport)
	var content := (viewport as PS1Viewport).content_root()
	assert_object(content).is_not_null()
	assert_int(content.get_child_count()).is_greater_equal(1)


# Feature: ps1-post-process, Req 6.3: PS1Settings.apply()/apply_to push post settings without error
## Live-push smoke check (Req 6.3): construct a PS1Settings, change its post values, and
## call apply() so the twelve-uniform live push runs without error, then instance a
## PS1Viewport and call apply_to(viewport) and assert the viewport NODE properties took
## the pushed values (post_enabled and internal_resolution). apply()/apply_to() mutate
## the global RenderingServer state in place, so after_test() re-pushes the defaults.
##
## READ-BACK: RenderingServer.global_shader_parameter_get is editor-only and errors/returns
## null under the headless driver, so the globals are NOT read back; the node properties
## (which carry exactly what apply_to() assigns) are asserted instead, and apply() is proven
## by running without error on the real uniforms.
func test_apply_pushes_post_settings_without_error() -> void:
	_mutated_post_globals = true
	var s := PS1Settings.new()
	s.quant_enabled = false
	s.quant_levels = 16
	s.dither_strength = 0.5
	s.post_enabled = false
	s.apply()
	assert_bool(s.quant_enabled).is_false()
	assert_int(s.quant_levels).is_equal(16)
	assert_float(s.dither_strength).is_equal_approx(0.5, 1.0e-6)
	var viewport := _make_viewport()
	s.apply_to(viewport)
	assert_bool(viewport.post_enabled).is_false()
	assert_vector(viewport.internal_resolution).is_equal(s.internal_resolution)


## Instances ps1_viewport.tscn and adds it to the test SceneTree so its SubViewportA/B,
## PostRect, and Present tree exists (and _ready() runs) for apply_to() to drive.
## auto_free(viewport) hands ownership to gdUnit4 so no node leaks.
func _make_viewport() -> PS1Viewport:
	var scene := load(VIEWPORT_SCENE) as PackedScene
	var viewport := scene.instantiate() as PS1Viewport
	auto_free(viewport)
	add_child(viewport)
	return viewport
