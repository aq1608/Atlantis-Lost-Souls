# Design Document

## Overview

`controls-help` adds two small scripts and one scene under `game/lost_souls/ui/`, edits `day1_scene.gd`
and the Quirk_Panel, and changes a few test helpers. The addon, the Player, the flashlight, the stalker,
the HUD and `project.godot` are not touched.

- `ControlsInfo` (`controls_info.gd`, `class_name ControlsInfo`, `extends RefCounted`): the Controls_Table
  `ROWS`, the card strings, and the pure function `summary_line()`. The only place the control text exists.
- `Day1ControlsCard` (`day1_controls_card.gd` and `.tscn`): a `CanvasLayer` view with signals `card_opened`
  and `card_closed`. It reads `ControlsInfo` and never touches game state.
- `Day1Scene` opens the card at the end of mounting on the first run, pauses the Player and the Stalker, and
  closes the card on the first left click, capturing the mouse in that same event.
- `Day1QuirkPanel` gains one `ControlsLine` label built from `ControlsInfo`.

No shader or formula is added, so the addon rule "every shader formula also exists as a pure function" does
not apply.

### Key design decisions

- **`ControlsInfo` over a `Day1Hud` constant.** The card and the Quirk_Panel both read the table. A
  `Day1Hud` constant would make the panel depend on the HUD's script. `ControlsInfo` has no scene, so its
  pure function and its Input Map check run in a plain test suite (testing steering: pure logic is tested
  before a scene uses it). It is not an autoload (two-autoload rule).
- **Separate scene, same pattern as the quirk panel.** `Day1ControlsCard` is a dumb view. `Day1Hud` and its
  tests stay as they are.
- **`CenterContainer` > `PanelContainer`.** The card's height follows its content, so there is no offset to
  tune and no empty band.
- **`Controls_Seen` is a `static var` on `Day1Scene`.** See Resolved Decision 4 in the requirements. The
  restart path creates a new instance through `reload_current_scene()`; the script and its statics stay
  loaded.
- **The card's click is the capture.** `_ready()` no longer calls `_capture_mouse()`. The Card_Click handler
  calls it synchronously, inside the input event, which is what web pointer lock requires.
- **`_input`, not `_unhandled_input`.** The PS1Viewport's full-window Controls consume mouse events before
  `_unhandled_input` (documented in `day1_scene.gd`), so the card check sits at the top of `_input`.
- **Test seam `show_controls_card`.** Existing suites that spawn the scene set it to false, like
  `auto_restart`. With it false the scene starts the hint in `_ready()` as before.
- **Observable capture.** In headless Godot 4.7.2 `Input.mouse_mode` reads back VISIBLE after being set to
  CAPTURED (checked with a scratch script outside the repo). `Day1Scene.is_mouse_capture_requested()` records
  the last request so tests can assert it.

### Checked facts

| Fact | Where it was checked |
| --- | --- |
| All eight controls match the Input Map and the code (table in the requirements) | `game/project.godot`, `player.gd`, `flashlight.gd`, `day1_scene.gd` |
| `interact` is the E key only; no mouse button is bound to any action | `game/project.godot` `[input]` |
| `_ready()` calls `_capture_mouse()` last; the focus-in notification calls it too | `day1_scene.gd` |
| `reload_current_scene()` is used by `_request_restart()` (catch) and by the Enter restart in `_process` | `day1_scene.gd` |
| `GameState.reset()` runs in every `_ready()`, so it cannot hold a flag that must survive a restart | `game_state.gd`, `day1_scene.gd` |
| A static function can be called with `call` on a `GDScript` resource | scratch script, Godot 4.7.2 headless |
| Existing tests that assert CAPTURED: none. Tests that set it by hand: `test_stalker_smoke.gd` line 411 | grep of `game/tests/` |
| `test_web_safety_scan.gd` scans game scripts for forbidden tokens such as `user://`, so new scripts and comments must not contain them | `test_web_safety_scan.gd` |

## Architecture

