# Design Document

## Overview

The `first-person-controller` feature gives *Atlantis: Lost Souls* a body. It adds a first-person
player who walks a plain gray box room with camera-relative WASD, sprints with Shift, looks around
with the mouse (pitch clamped to ±85°), falls under gravity and is stopped by walls, and emits a
footstep event every 0.5 s while moving on the ground — all rendered through the finished
`PS1Viewport` at 320×240 with the PS1 quirks live-toggleable. It is the **first game-side spec**: it
consumes the completed `ps1_resurrect` addon as a plain user and adds nothing to it.

### What gets built

- **Player scene + script** (`game/lost_souls/player/player.tscn`, `player.gd`): a `CharacterBody3D`
  with a `PitchPivot → Camera3D` rig (yaw applied to the body itself), gravity, camera-relative
  `move_and_slide` movement, sprint, mouse-look via `apply_look()`, and a `footstep` signal.
- **Gray box room** (`game/lost_souls/level/gray_box_room.tscn`): floor, four walls, ceiling built
  from subdivided box meshes with box collision, each surface using the addon's PS1 surface material.
- **Top-level FP scene** (`game/lost_souls/level/fp_scene.tscn`, `fp_scene.gd`): owns a `PS1Viewport`
  instance, mounts the player and room under `content_root()`, applies a `PS1Settings` resource, owns
  mouse capture on window focus, forwards mouse motion into the player, and handles the demo quirk
  toggle keys.
- **PlayerMath** (`game/lost_souls/player/player_math.gd`): a pure static module mirroring the
  movement, look, and footstep math so gdUnit4 can prove it headless.
- **gdUnit4 tests** (`game/tests/test_player_math.gd`): example + property tests for PlayerMath.

### Added vs reused

| Thing | Status | Where |
|---|---|---|
| `PS1Viewport` node (320×240, letterbox, `content_root()`) | **reused, unchanged** | `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn` |
| `PS1Settings` resource + `apply_to(viewport)` | **reused, unchanged** | `res://addons/ps1_resurrect/ps1_settings.gd` |
| PS1 surface material (`ps1_surface.gdshader`) | **reused, unchanged** | `res://addons/ps1_resurrect/shaders/ps1_surface.gdshader` |
| Player scene + `player.gd` | **new** | `game/lost_souls/player/` |
| `PlayerMath` pure module | **new** | `game/lost_souls/player/player_math.gd` |
| Gray box room scene | **new** | `game/lost_souls/level/gray_box_room.tscn` |
| Top-level FP scene + `fp_scene.gd` | **new** | `game/lost_souls/level/` |
| PlayerMath tests | **new** | `game/tests/test_player_math.gd` |
| Input Map actions (`move_*`, `sprint`) | **new** | `project.godot [input]` |

No file under `game/addons/ps1_resurrect/` is edited, subclassed, or imported for private internals,
and no `lost_souls` symbol is referenced from inside the addon (Req 7.5, 8.5, 9.9).

### Done when

The player walks the room with camera-relative WASD at 2.5 m/s, sprints at 4.0 m/s while Shift is
held, mouse-looks with pitch clamped to ±85°, stays on the floor and collides with walls, fires a
`footstep` every 0.5 s while grounded and moving, sees it all through the PS1Viewport at 320×240 with
quirks live-toggleable, and the `PlayerMath` functions pass gdUnit4 headless.

### Out of scope

Jumping, crouching, head-bob, vertical input beyond gravity; combat, interaction, pickups, inventory,
the stalker enemy; real footstep audio and the `AudioManager` autoload (this spec only emits the
signal); multiple rooms, doors, level streaming, save slots; multiplayer.

### Beginner notes (read these first)

- **`CharacterBody3D`** is Godot's node for a player/NPC that moves with code but still collides with
  the world. You set a `velocity` vector each physics frame and call `move_and_slide()`; Godot moves
  the body, slides it along walls it hits, and tells you via `is_on_floor()` whether it is standing
  on something. It does not get pushed around by physics forces — you drive it. That is exactly what
  a walking player wants.
- **Camera-relative movement** means "forward" is wherever the camera is pointing, not a fixed world
  direction. If you turn 90° right and press forward, you walk toward where you are now looking. We
  do this by rotating the 2D input (`W/A/S/D`) by the current yaw to get a 3D world direction. Pure
  math for this lives in `PlayerMath.direction`.
- **Why mouse motion is not pollable.** Held keys have a current state you can *ask for* any time
  (`Input.is_action_pressed("sprint")` → true/false), so movement can poll every physics frame.
  Mouse *motion* has no "current value": it is a stream of "the mouse moved by (dx, dy)" events that
  Godot delivers once, when they happen. There is nothing to poll — you either catch the event or
  you miss the motion. That difference drives the whole input design below.

---

## Architecture

### Node tree and data flow

