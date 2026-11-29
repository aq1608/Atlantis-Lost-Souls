# Design Document

## Overview

`prologue` adds an intro before the Day 1 corridor: a title screen, an 8 second 3D shot of the ship rolling
over and sinking into a drowned city, a 12 second text screen, then the existing controls card. It adds four
scripts, two scenes and one doc, makes one small edit to `audio_manager.gd`, edits `day1_scene.gd`, and
changes three test helpers. The addon, the Player, the flashlight, the stalker, the controls card, the Tab
panel and `project.godot` are not touched.

- `PrologueInfo` (`game/lost_souls/ui/prologue_info.gd`, `class_name PrologueInfo`, `extends RefCounted`): the
  Stage enum, every timing, every prologue string and the pure fade functions. The one source of the timeline.
- `Prologue` (`game/lost_souls/ui/prologue.gd` and `.tscn`, `class_name Prologue`, `extends CanvasLayer`,
  layer 30): the stage machine and the Title_Screen and Text_Screen. It creates the Prologue_Viewport and the
  SinkingShot when the title is clicked, and frees them when the sinking ends.
- `SinkingMath` (`game/lost_souls/level/sinking_math.gd`, `class_name SinkingMath`, `extends RefCounted`): the
  pure motion functions `pose(t)`, `camera_pose(t)`, `fog_near(t)`, `fog_far(t)`, the bubble functions, the
  layout constants and the triangle budget.
- `SinkingShot` (`game/lost_souls/level/sinking_shot.gd` and `.tscn`, `class_name SinkingShot`, `extends
  Node3D`): the small 3D scene. It builds primitive meshes, applies a Pose with `set_time(t)` and counts its
  own triangles.
- `Day1Scene` opens the Prologue at the end of mounting on the first run, pauses the Player and the Stalker,
  hides the corridor viewport, routes the click and Esc, and hands over to the Controls_Card.
- `AudioManager.play_hull_groan()`: the one new public method, so the shot can request the existing cue.

