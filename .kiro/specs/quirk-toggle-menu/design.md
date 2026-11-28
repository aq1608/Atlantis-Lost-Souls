# Design Document

## Overview

`quirk-toggle-menu` adds one new scene and script, `Day1QuirkPanel` (`game/lost_souls/ui/`), plus a small
set of edits to `day1_scene.gd` and `day1_hud.gd`/`.tscn`, and one addition to the addon's
`ps1_settings.gd` (a signal). The panel is a thin view: it reads the six booleans and `apply`/`apply_to`
already on the existing `PS1Settings` instance that `Day1Scene` owns, and it calls
`AudioManager.set_master_volume` that `audio-atmosphere` already added. No pure-math module is needed for
this feature — there is no new formula to mirror in a `_math.gd` file — so the "Every shader formula also
exists as a pure GDScript function" addon rule in `tech.md` does not apply here (no shader is touched).

### Key design decisions

- **Signals, not polling.** `PS1Settings` gains one new signal, `quirk_changed(name: StringName, value:
  bool)`, emitted from new property setters on the six boolean fields. `Day1QuirkPanel` connects to it
  once and refreshes only the affected Quirk_Row, rather than polling six booleans every frame (the
  `tech.md` "use signals between nodes" rule, and Requirement 3.4/3.5).
- **`process_mode`, not `get_tree().paused`.** Pausing the Player and the Stalker through their own
  `process_mode` means `Day1QuirkPanel`'s own UI input and the Hint_Line timer never need the
  `PROCESS_MODE_ALWAYS` exemption that a tree-wide pause would require, and `AudioManager`'s `_process`
  (ambience, drips, groan scheduling) is naturally unaffected (Resolved Decision 2, Risk 2).
- **`Day1Scene` owns the Saved_Volume**, as a plain `float` field, because it already owns the single
  `PS1Settings` instance and already calls `AudioManager.reset()` / `start()` in `_bind_audio()`. No third
  autoload is introduced.
- **The panel never touches the addon's demo input path.** `game/addons/ps1_resurrect/demo/*.gd` keeps
  its own independent keys 1-6 handling; `Day1QuirkPanel` only observes `PS1Settings.quirk_changed` and
  never assumes anything about who last changed a boolean (a Quirk_Row click, `day1_scene.gd`'s
  `_flip_quirk`, or, in principle, the unrelated addon demo if it ever shared the same `PS1Settings`
  instance, which it does not on Day 1).

## Architecture

### Where the panel sits in the Day 1 scene

```mermaid
graph TD
    DS[Day1Scene] -->|owns| PS[PS1Settings]
    DS -->|@onready| VP[PS1Viewport]
    DS -->|@onready| HUD[Day1Hud CanvasLayer]
    DS -->|@onready, new| QP[Day1QuirkPanel CanvasLayer]
    PS -- quirk_changed signal --> QP
    QP -- row click: flip bool + apply_to --> PS
    QP -- slider changed --> AM[AudioManager]
    DS -- Panel_Toggle_Action --> QP
    QP -- panel_opened / panel_closed signals --> DS
    DS -- process_mode --> PL[Player]
    DS -- process_mode --> ST[Stalker]
```

`Day1QuirkPanel` sits on its own `CanvasLayer`, a sibling of `Day1Hud`, so it renders at native window
resolution above the `PS1Viewport`'s letterboxed present image (mirrors `Day1Hud`'s existing layering,
Requirement 6.1). `Day1Scene` keeps owning input dispatch: `_input` already receives every event before
`_unhandled_input` would (the `PS1Viewport` full-window Control consumes it first), so the
Panel_Toggle_Action is read there, exactly where `_flip_quirk` already reads keys 1-6.

### Per-frame flow

```mermaid
sequenceDiagram
    participant Input
    participant Day1Scene
    participant Day1QuirkPanel
    participant PS1Settings
    Input->>Day1Scene: _input(event)
    alt Panel_Toggle_Action pressed, panel closed, not ended/caught
        Day1Scene->>Day1QuirkPanel: open()
        Day1QuirkPanel->>Day1QuirkPanel: refresh all six rows + slider
        Day1Scene->>Day1Scene: pause Player + Stalker, show mouse
    else Panel_Toggle_Action pressed, panel open
        Day1Scene->>Day1QuirkPanel: close()
        Day1Scene->>Day1Scene: restore Player + Stalker process_mode
    else key 1-6 pressed (existing _flip_quirk)
        Day1Scene->>PS1Settings: flip boolean, apply_to(viewport)
        PS1Settings-->>Day1QuirkPanel: quirk_changed(name, value)
        Day1QuirkPanel->>Day1QuirkPanel: refresh matching row
    end
```

