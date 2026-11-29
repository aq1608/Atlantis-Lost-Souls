class_name PS1Globals
extends RefCounted
## The 12 shader globals the PS1 shaders read. Mirrors the [shader_globals] block of a project that
## uses the addon. register_missing() makes a fresh project work after the plugin is enabled.

const SETTING_PREFIX: String = "shader_globals/"

## Each entry: name, type (bool, vec2, color, float) and the default value.
const DEFS: Array = [
	{"name": "ps1_snap_enabled", "type": "bool", "value": true},
	{"name": "ps1_snap_resolution", "type": "vec2", "value": Vector2(320, 240)},
	{"name": "ps1_affine_enabled", "type": "bool", "value": true},
	{"name": "ps1_fog_enabled", "type": "bool", "value": true},
	{"name": "ps1_fog_color", "type": "color", "value": Color(0.03, 0.035, 0.04, 1)},
	{"name": "ps1_fog_near", "type": "float", "value": 2.0},
	{"name": "ps1_fog_far", "type": "float", "value": 15.0},
	{"name": "ps1_post_enabled", "type": "bool", "value": true},
	{"name": "ps1_quant_enabled", "type": "bool", "value": true},
	{"name": "ps1_quant_levels", "type": "float", "value": 32.0},
	{"name": "ps1_dither_enabled", "type": "bool", "value": true},
	{"name": "ps1_dither_strength", "type": "float", "value": 0.032258064516129},
]


## Pure. The definitions whose name is not in existing, in DEFS order.
static func missing(existing: PackedStringArray) -> Array:
	var out: Array = []
	for def: Dictionary in DEFS:
		if not existing.has(str(def["name"])):
			out.append(def)
	return out


## Pure. Maps the setting type string to the RenderingServer enum.
static func server_type(type_name: String) -> int:
	match type_name:
		"bool":
			return RenderingServer.GLOBAL_VAR_TYPE_BOOL
		"vec2":
			return RenderingServer.GLOBAL_VAR_TYPE_VEC2
		"color":
			return RenderingServer.GLOBAL_VAR_TYPE_COLOR
		_:
			return RenderingServer.GLOBAL_VAR_TYPE_FLOAT


## Editor and tools only. Adds every missing global to the project settings and to the running
## RenderingServer, and returns how many were added. Never overwrites an existing value.
static func register_missing() -> int:
	var existing: PackedStringArray = PackedStringArray()
	for def: Dictionary in DEFS:
		if ProjectSettings.has_setting(SETTING_PREFIX + str(def["name"])):
			existing.append(str(def["name"]))
	var added: Array = missing(existing)
	for def: Dictionary in added:
		var key: String = SETTING_PREFIX + str(def["name"])
		ProjectSettings.set_setting(key, {"type": def["type"], "value": def["value"]})
		RenderingServer.global_shader_parameter_add(
			StringName(def["name"]), server_type(str(def["type"])), def["value"]
		)
	return added.size()
