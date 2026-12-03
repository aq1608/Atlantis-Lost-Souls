# Design Document

## Overview

> **Superseded by prologue-sound task 14 (change request: deck shot, lightning strike and upright sinking).** The opening shot is now 20 s: a 6 s deck shot, a hard cut, the exterior with a lightning strike at 7.5 s and an upright sinking (no roll, list or capsize) from 8.0 s to 16.0 s. `SINKING_S` is 20.0, `TEXT_S` stays 17.0 and `TOTAL_S` is 37.0. Text line 2 reads "The night she sank, all crew were trapped within." Every 12 s, capsize and roll value below, and Requirements 20 and 21, are kept as history. See `.kiro/specs/prologue-sound/` (task 14).

`prologue` adds an intro before the Day 1 corridor: a title screen, a 12 second 3D shot of the ship capsizing
and sinking into a drowned city (reworked by Requirement 20; see "Capsize rework" below), a 12 second text screen, then the existing controls card. It adds four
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
- **Triangle cap 800.** The first build measured 480. The capsize rework raises the cap to the user's allowance
  of 800; the per-group table in "Capsize rework" totals 790.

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
    SINKING --> TEXT : elapsed 12.0 s
    SINKING --> DONE : click or Esc skip
    TEXT --> DONE : elapsed 24.0 s
    TEXT --> DONE : click or Esc skip
    DONE --> [*] : finished emitted once
```

### Timeline

> **Sinking-shot rows amended by "Camera and timing pass" below** (Requirement 21): the list starts at 2.0, the
> flicker and the groan are at 5.0 (the fast roll start), the fast roll runs 5.0 to 8.0 with the hull partly above
> the water, the hull is under by 9.8, the camera crosses the surface at 8.5 and the fog lifts from 9.0. The text
> stage rows (12.0 to 24.0) are unchanged.

| Time since the Title_Click | What happens |
| --- | --- |
| 0.0 | Stage SINKING. The shot is created. Audio has just started on the click. |
| 0.0 to 3.0 | Night. The ship rides at anchor and rocks 1 to 2 degrees. |
| 3.0 to 6.0 | The ship lists slowly to about 20 degrees. The rock fades out by 4.0. |
| 5.5 to 6.0 | The window lights flicker and go out deck by deck, lowest deck first. |
| 6.0 | `AudioManager.play_hull_groan()` once, at the start of the fast roll. |
| 6.0 to 8.0 | Fast roll from 20 to about 100 degrees. The ship also sinks (to about 4 m below the surface), foam sprays at the waterline (until 8.5). |
| 7.5 | Underwater: bubbles start, fog turns to dark blue murk, the camera follows the ship down. |
| 8.0 to 11.0 | The ship sinks on its side to `SHIP_REST_Y` and pitches to its resting tilt. |
| 9.0 to 12.0 | The fog thins and the ship and the drowned city appear from the murk. |
| 11.0 to 12.0 | Hold: the hull rests, tilted and partly buried, among the columns and blocks. |
| 12.0 | Stage TEXT. The shot is freed. |
| 12.0, 14.0, 16.0, 18.0, 20.0 | Lines 1 to 5 begin fading in (0.5 s each). |
| 20.0 to 23.0 | The last line is held for 3.0 s (from its start). |
| 23.0 to 24.0 | DAY 1 fade: lines fade out (0.5 s), "DAY 1" fades in and out, the black fades to clear, the corridor viewport is shown behind. |
| 24.0 | Stage DONE. The Controls_Card opens (or the hint starts). |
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
	"The night she overturned, all crew were trapped within.",  # superseded by prologue-sound task 14: "The night she sank, all crew were trapped within."
	"You wake to find yourself a soul.",
	"Seven days to find out what happened",
	"Before your soul gets trapped in the Atlantis forever...",
]

const SINKING_S: float = 12.0  # 8.0 before the capsize rework (Requirement 20); 20.0 since prologue-sound task 14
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

> **Superseded by "Capsize rework" below** for every motion, camera, fog, bubble and cap value in this block
> (history of the first build: 180 degree flip, 8 s, cap 480). The names `clamp_time`, `smoother`, `pose`,
> `camera_pose`, `fog_near` and `fog_far` stay.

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

> **Superseded by the per-group table in "Capsize rework" below** (cap 800, total 790). This table is the first
> build's 480.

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

## Capsize rework (Requirement 20)

> Superseded by prologue-sound task 14: the roll, the list, the capsize, the 12 s timeline and the 790 triangle table are history; the exterior is now upright and 20 s long, with a separate deck shot.

This section replaces the first build's motion, camera, fog, bubble, geometry and budget values. Everything
else in this design stands. Every value below is a starting value; the tests assert relations, so tuning stays
free as long as a relation holds. Files touched: `prologue_info.gd` (one constant), `sinking_math.gd`,
`sinking_shot.gd`, `sinking_shot.tscn` (only if a node is added), and `prologue.gd` (one constant,
`FOG_COLOR`, darkened to `Color(0.01, 0.03, 0.08)`). No other file under `game/lost_souls/` changes. The addon
is untouched.

### Timeline constants (`SinkingMath`)

| Constant | Value | Meaning |
| --- | --- | --- |
| `LIST_START_S` | 3.0 | The list begins; roll leaves 0.0 |
| `ROCK_END_S` | 4.0 | The rock has faded to 0.0 |
| `FLICKER_START_S` | 5.5 | First deck light starts to flicker |
| `LIGHTS_OUT_S` | 6.0 | Every deck light is out |
| `FAST_ROLL_START_S` | 6.0 | The list ends (about 20 degrees); the fast roll begins; also `GROAN_S` |
| `ROLL_END_S` | 8.0 | The roll reaches about 100 degrees |
| `FOAM_END_S` | 8.5 | The foam is gone |
| `UNDERWATER_S` | 7.5 | The camera crosses the surface; bubbles begin to emit |
| `FOG_REVEAL_START_S` | 9.0 | The last three seconds: fog thins |
| `SETTLE_S` / `HOLD_START_S` | 11.0 | The ship is at rest; the hold begins |
| `SURFACE_Y` / `SEABED_Y` | 0.0 / -26.0 | Heights in metres |
| `SHIP_LENGTH_M` / `SHIP_BEAM_M` | 28.0 / 4.0 | Ratio 7 |
| `SHIP_EXTENT_M` | 6.0 | Highest point of the superstructure in the ship's frame |
| `SHIP_BURY_M` | 2.5 | How far the lowest point is below the seabed at rest |
| `SHIP_REST_Y` | `SEABED_Y + SHIP_EXTENT_M - SHIP_BURY_M` (-22.5) | Rest height |
| `LIST_MAX_RAD` / `ROLL_FINAL_RAD` | `deg_to_rad(20)` / `deg_to_rad(100)` | Roll targets |
| `PITCH_REST_RAD` | `deg_to_rad(10)` | Resting tilt, bow down |
| `ROCK_AMPLITUDE_RAD` | `deg_to_rad(1.5)` | Rock amplitude, period 2.5 s |
| `ROLL_SINK_M` | 4.0 | Height lost during the fast roll (at least `SHIP_BEAM_M`) |
| `CAMERA_MAX_SPEED` | 15.0 | Metres per second, the restated continuity bound (30.0 before) |
| `CAMERA_FOV_DEG` | 60.0 | Vertical field of view of the shot camera |
| `BUBBLE_COUNT` | 24 | 16 from the hull, 8 from the funnel |
| `FOAM_COUNT`, `VILLAGE_COUNT` | 5, 14 | Quad counts (`VILLAGE_COUNT` lives in `SinkingShot`) |
| `WAVE_AMPLITUDE_M` | 0.4 | Bound of `wave_height` |
| `MAX_TRIANGLES` | 800 | The cap |

### `SinkingMath` functions (pure, no node, no `Tween`)

```gdscript
static func rock(t: float) -> float          # radians; ROCK_AMPLITUDE_RAD * sin(TAU * t / 2.5) * (1 - smoother(t - 3.0)); 0 from ROCK_END_S
static func roll(t: float) -> float          # monotone: 0 to LIST_START_S, smoother up to LIST_MAX_RAD at FAST_ROLL_START_S,
                                             # then smoother up to ROLL_FINAL_RAD at ROLL_END_S, held after
