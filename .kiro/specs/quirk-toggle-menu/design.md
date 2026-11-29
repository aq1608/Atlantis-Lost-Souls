# Design Document

## Overview

`quirk-toggle-menu` adds one new scene and script, `Day1QuirkPanel` (`game/lost_souls/ui/`), plus edits to
`day1_scene.gd`, `day1_hud.gd`/`.tscn` and `project.godot`. The addon is not touched. The panel is a thin
view: it shows the six booleans of the `PS1Settings` instance that `Day1Scene` owns, reports row clicks
through a signal, and calls `AudioManager.set_master_volume` (added by `audio-atmosphere`). `Day1Scene`
does every state change. No shader or formula is added, so the "shader formula also exists as a pure
function" addon rule does not apply.

### Key design decisions

- **One quirk path.** `Day1Scene.set_quirk(key: StringName)` flips the boolean on `PS1Settings`, calls
  `settings.apply_to(_viewport)` (which already calls `apply()`), then calls `_quirk_panel.refresh()`.
  `_flip_quirk` (keys 1-6) and the panel's `quirk_row_pressed(key)` signal both end in `set_quirk`, so
  the panel is refreshed by the code that changed the value and needs no addon signal or polling.
- **`process_mode`, not `get_tree().paused`.** The panel and `AudioManager` keep running while the Player
  and Stalker are disabled.
- **`Day1Scene._process` is gated explicitly.** `advance_chase_start` and `_update_interact` run from
  `Day1Scene._process`, which `process_mode` on the Player and Stalker does not stop, so `_process`
  returns early while the panel is open (after the `_ended` branch).
- **`Day1Scene` owns the Saved_Volume** as a plain `float`; no third autoload.
- **Tab is also `ui_focus_next`.** The handler marks the event handled, and the row buttons and slider
  use `FOCUS_NONE`.
- **Default font.** The panel uses the project's default font like `Day1Hud`. A bitmap font is out of
  scope.

### Level-dependent facts checked after the ship-dressing merge

The branch now contains the merged ship dressing (commit `dbad3fc`). That work adds only level geometry
in `day1_level.tscn` (13 draw calls, one EXIT sign tilted 35 degrees). It does not touch `day1_scene.gd`,
`day1_hud.gd`, input, or the audio path, so no design decision here changes. The only affected number is
the test baseline: `docs/progress.md` records 276 tests, 0 failures after ship-dressing (it was 217
before). The panel is a screen-space `CanvasLayer`, so it adds no 3D draw calls.

## Architecture

```mermaid
graph TD
    DS[Day1Scene] -->|owns| PS[PS1Settings]
    DS -->|@onready| VP[PS1Viewport]
    DS -->|@onready| HUD[Day1Hud CanvasLayer]
    DS -->|instances, new| QP[Day1QuirkPanel CanvasLayer]
    QP -- quirk_row_pressed key --> DS
    DS -- set_quirk key --> PS
    DS -- apply_to --> VP
    DS -- refresh --> QP
    QP -- volume_changed --> DS
    QP -- slider --> AM[AudioManager]
    QP -- panel_opened / panel_closed --> DS
    DS -- process_mode --> PL[Player]
    DS -- process_mode --> ST[Stalker]
```

### Input flow

```mermaid
sequenceDiagram
    participant Input
    participant Day1Scene
    participant Day1QuirkPanel
    participant PS1Settings
    Input->>Day1Scene: _input(event)
    alt ended / caught / door closing
        Day1Scene-->>Input: return (checked first)
    else Panel_Toggle_Action
        Day1Scene->>Day1QuirkPanel: open() or close()
        Day1Scene->>Day1Scene: get_viewport().set_input_as_handled()
    else panel open
        Day1Scene->>Day1Scene: _flip_quirk(event) keys 1-6 stay live
        Note over Day1Scene: mouse-look and click-to-capture skipped
    else panel closed
        Day1Scene->>Day1Scene: existing look / capture / _flip_quirk
    end
    Day1Scene->>PS1Settings: set_quirk flips boolean, apply_to(viewport)
    Day1Scene->>Day1QuirkPanel: refresh()
```

A row click is consumed by the panel's `Button` (`MOUSE_FILTER_STOP`) and becomes `quirk_row_pressed`,
which `Day1Scene` connects to `set_quirk`.

## Components and Interfaces

