class_name SinkingShot
extends Node3D
## The capsize shot (Requirement 20): primitive meshes, ps1_surface materials, one inline sea
## shader, one pure pose. Built in _ready(). No Light3D is added except the scene's Moon: the lit
## windows and the village are bright albedo, and each deck's window material dims with the deck.

const SURFACE_SHADER: Shader = preload("res://addons/ps1_resurrect/shaders/ps1_surface.gdshader")
const BUBBLE_COUNT: int = SinkingMath.BUBBLE_COUNT
const FOAM_COUNT: int = SinkingMath.FOAM_COUNT
const VILLAGE_COUNT: int = 8
const WINDOWS_PER_SIDE: int = 5
const GROUND_SIZE_M: float = 240.0
const SEA_SIZE_M: float = SinkingMath.SEA_SIZE_M
const CAMERA_FAR_M: float = 500.0
## The Sea_Grid is a 1 by 1 PlaneMesh with 14 by 6 cells; the shader maps each vertex to a node.
const SEA_SUBDIVIDE_WIDTH: int = 13
const SEA_SUBDIVIDE_DEPTH: int = 5
const SEA_FOG_MIX: float = 0.35
## The grid is stretched in the shader, so the culling box is set by hand.
const SEA_AABB: AABB = AABB(Vector3(-300.0, -15.0, -300.0), Vector3(600.0, 40.0, 600.0))

## Night colours: desaturated, every channel at most 0.85, no bright red or yellow.
const HULL_COLOR: Color = Color(0.09, 0.14, 0.32)
const DECK_COLOR: Color = Color(0.62, 0.64, 0.68)
const BOAT_COLOR: Color = Color(0.62, 0.30, 0.10)
const FUNNEL_COLOR: Color = Color(0.10, 0.12, 0.20)
const WINDOW_LIT_COLOR: Color = Color(0.84, 0.60, 0.30)
const WINDOW_OUT_COLOR: Color = Color(0.03, 0.03, 0.04)
const FOAM_COLOR: Color = Color(0.80, 0.84, 0.88)
const CLIFF_BASE_COLOR: Color = Color(0.10, 0.12, 0.16)
const VILLAGE_COLOR: Color = Color(0.70, 0.50, 0.22)
const STONE_COLOR: Color = Color(0.50, 0.53, 0.57)
const SEABED_COLOR: Color = Color(0.16, 0.18, 0.20)
const BUBBLE_COLOR: Color = Color(0.45, 0.58, 0.70)
const BOLT_COLOR: Color = Color(0.85, 0.88, 0.85)

## Hull box 24 x 3.6 x 4 plus a 4 m bow prism: 28 m long, 4 m wide, bow at +X. The hull centre
## sits above the waterline so about 2.4 m of navy shows above the sea.
const HULL_SIZE: Vector3 = Vector3(24.0, 3.6, 4.0)
const HULL_CENTRE_Y: float = 0.6
const HULL_CENTRE_X: float = -2.0
const DECK_LENGTHS: Array[float] = [20.0, 18.0, 16.0, 14.0]
const DECK_WIDTHS: Array[float] = [3.6, 3.4, 3.2, 3.0]
const DECK_HEIGHT: float = 0.7
const DECK_CENTRE_X: float = -3.0
const BOAT_X: Array[float] = [-9.0, -6.0, -3.0, 0.0, 3.0]

## One cliff box per entry: arc angle, yaw wobble, height (low_h + up_h), width.
const CLIFF_STACKS: Array[Dictionary] = [
	{
		"angle": 190.0,
		"r": 80.0,
		"yaw_low": 6.0,
		"yaw_up": -9.0,
		"low_h": 22.0,
		"up_h": 14.0,
		"w": 30.0
	},
	{
		"angle": 205.0,
		"r": 55.0,
		"yaw_low": -8.0,
		"yaw_up": 11.0,
		"low_h": 24.0,
		"up_h": 10.0,
		"w": 34.0
	},
	{
		"angle": 225.0,
		"r": 110.0,
		"yaw_low": 10.0,
		"yaw_up": -5.0,
		"low_h": 21.0,
		"up_h": 18.0,
		"w": 32.0
	},
	{
		"angle": 245.0,
		"r": 80.0,
		"yaw_low": -5.0,
		"yaw_up": 12.0,
		"low_h": 23.0,
		"up_h": 13.0,
		"w": 30.0
	},
]

## Stars: arc angle (same convention as the cliffs) and elevation from the camera at 0.0 s.
## They sit STAR_RADIUS_M from the ship axis, above every cliff top, and face the camera.
const STAR_COUNT: int = 5
const STAR_RADIUS_M: float = 45.0
const STAR_COLOR: Color = Color(0.85, 0.85, 0.80)
const STAR_ANGLES_DEG: Array[float] = [200.0, 212.0, 225.0, 238.0, 250.0]
const STAR_ELEVATIONS_DEG: Array[float] = [14.0, 10.0, 17.0, 12.0, 9.0]
const VILLAGE_PER_STACK: Array[int] = [2, 2, 2, 2]