```mermaid
graph TD
    DS[Day1Scene] -->|static var| CS[_controls_seen]
    DS -->|instances, new| CC[Day1ControlsCard CanvasLayer 20]
    DS -->|instances| QP[Day1QuirkPanel CanvasLayer 20]
    DS -->|@onready| HUD[Day1Hud CanvasLayer 10]
    CC -->|reads| CI[ControlsInfo ROWS]
    QP -->|reads summary_line| CI
    CC -- card_opened / card_closed --> DS
    DS -- process_mode --> PL[Player]
    DS -- process_mode --> ST[Stalker]
    DS -- show_hint after close --> HUD
```

### Start and first click

```mermaid
sequenceDiagram
    participant Scene as Day1Scene
    participant Card as Day1ControlsCard
    participant Hud as Day1Hud
    participant Input
    Scene->>Scene: _ready: reset, settings, mount, bind
    alt show_controls_card and not _controls_seen
        Scene->>Card: open()
        Card-->>Scene: card_opened
        Scene->>Scene: release mouse, pause Player and Stalker
    else seen or seam off
        Scene->>Hud: show_hint()
    end
    Input->>Scene: _input(left click)
    Scene->>Card: close()
    Card-->>Scene: card_closed
    Scene->>Scene: restore modes, _controls_seen = true, hint
    Scene->>Scene: _capture_mouse() in the same event
    Scene->>Scene: set_input_as_handled()
```

### Input order in `_input`

```mermaid
flowchart TD
    A[event] --> B{ended, caught or door closed?}
    B -- yes --> Z[return]
    B -- no --> C{card open?}
    C -- yes --> D{left button pressed?}
    D -- yes --> E[close card, capture, handled]
    D -- no --> Z
    C -- no --> F[existing: Tab, panel open branch, look, capture, keys 1-6]
```

## Components and Interfaces

### `ControlsInfo`: `game/lost_souls/ui/controls_info.gd`

```gdscript
class_name ControlsInfo
extends RefCounted
## The one place the Day 1 controls are written down. The start card and the Tab panel read it.
## test_controls_info.gd checks every row against the Input Map.

const TITLE: String = "CONTROLS"
const FOOTER: String = "Click to start"
const SUMMARY_PREFIX: String = "Controls: "

## keys: text shown. label: description. actions: Input Map actions behind the keys (empty for the
## mouse row, which is a motion event). summary: true when the row is part of the Tab panel line.
const ROWS: Array[Dictionary] = [
	{
		"keys": "W A S D",
		"label": "Move",
		"actions": [&"move_forward", &"move_left", &"move_back", &"move_right"],
		"summary": true,
	},
	{"keys": "Mouse", "label": "Look", "actions": [], "summary": false},
	{"keys": "Shift", "label": "Sprint", "actions": [&"sprint"], "summary": true},
	{"keys": "F", "label": "Flashlight", "actions": [&"flashlight_toggle"], "summary": true},
	{"keys": "E", "label": "Interact", "actions": [&"interact"], "summary": true},
	{"keys": "Tab", "label": "PS1 settings", "actions": [&"ps1_toggle_panel"], "summary": false},
	{
		"keys": "1-6",
		"label": "Toggle PS1 quirks",
		"actions": [
			&"ps1_toggle_snap",
			&"ps1_toggle_affine",
			&"ps1_toggle_fog",
			&"ps1_toggle_post",
			&"ps1_toggle_quant",
			&"ps1_toggle_dither",
		],
		"summary": false,
	},
	{"keys": "Esc", "label": "Release the mouse", "actions": [&"ui_cancel"], "summary": true},
]


## "WASD move, Shift sprint, F flashlight, E interact, Esc release the mouse".
static func summary_line() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for row: Dictionary in ROWS:
		if row["summary"] as bool:
			var keys: String = (row["keys"] as String).replace(" ", "")
			parts.append("%s %s" % [keys, (row["label"] as String).to_lower()])
	return ", ".join(parts)


## The text of the Tab panel's Controls_Line.
static func panel_line() -> String:
	return SUMMARY_PREFIX + summary_line()
```

### `Day1ControlsCard`: `game/lost_souls/ui/day1_controls_card.gd` + `.tscn`