### `Day1QuirkPanel`: `game/lost_souls/ui/day1_quirk_panel.gd` + `.tscn`

```gdscript
class_name Day1QuirkPanel
extends CanvasLayer
## Day 1 overlay listing the six PS1Settings quirks and the Master volume. A dumb view: it reads the
## settings, emits signals, and never writes a PS1Settings value.

signal panel_opened
signal panel_closed
## A Quirk_Row was clicked; key is the PS1Settings boolean property name.
signal quirk_row_pressed(key: StringName)
## Emitted on every Volume_Slider change; Day1Scene stores the Saved_Volume.
signal volume_changed(value: float)

const COLOR_ON: Color = Color(0.85, 1.0, 0.85)
const COLOR_OFF: Color = Color(0.6, 0.2, 0.2)
const COLOR_CAUSE: Color = Color(0.6, 0.6, 0.6)
const CAUSE_FONT_SIZE: int = 14
const STATE_MIN_WIDTH: float = 44.0

const QUIRK_ROWS: Array[Dictionary] = [
	{"key": &"snap_enabled", "label": "Vertex jitter", "cause": "GTE fixed-point math, no subpixel precision"},
	{"key": &"affine_enabled", "label": "Texture warping", "cause": "No perspective correction (affine mapping)"},
	{"key": &"fog_enabled", "label": "Depth fog", "cause": "GTE faded colors toward a far color by depth"},
	{"key": &"post_enabled", "label": "Post-process", "cause": "Low-res output; master switch for banding and dither"},
	{"key": &"quant_enabled", "label": "Colour banding", "cause": "15-bit color, 5 bits per channel"},
	{"key": &"dither_enabled", "label": "Dithering", "cause": "Ordered dither hid banding in hardware"},
]

var _settings: PS1Settings
var _state_labels: Dictionary = {}  # StringName -> Label (ON/OFF text)
var _buttons: Dictionary = {}  # StringName -> Button
@onready var _grid: GridContainer = $Panel/Margin/Content/QuirkGrid
@onready var _volume_slider: HSlider = $Panel/Margin/Content/VolumeRow/VolumeSlider


func bind(settings: PS1Settings) -> void:
	_settings = settings
	_build_rows()
	_volume_slider.focus_mode = Control.FOCUS_NONE


func open(saved_volume: float) -> void:
	refresh()
	_volume_slider.set_value_no_signal(saved_volume)
	visible = true
	panel_opened.emit()


func close() -> void:
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return visible


## Re-reads the six booleans and rewrites every ON/OFF label. Called on open and by Day1Scene.set_quirk.
func refresh() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var on: bool = _settings.get(key) as bool
		var state_label: Label = _state_labels[key] as Label
		state_label.text = "ON" if on else "OFF"
		state_label.add_theme_color_override("font_color", COLOR_ON if on else COLOR_OFF)


## Adds three cells per row to the 3-column QuirkGrid: name Button, ON/OFF Label, cause Label.
func _build_rows() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var button: Button = Button.new()
		button.text = row["label"]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_row_pressed.bind(key))
		var state_label: Label = Label.new()
		state_label.custom_minimum_size.x = STATE_MIN_WIDTH
		var cause_label: Label = Label.new()
		cause_label.text = row["cause"]
		cause_label.add_theme_color_override("font_color", COLOR_CAUSE)
		cause_label.add_theme_font_size_override("font_size", CAUSE_FONT_SIZE)
		_buttons[key] = button
		_state_labels[key] = state_label
		_grid.add_child(button)
		_grid.add_child(state_label)
		_grid.add_child(cause_label)


func _on_row_pressed(key: StringName) -> void:
	quirk_row_pressed.emit(key)


func _on_volume_slider_value_changed(value: float) -> void:
	AudioManager.set_master_volume(value)
	volume_changed.emit(value)
```

- `set_value_no_signal` on open avoids a spurious `volume_changed` that would overwrite a never-set
  Saved_Volume (Requirement 4.5).
- `refresh()` sets both the text and the `font_color` override of the ON/OFF label (light for ON, dim
  red for OFF); the cause label's dim grey and size 14 are set once in `_build_rows()`. Colour handling
  adds no `Tween`.
- Every function is under 40 lines; private members start with `_`; node references use `@onready`.
- The panel only reads the six keys listed in `QUIRK_ROWS` (Requirement 3.8) and never writes to
  `PS1Settings` (Requirement 3.3).

