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
const INK_COLOUR: Color = Color(0.16, 0.11, 0.08)
const CLUE_BBCODE: String = (
	"To whoever finds this \u2014\n\n"
	+ "The Atlantis went down wrong. Fast, and [color=#291c1466]in stages,[/color] "
	+ "like the sea was taking her a deck at a time.\n\n"
	+ "Water came through bulkheads that were sealed an hour ago.\n\n"
	+ "Whatever drowned the old land [color=#291c1466]under us[/color] "
	+ "is taking the ship the same way.\n\n"
	+ "[b]This was no accident.[/b]\n\n"
	+ "[right]\u2014 crew[/right]"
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
const CLUE_SLIDE_PX: float = 24.0
const CLUE_FADE_IN_S: float = 0.25
const CLUE_FADE_OUT_S: float = 0.15

var _clue_open: bool = false
var _clue_tween: Tween
var _page_rest: Vector2 = Vector2.ZERO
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
@onready var _clue_display: Control = $ClueDisplay
@onready var _clue_dim: ColorRect = $ClueDisplay/ClueDim
@onready var _clue_page: TextureRect = $ClueDisplay/CluePage
@onready var _clue_letter: RichTextLabel = $ClueDisplay/CluePage/ClueLetter
@onready var _exit_nudge: Label = $ExitNudge
@onready var _ending_screen: ColorRect = $EndingScreen
@onready var _ending_label: Label = $EndingScreen/EndingLabel
@onready var _catch_screen: ColorRect = $CatchScreen
@onready var _hint_line: Label = $HintLine
@onready var _day_line: Label = $DayLine


func _ready() -> void:
	_interact_prompt.visible = false
	_clue_display.visible = false
	_clue_page.texture = ImageTexture.create_from_image(
		NotePaper.build_base(48, 80, NotePaper.CLUE_SEED)
	)
	_clue_letter.text = CLUE_BBCODE
	get_viewport().size_changed.connect(_on_viewport_resized)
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


## Show the clue letter (non-blocking overlay). The default text shows the formatted letter;
## any other text is shown literally.
func show_clue(text: String = CLUE_TEXT) -> void:
	hide_hint()
	_clue_open = true
	_kill_clue_tween()
	_clue_letter.text = CLUE_BBCODE if text == CLUE_TEXT else ClueLayout.escape_bbcode(text)
	layout_for(get_viewport().get_visible_rect().size)
	_page_rest = _clue_page.position
	_clue_page.position = _page_rest + Vector2(0.0, CLUE_SLIDE_PX)
	_clue_page.modulate.a = 0.0
	_clue_dim.modulate.a = 0.0
	_clue_dim.visible = true
	_clue_page.visible = true
	_clue_display.visible = true
	_clue_tween = create_tween().set_parallel(true)
	_clue_tween.tween_property(_clue_page, "modulate:a", 1.0, CLUE_FADE_IN_S)
	_clue_tween.tween_property(_clue_page, "position:y", _page_rest.y, CLUE_FADE_IN_S)
	_clue_tween.tween_property(_clue_dim, "modulate:a", 1.0, CLUE_FADE_IN_S)


## Fade the clue out, then hide it. The open flag drops at once.
func hide_clue() -> void:
	if not _clue_open:
		return
	_clue_open = false
	_kill_clue_tween()
	_clue_tween = create_tween().set_parallel(true)
	_clue_tween.tween_property(_clue_page, "modulate:a", 0.0, CLUE_FADE_OUT_S)
	_clue_tween.tween_property(_clue_dim, "modulate:a", 0.0, CLUE_FADE_OUT_S)
	_clue_tween.chain().tween_callback(_finish_clue_hide)


func clue_tween() -> Tween:
	return _clue_tween


func is_clue_open() -> bool:
	return _clue_open


## Size and place the page, letter margins, font sizes and line separation for a window size.
func layout_for(window: Vector2) -> void:
	var rect: Rect2 = ClueLayout.page_rect(window)
	_clue_page.position = rect.position
	_clue_page.size = rect.size
	_clue_page.pivot_offset = rect.size * 0.5
	var m: Vector4 = ClueLayout.letter_margins(rect.size)
	_clue_letter.offset_left = m.x
	_clue_letter.offset_top = m.y
	_clue_letter.offset_right = -m.z
	_clue_letter.offset_bottom = -m.w
	var px: int = ClueLayout.font_size(window.y)
	_clue_letter.add_theme_font_size_override("normal_font_size", px)
	_clue_letter.add_theme_font_size_override("bold_font_size", px)
	_clue_letter.add_theme_constant_override("line_separation", ClueLayout.line_separation(px))


func _on_viewport_resized() -> void:
	layout_for(get_viewport().get_visible_rect().size)


func _kill_clue_tween() -> void:
	if _clue_tween != null and _clue_tween.is_valid():
		_clue_tween.kill()
	_clue_tween = null


func _finish_clue_hide() -> void:
	if not _clue_open:
		_hide_clue_nodes()


func _close_clue_now() -> void:
	_clue_open = false
	_kill_clue_tween()
	_hide_clue_nodes()


func _hide_clue_nodes() -> void:
	_clue_display.visible = false
	_clue_dim.visible = false
	_clue_page.visible = false
	_clue_page.modulate.a = 1.0
	_clue_dim.modulate.a = 1.0
	if _page_rest != Vector2.ZERO:
		_clue_page.position = _page_rest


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
	_close_clue_now()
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
	_close_clue_now()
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
