# Feature: prologue
# Validates: Requirements 22.1, 22.2
extends GdUnitTestSuite

const VIEWPORT_SCENE: String = "res://addons/ps1_resurrect/nodes/ps1_viewport.tscn"


func _make_viewport() -> PS1Viewport:
	var scene: PackedScene = load(VIEWPORT_SCENE) as PackedScene
	var vp: PS1Viewport = auto_free(scene.instantiate()) as PS1Viewport
	add_child(vp)
	return vp


func _post_material(vp: PS1Viewport) -> ShaderMaterial:
	var rect: ColorRect = (
		vp.content_root().get_parent().get_node("SubViewportB/PostRect") as ColorRect
	)
	return rect.material as ShaderMaterial


func _source_tex(vp: PS1Viewport) -> Texture2D:
	return _post_material(vp).get_shader_parameter("source_tex") as Texture2D


func _own_tex(vp: PS1Viewport) -> Texture2D:
	return (vp.content_root() as SubViewport).get_texture()


func test_two_viewports_have_different_post_materials() -> void:
	var a: PS1Viewport = _make_viewport()
	var b: PS1Viewport = _make_viewport()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(_post_material(a)).is_not_null()
	assert_bool(_post_material(a) == _post_material(b)).is_false()


func test_each_viewport_binds_its_own_texture() -> void:
	var a: PS1Viewport = _make_viewport()
	var b: PS1Viewport = _make_viewport()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(_source_tex(a) == _own_tex(a)).is_true()
	assert_bool(_source_tex(b) == _own_tex(b)).is_true()
	assert_bool(_own_tex(a) == _own_tex(b)).is_false()
	var b_tex: Texture2D = _source_tex(b)
	remove_child(a)
	a.free()
	await get_tree().process_frame
	assert_bool(_source_tex(b) == b_tex).is_true()
	assert_bool(_source_tex(b) == _own_tex(b)).is_true()
