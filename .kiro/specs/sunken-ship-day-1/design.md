# Design Document

## Overview

The `sunken-ship-day-1` feature assembles the four completed systems — the `ps1_resurrect` addon
(`PS1Viewport`, `ps1_surface` material), the `Player` first-person controller, and the `Flashlight`
— into the first real, explorable level of *Atlantis: Lost Souls*: a 5-to-10-minute Day 1 set inside
a sunken cruise ship. The player spawns in the ship interior, walks a single 60-120 m main route
past 2-3 optional side rooms, finds one crew distress note (the key clue), and reaches an exit zone.
Finding the clue is required: reaching the exit without it shows a gentle nudge; reaching it with the
clue found fires a "6 days remain" ending that stops input and holds on screen.

Following the house pattern established by `PlayerMath` and `FlashlightMath`, every decision that can
be a pure function is one: the ending gate (`can_end`), the progress transition (`mark_clue_found`),
and the look-at targeting rule (`is_targetable`) all live in pure, statically-typed, headless-testable
GDScript proven by gdUnit4 before they drive any scene. A thin `GameState` autoload holds Day 1
progress and delegates every rule to that pure logic. The level content, the HUD/ending UI, the
autoload, and the tests all live under `game/lost_souls/` and `game/tests/`; nothing is created or
modified under `game/addons/ps1_resurrect/`.

### Key design decisions