```mermaid
flowchart TD
    subgraph top["fp_scene (Control) — owns window-level concerns"]
        fps["fp_scene.gd<br/>_input, focus notifications,<br/>PS1Settings.apply_to()"]
        settings["PS1Settings resource<br/>(reused, unchanged)"]
        vp["PS1Viewport instance<br/>(reused): renders at 320x240,<br/>nearest-upscale + letterbox"]
    end

    subgraph suba["PS1Viewport.content_root() = SubViewport A (3D render)"]
        player["Player (CharacterBody3D)<br/>player.gd + CollisionShape3D — yaw rotation"]
        pitch["PitchPivot (Node3D) — pitch rotation (clamped)"]
        cam["Camera3D (Player_Camera, current)"]
        room["GrayBoxRoom (StaticBody3D)<br/>floor/4 walls/ceiling, subdivided BoxMesh,<br/>CollisionShape3D, ps1_surface material"]
        light["DirectionalLight3D / OmniLight3D"]
    end

    fps -->|apply_to(vp)| settings
    settings -. 12 global shader uniforms + internal_resolution/post_enabled .-> vp
    fps -->|mounts under| vp
    vp -->|content_root| player
    player --> pitch --> cam
    vp -. renders through .- cam

    mouse["InputEventMouseMotion<br/>(window-level only)"] --> fps
    fps -->|apply_look relative| player
    poll["Input singleton polling<br/>(get_vector / is_action_pressed)"] -->|_physics_process| player

    player -->|footstep signal| sink["(audio-atmosphere spec connects later)"]
```

### The core integration decision: input into a SubViewport

**The problem (a known footgun from the prior spec).** `PS1Viewport.content_root()` returns a plain
`SubViewport` (its internal SubViewport A), and it is **not** wrapped in a `SubViewportContainer`. In
the `ps1-post-process` demo, the quirk-toggle keys 1/2/3 did nothing while the cube was mounted under
`content_root()`, because a plain SubViewport that is not under a `SubViewportContainer` does not
receive the window's input events — so `_unhandled_input` / `_input` on nodes *inside* the SubViewport
never fired. The FP controller needs both WASD/sprint and mouse-look, so this must be solved
deliberately, not left to chance.

**Options considered.**

- **(a) Poll everything through the `Input` singleton in `_physics_process`.** `Input.get_vector` and
  `Input.is_action_pressed` read global input state and work regardless of SubViewport routing,
  because they do not depend on event delivery to this node. This fully solves *movement and sprint*.
  It **cannot** solve mouse-look: relative mouse motion arrives only as `InputEventMouseMotion`, which
  has no pollable "current value" (there is no `Input.get_mouse_motion()`), so polling can never see it.
- **(b) Catch mouse motion at the top-level node (outside the SubViewport) and forward it.** The
  `fp_scene` root is a normal window-level node, so it *does* receive `InputEventMouseMotion`. It must
  catch it in `_input` (not `_unhandled_input`): the `PS1Viewport` holds full-window `Control` nodes
  (the Letterbox `ColorRect` and the Present `TextureRect`) that mark mouse events handled before they
  reach `_unhandled_input`. Measured on a Control root holding a `PS1Viewport`, `_input` saw 20/20
  mouse motions while `_unhandled_input` saw 0/20, in both visible and captured mouse modes. From
  `_input` it reads `event.relative` and calls a method on the player (`player.apply_look(relative)`).
  This solves mouse-look without touching the addon.
- **(c) `SubViewport.push_input(event)` to forward events into the SubViewport.** The top-level node
  could re-inject events so inner nodes' `_unhandled_input` fires. This works but adds a second input
  path, risks double-handling (forwarded + polled), and couples the FP scene to how the player
  consumes events. More moving parts than needed.

**Chosen approach.** Combine (a) for movement and (b) for mouse-look:

- **Movement + sprint:** the player reads input by **polling** in `_physics_process` —
  `Input.get_vector("move_left","move_right","move_back","move_forward")` for the
  `Move_Input_Vector` and `Input.is_action_pressed("sprint")` for sprint. Polling is immune to
  SubViewport routing, so this is robust by construction (Req 1.1, 2.3).
- **Mouse-look:** `fp_scene.gd` captures `InputEventMouseMotion` in its own `_input` (the
  `PS1Viewport`'s full-window `Control` nodes consume mouse events before `_unhandled_input`, so
  `_input` — which runs first — is the reliable place to catch them) and forwards the relative motion
  with `player.apply_look(event.relative)` (Req 3.1). `apply_look` only changes yaw/pitch while the
  mouse is captured.

We deliberately do **not** use (c): there is no reason to route pollable actions through a SubViewport,
and forwarding one typed method call for look is simpler and has no double-handling risk.