static func pitch(t: float) -> float         # 0 to ROLL_END_S, smoother up to PITCH_REST_RAD at SETTLE_S, held
static func ship_y(t: float) -> float        # 0 to FAST_ROLL_START_S; smoother to -ROLL_SINK_M at ROLL_END_S;
                                             # smoother to SHIP_REST_Y at SETTLE_S; held. Never rises.
static func ship_transform(t: float) -> Transform3D   # basis: roll+rock about X, -pitch about Z; origin (0, ship_y, 0)
static func deck_light(deck: int, t: float) -> float  # 1.0 before the deck's flicker, a square flicker, 0.0 after
static func deck_out_time(deck: int) -> float         # FLICKER_START_S + (deck + 1) * 0.5 / DECK_COUNT; deck 0 is the lowest
static func lights_on(t: float) -> bool               # t < FLICKER_START_S
static func camera_pose(t: float) -> Dictionary       # {"position", "target"} from CAMERA_KEYS, smoother between keys
static func fog_near(t: float) -> float
static func fog_far(t: float) -> float
static func bubble_emit_time(i: int) -> float         # UNDERWATER_S + 0.15 * i
static func bubble_origin(i: int) -> Vector3          # ship-local point: i < 16 along the hull, else the funnel top
static func bubble_world(i: int, t: float) -> Vector3 # ship_transform(emit) * origin + up * BUBBLE_RISE_MPS * (t - emit) + sway
static func bubble_size(i: int) -> float              # 0.1 .. 0.3
static func bubble_scale(i: int, t: float) -> float   # 0.0 before emission and above SURFACE_Y; 1.0 otherwise
static func foam_scale(i: int, t: float) -> float     # 0.0 outside FAST_ROLL_START_S .. FOAM_END_S; a bump inside
static func foam_position(i: int, t: float) -> Vector3  # on the waterline along the ship length, world space
static func wave_height(x: float, z: float, elapsed: float) -> float  # mirror of the sea shader wave
static func pose(t: float) -> Dictionary  # keys: roll, rock, pitch, ship_y, camera_position, camera_target
```

`roll` has no rock term, so it stays monotone; the shot rotates the ship by `roll + rock`. Bubble positions
have no camera argument, so they are in world space by construction.

**Camera keys** (time, position, target; ship at the origin, long axis X; the camera is 30 to 40 m away and
3 to 5 m above the water at the start):

| t | position | target |
| --- | --- | --- |
| 0.0 | (8, 4, 36) | (0, 2, 0) |
| 6.0 | (8, 3.5, 34) | (0, 1, 0) |
| 8.0 | (8, -2, 30) | (0, -3, 0) |
| 11.0 | (6, -19, 24) | (0, -22.5, 0) |
| 12.0 | held | held |

Segment peak speed is below 12 m/s (the segment 8.0 to 11.0 moves about 18 m in 3 s, peak 1.875 times the mean),
under `CAMERA_MAX_SPEED`. At 37 m with a 60 degree vertical field of view at 16:9, the visible width is about
77 m, so the 28 m ship fills about 36 percent of the frame width.

**Fog keys** (time, near, far): (0, 30, 160), (6, 30, 160), (7.5, 3, 32), (9, 3, 32), (12, 4, 80). The night
haze is thin above water, the murk is dark blue under it, and from 9.0 the far distance grows from 32 to 80, past
the camera distance to the farthest city point (about 40 m), so the ship and the city appear from the murk.

### The Sea_Material (inline shader, no new file)

The water plane cannot use `ps1_surface.gdshader`, which has `cull_back` and no wave. `SinkingShot` holds the
shader as a `const SEA_SHADER_CODE: String` and creates `Shader.new()` from it in `_build_water()`. It reads the
same global uniforms as the addon (`ps1_snap_enabled`, `ps1_snap_resolution`, `ps1_fog_*`) and copies the addon's
snap and fog lines unchanged, so the toggles keep working live. The addon is not edited. This is the one
exception to Requirement 3.9, and a test pins the exception to the sea material alone.

```glsl
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, fog_disabled;
global uniform bool ps1_snap_enabled; // ... the other five globals, as in ps1_surface.gdshaderinc
uniform float elapsed = 0.0;          // set by SinkingShot.set_time(); no TIME, so the shot is deterministic
uniform vec4 albedo_color : source_color = vec4(0.30, 0.38, 0.46, 1.0);   // lighter blue-grey than the sky
uniform vec4 moon_color : source_color = vec4(0.62, 0.70, 0.78, 1.0);
uniform vec2 moon_dir = vec2(-0.5, -0.85);   // horizontal direction toward the Moon light
varying float fog_amount;
varying vec2 world_xz;
// vertex(): VERTEX.y += amp * (sin(VERTEX.x * 0.21 + elapsed * 0.9) + sin(VERTEX.z * 0.17 + elapsed * 0.7)) * 0.5;
//           then the addon's clip-space snap and fog_amount lines.
// fragment(): moon band = smoothstep over abs(dot(world_xz normalised, perpendicular of moon_dir)) so a bright
//             strip runs toward the Moon; ALBEDO = mix(albedo_color, moon_color, band) * (1 - fog_amount);
//             EMISSION = ps1_fog_color.rgb * fog_amount;
```

`SinkingMath.wave_height` is the same formula in GDScript with `amp = WAVE_AMPLITUDE_M`, so a test can bound it.
The plane is 400 m square, `subdivide_width = 5` and `subdivide_depth = 5`, which is 6 by 6 cells and 72 triangles.
Seen from underwater, the double-sided plane is a bright rippling ceiling because the same material has no cull
and a brighter albedo than the murk.

### Ship, cliffs and village (geometry in `SinkingShot`)

- **Ship** (long axis X, bow at +X, length 28 m, beam 4 m): hull box (24 x 2.6 x 4) in dark navy, bow prism, four
  white deck boxes stacked above (18, 15, 12 and 8 m long, 0.9 m tall, narrowing), one `MultiMeshInstance3D` of
  window quads per deck (five per side, both sides, so 10 instances per deck, 4 decks), one `MultiMeshInstance3D`
  of five orange lifeboat boxes on the lower deck edge, one funnel cylinder (6 segments, rings 1) and one thin mast
  box. Each deck's window multimesh has its own `ShaderMaterial`, so `set_time()` can set that material's
  `albedo_color` from `deck_light(d, t)` between warm dim and dark. No per-instance colour is needed.
- **Colours** (night, desaturated, all channels at most 0.85): hull navy (0.05, 0.08, 0.18), decks (0.62, 0.64,
  0.68), lifeboats (0.62, 0.30, 0.10), funnel (0.10, 0.12, 0.20), windows lit (0.70, 0.52, 0.24) and out
  (0.03, 0.03, 0.04), foam (0.80, 0.84, 0.88), cliff base (0.04, 0.05, 0.07) and top (0.12, 0.14, 0.18), village
  (0.70, 0.50, 0.22), stone, seabed and bubble as before but darker.
- **Cliffs**: four stacks of two boxes behind the ship along an arc, each with its own yaw and height; the lower box
  uses the base colour, the upper the lighter top colour.
- **Village**: 14 small warm quads in one `MultiMeshInstance3D`, placed along the top edge of the upper cliff
  boxes. They are unshaded-looking bright albedo quads; the shot contains no `OmniLight3D` and no `SpotLight3D`.
- **Horizon**: one thin quad (about 400 x 1.2 m) at the far edge of the sea plane.
- **Foam**: five white quads in one `MultiMeshInstance3D`, positioned by `foam_position` and scaled by
  `foam_scale`, so they show only from 6.0 to 8.5.
- **Bubbles**: 24 quads in one `MultiMeshInstance3D`, transformed by `bubble_world` and `bubble_size`, billboarded
  toward the camera by the shot (the position stays in world space).

### Per-group triangle table (cap 800, total 790)

Counting rule, unchanged: BoxMesh 12, PrismMesh 8, QuadMesh 2, PlaneMesh `2 x (sub+1)^2`, CylinderMesh with
`rings = 1` and 6 radial segments 36 (read from the mesh arrays by the guard test).

| Group | Pieces | Triangles each | Group total |
| --- | --- | --- | --- |
| ship | hull box (1), bow prism (1) | 12, 8 | 20 |
| superstructure / decks | deck boxes (4) | 12 | 48 |
| lifeboats | boxes (5) | 12 | 60 |
| funnel / mast | funnel cylinder (1), mast box (1) | 36, 12 | 48 |
| windows | quads: 4 decks x 5 per side x 2 sides = 40 | 2 | 80 |
| cliffs | boxes (8) | 12 | 96 |
| ground | seabed plane (1) | 2 | 2 |
| water plane + foam | sea plane 6 x 6 cells (72), horizon quad (2), foam quads (5 x 2 = 10) | | 84 |
| village lights | quads (14) | 2 | 28 |
| city | column cylinders (5) 180, stone boxes (8) 96 | | 276 |
| bubbles | quads (24) | 2 | 48 |
| **Total** | | | **790** |

The cap is `MAX_TRIANGLES = 800`; the margin is 10. If the measured total is above 800, cut in this order and
stop as soon as it fits: (1) cliff boxes 8 to 5 (saves 36), (2) water subdivision 5 to 3 (saves 40), (3) village
lights 14 to 10 (saves 8), (4) bubbles 24 to 20 (saves 8). The ship, its decks, windows, lifeboats, funnel and
mast, and the city (five columns, eight blocks) are not cut. The guard test counts real arrays, so these numbers
are checked, not assumed, and the table is corrected in task 12.3 if a measured group differs.

### Tests replaced (by file and name; none is weakened)

`test_sinking_math.gd` (12 old tests, 20 new; maximum 20 public methods):

| Old test | Replaced by |
| --- | --- |
| `test_roll_never_decreases_and_is_clamped` | same name, new bounds (0 to 110 degrees, 90 to 110 at the end) |
| `test_roll_is_zero_before_heel_and_pi_after_roll_end` | `test_roll_is_zero_before_the_list_and_ends_near_100_degrees` |
| `test_ship_never_rises_and_rests_below_the_surface` | `test_ship_never_rises_and_is_falling_during_the_fast_roll` |
| `test_pose_holds_for_the_last_second` | same name, new keys |
| `test_duration_is_between_7_5_and_8_5_seconds` | `test_duration_is_twelve_seconds` |
| `test_camera_moves_without_jumps` | same name, bound 15 m/s |
| `test_camera_starts_above_and_ends_below_the_water` | same name, plus 3 to 5 m high and 30 to 40 m away |
| `test_fog_thins_and_near_stays_below_far` | `test_fog_reveals_the_city_in_the_last_three_seconds` |
| `test_bubbles_rise_and_hide_before_underwater` | `test_bubbles_are_world_space_and_rise` |
| `test_groan_time_is_inside_the_roll` | `test_groan_starts_the_fast_roll` |
| `test_ship_rests_among_the_city` | `test_ship_rests_tilted_partly_buried_among_the_city` |
| `test_pose_is_pure` | same name |

New: `test_list_reaches_about_20_degrees_before_the_fast_roll`, `test_rocking_stays_within_2_degrees_and_stops`,
`test_camera_follows_the_ship_and_keeps_it_in_frame`, `test_ship_fills_about_a_third_of_the_frame_at_the_start`,
`test_lights_are_on_before_and_off_after_the_flicker`, `test_lights_go_out_deck_by_deck_within_half_a_second`,
`test_bubble_count_is_between_20_and_30_and_sizes_are_small`, `test_foam_only_during_the_roll` and
`test_wave_is_bounded_and_pure`.

`test_sinking_shot.gd` (11 old tests, 20 new):

| Old test | Replaced by |
| --- | --- |
| `test_total_triangles_within_the_cap` | same name, cap 800 |
| `test_group_triangles_within_the_table` | same name, the per-group table above |
| `test_counter_counts_each_primitive_exactly` | same name |
| `test_counter_is_additive_over_multimesh_instances` | same name |
| `test_only_primitive_meshes_and_no_imported_assets` | same name |
| `test_every_material_uses_the_ps1_surface_shader` | `test_every_material_uses_the_ps1_surface_shader_except_the_sea` |
| `test_set_time_applies_the_pose` | same name (rotation.x equals roll plus rock, rotation.z equals minus pitch) |
| `test_shot_has_its_own_camera_light_and_environment` | same name, plus exactly one `Light3D` (the Moon) |
| `test_drowned_city_is_complete` | same name |
| `test_cliff_ring_has_five_blocks` | `test_cliffs_are_irregular_and_graded` |
| `test_no_animation_nodes_and_no_tween_in_the_script` | same name |

New: `test_water_plane_is_double_sided_with_a_wave_shader`, `test_sea_shader_uses_the_elapsed_uniform_and_the_snap`,
`test_ship_has_four_decks_and_windows_on_every_deck`, `test_ship_is_long_and_narrow_with_funnel_mast_and_lifeboats`,
`test_lights_go_out_per_deck`, `test_foam_quads_only_during_the_roll`, `test_bubbles_in_world_space`,
`test_village_lights_on_the_rim_without_omni_lights` and `test_ps1_surface_shader_global_is_unchanged`.

Other tests that change: `test_prologue_info.gd` (`test_timing_constants_and_text_total`,
`test_stage_at_boundaries_and_negative_time`; literals 8.0, 7.999, 19.999, 20.0 become 12.0, 11.999, 23.999,
24.0, and `TOTAL_S` 24.0). `test_prologue_flow_view.gd` (`test_hull_groan_requested_once_during_the_roll`, which steps `SinkingMath.GROAN_S`) and the flow, gating and gating_view tests read `SinkingMath` and `PrologueInfo`
constants, so they pass without edit unless a literal time is found; task 12.5 greps and fixes any literal.
`test_controls_card_scene.gd` mentions 1.75 s for the controls card countdown, which is unrelated and stays.

## Camera and timing pass (Requirement 21)

This section amends the "Capsize rework" values for the camera, the times, the sink depth, the sea underside and
the optional sky and cliffs. Everything not named here stands. No new geometry is added, except the optional
star quads. Files touched: `sinking_math.gd`, `sinking_shot.gd` (the sea shader string, and the optional star and
cliff placement), three new test files and edits to the time-sensitive lines of the existing sinking tests. The
addon, `prologue_info.gd` and `prologue.gd` are not touched.

### Frame of reference (stated once, used by every test)

- The ship's long axis is the world X axis and its **bow points along +X** (`BOW_DIRECTION = Vector3.RIGHT`). The
  beam axis is the world Z axis (`BEAM_AXIS = Vector3.BACK`). The ship is at the origin.
- `ship_transform(t)` rotates by `roll + rock` about X. Rotating about +X by a positive angle turns the ship's up
  axis `(0, 1, 0)` into `(0, cos, sin)`, so the **roll sign is positive and the superstructure tips toward +Z**
  (`ROLL_TOWARD_SIGN = +1.0`). The keel goes the other way, to -Z, and rises as the roll passes 90 degrees.
- The camera is therefore on the **+Z side** (the side the ship rolls toward) and on the +X side (off the bow).
  Seen from the camera looking toward the origin, the bow points to the right and toward the viewer, the stern
  recedes to the left, and the superstructure leans toward the viewer as it rolls while the keel lifts on the far
  side.

### Timeline constants (changed values; `SinkingMath`)

| Constant | Before | After | Meaning |
| --- | --- | --- | --- |
| `LIST_START_S` | 3.0 | 2.0 | The list begins; the roll leaves 0.0 |
| `ROCK_END_S` | 4.0 | 2.0 | The rock is 0.0 from here (rock to 2 s) |
| `FAST_ROLL_START_S` | 6.0 | 5.0 | The list reaches about 20 degrees; the fast roll begins; also `GROAN_S` |
| `FLICKER_START_S` | 5.5 | 5.0 | Equal to `FAST_ROLL_START_S` |
| `LIGHTS_OUT_S` | 6.0 | 5.5 | `FLICKER_START_S + 0.5`; `deck_out_time` formula unchanged |
| `ROLL_END_S` | 8.0 | 8.0 | About 100 degrees |
| `SURFACE_BREAK_S` | new | 8.0 | The hull is still partly above the water here; the final drop begins |
| `SUBMERGED_S` | new | 9.8 | The hull is fully below the surface by here (at least 9.5); drop of 1.8 s |
| `ROLL_SINK_M` | 4.0 | 0.5 | Height lost by the end of the fast roll, so the hull stays partly above water |
| `UNDERWATER_S` | 7.5 | 8.5 | The camera crosses the surface; murk starts; bubbles begin |
| `FOAM_END_S` | 8.5 | 9.5 | The foam follows the hull under |
| `FOG_REVEAL_START_S` | 9.0 | 9.0 | `SINKING_S - 3.0`: the reveal is the last 3 s of the 12 s shot |
| `SETTLE_S` / `HOLD_START_S` | 11.0 | 11.0 | Unchanged |
| `CAMERA_MAX_SPEED` | 15.0 | 15.0 | Restated: metres per second, the continuity bound |

`GROAN_S` stays `FAST_ROLL_START_S` (now 5.0). `rock(t)` becomes `ROCK_AMPLITUDE_RAD * sin(TAU * t / 2.5) *
(1 - smoother(t - 1.0))`, which is 0.0 from 2.0 and reaches 1.5 degrees near 0.6 s. `roll` keeps its shape with the
new times (smoother to 20 degrees over 2.0 to 5.0, smoother to 100 degrees over 5.0 to 8.0: about 6.7 degrees per
second against 26.7).

### Ship height and `hull_top_y`

```gdscript
const SHIP_HALF_LENGTH_M: float = 14.0
const SHIP_KEEL_Y_M: float = -1.3   # lowest point of the bounding box in the ship's frame
const BOW_DIRECTION: Vector3 = Vector3.RIGHT
const BEAM_AXIS: Vector3 = Vector3.BACK
const ROLL_TOWARD_SIGN: float = 1.0

