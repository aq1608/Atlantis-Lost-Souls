# Feature: prologue-sound -- rain, sky flash and bolt in the sinking shot (Group C, 8.3, 14.11).
# The rain is a 2D CanvasLayer (no triangle); the flash touches a COPY of the Environment, sky and
# fog only; the window materials follow the deck light only.
extends GdUnitTestSuite

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const BEFORE_FLASH_S: float = 7.4
const FLASH_S: float = 7.55
const AFTER_FLASH_S: float = 8.0
const SAMPLE_STEP_S: float = 0.02
const SAMPLE_COUNT: int = 1001
const ON_EPSILON: float = 0.01


func _make_shot() -> SinkingShot:
	var shot: SinkingShot = auto_free(SHOT_SCENE.instantiate()) as SinkingShot
	add_child(shot)
	return shot


func _brightness(c: Color) -> float:
	return c.r + c.g + c.b


## Sky brightness above the unflashed sky, sampled through set_time over 0 to 20 s.
func _flash_samples(shot: SinkingShot) -> Array[float]:
	shot.set_time(0.0)
	var base: float = _brightness(shot.sky_color())
	var samples: Array[float] = []
	for i: int in range(SAMPLE_COUNT):
		shot.set_time(float(i) * SAMPLE_STEP_S)
		samples.append(_brightness(shot.sky_color()) - base)
	return samples


func test_rain_layer_is_a_canvas_layer_with_a_shader_rect() -> void:
	var shot: SinkingShot = _make_shot()
	var layer: RainLayer = shot.rain_layer()
	assert_object(layer).is_not_null()
	assert_bool(layer is CanvasLayer).is_true()
	assert_bool(layer.get_parent() == shot).is_true()
	var rect: ColorRect = layer.get_node("Rain") as ColorRect
	assert_object(rect).is_not_null()
	assert_bool(rect.material is ShaderMaterial).is_true()
	var code: String = RainLayer.RAIN_SHADER_CODE
	assert_bool(code.contains("uniform float strength")).is_true()
	assert_bool(code.contains("uniform float elapsed")).is_true()
	assert_bool(code.contains("TIME")).is_false()


func test_rain_is_visible_before_the_dive_and_hidden_after() -> void:
	var shot: SinkingShot = _make_shot()
	shot.set_time(2.0)
	assert_bool(shot.rain_layer().visible).is_true()
	assert_float(shot.rain_layer().strength()).is_greater(0.0)
	shot.set_time(SinkingMath.UNDERWATER_S - 0.1)
	assert_bool(shot.rain_layer().visible).is_true()
	assert_float(shot.rain_layer().strength()).is_greater(0.0)
	for t: float in [SinkingMath.UNDERWATER_S, SinkingMath.UNDERWATER_S + 0.1, 17.0]:
		shot.set_time(t)
		assert_bool(shot.rain_layer().visible).is_false()
		assert_float(shot.rain_layer().strength()).is_equal(0.0)


func test_rain_adds_no_triangle() -> void:
	var shot: SinkingShot = _make_shot()
	for t: float in [0.0, 2.0, 7.5, 9.0]:
		shot.set_time(t)
		assert_int(shot.triangle_total()).is_equal(794)
		assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
	assert_int(shot.triangle_counts().size()).is_equal(16)


func test_sky_brightens_at_the_flash_and_returns() -> void:
	var shot: SinkingShot = _make_shot()
	shot.set_time(BEFORE_FLASH_S)
	var before: Color = shot.sky_color()
	var fog_before: Color = shot.fog_color()
	shot.set_time(FLASH_S)
	assert_float(_brightness(shot.sky_color())).is_greater(_brightness(before))
	assert_float(_brightness(shot.fog_color())).is_greater(_brightness(fog_before))
	shot.set_time(AFTER_FLASH_S)
	assert_bool(shot.sky_color().is_equal_approx(before)).is_true()
	assert_bool(shot.fog_color().is_equal_approx(fog_before)).is_true()