While the panel is open, `Day1Scene._input` still forwards the Panel_Toggle_Action and ignores mouse-look
and movement (the Player is `PROCESS_MODE_DISABLED`, so `_physics_process` does not run even if an event
reached it). A `Day1QuirkPanel` row click or slider drag is consumed by the panel's own `Control` nodes
(`mouse_filter` default `MOUSE_FILTER_STOP`), never forwarded to `Day1Scene._input`.

## Components and Interfaces

### `PS1Settings` addition: `game/addons/ps1_resurrect/ps1_settings.gd`

This is the only addon-side change (Requirement 7.3). The six quirk fields become full properties with a
setter that assigns then emits, mirroring the existing `fog_near`/`fog_far` clamped-setter style. No
clamping is needed for a `bool`.

```gdscript
## Emitted whenever a quirk boolean changes, with the field name and its new value, so a game-side
## panel (or the addon's own demo) can refresh a display without polling every frame.
signal quirk_changed(name: StringName, value: bool)

@export var snap_enabled: bool = true:
	set(value):
		snap_enabled = value
		quirk_changed.emit(&"snap_enabled", value)
@export var affine_enabled: bool = true:
	set(value):
		affine_enabled = value
		quirk_changed.emit(&"affine_enabled", value)
@export var fog_enabled: bool = true:
	set(value):
		fog_enabled = value
		quirk_changed.emit(&"fog_enabled", value)
# ... post_enabled, quant_enabled, dither_enabled follow the same pattern.
```