```gdscript
class_name Day1ControlsCard
extends CanvasLayer
## Day 1 start overlay: the controls table and "Click to start". A dumb view: it reads ControlsInfo and
## emits two signals. Day1Scene decides when to open and close it.

signal card_opened
signal card_closed

const COLOR_DESCRIPTION: Color = Color(0.6, 0.6, 0.6)

@onready var _title: Label = $Center/Panel/Margin/Content/Title
@onready var _grid: GridContainer = $Center/Panel/Margin/Content/ControlsGrid
@onready var _footer: Label = $Center/Panel/Margin/Content/Footer


func _ready() -> void:
	_title.text = ControlsInfo.TITLE
	_footer.text = ControlsInfo.FOOTER
	_build_rows()


func open() -> void:
	if visible:
		return  # a second open must not make Day1Scene save DISABLED as the prior mode
	visible = true
	card_opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	card_closed.emit()


func is_open() -> bool:
	return visible


## Two cells per row: the key text (default colour) and the description (grey 0.6).
func _build_rows() -> void:
	for row: Dictionary in ControlsInfo.ROWS:
		var key_label: Label = Label.new()
		key_label.text = row["keys"]
		var description: Label = Label.new()
		description.text = row["label"]
		description.add_theme_color_override("font_color", COLOR_DESCRIPTION)
		_grid.add_child(key_label)
		_grid.add_child(description)
```

Scene tree (containers only, no offsets; the two full-rect anchors are the usual way to fill the layer):

```
Day1ControlsCard (CanvasLayer, layer = 20, visible = false, script)
└── Center (CenterContainer, anchors full rect, mouse_filter IGNORE)
    └── Panel (PanelContainer, dark StyleBoxFlat bg (0, 0, 0, 0.75), mouse_filter IGNORE)
        └── Margin (MarginContainer, 12 px margin on all four sides)
            └── Content (VBoxContainer)
                ├── Title (Label, horizontal_alignment = centre)
                ├── ControlsGrid (GridContainer, columns = 2, h_separation 24)
                └── Footer (Label, horizontal_alignment = centre)
```

The `PanelContainer` is as large as its content, so it has no empty band. Expected size is about 300 x 290.
At 1024x600 and 1152x648 it fits with room. Layer 20 is the same as the Quirk_Panel; the two are never
visible together.

### `day1_scene.gd` edits

New members (placed to satisfy gdlint's class-definitions-order: consts, then static vars, then public
vars, then private vars):

```gdscript
const CONTROLS_CARD_SCENE: PackedScene = preload("res://lost_souls/ui/day1_controls_card.tscn")

## True once the Controls_Card has been closed in this session. A static var survives
## reload_current_scene() (the script stays loaded), so a catch restart shows no card.
static var _controls_seen: bool = false

## Test seam, like auto_restart: when false the scene never opens the Controls_Card. Set before add_child.
var show_controls_card: bool = true

var _controls_card: Day1ControlsCard
var _capture_requested: bool = false


static func reset_controls_seen() -> void:
	_controls_seen = false
```

`_ready()` loses `_hud_node.show_hint()` and `_capture_mouse()`:

```gdscript
func _ready() -> void:
	GameState.reset()  # Day 1 always starts from defaults; also makes reload-restart clean
	_apply_settings()
	_resolve_nodes()
	_begin_session()
	_bind_audio()
```

```gdscript
## Binds the card next to the quirk panel (called from _resolve_nodes after _bind_quirk_panel).
func _bind_controls_card() -> void:
	_controls_card = CONTROLS_CARD_SCENE.instantiate() as Day1ControlsCard
	add_child(_controls_card)
	_controls_card.card_opened.connect(_on_controls_card_opened)
	_controls_card.card_closed.connect(_on_controls_card_closed)


## First run: show the card and wait for the click. Otherwise start the hint now.
func _begin_session() -> void:
	if show_controls_card and not _controls_seen:
		_controls_card.open()
	else:
		_hud_node.show_hint()


func _card_open() -> bool:
	return _controls_card != null and _controls_card.is_open()


## The quirk panel or the controls card is open: gameplay waits.
func _overlay_open() -> bool:
	return (_quirk_panel != null and _quirk_panel.is_open()) or _card_open()
```

**Shared pause helpers** (code moved out of the two quirk-panel handlers, behaviour unchanged):