### Panel scene tree and layout (spec 8 fix)

The first layout (a 300x220 panel with a `Rows` VBox and a bottom-anchored `VolumeRow`) failed at
1152x648: the rows' minimum width was 500 px, so names, ON/OFF and cause text spilled past the dark
background, and the `VolumeRow` overlapped the Dithering row. The panel is a child of a `CanvasLayer`
that lays out in the window (1152x648), outside `PS1Viewport`, so the 320x240 internal resolution does
not constrain it. The new tree uses containers only, with no hand-placed offsets inside the `Panel`:

```
Day1QuirkPanel (CanvasLayer, script, visible = false)
└── Panel (Panel, about 680 x 270, centred; dark StyleBoxFlat)
    └── Margin (MarginContainer, 12 px on all four sides, full rect)
        └── Content (VBoxContainer)
            ├── Title (Label, "PS1 SETTINGS  -  Tab to close")
            ├── QuirkGrid (GridContainer, columns = 3)   # six rows built by _build_rows()
            │     name Button | ON/OFF Label (min width about 44 px) | cause Label (grey 0.6, size 14)
            └── VolumeRow (HBoxContainer)
                  ├── Label ("Master volume")
                  └── VolumeSlider (HSlider, 0.0 to 1.0, step 0.01, FOCUS_NONE, size flag expand-fill)
```

The `Panel` is centred with anchors 0.5 and symmetric offsets (about -340/-135 to 340/135). That is the
only absolute placement in the scene. The `Panel` keeps its fixed size, and the `VBoxContainer` stacks
the title, the grid and the volume row in that order, so the volume row's top is always below the grid's
bottom. The `@onready` paths are `$Panel/Margin/Content/QuirkGrid` and
`$Panel/Margin/Content/VolumeRow/VolumeSlider`. The `value_changed` connection of the slider targets
`_on_volume_slider_value_changed`, unchanged.

The `Panel` height is sized to its content so no empty band remains under the slider: the 12 px top
margin, the title, the six-row grid, the volume row and the 12 px bottom margin add up to about 270 px.
The height is measured in the layout test, which asserts that the `VolumeRow` bottom plus the 12 px margin
is within about 6 px of the `Panel` bottom (Req 6.8).

### `day1_scene.gd` edits

```gdscript
const QUIRK_PANEL_SCENE: PackedScene = preload("res://lost_souls/ui/day1_quirk_panel.tscn")
const QUIRK_KEYS: Array[StringName] = [
	&"snap_enabled", &"affine_enabled", &"fog_enabled",
	&"post_enabled", &"quant_enabled", &"dither_enabled",
]

var _quirk_panel: Day1QuirkPanel
var _saved_volume: float = -1.0  # -1.0 means "never set" (Req 4.5)
var _player_mode_before_panel: int = Node.PROCESS_MODE_INHERIT
var _stalker_mode_before_panel: int = Node.PROCESS_MODE_INHERIT


func _bind_quirk_panel() -> void:
	_quirk_panel = QUIRK_PANEL_SCENE.instantiate() as Day1QuirkPanel
	add_child(_quirk_panel)
	_quirk_panel.bind(settings)
	_quirk_panel.quirk_row_pressed.connect(set_quirk)
	_quirk_panel.volume_changed.connect(_on_volume_changed)
	_quirk_panel.panel_opened.connect(_on_quirk_panel_opened)
	_quirk_panel.panel_closed.connect(_on_quirk_panel_closed)


## The only path that changes a quirk boolean on Day 1 (keys 1-6 and the panel's row click).
func set_quirk(key: StringName) -> void:
	if not QUIRK_KEYS.has(key):
		return
	settings.set(key, not (settings.get(key) as bool))
	settings.apply_to(_viewport)
	_quirk_panel.refresh()
```

`_flip_quirk(event)` keeps its role but becomes a lookup from the six `ps1_toggle_*` actions to
`QUIRK_KEYS` that calls `set_quirk(key)`; it no longer assigns booleans or calls `apply_to` itself.

**`_input`** (design bugs a, b, d):

```gdscript
func _input(event: InputEvent) -> void:
	if _ended or _caught or _door_closed:  # (b) checked BEFORE the Tab check
		return
	if event.is_action_pressed("ps1_toggle_panel"):
		_toggle_quirk_panel()
		get_viewport().set_input_as_handled()  # (d) Tab is also ui_focus_next
		return
	if _quirk_panel.is_open():
		_flip_quirk(event)  # (a) keys 1-6 stay live; mouse-look and click-to-capture are skipped
		return
	... # existing look / capture / _flip_quirk branches, unchanged
```