- The addon gains no reference to any game-code symbol; `quirk_changed` is a plain signal any listener
  (game code or the addon's own demo) may connect to (Requirement 7.2, 7.4).
- Assigning a boolean to its own current value still re-emits `quirk_changed` (set-equal-to-current is
  not special-cased), which keeps the setter under the 40-line rule and matches the existing numeric
  setters' style; `Day1QuirkPanel` reacts idempotently (re-rendering the same state is harmless).

### `Day1QuirkPanel`: `game/lost_souls/ui/day1_quirk_panel.gd` + `day1_quirk_panel.tscn`

```gdscript
class_name Day1QuirkPanel
extends CanvasLayer
## Day 1 overlay listing the six PS1Settings quirks and the Master volume. A dumb view wired to one
## PS1Settings instance; Day1Scene owns pausing, mouse mode, and the Saved_Volume.

## Emitted when the panel becomes visible or hidden, so Day1Scene can pause/unpause and manage the
## mouse mode without this panel reaching into Player or Stalker directly (signals rule).
signal panel_opened
signal panel_closed

## One row per quirk, in display order. Keys match the PS1Settings boolean property names.
const QUIRK_ROWS: Array[Dictionary] = [
	{"key": &"snap_enabled", "label": "Vertex jitter", "cause": "GTE fixed-point math, no subpixel precision"},
	{"key": &"affine_enabled", "label": "Texture warping", "cause": "No perspective correction (affine mapping)"},
	{"key": &"fog_enabled", "label": "Depth fog", "cause": "GTE faded colors toward a far color by depth"},
	{"key": &"post_enabled", "label": "Post-process", "cause": "Low internal resolution output, upscaled"},
	{"key": &"quant_enabled", "label": "Colour banding", "cause": "15-bit color, 5 bits per channel"},
	{"key": &"dither_enabled", "label": "Dithering", "cause": "Ordered dither hid banding in hardware"},
]

var _settings: PS1Settings
var _viewport: PS1Viewport
@onready var _row_container: VBoxContainer = $Panel/Rows
@onready var _volume_slider: HSlider = $Panel/VolumeRow/VolumeSlider
var _row_labels: Dictionary = {}  # StringName -> Label (the ON/OFF indicator for that row)


## Called once by Day1Scene after both the settings and the viewport exist.
func bind(settings: PS1Settings, viewport: PS1Viewport) -> void:
	_settings = settings
	_viewport = viewport
	_settings.quirk_changed.connect(_on_quirk_changed)
	_build_rows()


func open(saved_volume: float) -> void:
	_refresh_all_rows()
	_volume_slider.value = saved_volume
	visible = true
	panel_opened.emit()


func close() -> void:
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return visible


## Builds one row per QUIRK_ROWS entry under _row_container, each a Button (click target) plus the
## cause Label, and caches the ON/OFF Label per key for O(1) refresh on quirk_changed.
func _build_rows() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		var button: Button = Button.new()
		button.text = row["label"]
		button.pressed.connect(_on_row_pressed.bind(key))
		var state_label: Label = Label.new()
		var cause_label: Label = Label.new()
		cause_label.text = row["cause"]
		_row_labels[key] = state_label
		var line: HBoxContainer = HBoxContainer.new()
		line.add_child(button)
		line.add_child(state_label)
		line.add_child(cause_label)
		_row_container.add_child(line)


func _on_row_pressed(key: StringName) -> void:
	_settings.set(key, not (_settings.get(key) as bool))
	_settings.apply_to(_viewport)


## Settings_Changed handler: refresh only the row whose key changed (Req 3.4, 3.5).
func _on_quirk_changed(name: StringName, value: bool) -> void:
	if _row_labels.has(name):
		(_row_labels[name] as Label).text = "ON" if value else "OFF"


func _refresh_all_rows() -> void:
	for row: Dictionary in QUIRK_ROWS:
		var key: StringName = row["key"]
		_on_quirk_changed(key, _settings.get(key) as bool)


func _on_volume_slider_value_changed(value: float) -> void:
	AudioManager.set_master_volume(value)
	volume_changed.emit(value)

## Emitted on every Volume_Slider change so Day1Scene can update its Saved_Volume field
## (Day1Scene is the single owner of that value; the panel never persists it itself).
signal volume_changed(value: float)
```

- Every function is under 40 lines; private state is prefixed with `_`; node refs use `@onready`.
- `_build_rows()` builds six `HBoxContainer` rows at `_ready`-adjacent time (called once from `bind`),
  not every frame, so there is no per-frame node lookup.
- The panel reads the PS1Settings booleans only through `Variant` `get`/`set` by name on the six keys in
  `QUIRK_ROWS`, which keeps `_on_row_pressed` and `_refresh_all_rows` generic across the six rows without
  six near-duplicate branches, and never touches any other PS1Settings field (Requirement 3.6).

### `day1_scene.gd` edits

```gdscript
const QUIRK_PANEL_SCENE: PackedScene = preload("res://lost_souls/ui/day1_quirk_panel.tscn")

var _quirk_panel: Day1QuirkPanel
var _saved_volume: float = -1.0  # -1.0 means "never set" (Req 4.5)
var _player_mode_before_panel: int = Node.PROCESS_MODE_INHERIT
var _stalker_mode_before_panel: int = Node.PROCESS_MODE_INHERIT


## Called once from _resolve_nodes (after settings/viewport exist), mirroring _bind_interact.
func _bind_quirk_panel() -> void:
	_quirk_panel = QUIRK_PANEL_SCENE.instantiate() as Day1QuirkPanel
	add_child(_quirk_panel)
	_quirk_panel.bind(settings, _viewport)
	_quirk_panel.volume_changed.connect(_on_volume_changed)
	_quirk_panel.panel_opened.connect(_on_quirk_panel_opened)
	_quirk_panel.panel_closed.connect(_on_quirk_panel_closed)


func _on_volume_changed(value: float) -> void:
	_saved_volume = value


## Re-applies a previously chosen Master level after AudioManager.reset() (Req 4.4, 4.5). Called
## from _bind_audio() immediately after AudioManager.reset(), both at level start and on restart.
func _reapply_saved_volume() -> void:
	if _saved_volume >= 0.0:
		AudioManager.set_master_volume(_saved_volume)


## Toggle the panel on the Panel_Toggle_Action; ignored while ended/caught (Req 1.6).
func _toggle_quirk_panel() -> void:
	if _ended or _caught:
		return
	if _quirk_panel.is_open():
		_quirk_panel.close()
	else:
		_quirk_panel.open(maxf(_saved_volume, 0.0))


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
	# Mouse stays released; the existing _handle_capture re-captures on the next click (Req 1.5).
```

- `_input` gains one more branch, checked before `_flip_quirk` so an open panel's Tab press is never
  also read as a quirk key (Tab is not bound to any `ps1_toggle_*` action, so there is no real collision,
  but the ordering keeps the dispatch readable):

```gdscript
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ps1_toggle_panel"):
		_toggle_quirk_panel()
		return
	if _ended or _caught or _quirk_panel.is_open():
		return
	...  # existing look / capture / quirk-key handling, unchanged
```

- `_bind_audio()` gains one call: `AudioManager.reset(); _reapply_saved_volume(); AudioManager.start()`.
  This covers both the level-start call and the catch-restart call, because `reload_current_scene()`
  rebuilds `Day1Scene` from scratch each time and `_saved_volume` only lives as long as that one instance
  — so a volume chosen before a catch is lost on a full restart. This is accepted: Requirement 4
  guarantees survival only "after `AudioManager.reset()` calls reachable during Day 1" from the *same*
  scene instance (level start's own internal reset, and any future same-instance reset path), matching
  the literal fix the known issue described. A restart through `reload_current_scene()` already starts
  `Day1Scene._ready()` over, including `_saved_volume`'s field initializer, so a fresh run reasonably
  starts at the default volume again, exactly like every other per-run field (`_caught`, `_chase_started`,
  etc.). This matches Resolved Decision 3's wording ("Day1Scene remembers the choice") and is called out
  again under Error Handling.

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


## Called from Day1Scene._process every frame with delta (mirrors the existing per-frame calls).
func advance_hint(delta: float) -> void:
	if not _hint_active:
		return
	_hint_elapsed += delta
	if _hint_elapsed >= HINT_DURATION_S:
		hide_hint()
```

`Day1Scene._ready()` calls `_hud_node.show_hint()` once, after `_resolve_nodes()`, and `_process` gains
one line, `_hud_node.advance_hint(delta)`, guarded the same way the existing door-clock advance is (skipped
once `_ended`). `Day1QuirkPanel.panel_opened` is already wired to `_hud_node.hide_hint()` above
(Requirement 5.4).

### Input Map addition: `game/project.godot`

One new `[input]` action, added the same way the six `ps1_toggle_*` actions already are:

```
ps1_toggle_panel={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":16,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":4194306,"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)
]
}
```

(`physical_keycode` 4194306 is `KEY_TAB`.) No key is hardcoded in GDScript; `day1_scene.gd` reads only the
action name `ps1_toggle_panel`.

## Data Models

### Quirk row entry (panel-internal, not persisted)

| Field | Type | Notes |
| --- | --- | --- |
| `key` | `StringName` | PS1Settings boolean property name |
| `label` | `String` | Row title shown to the player |
| `cause` | `String` | One-line hardware-cause text from `ps1-fidelity.md` |

### Saved_Volume

A single `float` field on `Day1Scene`, range semantics `[0.0, 1.0]` once set, or the sentinel `-1.0`
meaning "never set" (Requirement 4.5). No new Resource or autoload field is introduced.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — essentially, a formal statement about what the system should do. Properties serve as the bridge
between human-readable specifications and machine-verifiable correctness guarantees.*

This feature is mostly UI wiring and has few pure-input/output functions; most acceptance criteria are
best checked by headless smoke tests of the scene (see Testing Strategy) rather than property-based
tests. The prework identified five criteria whose behavior varies meaningfully across a small but real
input space (which quirk, which boolean state, which process_mode, which volume) and that are cheap,
in-memory, and worth 500+ iterations.

### Property 1: A row click flips exactly the targeted quirk and nothing else

*For any* of the six quirk keys and *for any* starting boolean value on PS1Settings, clicking that
Quirk_Row inverts that key's boolean and leaves the other five quirk booleans unchanged; clicking the
same row twice returns PS1Settings to its original state for that key.

**Validates: Requirements 3.3**

### Property 2: Signal-driven refresh matches the underlying boolean

*For any* of the six quirk keys and *for any* boolean value emitted on `quirk_changed` (whether the panel
is open or closed when it fires), the panel's cached ON/OFF state for that key equals the emitted value
immediately after the handler runs.

**Validates: Requirements 3.4, 3.5**

### Property 3: Opening then closing the panel restores process_mode exactly

*For any* starting `process_mode` of the Player and, independently, *for any* starting `process_mode` of
the Stalker (including an already-`PROCESS_MODE_DISABLED` value from a prior catch), opening the
Quirk_Panel sets both to `PROCESS_MODE_DISABLED`, and closing the Quirk_Panel restores each to exactly
its pre-open value.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5**

### Property 4: The Saved_Volume mirrors the slider's last value

*For any* sequence of Volume_Slider values in `[0.0, 1.0]`, after each change the Saved_Volume held by
Day1Scene equals the most recently set slider value, and `AudioManager`'s Master bus reflects that same
linear value through `set_master_volume`'s existing clamp.

**Validates: Requirements 4.3**

### Property 5: A Saved_Volume survives the owning scene's own reset-then-reapply call

*For any* Saved_Volume value in `[0.0, 1.0]` set before `_bind_audio()` runs again on the same `Day1Scene`
instance, the Master bus level after that `_bind_audio()` call equals the Saved_Volume, not
`AudioManager`'s post-`reset()` default.

**Validates: Requirements 4.4**

## Error Handling

- **Missing `_stalker` reference.** `_on_quirk_panel_opened`/`_closed` guard with
  `is_instance_valid(_stalker)` before touching `process_mode`, the same pattern `day1_scene.gd` already
  uses everywhere else it touches `_stalker` (e.g. `_bind_stalker`, `_stalker_caught`).
- **Panel toggled before `_bind_quirk_panel()` runs.** `_quirk_panel` is only read from `_toggle_quirk_panel`,
  which `_input` only calls after `_ready()` has finished (Godot does not deliver `_input` before
  `_ready`), so `_quirk_panel` is never null when read; no additional null guard is required beyond what
  the existing `_interact_ready()`-style pattern already relies on elsewhere in this file.
- **Volume never set before a reset/restart.** `_reapply_saved_volume()` checks `_saved_volume >= 0.0`
  and is a no-op otherwise, so a fresh run (or any run where the player never opened the panel) keeps
  `AudioManager.reset()`'s own default Master level (Requirement 4.5), never writing a sentinel value to
  the bus.
- **A restart via `reload_current_scene()` loses the Saved_Volume.** Documented above under `day1_scene.gd`
  edits and restated here: this is accepted behavior, not a bug, because `reload_current_scene()`
  constructs a brand-new `Day1Scene`, and every other per-run field on this controller (`_caught`,
  `_chase_started`, `_ended`, …) is likewise reset by a fresh instantiation. If a future spec wants the
  choice to survive a full scene reload, that is a new requirement for that spec, not a silent addition
  here.
- **`PS1Settings.set(key, ...)` with an unknown key.** `_on_row_pressed` and `_refresh_all_rows` only ever
  pass keys from the fixed `QUIRK_ROWS` constant, which are the six real property names on `PS1Settings`,
  so `set`/`get` by name never targets a non-existent property; no runtime guard is added for a key that
  cannot occur.

## Testing Strategy

**Unit tests** (example-based, `game/tests/test_quirk_panel_smoke.gd`, extending `GdUnitTestSuite`, not
`stalker_smoke_base.gd` because this spec does not need the stalker spawn/chase helpers — it reuses only
the plain `_spawn_day1`-style scene instantiation, duplicated locally as a short helper to avoid adding an
unrelated dependency on the stalker base):

- Panel starts hidden; Panel_Toggle_Action press shows it with all six rows and the slider at the current
  Saved_Volume (Requirement 1.2, 4.2).
- A second Panel_Toggle_Action press hides it (Requirement 1.3).
- Pressing Panel_Toggle_Action while `_ended` or `_caught` leaves the panel hidden (Requirement 1.6).
- The panel lists exactly six rows with the expected labels and the `ps1-fidelity.md`-worded cause text
  (Requirement 3.1, 3.2).
- `Day1QuirkPanel` continues processing (its own `_process`/signal handlers still run) while the Player
  is `PROCESS_MODE_DISABLED` (Requirement 2.6).
- The Hint_Line shows on scene ready, hides after `HINT_DURATION_S` of accumulated `delta`, and hides
  immediately on a Panel_Toggle_Action press before that duration elapses (Requirement 5.1, 5.3, 5.4).
- No Saved_Volume set, then `_bind_audio()` runs: Master bus stays at `AudioManager.DEFAULT_BUS_DB`
  (Requirement 4.5, the edge case prework flagged).

**Property tests** (`addons/gdUnit4` fuzzers, fixed seed 42, 500+ iterations per the project's `testing.md`
rule, added to `test_quirk_panel_smoke.gd` or a dedicated `test_quirk_panel_properties.gd`):

- Property 1 (row click flips exactly one key): fuzz an index in `[0, 5]` to pick the quirk key and a
  `bool` for the starting value; assert only that key changed and a second click returns it.
  Tag: `# Feature: quirk-toggle-menu, Property 1: A row click flips exactly the targeted quirk and nothing else`
- Property 2 (signal-driven refresh): fuzz an index in `[0, 5]` and a `bool`; emit `quirk_changed`
  directly (no scene needed beyond the panel) and assert the cached row state.
  Tag: `# Feature: quirk-toggle-menu, Property 2: Signal-driven refresh matches the underlying boolean`
- Property 3 (process_mode round trip): fuzz two values from `{PROCESS_MODE_INHERIT, PROCESS_MODE_PAUSABLE,
  PROCESS_MODE_DISABLED}` for the Player's and the Stalker's starting mode; open then close the panel and
  assert both end at their starting values. Tag: `# Feature: quirk-toggle-menu, Property 3: Opening then
  closing the panel restores process_mode exactly`
- Property 4 (Saved_Volume mirrors slider): fuzz a float in `[0.0, 1.0]` (plus a boundary case at each
  end); set the slider value and assert `Day1Scene`'s `_saved_volume` and the Master bus db both match.
  Tag: `# Feature: quirk-toggle-menu, Property 4: The Saved_Volume mirrors the slider's last value`
- Property 5 (survives same-instance reset): fuzz a float in `[0.0, 1.0]`; set it as the Saved_Volume,
  call `_bind_audio()` again on the same instance, and assert the Master bus equals the saved value, not
  the reset default. Tag: `# Feature: quirk-toggle-menu, Property 5: A Saved_Volume survives the owning
  scene's own reset-then-reapply call`

Each property test is a single gdUnit4 test using one fuzzer-driven assertion block, per the "implement
each correctness property with a single property-based test" rule; truth-table/boundary cases (volume
exactly 0.0 and 1.0, the "never set" sentinel) are covered by the unit tests above instead of folded into
the fuzzer ranges.