```gdscript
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


func _on_quirk_panel_opened() -> void:
	_release_mouse()
	_pause_actors()
	_hud_node.hide_hint()


func _on_quirk_panel_closed() -> void:
	_restore_actors()


func _on_controls_card_opened() -> void:
	_release_mouse()
	_pause_actors()


func _on_controls_card_closed() -> void:
	_restore_actors()
	_controls_seen = true
	_hud_node.show_hint()  # the 5 s hint starts now, not at scene start
```

**Input** (the card branch sits right after the existing ended/caught/door guard, before the Tab check):

```gdscript
func _input(event: InputEvent) -> void:
	if _ended or _caught or _door_closed:
		return
	if _card_open():
		_handle_card_input(event)  # Tab, 1-6, Esc, motion and other buttons are all ignored
		return
	if event.is_action_pressed("ps1_toggle_panel"):
		... # unchanged below


## Only a left button press closes the card. It is consumed, so nothing else sees the click.
func _handle_card_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_controls_card.close()  # card_closed: restore modes, seen = true, start the hint
	_capture_mouse()  # same event, so the browser sees a user gesture
	get_viewport().set_input_as_handled()
```

**Gate, toggle and capture:**

```gdscript
# _process: replace the quirk-panel early return with the combined check
	_hud_node.advance_hint(delta)  # before the gate, unchanged
	if _overlay_open():
		return  # card or panel open: chase countdown, door clock and interact checks are frozen

# _toggle_quirk_panel: the panel can not open behind the card (also guards direct calls)
	if _quirk_panel == null or _card_open():
		return

func _capture_mouse() -> void:
	if _ended or _card_open():
		return  # the end screen keeps the cursor; the card waits for its click
	_capture_requested = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _release_mouse() -> void:
	_capture_requested = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## True after a Capture_Request and until the next release. Headless Input.mouse_mode does not read back.
func is_mouse_capture_requested() -> bool:
	return _capture_requested
```

`_notification` keeps calling `_capture_mouse()` on focus-in, which is now blocked while the card is open.
The restart path (`_request_restart`, `_process` Enter restart) is unchanged: a new instance reads
`_controls_seen == true`, so `_begin_session()` calls `show_hint()` as before.

### `Day1QuirkPanel` edits

`day1_quirk_panel.tscn`: a new last child of `Content`:

```
└── ControlsLine (Label, theme font_color grey 0.6, font_size 14)   # text set in bind()
```

The `Panel` grows by one 14 px label line plus the 4 px `VBoxContainer` separation: from 284 to about 308
(task 4.1 measures it and writes the exact half-height into `offset_top` and `offset_bottom`; the panel stays
centred with symmetric offsets). `day1_quirk_panel.gd`:

```gdscript
@onready var _controls_line: Label = $Panel/Margin/Content/ControlsLine

func bind(settings: PS1Settings) -> void:
	_settings = settings
	_build_rows()
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_controls_line.text = ControlsInfo.panel_line()
```

## Data Models

### Controls row (`ControlsInfo.ROWS` entry, constant, never persisted)

| Field | Type | Notes |
| --- | --- | --- |
| `keys` | `String` | Text shown in the card's column 1 ("W A S D", "1-6", "Esc") |
| `label` | `String` | Description shown in column 2 |
| `actions` | `Array` of `StringName` | Input Map actions behind the keys; empty for the mouse row |
| `summary` | `bool` | True when the row is part of `summary_line()` |

### Controls_Seen

One `static var` `bool` on `Day1Scene`: false at process start, true after the first card close, back to false
only through `reset_controls_seen()` (tests). Held in memory only.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system-essentially, a formal statement about what the system should do. Properties serve as the bridge
between human-readable specifications and machine-verifiable correctness guarantees.*

Most criteria of this feature are UI wiring and are covered by example-based scene tests (see Testing
Strategy). Four criteria quantify over a set: the five `process_mode` values, and the rows and actions of
the Controls_Table. Property 1 varies over a space big enough for a fuzzer. Properties 2 to 4 range over a
finite table of eight rows, so their tests loop over every row, which is complete and needs no fuzzer.

### Property 1: Opening then closing the card restores process_mode exactly

