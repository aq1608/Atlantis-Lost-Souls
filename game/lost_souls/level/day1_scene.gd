extends Control
## Top-level Day 1 scene controller. Mirrors fp_scene.gd's role (scene-local, no class_name).
## This part implements the interact + clue behaviour only: a per-frame look-at check drives the
## interact prompt, and the "interact" action opens / closes / reopens the clue note. The clue is a
## non-blocking HUD line: the Player is never disabled and mouse/movement are never touched here.
## Mounting, mouse capture and input forwarding (tasks 9.2 / 9.3) and the ending (8.3) are added
## later as separate methods; this file does not need rewriting for them.

## Emitted when a restart is requested after a catch (task 9.3).
signal restart_requested

const LEVEL_SCENE: PackedScene = preload("res://lost_souls/level/day1_level.tscn")
const PLAYER_SCENE: PackedScene = preload("res://lost_souls/level/day1_player.tscn")
const STALKER_SCENE: PackedScene = preload("res://lost_souls/enemy/stalker.tscn")
const QUIRK_PANEL_SCENE: PackedScene = preload("res://lost_souls/ui/day1_quirk_panel.tscn")
const CONTROLS_CARD_SCENE: PackedScene = preload("res://lost_souls/ui/day1_controls_card.tscn")
const PROLOGUE_SCENE: PackedScene = preload("res://lost_souls/ui/prologue.tscn")

## The six PS1Settings booleans the quirk path may flip (anything else is ignored).
const QUIRK_KEYS: Array[StringName] = [
	&"snap_enabled",
	&"affine_enabled",
	&"fog_enabled",
	&"post_enabled",
	&"quant_enabled",
	&"dither_enabled",
]

## Input Map action -> quirk key, for keys 1-6.
const QUIRK_ACTIONS: Dictionary = {
	&"ps1_toggle_snap": &"snap_enabled",
	&"ps1_toggle_affine": &"affine_enabled",
	&"ps1_toggle_fog": &"fog_enabled",
	&"ps1_toggle_post": &"post_enabled",
	&"ps1_toggle_quant": &"quant_enabled",
	&"ps1_toggle_dither": &"dither_enabled",
}

## Door timeline, seconds after the press: the slab lands at DOOR_CLOSE_S, the bang follows
## DOOR_BANG_DELAY_S later (t = 1.6) and the ending starts at DOOR_ENDING_DELAY_S.
const DOOR_CLOSE_S: float = ExitDoor.CLOSE_SECONDS
const DOOR_BANG_DELAY_S: float = 1.2
const DOOR_ENDING_DELAY_S: float = 2.0

## Door interact range in metres. Wider than the clue's 2.0 m because the Player must stand east of
## the door (x > door x + 0.5) after running through it, about 4 m from the slab.
const DOOR_RANGE_M: float = 4.0

## True once the Controls_Card has been closed in this session. A static var survives
## reload_current_scene() (the script stays loaded), so a catch restart shows no card.
static var _controls_seen: bool = false

## True once the Prologue has finished or been skipped in this session. A static var survives
## reload_current_scene(), so a catch restart shows no prologue.
static var _prologue_seen: bool = false

## Interaction range in metres (design value).
@export var max_range: float = 2.0
## Angular tolerance in degrees (design value).
@export var max_angle_deg: float = 35.0

## PS1 look. Created with defaults in _ready when unassigned (same as fp_scene).
@export var settings: PS1Settings

## When true the scene restarts itself after a catch. Tests turn it off.
var auto_restart: bool = true

## Test seam, like auto_restart: when false the scene never opens the Controls_Card.
## Set before add_child.
var show_controls_card: bool = true

## Test seam, like show_controls_card: when false the scene never opens the Prologue.
## Set before add_child.
var show_prologue: bool = true