**Integration/smoke scope kept out of this spec's automated tests:** the visual/aesthetic acceptance
criteria of Requirement 6 (bitmap font, no Tween, letterbox-safe layout) are verified by the user's eye
check, consistent with how `stalker-enemy` and `audio-atmosphere` left their own look-and-feel criteria to
a manual check rather than an automated one.

## Steering and Requirements Compliance

### Steering compliance

- **Addon independence** (`tech.md`): the only addon edit is the `quirk_changed` signal on
  `ps1_settings.gd`; no addon file references `Day1QuirkPanel`, `Day1Scene`, `Day1Hud`, or `AudioManager`.
- **One PS1Settings resource**: `Day1QuirkPanel` reads and writes the existing single instance Day1Scene
  already owns; no second settings resource is created.
- **Signals between nodes**: `quirk_changed`, `panel_opened`, `panel_closed`, and `volume_changed` are
  all new signals used instead of polling.
- **Two autoloads only**: no new autoload; Saved_Volume lives on `Day1Scene`.
- **Functions under 40 lines, `@onready` for node refs, `delta` for timers, Input Map only, underscore
  for private members**: followed throughout the snippets above.
- **Never load/execute from `user://`**: the panel reads no file; Saved_Volume is memory-only
  (Requirement 4.6, `security.md`).
