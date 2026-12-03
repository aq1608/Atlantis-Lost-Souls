# Feature: prologue -- sea underside: no moon band, dimmed albedo (Task 13.5, Req 21.16).
extends GdUnitTestSuite

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const BACK_FACE_DIM_MAX: float = 0.35
const BAND_BRANCH: String = "float band = FRONT_FACING ? moon_band : 0.0;"
const BASE_BRANCH: String = (
	"vec3 base = FRONT_FACING ? albedo_color.rgb : " + "albedo_color.rgb * back_face_dim;"
)

const EXTERIOR_BASE_BRANCH: String = (
	"vec3 base = FRONT_FACING ? sea_rgb : " + "sea_rgb * back_face_dim;"
)


func _make_shot() -> SinkingShot:
	var shot: SinkingShot = auto_free(SHOT_SCENE.instantiate()) as SinkingShot
	add_child(shot)
	return shot


func _material_of(shot: SinkingShot, node_name: String) -> ShaderMaterial:
	var node: MeshInstance3D = shot.find_child(node_name, true, false) as MeshInstance3D
	assert_object(node).is_not_null()
	return node.mesh.material as ShaderMaterial


## True when the fragment code zeroes the band on the back face (and the emission uses that band)
## and multiplies the back-face albedo by back_face_dim.
func _has_back_face_branch(code: String) -> bool:
	var band_re: RegEx = RegEx.create_from_string(
		"band\\s*=\\s*FRONT_FACING\\s*\\?\\s*\\w+\\s*:\\s*0\\.0\\s*;"
	)
	var base_re: RegEx = RegEx.create_from_string(
		"=\\s*FRONT_FACING\\s*\\?[^;:]*:[^;]*\\*\\s*back_face_dim\\s*;"
	)
	var emission_uses_band: bool = false
	for line: String in code.split("\n"):
		if line.contains("EMISSION") and line.contains("* band") and not line.contains("moon_band"):
			emission_uses_band = true
	return (
		code.contains("uniform float back_face_dim")
		and band_re.search(code) != null
		and base_re.search(code) != null
		and emission_uses_band
	)


func test_sea_shader_has_the_back_face_branch() -> void:
	var code: String = SinkingShot.SEA_SHADER_CODE
	assert_bool(code.contains("FRONT_FACING")).is_true()
	assert_bool(_has_back_face_branch(code)).is_true()
	assert_bool(code.contains("cull_disabled")).is_true()
	# The guard must fail on a copy of the shader without the branch.
	var injected: String = code.replace(BAND_BRANCH, "float band = moon_band;")
	injected = injected.replace(BASE_BRANCH, "vec3 base = albedo_color.rgb;")
	assert_bool(injected == code).is_false()
	assert_bool(_has_back_face_branch(injected)).is_false()
	# The exterior sea keeps the same branch on its tinted base colour.
	var exterior: String = SinkingShot.exterior_sea_code()
	assert_bool(exterior.contains("cull_disabled")).is_true()
	assert_bool(_has_back_face_branch(exterior)).is_true()
	var broken: String = exterior.replace(BAND_BRANCH, "float band = moon_band;")
	broken = broken.replace(EXTERIOR_BASE_BRANCH, "vec3 base = sea_rgb;")
	assert_bool(broken == exterior).is_false()
	assert_bool(_has_back_face_branch(broken)).is_false()


func test_back_face_dim_is_at_most_035() -> void:
	assert_float(SinkingShot.BACK_FACE_DIM).is_less_equal(BACK_FACE_DIM_MAX)
	var shot: SinkingShot = _make_shot()
	for node_name: String in ["Sea"]:
		var mat: ShaderMaterial = _material_of(shot, node_name)
		var value: float = mat.get_shader_parameter("back_face_dim") as float
		assert_float(value).is_equal(SinkingShot.BACK_FACE_DIM)
		assert_float(value).is_less_equal(BACK_FACE_DIM_MAX)


func test_front_face_still_has_the_moon_band() -> void:
	var shot: SinkingShot = _make_shot()
	var shader: Shader = _material_of(shot, "Sea").shader
	var code: String = shader.code
	assert_bool(code.contains("ALBEDO = mix(base, moon_color.rgb, band)")).is_true()
	assert_bool(code.contains("moon_color.rgb * band")).is_true()
	assert_bool(code.contains("? moon_band :")).is_true()