`_door_closed` is included because the door-closing sequence leads to the ending and must not be
interrupted by an open panel (Requirement 1.6).

**`_process`** (design bug c): after the existing `_ended` branch, add
`if _quirk_panel.is_open(): return`, before `_advance_door_clock`, `advance_chase_start` and
`_update_interact`. The Chase_Countdown (`_first_close_elapsed`) therefore stops advancing while the
panel is open and continues from the same value after close (Requirement 2.7). The panel cannot open
during the door clock (Requirement 1.6), so skipping the door clock loses nothing.

```gdscript
func _toggle_quirk_panel() -> void:
	if _quirk_panel.is_open():
		_quirk_panel.close()
	else:
		_quirk_panel.open(maxf(_saved_volume, 0.0))


func _on_volume_changed(value: float) -> void:
	_saved_volume = value


## Called from _bind_audio() right after AudioManager.reset(), before start().
func _reapply_saved_volume() -> void:
	if _saved_volume >= 0.0:
		AudioManager.set_master_volume(_saved_volume)


func _on_quirk_panel_opened() -> void:
	_player_mode_before_panel = _player.process_mode
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	if _stalker != null and is_instance_valid(_stalker):
		_stalker_mode_before_panel = _stalker.process_mode
		_stalker.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud_node.hide_hint()


func _on_quirk_panel_closed() -> void:
	_player.process_mode = _player_mode_before_panel
	if _stalker != null and is_instance_valid(_stalker):
		_stalker.process_mode = _stalker_mode_before_panel
	# The mouse stays released; _handle_capture re-captures on the next click (Req 1.5).
```

A volume chosen in one `Day1Scene` instance is lost on `reload_current_scene()` because the fresh
instance starts at `-1.0`. This is accepted and listed in Out of Scope.

### `day1_hud.gd` / `day1_hud.tscn` edits (Hint_Line)

```gdscript
const HINT_TEXT: String = "Tab: PS1 settings"
const HINT_DURATION_S: float = 5.0

@onready var _hint_line: Label = $HintLine
var _hint_elapsed: float = 0.0
var _hint_active: bool = false


func show_hint() -> void:
	_hint_line.text = HINT_TEXT
	_hint_line.visible = true
	_hint_active = true
	_hint_elapsed = 0.0


func hide_hint() -> void:
	_hint_line.visible = false
	_hint_active = false


func advance_hint(delta: float) -> void:
	if not _hint_active:
		return
	_hint_elapsed += delta
	if _hint_elapsed >= HINT_DURATION_S:
		hide_hint()
```

`Day1Scene._ready()` calls `_hud_node.show_hint()` once after `_resolve_nodes()`. `_process` calls
`_hud_node.advance_hint(delta)` right after the `_ended` branch and before the panel-open early return, so
the timer behaves the same whether or not the panel is open (the hint is already hidden on open).

### Input Map addition: `game/project.godot`

One new `[input]` action `ps1_toggle_panel` (Tab, `physical_keycode` 4194306), added in the same format
as the six `ps1_toggle_*` actions, after `ps1_toggle_dither` and before `move_forward`. No key is
hardcoded in GDScript.

## Data Models

### Quirk row entry (panel-internal, not persisted)

| Field | Type | Notes |
| --- | --- | --- |
| `key` | `StringName` | PS1Settings boolean property name |
| `label` | `String` | Row title shown to the player |
| `cause` | `String` | One-line hardware-cause text from `ps1-fidelity.md` |

### Saved_Volume

A single `float` on `Day1Scene`: `[0.0, 1.0]` once set, or the sentinel `-1.0` for "never set".

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system-essentially, a formal statement about what the system should do. Properties serve as the bridge
between human-readable specifications and machine-verifiable correctness guarantees.*

This feature is mostly UI wiring, so most criteria are covered by example-based smoke tests (see Testing
Strategy). Six criteria vary meaningfully over a small input space and are cheap to run in memory.

### Property 1: set_quirk flips exactly the targeted quirk

For any of the six quirk keys and any starting values of the six booleans, calling `set_quirk(key)`
inverts that key's boolean and leaves the other five unchanged, and calling it a second time restores the
original six values.

