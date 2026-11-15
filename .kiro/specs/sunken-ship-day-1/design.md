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