## Highest world height of the eight corners of the ship's bounding box (x +-SHIP_HALF_LENGTH_M, y
## SHIP_KEEL_Y_M .. SHIP_EXTENT_M, z +-SHIP_BEAM_M / 2) under ship_transform(t). Conservative: the box is a
## little larger than the hull, so "partly above the water" is never reported too late.
static func hull_top_y(t: float) -> float
```

`ship_y(t)` keeps `0` before `FAST_ROLL_START_S` and a smoother to `-ROLL_SINK_M` at `ROLL_END_S`. From
`ROLL_END_S` to `SETTLE_S` it falls from `-ROLL_SINK_M` to `SHIP_REST_Y` with `drop(u) = smoother(u) ^ 4`, where
`u = (t - ROLL_END_S) / (SETTLE_S - ROLL_END_S)`: a slow slide while the hull top is at the surface, then a
faster fall. Starting values, to be checked by the tests below and tuned if one fails: at 8.0 the roll is 100
degrees, the rock and the pitch are 0, the bounding box top is about 2.2 m above `ship_y`, so `hull_top_y(8.0)`
is about +1.7 m (partly above the water). At 9.0 the top is still about +2.2 m (the pitch ramp lifts the stern a
little, up to `14 * sin(pitch)`, which `hull_top_y` includes). The hull top reaches the surface at about 9.7 s and
is below it by `SUBMERGED_S` = 9.8, so the drop from `SURFACE_BREAK_S` takes about 1.7 s. The ship's peak sinking
speed is about 21 m/s near 10.5 s; only the camera position is bounded by `CAMERA_MAX_SPEED`, and the target
follows the ship exactly. If a relation fails, tune `ROLL_SINK_M` or the exponent, not the test.

### Camera keys (three-quarter view, replaces the table in "Capsize rework")

The camera is 45 degrees from the bow direction: its horizontal offset from the ship axis is `(x, z)` with
`x = z`. At the start it is 35.4 m away horizontally (35.6 m in 3D) and 4 m above the water.

| t | position | target | Note |
| --- | --- | --- | --- |
| 0.0 | (25, 4, 25) | (0, 2, 0) | Bearing 45.0 degrees, 4 m high |
| 6.0 | (25, 3.5, 24) | (0, 1, 0) | Bearing 43.8 degrees |
| 8.0 | (24, 3, 23) | (0, -0.5, 0) | Target equals the ship position `(0, ship_y(8), 0)` |
| 9.0 | (22, -3, 21) | follows the ship | Camera has crossed the surface near 8.5 |
| 11.0 | (18, -16, 18) | follows the ship | Bearing 45.0 degrees; 6.5 m above the target, 25.5 m away |
| 12.0 | held | held | |

The position is a smootherstep between keys. From `ROLL_END_S` the target is `Vector3(0, ship_y(t), 0)` exactly
(not keyed), so the camera follows the sinking ship whatever its speed. The bound `CAMERA_MAX_SPEED = 15.0 m/s`
holds: the segment lengths are 1.4 m (0 to 6 s), 1.5 m (6 to 8 s), 6.6 m (8 to 9 s, peak 12.4 m/s) and 13.9 m (9 to
11 s, peak 13.1 m/s), each at most 1.875 times its mean speed. Every key has a bearing between 43.8 and 45.0
degrees and a positive Z offset, so criteria 21.2 and 21.3 hold at every `t`.

Framing at the start: the ship's width as seen from the camera is `SHIP_LENGTH_M * sin(bearing) + SHIP_BEAM_M *
cos(bearing)` = 28 * 0.707 + 4 * 0.707 = 22.6 m; at 35.6 m with a 60 degree vertical field of view at 16:9 the
visible width is 73 m, so the ship fills about 31 percent of the frame width (the existing 0.25 to 0.45 band; the
test formula is updated to the projected width).

**Fog keys** become (0, 30, 160), (8.0, 30, 160), (8.5, 3, 32), (9.0, 3, 32), (12.0, 4, 80). The murk starts as the
camera crosses the surface and the far distance grows from 32 to 80 over the last 3 seconds (the reveal), past the
camera distance to the farthest city point (the camera is 30 to 40 m from it).

### The sea underside (Requirement 21.16)

The Sea_Material is double-sided (`cull_disabled`), so seen from below the surface its back face showed the moon
band as a bright wedge. The fragment function gains a `FRONT_FACING` branch:

```glsl
uniform float back_face_dim : hint_range(0.0, 1.0) = 0.25;   // BACK_FACE_DIM, at most 0.35
// fragment():
float band = FRONT_FACING ? moon_band : 0.0;                  // no moon band on the underside
vec3 base = FRONT_FACING ? albedo_color.rgb : albedo_color.rgb * back_face_dim;
ALBEDO = mix(base, moon_color.rgb, band) * (1.0 - fog_amount);
EMISSION = ps1_fog_color.rgb * fog_amount;
```

`SinkingShot` holds the constant `BACK_FACE_DIM: float = 0.25` and writes it into the `back_face_dim` uniform. The
front face is unchanged. The test reads `SEA_SHADER_CODE` and checks for `FRONT_FACING`, a branch that gives the band
zero on the back face, and `back_face_dim` (value at most 0.35). The windowed render check measures the result:
the mean luminance of the top third of the frames at 9, 10 and 12 s must be at most
`UNDERWATER_TOP_LUMINANCE_MAX = 0.15` (the report also prints the previous render's `frame_8.png` top third, from
`$env:TEMP\prologue_smoke`, when the file exists, so the drop can be seen as a ratio).

### Optional: stars and cliffs at three distances (Requirement 21.18 to 21.19)

Built only if quick; the task is its own sub-task and can be removed without touching any other.

- **Cliffs.** The eight existing boxes are repositioned only: four stacks on an arc on the side of the ship away
  from the camera (centre direction `(-1, 0, -1)`, within 40 degrees of it, so they are in view from the camera
  at 0.0 s). Stack distances from the ship axis: one at 55 m, two at 80 m, one at 110 m (three distances, a spread of
  55 m). Box sizes, yaws, heights and colours stay as built. The village quads stay on the top edges of the upper
  boxes, so they move with the stacks (the existing "within 1 m of the cliff top" relation still holds). The
  farthest stack is 145 m from the camera, inside the above-water fog far (160) and the camera far plane (200).
- **Stars.** `STAR_COUNT = 5` quads (`QuadMesh`, 1.0 m, material from the existing night colour list, channel at
  most 0.85) in one `MultiMeshInstance3D` named `Stars`, at a horizontal radius of 45 m from the ship axis, within
  30 degrees of the same away direction, each with an elevation angle from the camera at 0.0 s that is between 8
  and 20 degrees and at least 2 degrees above the elevation of every cliff top, facing the camera. Fixed
  positions, no randomness. Underwater the fog hides them.
- **Triangle table.** Stars add 5 x 2 = 10 triangles: the per-group table gains the row `stars | quads (5) | 2 | 10`
  and the total becomes **800** of cap 800 (no margin). If the measured total is above 800, build 3 stars (6
  triangles, total 796). The cut order of the capsize table does not change.

### Tests for the pass (by file; none is weakened)

`test_sinking_math.gd` (20 tests, the gdlint maximum, no new test): edit only the time and sink-depth lines.
`test_rocking_stays_within_2_degrees_and_stops` uses `ROCK_END_S` and `LIST_START_S`, so it follows the constants;
`test_ship_never_rises_and_is_falling_during_the_fast_roll` drops the `<= -SHIP_BEAM_M` assertion (replaced by the
partly-above-water test below) and keeps "never rises" and "`ship_y(ROLL_END_S)` below `ship_y(FAST_ROLL_START_S)`";
`test_ship_fills_about_a_third_of_the_frame_at_the_start` uses the projected width of the formula above;
`test_camera_moves_without_jumps` keeps the bound 15 m/s; `test_lights_...` and `test_groan_starts_the_fast_roll`
read the constants; `test_bubble_count_is_between_20_and_30_and_sizes_are_small` is unchanged.

New `test_sinking_camera_timing.gd` (7 tests, Properties 16 and 17):

| Test | What it checks |
| --- | --- |
| `test_frame_constants_state_bow_and_roll_sign` | `BOW_DIRECTION == +X`, `BEAM_AXIS == +Z`, `ROLL_TOWARD_SIGN == 1.0`, and the up axis of `ship_transform(ROLL_END_S)` has a Z component with the sign of `ROLL_TOWARD_SIGN` |
| `test_camera_is_three_quarter_off_the_bow` | for every `t` the bearing from `BOW_DIRECTION` is between 40 and 50 degrees; at 0.0 the distance is 30 to 40 m and the height 3 to 5 m; height 3 to 5 m until `SURFACE_BREAK_S` |
| `test_camera_is_on_the_roll_toward_side` (Property 16) | for every `t` the sign of the camera's Z offset equals the sign of the Z component of the ship's rolled up axis at `ROLL_END_S` and equals `ROLL_TOWARD_SIGN`; the X offset is positive |
| `test_key_times_follow_the_request` | `LIST_START_S == 2`, `ROCK_END_S == 2`, `FLICKER_START_S == GROAN_S == FAST_ROLL_START_S`, `SURFACE_BREAK_S == 8`, `SUBMERGED_S >= 9.5`, `FOG_REVEAL_START_S == SINKING_S - 3`, roll at `FAST_ROLL_START_S` within 2 degrees of 20, roll at `ROLL_END_S` between 90 and 110 |
| `test_hull_is_partly_above_the_water_at_8_seconds` (Property 17) | `hull_top_y(SURFACE_BREAK_S) > SURFACE_Y`; `hull_top_y(t) > SURFACE_Y` for every `t` from `FAST_ROLL_START_S` to `SURFACE_BREAK_S` |
| `test_final_drop_takes_at_least_one_and_a_half_seconds` (Property 17) | scan in 0.05 s steps: the first `t >= SURFACE_BREAK_S` with `hull_top_y(t) <= SURFACE_Y` is at least `SURFACE_BREAK_S + 1.5` and at most `SUBMERGED_S`; `hull_top_y(t) <= SURFACE_Y` for every `t` from `SUBMERGED_S`; `ship_y` falls through the whole drop |
| `test_camera_speed_is_bounded_and_follows_the_ship` | `CAMERA_MAX_SPEED == 15.0`; the step bound at 0.05 and 0.25 s; the target equals `(0, ship_y(t), 0)` from `ROLL_END_S`; the camera is below `SURFACE_Y` from `UNDERWATER_S + 0.5` |

New `test_sinking_sea_underside.gd` (3 tests, examples): `test_sea_shader_has_the_back_face_branch` (code contains
`FRONT_FACING`, the band is zero on the back face, `back_face_dim` present), `test_back_face_dim_is_at_most_035`
(`SinkingShot.BACK_FACE_DIM <= 0.35` and the material uniform equals it) and
`test_front_face_still_has_the_moon_band` (the front branch keeps `moon_color`).

Optional `test_sinking_sky_and_cliffs.gd` (4 tests): `test_cliffs_at_three_or_more_distances` (eight boxes, four
stacks, at least three distinct distances, spread at least 40 m, on the away side), `test_cliffs_in_view_at_the_start`
(each stack within 40 degrees of the look direction at 0.0 s), `test_stars_above_the_cliffs_and_counted` (five quads,
elevation 8 to 20 degrees and 2 degrees above every cliff top, channels at most 0.85) and
`test_triangle_table_with_stars` (stars 10, total at most 800). `test_sinking_shot.gd` keeps the cap test unchanged;
if stars are built, its `test_group_triangles_within_the_table` gains the `stars` group (a one-line table edit) and
`triangle_counts()` returns twelve groups.

Tests that read `SinkingMath` and `PrologueInfo` constants (`test_prologue_flow*.gd`, `test_prologue_gating*.gd`,
`test_prologue_properties.gd`, `test_prologue_layout.gd`, `test_day_line.gd`) are grepped for a literal time in
task 13.5; the groan test steps `GROAN_S`, so it follows the new 5.0.

### Windowed render check (reported, not asserted by a test)

A smoke script outside the repo renders `shot.set_time(t)` for t in 0, 2, 4, 6, 8, 9, 10 and 12 s through the
addon viewport with the real renderer, into the **new** folder `$env:TEMP\prologue_smoke_cam` (the previous
`$env:TEMP\prologue_smoke` is left alone; no PNG enters the repo). The report lists, per frame, the mean luminance;
for frame 0 the bow side (bow pixels sit right of the ship's centre column and nearer the viewer, written as a short
description of what the frame shows, since this is a measurement and not an art review); for frame 8 the count of
hull-colour pixels above the horizon row (the horizon row is `camera.unproject_position` of a far point straight
ahead at the camera's height; hull colour is within 0.10 RGB distance of `HULL_COLOR` or the deck colour); and for
frames 9, 10 and 12 the top-third mean luminance against `UNDERWATER_TOP_LUMINANCE_MAX` and against the previous
render's `frame_8.png` top third. Expected: hull-colour pixels above the horizon at 8 s is above 0, and the three
top-third values are at most 0.15. If one fails, only a constant in `sinking_math.gd` (`ROLL_SINK_M`) or
`BACK_FACE_DIM` in `sinking_shot.gd` is tuned, in one fix commit, and the render is repeated once.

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

### Property 3: The roll never decreases, is zero before the list and ends near 100 degrees

For any times `a <= b`, `SinkingMath.roll(a) <= SinkingMath.roll(b)`; for any `t` below `LIST_START_S` the roll
is 0.0; for any `t` from `ROLL_END_S` on the roll is between 90 and 110 degrees; for any `t` the roll is between
0.0 and 110 degrees (never upside down); for any `t` outside `0 .. SINKING_S` the roll equals the roll at the
nearest end. (Replaces the first build's Property 3.)

**Validates: Requirements 20.2, 20.4, 20.5, 20.8, 4.9**

### Property 4: The ship never rises and is already falling during the fast roll

For any times `a <= b`, `SinkingMath.ship_y(b) <= SinkingMath.ship_y(a)`; `ship_y(ROLL_END_S)` is strictly lower
than `ship_y(FAST_ROLL_START_S)` (the `-SHIP_BEAM_M` bound is dropped by Requirement 21: the hull stays partly above
the water until `SURFACE_BREAK_S`, see Property 17); for any `t` from `SETTLE_S` on, `ship_y(t)` is
`SHIP_REST_Y`, with `SEABED_Y < SHIP_REST_Y < SEABED_Y + SHIP_EXTENT_M` and `pitch(t)` between 3 and 15 degrees.
(Replaces the first build's Property 4.)

**Validates: Requirements 20.6, 20.7, 20.9, 20.10**

### Property 5: The pose holds for the last second

For any `t` from `HOLD_START_S` to `SINKING_S`, `SinkingMath.pose(t)` equals `SinkingMath.pose(HOLD_START_S)` in
every key.

**Validates: Requirements 20.11, 4.9**

### Property 6: The camera moves without jumps and follows the ship down

For any `t` and any step `dt` from 0.0 to 0.25, the distance between `camera_position(t)` and
`camera_position(t + dt)` is at most `CAMERA_MAX_SPEED * dt` (15 m/s); for any `t` from `ROLL_END_S` to
`SINKING_S` the camera target is within 4 m of the ship position `(0, ship_y(t), 0)`, and the angle between the
camera's look direction and the direction to the ship is below half the vertical field of view.
(Replaces the first build's Property 6.)

**Validates: Requirements 20.16, 20.17**

### Property 7: The fog reveals the city in the last three seconds and near stays below far

For any times `a <= b` inside `FOG_REVEAL_START_S .. SINKING_S`, `fog_far(a) <= fog_far(b)`; for any `t`,
`fog_near(t) < fog_far(t)`; `fog_far(FOG_REVEAL_START_S)` is below the camera distance to the farthest city
point at that time and `fog_far(SINKING_S)` is above it. (Replaces the first build's Property 7.)

**Validates: Requirements 20.18, 20.19**

### Property 8: Bubbles rise in world space and stay hidden until emitted

For any bubble index `i` from 0 to `BUBBLE_COUNT - 1` and any times `a <= b` at or after its emission time,
`bubble_world(i, b).y >= bubble_world(i, a).y`, and the horizontal distance between the two is at most
`BUBBLE_SWAY_M`; `bubble_world(i, t)` has no camera argument, so two camera paths give the same position;
for any `t` before `bubble_emit_time(i)`, `bubble_scale(i, t)` is 0.0; `bubble_size(i)` is between 0.1 and 0.3.
(Replaces the first build's Property 8.)

**Validates: Requirements 20.27, 20.28, 20.29**

### Property 13: The lights are on before the flicker, off after it, and go out deck by deck

For any `t` below `FLICKER_START_S` every `deck_light(d, t)` is 1.0; for any `t` at or above `LIGHTS_OUT_S`
every `deck_light(d, t)` is 0.0; every level is in 0.0 .. 1.0; the light-out time of deck `d` is strictly
increasing in `d` and lies inside `FLICKER_START_S .. LIGHTS_OUT_S`.

**Validates: Requirements 20.12, 20.13, 20.26**

### Property 14: The foam appears only during the roll

For any foam index `i` and any `t`, `foam_scale(i, t)` is 0.0 when `t < FAST_ROLL_START_S` or `t > FOAM_END_S`,
and is above 0.0 at the middle of `FAST_ROLL_START_S .. ROLL_END_S`.

**Validates: Requirements 20.23**

### Property 15: The wave stays bounded and is a pure function of position and elapsed time

For any `x`, `z` and `elapsed`, `abs(wave_height(x, z, elapsed)) <= WAVE_AMPLITUDE_M`, and two calls with the
same arguments return the same value.

**Validates: Requirements 20.21**

### Property 16: The camera is a three-quarter view off the bow on the roll-toward side

For any `t` from 0.0 to `SINKING_S`, the horizontal bearing between `BOW_DIRECTION` (+X) and the vector from the
ship axis to `camera_pose(t).position` is between 40 and 50 degrees, the camera's offset along `BEAM_AXIS` (+Z)
has the same sign as `ROLL_TOWARD_SIGN` and as the Z component of the ship's rolled up axis
`ship_transform(ROLL_END_S).basis * Vector3.UP`, and the camera's offset along `BOW_DIRECTION` is positive.

**Validates: Requirements 21.1, 21.2, 21.3**

### Property 17: The hull stays partly above the water until 8 s and takes at least 1.5 s to go under

For any `t` from `FAST_ROLL_START_S` to `SURFACE_BREAK_S`, `hull_top_y(t)` is above `SURFACE_Y`; the first `t` at or
after `SURFACE_BREAK_S` with `hull_top_y(t) <= SURFACE_Y` is at least `SURFACE_BREAK_S + 1.5` and at most
`SUBMERGED_S`; for any `t` from `SUBMERGED_S` to `SINKING_S`, `hull_top_y(t) <= SURFACE_Y`; and `ship_y` never rises
over the whole interval.

**Validates: Requirements 21.11, 21.12, 21.13**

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

**Validates: Requirements 3.11, 20.32**

## Fixes from the live Chrome check (Requirement 22)

A live check in Chrome found a blocking bug and one text-stage change.

### The shared PostRect material

`ps1_viewport.tscn` declares the PostRect `ShaderMaterial` as a `sub_resource` without `resource_local_to_scene`.
Every PS1Viewport instance therefore shares one material object. The sequence that failed:

1. The corridor PS1Viewport is ready and binds `source_tex` to its SubViewportA texture.
2. The prologue opens, and its PS1Viewport `_ready()` sets `source_tex` on the same shared material to the
   shot viewport's SubViewportA texture. The corridor's binding is overwritten.
3. The prologue ends and frees the shot viewport. The corridor's PostRect still samples the dead texture and shows
   the last frame it had, a zoomed-in wall.
4. Key 4 turns the post pass off. The PS1Viewport then bypasses SubViewportB and shows SubViewportA directly, so the
   corridor comes back.

Earlier prologue renders used a stand-in with one viewport, so two PS1Viewport instances never shared the
material in them. That setup could not catch this bug. The new tests use two instances, and the real flow.

**Fix (code, not the scene).** An editor save can rewrite a `.tscn` and drop a scene flag, so the fix lives in
`PS1Viewport._ready()` in `game/addons/ps1_resurrect/nodes/ps1_viewport.gd`:

```gdscript
func _ready() -> void:
	var mat := _post_rect.material as ShaderMaterial
	if mat != null:
		var own_mat: ShaderMaterial = mat.duplicate() as ShaderMaterial
		_post_rect.material = own_mat
		own_mat.set_shader_parameter("source_tex", _sub_a.get_texture())
	else:
		push_warning("PS1Viewport: PostRect has no ShaderMaterial; post pass inactive.")
	# the rest of _ready() is unchanged