## Column placement on the seabed (x, z). Heights are set in _build_city().
const COLUMNS: Array[Vector2] = [
	Vector2(-10.0, 7.0),
	Vector2(-4.0, 9.0),
	Vector2(5.0, 8.0),
	Vector2(11.0, 6.0),
	Vector2(-8.0, -8.0),
]

## Albedo multiplier on the underside of the sea (the back face has no moon band).
const BACK_FACE_DIM: float = 0.25

## Sky and fog colour at the peak of the lightning (weather only; windows never read it).
const SKY_FLASH_COLOR: Color = Color(0.28, 0.34, 0.46)
const FOG_FLASH_COLOR: Color = Color(0.80, 0.86, 0.94)

## The sea: the addon's snap and fog lines, a vertex wave from `elapsed` (no TIME, so the shot is
## deterministic), a Moon strip, double-sided. wave_amp mirrors SinkingMath.wave_height.
const SEA_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, fog_disabled;
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;
uniform float elapsed = 0.0;
uniform float wave_amp = 0.4;
uniform float crest : hint_range(0.0, 1.0) = 0.0;
uniform float cap_threshold = 1.0;
uniform vec4 foam_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
uniform float fog_mix = 1.0;
uniform vec4 albedo_color : source_color = vec4(0.22, 0.30, 0.40, 1.0);
uniform vec4 moon_color : source_color = vec4(0.80, 0.88, 0.95, 1.0);
uniform vec2 moon_dir = vec2(-0.7, -0.7);
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;
varying float fog_amount;
varying vec2 world_xz;

float shape(float v) {
	return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest);
}

void vertex() {
	VERTEX.y += wave_amp * (shape(sin(VERTEX.x * 0.21 + elapsed * 0.9))
		+ shape(sin(VERTEX.z * 0.17 + elapsed * 0.7))) * 0.5;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	float fog = clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0);
	fog_amount = (ps1_fog_enabled ? fog : 0.0) * fog_mix;
}

void fragment() {
	vec2 dir = world_xz / max(length(world_xz), 1.0);
	vec2 moon = normalize(moon_dir);
	vec2 perp = vec2(-moon.y, moon.x);
	float moon_band = (1.0 - smoothstep(0.0, 0.3, abs(dot(dir, perp)))) * step(0.0, dot(dir, moon));
	float band = FRONT_FACING ? moon_band : 0.0;
	vec3 base = FRONT_FACING ? albedo_color.rgb : albedo_color.rgb * back_face_dim;
	float n = 0.5 * (shape(sin(world_xz.x * 0.21 + elapsed * 0.9))
		+ shape(sin(world_xz.y * 0.17 + elapsed * 0.7)));
	float speck = sin(world_xz.x * 2.9 + elapsed * 1.1) * sin(world_xz.y * 3.3 - elapsed * 0.8);
	float cap = FRONT_FACING ? step(cap_threshold, n) * step(0.3, speck) : 0.0;
	ALBEDO = mix(base, moon_color.rgb, band);
	ALBEDO = mix(ALBEDO, foam_color.rgb, cap) * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount + moon_color.rgb * band * 0.35 * (1.0 - fog_amount);
	ROUGHNESS = 1.0;
}
"""

## The exterior sea (task 16.8): the Sea_Grid vertices are mapped to the nodes of SinkingMath, the
## height is the Swell plus the Breakers plus the Final_Surge, and the tint is chosen per vertex
## from the height (dark troughs, lighter crests). Every @NAME@ is filled by exterior_sea_code().
## Pure function of the uniforms: no TIME.
const EXTERIOR_SEA_TEMPLATE: String = """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, fog_disabled;
global uniform bool ps1_snap_enabled;
global uniform vec2 ps1_snap_resolution;
global uniform bool ps1_fog_enabled;
global uniform vec4 ps1_fog_color : source_color;
global uniform float ps1_fog_near;
global uniform float ps1_fog_far;
uniform float elapsed = 0.0;
uniform float wave_amp = 0.8;
uniform float crest : hint_range(0.0, 1.0) = 0.0;
uniform float cap_threshold = 1.0;
uniform float surge = 0.0;
uniform vec3 breaker_a = vec3(0.0);
uniform vec3 breaker_h = vec3(0.0);
uniform vec4 trough_color : source_color = vec4(0.10, 0.14, 0.20, 1.0);
uniform vec4 crest_color : source_color = vec4(0.34, 0.44, 0.56, 1.0);
uniform vec4 foam_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
uniform vec4 moon_color : source_color = vec4(0.80, 0.88, 0.95, 1.0);
uniform vec2 moon_dir = vec2(-0.7, -0.7);
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;
uniform float fog_mix = 1.0;
const float A_NODES[@A_COUNT@] = float[](@A_NODES@);
const float C_NODES[@C_COUNT@] = float[](@C_NODES@);
const vec2 VIEW_AXIS = vec2(@VIEW_X@, @VIEW_Y@);
const vec2 CROSS_AXIS = vec2(@CROSS_X@, @CROSS_Y@);
varying float tint;
varying float fog_amount;
varying vec2 world_xz;

