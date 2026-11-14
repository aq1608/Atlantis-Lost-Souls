# Feature: ps1-renderer-core — PS1Settings example test suite.
# Plain example tests (not fuzzed): clamp-on-write bounds (task 7.2) and
# standalone construction with default values (task 7.3). No apply() call here
# so no global shader state is touched — apply() is covered by task 10.2.
extends GdUnitTestSuite

## Script resource path for the standalone-load test. Loading this directly
## proves PS1Settings resolves and instantiates with no game autoload or scene.
const PS1_SETTINGS_PATH := "res://addons/ps1_resurrect/ps1_settings.gd"


# Feature: ps1-renderer-core, Req 6.4: PS1Settings clamps to nearest bound
## snap_resolution components clamp to [1, 4096]: below min snaps up to 1,
## above max snaps down to 4096. Clamping lives in the setter, so reading the
## property back after an out-of-range write returns the clamped value.
func test_snap_resolution_clamps_to_nearest_bound() -> void:
	var s := PS1Settings.new()
	s.snap_resolution = Vector2(0, 99999)
	assert_vector(s.snap_resolution).is_equal(Vector2(1, 4096))
	s.snap_resolution = Vector2(-5, 2)
	assert_vector(s.snap_resolution).is_equal(Vector2(1, 2))


# Feature: ps1-renderer-core, Req 6.4: PS1Settings clamps to nearest bound
## fog_color channels clamp to [0.0, 1.0]: an over-max channel snaps down to
## 1.0, an under-min channel snaps up to 0.0, an in-range channel is unchanged.
func test_fog_color_clamps_to_nearest_bound() -> void:
	var s := PS1Settings.new()
	s.fog_color = Color(2, -1, 0.5, 3)
	assert_object(s.fog_color).is_equal(Color(1, 0, 0.5, 1))


# Feature: ps1-renderer-core, Req 6.4: PS1Settings clamps to nearest bound
## fog_near clamps to [0.0, 100000.0]: below min snaps up to 0.0, above max
## snaps down to 100000.0.
func test_fog_near_clamps_to_nearest_bound() -> void:
	var s := PS1Settings.new()
	s.fog_near = -10
	assert_float(s.fog_near).is_equal(0.0)
	s.fog_near = 200000
	assert_float(s.fog_near).is_equal(100000.0)


# Feature: ps1-renderer-core, Req 6.4: PS1Settings clamps to nearest bound
## fog_far clamps to [0.0, 100000.0]: below min snaps up to 0.0, above max
## snaps down to 100000.0.
func test_fog_far_clamps_to_nearest_bound() -> void:
	var s := PS1Settings.new()
	s.fog_far = -1
	assert_float(s.fog_far).is_equal(0.0)
	s.fog_far = 999999
	assert_float(s.fog_far).is_equal(100000.0)


# Feature: ps1-renderer-core, Req 6.5: PS1Settings loads standalone with no game dependency
## PS1Settings constructs via its class_name in isolation (no game autoload or
## scene) and exposes the [shader_globals] defaults unchanged.
func test_settings_loads_standalone_with_defaults() -> void:
	var s := PS1Settings.new()
	assert_object(s).is_not_null()
	assert_bool(s.snap_enabled).is_true()
	assert_vector(s.snap_resolution).is_equal(Vector2(320, 240))
	assert_bool(s.affine_enabled).is_true()
	assert_bool(s.fog_enabled).is_true()
	assert_object(s.fog_color).is_equal(Color(0.03, 0.035, 0.04, 1))
	assert_float(s.fog_near).is_equal(2.0)
	assert_float(s.fog_far).is_equal(15.0)


# Feature: ps1-renderer-core, Req 6.5: PS1Settings loads standalone with no game dependency
## Loading the script resource directly by path and instantiating it proves the
## addon resolves standalone — no game symbol or scene is required to use it.
func test_settings_script_loads_directly_from_path() -> void:
	var script: GDScript = load(PS1_SETTINGS_PATH)
	assert_object(script).is_not_null()
	var s: Resource = script.new()
	assert_object(s).is_not_null()
	assert_vector(s.snap_resolution).is_equal(Vector2(320, 240))
	assert_float(s.fog_near).is_equal(2.0)
	assert_float(s.fog_far).is_equal(15.0)