No shader and no shader formula is added (the shot uses the addon's `ps1_surface.gdshader` unchanged), so the
addon rule "every shader formula also exists as a pure function" has nothing new to mirror.

### Key design decisions

- **Overlay, not replace.** `Day1Scene._ready()` still mounts the level, the Player and the Stalker as today.
  The Prologue is a `CanvasLayer` above everything. Actors and timers do not run because the existing pause
  helpers and the `_process` gate hold them, and the corridor viewport is hidden and not updating so it costs
  nothing behind the shot. Replacing the scene would change `_ready()`, the audio order and every existing
  test. With `show_prologue = false` the overlay changes nothing.
- **A second `PS1Viewport` with its own 3D world.** The shot goes through the addon's full pipeline. A
  `SubViewport` with `own_world_3d = false` (the default) draws the same `World3D` as the window root, which
  the corridor's `SubViewportA` also uses, so a second default viewport would draw the corridor and the shot
  together. `own_world_3d = true` on the Prologue_Viewport's `content_root()` prevents that. The shader globals
  (`ps1_fog_*`, `ps1_snap_*`) are shared by all viewports, so the shot's fog is set through a duplicate of the
  Day1Scene's `PS1Settings` and the corridor's own settings are applied again at the reveal.
- **Time is one accumulated number.** `Prologue.advance(delta)` adds `delta` to `_elapsed`. The stage, every
  alpha and the whole Pose are pure functions of that number. No `Tween`, no `AnimationPlayer`, no timer node.
  A test drives the whole prologue by calling `advance()`.
- **The title click begins, later clicks skip, Esc always skips.** A click on the title starts a story that
  has not begun, so it cannot skip it. Esc at the title skips.
- **Audio starts on the first gesture.** While the Prologue is pending, `_bind_audio()` does not start the
  audio. The Title_Click (or a Skip from the title) calls `_restart_audio()` once, inside the input event.
- **A Card_Guard of 0.4 s.** After the Prologue finishes, the Day1Scene eats left clicks for 0.4 s, so the
  second click of a double click cannot close the controls card the player has not seen. The Controls_Card
  itself is unchanged.
- **Prologue_Seen is a `static var`,** the same pattern as `_controls_seen`. It survives
  `reload_current_scene()`, so a catch restart shows neither the Prologue nor the card.
- **Triangle cap 480.** The parts total 480 (measured from the built mesh arrays). The user's target was about 400 and allowed up to 800.

### Checked facts

| Fact | Where it was checked |
| --- | --- |
| The main scene is `res://lost_souls/level/day1_scene.tscn` and the autoloads are exactly `GameState` and `AudioManager` | `game/project.godot` |
| `PS1Viewport` has two `SubViewport`s; `SubViewportA` has no `own_world_3d` set, so it uses the default `false` | `ps1_viewport.tscn` |
| `PS1Settings.apply()` pushes 12 shader globals; `apply_to(viewport)` also sets `internal_resolution` and `post_enabled` on the viewport | `ps1_settings.gd` |
| The twelve globals are `ps1_snap_enabled`, `ps1_snap_resolution`, `ps1_affine_enabled`, `ps1_fog_enabled`, `ps1_fog_color`, `ps1_fog_near`, `ps1_fog_far`, `ps1_post_enabled`, `ps1_quant_enabled`, `ps1_quant_levels`, `ps1_dither_enabled`, `ps1_dither_strength` | `ps1_globals.gd` |
| `ps1_surface.gdshader` takes `albedo_texture`, `albedo_color`, `uv_scale`, `use_vertex_color`, `alpha_cutout`; it uses `vertex_lighting`; fog comes from the globals, not from `Environment` | `ps1_surface.gdshaderinc` |
| `AudioManager` has the cue slots `ambience_deep_water`, `drip`, `hull_groan`, `stalker_step`, `door_close`, `door_bang`; the groan only fires from a 20 to 60 s random timer; there was no public way to play a cue | `audio_manager.gd` |
| Tests observe a cue request through `AudioManager.play_count(slot)` (and `has_warned(slot)`) | `test_audio_smoke.gd` |
| `AudioManager.start()` creates the players and ambience; `reset()` then `start()` is `Day1Scene._restart_audio()` | `audio_manager.gd`, `day1_scene.gd` |
| `Day1Scene` already has `_pause_actors()`, `_restore_actors()`, `_overlay_open()`, `_capture_mouse()` guards, `static var _controls_seen`, `show_controls_card`, `_handle_card_input()` | `day1_scene.gd` |
| The clue note says "Whatever drowned the old land under us is taking the ship the same way." | `day1_hud.gd` `CLUE_TEXT` |
| The level uses a `WorldEnvironment` with a dim ambient (0.32, 0.37, 0.45, energy 0.2); it lives in the corridor's world | `day1_level.tscn` |
| `test_web_safety_scan.gd` forbids tokens such as `user://`, `HTTPRequest`, `JavaScriptBridge` in `res://lost_souls/` and the addon | `test_web_safety_scan.gd` |
| The layer numbers are Day1Hud 10, Controls_Card 20, Quirk_Panel 20 | `day1_hud.tscn`, `day1_controls_card.tscn` |
| Web browsers keep audio suspended until a user gesture | `docs/web-build.md` (audio rows) and the browser rule |

## Architecture

```mermaid
graph TD
    DS[Day1Scene] -->|static var| PS[_prologue_seen]
    DS -->|instances, layer 30| PR[Prologue CanvasLayer]
    DS -->|instances, layer 20| CC[Day1ControlsCard]
    DS -->|hides and restores| CV[Corridor PS1Viewport]
    PR -->|reads| PI[PrologueInfo]
    PR -->|on begin: creates| PV[Prologue_Viewport PS1Viewport own_world_3d]
    PV -->|content_root| SS[SinkingShot]
    SS -->|reads| SM[SinkingMath]
    PR -->|duplicate of| ST[PS1Settings]
    PR -->|play_hull_groan| AM[AudioManager]
    PR -- began / stage_changed / reveal_started / finished --> DS
    DS -- opens after finish --> CC
    DS -- pause_actors / restore_actors --> PL[Player and Stalker]
```

### Stage machine

```mermaid
stateDiagram-v2
    [*] --> TITLE : Day1Scene opens it
    TITLE --> SINKING : Title_Click begin
    TITLE --> DONE : Esc skip
    SINKING --> TEXT : elapsed 8.0 s
    SINKING --> DONE : click or Esc skip
    TEXT --> DONE : elapsed 20.0 s
    TEXT --> DONE : click or Esc skip
    DONE --> [*] : finished emitted once
```

### Timeline

| Time since the Title_Click | What happens |
| --- | --- |
| 0.0 | Stage SINKING. The shot is created. Audio has just started on the click. |
| 0.0 to 1.0 | Night. The ship rides at anchor inside the ring of cliffs. |
| 1.0 to 3.5 | The ship heels and rolls to 180 degrees (upside down). |
| 1.5 | `AudioManager.play_hull_groan()` once. |
| 3.5 to 6.5 | The ship slides under to `SHIP_REST_Y`. The camera dives with it. |
| 4.5 | Underwater: bubbles start, fog turns to dark blue murk. |
| 5.5 to 7.0 | The fog thins just enough to show the drowned city. |
| 7.0 to 8.0 | Hold: the hull rests among the columns and blocks. Nothing moves. |
| 8.0 | Stage TEXT. The shot is freed. |
| 8.0, 10.0, 12.0, 14.0, 16.0 | Lines 1 to 5 begin fading in (0.5 s each). |
| 16.0 to 19.0 | The last line is held for 3.0 s (from its start). |
| 19.0 to 20.0 | DAY 1 fade: lines fade out (0.5 s), "DAY 1" fades in and out, the black fades to clear, the corridor viewport is shown behind. |
| 20.0 | Stage DONE. The Controls_Card opens (or the hint starts). |

### Input order in `_input`

```mermaid
flowchart TD
    A[event] --> B{ended, caught or door closed?}
    B -- yes --> Z[return]
    B -- no --> C{prologue open?}
    C -- yes --> D{ui_cancel pressed?}
    D -- yes --> S[skip, handled]
    D -- no --> E{left button pressed?}
    E -- no --> Z
    E -- yes --> F{stage is TITLE?}
    F -- yes --> G[begin, handled]
    F -- no --> S
    C -- no --> H{card open?}
    H -- yes --> I[existing card branch, with the Card_Guard]
    H -- no --> J[existing: Tab, panel, look, capture, keys 1-6]
```

## Components and Interfaces

### `PrologueInfo`: `game/lost_souls/ui/prologue_info.gd`

```gdscript
class_name PrologueInfo
extends RefCounted
## The one place the prologue timeline and strings are written down. Prologue, Day1Scene and the tests
## read it. Nothing real is named here (see docs/prologue-references.md).

enum Stage { TITLE, SINKING, TEXT, DONE }

const TITLE_TEXT: String = "ATLANTIS: LOST SOULS"
const PROMPT_TEXT: String = "Click to begin"
const DAY_TEXT: String = "DAY 1"
const DAY_LINE_TEXT: String = "DAY 1 - 7 DAYS REMAIN"  # optional task 8 only

const TEXT_LINES: Array[String] = [
	"The Atlantis anchored inside the old caldera.",
	"The night she overturned, all crew were trapped within.",
	"You wake to find yourself a soul.",
	"Seven days to find out what happened",
	"Before your soul gets trapped in the Atlantis forever...",
]

const SINKING_S: float = 8.0
const LINE_INTERVAL_S: float = 2.0
const LINE_FADE_IN_S: float = 0.5
const LAST_LINE_HOLD_S: float = 3.0
const LINES_FADE_OUT_S: float = 0.5
const DAY_FADE_S: float = 1.0
const CARD_GUARD_S: float = 0.4
const DAY_LINE_DURATION_S: float = 4.0  # optional task 8 only
## 4 x 2.0 + 3.0 + 1.0 = 12.0
const TEXT_S: float = 4.0 * LINE_INTERVAL_S + LAST_LINE_HOLD_S + DAY_FADE_S
## Text time at which the last line starts, and at which the DAY 1 fade starts.
const LAST_LINE_START_S: float = 4.0 * LINE_INTERVAL_S
const DAY_START_S: float = LAST_LINE_START_S + LAST_LINE_HOLD_S
const TOTAL_S: float = SINKING_S + TEXT_S


## SINKING, TEXT or DONE for the time since the Title_Click. Negative time counts as 0.0.
static func stage_at(elapsed: float) -> Stage:
	var t: float = maxf(elapsed, 0.0)
	if t < SINKING_S:
		return Stage.SINKING
	if t < TOTAL_S:
		return Stage.TEXT
	return Stage.DONE


## Seconds into the text stage, clamped to 0.0 .. TEXT_S.
static func text_time(elapsed: float) -> float:
	return clampf(elapsed - SINKING_S, 0.0, TEXT_S)


## Fade-in of one line, 0.0 .. 1.0, for the text time t. Line i starts at i * LINE_INTERVAL_S.
static func line_alpha(index: int, t: float) -> float:
	var start: float = float(index) * LINE_INTERVAL_S
	return clampf((t - start) / LINE_FADE_IN_S, 0.0, 1.0)


## Fade-out of the whole block of lines when the DAY 1 fade begins.
static func lines_alpha(t: float) -> float:
	return 1.0 - clampf((t - DAY_START_S) / LINES_FADE_OUT_S, 0.0, 1.0)


## The "DAY 1" label: up to 1.0 at the middle of the fade, back to 0.0 at the end.
static func day_alpha(t: float) -> float:
	var u: float = clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
	return 1.0 - absf(2.0 * u - 1.0)


## The black background: 1.0 until the DAY 1 fade, then clear, so the corridor shows.
static func black_alpha(t: float) -> float:
	return 1.0 - clampf((t - DAY_START_S) / DAY_FADE_S, 0.0, 1.0)
```

The visible alpha of line `i` is `line_alpha(i, t) * lines_alpha(t)`.

### `SinkingMath`: `game/lost_souls/level/sinking_math.gd`

```gdscript
class_name SinkingMath
extends RefCounted
## Pure motion of the sinking shot. pose(t) is the whole animation. Values are the starting values; the
## tests assert relations (monotone, bounded, continuous), not literals, so tuning stays free.

const HEEL_START_S: float = 1.0
const ROLL_END_S: float = 3.5
const SETTLE_S: float = 6.5
const HOLD_START_S: float = 7.0
const GROAN_S: float = 1.5
const UNDERWATER_S: float = 4.5
const FOG_THIN_START_S: float = 5.5
const FOG_THIN_END_S: float = 7.0

const SURFACE_Y: float = 0.0
const SEABED_Y: float = -26.0
## Highest point of the ship in its own frame (the funnel top), so rolled over it touches the seabed.
const SHIP_EXTENT_M: float = 11.0
const SHIP_REST_Y: float = SEABED_Y + SHIP_EXTENT_M  # -15.0
const CITY_CENTRE: Vector3 = Vector3(0.0, SEABED_Y, 0.0)
const CITY_RADIUS_M: float = 14.0
const CAMERA_MAX_SPEED: float = 30.0  # metres per second, the continuity bound
const MAX_TRIANGLES: int = 480

## Camera keyframes: time, position, look-at target. Between keys: smootherstep of the segment.
const CAMERA_KEYS: Array[Dictionary] = [
	{"t": 0.0, "pos": Vector3(46.0, 9.0, 52.0), "target": Vector3(0.0, 2.0, 0.0)},
	{"t": 3.5, "pos": Vector3(30.0, 8.0, 34.0), "target": Vector3(0.0, 0.0, 0.0)},
	{"t": 4.6, "pos": Vector3(20.0, -1.0, 24.0), "target": Vector3(0.0, -4.0, 0.0)},
	{"t": 6.5, "pos": Vector3(14.0, -12.0, 18.0), "target": Vector3(0.0, -15.0, 0.0)},
	{"t": 7.0, "pos": Vector3(12.0, -14.0, 16.0), "target": Vector3(0.0, -15.0, 0.0)},
]

## Fog keyframes: time, near, far. Night haze, then murk at the dive, then thinning (5.5 to 7.0).
const FOG_KEYS: Array[Dictionary] = [
	{"t": 0.0, "near": 20.0, "far": 140.0},
	{"t": 4.2, "near": 20.0, "far": 140.0},
	{"t": 4.6, "near": 1.0, "far": 12.0},
	{"t": 5.5, "near": 1.0, "far": 12.0},
	{"t": 7.0, "near": 1.0, "far": 34.0},
]


static func clamp_time(t: float) -> float:
	return clampf(t, 0.0, PrologueInfo.SINKING_S)


static func smoother(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## Roll about the ship's long axis, radians: 0 at anchor, PI at ROLL_END_S, never decreasing.
static func roll(t: float) -> float:
	var c: float = clamp_time(t)
	return PI * smoother((c - HEEL_START_S) / (ROLL_END_S - HEEL_START_S))


## Ship height: 0 until the roll is done, then down to SHIP_REST_Y by SETTLE_S, never rising.
static func ship_y(t: float) -> float:
	var c: float = clamp_time(t)
	return lerpf(SURFACE_Y, SHIP_REST_Y, smoother((c - ROLL_END_S) / (SETTLE_S - ROLL_END_S)))


## {"roll", "ship_y", "camera_position", "camera_target"} for the time t, clamped to 0 .. SINKING_S.
static func pose(t: float) -> Dictionary:
	var cam: Dictionary = camera_pose(t)
	return {
		"roll": roll(t),
		"ship_y": ship_y(t),
		"camera_position": cam["position"],
		"camera_target": cam["target"],
	}

# camera_pose(t), fog_near(t), fog_far(t): segment lookup in CAMERA_KEYS / FOG_KEYS, held after the last key.

## Bubble height in metres above the camera's view centre for bubble i; rises with t, no wrap.
static func bubble_height(i: int, t: float) -> float:
	return -3.0 + 0.5 * float(i) + 1.6 * maxf(clamp_time(t) - UNDERWATER_S, 0.0)


## 0.0 before UNDERWATER_S, 1.0 after: a bubble is scaled to nothing until the dive.
static func bubble_scale(t: float) -> float:
	return 1.0 if clamp_time(t) >= UNDERWATER_S else 0.0
```

### `SinkingShot`: `game/lost_souls/level/sinking_shot.gd` and `.tscn`

Scene tree (the scene holds the empty pivots, the camera, the light and the environment; the script fills the
groups with meshes):

```
SinkingShot (Node3D, script)
├── Camera3D            (current, fov 70, near 0.1, far 200)
├── Moon                (DirectionalLight3D, blue-white, energy 0.8, no shadow)
├── WorldEnvironment    (Environment: BG_COLOR dark blue-black, ambient colour (0.10, 0.14, 0.24), energy 0.6)
├── Ship                (Node3D pivot, rolls about its X axis; groups below are built as children)
├── Cliffs              (Node3D)
├── Ground              (Node3D)
├── City                (Node3D)
└── Bubbles             (Node3D, one MultiMeshInstance3D)
```

```gdscript
class_name SinkingShot
extends Node3D
## The sinking shot: primitive meshes, ps1_surface materials, one pure pose. Built in _ready().

const SURFACE_SHADER: Shader = preload("res://addons/ps1_resurrect/shaders/ps1_surface.gdshader")
const BUBBLE_COUNT: int = 12
const WINDOW_COUNT: int = 12

@onready var _camera: Camera3D = $Camera3D
@onready var _ship: Node3D = $Ship


func _ready() -> void:
	_build_ship()
	_build_cliffs()
	_build_ground()
	_build_city()
	_build_bubbles()
	set_time(0.0)


## Apply SinkingMath.pose(t): ship roll and height, camera transform, bubble transforms.
func set_time(t: float) -> void:
	var p: Dictionary = SinkingMath.pose(t)
	_ship.rotation.x = p["roll"]
	_ship.position.y = p["ship_y"]
	var from: Vector3 = p["camera_position"]
	var to: Vector3 = p["camera_target"]
	_camera.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	_place_bubbles(t)


## Triangles per group: {"ship": n, "cliffs": n, "ground": n, "city": n, "bubbles": n}.
func triangle_counts() -> Dictionary: ...


func triangle_total() -> int: ...


## Pure, headless: PrimitiveMesh arrays only (no rendering server). BoxMesh 12, PrismMesh 8, QuadMesh 2,
## PlaneMesh 2, CylinderMesh with rings = 1 and N segments 4 * N.
static func mesh_triangles(mesh: Mesh) -> int: ...


## Sum over MeshInstance3D (mesh triangles) and MultiMeshInstance3D (mesh triangles x instance_count).
static func count_triangles(root: Node) -> int: ...
```

`mesh_triangles` uses `PrimitiveMesh.get_mesh_arrays()` for a `PrimitiveMesh` (generated in script, so it runs
under the headless dummy renderer) and `surface_get_arrays()` for an `ArrayMesh`. In each arrays result the
count is `arrays[Mesh.ARRAY_INDEX].size() / 3` when an index array exists, else
`arrays[Mesh.ARRAY_VERTEX].size() / 3`. `count_triangles` walks the node tree recursively; a
`MultiMeshInstance3D` adds `mesh_triangles(multimesh.mesh) * multimesh.instance_count`
(`visible_instance_count` is not used, so a scaled-to-zero bubble still counts: the cap is an upper bound).

Material helper: `_material(color: Color) -> ShaderMaterial` creates one `ShaderMaterial` per colour with
`SURFACE_SHADER`, sets `albedo_color` and leaves `albedo_texture` unset (white). Nine colours: hull, deck,
funnel, window (bright warm), cliff, stone, seabed, sea, bubble.

### Triangle budget (one source: `SinkingMath` constants and this table)

| Group | Mesh and count | Triangles each | Group total |
| --- | --- | --- | --- |
| ship | box hull (1) | 12 | 12 |
| ship | prism bow wedge (1) | 8 | 8 |
| ship | box decks, stacked (3) | 12 | 36 |
| ship | funnel cylinder, 6 segments, rings 1, both caps (1) | 36 | 36 |
| ship | window quads, one `MultiMesh`, 12 instances | 2 | 24 |
| **ship** | | | **116** |
| cliffs | dark boxes (5) | 12 | **60** |
| ground | sea plane (1) and seabed plane (1), no subdivision | 2 | **4** |
| city | broken column cylinders, 6 segments (5) | 36 | 180 |
| city | stone block boxes (8): two flights of two steps, four fallen blocks | 12 | 96 |
| **city** | | | **276** |
| bubbles | quads, one `MultiMesh`, 12 instances | 2 | **24** |
| **Total** | | | **480** |

The cap is `MAX_TRIANGLES = 480` (no spare). **Why not 400:** the city (276) and the ship (116) alone are 392,
the five cliff boxes are 60, the two planes 4 and the bubbles 24. Dropping one more cliff box saves 12 and
reaches 468, but a ring of four boxes no longer closes around the ship, and the bubbles are a requirement.
The user allowed up to 800 and asked to simplify the cliffs first and never to drop the drowned city, so the
cap is 480. If tuning ever pushes the total above 480, cut cliff boxes first (down to four, 48 triangles);
the city (five columns, eight blocks) stays complete (Requirement 3.8). Godot's `CylinderMesh` defaults to
four rings, which would make a 6-segment cylinder 2 x 6 x 4 + 12 = 60 triangles; the script sets `rings = 1`.
The guard test counts real arrays, so the cap and the group totals are checked, not assumed.

### `Prologue`: `game/lost_souls/ui/prologue.gd` and `.tscn`

```
Prologue (CanvasLayer, layer 30, visible = false, script)
└── Root (Control, full rect, mouse_filter IGNORE)
    ├── Background   (ColorRect, black, full rect, IGNORE)       modulate.a = black_alpha
    ├── TitleScreen  (CenterContainer, full rect, IGNORE)
    │   └── TitleBox (VBoxContainer, separation 16)
    │       ├── TitleLabel  (Label, font size 32, centred)
    │       └── PromptLabel (Label, font size 16, grey 0.6, centred)
    ├── TextScreen   (CenterContainer, full rect, IGNORE, visible = false)
    │   └── LinesBox (VBoxContainer, custom_minimum_size (640, 0), separation 12)
    │       └── Line0 .. Line4 (Label, font size 20, centred, autowrap WORD_SMART)   built in _ready()
    └── DayScreen    (CenterContainer, full rect, IGNORE, visible = false)
        └── DayLabel (Label, font size 48, centred)
```

The Prologue_Viewport is not in the scene: `begin()` instances the addon's `ps1_viewport.tscn` under `Root`
(above `Background`, below the screens) so the title and text stages cost no 3D rendering. All nodes have
`mouse_filter` IGNORE, the project's default font and no hand-placed offsets inside the screens.

```gdscript
class_name Prologue
extends CanvasLayer
## Intro overlay: title, sinking shot, text, then done. A stage machine driven by advance(delta) only.

signal opened
signal began
signal stage_changed(stage: int)
signal reveal_started
signal finished(skipped: bool)

const SHOT_SCENE: PackedScene = preload("res://lost_souls/level/sinking_shot.tscn")
const VIEWPORT_SCENE: PackedScene = preload("res://addons/ps1_resurrect/nodes/ps1_viewport.tscn")
const FOG_COLOR: Color = Color(0.02, 0.05, 0.12)

var _open: bool = false
var _stage: int = PrologueInfo.Stage.DONE
var _elapsed: float = 0.0
var _groan_played: bool = false
var _revealed: bool = false
var _settings: PS1Settings
var _viewport: PS1Viewport
var _shot: SinkingShot

@onready var _background: ColorRect = $Root/Background
@onready var _title_screen: Control = $Root/TitleScreen
@onready var _text_screen: Control = $Root/TextScreen
@onready var _day_screen: Control = $Root/DayScreen
@onready var _lines_box: VBoxContainer = $Root/TextScreen/LinesBox


func bind(settings: PS1Settings) -> void:  # a duplicate: the shot's fog never touches the real settings
	_settings = settings.duplicate() as PS1Settings


func open() -> void:        # TITLE; visible; emits opened. Does nothing if already open.
func begin() -> void:       # only in TITLE: builds the viewport and the shot, enters SINKING, emits began
func skip() -> void:        # only while open: finish(true)
func advance(delta: float) -> void:
func stage() -> int:
func elapsed() -> float:
func is_open() -> bool:
```

`advance(delta)`:

```gdscript
func advance(delta: float) -> void:
	if not _open or _stage == PrologueInfo.Stage.TITLE:
		return  # the title waits for the click, whatever delta arrives
	_elapsed += maxf(delta, 0.0)
	_play_groan_once()  # before the stage loop, so one big delta still requests it
	var target: int = PrologueInfo.stage_at(_elapsed)
	while _open and _stage < target:
		_enter(_stage + 1)  # each stage in order, one stage_changed each (Requirement 8.8)
	if _open:
		_update_visuals()
```

`_play_groan_once()` calls `AudioManager.play_hull_groan()` once when `_stage == SINKING` and
`_elapsed >= SinkingMath.GROAN_S`. `_enter(SINKING)` builds nothing (`begin()` did); `_enter(TEXT)` frees the
viewport and the shot and shows the Text_Screen; `_enter(DONE)` calls `_finish(false)`.

`_update_visuals()`: in SINKING it calls `_shot.set_time(_elapsed)` and `_apply_fog()`; in TEXT it sets the
five line alphas to `line_alpha(i, t) * lines_alpha(t)`, `DayScreen.modulate.a = day_alpha(t)` (visible once
`t >= DAY_START_S`) and `Background.modulate.a = black_alpha(t)`, and emits `reveal_started` once when
`t >= DAY_START_S`.

`_apply_fog()` sets `_settings.fog_color = FOG_COLOR`, `fog_near = SinkingMath.fog_near(_elapsed)`,
`fog_far = SinkingMath.fog_far(_elapsed)` and calls `_settings.apply()` (the only place that touches the GPU
globals, as `PS1Settings` documents).

`begin()` creates `_viewport` from `VIEWPORT_SCENE`, adds it under `Root` and moves it behind the screens,
sets `own_world_3d = true` on `(_viewport.content_root() as SubViewport)`, calls
`_settings.apply_to(_viewport)`, adds `_shot` under `content_root()`, hides the Title_Screen and enters
SINKING. `_finish(skipped)` sets `_open = false` and `_stage = DONE`, hides the layer, frees the viewport and
the shot, emits `stage_changed(DONE)` and then `finished(skipped)`; it returns at once when `_open` is false,
so `finished` is emitted exactly once whatever the order of a skip and the natural end.

### `Day1Scene` edits

New members, in gdlint order (consts, static vars, public vars, private vars):

```gdscript
const PROLOGUE_SCENE: PackedScene = preload("res://lost_souls/ui/prologue.tscn")

## True once the Prologue has finished in this session. A static var survives reload_current_scene().
static var _prologue_seen: bool = false

## Test seam, like show_controls_card: when false the scene never opens the Prologue. Set before add_child.
var show_prologue: bool = true

var _prologue: Prologue
var _audio_started: bool = false
var _corridor_hidden: bool = false
var _corridor_mode_before: int = SubViewport.UPDATE_ALWAYS
var _prologue_played: bool = false
var _card_guard_s: float = 0.0


static func reset_prologue_seen() -> void:
	_prologue_seen = false
```

`_resolve_nodes()` ends with `_bind_prologue()` after `_bind_controls_card()`:

```gdscript
func _bind_prologue() -> void:
	_prologue = PROLOGUE_SCENE.instantiate() as Prologue
	add_child(_prologue)
	_prologue.bind(settings)
	_prologue.opened.connect(_on_prologue_opened)
	_prologue.began.connect(_ensure_audio_started)
	_prologue.reveal_started.connect(_show_corridor)
	_prologue.finished.connect(_on_prologue_finished)
```

The start (`_ready()` is unchanged in order; `_begin_session()` and `_bind_audio()` change):

```gdscript
func _begin_session() -> void:
	if show_prologue and not _prologue_seen:
		_prologue.open()  # opened: release mouse, pause actors, hide the corridor. No card, no hint.
	else:
		_open_card_or_hint()


func _open_card_or_hint() -> void:
	if show_controls_card and not _controls_seen:
		_controls_card.open()
	else:
		_hud_node.show_hint()


func _bind_audio() -> void:
	if not _prologue_open():
		_ensure_audio_started()  # the old behaviour; with a prologue the title click starts it
	_atrium_trigger = get_tree().get_first_node_in_group("atrium_trigger") as Area3D
	if _atrium_trigger != null:
		_atrium_trigger.body_entered.connect(_on_atrium_trigger_body_entered)


## Idempotent. Runs inside the Title_Click (or Skip) input event, which is the browser's user gesture.
func _ensure_audio_started() -> void:
	if _audio_started:
		return
	_audio_started = true
	_restart_audio()
```

Handlers and helpers:

```gdscript
func _prologue_open() -> bool:
	return _prologue != null and is_instance_valid(_prologue) and _prologue.is_open()


func _on_prologue_opened() -> void:
	_release_mouse()
	_pause_actors()
	_hide_corridor()


func _hide_corridor() -> void:
	var sub: SubViewport = _viewport.content_root() as SubViewport
	_corridor_mode_before = sub.render_target_update_mode
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.visible = false
	_corridor_hidden = true


## At the DAY 1 fade or at a skip, whichever is first. Puts the corridor and its shader globals back.
func _show_corridor() -> void:
	if not _corridor_hidden:
		return
	_corridor_hidden = false
	(_viewport.content_root() as SubViewport).render_target_update_mode = _corridor_mode_before
	_viewport.visible = true
	settings.apply_to(_viewport)  # fog colour, near and far return to the corridor values


func _on_prologue_finished(_skipped: bool) -> void:
	_show_corridor()
	_ensure_audio_started()  # a skip from the title is the first gesture
	_restore_actors()
	_prologue_seen = true
	_prologue_played = true
	_card_guard_s = PrologueInfo.CARD_GUARD_S
	_open_card_or_hint()
```

Input (the prologue branch is first after the ended, caught and door guard):

```gdscript
func _input(event: InputEvent) -> void:
	if _ended or _caught or _door_closed:
		return
	if _prologue_open():
		_handle_prologue_input(event)  # Tab, 1-6, motion, other buttons: all ignored
		return
	if _card_open():
		_handle_card_input(event)
		return
	... # unchanged


func _handle_prologue_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_prologue.skip()
		get_viewport().set_input_as_handled()
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _prologue.stage() == PrologueInfo.Stage.TITLE:
		_prologue.begin()  # the title click starts the story; it never skips
	else:
		_prologue.skip()
	get_viewport().set_input_as_handled()
```

`_handle_card_input` gains one line at its top: `if _card_guard_s > 0.0: get_viewport().set_input_as_handled(); return`
(a click inside the Card_Guard is eaten, the card stays open, no capture). `_process`, `_overlay_open`,
`_toggle_quirk_panel` and `_capture_mouse`:

```gdscript
# _process
	_hud_node.advance_hint(delta)
	_card_guard_s = maxf(_card_guard_s - delta, 0.0)
	if _prologue_open():
		_prologue.advance(delta)  # the only clock of the prologue
		return
	if _overlay_open():
		return

# _overlay_open: (panel open) or _card_open() or _prologue_open()
# _toggle_quirk_panel: return when _card_open() or _prologue_open()
# _capture_mouse: return when _ended or _card_open() or _prologue_open()
```

`_notification` is unchanged: focus-in calls `_capture_mouse()`, which now returns while the Prologue is open.
When the Prologue finishes inside `advance()` and opens the card, `_process` returns that frame, the card
opens in the same frame, and the next frame's `_overlay_open()` holds the gate. The Esc handler of
`_handle_capture` is never reached while the Prologue is open.

### `AudioManager` edit

One public method, no other change:

```gdscript
## Plays the hull groan now (the prologue asks for it during the roll). Returns false, and plays nothing,
## while idle or ending, when the player node is gone or when the cue file is missing.
func play_hull_groan() -> bool:
	if not _running or _ending or not _is_live(_groan_player):
		return false
	var before: int = play_count(&"hull_groan")
	_play_2d(&"hull_groan", _groan_player)
	return play_count(&"hull_groan") > before
```

It reuses the groan player (a groan already playing restarts, which is fine for a scripted moment), the
existing slot, bus and `play_count`. `audio_manager.gd` stays under the gdlint limits (about 470 lines, 18 public
methods after this one; the check is part of task 3.1).

### Optional: the Day_Line (Requirement 19, task 8)

`Day1Hud` gains a `Label` named `DayLine` placed like the existing `HintLine` (same container and style; the
task reads `day1_hud.tscn` first and copies that placement), the methods `show_day_line()` and
`is_day_line_visible()`, and one extra branch in `advance_hint(delta)`: while the line is active it adds
`delta`, and at `PrologueInfo.DAY_LINE_DURATION_S` it hides the line and calls `show_hint()`. `Day1Scene` calls
`_start_hud_line()` instead of `show_hint()` in `_on_controls_card_closed()` and in the no-card branch of
`_open_card_or_hint()`: `show_day_line()` when `_prologue_played`, else `show_hint()`. The line precedes the
hint; they never show together. With `show_prologue = false` nothing changes, so the six hint tests of
`test_quirk_panel_scene.gd` stay valid.

## Data Models

### Pose (`SinkingMath.pose(t)` result, never persisted)

| Key | Type | Notes |
| --- | --- | --- |
| `roll` | `float` | Radians about the ship's long axis. 0.0 to PI, never decreasing. |
| `ship_y` | `float` | Metres. 0.0 down to `SHIP_REST_Y`, never rising. |
| `camera_position` | `Vector3` | From `CAMERA_KEYS`. |
| `camera_target` | `Vector3` | From `CAMERA_KEYS`. |

### Prologue state

| Field | Type | Notes |
| --- | --- | --- |
| `_stage` | `int` | A `PrologueInfo.Stage` value. TITLE waits; DONE is final. |
| `_elapsed` | `float` | Sum of the deltas since the Title_Click. Never advances in TITLE. |
| `_groan_played`, `_revealed` | `bool` | One-shot latches. |

### Prologue_Seen

One `static var` `bool` on `Day1Scene`: false at process start, true after the first finish, back to false only
through `reset_prologue_seen()` (tests). Held in memory only.

### `docs/prologue-references.md` (content for task 1.1, verbatim)

```markdown
# Inspiration only. Nothing here is named, shown or quoted in the game.

Real events gave the prologue its mood and its visuals. The game itself uses no real ship name, place, date,
death toll or victim. A test (`test_prologue_forbidden_names.gd`) keeps these names out of `game/lost_souls`.

| Reference | Role | Links |
| --- | --- | --- |
| MS Sea Diamond (cruise ship, sank in the Santorini caldera, 2007) | Setting: a cruise ship lost inside a flooded caldera | https://en.wikipedia.org/wiki/MS_Sea_Diamond ; https://worldofcruising.co.uk/editors-corner/ms-sea-diamond-greek-accident-sinking |
| Costa Concordia (cruise ship, capsized off Giglio, 2012) | The roll-over motion | https://www.britannica.com/event/Costa-Concordia-disaster ; https://www.marineinsight.com/case-study-capsizing-of-costa-concordia/ |
| Antikythera wreck (ancient ship with statues, about 70-60 BC) | The "something old down there" | https://www.whoi.edu/know-your-ocean/ocean-topics/ocean-human-lives/underwater-archaeology/antikythera-shipwreck ; https://smarthistory.org/the-antikythera-shipwreck |
| MS Express Samina (ferry, Paros, 2000; open watertight doors) | Matches the clue note's "bulkheads that were sealed" | https://en.wikipedia.org/wiki/MS_Express_Samina_sinking |
| HMHS Britannic (liner on the Aegean seabed, off Kea, 1916) | How a large hull lies on the bottom | https://en.wikipedia.org/wiki/RMS_Britannic |
| Nuestra Senora de las Mercedes (frigate, off Cape Santa Maria, 1804) | Not used, reference only | https://en.wikipedia.org/wiki/Spanish_frigate_Nuestra_Se%C3%B1ora_de_las_Mercedes |
| SS Sapona (concrete ship, Bimini, 1926) | Not used, reference only | https://en.wikipedia.org/wiki/SS_Sapona |

## Notes

- The Britannic link was supplied as `https://en.wikipedia.com/wiki/RMS_Britannic`. The Wikipedia host is
  `en.wikipedia.org`, so it is recorded with `.org`.
- The setting is fiction: a cruise ship lost inside a flooded volcanic caldera, in an area long linked to the
  Atlantis myth.
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system-essentially, a formal statement about what the system should do. Properties serve as the bridge between
human-readable specifications and machine-verifiable correctness guarantees.*

The pure parts of this feature (the timeline, the pose, the alphas, the triangle counter, the name matcher and
the stage machine) have universal properties. The scene wiring is covered by example-based tests in the
Testing Strategy. Properties 3 to 10 range over pure functions and use the gdUnit4 fuzzers. Properties 1 and 2
need a scene or a node, so their loops run in the test body, as in the other specs.

### Property 1: Opening then finishing the prologue restores process_mode exactly

For any starting `process_mode` of the Player and, independently, of the Stalker, drawn from
`PROCESS_MODE_INHERIT`, `PROCESS_MODE_PAUSABLE`, `PROCESS_MODE_ALWAYS`, `PROCESS_MODE_WHEN_PAUSED` and
`PROCESS_MODE_DISABLED`, opening the Prologue sets both to `PROCESS_MODE_DISABLED`, and finishing it (with the
Controls_Card off) restores each to exactly its pre-open value; a node that was `PROCESS_MODE_DISABLED` stays so.

**Validates: Requirements 10.1, 10.2**

### Property 2: The stage machine enters each stage once, in order, and finishes exactly once

For any sequence of non-negative deltas and any point in it at which `skip()` is called (or never), the stages
the Prologue enters form a strictly increasing sequence that ends at DONE; `finished` is emitted exactly once;
`Prologue_Elapsed` stays 0.0 until `begin()`; and any `advance()` or `skip()` after DONE changes nothing.
`PrologueInfo.stage_at()` never decreases as the elapsed time grows.

**Validates: Requirements 1.4, 2.3, 8.4, 8.5, 8.8**

### Property 3: The roll never decreases and is clamped

For any times `a <= b`, `SinkingMath.roll(a) <= SinkingMath.roll(b)`; for any `t` below `HEEL_START_S` the roll
is 0.0; for any `t` at or above `ROLL_END_S` the roll is PI; for any `t` outside `0 .. SINKING_S` the roll equals
the roll at the nearest end.

**Validates: Requirements 4.3, 4.4, 4.9**

### Property 4: The ship never rises and rests below the surface

For any times `a <= b`, `SinkingMath.ship_y(b) <= SinkingMath.ship_y(a)`; for any `t` at or above `SETTLE_S` the
ship height is `SHIP_REST_Y`, which is below `SURFACE_Y`.

**Validates: Requirements 4.5**

### Property 5: The pose holds for the last second

For any `t` from `HOLD_START_S` to `SINKING_S`, `SinkingMath.pose(t)` equals `SinkingMath.pose(HOLD_START_S)` in
every key.

**Validates: Requirements 4.8, 4.9**

### Property 6: The camera moves without jumps

For any `t` and any step `dt` from 0.0 to 0.25, the distance between `camera_position(t)` and
`camera_position(t + dt)` is at most `CAMERA_MAX_SPEED * dt`.

**Validates: Requirements 4.6**

### Property 7: The fog thins and always has a near below its far

For any times `a <= b` inside `FOG_THIN_START_S .. FOG_THIN_END_S`, `fog_far(a) <= fog_far(b)`; for any `t`,
`fog_near(t) < fog_far(t)`.

**Validates: Requirements 4.7**

### Property 8: Bubbles rise and stay hidden until the dive

For any bubble index `i` from 0 to 11 and any times `a <= b`, `bubble_height(i, a) <= bubble_height(i, b)`; for
any `t` below `UNDERWATER_S`, `bubble_scale(t)` is 0.0, and from `UNDERWATER_S` on it is 1.0.

**Validates: Requirements 4.10**

### Property 9: The lines appear one at a time and stay

For any line index `i` from 0 to 4 and any text time `t` from 0.0 to `TEXT_S`: `line_alpha(i, t)` is in
0.0 .. 1.0, is 0.0 for `t <= i * LINE_INTERVAL_S`, never decreases as `t` grows, and is 1.0 from
`i * LINE_INTERVAL_S + LINE_FADE_IN_S` on; and at any `t` only lines that have started have a non-zero alpha.

**Validates: Requirements 6.3, 6.4**

### Property 10: The DAY 1 fade values stay in range and the black never returns

For any text time `t`, `lines_alpha(t)`, `day_alpha(t)` and `black_alpha(t)` are in 0.0 .. 1.0; for any
`a <= b`, `black_alpha(b) <= black_alpha(a)` and `lines_alpha(b) <= lines_alpha(a)`; `day_alpha(t)` is 0.0 for
`t <= DAY_START_S` and for `t >= DAY_START_S + DAY_FADE_S`.

**Validates: Requirements 6.6**

### Property 11: The name matcher hits every injected name and no clean text

For any surrounding text and any name of the twelve Forbidden_Names in any letter case, the matcher reports a
hit for the text with the name injected (the name Kea only when it stands as a whole word); for any text built
from words that contain none of the names and where Kea appears only inside longer words, the matcher reports
no hit.

**Validates: Requirements 12.3, 12.6**

### Property 12: The triangle counter is additive

For any mesh from the set BoxMesh, PrismMesh, QuadMesh, PlaneMesh and CylinderMesh (rings 1, 3 to 16 segments)
and any instance count `n` from 0 to 64, the count of a `MultiMeshInstance3D` of `n` instances equals `n` times
the count of one mesh; for any set of nodes, the count of their common parent is the sum of their counts.

**Validates: Requirements 3.7, 3.11**

## Error Handling

- **Double finish or double skip.** `_finish()` returns when `_open` is false; `skip()` and `begin()` check the
  stage. A click and the natural end in one frame emit `finished` once (Property 2).
- **Click at the moment the card opens.** The prologue branch marks the click handled and returns, so the same
  event never reaches the card branch. The next click is eaten for `CARD_GUARD_S`.
- **Missing `hull_groan` file.** `play_hull_groan()` returns false and the existing warn-once path records the
  slot; the shot goes on without the groan.
- **AudioManager idle.** `play_hull_groan()` returns false. Before the title click the manager is idle, so a
  groan cannot play early.
- **Prologue freed or Stalker missing.** `_prologue_open()` checks `is_instance_valid`; `_pause_actors` and
  `_restore_actors` already guard the Player and the Stalker.
- **One huge delta.** `advance(100.0)` enters SINKING, TEXT and DONE in order and finishes once.
- **Negative delta.** `advance` uses `maxf(delta, 0.0)`.
- **Corridor not hidden.** `_show_corridor()` returns when the corridor was never hidden, so a finish without an
  open cannot overwrite the viewport mode with a stale value.
- **Seam off.** `show_prologue == false` skips every prologue path and starts the audio and the card as before.
- **Scene reload.** `_prologue_seen` survives; the new instance opens no prologue and no card.
- **Triangle overrun.** A mesh edit that raises the total above 480 fails `test_total_triangles_within_the_cap`.
- **Overflow of text.** The Text_Screen wraps at 640 px and is tested at 1024x600 and 1152x648.

## Testing Strategy

Property tests: gdUnit4 fuzzers, fixed seed 42, 500 iterations, the loop in the test body where a scene or node
is needed. Tag format: `# Feature: prologue, Property N: <title>` and `# Validates: Requirements ...`. Every
test is a required task. No test calls `reload_current_scene()`: a restart is simulated as in
`test_controls_card_scene.gd`, with `_request_restart()` (which emits and stops with `auto_restart` off), then
freeing the scene and spawning a new one. gdlint limits: at most 20 public test methods and 1000 lines per
file, functions under 40 lines, static typing everywhere. Baseline: 409 tests (`docs/progress.md`; confirm in
task 1.1). Expected after this plan: 500 (409 + 91), or 505 with the optional task 8.

Tests that need the prologue spawn with `_spawn_manual(false, true)` (card off, prologue on) or
`_spawn_manual(true, true)` (both on), and drive time with `_prologue.advance(dt)` because `_spawn_manual`
turns the scene's `_process` off. `before_test` and `after_test` call `reset_prologue_seen` and
`reset_controls_seen` through the `GDScript` resource, as the controls-card suite does.

### Group A: `test_prologue_info.gd` (pure, 10 tests)

- `test_stage_enum_order` (Req 1.1)
- `test_timing_constants_and_text_total` (Req 1.2, 1.3)
- `test_stage_at_boundaries_and_negative_time` (Req 1.4)
- `test_text_lines_match_the_exact_strings` (Req 6.1): compares `PrologueInfo.TEXT_LINES` with a copy of the five
  strings written in the test.
- `test_line_four_has_no_full_stop_and_line_five_has_three_ascii_dots` (Req 6.1)
- `test_title_prompt_and_day_strings` (Req 2.2, 6.6)
- `test_line_alpha_fades_in_one_at_a_time` (Property 9)
- `test_fade_alphas_stay_in_range_and_black_never_returns` (Property 10)
- `test_last_line_holds_three_seconds_before_the_day_one_fade` (Req 6.5)
- `test_prologue_info_is_not_an_autoload` (Req 1.5)

### Group B: `test_prologue_forbidden_names.gd` (pure and file scan, 9 tests)

The test file holds `FORBIDDEN_NAMES` (the twelve) and the matcher `_find_forbidden(text)`, which lower-cases
the text and the name, matches Sea Diamond, Concordia, Antikythera, Samina, Britannic, Mercedes, Sapona,
Santorini, Giglio, Paros and Bimini as substrings and matches Kea with a `\bkea\b` regular expression.

- `test_matcher_hits_every_injected_name` (Property 11): fuzzed surrounding text, every name, every case.
- `test_matcher_ignores_case` (Req 12.2)
- `test_kea_matches_whole_word_only` (Req 12.3): "Kea" and "KEA." hit; "keaton", "break", "Keane" and
  "sneakers" do not.
- `test_clean_text_never_matches` (Property 11): fuzzed words without the names.
- `test_atlantis_and_caldera_are_allowed` (Req 12.4)
- `test_list_has_the_twelve_names` (Req 12.5)
- `test_no_prologue_string_has_a_forbidden_name` (Req 12.1): every `PrologueInfo` string constant, every
  `TEXT_LINES` entry and the node names and label texts of an instanced `Prologue` and `SinkingShot`.
- `test_no_forbidden_name_in_game_lost_souls` (Req 12.2): reads every `.gd`, `.tscn` and `.tres` under
  `res://lost_souls/` with `FileAccess` (read only) and asserts no hit.
- `test_scan_reads_only_game_lost_souls_scripts_scenes_and_resources` (Req 12.5): the scan root is
  `res://lost_souls/`, the extensions are exactly `gd`, `tscn` and `tres`, the file list contains
  `prologue_info.gd` and no path starts with `res://tests/`.

### Group C: `test_sinking_math.gd` (pure, 12 tests)

- `test_roll_never_decreases_and_is_clamped` (Property 3)
- `test_roll_is_zero_before_heel_and_pi_after_roll_end` (Req 4.3, 4.4)
- `test_ship_never_rises_and_rests_below_the_surface` (Property 4)
- `test_pose_holds_for_the_last_second` (Property 5)
- `test_duration_is_between_7_5_and_8_5_seconds` (Req 4.2)
- `test_camera_moves_without_jumps` (Property 6)
- `test_camera_starts_above_and_ends_below_the_water` (Req 4.6)
- `test_fog_thins_and_near_stays_below_far` (Property 7)
- `test_bubbles_rise_and_hide_before_underwater` (Property 8)
- `test_groan_time_is_inside_the_roll` (Req 5.4)
- `test_ship_rests_among_the_city` (Req 4.8): the rest position is within `CITY_RADIUS_M` of `CITY_CENTRE` in x
  and z, and the lowest point of the ship (`SHIP_REST_Y - SHIP_EXTENT_M`) is not below the seabed by more than
  1 m.
- `test_pose_is_pure` (Req 4.1): the same `t` gives equal Dictionaries.

### Group D: `test_sinking_shot.gd` (scene, 11 tests)

The shot is instanced under a plain `Node` (no viewport needed for the counts).

- `test_total_triangles_within_the_cap` (Req 3.7): `triangle_total() <= SinkingMath.MAX_TRIANGLES` (480).
- `test_group_triangles_within_the_table` (Req 3.7): ship <= 116, cliffs <= 60, ground <= 4, city <= 276,
  bubbles <= 24.
- `test_counter_counts_each_primitive_exactly` (Req 3.11): BoxMesh 12, PrismMesh 8, QuadMesh 2, PlaneMesh 2,
  CylinderMesh (6 segments, rings 1) 36. If the measured cylinder count differs, the table and the budget
  constants are corrected in task 2.3, not the test.
- `test_counter_is_additive_over_multimesh_instances` (Property 12)
- `test_only_primitive_meshes_and_no_imported_assets` (Req 3.2): every `MeshInstance3D` mesh and every
  `MultiMesh` mesh is a `PrimitiveMesh`; no resource path of a mesh, texture or material starts with
  `res://lost_souls/models/` or ends in `.glb`, `.png` or `.ogg`.
- `test_every_material_uses_the_ps1_surface_shader` (Req 3.9)
- `test_set_time_applies_the_pose` (Req 4.11): the ship's `rotation.x` equals `roll(t)` and its `position.y`
  equals `ship_y(t)`; the camera's origin equals `camera_position(t)`, at three times.
- `test_shot_has_its_own_camera_light_and_environment` (Req 3.10)
- `test_drowned_city_is_complete` (Req 3.5, 3.8): five cylinders and eight boxes under `City`.
- `test_cliff_ring_has_five_blocks` (Req 3.4): `SinkingShot.CLIFF_COUNT` (5) boxes under `Cliffs`; the ship, windows (12 instances) and
  bubbles (12 instances) are also asserted (Req 3.3, 3.6).
- `test_no_animation_nodes_and_no_tween_in_the_script` (Req 3.10): no `AnimationPlayer` or `AnimationTree` in
  the tree, and `sinking_shot.gd` and `prologue.gd` contain no `create_tween`, `Tween` or `AnimationPlayer`.

### Group E: `test_prologue_layout.gd` (SubViewport layout, 7 tests)

Instantiates the `Prologue` under a `SubViewport` (1152x648, then resized to 1024x600), calls `open()` and awaits
two frames; for the text screens it calls `begin()` and `advance(PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S - 1.0)`
so all five lines are visible. One helper per screen runs the checks at a given size.

- `test_title_texts_come_from_prologue_info` (Req 2.2)
- `test_title_fits_at_1152x648` (Req 14.1)
- `test_title_fits_at_1024x600` (Req 14.1)
- `test_text_lines_fit_at_1152x648` (Req 14.2): five rects inside the window with at least 24 px to each edge,
  top to bottom without overlap, centred within 2 px.
- `test_text_lines_fit_at_1024x600` (Req 14.2)
- `test_day_label_is_centred_at_both_sizes` (Req 14.3)
- `test_prologue_is_on_layer_30_above_card_and_hud` (Req 14.4)

### Group F: `test_prologue_flow.gd` (extends `stalker_smoke_base.gd`, 17 tests)

- `test_prologue_opens_at_the_title` (Req 2.1): stage TITLE, card closed, hint hidden.
- `test_stage_order_is_title_sinking_text_card` (Req 6.7, 7.1): records `stage_changed`, then the card opens.
- `test_title_click_begins_and_does_not_skip` (Req 2.4, 8.2)
- `test_esc_at_the_title_skips_to_the_card` (Req 8.3)
- `test_click_during_the_sinking_shot_skips` (Req 8.1)
- `test_click_during_the_text_skips` (Req 8.1)
- `test_click_during_the_day_one_fade_skips` (Req 8.1)
- `test_esc_skips_from_sinking_and_text` (Req 8.3)
- `test_natural_end_opens_the_card` (Req 7.1)
- `test_second_skip_is_harmless` (Req 8.5): a click and an Esc in a row, `finished` once, the card open once.
- `test_click_inside_the_card_guard_does_not_close_the_card` (Req 7.5): the click is handled, the card stays
  open, no capture request.
- `test_click_after_the_card_guard_closes_card_and_captures` (Req 7.4, 7.6): after `0.4 s` of `_process(delta)`
  steps, the click closes the card and `is_mouse_capture_requested()` is true.
- `test_prologue_plays_once_per_session` (Req 9.1, 9.2)
- `test_no_prologue_after_a_catch_restart` (Req 9.3): finish, close the card, `_request_restart()`, free,
  spawn a new scene with the prologue and the card on; no prologue, no card, hint visible.
- `test_seam_off_gives_the_old_start` (Req 15.2): with `show_prologue` false the card opens at once and the
  audio is running.
- `test_hint_waits_for_the_card` (Req 7.2, 7.3): hint hidden through the prologue and the card, visible after
  the card's click.
- `test_reset_prologue_seen_shows_it_again` (Req 9.4)

### Group G: `test_prologue_gating.gd` (extends `stalker_smoke_base.gd`, 19 tests)

- `test_player_and_stalker_disabled_while_the_prologue_runs` (Req 10.1)
- `test_modes_restored_after_a_skip` (Req 10.2)
- `test_chase_door_and_interact_frozen` (Req 10.3): the chase countdown does not move across 10 s of
  `_process(0.25)` while the prologue runs.
- `test_tab_ignored` (Req 10.4): panel stays closed for the Tab event and a direct `_toggle_quirk_panel()` call.
- `test_keys_1_to_6_ignored` (Req 10.4)
- `test_esc_only_skips` (Req 10.5): no release request, no capture request.
- `test_other_events_ignored` (Req 10.6): mouse motion, right button and wheel leave the stage unchanged.
- `test_no_capture_request_during_the_prologue` (Req 10.7): after `_ready()`, after the title click and during
  the shot; a skip makes no request either.
- `test_focus_in_does_not_capture` (Req 10.7)
- `test_corridor_hidden_and_not_updating_then_restored` (Req 10.8, 10.9): `visible` false and mode
  `UPDATE_DISABLED` while it runs; the prior mode and `visible` true afterwards.
- `test_corridor_shows_during_the_day_one_fade` (Req 10.9)
- `test_audio_idle_before_the_title_click` (Req 2.6)
- `test_title_click_starts_audio` (Req 2.5, 5.5)
- `test_esc_skip_at_the_title_starts_audio` (Req 8.7)
- `test_hull_groan_requested_once_during_the_roll` (Req 5.1, 5.3): `play_count(&"hull_groan")` is 0 at 1.4 s,
  1 at 1.6 s and still 1 at 8 s (the random timer is off: `AudioManager.set_process(false)`).
- `test_prologue_viewport_has_its_own_world` (Req 11.1, 11.2)
- `test_underwater_fog_applied_then_restored` (Req 11.4, 11.6): the `ps1_fog_color` global equals the dark blue
  during the shot and equals `settings.fog_color` after the reveal.
- `test_prologue_nodes_freed_after_finish` (Req 11.3)
- `test_quirk_state_unchanged_by_the_prologue` (Req 11.3, 11.5): the six quirk booleans and the real `settings`
  fog values are the same before and after.

### Group H: `test_prologue_properties.gd` (extends `stalker_smoke_base.gd`, 2 tests)

- `test_prologue_open_finish_restores_process_mode_exactly` (Property 1): one scene with the card off; each of 500
  iterations draws the Player's and the Stalker's prior mode from the five values, sets them, calls
  `_prologue.open()`, asserts both DISABLED, calls `_prologue.skip()`, asserts both equal the prior values; a
  guard asserts DISABLED was drawn at least once for each node. `seed(42)` and a `FloatFuzzer`-style draw, loop
  in the body.
- `test_stage_sequence_and_single_finish_for_any_deltas_and_skip` (Property 2): a bare `Prologue` instance under
  the suite; each of 500 iterations draws up to 40 deltas (0.0 to 3.0) and a skip index (or none), runs
  `begin()`, records `stage_changed` and `finished`, and asserts the sequence is strictly increasing, ends at
  DONE, `finished` fired once and later calls change nothing. Also asserts `elapsed()` is 0.0 before `begin()`.

### Group I: `test_audio_hull_groan.gd` (AudioManager, 4 tests)

- `test_idle_manager_plays_nothing_and_returns_false` (Req 5.1)
- `test_running_manager_plays_and_counts_once` (Req 5.1, 5.2)
- `test_ending_manager_plays_nothing` (Req 5.1)
- `test_reset_clears_the_count` (Req 5.2)

### Group J: `test_day_line.gd` (optional task 8, 5 tests)

- `test_day_line_text_comes_from_prologue_info` (Req 19.1)
- `test_day_line_shows_after_the_card_when_the_prologue_played` (Req 19.1)
- `test_day_line_runs_four_seconds_then_the_hint_starts` (Req 19.1, 19.2)
- `test_no_day_line_without_the_prologue` (Req 19.3)
- `test_day_line_fits_at_both_sizes` (Req 19.4)

### Group K: existing tests and helpers that change

| File | Change | Why |
| --- | --- | --- |
| `game/tests/stalker_smoke_base.gd` | `_spawn_day1(with_card: bool = false, with_prologue: bool = false)` sets `show_prologue` to `with_prologue` before `add_child`; `_spawn_manual(with_card = false, with_prologue = false)` and `_restart_scene(old, with_card = false, with_prologue = false)` pass both on | Every stalker, door, quirk and controls-card suite inherits it. With the prologue open the actors are disabled and `_process` is gated |
| `game/tests/test_day1_smoke.gd` | `_spawn_scene` sets `show_prologue` to false next to `auto_restart` | Same reason |
| `game/tests/test_audio_smoke.gd` | `_spawn_day1` sets `show_prologue` to false next to `auto_restart` | Same reason, and the audio must start in `_ready()` as before |

Checked and not changed: `test_main_scene.gd` (it does not `add_child` the scene, so `_ready()` does not run),
`test_controls_card_scene.gd` and `test_controls_card_properties.gd` (they spawn through `_spawn_manual(true)`, so
`with_prologue` stays false and the card opens at once, as before), `test_quirk_panel_scene.gd` (the hint tests
keep working because the helper turns the prologue off), and every other suite that inherits the base.

### Not automated

The look of the shot (colours, framing, whether it reads as a ship), the sound of the groan against the
ambience, audio unlock in a real browser, pointer lock, the console and the frame rate. They are rows E in the
browser checklist and stay NOT VERIFIED until the user reports.

## Steering and Requirements Compliance

- **Addon independence** (`tech.md`): no addon file changes. The shot uses the addon's shader and node as a
  plain user. `test_addon_boundary.gd` keeps passing.
- **Two autoloads only.** `PrologueInfo` and `SinkingMath` are plain classes; Prologue_Seen is a static var.
- **Signals between nodes:** `opened`, `began`, `stage_changed`, `reveal_started`, `finished`.
- **Static typing, functions under 40 lines, `@onready`, underscore for private members, Input Map only, `delta`
  for timers:** followed above. The click is read as a mouse button event, as `_handle_capture` does; Esc is the
  built-in `ui_cancel`.
- **PS1 fidelity.** The shot is drawn by the PS1 pipeline: vertex snap, affine warp, Gouraud lighting (the
  surface shader uses `vertex_lighting`), depth cueing, 320x240 render, dither, 15-bit quantize. Z-sorting is
  not emulated, the same documented limit as the game.
- **Testing steering.** Pure logic (`PrologueInfo`, `SinkingMath`, the matcher, the counter) is tested before a
  scene uses it; property tests use fuzzers, seed 42, 500 iterations.
- **Security.** No `user://`, no network, no analytics, no new addon, no MCP server, no dependency. The name
  scan reads files read-only under `res://lost_souls/`.
- **Structure.** New files sit in the existing `ui/` and `level/` folders; tests in `tests/`; the reference doc
  in `docs/`.

| Requirement | Design element |
| --- | --- |
| 1 (one source) | `PrologueInfo`, Group A, Property 2 |
| 2 (title, audio unlock) | `Prologue.open/begin`, `_ensure_audio_started`, `_bind_audio`, Groups F, G |
| 3 (the shot) | `SinkingShot`, the triangle table, Group D, Property 12 |
| 4 (motion) | `SinkingMath`, Group C, Properties 3 to 8 |
| 5 (sound) | `AudioManager.play_hull_groan`, `Prologue._play_groan_once`, Groups G, I |
| 6 (text) | `TEXT_LINES`, `line_alpha`, `lines_alpha`, `day_alpha`, `black_alpha`, Group A, Properties 9, 10 |
| 7 (hand-off, card guard) | `_open_card_or_hint`, `_card_guard_s`, Group F |
| 8 (skip) | `_handle_prologue_input`, `skip`, `_finish`, Property 2, Group F |
| 9 (once per session) | `static var _prologue_seen`, `reset_prologue_seen`, Group F |
| 10 (the game waits) | `_pause_actors`, `_hide_corridor`, `_process` gate, Property 1, Group G |
| 11 (PS1 in a second viewport) | `VIEWPORT_SCENE`, `own_world_3d`, `_apply_fog`, `_show_corridor`, Group G |
| 12 (fiction) | Group B |
| 13 (reference doc) | the doc content above, task 1.1 |
| 14 (layout) | `Prologue.tscn`, Group E |
| 15 (seams) | `show_prologue`, Group K |
| 16 (scope) | edit list, final diff check in task 7 and task 11 |
| 17 (web) | tasks 9 and 11 |
| 18 (docs) | task 10 |
| 19 (optional Day_Line) | task 8, Group J |