**Validates: Requirements 3.4, 3.5, 3.6**

### Property 2: The panel display matches PS1Settings after any set_quirk sequence

For any sequence of `set_quirk` calls over the six keys, and for any starting values, each Quirk_Row's
ON/OFF text equals the matching PS1Settings boolean immediately after every call, and equals it again
after the panel is closed and reopened.

**Validates: Requirements 3.4, 3.5, 3.7**

### Property 3: A row press reports its own key and changes no setting

For any of the six Quirk_Rows and any starting values of the six booleans, pressing that row's button
emits `quirk_row_pressed` exactly once with that row's key, and no PS1Settings value changes.

**Validates: Requirements 3.3**

### Property 4: Opening then closing the panel restores process_mode exactly

For any starting `process_mode` of the Player and, independently, of the Stalker, drawn from the five
values `PROCESS_MODE_INHERIT`, `PROCESS_MODE_PAUSABLE`, `PROCESS_MODE_ALWAYS`, `PROCESS_MODE_WHEN_PAUSED`
and `PROCESS_MODE_DISABLED` (an already `PROCESS_MODE_DISABLED` node stays `PROCESS_MODE_DISABLED` after
close, Req 2.5), opening the Quirk_Panel sets both to `PROCESS_MODE_DISABLED`, and closing
it restores each to exactly its pre-open value.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5**

### Property 5: The Saved_Volume mirrors the slider's last value

For any sequence of Volume_Slider values in `[0.0, 1.0]`, after each change the Saved_Volume on
Day1Scene equals the most recent slider value, and the Master bus reflects that linear value through
`set_master_volume`.

**Validates: Requirements 4.3**

### Property 6: A Saved_Volume survives the owning scene's reset-then-reapply call

For any Saved_Volume in `[0.0, 1.0]` set on a Day1Scene instance, running `_bind_audio()` again on that
same instance leaves the Master bus at that Saved_Volume, not at `AudioManager`'s post-`reset()` default.

**Validates: Requirements 4.4**

## Error Handling

- **Missing `_stalker`.** `_on_quirk_panel_opened`/`_closed` guard with `is_instance_valid(_stalker)`,
  the same pattern the file already uses.
- **Unknown key.** `set_quirk` returns without effect for a key outside `QUIRK_KEYS`, so a stray signal
  argument can never write an arbitrary property on `PS1Settings`.
- **Volume never set.** `_reapply_saved_volume()` is a no-op while `_saved_volume < 0.0`, so a fresh run
  keeps the default Master level (Requirement 4.5). `open()` uses `set_value_no_signal`, so merely
  opening the panel does not set the Saved_Volume.
- **Panel toggled during the ending, a catch, or the door sequence.** The `_input` guard returns first
  (Requirement 1.6).
- **Scene reload.** A volume chosen before `reload_current_scene()` is lost (Out of Scope).

## Testing Strategy

Property tests use gdUnit4 fuzzers, fixed seed 42, at least 500 iterations, one test per property, each
tagged `# Feature: quirk-toggle-menu, Property N: <title>`. They are never run with
`reload_current_scene()`; a restart is simulated by calling `_bind_audio()` again or by freeing and
re-instantiating the scene, as `stalker_smoke_base.gd` does. Baseline before this spec: 276 tests,
0 failures, 0 orphans.

**Unit tests** (example-based, in `test_quirk_panel_scene.gd` unless noted; Day 1 scene instances come
from the `stalker_smoke_base.gd` spawn helper, because the chase test needs its note-close helpers):

- `test_panel_starts_hidden_and_opens_with_six_rows` (Req 1.2, 3.1, 3.2, 4.2).
- `test_second_toggle_closes_panel` (Req 1.3).
- **a.** `test_quirk_keys_stay_live_while_panel_open`: open the panel, send the `ps1_toggle_snap` action
  event to `Day1Scene._input`, assert `snap_enabled` flipped and the panel row shows the new state
  (Req 3.5).
- **a.** `test_mouse_look_and_capture_ignored_while_panel_open`: with the panel open, a mouse-motion and
  a mouse-button event leave the Player's look and the mouse mode untouched (Req 2.8).
- **b.** `test_panel_cannot_open_when_ended`, `..._when_caught`, `..._when_door_closed`: set the latch,
  send the toggle event, assert the panel stays closed (Req 1.6). A fourth case asserts the check comes
  first: with `_caught` set and the panel already open, the toggle press does not close it either.
