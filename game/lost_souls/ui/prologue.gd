class_name Prologue
extends CanvasLayer
## Intro overlay: title, sinking shot, text, then done. A stage machine run by advance(delta).
## Day1Scene decides when to open, begin and skip it. It starts the audio from `began`.

signal opened
signal began
signal stage_changed(stage: int)
signal reveal_started
signal finished(skipped: bool)

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const VIEWPORT_SCENE: PackedScene = preload("res://addons/ps1_resurrect/nodes/ps1_viewport.tscn")
const FOG_COLOR: Color = Color(0.01, 0.03, 0.08)
const LINE_FONT_SIZE: int = 20

var _open: bool = false
var _stage: int = PrologueInfo.Stage.DONE
var _elapsed: float = 0.0
var _groan_played: bool = false
var _revealed: bool = false
var _original: PS1Settings
var _settings: PS1Settings
var _viewport: PS1Viewport
var _shot: SinkingShot
var _lines: Array[Label] = []

@onready var _root: Control = $Root
@onready var _background: ColorRect = $Root/Background
@onready var _title_screen: Control = $Root/TitleScreen
@onready var _title_label: Label = $Root/TitleScreen/TitleBox/TitleLabel
@onready var _prompt_label: Label = $Root/TitleScreen/TitleBox/PromptLabel
@onready var _text_screen: Control = $Root/TextScreen
@onready var _lines_box: VBoxContainer = $Root/TextScreen/LinesBox
@onready var _day_screen: Control = $Root/DayScreen
@onready var _day_label: Label = $Root/DayScreen/DayLabel


func _ready() -> void:
	_title_label.text = PrologueInfo.TITLE_TEXT
	_prompt_label.text = PrologueInfo.PROMPT_TEXT
	_day_label.text = PrologueInfo.DAY_TEXT
	_build_lines()


## Keeps the game's settings and a duplicate: the shot's fog never touches the real settings.
func bind(settings: PS1Settings) -> void:
	_original = settings
	_settings = settings.duplicate() as PS1Settings


## Shows the title screen. Does nothing when already open.
func open() -> void:
	if _open:
		return
	_open = true
	_stage = PrologueInfo.Stage.TITLE
	_elapsed = 0.0
	_groan_played = false
	_revealed = false
	_title_screen.visible = true
	_text_screen.visible = false
	_day_screen.visible = false
	_background.modulate.a = 1.0
	visible = true
	opened.emit()


## Title click: builds the shot viewport and enters SINKING. Only works in the TITLE stage.
func begin() -> void:
	if not _open or _stage != PrologueInfo.Stage.TITLE:
		return
	if _settings == null:
		_settings = PS1Settings.new()
	_build_viewport()
	_title_screen.visible = false
	_enter(PrologueInfo.Stage.SINKING)
	_update_visuals()
	began.emit()


## Ends the prologue now. Does nothing when it is not open.
func skip() -> void:
	_finish(true)


func advance(delta: float) -> void:
	if not _open or _stage == PrologueInfo.Stage.TITLE:
		return  # the title waits for the click, whatever delta arrives
	_elapsed += maxf(delta, 0.0)
	_play_groan_once()  # before the stage loop, so one big delta still requests it
	var target: int = PrologueInfo.stage_at(_elapsed)
	while _open and _stage < target:
		_enter(_stage + 1)
	if _open:
		_update_visuals()


func stage() -> int:
	return _stage


func elapsed() -> float:
	return _elapsed


func is_open() -> bool:
	return _open


func _build_lines() -> void:
	for text: String in PrologueInfo.TEXT_LINES:
		var line: Label = Label.new()
		line.text = text
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", LINE_FONT_SIZE)
		line.modulate.a = 0.0
		line.name = "Line%d" % _lines.size()
		_lines_box.add_child(line)
		_lines.append(line)


func _build_viewport() -> void:
	_viewport = VIEWPORT_SCENE.instantiate() as PS1Viewport
	_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_viewport)
	_root.move_child(_viewport, _background.get_index() + 1)
	var sub: SubViewport = _viewport.content_root() as SubViewport
	sub.own_world_3d = true  # the corridor's meshes and lights stay out of the shot
	_settings.apply_to(_viewport)
	_shot = SHOT_SCENE.instantiate() as SinkingShot
	sub.add_child(_shot)


func _free_shot() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_shot = null


func _enter(stage_id: int) -> void:
	if stage_id == PrologueInfo.Stage.DONE:
		_emit_reveal()
		_finish(false)
		return
	_stage = stage_id
	if stage_id == PrologueInfo.Stage.TEXT:
		_free_shot()
		_text_screen.visible = true
	stage_changed.emit(stage_id)


func _finish(skipped: bool) -> void:
	if not _open:
		return
	_open = false
	_stage = PrologueInfo.Stage.DONE
	visible = false
	_free_shot()
	_restore_fog()
	stage_changed.emit(PrologueInfo.Stage.DONE)
	finished.emit(skipped)


func _update_visuals() -> void:
	if _stage == PrologueInfo.Stage.SINKING and _shot != null:
		_shot.set_time(_elapsed)
		_apply_fog()
	elif _stage == PrologueInfo.Stage.TEXT:
		_update_text(PrologueInfo.text_time(_elapsed))


func _update_text(t: float) -> void:
	var fade: float = PrologueInfo.lines_alpha(t)
	for i: int in range(_lines.size()):
		_lines[i].modulate.a = PrologueInfo.line_alpha(i, t) * fade
	var in_day: bool = t >= PrologueInfo.DAY_START_S
	_day_screen.visible = in_day
	_day_label.modulate.a = PrologueInfo.day_alpha(t)
	_background.modulate.a = PrologueInfo.black_alpha(t)
	if in_day:
		_emit_reveal()


func _emit_reveal() -> void:
	if _revealed:
		return
	_revealed = true
	_restore_fog()
	reveal_started.emit()


func _apply_fog() -> void:
	_settings.fog_color = FOG_COLOR
	_settings.fog_near = SinkingMath.fog_near(_elapsed)
	_settings.fog_far = SinkingMath.fog_far(_elapsed)
	_settings.apply()  # the only place that touches the GPU globals


## Puts the game's own fog values back on the shader globals.
func _restore_fog() -> void:
	if _original != null:
		_original.apply()


func _play_groan_once() -> void:
	if _groan_played or _stage != PrologueInfo.Stage.SINKING:
		return
	if _elapsed >= SinkingMath.GROAN_S:
		_groan_played = true
		AudioManager.play_hull_groan()