1. **Two pure modules, split by concern.** `can_end` and `mark_clue_found` are *progress / game-rule*
   logic and live in `GameStateLogic` (`game/lost_souls/game_state_logic.gd`). `is_targetable` is
   *spatial look-at* logic with different inputs (vectors, metres, degrees) and a different test
   shape (geometric properties, not a truth table), so it lives in its own `InteractMath`
   (`game/lost_souls/interact_math.gd`). Splitting keeps each module cohesive, mirrors the existing
   one-module-per-concern layout (`PlayerMath`, `FlashlightMath`), and lets the interact HUD depend on
   `InteractMath` without pulling in game-progress rules. Rationale in
   [Components and Interfaces](#components-and-interfaces).
2. **`GameState` autoload stays thin and delegates.** The autoload holds mutable fields (`clue_found`,
   `current_day`) and a `reset()`, but every decision is delegated to the pure modules — it calls
   `GameStateLogic.mark_clue_found` rather than flipping the boolean inline, and the level asks
   `GameStateLogic.can_end` for the gate. This keeps the single mutable singleton trivial and testable
   (Req 5.2, 5.3).
3. **A top-level `Day1_Scene` controller owns window concerns, like `fp_scene`.** Day 1 does not edit
   `fp_scene`; it is a sibling top-level scene (`day1_scene.gd`) that mirrors `fp_scene`'s role:
   instance a `PS1Viewport`, mount the `Player` and the ship interior under `content_root()`, apply
   `PS1Settings`, own mouse capture, and forward mouse-look through `_input`. The interact HUD and the
   ending overlay live on a HUD `CanvasLayer` this controller owns. This keeps the capture/input model
   identical to the finished controller and keeps `player.gd` and `flashlight.gd` untouched
   ([Constraint 2](#constraint-2-stopping-input-at-the-ending-without-editing-playergd)).
4. **HUD text lives on a CanvasLayer *above* the PS1Viewport, not inside the pipeline.** The interact
   prompt, the clue text, the exit nudge, and the "6 days remain" ending render on a HUD `CanvasLayer`
   drawn over the full-window `PS1Viewport`, so they are at native window resolution and stay legible
   rather than being downscaled to 320x240 and nearest-upscaled. Justified in
   [HUD layer vs. in-pipeline text](#hud-layer-vs-in-pipeline-text).
5. **Battery length is set as a scene-instance export override, before `_ready`.** `flashlight.gd`'s
   `_ready` copies `battery_full_seconds` into the private `_battery`, so the Day 1 value of `360`
   must be present on the Flashlight instance *at load*, as an editable-children export override in
   the Player instance inside `day1_scene.tscn` — never assigned at runtime after `add_child`.
   ([Constraint 1](#constraint-1-battery_full_seconds-timing)).
6. **Route geometry is segmented per room / per corridor section.** The Compatibility (WebGL) renderer
   lights each mesh with only ~8 lights; one long corridor mesh under many route lights would drop and
   pop lights. Each corridor section and each room is a separate subdivided mesh so no mesh sees more
   than a few nearby lights
   ([Constraint 3](#constraint-3-compatibilitywebgl-8-lights-per-mesh-limit)). This dovetails with the
   requirements fix that route surfaces are subdivided meshes, not plain `CSGBox3D`.

## Architecture

### Where Day 1 content mounts

`day1_scene.gd` (top-level `Control`) instances a `PS1Viewport` and, in `_ready`, mounts the ship
interior and the `Player` under the viewport's public `content_root()` (SubViewport A) — exactly as
`fp_scene` does, never the private `SubViewportA` path (Req 3.1, 11.4). Because the Player and the
interior render inside SubViewport A, they pass through the PS1 pipeline at 320x240 automatically. The
HUD `CanvasLayer` is a child of `day1_scene` (a sibling of the `PS1Viewport` Control), so it draws
over the presented image at window resolution.

### Node tree (this spec)

```
Day1Scene (Control, day1_scene.gd)                         ← top-level, owns capture + input + HUD
├─ PS1Viewport (addon, unchanged)
│  └─ SubViewportA  ← content_root()
│     ├─ ShipInterior (Node3D, ship_interior.tscn)          ← NEW level geometry
│     │  ├─ WorldEnvironment (dim ambient)                  ← Route_Lighting base
│     │  ├─ Seg_Corridor_A (subdivided meshes + collision + OmniLight3D ×1-2)
│     │  ├─ Room_Atrium     (subdivided meshes + collision + OmniLight3D ×1-2)
│     │  ├─ Seg_Corridor_B  (...)
│     │  ├─ Room_Crew       (...)  ← holds ClueObject
│     │  ├─ Seg_Corridor_C  (...)
│     │  ├─ SideRoom_Cabin  (optional)  ├─ SideRoom_Galley (optional) ├─ SideRoom_Hold (optional)
│     │  ├─ ClueObject (StaticBody3D/Node3D marker, 1 only)  ← Clue_Object
│     │  ├─ ExitZone (Area3D + CollisionShape3D)             ← Exit_Zone
│     │  ├─ SpawnPoint (Marker3D)                            ← Spawn_Point
│     │  └─ StalkerPlaceholder (Marker3D, inert, optional)   ← Req 10
│     └─ Player (CharacterBody3D, player.tscn)              ← instanced; battery_full_seconds=360 override
│        └─ PitchPivot ├─ Camera3D  ├─ Flashlight_Light  └─ Flashlight
└─ HUD (CanvasLayer, above the viewport)                    ← NEW, day1_scene owns it
   ├─ InteractPrompt (Label, hidden by default)             ← Interact_Prompt
   ├─ ClueDisplay (Panel + Label, hidden)                   ← Clue_Display
   ├─ ExitNudge (Label, hidden)                             ← Exit_Nudge
   └─ EndingScreen (ColorRect + Label + restart hint, hidden) ← Ending_Screen
```

The `Player` is instanced at runtime by `day1_scene.gd` (as `fp_scene` does), **except** its
`battery_full_seconds` override, which is baked into the `.tscn` instance so it is present before the
Flashlight's `_ready` runs — see [Constraint 1](#constraint-1-battery_full_seconds-timing).

### Data flow

```mermaid
flowchart TD
  spawn["_ready: GameState.reset()"] --> run
  subgraph run[Day1Scene per-frame]
    poll["poll interact action +\nforward mouse-look via _input"]
    target["InteractMath.is_targetable(cam, clue, 2.0, 35)"]
    poll --> target
    target -->|true + press| reveal
    reveal["show ClueDisplay;\nGameState.mark_clue_found()"]
    exit["Player enters ExitZone (Area3D signal)"]
    exit --> gate["GameStateLogic.can_end(clue_found, in_zone)"]
    gate -->|true, once| ending["show EndingScreen;\ndisable Player; release mouse"]
    gate -->|false| nudge["show ExitNudge"]
  end
  reveal --> GS["GameState (autoload):\nclue_found, current_day"]
  GS --> gate
```

## Components and Interfaces

### `GameStateLogic` pure module — `game/lost_souls/game_state_logic.gd`

`class_name GameStateLogic extends RefCounted`, mirroring `PlayerMath`/`FlashlightMath`. Pure, static,
fully typed functions reading only their parameters (Req 7.1). Progress state is a plain `Dictionary`
so the transition is a value-in / value-out mapping with no node dependency.

```gdscript
class_name GameStateLogic
extends RefCounted
## Pure Day-1 progress + ending-gate rules. No scene, Input, autoload, or clock state, so gdUnit4
## tests it headless. Mirrors the player_math.gd / flashlight_math.gd pattern.

## The ending may fire only when the clue is found AND the player is inside the exit zone.
static func can_end(clue_found: bool, in_exit_zone: bool) -> bool:
    return clue_found and in_exit_zone

## Pure progress transition: returns a NEW state dict with clue_found=true, never mutating input.
static func mark_clue_found(state: Dictionary) -> Dictionary:
    var next := state.duplicate(true)
    next["clue_found"] = true
    return next

## Day-1 default progress state. Used by GameState.reset() and by tests as a known starting point.
static func default_state() -> Dictionary:
    return {"clue_found": false, "current_day": 1}
```

- `can_end` is the exhaustive truth table: `true` only for `(true, true)` (Req 6.4, 7.2).
- `mark_clue_found` duplicates (deep) before writing, so the caller's input dict is never mutated
  (Req 5.2, 7.3) — this is what makes the transition a pure mapping the test can assert.
- Each function is a handful of lines, far under 40 (Req 7.7).

### `InteractMath` pure module — `game/lost_souls/interact_math.gd`

`class_name InteractMath extends RefCounted`. One pure look-at function. `max_range` is **metres**;
`max_angle_deg` is **degrees** (inspector-friendly); the angle is compared in degrees. `cam_forward`
is normalized internally, so the caller need not pre-normalize (Req 7.4, 7.5).

```gdscript
class_name InteractMath
extends RefCounted
## Pure look-at targeting. No raycast, no occlusion, no scene state — gdUnit4 tests it headless.

## True iff the clue is within max_range metres AND within max_angle_deg degrees of cam_forward.
## Edge cases: a zero direction vector (clue_pos == cam_pos) or a zero cam_forward yields angle 0
## via Vector3.angle_to, so a degenerate same-point case is targetable (distance 0 <= max_range).
static func is_targetable(
    cam_pos: Vector3, cam_forward: Vector3, clue_pos: Vector3,
    max_range: float, max_angle_deg: float
) -> bool:
    var to_clue := clue_pos - cam_pos
    if to_clue.length() > max_range:
        return false
    var fwd := cam_forward.normalized()  # zero vector normalizes to zero; angle_to then returns 0
    var angle_deg := rad_to_deg(fwd.angle_to(to_clue))
    return angle_deg <= max_angle_deg
```

- Range test first, in metres (Req 7.4). `Vector3.angle_to` returns `0` for a zero argument, so both
  degenerate cases (`clue_pos == cam_pos`, zero `cam_forward`) take the angle-0 path and the result
  reduces to the range test, which passes at distance 0 — giving the defined `true` (Req 7.5).
- `rad_to_deg` converts the measured radian angle so the comparison is in degrees against
  `max_angle_deg` (Req 7.4). Normalizing `cam_forward` internally makes the function tolerant of an
  un-normalized camera basis vector from the caller.
- Under 40 lines, fully typed (Req 7.7). No raycast / occlusion (Req 7.4).

### `GameState` autoload — `game/lost_souls/game_state.gd`

`extends Node` with no `class_name`, registered as a Godot autoload singleton (project setting). A `class_name` equal to the autoload name fails to compile ("Class hides an autoload singleton"), so the autoload name is the only global handle.
Thin: it holds the mutable fields and delegates (Req 5.1-5.3).

```gdscript
extends Node
## Thin Day-1 progress singleton. Holds state; delegates every rule to GameStateLogic.

signal clue_found_changed(found: bool)   # lets HUD/level react without polling (signals rule)

var clue_found: bool = false
var current_day: int = 1

func _ready() -> void:
    reset()  # autoload starts at Day-1 defaults even before a level calls reset()

## Restore Day-1 defaults from the pure default_state(), so each run/test starts known (Req 5.4).
func reset() -> void:
    var s := GameStateLogic.default_state()
    clue_found = s["clue_found"]
    current_day = s["current_day"]
    clue_found_changed.emit(clue_found)

## Record the clue via the pure transition and store the result, not an inline flip (Req 5.2).
func mark_clue_found() -> void:
    var next := GameStateLogic.mark_clue_found(_state())
    clue_found = next["clue_found"]
    clue_found_changed.emit(clue_found)

## Snapshot the mutable fields as a plain state dict for the pure logic.
func _state() -> Dictionary:
    return {"clue_found": clue_found, "current_day": current_day}
```

- Registered as autoload `GameState` → `res://lost_souls/game_state.gd` in `project.godot`. It is the
  only autoload this spec adds; `AudioManager` is not added, so the project stays within the two-
  autoload steering cap (Req 5.6).
- No symbol under the addon (Req 5.7). Each method is small and typed; `get_node` is not used.

### `Day1Scene` controller — `game/lost_souls/level/day1_scene.gd`

Scene-local `extends Control` (no `class_name`, like `fp_scene`). Owns: mounting content, mouse
capture, mouse-look forwarding, interact polling, the HUD, the exit-zone wiring, and the ending. It
reaches the addon only through `PS1Viewport`/`PS1Settings` and consumes `Player`/`Flashlight`
unchanged (Req 3.3, 11.2).

Key members and methods (each < 40 lines):
- `const PLAYER`, `const INTERIOR`: `preload` the player and ship-interior packed scenes.
- `@export var settings: PS1Settings`; `@onready var _viewport: PS1Viewport = $PS1Viewport`;
  `@onready` refs to the HUD nodes (`_interact_prompt`, `_clue_display`, `_exit_nudge`,
  `_ending_screen`).
- `var _player: Player`, `var _clue_pos: Vector3`, `var _clue_open: bool`, `var _ended: bool`.
- `func _ready()` — `GameState.reset()` (Req 5.5); default `settings` if null; mount interior + player
  under `content_root()`; place the player at `SpawnPoint` transform (Req 3.2); connect the
  `ExitZone.body_entered` signal to `_on_exit_body_entered`; cache the clue world position; capture
  the mouse.
- `func _physics_process(delta)` / `func _process(delta)` — while not `_ended`: recompute Targetable
  via `InteractMath.is_targetable(cam_global_pos, -cam_global_basis.z, _clue_pos, 2.0, 35.0)` and
  update the prompt; poll `Input.is_action_just_pressed("interact")` to open/close the clue
  ([Constraint 4](#constraint-4-clue-reopen-and-movement-while-open)).
- `func _input(event)` — forward mouse-look to `_player.apply_look(...)` while captured and not
  `_ended`; handle click-to-capture and Esc, exactly like `fp_scene`; but **block click-to-capture
  while `_ended`** (Constraint 2).
- `func _on_exit_body_entered(body)` — if the entering body is the Player, call
  `_try_end(GameState.clue_found)`.
- `func _try_end(clue_found)` — if `GameStateLogic.can_end(clue_found, true)` and not `_ended`, run the
  ending; else show the exit nudge (Req 6.1-6.4).
- `func _run_ending()` — idempotent on `_ended`; set `_ended = true`; show `EndingScreen`; stop the
  player; release the mouse (Constraint 2).

### Ship interior scene — `game/lost_souls/level/ship_interior.tscn`

A `Node3D` root holding the segmented geometry, lights, `WorldEnvironment`, the clue, the exit zone,
the spawn marker, and the optional stalker placeholder. Built entirely from subdivided
`MeshInstance3D` box/plane meshes carrying the `ps1_surface` `ShaderMaterial` plus `StaticBody3D`/
`CollisionShape3D` collision, following `gray_box_room.tscn`'s construction (Req 1.1-1.6). Plain CSG,
if used at all, is only for block-out or rough collision shells, never for a visible warp surface
(requirements FIX 1). See [Level blockout](#level-blockout) for the concrete layout.

### Consumed unchanged

- `PS1Viewport`, `PS1Settings`, `ps1_surface` material, `Player`/`player.gd`, `Flashlight`/
  `flashlight.gd` — consumed as-is; no edit, subclass, or private-internal import (Req 3.3, 11.1-11.3).
- The `Player.footstep` signal is left unconnected for the later audio spec (Req 3.5).

## Constraint resolutions

### Constraint 1: `battery_full_seconds` timing

`flashlight.gd._ready()` runs `_battery = battery_full_seconds`, so the Day 1 value must already be on
the instance when `_ready` fires. `day1_scene.gd` mounts the Player via `PLAYER.instantiate()` and
`add_child`, and a node's `_ready` runs on `add_child` — **after** the `.tscn`'s own exported values
are already applied. Therefore the `360` is set as a **scene-instance export override** on the
Flashlight node inside the Player instance in `day1_scene.tscn` (editable children), so it is present
at instantiate time and `_ready` copies it. It is **not** assigned in code after `add_child` (that
would run too late — `_ready` would already have copied the old default). No edit to `flashlight.gd`
(Req 2.3).

Concretely, `day1_scene.tscn` instances `player.tscn`, marks its children editable, and sets on the
`Flashlight` node:

```
[node name="Flashlight" parent="Player/PitchPivot" index="N"]
battery_full_seconds = 360.0
```

Because the override lives in the serialized scene, the value is applied during
`PLAYER.instantiate()`, before the node enters the tree and `_ready` runs. Final value: **`360.0`**
battery-seconds (~6 minutes of continuous ON, comfortably inside the 5-10 minute Day 1 but still
exhaustible) (Req 2.3).

### Constraint 2: stopping input at the ending without editing `player.gd`

The ending must stop movement + mouse-look and release the cursor without touching `player.gd` or
`flashlight.gd`. `day1_scene.gd` (which owns capture and look-forwarding, per the FPC input model)
does all of it:

1. **Stop physics/process on the Player:** set `_player.process_mode = Node.PROCESS_MODE_DISABLED`.
   This halts `player.gd._physics_process` (movement, gravity, footsteps) and `flashlight.gd._process`
   (toggle/drain) without editing either script.
2. **Stop mouse-look:** `_input` guards on `not _ended` before calling `_player.apply_look(...)`, so
   no look is forwarded once the ending fires. (The Player script is untouched; the controller simply
   stops feeding it.)
3. **Release the cursor:** `Input.mouse_mode = Input.MOUSE_MODE_VISIBLE`.
4. **Block re-capture:** the click-to-capture branch in `_input` is guarded by `not _ended`, so
   clicking the end screen does not re-capture the mouse (Req 6.6, 6.7).

`_run_ending()` is **idempotent**: it returns immediately if `_ended` is already `true`, and the exit
gate is checked only when `_ended` is `false`, so the ending fires exactly once regardless of repeated
`ExitZone` entries (Req 6.5). A restart affordance (Req 6.8), if offered, calls
`get_tree().reload_current_scene()` — the only input the end screen accepts.

### Constraint 3: Compatibility/WebGL 8-lights-per-mesh limit

The Compatibility renderer lights each mesh with only ~8 lights by default; a single long corridor
mesh under many placed route lights would drop and pop lights as the camera moves. **Level-
construction rule:** the route is segmented into per-room and per-corridor-section meshes
(`Seg_Corridor_A/B/C`, `Room_Atrium`, `Room_Crew`, side rooms), each a separate subdivided mesh, and
each section carries only the 1-2 `OmniLight3D` route lights near it, so **no mesh segment is lit by
more than a few (≤ 8) relevant lights**. This avoids dropout/popping and dovetails with FIX 1: the
per-section meshes are the subdivided meshes that also carry the warp. The dim `WorldEnvironment`
ambient (Route_Lighting base) is global and does not count against the per-mesh light budget.

### Constraint 4: clue reopen and movement-while-open

- **(a) Reopen:** pressing `interact` while Targetable **reopens** the clue after it was closed. The
  interact handler is state-driven on `_clue_open`: Targetable + press + closed → open and
  `GameState.mark_clue_found()` (idempotent; already-found stays found); open + press → close; closed
  + Targetable again + press → reopen. Chosen because the clue is a readable note, re-reading is
  harmless, and it avoids a dead object. The prompt still hides once the clue has been found (Req 4.8)
  — reopening is via proximity+press, not a re-advertised prompt.
- **(b) Movement while open:** the clue is a **non-blocking** HUD line — the player can keep moving and
  looking while it is shown. Chosen over a modal pause because a modal would have to suspend the
  Player (fighting the capture/SubViewport input model and complicating Constraint 2's single
  disable-at-ending path), and because a one-line note does not warrant stealing control. The HUD line
  simply overlays; `interact` dismisses it. This keeps the smoke test simple (no pause state to model)
  and keeps the only input-disable path the ending.

## HUD layer vs. in-pipeline text

The interact prompt, clue text, exit nudge, and ending screen render on a HUD `CanvasLayer` that is a
child of `Day1Scene`, drawn **above** the `PS1Viewport` Control at native window resolution. Rationale:
rendering text inside SubViewport A would rasterize it at 320x240 and then nearest-upscale it with the
rest of the frame, smearing small glyphs and hurting legibility in the browser build — the opposite of
Req 4.9 / 6.9's legibility goal. A HUD layer above the pipeline keeps text crisp and is the simplest
way to guarantee the "6 days remain" hook reads clearly. The tradeoff — HUD text does not get the PS1
downscale "look" — is acceptable and arguably desirable for readability; a pixel font can still be used
on the HUD for style without being downsampled.

## Data Models

| Name | Type | Range / default | Owner | Notes |
|---|---|---|---|---|
| clue_found | `bool` | init `false` | `GameState` | set via `mark_clue_found` (Req 5.1, 5.2) |
| current_day | `int` | init `1` | `GameState` | Day-1 default (Req 5.1) |
| progress state | `Dictionary` | `{clue_found, current_day}` | `GameStateLogic` | value passed to pure transition |
| `_clue_open` | `bool` | init `false` | `Day1Scene` | is ClueDisplay showing (Constraint 4) |
| `_ended` | `bool` | init `false` | `Day1Scene` | ending-fired latch; makes ending once-only (Req 6.5) |
| `_clue_pos` | `Vector3` | cached in `_ready` | `Day1Scene` | ClueObject world position for `is_targetable` |
| max_range | `float` | `2.0` m | `Day1Scene` | interaction range (Req 7.6) |
| max_angle_deg | `float` | `35.0` deg | `Day1Scene` | angular tolerance (Req 7.6) |
| battery_full_seconds | `float` | `360.0` (override) | Flashlight instance | scene export override (Constraint 1, Req 2.3) |
| clue_found_changed | `signal(found: bool)` | — | `GameState` | decouples HUD/level from polling |

### Clue_Text (final)

> "The *Atlantis* went down wrong — fast, and in stages, like the sea was taking her a deck at a
> time. Water came through bulkheads that were sealed an hour ago. Whatever drowned the old land under
> us is taking the ship the same way. This was no accident. — crew, to whoever finds this"

Two short sentences-plus of a crew distress note: staged/fast/wrong sinking, water entering where it
should not have, a crew warning that it was not a normal accident, with a quiet Doggerland echo ("the
old land under us"). Short and legible on one HUD panel (Req 4.6). Background is atmosphere only; the
Doggerland framing is a myth reference, content rephrased for licensing compliance.

## Level blockout

A single unambiguous main route, ~95 m of path (within 60-120 m, Req 1.7), segmented per Constraint 3.
Dimensions approximate; corridors ~2.4 m wide × ~3 m tall, built from subdivided box meshes.

| Order | Segment | Approx length | Contents |
|---|---|---|---|
| 1 | `SpawnPoint` in `Seg_Corridor_A` | 15 m | spawn facing +route; 1 flickery `OmniLight3D`; tilted floor (ship list) |
| 2 | `Room_Atrium` | 12 m × 10 m | open flooded-stair room; 2 omnis; optional door to `SideRoom_Cabin` |
| 3 | `Seg_Corridor_B` | 20 m | debris; 1-2 omnis; `StalkerPlaceholder` marker in a dark alcove (inert, Req 10) |
| 4 | `Room_Crew` | 10 m × 8 m | **`ClueObject`** (a pinned note on a bulkhead) on the main-route wall, within 2.0 m of the path; 1 omni over the note; door to `SideRoom_Galley` |
| 5 | `Seg_Corridor_C` | 25 m | long drowned passage; 2 omnis; door to `SideRoom_Hold` |
| 6 | `ExitZone` chamber | 8 m | `Area3D` exit trigger at the far wall; 1 omni |

Side rooms (`SideRoom_Cabin`, `SideRoom_Galley`, `SideRoom_Hold`) branch off the route and dead-end,
so the main route stays the single path to the exit and none is required to reach it (Req 1.8). Total
main route ≈ 15+12+20+10+25+8 ≈ 90 m of walkable path; eye-checked at 5-10 minutes.

### Route lighting

A dim global `WorldEnvironment` ambient (as in `gray_box_room.tscn`, ~0.3 energy) plus the per-segment
`OmniLight3D`s listed above keep the main route traversable with the flashlight off or dead (Req 2.1,
2.4) while staying dim enough that the flashlight beam reads against it (Req 2.2) — verified by eye-
check in the Compatibility renderer. Global ambient does not count against the per-mesh light budget;
the placed omnis are segmented so each mesh sees ≤ 8 (Constraint 3).

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — essentially, a formal statement about what the system should do. Properties serve as the
bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Ending gate truth table

*For all* four combinations of `clue_found` and `in_exit_zone`, `GameStateLogic.can_end` returns
`true` if and only if both are `true`, and `false` for `(false,false)`, `(false,true)`, and
`(true,false)`.

**Validates: Requirements 6.4, 7.2**

### Property 2: Mark-clue-found is a pure transition

*For all* progress states, `GameStateLogic.mark_clue_found` returns a new state whose `clue_found` is
`true` without mutating the input state (the input dict is unchanged after the call).

**Validates: Requirements 5.2, 7.3**

### Property 3: Clue directly ahead and within range is targetable

*For all* camera positions, clue positions at a distance strictly less than `max_range`, and a
`cam_forward` constructed to point from the camera toward the clue, `InteractMath.is_targetable`
returns `true`.

**Validates: Requirements 7.4, 8.3.1**

### Property 4: Clue behind the camera is not targetable

*For all* camera positions and clue positions whose direction from the camera lies opposite
`cam_forward` beyond `max_angle_deg`, `InteractMath.is_targetable` returns `false`.

**Validates: Requirements 7.4, 8.3.2**

### Property 5: Clue beyond max_range is never targetable

*For all* camera positions, forward directions, and clue positions at a distance strictly greater than
`max_range`, `InteractMath.is_targetable` returns `false` regardless of the viewing angle.

**Validates: Requirements 7.4, 8.3.3**

### Property 6: Targeting is rotation-invariant (metamorphic)

*For all* rotations `R` applied to both `cam_forward` and the relative clue offset about the camera
position, `InteractMath.is_targetable` returns the same boolean as for the unrotated inputs.

**Validates: Requirements 7.4, 8.3.4**

### Property 7: Degenerate same-point and zero-forward are defined

*For all* camera positions, when `clue_pos == cam_pos` `InteractMath.is_targetable` returns `true`
(distance 0 ≤ `max_range`, angle defined as 0); and for any non-zero `cam_forward`, passing a non-
normalized multiple of it yields the same result as passing its normalized form.

**Validates: Requirements 7.5, 8.4**

### Property 8: Pure logic is deterministic

*For all* identical inputs, calling `GameStateLogic.can_end`, `GameStateLogic.mark_clue_found`, or
`InteractMath.is_targetable` twice returns identical results.

**Validates: Requirements 7.1**

## Error Handling

- **Autoload state leaking between runs/tests:** `GameState._ready` and every level `_ready` call
  `reset()` (Req 5.5), and the smoke suite calls `GameState.reset()` in setup before each case (Req
  9.2), so stale `clue_found` cannot leak across runs or test cases.
- **Reaching the exit without the clue:** `can_end` returns `false`, the ending does not fire, Day 1
  stays in progress, and the Exit_Nudge is shown to guide the player back (Req 6.2, 6.3).
- **Repeated exit entries / re-entry after ending:** `_run_ending` is idempotent on the `_ended` latch
  and the gate is only evaluated while `_ended` is `false`, so the ending fires exactly once (Req 6.5).
- **Degenerate targeting inputs:** `is_targetable` handles `clue_pos == cam_pos` and a zero/non-
  normalized `cam_forward` via `normalized()` + `angle_to` (angle 0), returning a defined boolean with
  no NaN or divide-by-zero (Req 7.5).
- **Missing `PS1Settings`:** `day1_scene._ready` creates a default `PS1Settings.new()` if the export is
  null, so the scene never errors on a missing resource (mirrors `fp_scene`).
- **Missing clue/exit/spawn nodes:** these are fixed scene paths resolved in `_ready`; if absent the
  engine reports a null-access error at load, surfacing the wiring mistake immediately (caught by the
  headless load smoke test, Req 9.1).
- **Flashlight dead:** the route stays traversable on ambient + route lights alone, so a drained
  battery never strands the player (Req 2.4).

## Testing Strategy

The feature splits into pure logic (property- and truth-table-tested) and scene wiring (headless smoke
test + eye-check), matching the `PlayerMath`/`FlashlightMath` precedent. PBT applies to the pure
modules; it does not apply to level geometry, lighting, or the HUD/ending side effects, which are
verified by smoke tests and eye-checks.

### Pure-logic tests

**`game/tests/test_game_state_logic.gd`** (`extends GdUnitTestSuite`):
- **can_end truth table** — exhaustive four-case example test asserting only `(true,true)` is `true`
  (Property 1; Req 8.2). Tagged `# Feature: sunken-ship-day-1, Property 1`.
- **mark_clue_found purity** — build a state, call the transition, assert the result's `clue_found` is
  `true` and the input dict is byte-for-byte unchanged (Property 2; Req 8.5).
  Tagged `# Feature: sunken-ship-day-1, Property 2`.
- **determinism** — call each function twice with identical inputs, assert equal (Property 8).

**`game/tests/test_interact_math.gd`** (`extends GdUnitTestSuite`): a gdUnit4 property suite mirroring
`test_player_math.gd` — `const FUZZER_SEED := 42`, `const FUZZER_ITERATIONS := 500`,
`FloatFuzzer.new(0.0, 1.0)` with `lerpf` into ranges. Each test tagged
`# Feature: sunken-ship-day-1, Property N: <text>`. The four fuzzed properties **assert behaviour, not
the formula** (requirements FIX 2):
1. **ahead + in range → true** (Property 3): fuzz cam pos, a random unit direction, and a distance
   `< 2.0`; place the clue along that direction; set `cam_forward` to that direction; assert `true`.
2. **behind → false** (Property 4): place the clue along a direction, set `cam_forward` to a direction
   > 35° away (e.g. opposite); assert `false`.
3. **beyond range → false** (Property 5): fuzz a distance `> 2.0` and any direction/forward; assert
   `false`.
4. **rotation invariance** (Property 6): fuzz a base setup and a random `Basis` rotation; assert
   `is_targetable(rotated) == is_targetable(base)`.
   Plus two edge-case example tests (Property 7; Req 8.4): `clue_pos == cam_pos` → `true`, and a non-
   normalized `cam_forward` matches its normalized form.

All five fuzzed tests run 500 iterations at seed 42 and are reproducible (Req 8.1, 8.3). Suites live
under `game/tests/`, no symbol under the addon (Req 8.6).

### Headless smoke test — `game/tests/test_day1_scene.gd`

Example-based `extends GdUnitTestSuite`, mirroring `test_fp_scene.gd`:
- **Load headless, zero errors:** load `day1_scene.tscn`, `ship_interior.tscn`, and the `GameState`
  autoload script; instantiate and assert non-null roots and expected types (Req 9.1).
- **`GameState.reset()` in setup** before each case so autoload state does not leak (Req 9.2).
- **Ending reached with clue:** add the scene, `await` a frame, set `GameState.clue_found = true`,
  simulate the Player entering `ExitZone` (emit `body_entered` with the player body / move the body),
  assert the scene reaches the ending-triggered state (`_ended == true`, EndingScreen visible) (Req
  9.3).
- **No ending without clue:** with `clue_found == false`, simulate the same entry; assert `_ended`
  stays `false` and Day 1 remains in progress (Req 9.4).

Suite under `game/tests/`, no addon symbol (Req 9.5).

### Eye-checks (manual, video/play)

- Level reads as a coherent sunken-ship interior; subdivided surfaces show jitter/warp/Gouraud across
  faces, not just corners (Req 1.4); no light pop/dropout along the route (Constraint 3).
- Route is traversable with the flashlight off/dead and the beam still reads against the ambient (Req
  2.1, 2.2, 2.4).
- Interact prompt, clue text, exit nudge, and "6 days remain" ending are legible in the browser build
  on the HUD layer (Req 4.9, 6.9); input is frozen and the cursor released on the ending (Req 6.6).

### Why no property tests for geometry / HUD / ending

Level meshes, lighting, the HUD panels, and the ending side effects do not vary meaningfully across
100+ random inputs — their correctness is wiring (smoke test) and human visual judgment (eye-check).
Only the pure `GameStateLogic`/`InteractMath` functions, whose outputs vary with their inputs, warrant
property-based testing.

## Steering compliance notes

- **Static typing everywhere:** all vars, params, returns, exports, and signal args are typed.
- **Functions under 40 lines:** every `GameStateLogic`, `InteractMath`, `GameState`, and `Day1Scene`
  method is small and single-purpose (Req 7.7 for the pure modules; code rule for all).
- **Input Map, no hardcoded keys:** `interact` is read via `Input.is_action_just_pressed`; mouse-look
  is forwarded from `_input`, never `_unhandled_input` (Req 4.1, 11.4). No `KEY_*` literals.
- **Signals for decoupling:** `GameState.clue_found_changed` lets the HUD react without polling; the
  `Player.footstep` signal is left free for the audio spec (Req 3.5).
- **Two autoloads max:** only `GameState` is added; `AudioManager` is not (Req 5.6).
- **`@onready` for node refs; never `get_node` in `_process`:** HUD, viewport, and player refs are
  `@onready`; the clue position is cached once in `_ready`.
- **`class_name` at top where referenced:** `GameState`, `GameStateLogic`, `InteractMath` are named
  (tests/scene reference them); `day1_scene.gd` is scene-local like `fp_scene`, so no `class_name`.
- **Underscore-prefixed privates:** `_player`, `_clue_open`, `_ended`, `_clue_pos`, `_state`,
  `_run_ending`, etc.
- **`delta` for time-based updates:** movement/timers stay in the consumed Player/Flashlight; Day 1
  adds no frame-counted timing.
- **Single-threaded web-export safe:** pure math, no threads, no server headers (Req 11.5).
- **Addon untouched:** all new code/scenes under `game/lost_souls/` and `game/tests/`; nothing created
  or modified under `game/addons/ps1_resurrect/` (Req 1.9, 5.7, 7.8, 8.6, 9.5, 11.1-11.3).
- **Pure logic tested before use:** `GameStateLogic` and `InteractMath` have their suites before they
  drive any scene (testing rule; Req 8).

## Requirements coverage

| Requirement | Design element | Verified by |
|---|---|---|
| 1.1 in-engine simple shapes, no .glb | `ship_interior.tscn` subdivided meshes | code review + load smoke test |
| 1.2 corridors + ≥2 rooms, coherent | [Level blockout](#level-blockout) | eye-check |
| 1.3 Surface_Material on surfaces | `ps1_surface` ShaderMaterial per mesh | eye-check |
| 1.4 subdivided surfaces (>1 quad/face) | `BoxMesh`/`PlaneMesh` subdivide_* | eye-check |
| 1.5 plain CSG not a visible warp surface | subdivided meshes carry material; CSG only block-out/collision | code review |
| 1.6 collision shapes | `StaticBody3D`/`CollisionShape3D` | eye-check + load smoke test |
| 1.7 main route 60-120 m, passes clue | ~90 m route, clue in Room_Crew | eye-check |
| 1.8 2-3 optional side rooms | Cabin/Galley/Hold dead-ends | eye-check |
| 1.9 no symbol in addon | files under `lost_souls/` | code review |
| 2.1 Route_Lighting traversable | WorldEnvironment ambient + per-segment omnis | eye-check |
| 2.2 dim enough beam reads | ~0.3 ambient tuned vs beam | eye-check |
| 2.3 battery_full_seconds ≈ 360 via scene | export override in `day1_scene.tscn` (Constraint 1) | code review + load smoke test |
| 2.4 completable with battery dead | ambient + route lights | eye-check |
| 3.1 Player + interior under content_root() | `day1_scene._ready` mount | smoke test |
| 3.2 spawn at SpawnPoint, oriented | place player at `SpawnPoint` transform | smoke test + eye-check |
| 3.3 consume systems unmodified | instance, no edit/subclass | code review |
| 3.4 traverse with existing controls | consumed Player/Flashlight | eye-check |
| 3.5 footstep signal unconsumed | left unconnected | code review |
| 4.1 interact via Input Map polling | `Input.is_action_just_pressed("interact")` | smoke test + code review |
| 4.2 prompt while Targetable & unread | `_process` prompt update | eye-check |
| 4.3 hide prompt when not Targetable | `_process` prompt update | eye-check |
| 4.4 Targetable via is_targetable(2.0, 35) | `InteractMath` call | Properties 3-6 |
| 4.5 reveal text + set clue_found | open ClueDisplay + `GameState.mark_clue_found` | smoke test |
| 4.6 crew distress Clue_Text | [Clue_Text](#clue_text-final) | eye-check |
| 4.7 interact again closes display | `_clue_open` toggle (Constraint 4) | smoke test + eye-check |
| 4.8 hide prompt once read | prompt hidden after found | eye-check |
| 4.9 legible in web build | HUD CanvasLayer above viewport | eye-check (browser) |
| 4.10 no inventory / clue stays | reveal text only, no pickup | code review |
| 5.1 autoload, clue_found/current_day | `GameState` registered | load smoke test |
| 5.2 set via mark_clue_found | `GameState.mark_clue_found` delegates | Property 2 + smoke test |
| 5.3 delegate rules to pure logic | `GameStateLogic` calls | Properties 1,2 |
| 5.4 reset() restores defaults | `GameState.reset` via `default_state` | smoke test |
| 5.5 Day1 calls reset() on start | `day1_scene._ready` | smoke test |
| 5.6 only GameState autoload | project autoload list | code review |
| 5.7 autoload no addon symbol | file under `lost_souls/` | code review |
| 6.1 ending on exit while clue found | `_try_end` → `_run_ending` | smoke test |
| 6.2 no ending without clue | `can_end` false path | smoke test |
| 6.3 Exit_Nudge without clue | show `ExitNudge` | smoke test + eye-check |
| 6.4 gate via can_end | `GameStateLogic.can_end` | Property 1 |
| 6.5 ending fires once | `_ended` latch idempotent | smoke test |
| 6.6 stop input + release mouse | process_mode DISABLED + MOUSE_VISIBLE (Constraint 2) | smoke test + eye-check |
| 6.7 hold ending until reload | `_ended` persists, re-capture blocked | eye-check |
| 6.8 restart affordance reloads | `reload_current_scene()` | eye-check |
| 6.9 ending legible in web build | HUD CanvasLayer | eye-check (browser) |
| 7.1 pure, deterministic functions | `GameStateLogic`/`InteractMath` static | Property 8 |
| 7.2 can_end iff both true | `can_end` | Property 1 |
| 7.3 mark_clue_found no mutation | deep-duplicate then write | Property 2 |
| 7.4 is_targetable range+angle contract | `InteractMath.is_targetable` | Properties 3-6 |
| 7.5 normalize + zero-vector edge cases | `normalized()` + `angle_to` | Property 7 |
| 7.6 range 2.0 m, angle 35 deg | `Day1Scene` constants | code review + Properties 3-5 |
| 7.7 each fn < 40 lines typed | pure modules | code review |
| 7.8 no addon symbol | files under `lost_souls/` | code review |
| 8.1 can_end + is_targetable tested before scene | two pure suites | test suites |
| 8.2 can_end exhaustive truth table | `test_game_state_logic.gd` | Property 1 |
| 8.3 is_targetable property test, seed, 500+, four named props | `test_interact_math.gd` | Properties 3-6 |
| 8.4 is_targetable edge-case tests | same-point + non-normalized | Property 7 |
| 8.5 mark_clue_found test | input unmutated, result true | Property 2 |
| 8.6 tests under game/tests/, none in addon | suites in `game/tests/` | code review |
| 9.1 headless load zero errors | `test_day1_scene.gd` load | smoke test |
| 9.2 reset() in setup each case | suite setup | smoke test |
| 9.3 ending reached with clue+exit | simulate entry | smoke test |
| 9.4 no ending without clue | simulate entry | smoke test |
| 9.5 smoke test under game/tests/, no addon | `test_day1_scene.gd` | code review |
| 10.1 inert labeled stalker placeholder | `StalkerPlaceholder` Marker3D | code review + eye-check |
| 10.2 no enemy behavior | no AI code added | code review |
| 11.1 new code under game/ only | `lost_souls/`, `tests/` | code review |
| 11.2 consume PS1Viewport/Settings/Player/Flashlight unchanged | instance only | code review |
| 11.3 no game symbol in addon | — | code review |
| 11.4 poll actions; forward raw via _input | `is_action_just_pressed`; `_input` look | code review |
| 11.5 single-threaded web-export safe | pure logic, no threads | eye-check (browser) |

## Clue note presentation (Requirement 12, task 14)

Requirement 12 replaces the black `BoxMesh_clue` slab and the black `ClueDisplay` panel with a stained
paper sheet pinned to the Crew Room wall and, when read, a handwritten paper page. It supersedes
Requirement 4.9 only where they differ. This section only adds. No earlier section changes, the addon
is untouched (Req 12.7), and the public HUD contract (`show_clue(text)`, `hide_clue()`,
`is_clue_open()`, `CLUE_TEXT`) is kept (Req 12.1, 12.2).

### Measurements (taken from the code on `feature/clue-note`)

All numbers below were read from the real scene and engine with headless Godot 4.7.2 scripts that were
deleted afterwards. The font itself could not be measured: a download of the Caveat file was blocked in
this session, so the fit analysis uses published Caveat metrics and a gate test (see
[Font size and fit](#font-size-and-fit)).

| Item | Measured value |
|---|---|
| Old `BoxMesh_clue` | size (0.4, 0.5, 0.04), `subdivide_width/height/depth` = 2, 2, 1, **84 triangles** from the mesh arrays |
| `ClueObject` today | `MeshInstance3D` at (52.0, 1.3, -3.96), group `clue`, no children, no script |
| Crew Room wall behind it | `Room_Crew/Wall_z00Mesh`, `BoxMesh_11` size (10.4, 3.0, 0.2) centred at (52.0, 1.5, -4.1) |
| Wall surface facing the room | plane **z = -4.0**, normal **+Z** (the room is on the +Z side), thickness 0.2 m (outer face z = -4.2), spans x 46.8 to 57.2 |
| Old gap | box back face at z = -3.98, so 0.02 m off the wall, front face at -3.94 |
| `Omni_ClueLamp` | (52.0, 2.3, -3.3), 1.2 m from the sheet centre, light reaches the sheet at about 56 degrees from its normal |
| `ps1_surface.gdshader` | `shader_type spatial`, `render_mode vertex_lighting, cull_back, diffuse_lambert, specular_disabled, fog_disabled` |
| Shader uniforms (include file) | `albedo_texture` (`source_color, filter_nearest, repeat_enable`), `albedo_color`, `uv_scale`, `uv_offset`, `use_vertex_color`, **`alpha_cutout`** |
| Alpha in the shader | no alpha output, but `if (alpha_cutout && col.a < 0.5) discard;` exists and the level's `ShaderMaterial_note` already sets `alpha_cutout = false` |
| `PlaneMesh` `FACE_Z`, size (0.3, 0.4) | normal (0, 0, +1), UV (0,0) top-left to (1,1) bottom-right, so the image is upright and not mirrored seen from +Z. `center_offset` (0, 0, -0.025) moves the AABB to z -0.025. |
| Triangles | `PlaneMesh` subdivide (w, d) = (2, 3) gives 24, (3, 4) gives 40, `QuadMesh` 2, `CylinderMesh` radial 6 rings 0 gives 24, `SphereMesh` 6 x 2 gives 36, box 12 |
| Window | no `window/size` or stretch setting, so the viewport is the window (1152 x 648 by default) |
| Existing pck | `index.pck` 1,005,160 bytes (budget 8 MB), total 38.96 MB (budget 50 MB) |
| `Tween.custom_step` | on a paused tween created at least one frame earlier, `custom_step(0.125)` moves a 0.25 s tween to exactly half (alpha 0.5, y 12.0 of 24) |

### Decisions on the open questions

| Open question | Decision |
|---|---|
| 1. Wording | The letter keeps the form the user wrote. `CLUE_TEXT` is not changed. The word check is a position-aware comparison (see [CLUE_BBCODE](#clue_bbcode-and-the-word-match)). |
| 2. Torn-corner alpha | Use the shader's existing `alpha_cutout` uniform. No shader change, no cut geometry, no extra triangles. |
| 3. Wall plane and offset | Wall face is z = -4.0. The main sheet's back face sits at z = -3.982 (gap 0.018 m) through `PlaneMesh.center_offset = (0, 0, -0.022)`. |
| 4. Tested range | Confirmed: widths and heights 16 to 128 inclusive, always including 64 x 80. The Paper_Colour_Range is fixed below. |

### Components and files

| New or changed file | Role |
|---|---|
| `game/lost_souls/ui/note_paper.gd` (new) | `class_name NotePaper`, pure static paper image builder |
| `game/lost_souls/ui/clue_layout.gd` (new) | `class_name ClueLayout`, pure static page geometry, font size and BBCode escape |
| `game/lost_souls/level/clue_note.gd` (new) | `class_name ClueNote`, script on `ClueObject`, builds the two sheet textures at load |
| `game/lost_souls/ui/day1_hud.gd`, `day1_hud.tscn` (changed) | page, dim, letter, open and close tweens |
| `game/lost_souls/level/day1_level.tscn` (changed) | new `ClueObject` sheet, back sheet and pin, `BoxMesh_clue` removed |
| `game/lost_souls/fonts/Caveat[wght].ttf`, `OFL.txt`, `CREDITS.md` (new) | font, licence, credit |
| `README.md` (changed) | one credits row |

`ClueLayout` is not asked for by the requirements. It exists because the testing rule says any pure
logic gets a test before a scene uses it, and the page size, the font size and the BBCode escape are
pure arithmetic and string work that must not hide inside a `CanvasLayer` script.

### NotePaper (pure, static)

`class_name NotePaper extends RefCounted`. No scene, autoload, file or network access (Req 12.40). The
parameter is called `paper_seed` because `seed` is a built-in GDScript function name.

```gdscript
class_name NotePaper
extends RefCounted
## Builds the stained, torn paper image in code. Pure: same arguments, same bytes.

const MIN_SIZE: int = 16                       # tested range, inclusive (Open Question 4)
const MAX_SIZE: int = 128
const SHEET_SIZE: Vector2i = Vector2i(64, 80)  # 3D sheet texture (Req 12.13)
const PAGE_SIZE: Vector2i = Vector2i(48, 80)   # HUD page texture, same 0.6 aspect as the page
const CLUE_SEED: int = 1983                    # front sheet and HUD page, tear in the bottom-left
const CLUE_BACK_SEED: int = 2003               # back sheet, tear in the bottom-right
# Paper_Colour_Range, 8-bit, inclusive, every opaque pixel (Req 12.42, 12.46)
const PAPER_MIN: Vector3i = Vector3i(96, 82, 56)
const PAPER_MAX: Vector3i = Vector3i(248, 236, 196)

static func build(width: int, height: int, paper_seed: int) -> Image
static func build_base(width: int, height: int, paper_seed: int) -> Image   # no scribbles
static func is_torn(x: int, y: int, width: int, height: int, paper_seed: int) -> bool
static func tear_corner(paper_seed: int) -> int            # 0 TL, 1 TR, 2 BL, 3 BR
static func tear_size(width: int, height: int) -> int
static func stain_strength(x: int, y: int, width: int, height: int, paper_seed: int) -> float
static func scribble_rows(width: int, height: int, paper_seed: int) -> PackedInt32Array
static func scribble_dashes(width: int, height: int, paper_seed: int) -> Array[Rect2i]
static func base_colour(x: int, y: int, width: int, height: int, paper_seed: int) -> Vector3i
static func ink_over(colour: Vector3i) -> Vector3i
static func in_paper_range(r: int, g: int, b: int) -> bool
```

**Determinism.** Per-pixel noise uses an integer hash, so a pixel does not depend on any earlier pixel
and `is_torn` is a standalone predicate. The hash is
`h = ((a & M) * 374761393 + (b & M) * 668265263 + (c & M) * 2246822519) & M`, then
`h = ((h ^ (h >> 13)) * 1274126177) & M`, result `h ^ (h >> 16)`, with `M = 0xFFFFFFFF`. The scribble
dash layout uses one `RandomNumberGenerator` with `rng.seed = paper_seed`, created inside the function.
No global RNG, no clock.

**Algorithm, in layer order.**

1. **Base.** Yellowed off-white `(236, 222, 182)` plus one noise value `n` in -4..+4 added to all three
   channels, `n = hash(x, y, seed) % 9 - 4` (low amplitude, about 2%).
2. **Water stain.** Centre `cx = w * (0.3 + 0.4 * u1)`, `cy = h * (0.35 + 0.4 * u2)` with `u1`, `u2` from
   the hash in 0..1. Radius `r = 0.28 * min(w, h)`, `d = distance / r`. Strength
   `s = clamp(0.55 * ring + 0.35 * max(0, 1 - d), 0, 0.6)` with
   `ring = max(0, 1 - |d - 1| / 0.2)`. This gives a darker ring with a fainter filled interior. The
   pixel is `lerp(base + n, (150, 108, 60), s)`, rounded.
3. **Scribble rows.** `n_rows = 6 + hash(seed, 31, 3) % 3`, so 6, 7 or 8. Row y values are spread
   evenly from `round(0.16 h)` to `round(0.86 h)`. Each row is a run of random dashes: start at
   `margin + 0..2` (margin `max(1, round(0.1 w))`), dash length 2..6 px, gap 1..3 px, an occasional
   one-pixel up or down wobble per dash, and with 30% probability the row ends early. A dash is a
   1 px tall `Rect2i`, never a glyph. Each non-torn dash pixel becomes
   `lerp(pixel, (80, 68, 52), 0.55)`.
4. **Torn corner.** `tear_corner = hash(seed, 7, 1) % 4`. With `(dx, dy)` the pixel's distance from that
   corner, `is_torn = dx + dy + jag < tear_size`, where `jag = hash(dx - dy + 256, 11, seed) % 5 - 2`
   (-2..+2) makes the edge ragged and `tear_size = max(3, round(0.22 * min(w, h)))`. A torn pixel has
   alpha 0, every other pixel has alpha 255. At the corner pixel `dx + dy = 0` and `jag <= 2 < 3 <=
   tear_size`, so the corner pixel is always torn for every size and seed.

**Format.** The image is built from a `PackedByteArray` with
`Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)`: RGBA8, no mipmaps (Req 12.13). Each
function is under 40 lines and typed.

**Paper_Colour_Range (resolves part of Open Question 4).** Per channel, inclusive, 8-bit:

| Channel | Min | Max | Observed over 500 random sizes and seeds |
|---|---|---|---|
| R | 96 | 248 | 106 to 240 |
| G | 82 | 236 | 91 to 226 |
| B | 56 | 196 | 70 to 186 |

The bounds leave at least 8 levels of margin on each side of what was measured. They are written as
8-bit integers and compared with `Color.r8/g8/b8`, so no float rounding enters the tests. "Darker than
the base" is checked per pixel (ink over a pixel against the same pixel without ink, by luminance), not
against a global threshold, because the darkest stained paper is darker than the lightest inked paper.
Property 14 states that check.

**Prototype result.** The algorithm above was run as a throw-away script over 500 random widths and
heights in 16..128 with random seeds (fixed generator seed 12345): 0 size or format failures, 0
determinism failures, 0 alpha values other than 0 or 255, 0 alpha-0 pixels outside `is_torn`, 0 builds of
64 x 80 or larger without a torn pixel, 0 scribble row counts outside 6 to 8, 0 scribble pixels not
darker than the same pixel without scribbles. The smallest torn area seen was 7 pixels and the largest
3.0% of the image. Cost on the desktop: 128 x 128 in 27 ms, 64 x 80 in 8 ms. Seed 1983 at 64 x 80 has
7 scribble rows, 63 dashes and 109 torn pixels (2.1%), tear in the bottom-left. The throw-away image was
viewed: a brown ring stain, rows of dashes, a clipped corner.

### The 3D note

**Decision on the torn corner (Open Question 2): `alpha_cutout`.** `ps1_surface` already declares
`uniform bool alpha_cutout` and discards fragments with alpha below 0.5, and `NotePaper` writes only
alpha 0 or 255. Setting `shader_parameter/alpha_cutout = true` on the sheet materials cuts the torn
corner with no addon change. Alternatives and why not:

| Option | Triangles | Verdict |
|---|---|---|
| `alpha_cutout = true` on the existing shader | 0 extra | **Chosen.** Pixel-exact corner, matches the texture, matches how the HUD page shows the same tear |
| Move the corner vertices of an `ArrayMesh` | 0 extra but a hand-built mesh | Cut follows the 10 cm vertex grid, not the ragged pixel edge, and needs mesh code and a test |
| Material transparency (`StandardMaterial3D`) | 0 extra | Not possible: the sheet must use the `ps1_surface` `ShaderMaterial` (Req 12.12) |

**Meshes.** Both sheets are `PlaneMesh` with `orientation = FACE_Z`, `size = (0.3, 0.4)` (Req 12.8),
`subdivide_width = 2`, `subdivide_depth = 3`. The 3 by 4 cell grid (10 cm cells) lets vertex jitter and
affine warp read across the sheet while keeping the count low.

**Placement (Open Question 3).** `ClueObject` keeps its origin (52.0, 1.3, -3.96) (Req 12.3) and gets
its tilt as a rotation about its own Z axis, which is the wall normal. A rotation about Z does not change
any z value, so offsets along z are the same in local and world space.

| Part | Local z | World z | Gap to wall (z = -4.0) |
|---|---|---|---|
| Wall surface | | -4.000 | |
| Back sheet (`SheetBack`) | -0.028 (node position) | -3.988 | 0.012 m |
| Front sheet (`ClueObject` mesh) | -0.022 (`PlaneMesh.center_offset`) | -3.982 | **0.018 m** (limit 0.02) |
| Pin centre | -0.016, height 0.012 so it spans -0.022 to -0.010 | -3.976 | sits on the front sheet |

The front face (+Z) faces the room and the sheet never reaches z = -4.0, so it cannot intersect the wall
(Req 12.10, 12.11). Sheets are 0.006 m apart. Snapping in the vertex shader moves vertices sideways on
screen but not their depth, and the sheets are read nearly head-on, so a 6 mm separation is acceptable;
see [Risks](#risks).

**Tilt (Req 12.14).** Exactly **-6.0 degrees** about Z (clockwise as seen from the room), inside the 5
to 8 degree band. As a scene value the node transform is
`Transform3D(0.994522, 0.104528, 0, -0.104528, 0.994522, 0, 0, 0, 1, 52.0, 1.3, -3.96)`; the smoke test
reads back `rotation_degrees.z` and requires -6.0 within 0.01, so a wrong row-major reading is caught.

**Node structure.**

```
ClueObject          MeshInstance3D  (group "clue", script clue_note.gd, class ClueNote, tilt -6 deg)
                    mesh = PlaneMesh_clue (FACE_Z 0.3 x 0.4, 2 x 3 subdivisions, center_offset z -0.022)
                    material = ShaderMaterial_note
├── SheetBack       MeshInstance3D  position (0.03, -0.02, -0.028), rotation +4 deg relative (net -2 deg)
│                   mesh = PlaneMesh_clue_back (same size and subdivisions, no center_offset)
│                   material = ShaderMaterial_note_back
└── Pin             MeshInstance3D  position (0, 0.17, -0.016), rotated 90 deg about X so the axis is Z
                    mesh = CylinderMesh (radius 0.008, height 0.012, radial_segments 6, rings 0)
                    material = ShaderMaterial_pin
```

- **Second sheet: included.** The budget allows it (table below). It is offset 0.036 m in the sheet plane
  (`hypot(0.03, 0.02)`, inside 0.01 to 0.05, Req 12.16), same size, same shader, same texture rules.
- **Pin.** A 6-sided cylinder, 0.016 m across and 0.012 m long (every dimension at most 0.03, Req 12.15),
  at the top centre of the front sheet (0.03 m below its top edge). It reuses `ps1_surface` with
  `albedo_color = (0.12, 0.12, 0.14)` (every channel at most 0.2), `alpha_cutout = false` and no texture
  (the sampler's white default times the dark colour). The tear of the front sheet is bottom-left, so it
  never meets the pin.
- **Materials in the scene file.** `ShaderMaterial_note` changes from tint `(1, 0.95, 0.8)` and the gray
  box texture to `albedo_color = (1, 1, 1, 1)`, `alpha_cutout = true`, no texture in the file (the script
  sets it). `ShaderMaterial_note_back` is the same. `ShaderMaterial_pin` is described above. Each sheet
  has its own material because each gets its own texture.
- **`BoxMesh_clue` is deleted** from `day1_level.tscn` (Req 12.9).

**Texture at runtime.** `ClueNote` is attached to `ClueObject`. Nothing here is an autoload (steering:
only `GameState` and `AudioManager`).

```gdscript
class_name ClueNote
extends MeshInstance3D
## Gives the two clue sheets their NotePaper textures when the level loads.

@onready var _back: MeshInstance3D = $SheetBack


func _ready() -> void:
	_apply_texture(self, NotePaper.CLUE_SEED)
	_apply_texture(_back, NotePaper.CLUE_BACK_SEED)


static func make_texture(paper_seed: int) -> ImageTexture:
	var size: Vector2i = NotePaper.SHEET_SIZE
	return ImageTexture.create_from_image(NotePaper.build(size.x, size.y, paper_seed))


func _apply_texture(sheet: MeshInstance3D, paper_seed: int) -> void:
	var material: ShaderMaterial = sheet.mesh.surface_get_material(0) as ShaderMaterial
	material.set_shader_parameter("albedo_texture", make_texture(paper_seed))
```

`@onready` holds the child reference, `_ready` runs once, and nothing touches `get_node` per frame. The
texture is a 64 x 80 `ImageTexture` with no mipmaps, and the shader's sampler is `filter_nearest`, so
nearest filtering needs no change to the addon (Req 12.13). Two builds cost about 16 ms on the desktop.

**Triangle table (Req 12.17, 12.18).**

| Part | Before | After |
|---|---|---|
| `BoxMesh_clue` (0.4 x 0.5 x 0.04, 2/2/1) | 84 | removed |
| Front sheet `PlaneMesh` 2 x 3 | | 24 |
| Back sheet `PlaneMesh` 2 x 3 | | 24 |
| Pin `CylinderMesh` radial 6, rings 0 | | 24 |
| **Total** | **84** | **72** |

72 is at most 84. The smoke test sums the triangle count of `ClueObject` and every descendant mesh from
the mesh arrays and asserts the sum is at most 84. The progress notes record 84 and 72.

### The HUD page

**Node structure.** `ClueDisplay` keeps its name and its place as a child of `Day1Hud`, but changes type
from `Panel` to a full-rectangle `Control` and becomes the container. No test references `ClueDisplay` or
`ClueLabel` by path (the old `ClueLabel` is removed). Only `Day1Hud` reads those paths.

```
Day1Hud (CanvasLayer, layer 10)
└── ClueDisplay   Control  full rect, mouse_filter IGNORE, visible = false
    ├── ClueDim   ColorRect  full rect, color (0, 0, 0, 0.45), mouse_filter IGNORE   (drawn first = under the page)
    └── CluePage  TextureRect  nearest filter, rotation -1.5 deg, mouse_filter IGNORE
        └── ClueLetter  RichTextLabel  bbcode_enabled, Ink colour, Caveat font, linear filter
```

`CluePage` uses `texture_filter = TEXTURE_FILTER_NEAREST` (value 1), `expand_mode = EXPAND_IGNORE_SIZE`,
`stretch_mode = STRETCH_SCALE` and a 48 x 80 `ImageTexture` from `NotePaper.build_base(48, 80, CLUE_SEED)`
(`NotePaper.PAGE_SIZE`) made in `_ready`. The page uses the base layer (paper, stain, torn corner) and not
`build`, because the scribble rows struck through the letter in the task 14.16 render check; the letter
takes the place of the scribbles. Only the 3D `Clue_Sheet` uses `build` with the scribble rows (Req 12.20, 12.42). A `TextureRect` is chosen over a `StyleBoxTexture` because it scales one texture to
any page size without nine-patch margins, and its alpha-0 pixels leave the torn corner see-through to
the dim. The 48 x 80 image has aspect 0.6 against the page's 0.5897, so pixels are 1.7% off square, which
nearest filtering hides. `ClueLetter` sets `texture_filter = TEXTURE_FILTER_LINEAR` explicitly. Without
it the text would inherit the page's nearest filter and its glyphs would look jagged under the -1.5
degree rotation. No close hint, button or key prompt exists (Req 12.6), so the only children are the
dim, the page and the letter.

**Sizing (Req 12.19, 12.21).** Pure, in `ClueLayout`:

```gdscript
class_name ClueLayout
extends RefCounted
## Pure geometry for the clue page. Heights and widths are in window pixels.

const PAGE_W_PER_H: float = 0.46
const PAGE_H_PER_H: float = 0.78
const PAGE_TILT_DEG: float = -1.5
const BASE_FONT_PX: int = 22      # at WINDOW_H_REF
const WINDOW_H_REF: float = 648.0
const MIN_FONT_PX: int = 12
const PAD_RATIO: float = 0.06     # letter inset on all four sides, of the page width / height
const LINE_SEP_RATIO: float = 0.14  # negative line separation, of the font size

static func page_rect(window: Vector2) -> Rect2     # centred, 0.46 h x 0.78 h
static func font_size(window_h: float) -> int       # max(MIN_FONT_PX, round(22 * h / 648))
static func line_separation(font_px: int) -> int    # -round(0.14 * font_px)
static func letter_margins(page: Vector2) -> Vector4   # left, top, right, bottom in px
static func escape_bbcode(text: String) -> String
```

| Window | Page size | Page top-left | Font px | Line separation |
|---|---|---|---|---|
| 1152 x 648 | 298.1 x 505.4 | (426.9, 71.3) | 22 | -3 |
| 1920 x 1080 | 496.8 x 842.4 | (711.6, 118.8) | 37 | -5 |

**Resize.** `Day1Hud._ready` connects `get_viewport().size_changed` to `_on_viewport_resized`, which calls
the public method `layout_for(window: Vector2)`. That method sets the page size and position, the
`pivot_offset` to half the page size (so the -1.5 degree rotation turns around the page centre), the
letter margins, the font size overrides and the line separation. `show_clue` also calls it, so a window
change while the page is closed is picked up on the next open. A resize while a tween runs kills the
tween and puts the page in its end state for the current flag (open: alpha 1 at rest position, closing:
hidden). The tests call `layout_for(Vector2(1152, 648))` and `layout_for(Vector2(1920, 1080))` directly.
A window narrower than 0.46 times its height (portrait) is not supported and the page is not clamped.

**Ink and font.** `INK_COLOUR = Color(0.16, 0.11, 0.08)` (hex `291c14`) goes in as
`theme_override_colors/default_color` on the letter. The letter uses the Caveat `FontFile` as
`normal_font` and a `FontVariation` (base Caveat, `variation_opentype = {2003265652: 700.0}`, where
2003265652 is the tag of `wght`) as `bold_font`. Both sizes are set through `normal_font_size` and
`bold_font_size`.

#### Font size and fit

The rule is `font_px = max(12, round(22 * window_h / 648))`: 22 px at 648, 37 px at 1080, proportional
within half a pixel (Req 12.23). Every geometry value scales with the window height, so the fit is the
same problem at every size, differing only in rounding.

**What was measured.** With Godot's built-in font, the letter at 22 px in a 238 x 424 px area needs 651 px
over 21 lines, and does not fit. That font is much wider than Caveat, so it only shows the letter is
long. The built-in font is not a valid proxy and the real file could not be loaded here.

**What is estimated (not measured).** Published Caveat figures put the average character width at about
0.36 em and a line height near 1.2 to 1.26 em ([Everything Fonts, Caveat](https://everythingfonts.com/font/caveat)).
Letter text is 96, 58 and 71 characters in its three paragraphs, plus a 23 character greeting.

| Window | Letter area (88% of page) | Chars per line (0.36 em, 90% wrap efficiency) | Lines | Line height after -0.14 em | Needed | Margin |
|---|---|---|---|---|---|---|
| 1152 x 648 | 262 x 445 px | about 30 | 12 text + 5 blank = 17 | 27.7 - 3 = 24.7 px | 420 px | 25 px (5.6%) |
| 1920 x 1080 | 437 x 741 px | about 30 | 17 | 46.6 - 5 = 41.6 px | 707 px | 34 px (4.6%) |

The margin is about one line, so the estimate does not prove the fit. It fails if the average advance
is above about 0.38 em (the second paragraph then wraps to three lines). The fit is therefore a gate, not
an assumption: `test_clue_page.gd` loads the real font, lays the letter out with a real
`RichTextLabel`, and asserts `get_content_height() <= size.y` at 1152 x 648, 1280 x 720, 1920 x 1080 and
2560 x 1440. The task that adds the font runs it first. If it fails, the tuning levers in order are:
`PAD_RATIO` 0.06 to 0.05, `LINE_SEP_RATIO` 0.14 to 0.18, and, only with the user's agreement because it
changes the letter's literal blank lines, shorter blank lines through `[font_size]`. The 22 px floor is
never lowered.

#### CLUE_BBCODE and the word match

```gdscript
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
```

The lines are the eleven of Req 12.26 in order (greeting, blank, three body paragraphs separated by
blank lines, the bold line, blank, the right-aligned signature). `#291c1466` is the ink hex `291c14`
with alpha `66` hex = 102/255 = 40%, inside 35% to 45% (Req 12.28). Only "in stages," and "under us" sit
inside colour tags, so "water", "bulkheads" and "no accident" take the full `default_color` (Req 12.29).
A test builds the hex from `Color(INK_COLOUR, 0.40).to_html(true)` and checks it equals `291c1466`.

**Open Question 1: confirmed.** Comparing words ignoring case and punctuation, both texts have 53 words.

```
CLUE_TEXT  (53): the atlantis went down wrong fast and in stages like the sea was taking her a deck
                 at a time water came through bulkheads that were sealed an hour ago whatever
                 drowned the old land under us is taking the ship the same way this was no accident
                 crew | to whoever finds this
CLUE_BBCODE (53): to whoever finds this | the atlantis went down wrong fast and in stages like the
                 sea was taking her a deck at a time water came through bulkheads that were sealed
                 an hour ago whatever drowned the old land under us is taking the ship the same way
                 this was no accident crew
```

The `|` marks the only difference: "to whoever finds this" (4 words) moves from the tail of `CLUE_TEXT` to
the head of the letter. So with `t` = `CLUE_TEXT` words and `l` = letter words (tags stripped, lowercased,
non-alphanumerics removed), the test requires `l[0..3] == t[-4..-1]`, `l[4..-2] == t[0..-6]`, and
`l[-1] == t[-5]` ("crew"). The throw-away check of exactly this rule printed `true`.

**How `show_clue(text)` chooses the form.** The signature and default stay:

```gdscript
func show_clue(text: String = CLUE_TEXT) -> void:
    _clue_letter.text = CLUE_BBCODE if text == CLUE_TEXT else ClueLayout.escape_bbcode(text)
    ...
```

The default (and any caller passing `CLUE_TEXT`, as `day1_scene.gd` does) shows the letter. Any other
string is shown as plain text in the ink colour: `escape_bbcode` replaces each `[` with `[lb]`, which the
`RichTextLabel` renders as a literal `[` (checked: `a [lb]b` parses to `a [b`), so user text cannot
inject tags.

### The open and close tween

`day1_scene.gd` is unchanged. In `_handle_interact_press` it still calls `_hud.show_clue()` and then
`GameState.mark_clue_found()` in the same call, and `_hud.hide_clue()` then `notify_note_closed()`. The
HUD never touches `GameState` (it stays a dumb view), so the "GameState flag in the same frame" of Req
12.34 is the scene controller's existing behaviour, and the tween cannot delay it.

State is a flag, not the node's visibility:

```gdscript
var _clue_open: bool = false
var _clue_tween: Tween
var _page_rest: Vector2

func is_clue_open() -> bool:
    return _clue_open

func show_clue(text: String = CLUE_TEXT) -> void:
    _clue_open = true
    _kill_clue_tween()
    _clue_letter.text = CLUE_BBCODE if text == CLUE_TEXT else ClueLayout.escape_bbcode(text)
    layout_for(_window_size())
    _clue_display.visible = true
    _clue_page.position = _page_rest + Vector2(0.0, CLUE_SLIDE_PX)
    _clue_page.modulate.a = 0.0
    _clue_dim.modulate.a = 0.0
    _clue_tween = create_tween().set_parallel(true)
    _clue_tween.tween_property(_clue_page, "modulate:a", 1.0, CLUE_FADE_IN_S)
    _clue_tween.tween_property(_clue_page, "position:y", _page_rest.y, CLUE_FADE_IN_S)
    _clue_tween.tween_property(_clue_dim, "modulate:a", 1.0, CLUE_FADE_IN_S)

func hide_clue() -> void:
    if not _clue_open:
        return
    _clue_open = false
    _kill_clue_tween()
    _clue_tween = create_tween().set_parallel(true)
    _clue_tween.tween_property(_clue_page, "modulate:a", 0.0, CLUE_FADE_OUT_S)
    _clue_tween.tween_property(_clue_dim, "modulate:a", 0.0, CLUE_FADE_OUT_S)
    _clue_tween.chain().tween_callback(_finish_clue_hide)
```

Constants: `CLUE_SLIDE_PX = 24.0`, `CLUE_FADE_IN_S = 0.25`, `CLUE_FADE_OUT_S = 0.15`. Transitions are linear
so tests can assert the midpoint. `_finish_clue_hide` sets `_clue_display.visible = false` only if
`_clue_open` is still false. `_kill_clue_tween` kills a valid running tween, the same pattern as the
existing `_nudge_tween`.

```mermaid
stateDiagram-v2
    [*] --> Closed
    Closed --> Opening: show_clue (flag true now)
    Opening --> Open: tween ends after 0.25 s
    Opening --> Closing: hide_clue (flag false now)
    Open --> Closing: hide_clue (flag false now)
    Closing --> Closed: tween ends after 0.15 s, display hidden
    Closing --> Opening: show_clue (old tween killed, restarts from alpha 0)
    Closed --> Closed: hide_clue (no-op)
```

- **Rapid show and hide.** Every call kills the previous tween before it makes a new one, so two tweens
  never fight over `modulate:a`. A `show_clue` during the fade-out restarts from alpha 0 and a 24 px
  offset, which is a one-frame pop on a rare double press. The flag is always the last call's answer.
- **Engine delta.** `create_tween()` is bound to the `Day1Hud` node with the default idle process mode,
  so it advances by the engine's frame delta. No `create_timer`, no `Time` call. The HUD is never
  paused (the scene pauses only the Player and Stalker through their `process_mode`).
- **`show_ending` and `show_catch`** currently set `_clue_display.visible = false` directly. They call a
  new `_close_clue_now()` instead (kill the tween, flag false, hide) so a fade-out cannot run under the
  ending or catch screen.
- **Placement in the file.** `test_day_line_code_uses_no_tween` fails if the word `Tween` appears
  anywhere after `func show_day_line`. All new clue code goes above that function.

**Verifying timing without waiting.** `Day1Hud` gets a read-only `clue_tween() -> Tween` accessor. A test
waits one frame after spawning (the tween must be at least one frame old, as measured), calls
`show_clue()`, calls `tw.pause()`, then `tw.custom_step(0.125)` and asserts page alpha 0.5, offset 12 px
of 24 and `is_clue_open()` already true. A total of 0.23 s still has alpha below 1, and a total of 0.27 s has alpha 1
at the rest position, which brackets 0.25 s within the 0.02 s tolerance. `hide_clue()` is checked the same way at 0.075 s (alpha 0.5, flag already false)
and at 0.16 s (alpha 0, `ClueDisplay` hidden, dim hidden). No test sleeps.

### Font

| Item | Value |
|---|---|
| Files | `game/lost_souls/fonts/Caveat[wght].ttf` (at most 409,600 bytes (400 KiB), about 394 KiB), `OFL.txt` (Req 12.36) |
| Source | `ofl/caveat` in `https://github.com/google/fonts`, taken from one commit |
| `CREDITS.md` | Caveat, Pablo Impallari, SIL OFL 1.1, `https://github.com/google/fonts/tree/main/ofl/caveat`, and the `google/fonts` commit hash. **The hash is filled in by the task that downloads the files**, from the exact commit it fetched. Nothing is downloaded by the spec work (Req 12.37). |
| `README.md` | one row in "Credits and third-party disclosure": Caveat, Pablo Impallari, SIL OFL 1.1, `game/lost_souls/fonts/CREDITS.md` |

**Import settings** (the editor writes `Caveat[wght].ttf.import`, a generated sidecar like the other
`.import` files in the repo, not a downloaded file): antialiasing grayscale, `generate_mipmaps = false`,
`multichannel_signed_distance_field = false`, `hinting = None` (hinting snaps glyphs to the pixel grid
and the page is rotated -1.5 degrees, so it adds nothing), `subpixel_positioning` auto,
`allow_system_fallback = true`, `compress = true`, no preloaded glyphs. Weight: the file's default
instance is `wght` 400, so the normal font needs no variation setting, and bold is the `FontVariation`
at 700 above. The names contain square brackets, so scripts that glob the file must use
`-LiteralPath`.

**Size and web export.** Adding about 394 KB to the 1,005,160 byte pck gives about 1.40 MB against the 8
MB budget, and the 38.96 MB total grows by under 0.4 MB against 50 MB. The imported font data is
stored in the pck as a normal resource, no export filter or preset change is needed, and the default
theme font that Labels already use proves FreeType text works in the single-threaded build. Whether
variable-font weight (the bold line) renders in the web template's text server is not verified, see
[Risks](#risks).

### Correctness properties for Requirement 12

*A property is a characteristic or behavior that should hold true across all valid executions of a
system. These continue the numbering of the properties above. Each runs 500 iterations at fixed fuzzer
seed 42 with gdUnit4 fuzzers (`Fuzzers.rangei`, `FloatFuzzer`), in the style of `test_interact_math.gd`.*

**Generators.** `width`, `height`: `Fuzzers.rangei(16, 128)` each. `paper_seed`: `Fuzzers.rangei(0,
2147483647)`. For the "64 x 80 or larger" property: width 64 to 128, height 80 to 128. Window height:
`rangei(648, 4320)` for font rules and `rangei(360, 2160)` for page rules, with window width
`ceil(height * aspect)` and aspect from `FloatFuzzer(1.0, 3.0)`. Every property also runs a fixed
example at 64 x 80.

#### Property 9: Image size and format

*For all* widths and heights in 16 to 128 and all seeds, `NotePaper.build` returns an `Image` of exactly
that width and height, format `FORMAT_RGBA8`, with no mipmaps.

**Validates: Requirements 12.13, 12.40, 12.44**

#### Property 10: Same seed and size give identical bytes

*For all* widths, heights and seeds, building twice with the same arguments gives byte-identical image
data, and a different seed changes the data for at least one pixel in every 64 x 80 sample.

**Validates: Requirements 12.41, 12.45**

#### Property 11: Opaque pixels are fully opaque and inside the paper colour range

*For all* widths, heights and seeds, every pixel with alpha above 0 has alpha 255 and R, G, B inside
`PAPER_MIN` and `PAPER_MAX` (inclusive).

**Validates: Requirements 12.42, 12.46**

#### Property 12: Alpha-0 pixels are exactly the torn corner

*For all* widths, heights and seeds, a pixel has alpha 0 if and only if `NotePaper.is_torn(x, y, w, h,
seed)` is true for that pixel, and every torn pixel lies within `tear_size` of the corner chosen by
`tear_corner(seed)` (so no alpha-0 pixel exists outside the torn corner).

**Validates: Requirements 12.42, 12.47**

#### Property 13: The torn corner is never empty

*For all* widths 64 to 128, heights 80 to 128 and seeds, the image has at least one alpha-0 pixel. The
test also checks the stronger fact that the corner pixel itself is torn for every size in 16 to 128.

**Validates: Requirements 12.48**

#### Property 14: Scribble rows are 6 to 8 and darker than the paper under them

*For all* widths, heights and seeds, `scribble_rows` has 6, 7 or 8 entries, each y inside the image, and
every non-torn pixel covered by a rectangle from `scribble_dashes` has lower luminance in `build` than at
the same position in `build_base`, and its colour still lies in the paper colour range.

**Validates: Requirements 12.42**

#### Property 15: Page geometry scales with window height

*For all* window heights 360 to 2160 and aspect ratios 1.0 to 3.0, `ClueLayout.page_rect` has width within
1% of the window height of `0.46 * height`, height within 1% of `0.78 * height`, a centre within 1 px of the
window centre, and lies inside the window.

**Validates: Requirements 12.19**

#### Property 16: Font size is proportional to window height and never below 22 at 648

*For all* window heights 648 to 4320, `ClueLayout.font_size` is at least 22, within 0.5 px of
`22 * height / 648`, and never decreases as the height grows.

**Validates: Requirements 12.23**

#### Property 17: Escaped text renders as itself

*For all* strings of length 0 to 40 drawn from letters, spaces, `[`, `]`, `/`, `b`, `lb` and `color=`,
a `RichTextLabel` with `bbcode_enabled = true` given `ClueLayout.escape_bbcode(text)` has
`get_parsed_text()` equal to `text`. This keeps `show_clue(other_text)` free of tag injection.

**Validates: Requirements 12.1, 12.24**

PBT does not apply to the scene wiring, tween timing, font fit or the fixed `CLUE_BBCODE` text. Those are
example tests below.

### Tests

**New files** (all under `game/tests/`, none under the addon):

| File | Kind | Covers |
|---|---|---|
| `test_note_paper.gd` | properties 9 to 14 plus 64 x 80 examples (seed 1983 has a torn bottom-left pixel `(0, 79)`, an opaque centre pixel, 7 scribble rows, torn share between 1% and 4%) | 12.13, 12.40 to 12.48 |
| `test_clue_layout.gd` | properties 15 to 17, example sizes 1152 x 648 and 1920 x 1080 | 12.19, 12.21, 12.23 |
| `test_clue_note_scene.gd` | examples on the loaded level | 12.3, 12.8 to 12.18 |
| `test_clue_page.gd` | examples on the HUD scene | 12.1, 12.2, 12.6, 12.20 to 12.35 |
| `test_clue_font_files.gd` | file checks | 12.36, 12.38, 12.39 |

`test_clue_note_scene.gd`: the level file text has no `BoxMesh_clue`; `ClueObject` is at (52, 1.3, -3.96)
in group `clue` with a `PlaneMesh` of 0.3 x 0.4 (within 0.02); the material's shader path is
`ps1_surface.gdshader`, `alpha_cutout` is true and the texture is a 64 x 80 `ImageTexture` whose image
has no mipmaps; `rotation_degrees.z` is -6.0 and its absolute value is in 5 to 8; the sheet's back-face
z minus the wall's front z (-4.0 from `Wall_z00Mesh`) is between 0 and 0.02 and the sheet's front
normal points to +Z; the pin is a child at the sheet's top centre, every dimension at most 0.03, every
colour channel at most 0.2; the back sheet is 0.01 to 0.05 m away in plane with the same size, shader
and texture rules; the summed triangle count of `ClueObject` and its descendants is at most 84 (and is 72).

`test_clue_page.gd`: the node tree (dim, page, letter, no Label or Button inside `ClueDisplay`); dim
colour `(0, 0, 0, 0.45)`, `mouse_filter` IGNORE, and its child index is below the page's; page size and
position at 1152 x 648 and 1920 x 1080 (within 1%); rotation -1.5 within 0.1 degrees; `texture_filter`
nearest on the page; the page texture image equals `NotePaper.build_base(48, 80, CLUE_SEED)` byte for byte
and differs from `NotePaper.build(48, 80, CLUE_SEED)`; letter `bbcode_enabled`, default colour equals `INK_COLOUR`, font resource path ends
in `Caveat[wght].ttf`; the CLUE_BBCODE word match and tag checks (only the two phrases inside colour
tags, alpha 40%); default `show_clue()` shows the letter and `show_clue("x [b]y")` shows the literal
text; flag and visibility rules of Req 12.34, 12.35; tween timings by `custom_step` as described; rapid
`show, hide, show` leaves one valid tween and a true flag; `show_ending` after `show_clue` leaves the
display hidden; the letter fits at the four window sizes (the gate).

**Existing tests that change (one for one).**

| Test | Change | Why |
|---|---|---|
| `test_ship_dressing_collision_smoke.gd`, row `"ClueObject\|52,1.3,-3.96\|ms=0.4,0.5,0.04;g=clue"` in `GAMEPLAY_ROWS` | replaced by `"ClueObject\|0.994522,0.104528,0,-0.104528,0.994522,0,0,0,1,52,1.3,-3.96\|g=clue"` | the node is tilted, so the row needs the 12-number transform form the helper already supports, and the `ms` key casts the mesh to `BoxMesh`, which would fail on a `PlaneMesh`. The mesh size moves to `test_clue_note_scene.gd` |

No other existing test changes. `test_day1_smoke.gd`, `test_stalker_smoke.gd`, `test_stalker_door_smoke.gd`
and `test_controls_card_scene.gd` read `is_clue_open()`, the `clue` group and `Day1Hud.PROMPT_READ_TEXT`,
all unchanged and answered at once by the flag. `test_day_line.gd` stays green only because the clue
code sits above `show_day_line`. The 716-test baseline is recorded in Req 12.49, and the progress notes
record the new total.

### Risks

| Risk | Effect | Mitigation |
|---|---|---|
| The letter may not fit at 22 px | clipped text, breaks Req 12.23 | The estimate leaves only about 5% margin. A real-font gate test runs when the font is added, with three tuning levers ordered above |
| Bold weight in the web template | the bold line may look regular if the web text server lacks variable-font axes | Chrome check (Req 12.50). Fallback: `FontVariation.variation_embolden` instead of the `wght` axis |
| Font fallback boxes in the web export | missing glyphs such as the em dash | The Caveat file covers the General Punctuation block (the dash is in the letter). Req 12.50 Chrome check, and `allow_system_fallback` stays true |
| Sheet z-fighting with the wall | flicker at grazing angles. Vertex snapping shifts vertices sideways, and on a wall seen at a steep angle that can move interpolated depth by more than the 18 mm gap | The note is read head-on inside 2 m, so this needs a grazing view. The gap is at its allowed limit (0.018). If an eye check shows flicker, raise the sheet gap to 0.02 and re-check |
| Front and back sheet 6 mm apart | same flicker, between the two sheets | Same head-on reading. The back sheet could drop to z -0.030 for a 8 mm gap if needed |
| Tween against the instant flag | a reader could see the page still fading while `is_clue_open()` is false, or a press during the fade-in toggling it back | The flag is the only state the controller reads and tests assert it first. A press during the fade-out reopens from alpha 0, a one-frame pop |
| `alpha_cutout` and the post pass | the cut corner shows the wall behind, not transparency blending | Intended. The discard is hard-edged, matching PS1 colour-key transparency |
| Stale fallback boxes in the level | an old `ShaderMaterial_note` texture reference (`gray_box_albedo.png`) left on the sheet would show a grey box texture if `ClueNote` fails to run | The scene file carries no texture, so a missing script shows a plain tinted sheet, not a stale texture. The scene test asserts the texture is an `ImageTexture` |
| Hand-written Transform3D in the scene file | a wrong row or column order would tilt the sheet the wrong way | The smoke test reads `rotation_degrees.z` back and requires -6.0 |
| Bracket characters in the font file name | PowerShell globbing in export and pack-scan scripts | Use `-LiteralPath`. Godot itself handles the name |
| Rotated text in the browser | glyph edges soften at -1.5 degrees | Linear filter on the letter, hinting off. Eye check in Chrome |

### Render-review fixes (task 15)

The windowed render review of task 14 found four faults. Each fix is small and local.

- **Hint (Req 12.53).** `Day1Hud.show_clue()` calls `hide_hint()`, which already hides `_hint_line` and
  stops its timer. `hide_clue()` does not restore the hint, and nothing else calls `show_hint()` on
  close.
- **Lamp (Req 12.54).** `Omni_ClueLamp` `light_energy` goes from 1.2 to 0.6. Colour `(1, 0.82, 0.55)`,
  range 3.0 and attenuation 1.5 are kept. The flat-coloured sheet was blown out to white by lamp plus
  flashlight.
- **Paper (Req 12.54).** If the sheet still renders near white after the lamp change, darken the
  `NotePaper` base from `(236, 222, 182)` to about `(214, 196, 150)`. The result stays inside
  `PAPER_MIN` `(96, 82, 56)` and `PAPER_MAX` `(248, 236, 196)`, so the property bounds do not change. Only
  tests that hard-code the base colour or the stain and scribble contrast against it are adjusted.
  Pass criterion: mean sheet blue <= 0.85 x mean red at 1.4 m and at 2.8 m.
- **Sheet tint (Req 12.54, task 15.2 follow-up).** The flashlight still clipped the sheet at 1.4 m (mean
  (254.5, 253.2, 234.6), B/R 0.922). `ShaderMaterial_note` (front sheet only) sets `albedo_color` to
  `Color(0.64, 0.62, 0.60)`. Windowed opengl3 render, inner 60% of the sheet, flashlight on, eye 1.6 m:
  1.4 m mean (240.7, 208.4, 152.4), B/R 0.633. 2.8 m mean (173.1, 148.2, 106.3), B/R 0.615. No
  all-channel clipping. Scribbles, stain and pin stay visible.
  `ShaderMaterial_note_back` (back sheet) sets `albedo_color` to `Color(0.56, 0.53, 0.50)`, slightly darker
  than the front, because untinted it showed as a white strip along the lower-right edge in the 1.4 m render.
  `test_sheet_albedo_tint_is_warm_and_reduced` pins both tints, requires blue below red on each and the back
  tint no brighter than the front.
- **Pin (Req 12.55).** Give the pin head a darker material, or raise the `Pin` cylinder one size step,
  so the head separates from the sheet at 1.4 m. The triangle count stays unchanged or within 72.
- **Criterion 34 reworded.** `show_clue()` sets the `_clue_open` flag in the same frame. The
  `GameState` flag is set by the `Day1_Level` script (`day1_scene.gd`), not by the HUD, which matches
  the existing flow.

**Tests.** `test_clue_page.gd` calls `show_hint()`, then `show_clue()`, then asserts `_hint_line` is not
visible, and asserts it stays hidden after `hide_clue()`. The tests that cite 12.34 are updated so they
assert only the HUD flag and cite the reworded wording. The two light-table tests that pin the lamp
energy (`test_ship_dressing_smoke.gd`, `test_ship_dressing_collision_smoke.gd`) change 1.2 to 0.6.

### Requirement 12 coverage

| Requirement | Design element | Verified by |
|---|---|---|
| 12.1, 12.2 | `show_clue(text = CLUE_TEXT)`, `hide_clue`, `is_clue_open`, `CLUE_TEXT` kept | `test_clue_page.gd`, existing smoke tests |
| 12.3, 12.4, 12.5 | `ClueObject` origin and group kept, `day1_scene.gd` unchanged | scene test, existing smoke tests |
| 12.6 | no hint, button or prompt node in `ClueDisplay` | `test_clue_page.gd` |
| 12.7 | no addon file touched | review |
| 12.8, 12.9 | `PlaneMesh` 0.3 x 0.4, `BoxMesh_clue` deleted | `test_clue_note_scene.gd` |
| 12.10, 12.11 | gap 0.018 m, front face +Z | `test_clue_note_scene.gd` |
| 12.12, 12.13 | `ps1_surface` `ShaderMaterial`, 64 x 80 `ImageTexture`, nearest sampler, no mipmaps, `alpha_cutout` | `test_clue_note_scene.gd`, Property 9 |
| 12.14 | tilt -6.0 degrees | `test_clue_note_scene.gd` |
| 12.15, 12.16 | `Pin` cylinder, `SheetBack` | `test_clue_note_scene.gd` |
| 12.17, 12.18 | 72 of 84 triangles, progress notes | `test_clue_note_scene.gd`, `docs/progress.md` |
| 12.19, 12.21 | `ClueLayout.page_rect`, `rotation_degrees = -1.5` | Property 15, `test_clue_page.gd` |
| 12.20 | `TextureRect`, nearest filter, `NotePaper.build_base` texture | `test_clue_page.gd` |
| 12.22 to 12.24 | Ink colour, Caveat font, `RichTextLabel` with BBCode | `test_clue_page.gd`, Property 17 |
| 12.23 | `font_size`, fit gate | Property 16, fit gate test |
| 12.25 to 12.29 | `CLUE_BBCODE`, word match, fade tags | `test_clue_page.gd` |
| 12.30, 12.31 | `ClueDim` | `test_clue_page.gd` |
| 12.32, 12.33 | open 0.25 s and close 0.15 s tweens | `test_clue_page.gd` (`custom_step`) |
| 12.34, 12.35 | `_clue_open` flag, `GameState` call stays in `day1_scene.gd` | `test_clue_page.gd`, existing smoke tests |
| 12.53 | `show_clue()` calls `hide_hint()`, no restore | `test_clue_page.gd` |
| 12.54 | lamp energy 0.6, `NotePaper` base darkened only if needed | windowed render check, light-table tests |
| 12.55 | darker or larger pin head, triangles <= 72 | windowed render check, `test_clue_note_scene.gd` |
| 12.36 to 12.39 | font files, `CREDITS.md`, README row | `test_clue_font_files.gd` |
| 12.40 to 12.48 | `NotePaper`, `PAPER_MIN`, `PAPER_MAX`, `is_torn` | Properties 9 to 14 |
| 12.49 to 12.52 | full suite, Chrome check note, small commits, progress and usage notes | task list, `docs/progress.md`, `docs/kiro-usage.md` |