var _prologue: Prologue
var _audio_started: bool = false
var _corridor_hidden: bool = false
var _corridor_mode_before: int = SubViewport.UPDATE_ALWAYS
var _prologue_played: bool = false
var _card_guard_s: float = 0.0
var _controls_card: Day1ControlsCard
var _capture_requested: bool = false
var _player: Player
var _camera: Camera3D
var _clue: Node3D
var _hud: Day1Hud
var _exit_zone: Area3D
var _atrium_trigger: Area3D
var _ended: bool = false
var _stalker: Stalker
var _door: ExitDoor
var _caught: bool = false
var _chase_started: bool = false
var _first_close_elapsed: float = -1.0
var _door_closed: bool = false
var _door_clock: float = -1.0
var _door_close_played: bool = false
var _door_bang_played: bool = false
var _close_emitter: Variant
var _bang_emitter: Variant
var _quirk_panel: Day1QuirkPanel
var _saved_volume: float = -1.0  # -1.0 means "never set"
var _player_mode_before_panel: int = Node.PROCESS_MODE_INHERIT
var _stalker_mode_before_panel: int = Node.PROCESS_MODE_INHERIT

@onready var _viewport: PS1Viewport = $PS1Viewport
@onready var _hud_node: Day1Hud = $Day1Hud


func _process(delta: float) -> void:
	if _ended:
		# Optional restart (built-in Input Map action). _ready (9.2) calls GameState.reset().
		if Input.is_action_just_pressed("ui_accept"):
			get_tree().reload_current_scene()
		return
	_hud_node.advance_hint(delta)  # before the panel gate: same timer whether or not it is open
	_card_guard_s = maxf(_card_guard_s - delta, 0.0)
	if _prologue_open():
		_prologue.advance(delta)  # the only clock of the prologue
		return
	if _overlay_open():
		return  # card or panel open: chase countdown, door clock and interact checks are frozen
	if _door_clock >= 0.0:
		_advance_door_clock(delta)
	if not _caught and not _door_closed:
		advance_chase_start(delta)
	_update_interact()


func _ready() -> void:
	GameState.reset()  # Day 1 always starts from defaults; also makes reload-restart clean
	_apply_settings()
	_resolve_nodes()
	_begin_session()
	_bind_audio()


## Static test helper: forget that the card was seen, so the next scene shows it again.
static func reset_controls_seen() -> void:
	_controls_seen = false


## Static test helper: forget that the prologue was seen, so the next scene shows it again.
static func reset_prologue_seen() -> void:
	_prologue_seen = false


## First run: open the prologue (no card, no hint yet). Otherwise card or hint now.
func _begin_session() -> void:
	if show_prologue and not _prologue_seen:
		_prologue.open()
	else:
		_open_card_or_hint()


## First run: show the card and wait for the click. Otherwise start the hint now.
func _open_card_or_hint() -> void:
	if show_controls_card and not _controls_seen:
		_controls_card.open()
	else:
		_start_hud_line()


## The Day line precedes the Tab hint when the prologue played; otherwise the hint starts now.
func _start_hud_line() -> void:
	if _prologue_played:
		_hud_node.show_day_line()
	else:
		_hud_node.show_hint()


func _card_open() -> bool:
	return _controls_card != null and _controls_card.is_open()


func _prologue_open() -> bool:
	return _prologue != null and is_instance_valid(_prologue) and _prologue.is_open()


## The quirk panel, the controls card or the prologue is open: gameplay waits.
func _overlay_open() -> bool:
	return (_quirk_panel != null and _quirk_panel.is_open()) or _card_open() or _prologue_open()


## Instance the prologue overlay (closed until _begin_session opens it).
func _bind_prologue() -> void:
	_prologue = PROLOGUE_SCENE.instantiate() as Prologue
	add_child(_prologue)
	_prologue.bind(settings)
	_prologue.opened.connect(_on_prologue_opened)
	_prologue.reveal_started.connect(_show_corridor)
	_prologue.finished.connect(_on_prologue_finished)


func _on_prologue_opened() -> void:
	_release_mouse()
	_pause_actors()
	_hide_corridor()


## Hide the corridor viewport and stop it rendering while the prologue plays.
func _hide_corridor() -> void:
	var sub: SubViewport = _viewport.content_root() as SubViewport
	_corridor_mode_before = sub.render_target_update_mode
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.visible = false
	_corridor_hidden = true


