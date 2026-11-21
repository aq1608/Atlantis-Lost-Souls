extends Control
## Top-level Day 1 scene controller. Mirrors fp_scene.gd's role (scene-local, no class_name).
## This part implements the interact + clue behaviour only: a per-frame look-at check drives the
## interact prompt, and the "interact" action opens / closes / reopens the clue note. The clue is a
## non-blocking HUD line: the Player is never disabled and mouse/movement are never touched here.
## Mounting, mouse capture and input forwarding (tasks 9.2 / 9.3) and the ending (8.3) are added
## later as separate methods; this file does not need rewriting for them.

const LEVEL_SCENE: PackedScene = preload("res://lost_souls/level/day1_level.tscn")
const PLAYER_SCENE: PackedScene = preload("res://lost_souls/level/day1_player.tscn")

## Interaction range in metres (design value).
@export var max_range: float = 2.0
## Angular tolerance in degrees (design value).
@export var max_angle_deg: float = 35.0

## PS1 look. Created with defaults in _ready when unassigned (same as fp_scene).
@export var settings: PS1Settings

var _player: Player
var _camera: Camera3D
var _clue: Node3D
var _hud: Day1Hud
var _exit_zone: Area3D
var _atrium_trigger: Area3D
var _ended: bool = false

@onready var _viewport: PS1Viewport = $PS1Viewport
@onready var _hud_node: Day1Hud = $Day1Hud


func _process(_delta: float) -> void:
	if _ended:
		# Optional restart (built-in Input Map action). _ready (9.2) calls GameState.reset().
		if Input.is_action_just_pressed("ui_accept"):
			get_tree().reload_current_scene()
		return
	_update_interact()


func _ready() -> void:
	GameState.reset()  # Day 1 always starts from defaults; also makes reload-restart clean
	_apply_settings()
	_resolve_nodes()
	_bind_audio()
	_capture_mouse()


## Own one PS1Settings (default if none assigned) and apply it, mirroring fp_scene.gd.
func _apply_settings() -> void:
	if settings == null:
		settings = PS1Settings.new()
	settings.apply_to(_viewport)


## Mount the interior + Player under content_root(), place the Player, then bind interact + ending.
func _resolve_nodes() -> void:
	var root: Node = _viewport.content_root()  # public API, never a hardcoded SubViewport path
	var level: Node3D = LEVEL_SCENE.instantiate() as Node3D
	var player: Player = PLAYER_SCENE.instantiate() as Player
	root.add_child(level)
	root.add_child(player)
	_enable_audio_listener(root)
	_place_player(player, level.get_node("SpawnPoint") as Node3D)
	var clue: Node3D = get_tree().get_first_node_in_group("clue") as Node3D
	var exit_zone: Area3D = get_tree().get_first_node_in_group("exit_zone") as Area3D
	_bind_interact(player, clue, _hud_node)
	_bind_ending(exit_zone)


## A SubViewport has no 3D audio listener by default, which silences every AudioStreamPlayer3D.
## The Player's current Camera3D then acts as the listener. Done here so the addon stays unchanged.
func _enable_audio_listener(root: Node) -> void:
	var sub_viewport: SubViewport = root as SubViewport
	if sub_viewport != null:
		sub_viewport.audio_listener_enable_3d = true


## Restart-safe audio start (after the level is mounted so the emitters exist) and Atrium trigger.
func _bind_audio() -> void:
	AudioManager.reset()
	AudioManager.start()
	_atrium_trigger = get_tree().get_first_node_in_group("atrium_trigger") as Area3D
	if _atrium_trigger != null:
		_atrium_trigger.body_entered.connect(_on_atrium_trigger_body_entered)


## Only the Player triggers the Atrium footstep moment (the manager latches it once per run).
func _on_atrium_trigger_body_entered(body: Node3D) -> void:
	if _ended or body != _player:
		return
	AudioManager.play_stalker_demo()


## Position and yaw from the SpawnPoint. Set after add_child so global transforms are valid.
func _place_player(player: Player, spawn: Node3D) -> void:
	player.global_position = spawn.global_position
	var forward: Vector3 = -spawn.global_transform.basis.z  # Godot forward is -Z
	player.rotation.y = atan2(-forward.x, -forward.z)  # yaw so the Player faces down the route


func _capture_mouse() -> void:
	if _ended:
		return  # the end screen keeps the cursor visible
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_capture_mouse()  # native: captures now; web: lock engages on first click
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_mouse()