For any starting `process_mode` of the Player and, independently, of the Stalker, drawn from
`PROCESS_MODE_INHERIT`, `PROCESS_MODE_PAUSABLE`, `PROCESS_MODE_ALWAYS`, `PROCESS_MODE_WHEN_PAUSED` and
`PROCESS_MODE_DISABLED`, opening the Controls_Card sets both to `PROCESS_MODE_DISABLED`, and closing it
restores each to exactly its pre-open value (a node that was `PROCESS_MODE_DISABLED` stays so).

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5**

### Property 2: The key text of every row matches the Input Map

For any row of the Controls_Table with a non-empty `actions` list, every action exists in the Input Map, and
the key text derived from the key bindings of those actions (the key names joined by a space, or "first-last"
for six consecutive digits, with "Escape" shown as "Esc") equals the row's `keys`.

**Validates: Requirements 1.5**

### Property 3: The summary line is exactly the flagged rows

For any row of the Controls_Table, the row's compact text (its `keys` without spaces, then its lower-case
`label`) appears in `summary_line()` if and only if its `summary` field is true, and the parts appear in table
order.

**Validates: Requirements 1.3**

### Property 4: Every listed action is read by the game

For any action named in the Controls_Table, its name appears as a string in at least one script under
`game/lost_souls/`.

**Validates: Requirements 1.6**

## Error Handling

- **Card or Stalker missing.** `_pause_actors` and `_restore_actors` guard with `is_instance_valid`, the
  pattern the file already uses. `_card_open()` is false when `_controls_card` is null.
- **Open or close twice.** `Day1ControlsCard.open()` and `close()` return when already in that state, so a
  repeated call cannot save `PROCESS_MODE_DISABLED` as the prior mode or emit a second signal.
- **Double click.** The second click arrives when the card is closed and goes down the normal
  click-to-capture path, which is harmless.
- **Other input while open.** Everything except a left button press returns from `_handle_card_input`.
- **Card open while ended, caught or door closing.** Cannot happen: the card opens only at the start, and the
  ended, caught and door guard at the top of `_input` runs first anyway.
- **Seam off.** `show_controls_card == false` skips the card and starts the hint, as before this spec.
- **Scene reload.** `_controls_seen` survives, so the new instance shows no card. A browser page reload
  resets it, so the card shows again.
- **Overflow.** The panel and the card are tested at 1152x648 and 1024x600; a line that grows too wide fails
  those tests.

## Testing Strategy

Property test: gdUnit4 fuzzers, fixed seed 42, 500 iterations, the loop inside the test body (awaiting a
scene spawn inside the fuzzed stage is not supported; same approach as `test_quirk_panel_properties.gd`).
Tag format: `# Feature: controls-help, Property 1: <title>`. No test calls `reload_current_scene()`. A
restart is simulated with the same path the game uses up to the reload: `_request_restart()` (which emits
`restart_requested` and, with `auto_restart` off, stops there), then freeing the scene and spawning a new
one, which is what the reload does. gdlint limits: at most 20 public test methods and 1000 lines per file,
functions under 40 lines, static typing on every variable and function. Baseline: 372 tests, 0 failures.

### Group A: `test_controls_info.gd` (pure, no scene)

- `test_table_has_the_eight_rows_in_order` (Req 1.1)
- `test_only_the_mouse_row_has_no_actions` (Req 1.7)
- `test_summary_line_text` (Req 1.3): equals "WASD move, Shift sprint, F flashlight, E interact, Esc
  release the mouse".
- `test_summary_line_is_exactly_the_flagged_rows` (Property 3)
- `test_panel_line_has_the_prefix` (Req 8.1)
- `test_every_action_exists_in_the_input_map` (Req 1.5)
- `test_key_text_matches_the_input_map_bindings` (Property 2, the single-source test): for each row with
  actions, build the key names with `OS.get_keycode_string` from the binding's `physical_keycode` (or
  `keycode` for the built-in `ui_cancel`), and compare as described in Property 2.
- `test_every_listed_action_is_read_by_game_code` (Property 4): read the `.gd` files under `res://lost_souls/`
  with `FileAccess` and search for the action name.
- `test_controls_info_is_not_an_autoload` (Req 1.2, 7.5): the autoload list is exactly `GameState` and
  `AudioManager`.

### Group B: `test_controls_card_layout.gd`