float shape(float v) {
	return (v + crest * (2.0 * v * v - 1.0)) / (1.0 + crest);
}

float swell_norm(vec2 ac) {
	float r = length(ac);
	float env = mix(@ENV_MIN@, 1.0, 1.0 - smoothstep(@ENV_R0@, @ENV_R1@, r));
	float near_wave = shape(sin(@SWELL_K@ * ac.x - @SWELL_W@ * elapsed));
	float far_wave = shape(sin(@HORIZON_K@ * ac.y));
	float far_weight = smoothstep(@HORIZON_R0@, @HORIZON_R1@, r) * @HORIZON_WEIGHT@;
	return env * @NEAR_WEIGHT@ * near_wave + far_weight * far_wave;
}

float hump(float u) {
	float w = 1.0 - u * u;
	return abs(u) >= 1.0 ? 0.0 : w * w;
}

float sea_height(vec2 ac) {
	float across = 1.0 - smoothstep(@BREAK_W0@, @BREAK_W1@, abs(ac.y));
	float total = wave_amp * swell_norm(ac);
	for (int k = 0; k < 3; k++) {
		total += breaker_h[k] * hump((ac.x - breaker_a[k]) / @BREAK_HALF_LENGTH@) * across;
	}
	return total + surge * (1.0 - smoothstep(@SURGE_R0@, @SURGE_R1@, length(ac)));
}

void vertex() {
	int i = int(round((VERTEX.x + 0.5) * @A_CELLS@.0));
	int j = int(round((VERTEX.z + 0.5) * @C_CELLS@.0));
	vec2 ac = vec2(A_NODES[i], C_NODES[j]);
	float h = sea_height(ac);
	vec2 xz = VIEW_AXIS * ac.x + CROSS_AXIS * ac.y;
	VERTEX = vec3(xz.x, h, xz.y);
	tint = clamp((h / max(wave_amp, 0.01) + 1.0) * 0.5, 0.0, 1.0);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (ps1_snap_enabled && clip.w > 0.0) {
		vec2 half_res = ps1_snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w;
	}
	POSITION = clip;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float range = max(ps1_fog_far - ps1_fog_near, 0.0001);
	float fog = clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0);
	fog_amount = (ps1_fog_enabled ? fog : 0.0) * fog_mix;
}