func test_exactly_one_main_flash_and_a_smaller_flicker() -> void:
	var samples: Array[float] = _flash_samples(_make_shot())
	var peak: float = samples.max()
	assert_float(peak).is_greater(ON_EPSILON)
	var rising: int = 0
	var main_clusters: int = 0
	var second_peak: float = 0.0
	var in_main: bool = false
	for i: int in range(1, samples.size()):
		if samples[i] > ON_EPSILON and samples[i - 1] <= ON_EPSILON:
			rising += 1
	for value: float in samples:
		var is_main: bool = value >= peak * 0.9
		if is_main and not in_main:
			main_clusters += 1
		in_main = is_main
		if not is_main and value > second_peak:
			second_peak = value
	assert_int(main_clusters).is_equal(1)
	assert_int(rising).is_less_equal(2)
	assert_float(second_peak).is_greater(ON_EPSILON)
	assert_float(second_peak).is_less(peak)


func test_window_colours_ignore_the_flash() -> void:
	var shot: SinkingShot = _make_shot()
	shot.set_time(BEFORE_FLASH_S)
	var sky_before: Color = shot.sky_color()
	shot.set_time(FLASH_S)
	assert_bool(shot.sky_color().is_equal_approx(sky_before)).is_false()
	for d: int in range(SinkingMath.DECK_COUNT):
		var lit: float = SinkingMath.deck_light(d, FLASH_S)
		var expected: Color = SinkingShot.WINDOW_OUT_COLOR.lerp(SinkingShot.WINDOW_LIT_COLOR, lit)
		assert_bool(shot.window_color(d).is_equal_approx(expected)).is_true()


func test_deck_flicker_does_not_touch_sky_or_fog() -> void:
	var shot: SinkingShot = _make_shot()
	shot.set_time(0.0)
	var sky: Color = shot.sky_color()
	var fog: Color = shot.fog_color()
	# The deck flicker (7.5 to 8.0 s) overlaps the flash, so sky and fog must follow the lightning
	# value alone: with the flash at 0.0 they equal the base colours, at any time of the run.
	for i: int in range(100):
		var t: float = 7.0 + float(i) * 0.02
		shot.set_time(t)
		if SinkingMath.lightning(t) <= 0.0:
			assert_bool(shot.sky_color().is_equal_approx(sky)).is_true()
			assert_bool(shot.fog_color().is_equal_approx(fog)).is_true()
		else:
			var flash: Color = sky.lerp(SinkingShot.SKY_FLASH_COLOR, SinkingMath.lightning(t))
			assert_bool(shot.sky_color().is_equal_approx(flash)).is_true()


func test_environment_is_a_copy_per_shot() -> void:
	var first: SinkingShot = _make_shot()
	var world: WorldEnvironment = first.get_node("WorldEnvironment") as WorldEnvironment
	var probe: Node = auto_free(SHOT_SCENE.instantiate()) as Node
	var original: Environment = (probe.get_node("WorldEnvironment") as WorldEnvironment).environment
	var original_sky: Color = original.background_color
	assert_bool(world.environment != original).is_true()
	first.set_time(BEFORE_FLASH_S)
	var unflashed: Color = first.sky_color()
	first.set_time(FLASH_S)
	assert_bool(original.background_color.is_equal_approx(original_sky)).is_true()
	first.free()
	var second: SinkingShot = _make_shot()
	second.set_time(BEFORE_FLASH_S)
	assert_bool(second.sky_color().is_equal_approx(unflashed)).is_true()
	assert_bool(second.sky_color().is_equal_approx(original_sky)).is_true()


# Requirements 17.3, 21.1: the bolt shows only while the flash is at its main peak.
func test_bolt_is_visible_only_during_the_flash() -> void:
	var shot: SinkingShot = _make_shot()
	var bolt: Node3D = shot.get_node("Bolt") as Node3D
	for t: float in [7.5, 7.55]:
		shot.set_time(t)
		assert_bool(bolt.visible).is_true()
	for t: float in [7.0, 7.7, 8.0]:
		shot.set_time(t)
		assert_bool(bolt.visible).is_false()