Instantiates the card under a `SubViewport`, calls `open()`, awaits two frames (same method as
`test_quirk_panel_layout.gd`). One helper runs the checks at a given size.

- `test_card_texts_come_from_controls_info` (Req 1.4, 2.2, 2.3): title "CONTROLS", footer "Click to start",
  16 grid cells matching `ROWS`.
- `test_description_cells_are_grey_0_6_and_key_cells_are_default` (Req 2.4)
- `test_card_layout_inside_panel_at_1152x648` (Req 2.5, 2.6)
- `test_card_layout_inside_panel_at_1024x600` (Req 2.6): resizes the `SubViewport` and re-checks.
- `test_card_is_centred_at_both_sizes` (Req 2.5)
- `test_card_has_no_empty_band` (Req 2.5): the footer bottom plus the 12 px margin is within about 2 px of
  the panel bottom.
- `test_card_is_on_layer_20_and_hidden_until_opened` (Req 2.4)

### Group C: `test_controls_card_scene.gd` (extends `stalker_smoke_base.gd`)

`before_test` and `after_test` call `reset_controls_seen()` through the `GDScript` resource
(`(load("res://lost_souls/level/day1_scene.gd") as GDScript).call("reset_controls_seen")`). Spawns use
`_spawn_manual(true)`, which keeps the card on.

- `test_card_visible_on_start` (Req 2.1)
- `test_card_not_opened_when_the_seam_is_off` (Req 6.3, 9)
- `test_player_and_stalker_disabled_while_card_open` (Req 3.1, 3.2)
- `test_first_left_click_closes_card_and_restores_modes` (Req 3.3, 3.4, 4.1)
- `test_first_click_requests_mouse_capture_and_is_handled` (Req 4.2, 4.3)
- `test_ready_makes_no_capture_request` (Req 5.1), with the card on and off
- `test_other_events_do_not_close_the_card` (Req 4.4): mouse motion, right button, wheel, Esc (`ui_cancel`)
- `test_tab_ignored_while_card_open` (Req 4.5): the Quirk_Panel stays closed for the Tab event and for a
  direct `_toggle_quirk_panel()` call
- `test_keys_1_to_6_ignored_while_card_open` (Req 4.5): each of the six actions leaves all six booleans as
  they were
- `test_chase_countdown_frozen_while_card_open` (Req 3.6, 3.7)
- `test_hint_does_not_run_while_card_open` (Req 6.1): hidden after 10 s of scene `_process`
- `test_hint_starts_after_close_and_runs_the_full_duration` (Req 6.2): visible after the click, still
  visible after 4.75 s, hidden at 5.0 s
- `test_click_does_not_interact_or_touch_the_panel` (Req 4.3): clue not found, note closed, panel closed,
  quirks unchanged after the click
- `test_focus_in_does_not_capture_while_card_open` (Req 4.7)
- `test_no_card_after_a_catch_restart` (Req 7.1, 7.2, 6.3): dismiss the card, run `_request_restart()`, free
  the scene, spawn a new one with the card on; the card is closed, the hint is visible, no capture request
- `test_reset_controls_seen_shows_the_card_again` (Req 7.3)

That is 16 tests.

### Group D: `test_controls_card_properties.gd` (extends `stalker_smoke_base.gd`)

- `test_card_open_close_restores_process_mode_exactly` (Property 1). One scene with the card, dismissed by a
  click first. Each of 500 iterations draws the Player's and the Stalker's prior mode from the five values,
  sets them, calls `_controls_card.open()`, asserts both `PROCESS_MODE_DISABLED`, sends a left-click event to
  `_input`, asserts both equal the prior values. A guard asserts that the DISABLED prior value was drawn at
  least once for each node (as the quirk panel property does). Tag: `# Feature: controls-help, Property 1:
  Opening then closing the card restores process_mode exactly`.

### Group E: Quirk_Panel tests (`test_quirk_panel_layout.gd`, changed)

- `test_panel_is_about_680x284_and_centred` becomes `test_panel_size_and_centring`: `EXPECTED_PANEL_SIZE`
  is the measured new size (about 680 x 308), same tolerance.
