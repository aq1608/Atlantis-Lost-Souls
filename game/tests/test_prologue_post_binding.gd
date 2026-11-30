# Feature: prologue -- the corridor's post pass keeps its own binding through the real prologue flow
# (Task 14.3). The shot's PS1Viewport is built and freed by the real Prologue; the corridor
# PS1Viewport must still sample its own SubViewportA afterwards.
# Validates: Requirements 22.3, 22.4
extends "res://tests/prologue_flow_base.gd"

const POST_RECT_PATH: String = "SubViewportB/PostRect"
const SOURCE_PARAM: StringName = &"source_tex"
const SETTLE_FRAMES: int = 2


func _corridor_of(scene: Control) -> PS1Viewport:
	return scene.get_node("PS1Viewport") as PS1Viewport


func _post_material(vp: PS1Viewport) -> ShaderMaterial:
	var rect: ColorRect = vp.get_node(POST_RECT_PATH) as ColorRect
	return rect.material as ShaderMaterial


func _source_tex(vp: PS1Viewport) -> Texture2D:
	return _post_material(vp).get_shader_parameter(SOURCE_PARAM) as Texture2D


func _own_tex(vp: PS1Viewport) -> Texture2D:
	return (vp.content_root() as SubViewport).get_texture()


## The post material of the prologue's own shot viewport (live only during the shot).
func _shot_material(scene: Control) -> ShaderMaterial:
	var shot_vp: Variant = _prologue_of(scene).get("_viewport")
	assert_bool(is_instance_valid(shot_vp)).is_true()
	return _post_material(shot_vp as PS1Viewport)


func _settle() -> void:
	for i: int in range(SETTLE_FRAMES):
		await get_tree().process_frame


func _assert_binding_kept(
	scene: Control, before_mat: ShaderMaterial, before_tex: Texture2D, shot_mat: ShaderMaterial
) -> void:
	var vp: PS1Viewport = _corridor_of(scene)
	var tex: Texture2D = _source_tex(vp)
	assert_bool(_prologue_of(scene).is_open()).is_false()
	assert_object(tex).is_not_null()
	assert_bool(tex is ViewportTexture).is_true()
	assert_bool(tex == _own_tex(vp)).is_true()
	assert_bool(tex == before_tex).is_true()
	assert_bool(_post_material(vp) == before_mat).is_true()
	assert_bool(_post_material(vp) == shot_mat).is_false()
	assert_bool(is_instance_valid(vp.content_root())).is_true()


## Open the prologue, click the title, and return the shot's post material and the corridor's
## binding captured at the title (before the prologue begins) through the out array.
func _start_and_capture(scene: Control, into: Array) -> void:
	var vp: PS1Viewport = _corridor_of(scene)
	assert_bool(_source_tex(vp) == _own_tex(vp)).is_true()
	into.append(_post_material(vp))
	into.append(_source_tex(vp))
	_begin(scene)
	into.append(_shot_material(scene))
	assert_bool(_source_tex(vp) == _own_tex(vp)).is_true()


func test_corridor_binding_survives_the_natural_finish() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var kept: Array = []
	_start_and_capture(scene, kept)
	_advance(scene, PrologueInfo.TOTAL_S)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.DONE)
	await _settle()
	_assert_binding_kept(scene, kept[0], kept[1], kept[2])


func test_corridor_binding_survives_a_skip() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var kept: Array = []
	_start_and_capture(scene, kept)
	_advance(scene, 2.0)
	assert_int(_prologue_of(scene).stage()).is_equal(PrologueInfo.Stage.SINKING)
	_send(scene, _click())
	await _settle()
	_assert_binding_kept(scene, kept[0], kept[1], kept[2])


func test_corridor_binding_survives_an_esc_skip() -> void:
	var scene: Control = await _spawn_manual(false, true)
	var kept: Array = []
	_start_and_capture(scene, kept)
	_advance(scene, 2.0)
	_send(scene, _cancel_event())
	await _settle()
	_assert_binding_kept(scene, kept[0], kept[1], kept[2])
