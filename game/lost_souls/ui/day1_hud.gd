class_name Day1Hud
extends CanvasLayer
## Day 1 HUD view. Sits on a CanvasLayer above the PS1Viewport so text renders at native window
## resolution (not downscaled to 320x240). A dumb view: no input polling, no GameState access.
## The Day1Scene controller calls the methods below.

const CLUE_TEXT: String = (
	"The Atlantis went down wrong \u2014 fast, and in stages, like the sea was taking her "
	+ "a deck at a time. Water came through bulkheads that were sealed an hour ago. "
	+ "Whatever drowned the old land under us is taking the ship the same way. "
	+ "This was no accident. \u2014 crew, to whoever finds this"
)
const EXIT_NUDGE_TEXT: String = "I should find out what happened first."
const ENDING_TEXT: String = "6 days remain"
const PROMPT_READ_TEXT: String = "[E] Read note"
const PROMPT_DOOR_TEXT: String = "[E] Close door"
const DOOR_NUDGE_TEXT: String = "Close the door."
const NUDGE_HOLD_SECONDS: float = 3.0
const NUDGE_FADE_SECONDS: float = 1.0
const ENDING_FADE_SECONDS: float = 3.0
const HINT_TEXT: String = "Tab: PS1 settings"
const HINT_DURATION_S: float = 5.0

var _hint_elapsed: float = 0.0
var _hint_active: bool = false
var _day_line_elapsed: float = 0.0
var _day_line_active: bool = false
var _ending_started: bool = false
var _nudge_tween: Tween
var _ending_tween: Tween
var _catch_started: bool = false
var _catch_tween: Tween

@onready var _interact_prompt: Label = $InteractPrompt
@onready var _clue_display: Panel = $ClueDisplay
@onready var _clue_label: Label = $ClueDisplay/ClueLabel
@onready var _exit_nudge: Label = $ExitNudge
@onready var _ending_screen: ColorRect = $EndingScreen
@onready var _ending_label: Label = $EndingScreen/EndingLabel
@onready var _catch_screen: ColorRect = $CatchScreen
@onready var _hint_line: Label = $HintLine
@onready var _day_line: Label = $DayLine


func _ready() -> void:
	_interact_prompt.visible = false
	_clue_display.visible = false
	_clue_label.text = CLUE_TEXT
	_exit_nudge.text = EXIT_NUDGE_TEXT
	_exit_nudge.visible = false
	_ending_label.text = ENDING_TEXT
	_ending_screen.modulate.a = 0.0
	_ending_screen.visible = false
	_catch_screen.modulate.a = 0.0
	_catch_screen.visible = false
	_day_line.visible = false


## Show or hide the interact prompt. An empty text keeps the "[E] Read note" label text.
## The text is set whenever the prompt is shown.
func show_prompt(on: bool, text: String = "") -> void:
	if on:
		_interact_prompt.text = PROMPT_READ_TEXT if text.is_empty() else text
	_interact_prompt.visible = on


## Show the clue panel with the given text (non-blocking overlay).
func show_clue(text: String = CLUE_TEXT) -> void:
	_clue_label.text = text
	_clue_display.visible = true


func hide_clue() -> void:
	_clue_display.visible = false


func is_clue_open() -> bool:
	return _clue_display.visible


## Show the exit nudge, hold briefly, then fade it out. Safe to call repeatedly.
func show_exit_nudge(text: String = "") -> void:
	_exit_nudge.text = EXIT_NUDGE_TEXT if text.is_empty() else text
	if _nudge_tween != null and _nudge_tween.is_valid():
		_nudge_tween.kill()
	_exit_nudge.modulate.a = 1.0
	_exit_nudge.visible = true
	_nudge_tween = create_tween()
	_nudge_tween.tween_interval(NUDGE_HOLD_SECONDS)
	_nudge_tween.tween_property(_exit_nudge, "modulate:a", 0.0, NUDGE_FADE_SECONDS)
	_nudge_tween.tween_callback(_hide_nudge)


## Fade in the "6 days remain" screen. Idempotent; the final state persists.
func show_ending() -> void:
	if _ending_started or _catch_started:
		return
	_ending_started = true
	_interact_prompt.visible = false
	_clue_display.visible = false
	_exit_nudge.visible = false
	_ending_screen.modulate.a = 0.0
	_ending_screen.visible = true
	_ending_tween = create_tween()
	_ending_tween.tween_property(_ending_screen, "modulate:a", 1.0, ENDING_FADE_SECONDS)


## Fade to black over duration seconds. Idempotent. Ignored once the ending screen has started.
func show_catch(duration: float = 1.0) -> void:
	if _catch_started or _ending_started:
		return
	_catch_started = true
	_interact_prompt.visible = false
	_clue_display.visible = false
	_exit_nudge.visible = false
	_catch_screen.modulate.a = 0.0
	_catch_screen.visible = true
	_catch_tween = create_tween()
	_catch_tween.tween_property(_catch_screen, "modulate:a", 1.0, maxf(duration, 0.0))


func is_catch_started() -> bool:
	return _catch_started


## Show the "Tab: PS1 settings" hint and restart its delta-counted timer (no tween, no fade).
func show_hint() -> void:
	_hint_line.text = HINT_TEXT
	_hint_line.visible = true
	_hint_active = true
	_hint_elapsed = 0.0


## Hide the hint immediately and stop its timer.
func hide_hint() -> void:
	_hint_line.visible = false
	_hint_active = false


## Advance the hint timer by delta seconds; hides the hint once HINT_DURATION_S has elapsed.
func advance_hint(delta: float) -> void:
	if _day_line_active:
		_advance_day_line(delta)
		return
	if not _hint_active:
		return
	_hint_elapsed += delta
	if _hint_elapsed >= HINT_DURATION_S:
		hide_hint()


func _hide_nudge() -> void:
	_exit_nudge.visible = false


## Show the Day line (text from PrologueInfo) and start its delta-counted timer (no tween).
func show_day_line() -> void:
	_day_line.text = PrologueInfo.DAY_LINE_TEXT
	_day_line.visible = true
	_day_line_active = true
	_day_line_elapsed = 0.0


func is_day_line_visible() -> bool:
	return _day_line.visible


func _advance_day_line(delta: float) -> void:
	_day_line_elapsed += delta
	if _day_line_elapsed >= PrologueInfo.DAY_LINE_DURATION_S:
		_day_line.visible = false
		_day_line_active = false
		show_hint()