## _input (never _unhandled_input): the PS1Viewport's full-window Controls consume mouse events
## first, so mouse-look, click-to-capture, Esc release and the 1-6 quirk toggles are handled here.
## Mirrors fp_scene.gd. The ending stops all forwarding and blocks click-to-capture.
func _input(event: InputEvent) -> void:
	if _ended:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_forward_look(event as InputEventMouseMotion)
	elif _handle_capture(event):
		pass  # click-to-capture or Esc release handled
	else:
		_flip_quirk(event)


## Forward relative mouse motion to the Player (same call as fp_scene). Null-safe.
func _forward_look(motion: InputEventMouseMotion) -> void:
	if _player == null:
		return
	_player.apply_look(motion.relative)


## Click-to-capture (web pointer lock needs a click gesture) and Esc release. Returns true when it
## handled the event so _input does not also treat it as a quirk toggle.
func _handle_capture(event: InputEvent) -> bool:
	if (
		event is InputEventMouseButton
		and (event as InputEventMouseButton).pressed
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	):
		_capture_mouse()
		return true
	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_release_mouse()
		return true
	return false


## Flip the matching PS1Settings boolean on keys 1-6 and re-apply so the look updates live.
func _flip_quirk(event: InputEvent) -> void:
	if event.is_action_pressed("ps1_toggle_snap"):
		settings.snap_enabled = not settings.snap_enabled
	elif event.is_action_pressed("ps1_toggle_affine"):
		settings.affine_enabled = not settings.affine_enabled
	elif event.is_action_pressed("ps1_toggle_fog"):
		settings.fog_enabled = not settings.fog_enabled
	elif event.is_action_pressed("ps1_toggle_post"):
		settings.post_enabled = not settings.post_enabled
	elif event.is_action_pressed("ps1_toggle_quant"):
		settings.quant_enabled = not settings.quant_enabled
	elif event.is_action_pressed("ps1_toggle_dither"):
		settings.dither_enabled = not settings.dither_enabled
	else:
		return
	settings.apply_to(_viewport)


## Wire the interact refs once. The camera is cached here so _process never calls get_node.
func _bind_interact(player: Player, clue: Node3D, hud: Day1Hud) -> void:
	_player = player
	_clue = clue
	_hud = hud
	_camera = player.get_node("PitchPivot/Camera3D") as Camera3D


## True once every ref needed by the interact check has been wired.
func _interact_ready() -> bool:
	return _player != null and _camera != null and _clue != null and _hud != null


## Per-frame: recompute targetability, drive the prompt, and handle an interact press.
func _update_interact() -> void:
	if _ended or not _interact_ready():
		return
	var targetable: bool = _is_clue_targetable()
	var open: bool = _hud.is_clue_open()
	# The prompt advertises the first read only; hide it while the note is open or once found.
	_hud.show_prompt(targetable and not open and not GameState.clue_found)
	if Input.is_action_just_pressed("interact"):
		_handle_interact_press(targetable, open)


## Camera world position + forward (-Z of the camera basis) vs. the clue world position.
func _is_clue_targetable() -> bool:
	var cam_pos: Vector3 = _camera.global_position
	var cam_forward: Vector3 = -_camera.global_transform.basis.z
	var clue_pos: Vector3 = _clue.global_position
	return InteractMath.is_targetable(cam_pos, cam_forward, clue_pos, max_range, max_angle_deg)


## Open: press closes. Closed + targetable: press opens (or reopens) and records the clue.
func _handle_interact_press(targetable: bool, open: bool) -> void:
	if open:
		_hud.hide_clue()
	elif targetable:
		_hud.show_clue()
		GameState.mark_clue_found()  # idempotent: already-found stays found


## Wire the exit zone once (signal-driven; no overlap polling). Call after _bind_interact().
func _bind_ending(exit_zone: Area3D) -> void:
	_exit_zone = exit_zone
	_exit_zone.body_entered.connect(_on_exit_zone_body_entered)


## Read-only ending state for input handling (task 9.3).
func is_ended() -> bool:
	return _ended


## Only the Player counts. With the clue the ending fires; without it the Exit_Nudge shows.
func _on_exit_zone_body_entered(body: Node3D) -> void:
	if _ended or body != _player:
		return
	var can_finish: bool = GameStateLogic.can_end(GameState.clue_found, true)
	if can_finish:
		_run_ending()
	else:
		_hud.show_exit_nudge()


## Idempotent ending: latch, show the end screen, disable the Player, release the cursor.
func _run_ending() -> void:
	if _ended:
		return
	_ended = true
	_hud.show_prompt(false)
	_hud.hide_clue()
	_hud.show_ending()
	AudioManager.begin_ending_fade(Day1Hud.ENDING_FADE_SECONDS)  # same constant as the visual fade
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