**Mouse capture is a window-level concern, owned by `fp_scene`.** On window focus gain it requests
`Input.mouse_mode = MOUSE_MODE_CAPTURED`; on focus loss it sets `MOUSE_MODE_VISIBLE`
(Req 4.1, 4.2). It drives this from `NOTIFICATION_APPLICATION_FOCUS_IN` /
`NOTIFICATION_APPLICATION_FOCUS_OUT` (equivalently the `Window` focus signals). On web
(single-threaded HTML5), `MOUSE_MODE_CAPTURED` maps to the browser Pointer Lock API, which the
browser grants **only on a user gesture** — so focus-in alone cannot engage the lock in a web build.
To reconcile Req 4.1 (focus gain → capture) with this browser reality: **on native, focus-in captures
immediately; on web, focus-in requests capture but the lock does not actually engage until the user
clicks.** So `fp_scene` also captures on a mouse-button press while not captured (click-to-capture),
and releases on `ui_cancel` (Esc) while captured — `ui_cancel` is a built-in action, so no new Input
Map entry is needed. `ui_cancel` (Esc) is primarily the **desktop** release path: on native,
pressing Esc releases capture. In a web build the browser intercepts Esc to exit pointer lock itself
and does **not** deliver the key to the game, so `ui_cancel` mostly matters on desktop. What keeps
the game correct when the browser exits the lock is the standing rule that mouse-look only runs while
captured: `mouse_mode` flips to `MOUSE_MODE_VISIBLE`, `apply_look` no-ops, and yaw/pitch freeze
(Req 4.4). When pointer lock is not actually held, the cursor stays visible and yaw/pitch do not
change (Req 4.4) — enforced because `apply_look` is a no-op unless
`mouse_mode == MOUSE_MODE_CAPTURED`.

### Rendering path

`fp_scene` instances `PS1Viewport` and parents the player + room under `content_root()` (Req 8.1).
The player's `Camera3D` is `current = true`, so it is the camera SubViewport A renders (Req 8.2). A
`PS1Settings` resource is applied with `settings.apply_to(viewport)`, which sets the viewport's
`internal_resolution` and `post_enabled` and pushes the 12 global shader uniforms (Req 8.3). Because
every quirk is a global shader uniform updated live, changing a toggle at runtime and re-applying
shows the change on the next rendered frame with no reload (Req 8.4). None of this touches addon
internals (Req 8.5).

---

## Components and Interfaces

### 1. Top-level FP scene — `fp_scene.tscn` + `fp_scene.gd`

Owns everything that is "about the window and the pipeline," keeping the player free of global
concerns.

Responsibilities:
- Instance `PS1Viewport`; mount `player.tscn` and `gray_box_room.tscn` under `content_root()`.
- Hold a `PS1Settings` resource (exported) and call `settings.apply_to(_viewport)` in `_ready` and
  whenever a quirk toggle changes (Req 8.3, 8.4).
- Set `Input.mouse_mode` on focus in/out (Req 4.1, 4.2, 4.3) via the application focus notifications;
  on native this captures immediately, on web the lock engages on the user's first click.
- Capture on a mouse-button press while not captured (click-to-capture, required for web pointer lock)
  and release on `ui_cancel` (Esc) while captured (Req 4.1, 4.3). `ui_cancel` is a built-in action,
  so no new Input Map entry is added.
- Catch `InputEventMouseMotion` in `_input` and call `_player.apply_look(event.relative)` only while
  `Input.mouse_mode == MOUSE_MODE_CAPTURED` (Req 3.1, 3.5, 4.4). `_input` is used rather than
  `_unhandled_input` because the `PS1Viewport`'s full-window `Control` nodes consume mouse events
  before `_unhandled_input` fires.
- Read the existing `ps1_toggle_*` actions to flip the matching `PS1Settings` booleans and re-apply,
  so the PS1 look is demoable live in this scene (Req 8.4). These are the addon's own demo actions,
  reused — no new rendering logic is added here. The toggle keys are handled in `_input` alongside the
  mouse handling, since the same Controls-consume-first behavior applies.

```gdscript
extends Control

@export var settings: PS1Settings
@onready var _viewport: PS1Viewport = $PS1Viewport
@onready var _player: Player = _viewport.content_root().get_node("Player")  # public API, not SubViewportA

func _ready() -> void:
    if settings == null:
        settings = PS1Settings.new()
    settings.apply_to(_viewport)
    _capture_mouse(true)

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_IN:
        _capture_mouse(true)             # native: captures now; web: lock engages on first click
    elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _capture_mouse(false)

func _capture_mouse(on: bool) -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

# _input (not _unhandled_input): the PS1Viewport's full-window Controls consume mouse
# events before _unhandled_input fires, so mouse motion, click-to-capture, and the
# quirk toggle keys are all handled here where they reliably fire.
func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _player.apply_look((event as InputEventMouseMotion).relative)
    elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
            and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        _capture_mouse(true)             # click-to-capture (required for web pointer lock)
    elif event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _capture_mouse(false)            # Esc releases (browsers also force-exit lock on Esc)
```