## At the DAY 1 fade or at a skip, whichever is first: restore the corridor and its shader globals.
func _show_corridor() -> void:
	if not _corridor_hidden:
		return
	_corridor_hidden = false
	var sub: SubViewport = _viewport.content_root() as SubViewport
	sub.render_target_update_mode = _corridor_mode_before as SubViewport.UpdateMode
	_viewport.visible = true
	settings.apply_to(_viewport)
	_ensure_audio_started()  # the Day 1 audio starts here and only here (reveal or skip)


func _on_prologue_finished(_skipped: bool) -> void:
	_show_corridor()  # also starts the Day 1 audio when a skip got here first
	_restore_actors()
	_prologue_seen = true
	_prologue_played = true
	_card_guard_s = PrologueInfo.CARD_GUARD_S
	_open_card_or_hint()


## Idempotent. Called at the corridor reveal (natural end or skip), or from _bind_audio.
func _ensure_audio_started() -> void:
	if _audio_started:
		return
	_audio_started = true
	_restart_audio()


## True after a capture request and until the next release. Headless Input.mouse_mode does not
## read back CAPTURED, so tests use this.
func is_mouse_capture_requested() -> bool:
	return _capture_requested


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
	_bind_stalker(root, level, player)
	_bind_door()
	_bind_quirk_panel()
	_bind_controls_card()
	_bind_prologue()


## Instance the controls card next to the quirk panel (closed until _begin_session opens it).
func _bind_controls_card() -> void:
	_controls_card = CONTROLS_CARD_SCENE.instantiate() as Day1ControlsCard
	add_child(_controls_card)
	_controls_card.card_opened.connect(_on_controls_card_opened)
	_controls_card.card_closed.connect(_on_controls_card_closed)


## Instance the quirk panel and route its row clicks through set_quirk (the one quirk path).
func _bind_quirk_panel() -> void:
	_quirk_panel = QUIRK_PANEL_SCENE.instantiate() as Day1QuirkPanel
	add_child(_quirk_panel)
	_quirk_panel.bind(settings)
	_quirk_panel.refresh()
	_quirk_panel.quirk_row_pressed.connect(set_quirk)
	_quirk_panel.volume_changed.connect(_on_volume_changed)
	_quirk_panel.panel_opened.connect(_on_quirk_panel_opened)
	_quirk_panel.panel_closed.connect(_on_quirk_panel_closed)


## Tab: open the panel (refreshes it) or close it. Callers guard the ended/caught/door states.
func _toggle_quirk_panel() -> void:
	if _quirk_panel == null or _card_open() or _prologue_open():
		return
	if _quirk_panel.is_open():
		_quirk_panel.close()
	else:
		# -1.0 means "never set": the bus is at its default, which is full linear volume.
		_quirk_panel.open(1.0 if _saved_volume < 0.0 else _saved_volume)


## Release the mouse, pause the Player and Stalker (saving their modes) and hide the hint.
func _on_quirk_panel_opened() -> void:
	_release_mouse()
	_pause_actors()
	_hud_node.hide_hint()


## Restore the saved process modes. The mouse stays released; the next click recaptures it.
func _on_quirk_panel_closed() -> void:
	_restore_actors()


## Save the Player's and Stalker's process modes, then disable both.
func _pause_actors() -> void:
	if _player != null and is_instance_valid(_player):
		_player_mode_before_panel = _player.process_mode
		_player.process_mode = Node.PROCESS_MODE_DISABLED
	if _stalker != null and is_instance_valid(_stalker):
		_stalker_mode_before_panel = _stalker.process_mode
		_stalker.process_mode = Node.PROCESS_MODE_DISABLED


func _restore_actors() -> void:
	if _player != null and is_instance_valid(_player):
		_player.process_mode = _player_mode_before_panel as Node.ProcessMode
	if _stalker != null and is_instance_valid(_stalker):
		_stalker.process_mode = _stalker_mode_before_panel as Node.ProcessMode


func _on_controls_card_opened() -> void:
	_release_mouse()
	_pause_actors()


func _on_controls_card_closed() -> void:
	_restore_actors()
	_controls_seen = true
	_start_hud_line()  # the Day line (if the prologue played) then the 5 s hint start now


func _on_volume_changed(value: float) -> void:
	_saved_volume = value