```

`duplicate()` copies the shader reference and every parameter; the copy is a different object, so each instance
binds only its own texture. The addon still depends on no game code. This is an addon change, so the addon
check changes from "`git diff origin/main -- game/addons` is empty" to "`git diff origin/main --name-only --
game/addons` lists only `game/addons/ps1_resurrect/nodes/ps1_viewport.gd` and
`game/addons/ps1_resurrect/CHANGELOG.md`". `CHANGELOG.md` gets a line under a new `Unreleased` heading, for
example "Fixed: each PS1Viewport now uses its own copy of the post-pass material, so two viewports no longer share
one `source_tex`". The `1.0.0` entry is not edited, because the `v1.0.0` tag is the user's.

### Tests for the fix

| File | Test | What it checks |
| --- | --- | --- |
| `game/tests/test_ps1_viewport_material.gd` (addon side) | `test_two_viewports_have_different_post_materials` | Two PS1Viewport instances ready together: the PostRect materials are different objects |
| same | `test_each_viewport_binds_its_own_texture` | Each `source_tex` equals that instance's own SubViewportA texture, and they differ from each other |
| `game/tests/test_prologue_post_binding.gd` | `test_corridor_binding_survives_the_natural_finish` | `Day1Scene` spawned with `with_prologue = true`, driven through `Prologue.advance` to DONE: the corridor viewport's `source_tex` is its own SubViewportA texture |
| same | `test_corridor_binding_survives_a_skip` | Same, finished by a click skip and by Esc |

The scene test uses the real flow: `_spawn_manual(false, true)`, a title click, `Prologue.advance` through
the stages and the input events, not a stand-in. **Guard proof:** the task removes the `duplicate()` line
temporarily (binding on the shared material), runs `test_prologue_post_binding.gd` and `test_ps1_viewport_material.gd`,
confirms they FAIL, then restores the line and confirms they pass. The proof is recorded in the commit body.

### One line at a time

The text stage shows one label, `LineLabel`, in `TextScreen`, replacing `LinesBox` and `Line0` to `Line4`. It sits in
the same container type, position, font, colour and alignment as `DayLabel`, so the five lines appear exactly where
"DAY 1" appears. It uses autowrap (`AUTOWRAP_WORD_SMART`) with a width cap of 90 percent of the window, so the
longest line, "Before your soul gets trapped in the Atlantis forever...", wraps instead of overflowing. It uses the
`DayLabel` font size when the longest line fits at 1024x600 with 24 px margins; if it does not, the task uses the
largest size at or below that which fits and records it. `Prologue._update_visuals()` sets the label text
to `TEXT_LINES[i]` for the index `i` whose `line_alpha` is above 0.0 and sets the label's alpha from
`line_alpha(i, t)`; when no line is visible, the alpha is 0.0.

Timeline of the text stage (text time `t`, seconds):

| Line | Slot start | Fade in | Hold (alpha 1.0) | Fade out | Slot end |
| --- | --- | --- | --- | --- | --- |
| 1 | 0.0 | 0.0 to 0.5 | 0.5 to 2.5 | 2.5 to 3.0 | 3.0 |
| 2 | 3.0 | 3.0 to 3.5 | 3.5 to 5.5 | 5.5 to 6.0 | 6.0 |
| 3 | 6.0 | 6.0 to 6.5 | 6.5 to 8.5 | 8.5 to 9.0 | 9.0 |
| 4 | 9.0 | 9.0 to 9.5 | 9.5 to 11.5 | 11.5 to 12.0 | 12.0 |
| 5 | 12.0 | 12.0 to 12.5 | 12.5 to 15.5 | 15.5 to 16.0 | 16.0 |
| DAY 1 | 16.0 | fade as before | | | 17.0 |

Constants in `PrologueInfo` (the old `LINE_INTERVAL_S`, `LAST_LINE_HOLD_S`, `LINE_FADE_IN_S`, `LINES_FADE_OUT_S` and
`LAST_LINE_START_S` are removed; grep the code and the tests for each):

```gdscript
const LINE_SLOT_S: float = 3.0
const LAST_LINE_SLOT_S: float = 4.0
const LINE_FADE_S: float = 0.5
const DAY_START_S: float = 4.0 * LINE_SLOT_S + LAST_LINE_SLOT_S  # 16.0
const TEXT_S: float = DAY_START_S + DAY_FADE_S  # 17.0
const TOTAL_S: float = SINKING_S + TEXT_S  # 29.0

