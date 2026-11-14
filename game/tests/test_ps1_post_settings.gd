# Feature: ps1-post-process — PS1Settings post-field edge-case + isolation suite.
# Plain example tests (no fuzzers) for tasks 9.2 (clamp-on-write) and 9.3 (standalone load).
extends GdUnitTestSuite

## Path to the addon-internal PS1Settings resource script, loaded standalone (no
## game autoload or scene) to prove the post fields resolve inside the addon alone.
const SETTINGS_PATH := "res://addons/ps1_resurrect/ps1_settings.gd"


# Feature: ps1-post-process, Req 6.4: PS1Settings post fields clamp to nearest bound
## internal_resolution setter clamps each component to [1, 4096]: a component below
## the min snaps up to 1, a component above the max snaps down to 4096, independently.
func test_internal_resolution_clamps_each_component() -> void:
	var s := PS1Settings.new()
	s.internal_resolution = Vector2i(0, 99999)
	assert_int(s.internal_resolution.x).is_equal(1)
	assert_int(s.internal_resolution.y).is_equal(4096)
	s.internal_resolution = Vector2i(-5, 100)
	assert_int(s.internal_resolution.x).is_equal(1)
	assert_int(s.internal_resolution.y).is_equal(100)


# Feature: ps1-post-process, Req 6.4: PS1Settings post fields clamp to nearest bound
## quant_levels setter clamps to [2, 256]: values below the min snap up to 2 and
## values above the max snap down to 256.
func test_quant_levels_clamps_to_range() -> void:
	var s := PS1Settings.new()
	s.quant_levels = 1
	assert_int(s.quant_levels).is_equal(2)
	s.quant_levels = 999
	assert_int(s.quant_levels).is_equal(256)
	s.quant_levels = 0
	assert_int(s.quant_levels).is_equal(2)


# Feature: ps1-post-process, Req 6.4: PS1Settings post fields clamp to nearest bound
## dither_strength setter clamps to [0.0, 1.0]: a negative value snaps up to 0.0
## and a value above the max snaps down to 1.0.
func test_dither_strength_clamps_to_range() -> void:
	var s := PS1Settings.new()
	s.dither_strength = -0.5
	assert_float(s.dither_strength).is_equal_approx(0.0, 1.0e-6)
	s.dither_strength = 5.0
	assert_float(s.dither_strength).is_equal_approx(1.0, 1.0e-6)


# Feature: ps1-post-process, Req 6.4: PS1Settings post fields clamp to nearest bound
## dither_strength is independent of quant_levels (Req 6.2): changing quant_levels
## must not recompute dither_strength, so a user-set strength survives a later
## quant_levels change untouched.
func test_dither_strength_independent_of_quant_levels() -> void:
	var s := PS1Settings.new()
	s.dither_strength = 0.25
	s.quant_levels = 8
	assert_float(s.dither_strength).is_equal_approx(0.25, 1.0e-6)
	assert_int(s.quant_levels).is_equal(8)


# Feature: ps1-post-process, Req 6.5: PS1Settings post fields load standalone
## A fresh PS1Settings.new() constructed with no game autoload or scene exposes the
## documented post-field defaults, proving the addon resolves in isolation.
func test_post_fields_default_on_new() -> void:
	var s := PS1Settings.new()
	assert_bool(s.post_enabled).is_true()
	assert_int(s.internal_resolution.x).is_equal(320)
	assert_int(s.internal_resolution.y).is_equal(240)
	assert_bool(s.quant_enabled).is_true()
	assert_int(s.quant_levels).is_equal(32)
	assert_bool(s.dither_enabled).is_true()
	assert_float(s.dither_strength).is_equal_approx(1.0 / 31.0, 1.0e-6)


# Feature: ps1-post-process, Req 6.5: PS1Settings post fields load standalone
## Loading the script by addon path and instantiating it (no class_name lookup,
## no scene, no autoload) yields the same post-field defaults, showing the post
## fields resolve from the addon script alone.
func test_post_fields_default_on_standalone_load() -> void:
	var script := load(SETTINGS_PATH)
	var s: Resource = script.new()
	assert_bool(s.post_enabled).is_true()
	assert_int(s.internal_resolution.x).is_equal(320)
	assert_int(s.internal_resolution.y).is_equal(240)
	assert_bool(s.quant_enabled).is_true()
	assert_int(s.quant_levels).is_equal(32)
	assert_bool(s.dither_enabled).is_true()
	assert_float(s.dither_strength).is_equal_approx(1.0 / 31.0, 1.0e-6)