## The only path that changes a quirk boolean (keys 1-6 and the panel's row click).
## Unknown keys are ignored.
func set_quirk(key: StringName) -> void:
	if not QUIRK_KEYS.has(key):
		return
	settings.set(key, not (settings.get(key) as bool))
	settings.apply_to(_viewport)
	if _quirk_panel != null:
		_quirk_panel.refresh()


## Mount the stalker under content_root() and bind it. It exists before _bind_audio runs. Not
## connected to any trigger yet: the chase start and the catch are added by later tasks.
func _bind_stalker(root: Node, level: Node, player: Player) -> void:
	_stalker = STALKER_SCENE.instantiate() as Stalker
	if _stalker == null:
		return
	root.add_child(_stalker)
	var placeholder: Node3D = level.get_node_or_null("StalkerPlaceholder") as Node3D
	var light: SpotLight3D = player.get_node_or_null("PitchPivot/Flashlight_Light") as SpotLight3D
	_stalker.bind(player, _camera, light, placeholder)
	_stalker.caught.connect(_on_stalker_caught)


## Find the exit door and cache its two emitters once (kept untyped: they are freed with the scene).
func _bind_door() -> void:
	_door = get_tree().get_first_node_in_group("exit_door") as ExitDoor
	if _door == null:
		return
	_close_emitter = _door.get_node_or_null("CloseEmitter")
	_bang_emitter = _door.get_node_or_null("BangEmitter")


## Read-only catch state (task 9.3 completes the catch sequence).
func is_caught() -> bool:
	return _caught


## Catch sequence: latched, ignored during or after the ending and after the door closed.
func _on_stalker_caught() -> void:
	if _ended or _caught or _door_closed:
		return
	_caught = true
	if _player != null and is_instance_valid(_player):
		_player.process_mode = Node.PROCESS_MODE_DISABLED
	_release_mouse()
	if _hud != null and is_instance_valid(_hud):
		_hud.show_prompt(false)
		_hud.hide_clue()
		_hud.show_catch(StalkerLogic.CATCH_FADE_S)
	AudioManager.begin_ending_fade(StalkerLogic.CATCH_FADE_S)
	_schedule_restart()


## Tween owned by this node: freeing the scene kills it, so a freed scene never restarts.
func _schedule_restart() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(StalkerLogic.CATCH_FADE_S)
	tween.tween_callback(_request_restart)


## Announce the restart; reload only when auto_restart is on and the node is in the tree.
func _request_restart() -> void:
	restart_requested.emit()
	if auto_restart and is_inside_tree():
		get_tree().reload_current_scene()


## A SubViewport has no 3D audio listener by default, which silences every AudioStreamPlayer3D.
## The Player's current Camera3D then acts as the listener. Done here so the addon stays unchanged.
func _enable_audio_listener(root: Node) -> void:
	var sub_viewport: SubViewport = root as SubViewport
	if sub_viewport != null:
		sub_viewport.audio_listener_enable_3d = true


## Restart-safe audio start (after the level is mounted so the emitters exist) and Atrium trigger.
func _bind_audio() -> void:
	if not _prologue_open():
		_ensure_audio_started()  # with a prologue the corridor reveal starts the audio

	_atrium_trigger = get_tree().get_first_node_in_group("atrium_trigger") as Area3D
	if _atrium_trigger != null:
		_atrium_trigger.body_entered.connect(_on_atrium_trigger_body_entered)


## Reset the audio manager, restore the remembered volume, start again. Safe to call repeatedly.
func _restart_audio() -> void:
	AudioManager.reset()
	_reapply_saved_volume()
	AudioManager.start()