# Requirements 17.3, 21.2: the last strip ends on the funnel top, inside the frame at 7.5 s.
func test_bolt_ends_on_the_funnel_top() -> void:
	var shot: SinkingShot = _make_shot()
	shot.set_time(SinkingMath.STRIKE_S)
	var bolt: Node3D = shot.get_node("Bolt") as Node3D
	var points: PackedVector3Array = SinkingMath.bolt_points()
	var strike: Vector3 = points[points.size() - 1]
	var funnel: Vector3 = (
		SinkingMath.ship_transform(SinkingMath.STRIKE_S) * SinkingMath.FUNNEL_TOP_LOCAL
	)
	assert_vector(strike).is_equal_approx(funnel, Vector3.ONE * 0.01)
	var strip: MeshInstance3D = bolt.get_child(bolt.get_child_count() - 1) as MeshInstance3D
	var quad: QuadMesh = strip.mesh as QuadMesh
	var end: Vector3 = strip.transform * Vector3(0.0, quad.size.y * 0.5, 0.0)
	assert_vector(end).is_equal_approx(strike, Vector3.ONE * 0.01)
	var camera: Camera3D = shot.get_node("Camera3D") as Camera3D
	assert_bool(camera.is_position_behind(strike)).is_false()
	var size: Vector2 = Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width")),
		float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	)
	var screen: Vector2 = camera.unproject_position(strike)
	assert_float(screen.x).is_between(0.0, size.x)
	assert_float(screen.y).is_between(0.0, size.y)


# Requirements 25.4, 25.5, 29.9: the seven uniforms follow SinkingMath; no horizon material.
func test_sea_uniforms_follow_the_clock() -> void:
	var shot: SinkingShot = _make_shot()
	var sea: ShaderMaterial = shot.sea_material()
	for t: float in [7.5, 8.0, 10.5, 12.0, 14.6, 16.0, 18.0]:
		shot.set_time(t)
		var amp: float = sea.get_shader_parameter("wave_amp")
		var crest: float = sea.get_shader_parameter("crest")
		var cap: float = sea.get_shader_parameter("cap_threshold")
		var surge: float = sea.get_shader_parameter("surge")
		var centres: Vector3 = sea.get_shader_parameter("breaker_a")
		var heights: Vector3 = sea.get_shader_parameter("breaker_h")
		assert_float(float(sea.get_shader_parameter("elapsed"))).is_equal_approx(t, 1e-6)
		assert_float(amp).is_equal_approx(SinkingMath.wave_amplitude(t), 1e-6)
		assert_float(crest).is_equal_approx(SinkingMath.crest_sharpness(t), 1e-6)
		assert_float(cap).is_equal_approx(SinkingMath.cap_threshold(t), 1e-6)
		assert_float(surge).is_equal_approx(SinkingMath.surge_height(0.0, t), 1e-6)
		for k: int in range(SinkingMath.BREAK_HIT_S.size()):
			assert_float(centres[k]).is_equal_approx(SinkingMath.breaker_centre_a(k, t), 1e-4)
			var want: float = SinkingMath.BREAK_HEIGHT_M[k] * SinkingMath.breaker_life(k, t)
			assert_float(heights[k]).is_equal_approx(want, 1e-6)
	assert_object(shot.find_child("Horizon", true, false)).is_null()
	var trough: Color = sea.get_shader_parameter("trough_color")
	var crest_color: Color = sea.get_shader_parameter("crest_color")
	assert_bool(trough.is_equal_approx(SinkingMath.SEA_TROUGH_COLOR)).is_true()
	assert_bool(crest_color.is_equal_approx(SinkingMath.SEA_CREST_COLOR)).is_true()


# Requirements 25.6, 25.7: each foam quad rests on the drawn (interpolated) sea, not below it.
func test_foam_is_never_below_the_drawn_sea() -> void:
	var shot: SinkingShot = _make_shot()
	for t: float in [8.5, 10.0, 12.0, 14.0, 16.0, 16.4]:
		shot.set_time(t)
		for i: int in range(SinkingMath.FOAM_COUNT):
			var pos: Vector3 = shot.foam_node(i).origin
			var floor_y: float = (
				SinkingMath.SURFACE_Y
				+ SinkingMath.sea_mesh_height(pos.x, pos.z, t)
				+ SinkingMath.FOAM_LIFT_M
			)
			assert_float(pos.y).is_greater_equal(floor_y - 1e-4)


# Requirement 25.9: the rougher sea adds no triangle.
func test_exterior_total_stays_794_with_the_swells() -> void:
	var shot: SinkingShot = _make_shot()
	for t: float in [0.0, 8.0, 10.5, 12.5, 14.5, 16.0, 18.0]:
		shot.set_time(t)
		assert_int(shot.triangle_total()).is_equal(794)
		assert_int(shot.triangle_total()).is_less_equal(SinkingMath.MAX_TRIANGLES)
