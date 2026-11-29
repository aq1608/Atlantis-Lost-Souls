extends SceneTree
## Addon smoke check, run by tools/addon_smoke.ps1 inside a temporary empty project.
## Usage: godot --headless --path <temp> --script res://smoke_check.gd -- register|verify
## register: PS1Globals.register_missing() on a project with no globals, saves the settings.
## verify: instances PS1Viewport, applies a PS1Settings, loads demo scenes and shaders.

const EXPECTED_GLOBALS: int = 12
const VIEWPORT_SCENE: String = "res://addons/ps1_resurrect/nodes/ps1_viewport.tscn"
const DEMO_SCENES: PackedStringArray = [
	"res://addons/ps1_resurrect/demo/test_cube.tscn",
	"res://addons/ps1_resurrect/demo/ps1_post_demo.tscn",
]
const SHADERS: PackedStringArray = [
	"res://addons/ps1_resurrect/shaders/ps1_surface.gdshader",
	"res://addons/ps1_resurrect/shaders/ps1_surface_pixel_lit.gdshader",
	"res://addons/ps1_resurrect/shaders/ps1_post.gdshader",
	"res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc",
]


func _initialize() -> void:
	var mode: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		mode = args[0]
	match mode:
		"register":
			_register()
		"verify":
			_verify()
		_:
			_fail("unknown mode '%s' (expected register or verify)" % mode)


func _register() -> void:
	var added: int = PS1Globals.register_missing()
	print("REGISTERED %d" % added)
	if added != EXPECTED_GLOBALS:
		_fail("expected %d globals registered, got %d" % [EXPECTED_GLOBALS, added])
		return
	var err: int = ProjectSettings.save()
	if err != OK:
		_fail("ProjectSettings.save() returned error %d" % err)
		return
	quit(0)


func _verify() -> void:
	var reason: String = _check_resources()
	if reason.is_empty():
		reason = await _check_viewport()
	if reason.is_empty():
		print("SMOKE_OK")
		quit(0)
	else:
		_fail(reason)


func _check_resources() -> String:
	for path: String in DEMO_SCENES:
		if not load(path) is PackedScene:
			return "demo scene did not load: %s" % path
	for path: String in SHADERS:
		if load(path) == null:
			return "shader resource did not load: %s" % path
	return ""


func _check_viewport() -> String:
	var packed: PackedScene = load(VIEWPORT_SCENE) as PackedScene
	if packed == null:
		return "PS1Viewport scene did not load"
	var viewport: PS1Viewport = packed.instantiate() as PS1Viewport
	if viewport == null:
		return "PS1Viewport scene root is not a PS1Viewport"
	root.add_child(viewport)
	var settings: PS1Settings = PS1Settings.new()
	settings.apply_to(viewport)
	await process_frame
	await process_frame
	viewport.queue_free()
	await process_frame
	return ""


func _fail(reason: String) -> void:
	print("SMOKE_FAIL %s" % reason)
	quit(1)