void fragment() {
	vec2 dir = world_xz / max(length(world_xz), 1.0);
	vec2 moon = normalize(moon_dir);
	vec2 perp = vec2(-moon.y, moon.x);
	float moon_band = (1.0 - smoothstep(0.0, 0.3, abs(dot(dir, perp)))) * step(0.0, dot(dir, moon));
	float band = FRONT_FACING ? moon_band : 0.0;
	vec3 sea_rgb = mix(trough_color.rgb, crest_color.rgb, tint);
	vec3 base = FRONT_FACING ? sea_rgb : sea_rgb * back_face_dim;
	float n = swell_norm(vec2(dot(world_xz, VIEW_AXIS), dot(world_xz, CROSS_AXIS)));
	float speck = sin(world_xz.x * 2.9 + elapsed * 1.1) * sin(world_xz.y * 3.3 - elapsed * 0.8);
	float cap = FRONT_FACING ? step(cap_threshold, n) * step(0.3, speck) : 0.0;
	ALBEDO = mix(base, moon_color.rgb, band);
	ALBEDO = mix(ALBEDO, foam_color.rgb, cap) * (1.0 - fog_amount);
	EMISSION = ps1_fog_color.rgb * fog_amount + moon_color.rgb * band * 0.35 * (1.0 - fog_amount);
	ROUGHNESS = 1.0;
}
"""

var _rain: RainLayer
var _environment: Environment
var _sky_base: Color
var _fog_base: Color
var _materials: Dictionary = {}
var _sea_shader: Shader
var _sea_materials: Array[ShaderMaterial] = []
var _window_materials: Array[ShaderMaterial] = []
var _hull: Node3D
var _decks: Node3D
var _lifeboats: Node3D
var _funnel_mast: Node3D
var _windows: Node3D
var _village: Node3D
var _stars: Node3D
var _water: Node3D
var _foam_multimesh: MultiMesh
var _bubble_multimesh: MultiMesh
var _bolt: Node3D

@onready var _camera: Camera3D = $Camera3D
@onready var _ship: Node3D = $Ship
@onready var _cliffs: Node3D = $Cliffs
@onready var _ground: Node3D = $Ground
@onready var _city: Node3D = $City
@onready var _bubbles: Node3D = $Bubbles


func _ready() -> void:
	_camera.fov = SinkingMath.CAMERA_FOV_DEG
	_camera.far = CAMERA_FAR_M
	_build_ship()
	_build_decks_and_windows()
	_build_lifeboats()
	_build_funnel_and_mast()
	_build_cliffs()
	_build_village()
	_build_stars()
	_build_ground()
	_build_water()
	_build_foam()
	_build_city()
	_build_bubbles()
	_build_bolt()
	_copy_environment()
	_build_rain()
	set_time(0.0)


func camera() -> Camera3D:
	return _camera


func rain_layer() -> RainLayer:
	return _rain


func sky_color() -> Color:
	return _environment.background_color


func fog_color() -> Color:
	return _environment.fog_light_color


## The colour the shot's window material of `deck` currently has.
func window_color(deck: int) -> Color:
	return _window_materials[deck].get_shader_parameter("albedo_color")


## EXTERIOR_SEA_TEMPLATE with every number taken from SinkingMath (six decimals), so each
## number is written once and the shader cannot drift from the GDScript mirror.
static func exterior_sea_code() -> String:
	var tokens: Dictionary = {
		"A_COUNT": str(SinkingMath.SEA_A_NODES.size()),
		"C_COUNT": str(SinkingMath.SEA_C_NODES.size()),
		"A_CELLS": str(SinkingMath.SEA_A_NODES.size() - 1),
		"C_CELLS": str(SinkingMath.SEA_C_NODES.size() - 1),
		"A_NODES": _float_list(SinkingMath.SEA_A_NODES),
		"C_NODES": _float_list(SinkingMath.SEA_C_NODES),
		"VIEW_X": _num(SinkingMath.VIEW_AXIS.x),
		"VIEW_Y": _num(SinkingMath.VIEW_AXIS.y),
		"CROSS_X": _num(SinkingMath.CROSS_AXIS.x),
		"CROSS_Y": _num(SinkingMath.CROSS_AXIS.y),
		"ENV_MIN": _num(SinkingMath.SWELL_ENV_MIN),
		"ENV_R0": _num(SinkingMath.SWELL_ENV_R0_M),
		"ENV_R1": _num(SinkingMath.SWELL_ENV_R1_M),
		"SWELL_K": _num(SinkingMath.SWELL_K),
		"SWELL_W": _num(SinkingMath.SWELL_W),
		"NEAR_WEIGHT": _num(SinkingMath.SWELL_NEAR_WEIGHT),
		"HORIZON_K": _num(SinkingMath.HORIZON_K),
		"HORIZON_R0": _num(SinkingMath.HORIZON_R0_M),
		"HORIZON_R1": _num(SinkingMath.HORIZON_R1_M),
		"HORIZON_WEIGHT": _num(SinkingMath.HORIZON_WEIGHT),
		"BREAK_W0": _num(SinkingMath.BREAK_HALF_WIDTH_M),
		"BREAK_W1": _num(SinkingMath.BREAK_FADE_WIDTH_M),
		"BREAK_HALF_LENGTH": _num(SinkingMath.BREAK_HALF_LENGTH_M),
		"SURGE_R0": _num(SinkingMath.SURGE_R0_M),
		"SURGE_R1": _num(SinkingMath.SURGE_R1_M),
	}
	var code: String = EXTERIOR_SEA_TEMPLATE
	for key: String in tokens:
		code = code.replace("@%s@" % key, str(tokens[key]))
	return code


static func _num(value: float) -> String:
	return "%.6f" % value


static func _float_list(values: Array[float]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for value: float in values:
		parts.append(_num(value))
	return ", ".join(parts)


## Duplicate the scene's shared Environment so a flash can never leave the resource bright.
func _copy_environment() -> void:
	var world: WorldEnvironment = $WorldEnvironment as WorldEnvironment
	_environment = world.environment.duplicate() as Environment
	world.environment = _environment
	_sky_base = _environment.background_color
	_fog_base = _environment.fog_light_color


func _build_rain() -> void:
	_rain = RainLayer.new()
	_rain.name = "RainLayer"
	add_child(_rain)


## Rain and lightning: sky and fog only. Deck light (windows) is set separately in set_time.
func _apply_weather(t: float) -> void:
	_rain.set_elapsed(t)
	_rain.set_strength(SinkingMath.rain_strength(t))
	var flash: float = SinkingMath.lightning(t)
	_environment.background_color = _sky_base.lerp(SKY_FLASH_COLOR, flash)
	_environment.fog_light_color = _fog_base.lerp(FOG_FLASH_COLOR, flash)


## Apply SinkingMath at t: ship transform, camera, sea wave, deck lights, foam and bubbles.
func set_time(t: float) -> void:
	_ship.transform = SinkingMath.ship_transform(t)
	var cam: Dictionary = SinkingMath.camera_pose(t)
	var from: Vector3 = cam["position"]
	var to: Vector3 = cam["target"]
	_camera.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	_apply_sea(t)
	for d: int in range(_window_materials.size()):
		var lit: float = SinkingMath.deck_light(d, t)
		_window_materials[d].set_shader_parameter(
			"albedo_color", WINDOW_OUT_COLOR.lerp(WINDOW_LIT_COLOR, lit)
		)
	# The cliffs and village stand above the sea: from underwater they read as dark slabs.
	_cliffs.visible = t < SinkingMath.UNDERWATER_S
	_village.visible = t < SinkingMath.UNDERWATER_S
	_stars.visible = t < SinkingMath.UNDERWATER_S
	_place_foam(t)
	_place_bubbles(t)
	_place_bolt(t)
	_apply_weather(t)


## Triangles per group, the thirteen groups of the design table (total 726 after task 16.8).
func triangle_counts() -> Dictionary:
	return {
		"ship": count_triangles(_hull),
		"decks": count_triangles(_decks),
		"lifeboats": count_triangles(_lifeboats),
		"funnel_mast": count_triangles(_funnel_mast),
		"windows": count_triangles(_windows),
		"cliffs": count_triangles(_cliffs),
		"ground": count_triangles(_ground),
		"water": count_triangles(_water),
		"village": count_triangles(_village),
		"stars": count_triangles(_stars),
		"city": count_triangles(_city),
		"bubbles": count_triangles(_bubbles),
		"bolt": count_triangles(_bolt),
	}


func triangle_total() -> int:
	var total: int = 0
	var counts: Dictionary = triangle_counts()
	for key: String in counts:
		total += int(counts[key])
	return total


## Pure, headless: PrimitiveMesh arrays only (no rendering server). Reads the real arrays.
static func mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	if mesh is PrimitiveMesh:
		return _arrays_triangles((mesh as PrimitiveMesh).get_mesh_arrays())
	var total: int = 0
	for surface: int in range(mesh.get_surface_count()):
		total += _arrays_triangles(mesh.surface_get_arrays(surface))
	return total


## Sum over MeshInstance3D (mesh triangles) and MultiMeshInstance3D (mesh triangles x instances).
static func count_triangles(root: Node) -> int:
	var total: int = 0
	var mesh_node: MeshInstance3D = root as MeshInstance3D
	if mesh_node != null:
		total += mesh_triangles(mesh_node.mesh)
	var multi_node: MultiMeshInstance3D = root as MultiMeshInstance3D
	if multi_node != null and multi_node.multimesh != null:
		var multi: MultiMesh = multi_node.multimesh
		total += mesh_triangles(multi.mesh) * multi.instance_count
	for child: Node in root.get_children():
		total += count_triangles(child)
	return total


static func _arrays_triangles(arrays: Array) -> int:
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
		return (indices as PackedInt32Array).size() / 3
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
	if vertices is PackedVector3Array:
		return (vertices as PackedVector3Array).size() / 3
	return 0


## A cliff box's world yaw: its stack angle plus the wobble stored under `key`.
static func _stack_yaw(stack: Dictionary, key: String) -> float:
	var angle: float = stack["angle"]
	var wobble: float = stack[key]
	return deg_to_rad(angle + wobble)


## The full height of cliff box i (the old lower and upper heights together).
static func _cliff_height(i: int) -> float:
	var stack: Dictionary = CLIFF_STACKS[i]
	var low_h: float = stack["low_h"]
	var up_h: float = stack["up_h"]
	return low_h + up_h


## World transform of cliff box i, standing on the seabed.
static func _lower_transform(i: int) -> Transform3D:
	var stack: Dictionary = CLIFF_STACKS[i]
	var angle: float = deg_to_rad(float(stack["angle"]))
	var radius: float = stack["r"]
	var pos: Vector3 = Vector3(
		sin(angle) * radius, SinkingMath.SEABED_Y + _cliff_height(i) * 0.5, cos(angle) * radius
	)
	return Transform3D(Basis(Vector3.UP, _stack_yaw(stack, "yaw_low")), pos)


static func _lower_size(i: int) -> Vector3:
	var stack: Dictionary = CLIFF_STACKS[i]
	var w: float = stack["w"]
	return Vector3(w, _cliff_height(i), 14.0)


func _material(color: Color) -> ShaderMaterial:
	if _materials.has(color):
		return _materials[color]
	var mat: ShaderMaterial = _new_material(color)
	_materials[color] = mat
	return mat


func _new_material(color: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("albedo_color", color)
	return mat


func _container(parent: Node3D, label: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = label
	parent.add_child(node)
	return node


func _add_mesh(
	parent: Node3D, label: String, mesh: PrimitiveMesh, color: Color, xform: Transform3D
) -> MeshInstance3D:
	mesh.material = _material(color)
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = label
	inst.mesh = mesh
	inst.transform = xform
	parent.add_child(inst)
	return inst


func _add_box(
	parent: Node3D, label: String, size: Vector3, color: Color, xform: Transform3D
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _add_mesh(parent, label, box, color, xform)


## A MultiMeshInstance3D of `count` instances of `mesh`, with `mat` and no instance colours.
func _add_multi(
	parent: Node3D, label: String, mesh: PrimitiveMesh, count: int, mat: ShaderMaterial
) -> MultiMesh:
	mesh.material = mat
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = label
	inst.multimesh = multi
	parent.add_child(inst)
	return multi


func _quad(width: float, height: float) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(width, height)
	return quad


func _build_ship() -> void:
	_hull = _container(_ship, "Hull")
	_decks = _container(_ship, "Decks")
	_lifeboats = _container(_ship, "Lifeboats")
	_funnel_mast = _container(_ship, "FunnelMast")
	_windows = _container(_ship, "Windows")
	var hull_pos: Vector3 = Vector3(HULL_CENTRE_X, HULL_CENTRE_Y, 0.0)
	_add_box(_hull, "HullBox", HULL_SIZE, HULL_COLOR, Transform3D(Basis.IDENTITY, hull_pos))
	var bow: PrismMesh = PrismMesh.new()
	bow.size = Vector3(HULL_SIZE.y, 4.0, HULL_SIZE.z)
	var bow_basis: Basis = Basis(Vector3.BACK, -PI * 0.5)
	var bow_pos: Vector3 = Vector3(HULL_CENTRE_X + HULL_SIZE.x * 0.5 + 2.0, HULL_CENTRE_Y, 0.0)
	_add_mesh(_hull, "Bow", bow, HULL_COLOR, Transform3D(bow_basis, bow_pos))


func _hull_top() -> float:
	return HULL_CENTRE_Y + HULL_SIZE.y * 0.5


func _deck_y(deck: int) -> float:
	return _hull_top() + DECK_HEIGHT * (0.5 + float(deck))


func _build_decks_and_windows() -> void:
	for d: int in range(SinkingMath.DECK_COUNT):
		var size: Vector3 = Vector3(DECK_LENGTHS[d], DECK_HEIGHT, DECK_WIDTHS[d])
		var pos: Vector3 = Vector3(DECK_CENTRE_X, _deck_y(d), 0.0)
		_add_box(_decks, "Deck%d" % d, size, DECK_COLOR, Transform3D(Basis.IDENTITY, pos))
		_build_deck_windows(d)


## One MultiMeshInstance3D per deck, WINDOWS_PER_SIDE quads on the camera side (+Z), its own
## material. The far side is never drawn (back faces).
func _build_deck_windows(deck: int) -> void:
	var mat: ShaderMaterial = _new_material(WINDOW_LIT_COLOR)
	_window_materials.append(mat)
	var multi: MultiMesh = _add_multi(
		_windows, "Windows%d" % deck, _quad(0.9, 0.5), WINDOWS_PER_SIDE, mat
	)
	var spacing: float = DECK_LENGTHS[deck] / float(WINDOWS_PER_SIDE + 1)
	var half_beam: float = DECK_WIDTHS[deck] * 0.5 + 0.02
	for k: int in range(WINDOWS_PER_SIDE):
		var x: float = DECK_CENTRE_X + (float(k) - 2.0) * spacing
		var front: Vector3 = Vector3(x, _deck_y(deck), half_beam)
		multi.set_instance_transform(k, Transform3D(Basis.IDENTITY, front))


func _build_lifeboats() -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(2.4, 0.6, 0.8)
	var multi: MultiMesh = _add_multi(
		_lifeboats, "LifeboatBoxes", box, BOAT_X.size(), _material(BOAT_COLOR)
	)
	for i: int in range(BOAT_X.size()):
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var pos: Vector3 = Vector3(BOAT_X[i], _hull_top() + 0.3, side * 1.95)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))


func _build_funnel_and_mast() -> void:
	var funnel: CylinderMesh = CylinderMesh.new()
	funnel.top_radius = 0.9
	funnel.bottom_radius = 1.1
	funnel.height = 3.0
	funnel.radial_segments = 6
	funnel.rings = 0
	var funnel_pos: Vector3 = Vector3(-4.0, SinkingMath.SHIP_EXTENT_M - 1.5, 0.0)
	_add_mesh(_funnel_mast, "Funnel", funnel, FUNNEL_COLOR, Transform3D(Basis.IDENTITY, funnel_pos))
	var mast_pos: Vector3 = Vector3(4.0, SinkingMath.SHIP_EXTENT_M - 1.0, 0.0)
	_add_box(
		_funnel_mast,
		"Mast",
		Vector3(0.2, 2.0, 0.2),
		FUNNEL_COLOR,
		Transform3D(Basis.IDENTITY, mast_pos)
	)


## Four boxes at different yaws and heights.
func _build_cliffs() -> void:
	for i: int in range(CLIFF_STACKS.size()):
		_add_box(_cliffs, "CliffLow%d" % i, _lower_size(i), CLIFF_BASE_COLOR, _lower_transform(i))


## Warm quads along the top edge of each cliff box, on the face toward the ship. No lights.
func _build_village() -> void:
	_village = _container(self, "Village")
	var multi: MultiMesh = _add_multi(
		_village, "VillageLights", _quad(0.7, 0.5), VILLAGE_COUNT, _material(VILLAGE_COLOR)
	)
	var index: int = 0
	for i: int in range(CLIFF_STACKS.size()):
		var box: Transform3D = _lower_transform(i)
		var size: Vector3 = _lower_size(i)
		var count: int = VILLAGE_PER_STACK[i]
		for j: int in range(count):
			var k: float = float(j) / float(maxi(count - 1, 1))
			var local: Vector3 = Vector3(
				lerpf(-0.4, 0.4, k) * size.x, size.y * 0.5 - 0.8, -size.z * 0.5 - 0.03
			)
			var facing: Basis = box.basis * Basis(Vector3.UP, PI)
			multi.set_instance_transform(index, Transform3D(facing, box * local))
			index += 1


## World position of star i: fixed arc angle at STAR_RADIUS_M, height from the camera elevation
## at 0.0 s. No randomness.
static func star_position(i: int) -> Vector3:
	var angle: float = deg_to_rad(STAR_ANGLES_DEG[i])
	var cam: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	var x: float = sin(angle) * STAR_RADIUS_M
	var z: float = cos(angle) * STAR_RADIUS_M
	var run: float = Vector2(x - cam.x, z - cam.z).length()
	return Vector3(x, cam.y + run * tan(deg_to_rad(STAR_ELEVATIONS_DEG[i])), z)


## A few small quads high in the sky, turned toward the camera at 0.0 s. Hidden underwater.
func _build_stars() -> void:
	_stars = _container(self, "Stars")
	var multi: MultiMesh = _add_multi(
		_stars, "StarQuads", _quad(1.0, 1.0), STAR_COUNT, _material(STAR_COLOR)
	)
	var cam: Vector3 = SinkingMath.camera_pose(0.0)["position"]
	for i: int in range(STAR_COUNT):
		var pos: Vector3 = star_position(i)
		var facing: Basis = Basis.looking_at(pos - cam, Vector3.UP)
		multi.set_instance_transform(i, Transform3D(facing, pos))


func _build_ground() -> void:
	var bed: PlaneMesh = PlaneMesh.new()
	bed.size = Vector2(GROUND_SIZE_M, GROUND_SIZE_M)
	var bed_pos: Vector3 = Vector3(0.0, SinkingMath.SEABED_Y, 0.0)
	_add_mesh(_ground, "Seabed", bed, SEABED_COLOR, Transform3D(Basis.IDENTITY, bed_pos))


## The Sea_Grid (a 1 by 1 PlaneMesh the exterior shader stretches to 400 m) and nothing else: the
## swell carries the horizon, so there is no horizon quad.
func _build_water() -> void:
	_water = _container(self, "Water")
	_sea_shader = Shader.new()
	_sea_shader.code = exterior_sea_code()
	var sea: PlaneMesh = PlaneMesh.new()
	sea.size = Vector2(1.0, 1.0)
	sea.subdivide_width = SEA_SUBDIVIDE_WIDTH
	sea.subdivide_depth = SEA_SUBDIVIDE_DEPTH
	sea.material = _new_sea_material()
	var sea_node: MeshInstance3D = MeshInstance3D.new()
	sea_node.name = "Sea"
	sea_node.mesh = sea
	sea_node.custom_aabb = SEA_AABB
	_water.add_child(sea_node)


func _new_sea_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _sea_shader
	mat.set_shader_parameter("fog_mix", SEA_FOG_MIX)
	mat.set_shader_parameter("back_face_dim", BACK_FACE_DIM)
	mat.set_shader_parameter("trough_color", SinkingMath.SEA_TROUGH_COLOR)
	mat.set_shader_parameter("crest_color", SinkingMath.SEA_CREST_COLOR)
	_sea_materials.append(mat)
	return mat


## Five flat quads on the waterline; they show only from the fast roll to FOAM_END_S.
func _build_foam() -> void:
	_foam_multimesh = _add_multi(
		_water, "FoamQuads", _quad(1.0, 1.0), FOAM_COUNT, _material(FOAM_COLOR)
	)


func _build_city() -> void:
	_city.position = SinkingMath.CITY_CENTRE
	for i: int in range(COLUMNS.size()):
		var spec: Vector2 = COLUMNS[i]
		var height: float = 2.5 + 0.5 * float(i)
		var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(6.0 * float(i % 3)))
		var pos: Vector3 = Vector3(spec.x, height * 0.5, spec.y)
		_add_column("Column%d" % i, height, Transform3D(tilt, pos))
	_build_steps(Vector3(-12.0, 0.0, 11.0), 0)
	_build_steps(Vector3(8.0, 0.0, -9.0), 2)
	_build_fallen_blocks()


func _add_column(label: String, height: float, xform: Transform3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.8
	cyl.height = height
	cyl.radial_segments = 6
	cyl.rings = 0
	_add_mesh(_city, label, cyl, STONE_COLOR, xform)


## One flight of two steps: a low wide step and a narrower one on top of it.
func _build_steps(origin: Vector3, first_index: int) -> void:
	var low: Vector3 = origin + Vector3(0.0, 0.3, 0.0)
	var high: Vector3 = origin + Vector3(0.5, 0.9, 0.0)
	_add_box(
		_city,
		"Block%d" % first_index,
		Vector3(3.0, 0.6, 2.0),
		STONE_COLOR,
		Transform3D(Basis.IDENTITY, low)
	)
	_add_box(
		_city,
		"Block%d" % (first_index + 1),
		Vector3(2.0, 0.6, 2.0),
		STONE_COLOR,
		Transform3D(Basis.IDENTITY, high)
	)


func _build_fallen_blocks() -> void:
	var spots: Array[Vector3] = [
		Vector3(0.0, 0.5, 8.5),
		Vector3(-6.0, 0.5, -6.0),
		Vector3(4.0, 0.5, -11.0),
		Vector3(13.0, 0.5, 9.0)
	]
	for i: int in range(spots.size()):
		var turn: Basis = Basis(Vector3.UP, deg_to_rad(35.0 * float(i + 1)))
		_add_box(
			_city,
			"Block%d" % (4 + i),
			Vector3(2.0, 1.0, 1.0),
			STONE_COLOR,
			Transform3D(turn, spots[i])
		)


## World-space bubble quads: no camera parent; set_time() turns them toward the camera.
func _build_bubbles() -> void:
	_bubble_multimesh = _add_multi(
		_bubbles, "BubbleQuads", _quad(1.0, 1.0), BUBBLE_COUNT, _material(BUBBLE_COLOR)
	)


## Two quad strips, one per segment of the bolt. Sized here, placed in _place_bolt.
func _build_bolt() -> void:
	_bolt = _container(self, "Bolt")
	_bolt.visible = false
	var points: PackedVector3Array = SinkingMath.bolt_points()
	for i: int in range(points.size() - 1):
		var length: float = points[i].distance_to(points[i + 1])
		var quad: QuadMesh = _quad(SinkingMath.BOLT_WIDTH_M, length)
		_add_mesh(_bolt, "BoltStrip%d" % i, quad, BOLT_COLOR, Transform3D.IDENTITY)


## Lay each strip on its segment, its face turned to the camera of the strike. Visible only
## while the flash is strong.
func _place_bolt(t: float) -> void:
	_bolt.visible = SinkingMath.lightning(t) >= SinkingMath.BOLT_VISIBLE_MIN
	var points: PackedVector3Array = SinkingMath.bolt_points()
	var eye: Vector3 = SinkingMath.camera_pose(SinkingMath.STRIKE_S)["position"]
	for i: int in range(points.size() - 1):
		var mid: Vector3 = (points[i] + points[i + 1]) * 0.5
		var along: Vector3 = (points[i + 1] - points[i]).normalized()
		var toward: Vector3 = eye - mid
		var face: Vector3 = (toward - along * toward.dot(along)).normalized()
		var basis: Basis = Basis(along.cross(face), along, face)
		(_bolt.get_child(i) as MeshInstance3D).transform = Transform3D(basis, mid)


## The seven time-dependent uniforms of the one sea material, all from SinkingMath.
func _apply_sea(t: float) -> void:
	var sea: ShaderMaterial = _sea_materials[0]
	var centres: Vector3 = Vector3.ZERO
	var heights: Vector3 = Vector3.ZERO
	for k: int in range(SinkingMath.BREAK_HIT_S.size()):
		centres[k] = SinkingMath.breaker_centre_a(k, t)
		heights[k] = SinkingMath.BREAK_HEIGHT_M[k] * SinkingMath.breaker_life(k, t)
	sea.set_shader_parameter("elapsed", t)
	sea.set_shader_parameter("wave_amp", SinkingMath.wave_amplitude(t))
	sea.set_shader_parameter("crest", SinkingMath.crest_sharpness(t))
	sea.set_shader_parameter("cap_threshold", SinkingMath.cap_threshold(t))
	sea.set_shader_parameter("surge", SinkingMath.surge_height(0.0, t))
	sea.set_shader_parameter("breaker_a", centres)
	sea.set_shader_parameter("breaker_h", heights)


func sea_material() -> ShaderMaterial:
	return _sea_materials[0]


## World transform of foam quad i (read from the MultiMesh).
func foam_node(i: int) -> Transform3D:
	return _foam_multimesh.get_instance_transform(i)


func _place_foam(t: float) -> void:
	if _foam_multimesh == null:
		return
	var flat: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	for i: int in range(FOAM_COUNT):
		var s: float = maxf(SinkingMath.foam_scale(i, t), 0.0001) * SinkingMath.FOAM_SIZE_M
		var xform: Transform3D = Transform3D(
			flat * Basis.from_scale(Vector3(s, s, s)), SinkingMath.foam_position(i, t)
		)
		_foam_multimesh.set_instance_transform(i, xform)


func _place_bubbles(t: float) -> void:
	if _bubble_multimesh == null:
		return
	var facing: Basis = _camera.transform.basis
	for i: int in range(BUBBLE_COUNT):
		var s: float = maxf(SinkingMath.bubble_size(i) * SinkingMath.bubble_scale(i, t), 0.0001)
		var xform: Transform3D = Transform3D(
			facing.scaled(Vector3(s, s, s)), SinkingMath.bubble_world(i, t)
		)
		_bubble_multimesh.set_instance_transform(i, xform)