- **No analytics or network calls**: none added.

### Requirements coverage

| Requirement | Design element |
| --- | --- |
| 1 (open/close) | `ps1_toggle_panel` action, `_toggle_quirk_panel`, `Day1QuirkPanel.open/close` |
| 2 (pause) | `_on_quirk_panel_opened`/`_closed`, `process_mode` save/restore |
| 3 (quirk rows) | `QUIRK_ROWS`, `_build_rows`, `_on_row_pressed`, `quirk_changed` signal, Properties 1-2 |
| 4 (volume + survival) | `Volume_Slider`, `_saved_volume`, `_reapply_saved_volume`, Properties 4-5 |
| 5 (hint line) | `Day1Hud.show_hint/hide_hint/advance_hint` |
| 6 (PS1 presentation) | `CanvasLayer` layering, bitmap font (scene resource), no `Tween` anywhere above |
| 7 (addon independence) | `ps1_settings.gd` signal addition only; panel under `game/lost_souls/ui/` |

## Notes for the user to double-check

- Confirm the bitmap font asset to use for `Day1QuirkPanel` labels (reuse the existing `Day1Hud` default
  theme font, or import a dedicated low-res bitmap font); the design above assumes the existing default
  project font/theme is acceptable for a first pass, matching `Day1Hud`'s own `Label` nodes which use no
  custom font resource today.
- Confirm `HINT_DURATION_S` = 5.0 s still reads comfortably once seen in-engine; it is a Resolved Decision
  default, not a hard requirement value.