> Note: the player is reached through the viewport's **public** `content_root()` API —
> `_viewport.content_root().get_node("Player")` — never through the private internal node name
> `SubViewportA`. Addressing `SubViewportA` directly would couple the game to addon internals, which
> the "no private internals" intent of Req 8.5 forbids; `content_root()` is the supported entry point.
> If `fp_scene.gd` instead instances the player at runtime, keep the reference returned from
> `content_root().add_child(player_instance)`. Either way the mount stays inside `content_root()` and
> requires no addon change.

### 2. Player — `player.tscn` + `player.gd` (`class_name Player extends CharacterBody3D`)

Node layout and **why**:

```
Player (CharacterBody3D)         # yaw lives here → the movement basis turns with the body
├── CollisionShape3D             # capsule, the body's collider
└── PitchPivot (Node3D)          # pitch lives here → tilting the view never tilts the body
    └── Camera3D (current)       # Player_Camera; the one SubViewport A renders
```

- **Yaw on the body** (rotate the `CharacterBody3D` about Y): movement is computed from the body's
  yaw, so "forward" always matches where the view points, and `move_and_slide` keeps the capsule
  upright. Yaw is applied directly to the body's `rotation.y`; there is no separate yaw pivot node.
- **Pitch on a child pivot** (`PitchPivot.rotation.x`): tilting to look up/down must not tip the
  capsule over, so pitch is applied to a node *below* the body. The body stays vertical; only the
  camera tilts. This is why yaw and pitch are on different nodes (Req 3.4 — no roll, because we only
  ever touch `rotation.y` on one node and `rotation.x` on another, never `rotation.z`).

Tuning constants / exports: `move_speed := 2.5`, `sprint_speed := 4.0`, `pitch_limit := 85.0`,
`footstep_interval := 0.5`, `mouse_sensitivity` (radians per pixel of motion), plus gravity read from
`ProjectSettings` default gravity.

`_physics_process(delta)` (kept under 40 lines; movement + gravity + footsteps):

```gdscript
func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= _gravity * delta                      # Req 5.1
    elif velocity.y < 0.0:
        velocity.y = 0.0                                     # Req 5.5 (rest on landing)

    var input := Input.get_vector(                           # Req 1.1, poll (SubViewport-safe)
        "move_left", "move_right", "move_back", "move_forward")
    var yaw := rotation.y
    var dir := PlayerMath.direction(input, yaw)              # Req 1.3, 1.4, camera-relative, normalized
    var speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed  # Req 2.1-2.4
    velocity.x = dir.x * speed                               # Req 1.2, 1.5
    velocity.z = dir.z * speed
    move_and_slide()                                         # Req 5.2, 5.3, 5.4 (delta via engine)

    _accumulate_footsteps(delta)                             # Req 6
```

`apply_look(relative: Vector2)` (called by `fp_scene`; Req 3.1-3.3, 3.5):

```gdscript
func apply_look(relative: Vector2) -> void:
    # fp_scene only calls this while mouse is captured, so no capture check needed here (Req 3.5).
    rotation.y -= relative.x * mouse_sensitivity             # yaw on the body (Req 3.1)
    _pitch_deg = PlayerMath.clamp_pitch(                     # Req 3.2, 3.3
        _pitch_deg - relative.y * rad_to_deg(mouse_sensitivity), pitch_limit)
    $PitchPivot.rotation.x = deg_to_rad(_pitch_deg)          # pitch on child pivot (Req 3.4)
```

`_accumulate_footsteps(delta)` (Req 6.1-6.4, 6.6):

```gdscript
func _accumulate_footsteps(delta: float) -> void:
    var moving := is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.1
    if not moving:                                           # Req 6.2 (idle), 6.3 (airborne)
        _step_accum = 0.0                                    # Req 6.4 (reset on stop)
        return
    var result := PlayerMath.footstep_accumulate(_step_accum, delta, footstep_interval)  # Req 6.6
    _step_accum = result.remainder
    for i in result.steps_crossed:                           # Req 6.1, 6.4
        footstep.emit()                                      # Req 6.5 (decoupled signal)
```