## AudioManager.reset() reverts the Master bus; put the remembered volume back (no-op if never set).
func _reapply_saved_volume() -> void:
	if _saved_volume < 0.0:
		return
	AudioManager.set_master_volume(_saved_volume)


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
	if _ended or _card_open() or _prologue_open():
		return  # the end screen keeps the cursor; the card waits for its click
	_capture_requested = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _release_mouse() -> void:
	_capture_requested = false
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
	if _ended or _caught or _door_closed:
		return
	if _prologue_open():
		_handle_prologue_input(event)  # Tab, 1-6, motion and other buttons are all ignored
		return
	if _card_open():
		_handle_card_input(event)  # Tab, 1-6, Esc, motion and other buttons are all ignored
		return
	if event.is_action_pressed("ps1_toggle_panel"):
		_toggle_quirk_panel()
		get_viewport().set_input_as_handled()
		return
	if _quirk_panel != null and _quirk_panel.is_open():
		_flip_quirk(event)  # keys 1-6 stay live; mouse-look and click-to-capture are skipped
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_forward_look(event as InputEventMouseMotion)
	elif _handle_capture(event):
		pass  # click-to-capture or Esc release handled
	else:
		_flip_quirk(event)


## Esc skips from every stage. A left click on the title begins; a later click skips.
func _handle_prologue_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_prologue.skip()
		get_viewport().set_input_as_handled()
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _prologue.stage() == PrologueInfo.Stage.TITLE:
		_prologue.begin()
	else:
		_prologue.skip()
	get_viewport().set_input_as_handled()


## Only a left button press closes the card. It is consumed, so nothing else sees the click.
func _handle_card_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _card_guard_s > 0.0:
		get_viewport().set_input_as_handled()  # the skip click's double click: card stays open
		return
	_controls_card.close()  # card_closed: restore modes, seen = true, start the hint
	_capture_mouse()  # same event, so the browser sees a user gesture
	get_viewport().set_input_as_handled()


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


## Map keys 1-6 to a quirk key and flip it through set_quirk (which re-applies the look).
func _flip_quirk(event: InputEvent) -> void:
	for action: StringName in QUIRK_ACTIONS:
		if event.is_action_pressed(action):
			set_quirk(QUIRK_ACTIONS[action] as StringName)
			return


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
	if _ended or _caught or _door_closed or not _interact_ready():
		return
	var targetable: bool = _is_clue_targetable()
	var open: bool = _hud.is_clue_open()
	_update_prompt(targetable, open, _door_allowed(_door_targetable()))
	if Input.is_action_just_pressed("interact"):
		# The door press comes first and beats closing an open note; a same-frame catch ends it.
		if _try_close_door() or _caught or _door_closed:
			return
		_handle_interact_press(targetable, open)


## The door prompt wins while the door can close. Otherwise the clue prompt rule: it advertises the
## first read only, so it is hidden while the note is open or once the clue is found.
func _update_prompt(clue_targetable: bool, open: bool, door_ok: bool) -> void:
	if door_ok:
		_hud.show_prompt(true, Day1Hud.PROMPT_DOOR_TEXT)
	else:
		_hud.show_prompt(clue_targetable and not open and not GameState.clue_found)


## Camera vs. the door's interact point (same range and angle as the clue). False without a door.
func _door_targetable() -> bool:
	if _door == null or not is_instance_valid(_door) or _camera == null:
		return false
	if not is_instance_valid(_camera):
		return false
	var cam_pos: Vector3 = _camera.global_position
	var cam_forward: Vector3 = -_camera.global_transform.basis.z
	var point: Vector3 = _door.interact_point()
	return InteractMath.is_targetable(cam_pos, cam_forward, point, DOOR_RANGE_M, 35.0)


## The door rule (StalkerLogic.can_close_door) with the scene's current state.
func _door_allowed(targetable: bool) -> bool:
	if _door == null or not is_instance_valid(_door):
		return false
	if _player == null or not is_instance_valid(_player):
		return false
	var player_x: float = _player.global_position.x
	return StalkerLogic.can_close_door(
		GameState.clue_found,
		player_x,
		_door.global_position.x,
		_stalker_caught(),
		targetable,
		_door_closed,
		_ended
	)


## True after a catch, either latched by this scene or reported by the stalker's state.
func _stalker_caught() -> bool:
	if _caught:
		return true
	if _stalker == null or not is_instance_valid(_stalker):
		return false
	return _stalker.get_state() == StalkerLogic.State.CAUGHT


## Interact press on the door. Stalker.check_catch() runs FIRST because this scene's _process runs
## before the stalker's, so a catch in the same frame wins. Returns true when the door closed.
func _try_close_door() -> bool:
	return _press_door(_door_targetable())