## Alpha of line `index` at text time `text_t`: in over LINE_FADE_S, hold, out over LINE_FADE_S, then 0.0.
static func line_alpha(index: int, text_t: float) -> float:
	var start: float = float(index) * LINE_SLOT_S
	var slot: float = LAST_LINE_SLOT_S if index == 4 else LINE_SLOT_S
	var u: float = text_t - start
	if u <= 0.0 or u >= slot:
		return 0.0
	return clampf(minf(u, slot - u) / LINE_FADE_S, 0.0, 1.0)
```

`lines_alpha(t)` becomes the largest `line_alpha(i, t)` over the five lines (it is no longer monotonic).
`day_alpha` and `black_alpha` keep their formulas and read the new `DAY_START_S`. The black background stays 1.0
until `DAY_START_S`. Skips are unchanged.

### Properties and tests that change

- **Property 9** becomes "One line at a time": for any text time `t` from 0.0 to `TEXT_S`, at most one of
  `line_alpha(0..4, t)` is above 0.0; each `line_alpha` is in 0.0 .. 1.0; and for each line, `line_alpha` is 1.0 for
  every time inside its hold. **Validates: Requirements 22.10, 22.11, 22.12.** Seed 42, 500 iterations.
- **Property 10** keeps `day_alpha` and `black_alpha` in range, `black_alpha` non-increasing, and `day_alpha`
  0.0 outside the DAY 1 fade; the `lines_alpha` monotonic claim is dropped. **Validates: Requirements 22.14.**
- **Group A** (`test_prologue_info.gd`): `test_timing_constants_and_text_total` (22.8, 22.9),
  `test_stage_at_boundaries_and_negative_time` (boundaries 11.999, 12.0, 28.999, 29.0),
  `test_line_alpha_fades_in_one_at_a_time` becomes the one-line property, and
  `test_last_line_holds_three_seconds_before_the_day_one_fade` becomes a test of each line's hold (2.0 s, and 3.0 s
  for line 5) and of line order. `test_text_lines_match_the_exact_strings` is unchanged (22.13).
- **Group E** (`test_prologue_layout.gd`): the two text-line tests become one-label tests: one centred `LineLabel` in
  the `DayLabel` position and style, the longest line fits at 1152x648 and 1024x600 with 24 px margins and centred
  within 2 px, and no other line label is visible.
- **Groups F, G, H and the other users of the old constants** (`prologue_flow_base.gd`, `test_prologue_flow.gd`,
  `test_prologue_gating.gd`, `test_prologue_properties.gd`, `test_day_line.gd` and the view suites) read
  `TEXT_S`, `TOTAL_S` or `DAY_START_S`; a grep finds each hard-coded time and each use of the removed constants.
  Assertions are never loosened.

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
- **Triangle overrun.** A mesh edit that raises the total above 800 (480 before the rework) fails `test_total_triangles_within_the_cap`.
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

### Group C: `test_sinking_math.gd` (pure, 12 tests; replaced by the 20 tests of "Capsize rework")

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

### Group D: `test_sinking_shot.gd` (scene, 11 tests; replaced by the 20 tests of "Capsize rework")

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
| 20 (capsize shot) | "Capsize rework", task 12, Properties 3 to 8, 12 to 15 |
| 21 (camera and timing pass) | "Camera and timing pass", task 13, Properties 16, 17 |
| 22 (Chrome check fixes) | "Fixes from the live Chrome check", task 14, Properties 9, 10 |