> When the player stops (not grounded, or horizontal speed ≤ 0.1), `_accumulate_footsteps` resets
> `_step_accum` to `0.0` and returns. This is required by Requirement 6.4 ("first resumed footstep no
> earlier than 0.5 s of accumulated grounded-movement time after resuming"): if the accumulator were
> kept across a stop, stopping at 0.45 s and resuming would fire a step after only 0.05 s of renewed
> movement — far earlier than 0.5 s. Resetting on stop guarantees the first footstep after resuming is
> a full `footstep_interval` (0.5 s) of actual grounded movement away.

### 3. GrayBoxRoom — `gray_box_room.tscn`

A `StaticBody3D` (one body is sufficient; multiple is also fine) holding six surfaces — floor, four
walls, ceiling — each a `MeshInstance3D` with a `BoxMesh` and a matching `CollisionShape3D`
(`BoxShape3D`) so the player collides with them (Req 7.1, 7.2, 5.x).

- **Material:** each surface uses a `ShaderMaterial` on `res://addons/ps1_resurrect/shaders/ps1_surface.gdshader`
  (the PS1 surface material from `ps1-renderer-core`), set as `MeshInstance3D.material_override` or on
  the mesh surface, so the per-surface quirks show on the walls/floor (Req 7.3). Per-material uniforms
  (`albedo_color`, `uv_scale`, `use_vertex_color`, etc.) are set in the scene; no new shader is written.
- **Subdivision:** the large flat `BoxMesh` faces set `subdivide_width/height/depth > 0` so each face
  is many quads, not one. PS1 vertex jitter and Gouraud lighting are computed **per vertex**; with a
  single quad per face the jitter and lighting gradient would only show at the corners. Subdividing
  spreads vertices across the surface so the quirks are visible across it (Req 7.4, per `ps1-fidelity`).
- **Containment:** lives entirely under `game/lost_souls/level/`; defines nothing inside the addon
  (Req 7.5).

A light (a `DirectionalLight3D` or `OmniLight3D`) is included so Gouraud vertex lighting has something
to compute; the Compatibility renderer supports vertex lighting used by `ps1_surface.gdshader`.

### 4. PlayerMath — `game/lost_souls/player/player_math.gd` (pure static)

`class_name PlayerMath extends RefCounted`. All functions pure, static, statically typed, under 40
lines, reading only their parameters (Req 9.1, 9.8, 9.9). Mirrors the `ps1_math.gd` pattern.

```gdscript
class_name PlayerMath
extends RefCounted
## Pure movement/look/footstep math for the first-person controller. No scene/physics/Input state.

## Camera-relative horizontal move direction. input.x = strafe (right+), input.y = forward (fwd+).
## Camera forward = (-sin yaw, 0, -cos yaw); right = (cos yaw, 0, -sin yaw). Zero in -> zero out.
static func direction(input: Vector2, yaw: float) -> Vector3:
    if input.x == 0.0 and input.y == 0.0:
        return Vector3.ZERO                                  # Req 9.4 (exact zero)
    var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
    var right := Vector3(cos(yaw), 0.0, -sin(yaw))
    var v := right * input.x + forward * input.y             # Req 9.2 (basis, y == 0)
    return v.normalized()                                    # Req 9.3 (length 1, no fast diagonal)

## Clamp proposed pitch (degrees) to [-limit, +limit] (default limit 85). In-range values pass through.
static func clamp_pitch(deg: float, limit: float = 85.0) -> float:
    return clampf(deg, -limit, limit)                        # Req 9.5

## Advance footstep accumulator. Returns { steps_crossed: int, remainder: float }.
## new_total = accum + delta; steps = floor(new_total / interval); remainder in [0, interval).
static func footstep_accumulate(accum: float, delta: float, interval: float) -> Dictionary:
    if interval <= 0.0:
        return {"steps_crossed": 0, "remainder": accum}      # Req 9.7 (guard, no divide-by-zero)
    var new_total := accum + delta
    var steps := int(floor(new_total / interval))            # Req 9.6
    var remainder := new_total - float(steps) * interval
    return {"steps_crossed": steps, "remainder": remainder}
```

**Worked correctness notes (Req 9.3).**
- `yaw = 0`: `forward = (0,0,-1)`, `right = (1,0,0)`. `input = (0,1)` → `(0,0,-1)`. `input = (1,0)` →
  `(1,0,0)`. ✓
- `yaw = PI/2`: `sin = 1`, `cos = 0`, so `forward = (-1,0,0)`, `right = (0,0,-1)`. `input = (0,1)` →
  `forward = (-1,0,0)`. ✓
- Diagonal `input = (1,1)` at `yaw = 0`: `right + forward = (1,0,-1)`, length `√2`; normalized →
  `(0.707,0,-0.707)`, length `1.0`, same speed as a single axis (Req 1.4, 9.3). ✓

### Interfaces table

| Interface | Kind | Owner | Notes |
|---|---|---|---|
| `footstep` | signal (no args) | `Player` | Decoupled; carries no audio node / `AudioManager` reference (Req 6.5). The `audio-atmosphere` spec connects it later. |
| `apply_look(relative: Vector2)` | method | `Player` | Called by `fp_scene` with `InputEventMouseMotion.relative`; updates yaw + clamped pitch (Req 3.1-3.3). |
| `move_speed`, `sprint_speed`, `pitch_limit`, `footstep_interval`, `mouse_sensitivity` | exported vars | `Player` | Inspector-tunable; see Data Models. |
| `settings: PS1Settings` | exported var | `fp_scene` | Reused addon resource; `apply_to(viewport)` drives quirks (Req 8.3). |

**Autoload note:** the project allows only two autoloads, `GameState` and `AudioManager`. **Neither is
created or referenced by this spec.** Footsteps stay a plain signal precisely so no autoload coupling
leaks in; the audio spec owns `AudioManager` and subscribes to `footstep` later.

---

## Data Models

### Player tuning constants / exports

| Name | Type | Default | Meaning | Requirement |
|---|---|---|---|---|
| `move_speed` | `float` | `2.5` | Ground walk speed (m/s) | 1.2, 2.2 |
| `sprint_speed` | `float` | `4.0` | Ground sprint speed (m/s) while `sprint` held | 2.1 |
| `pitch_limit` | `float` | `85.0` | Max up/down pitch (deg), symmetric | 3.2 |
| `footstep_interval` | `float` | `0.5` | Seconds of grounded movement per footstep | 6.1 |
| `mouse_sensitivity` | `float` | tuned (e.g. `0.003` rad/px) | Radians of rotation per pixel of mouse motion | 3.1 |
| `_pitch_deg` | `float` (private state) | `0.0` | Current pitch in degrees, always within `[-85, 85]` | 3.2, 3.3 |
| `_step_accum` | `float` (private state) | `0.0` | Accumulated grounded-movement time toward next footstep | 6.1, 6.6 |

Gravity is read from `ProjectSettings.get_setting("physics/3d/default_gravity")` rather than hardcoded.

### Node layout (saved in `player.tscn`)

`Player (CharacterBody3D)` → `CollisionShape3D` (CapsuleShape3D), and `PitchPivot (Node3D)` →
`Camera3D (current = true)`. Yaw is applied to the body (`rotation.y`), pitch to
`PitchPivot.rotation.x`; there is no `YawPivot` node, and roll is never touched (Req 3.4).

### Move_Input_Vector convention

`Move_Input_Vector.x` = strafe axis, **right positive** (`move_right − move_left`).
`Move_Input_Vector.y` = forward axis, **forward positive** (`move_forward − move_back`). Produced by
`Input.get_vector("move_left", "move_right", "move_back", "move_forward")`, whose argument order
yields exactly this sign convention (Req 9.2). Both components lie in `[-1.0, 1.0]`.

### Input Map actions to add (`project.godot [input]`)

Added the same way the existing `ps1_toggle_*` actions were (physical keycodes, `deadzone` 0.5), using
the Input Map so no key is hardcoded (Req 1.1, 2.3):

| Action | Example binding |
|---|---|
| `move_forward` | `W` |
| `move_back` | `S` |
| `move_left` | `A` |
| `move_right` | `D` |
| `sprint` | `Shift` |

The existing `ps1_toggle_snap/affine/fog/post/quant/dither` actions (keys 1–6) are reused unchanged by
`fp_scene` for the live PS1 toggle demo.

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — a formal statement about what the system should do. Properties bridge human-readable
specifications and machine-verifiable correctness guarantees.*

Only `PlayerMath` is a set of pure functions over a large input space, so only it carries
property-based tests. Movement feel, `CharacterBody3D` physics, mouse-look rotation, mouse capture,
and the PS1 rendering are scene/GPU/human-perception behaviors — not pure functions — and are
verified by example/integration tests and human eye-checks (see Testing Strategy), not properties.

### Property 1: Direction maps input onto the camera basis with zero Y

*For all* `Move_Input_Vector` values and all `yaw` in radians, `PlayerMath.direction(input, yaw)`
equals `normalize(input.x * right + input.y * forward)` (or exactly `(0,0,0)` when input is zero),
where `forward = (-sin yaw, 0, -cos yaw)` and `right = (cos yaw, 0, -sin yaw)`, and the result's `y`
component is `0.0` within `1.0e-5`.

**Validates: Requirements 9.2**

### Property 2: Non-zero input yields a unit-length direction (no faster diagonal)

*For all* non-zero `Move_Input_Vector` values and all `yaw`, `PlayerMath.direction(input, yaw)` has
length `1.0` within `1.0e-5`, so a diagonal input is no faster than a single-axis input. In particular
`yaw=0, input=(0,1) → (0,0,-1)`; `yaw=0, input=(1,0) → (1,0,0)`; `yaw=PI/2, input=(0,1) → (-1,0,0)`,
each within `1.0e-5` per component.

**Validates: Requirements 9.3, 1.4**

### Property 3: Zero input yields exactly the zero vector

*For all* `yaw`, `PlayerMath.direction(Vector2.ZERO, yaw)` is exactly `(0, 0, 0)`.

**Validates: Requirements 9.4, 1.5**

### Property 4: Pitch clamp keeps pitch within [-limit, +limit]

*For all* proposed pitch values in degrees and all `limit ≥ 0`, `PlayerMath.clamp_pitch(deg, limit)`
lies in `[-limit, +limit]`; values above `+limit` return `+limit`, values below `-limit` return
`-limit`, and in-range values return unchanged within `1.0e-5`. The default `limit` is `85`, so at the
default the clamp is `[-85, +85]`.

**Validates: Requirements 9.5, 3.2, 3.3**

### Property 5: Footstep accumulation conserves time and counts every interval

*For all* `accum ≥ 0`, `delta ≥ 0`, and `interval > 0`, `footstep_accumulate` returns
`steps_crossed = floor((accum+delta)/interval)` and `remainder ∈ [0, interval)` such that
`accum + delta = steps_crossed * interval + remainder` within `1.0e-5`; a single `delta` spanning
multiple intervals returns the full count of whole intervals crossed.

**Validates: Requirements 9.6, 6.1, 6.6**

### Property 6: Non-positive interval is a safe no-op

*For all* `accum` and `delta` with `interval ≤ 0`, `footstep_accumulate` returns `steps_crossed = 0`
and `remainder = accum` within `1.0e-5`, with no divide-by-zero.

**Validates: Requirements 9.7**

### Property 7: PlayerMath is pure and deterministic

*For all* inputs, calling any `PlayerMath` function twice with identical arguments returns identical
results, and the functions read no scene, physics, Input, or external mutable state.

**Validates: Requirements 9.1**

---

## Error Handling

- **Pointer lock denied or exited (Req 4.4).** `apply_look` is only invoked by `fp_scene` while
  `Input.mouse_mode == MOUSE_MODE_CAPTURED`. If the browser/OS denies or exits the lock, the mode is
  not captured, so no mouse-motion forwarding happens, the cursor stays visible, and yaw/pitch are
  left unchanged until capture is re-established. No error is raised; the controller simply idles the
  look until lock returns.
- **Footstep interval ≤ 0 (Req 9.7).** `footstep_accumulate` guards `interval <= 0.0` and returns
  `{steps_crossed: 0, remainder: accum}` — no divide-by-zero, accumulator unchanged. If a user sets
  `footstep_interval` to 0 in the inspector, footsteps simply stop rather than crashing.
- **Player starts airborne then lands (Req 5.5).** While `not is_on_floor()`, gravity accumulates into
  `velocity.y`. On the first physics frame where `is_on_floor()` is true and `velocity.y < 0`, the
  code zeroes `velocity.y`, so the body rests on the floor without accumulating downward speed.
- **Window focus lost mid-look (Req 4.2).** `NOTIFICATION_APPLICATION_FOCUS_OUT` sets
  `MOUSE_MODE_VISIBLE`; any in-flight mouse motion after that is ignored because `apply_look` is gated
  on captured mode. Yaw/pitch freeze at their last values until focus returns.
- **SubViewport input routing (the core fix).** Movement/sprint are polled through the `Input`
  singleton so they are immune to the SubViewport-not-receiving-events problem; mouse-look is captured
  at the window-level `fp_scene` and forwarded. If a future change ever moved mouse handling *inside*
  the SubViewport, it would silently stop firing — the design keeps it outside on purpose.
- **`_unhandled_input` does not fire for mouse events here.** The `PS1Viewport`'s full-window `Control`
  nodes (Letterbox `ColorRect`, Present `TextureRect`) mark mouse events handled first, so
  `_unhandled_input` never sees them (measured 0/20 motions). `fp_scene` therefore handles mouse
  motion, click-to-capture, Esc release, and the quirk toggle keys in `_input`, which runs before the
  Controls can consume the event.
- **First click may not grant pointer lock (web, known behavior).** Browsers grant pointer lock only
  while handling a user gesture (click), and Godot processes the click slightly later in its own input
  loop, so in some browsers the first click may fail to lock and a second click is needed. This is a
  known web-build behavior, not a bug fixed here; the web-export spec's manual check "pointer lock
  engages after a click" will surface it.
- **Missing `PS1Settings`.** `fp_scene._ready` creates a default `PS1Settings.new()` if none is
  assigned, so the scene renders with the project's default PS1 look rather than erroring.

---

## Testing Strategy

### What is unit/property tested (gdUnit4, headless)

Only `PlayerMath` (pure functions) is auto-tested. Tests live in
`game/tests/test_player_math.gd` and run headless via
`game/addons/gdUnit4/runtest.cmd ... --ignoreHeadlessMode`.

- **Property tests (gdUnit4 fuzzers, fixed seed `42`, 500+ iterations)** — per the `testing` rule:
  - `direction` across randomized `input` and `yaw`: Property 1 (basis + `y==0`), Property 2
    (unit length / no faster diagonal), Property 3 (exact zero for zero input).
  - `footstep_accumulate` across randomized `accum`, `delta`, `interval > 0`: Property 5 (time
    conservation and multi-interval count).
- **Example/edge tests** (fixed cases, no fuzzing needed):
  - `clamp_pitch` at the default limit (85): `+90 → +85`, `-90 → -85`, `+85 → +85`, `-85 → -85`,
    `10 → 10`; plus a non-default limit case, e.g. `clamp_pitch(70, 60) → 60` (Property 4).
  - `footstep_accumulate` with `interval = 0` and `interval = -1`: returns `0` steps and
    `remainder == accum` (Property 6).
  - Worked `direction` cases `yaw=0,(0,1)→(0,0,-1)`; `yaw=0,(1,0)→(1,0,0)`; `yaw=PI/2,(0,1)→(-1,0,0)`.
  - Determinism: call each function twice with the same arguments, assert equal (Property 7).
- **Config:** minimum 100 iterations required by the workflow; this project's `testing` rule raises
  the fuzzed tests to **500+ iterations with a fixed seed**. Each test carries a comment tag
  `# Feature: first-person-controller, Property N: <property text>` linking it to this document.

### What must be eye-checked / integration-checked by a human (not unit-testable here)

The same honest split the prior specs used. Headless gdUnit4 cannot judge physics, rotation feel, or
rendered pixels, so these are **manual**:

- **Walk the room:** WASD moves camera-relative at a walking pace; releasing all keys stops the player
  (Req 1, 5).
- **Sprint:** holding Shift while moving is visibly faster; releasing returns to walk speed; sprint
  with no direction does not move (Req 2).
- **Mouse-look:** moving the mouse turns/tilts the view smoothly, looking straight up/down stops at the
  clamp (no flip), and there is no roll (Req 3).
- **Collision + gravity:** the player rests on the floor, is stopped by walls, and does not fall
  through or pass through geometry (Req 5, 7.2).
- **Footstep cadence:** connect `footstep` to a temporary print/beep and confirm a steady ~0.5 s
  cadence while moving on the ground, silence when idle or airborne (Req 6).
- **PS1 look:** through the PS1Viewport the scene is 320×240, blocky/letterboxed, with jitter, affine
  warp, fog, Gouraud lighting on the subdivided surfaces, and each quirk toggles live with keys 1–6
  (Req 7.3, 7.4, 8.2, 8.4).
- **Cursor capture:** cursor hides on focus, returns on focus loss; in a web build pointer lock engages
  after a click and look stops cleanly when the browser denies/exits it (Req 4).

**Honest note:** `CharacterBody3D` physics, `move_and_slide` collision response, and mouse-look
rotation are driven by the engine and the scene tree; they are **not** unit-testable in headless mode.
This spec pushes the genuinely testable logic (direction, pitch clamp, footstep accumulation) into
`PlayerMath` so it is proven by gdUnit4, and verifies the rest by the manual checks above — the same
testable-vs-eye-check discipline as `ps1-renderer-core` and `ps1-post-process`.

### PBT applicability note

Property-based testing applies **only** to `PlayerMath`. The scene wiring, physics, input capture, and
rendering are integration/perception concerns with no meaningful "for all inputs X, property P(X)"
statement, so they use example/integration tests and eye-checks instead — consistent with the
"when PBT is not appropriate" guidance.

---

## Requirement-to-Design Traceability

| Requirement | Design sections that satisfy it |
|---|---|
| 1 Camera-relative WASD movement | Architecture (input decision, polling); Player `_physics_process`; `PlayerMath.direction`; Data Models (Move_Input_Vector, actions); Properties 1–3 |
| 2 Sprint while Shift held | Player `_physics_process` (speed select); Data Models (`sprint_speed`, `sprint` action); eye-check (sprint) |
| 3 Mouse-look with pitch clamp | Architecture (mouse-look forwarding); Player `apply_look`, node layout (yaw/pitch split, no roll); `PlayerMath.clamp_pitch`; Property 4 |
| 4 Mouse capture / release on focus | Architecture (capture ownership, web pointer-lock); `fp_scene` focus notifications; Error Handling (lock denied/exited, focus lost) |
| 5 Gravity, floor, wall collision | Player `_physics_process` (gravity, `move_and_slide`, landing); GrayBoxRoom collision; Error Handling (airborne→land) |
| 6 Footstep every 0.5 s moving on ground | Player `_accumulate_footsteps`; `PlayerMath.footstep_accumulate`; Interfaces (`footstep` signal); Properties 5, 6 |
| 7 Gray box room w/ collision + PS1 material | GrayBoxRoom component (surfaces, collision, subdivision, material, containment) |
| 8 Scene rendered through PS1Viewport | Architecture (rendering path); `fp_scene` (`content_root` mount, `current` camera, `apply_to`, live toggles, no addon edits) |
| 9 Pure testable PlayerMath | `PlayerMath` module (pure static, <40 lines, under `lost_souls/player`); Correctness Properties 1–7; Testing Strategy |