## Test seam: the same rule as the press, with the aim check skipped.
func close_exit_door() -> bool:
	return _press_door(true)


func _press_door(targetable: bool) -> bool:
	if _ended or _caught or _door_closed:
		return false
	if _stalker != null and is_instance_valid(_stalker):
		_stalker.check_catch()
	if _caught or not _door_allowed(targetable):
		return false
	_close_door()
	return true


## Latch the close, stop the stalker, freeze the Player, hide the prompt and drop the slab.
func _close_door() -> void:
	_door_closed = true
	_door_clock = 0.0
	_door_close_played = false
	_door_bang_played = false
	if _stalker != null and is_instance_valid(_stalker):
		_stalker.end_chase()
	if _player != null and is_instance_valid(_player):
		_player.process_mode = Node.PROCESS_MODE_DISABLED
	if _hud != null and is_instance_valid(_hud):
		_hud.show_prompt(false)
	_door.close()


## Public test seam: advance the door timeline by `seconds`. Same clock and same result as many
## small steps, because every event is a threshold check on the accumulated time.
func advance_door_sequence(seconds: float) -> void:
	_advance_door_clock(seconds)


## Add delta to the door clock (delta only, no timer node) and fire each event once, in order.
## Nothing runs before the press or after the ending. The ending is latched by _run_ending.
func _advance_door_clock(delta: float) -> void:
	if _door_clock < 0.0 or _ended:
		return
	_door_clock += maxf(delta, 0.0)
	if not _door_close_played and _door_clock >= DOOR_CLOSE_S:
		_door_close_played = true
		AudioManager.play_door_close(_close_emitter)
	if not _door_bang_played and _door_clock >= DOOR_CLOSE_S + DOOR_BANG_DELAY_S:
		_door_bang_played = true
		AudioManager.play_door_bang(_bang_emitter)
	if _door_clock >= DOOR_ENDING_DELAY_S:
		_run_ending()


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
		notify_note_closed()
	elif targetable:
		_hud.show_clue()
		GameState.mark_clue_found()  # idempotent: already-found stays found


## Called when the open clue note is closed. Only the first close starts the 2 s countdown.
func notify_note_closed() -> void:
	if _chase_started or _first_close_elapsed >= 0.0:
		return
	_first_close_elapsed = 0.0


## Count the delay with delta and start the chase once: 2 s after the first close, or as soon as
## the Player (with the clue read) leaves the Crew Room. Never starts if the clue was never read.
func advance_chase_start(delta: float) -> void:
	if _chase_started or _ended or _caught or _door_closed:
		return
	if _first_close_elapsed >= 0.0:
		_first_close_elapsed += maxf(delta, 0.0)
	var player_x: float = _player.global_position.x if _player != null else 0.0
	var left_room: bool = StalkerLogic.has_left_crew_room(GameState.clue_found, player_x)
	if StalkerLogic.should_start_chase(_first_close_elapsed, left_room, _chase_started):
		_start_chase()


## Latch the chase and tell the stalker to start. Never runs twice.
func _start_chase() -> void:
	if _chase_started:
		return
	_chase_started = true
	if _stalker != null and is_instance_valid(_stalker):
		_stalker.start_chase()


## Wire the exit zone once (signal-driven; no overlap polling). Call after _bind_interact().
func _bind_ending(exit_zone: Area3D) -> void:
	_exit_zone = exit_zone
	_exit_zone.body_entered.connect(_on_exit_zone_body_entered)


## Read-only ending state for input handling (task 9.3).
func is_ended() -> bool:
	return _ended


## Only the Player counts. The zone only nudges; closing the exit door ends the game.
func _on_exit_zone_body_entered(body: Node3D) -> void:
	if _ended or _caught or _door_closed:
		return
	if not is_instance_valid(_player) or body != _player:
		return
	_hud.show_exit_nudge(_exit_nudge_text(GameState.clue_found))


## "Close the door." once the clue is found, the old hint before.
func _exit_nudge_text(clue_found: bool) -> String:
	if GameStateLogic.can_end(clue_found, true):
		return Day1Hud.DOOR_NUDGE_TEXT
	return Day1Hud.EXIT_NUDGE_TEXT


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
