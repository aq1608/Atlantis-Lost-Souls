class_name RainLayer
extends CanvasLayer
## Rain for the sinking shot: a 2D overlay inside the shot's 320x240 SubViewport, so it goes
## through the PS1 post pass and adds no 3D triangle. One flat colour, one alpha, hard edges and a
## fixed slant. The fall is a function of `elapsed` only (no TIME, no randomness across frames).

const RAIN_SHADER_CODE: String = """
shader_type canvas_item;
uniform float strength = 0.0;
uniform float elapsed = 0.0;
uniform vec2 grid = vec2(320.0, 240.0);
uniform float slant = 0.35;
uniform vec4 rain_color : source_color = vec4(0.62, 0.70, 0.80, 0.5);
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void fragment() {
	float column = floor(UV.x * grid.x + UV.y * grid.y * slant);
	float speed = mix(0.9, 1.7, hash(column));
	float fall = fract(UV.y - elapsed * speed + hash(column + 7.0));
	bool lit = fall < 0.10 && hash(column + 13.0) < 0.20 * strength;
	COLOR = lit ? rain_color : vec4(0.0);
}
"""

var _strength: float = 0.0
var _elapsed: float = 0.0
var _material: ShaderMaterial


func _ready() -> void:
	layer = 1
	var shader: Shader = Shader.new()
	shader.code = RAIN_SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	var rect: ColorRect = ColorRect.new()
	rect.name = "Rain"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _material
	add_child(rect)
	_push_state()


## Sets the rain strength (0.0 to 1.0). The layer is hidden when it is 0.0 or below.
func set_strength(strength: float) -> void:
	_strength = strength
	_push_state()


## Sets the time that drives the fall. Same time, same picture.
func set_elapsed(t: float) -> void:
	_elapsed = t
	_push_state()


func strength() -> float:
	return _strength


func _push_state() -> void:
	visible = _strength > 0.0
	if _material == null:
		return
	_material.set_shader_parameter("strength", _strength)
	_material.set_shader_parameter("elapsed", _elapsed)