- **c.** `test_chase_countdown_frozen_while_panel_open`: close the note, advance 0.5 s, open the panel,
  advance 5 s, assert `_chase_started` is false; close the panel, advance until 1.5 s of countdown are
  left, assert the chase has started and not before (Req 2.7).
- **d.** `test_toggle_marks_input_handled`: send the toggle event to `_input`, assert
  `get_viewport().is_input_handled()` (Req 1.7).
- **d.** `test_row_buttons_and_slider_have_focus_none` (Req 1.8), in `test_quirk_panel_smoke.gd`.
- `test_panel_keeps_processing_while_player_disabled` (Req 2.6).
- Hint_Line: visible after ready, hidden after `HINT_DURATION_S` of accumulated `delta`, hidden
  immediately on open (Req 5.1, 5.3, 5.4).
- Fresh scene, `_bind_audio()` leaves the Master bus at `AudioManager.DEFAULT_BUS_DB` (Req 4.5).
- `test_addon_unchanged`-style check is a manual `git diff` of `game/addons/ps1_resurrect/` at the final
  checkpoint (Req 7.3).

**Property tests:** Property 3 in `test_quirk_panel_smoke.gd` (panel only, no scene). Properties 1-2 in
`test_quirk_scene_properties.gd`. Properties 4-6 in `test_quirk_panel_properties.gd`. Fuzz inputs: an index in
`[0, 5]` for the key, a `bool` per starting value, a list of indices for sequences, a float in
`[0.0, 1.0]` for volume, and the five `process_mode` values `PROCESS_MODE_INHERIT`, `PROCESS_MODE_PAUSABLE`, `PROCESS_MODE_ALWAYS`,
`PROCESS_MODE_WHEN_PAUSED` and `PROCESS_MODE_DISABLED` for Property 4. The volume
boundaries 0.0 and 1.0 are explicit example cases.

- **Layout smoke test** (`test_quirk_panel_layout.gd`, Req 6.4, 6.5, 6.8; it also asserts the `Panel`
  is 680 x 270, centred, and that `VolumeRow` bottom + 12 px is within about 6 px of the `Panel` bottom): instantiate the panel scene,
  `bind` a fresh `PS1Settings`, add it under a `SubViewport` sized 1152x648 (or a `Window` of that size),
  open it, wait one process frame so containers lay out, then assert that the global rects of `QuirkGrid`
  and `VolumeRow` both lie inside the global rect of `Panel`, and that `VolumeRow`'s top is at or below
  `QuirkGrid`'s bottom. Headless gdUnit has no renderer, but `Control` layout still runs when the
  control is inside a viewport of that size.

**Not automated:** the visual look of the panel (colours, spacing; Requirement 6) is checked by eye, and
the web behavior of Tab and pointer lock belongs to spec 9.

## Steering and Requirements Compliance

- **Addon independence** (`tech.md`): no addon file changes at all (Requirement 7.3).
- **One PS1Settings resource:** the panel reads the instance Day1Scene owns; no second resource.
- **Signals between nodes:** `quirk_row_pressed`, `panel_opened`, `panel_closed`, `volume_changed`.
- **Two autoloads only:** no new autoload.
- **Functions under 40 lines, `@onready`, `delta` for timers, Input Map only, underscore for private
  members:** followed above.
- **No `user://`, no network, no analytics:** Saved_Volume is memory-only (Requirement 4.6).

| Requirement | Design element |
| --- | --- |
| 1 (open/close) | `ps1_toggle_panel`, `_input` order, `set_input_as_handled`, `FOCUS_NONE` |
| 2 (pause) | `_on_quirk_panel_opened`/`_closed`, `_process` early return, `_input` open branch |
| 3 (quirk rows) | `QUIRK_ROWS`, `quirk_row_pressed`, `set_quirk`, `refresh`, Properties 1-3 |
| 4 (volume) | `_saved_volume`, `_reapply_saved_volume`, Properties 5-6 |
| 5 (hint line) | `Day1Hud.show_hint/hide_hint/advance_hint` |
| 6 (presentation) | `CanvasLayer`, default font, no `Tween`, container-only panel tree, `refresh()` colours, layout smoke test |
| 7 (addon independence) | No addon edits; panel under `game/lost_souls/ui/` |