- `test_no_empty_band_under_volume_row` becomes `test_no_empty_band_under_controls_line`: the
  `ControlsLine` bottom plus the 12 px margin is within about 6 px of the `Panel` bottom (Req 8.4).
- `test_panel_layout_stays_inside_panel_at_window_size` also asserts the `ControlsLine` rectangle is inside
  the `Panel` and below the `VolumeRow` (Req 8.3).
- New `test_controls_line_text_and_style` (Req 8.1, 8.2): text equals `ControlsInfo.panel_line()`, grey 0.6,
  size 14.
- New `test_panel_fits_at_1024x600` (Req 8.3, 8.5): resizes the `SubViewport` to 1024x600, re-runs the
  enclosure, no-overlap and centring checks.

### Group F: existing tests and helpers that change

| File | Change | Why |
| --- | --- | --- |
| `game/tests/stalker_smoke_base.gd` | `_spawn_day1(with_card: bool = false)` sets `show_controls_card` to `with_card` before `add_child`; `_spawn_manual(with_card = false)` and `_restart_scene(old, with_card = false)` pass it on | Every stalker, door and quirk-scene suite inherits it; with the card open the Player and Stalker would be disabled and `_process` would return early |
| `game/tests/test_day1_smoke.gd` | `_spawn_scene` sets `show_controls_card` to false next to `auto_restart` | Same reason |
| `game/tests/test_audio_smoke.gd` | `_spawn_day1` sets `show_controls_card` to false next to `auto_restart` | Same reason |
| `game/tests/test_quirk_panel_layout.gd` | Group E | Panel grows by one line |
| `game/tests/test_quirk_panel_scene.gd` | No edit. The hint tests assume the hint shows at scene start: `test_hint_visible_after_scene_ready`, `test_hint_stays_until_duration_then_hides`, `test_hint_hides_after_one_large_delta`, `test_hint_stays_hidden_after_expiry`, `test_opening_panel_hides_hint_immediately`, `test_hint_does_not_return_after_panel_closes` | They stay valid because the helper turns the card off, and with no card the hint starts in `_ready()` as before |

Checked and not changed: `test_main_scene.gd` (it instantiates the scene without `add_child`, so `_ready`
does not run), `test_stalker_smoke.gd` line 411 to 418 (sets CAPTURED by hand, asserts VISIBLE after the
catch; unaffected), `test_day1_smoke.gd` line 96 (asserts VISIBLE after the ending). No existing test asserts
that `_ready()` captures the mouse.

### Not automated

The look of the card and the line (colours, spacing), the web pointer lock, the browser console and the frame
rate. They are in the browser checklist and stay NOT VERIFIED until the user reports.

## Steering and Requirements Compliance

- **Addon independence** (`tech.md`): no addon file changes. `ControlsInfo` and the card live under
  `game/lost_souls/ui/`.
- **Two autoloads only:** `ControlsInfo` is a plain class; `Controls_Seen` is a static var.
- **Signals between nodes:** `card_opened`, `card_closed`.
- **Static typing, functions under 40 lines, `@onready`, underscore for private members, Input Map only,
  `delta` for timers:** followed above. The click is read as a mouse button event, the same way
  `_handle_capture` already reads it; no key is hardcoded.
- **No `user://`, no network, no analytics, no `Tween`.**
- **Security:** no new addon, no MCP server, no dependency.

| Requirement | Design element |
| --- | --- |
| 1 (one source) | `ControlsInfo`, Properties 2 to 4, Group A |
| 2 (the card) | `Day1ControlsCard`, `_begin_session`, Group B and C |
| 3 (gameplay waits) | `_pause_actors`, `_restore_actors`, `_overlay_open`, Property 1 |
| 4 (first click) | `_handle_card_input`, `_input` order, Group C |
| 5 (no startup capture) | `_ready`, `_capture_mouse`, `is_mouse_capture_requested`, Group C |
| 6 (hint) | `_on_controls_card_closed`, `_begin_session`, Group C |
| 7 (once per session) | `static var _controls_seen`, `reset_controls_seen`, Group C |
| 8 (Controls_Line) | `ControlsLine`, `ControlsInfo.panel_line`, Group E |
| 9 (scope) | edit list above, final diff check |
| 10 (web) | tasks 5 and 6 |
| 11 (docs) | task 7 |
