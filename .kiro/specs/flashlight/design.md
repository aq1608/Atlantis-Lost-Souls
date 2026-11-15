# Design Document

## Overview

The `flashlight` feature adds a handheld light to the first-person `Player` from the
`first-person-controller` spec. A `SpotLight3D` mounted on the Player's pitch pivot projects a beam
that follows the camera's yaw and pitch. A thin controller script owns the on/off state, a battery
that drains only while the light is on, and a tick-based atmospheric flicker that worsens as the
battery dies.
All the risky arithmetic (clamped battery drain, deterministic flicker) lives in a pure
`FlashlightMath` module so gdUnit4 can prove it correct headless before it ever runs in a scene.

The feature mirrors the established `PlayerMath` + `test_player_math.gd` split exactly: a pure
`RefCounted` math class with static, fully typed functions, and a gdUnit4 property suite driven by a
`FloatFuzzer` at a fixed seed with 500+ iterations. The flashlight consumes the `Player`, the camera
rig, and the `PS1Viewport` pipeline unchanged, and adds no symbol under
`game/addons/ps1_resurrect/`.

### Key design decisions

1. **The Player owns the light.** The `SpotLight3D` is placed in `player.tscn` as a child of the
   `PitchPivot`, and a dedicated `Flashlight` node script (not `fp_scene`) drives it. This keeps the
   light tied to the rig that already produces the look direction, and keeps `fp_scene` focused on
   window-level concerns (mouse capture, quirk toggles). Rationale in
   [Architecture](#architecture).
2. **A dedicated `Flashlight` node, not folded into `player.gd`.** A separate script with
   `class_name Flashlight` and a `toggled` signal keeps the same decoupling the controller already
   uses for its `footstep` signal, and keeps `player.gd` from growing a second responsibility.
   Rationale in [Components and Interfaces](#components-and-interfaces).
3. **The toggle action is polled, not forwarded.** Unlike raw mouse motion (which `fp_scene` must
   forward through `_input` because the `PS1Viewport` Controls consume it first), action presses are
   pollable with `Input.is_action_just_pressed`. The `Flashlight` polls `flashlight_toggle` in its
   own `_process`, so no new wiring is needed in `fp_scene` or `player.gd`. Rationale in
   [Toggle and lifecycle](#toggle-and-lifecycle).
4. **All battery and flicker math is pure.** `FlashlightMath.drain` and `FlashlightMath.flicker` read
   only their parameters (Req 6.1). The node script holds mutable state and calls the pure functions
   each frame.

## Architecture

### Where the light mounts

In the Player rig, body yaw lives on the `Player` (`CharacterBody3D.rotation.y`) and pitch lives on
the `PitchPivot` (`Node3D.rotation.x`); the `Camera3D` sits under the pivot at eye height
`(0, 0.7, 0)`. A child of the `PitchPivot` therefore inherits **both** the body yaw (because the
pivot is a descendant of the body) and the pitch (because it is a child of the pivot). This is the
node the camera itself hangs from, so a `SpotLight3D` placed as a sibling of the `Camera3D` under the
`PitchPivot` points exactly where the camera looks (Req 4.1, 4.2).

Mounting it under the pivot rather than directly under the `Camera3D` is deliberate: both are
equivalent for direction, but the pivot is the rig's rotation node, and a `SpotLight3D` has its own
transform there without being nested inside the camera. The light is placed at roughly eye height so
the beam origin reads as "held near the head," with `-Z` forward (Godot lights and cameras both look
down local `-Z`, matching `PlayerMath.direction`'s `forward = (-sin yaw, 0, -cos yaw)`).

**Player owns the light (chosen) vs. fp_scene mounts it (rejected).**
- *Player owns it:* the light travels with the rig that defines look direction; `player.tscn` is
  self-contained and reusable; the `Flashlight` script reads the toggle action with no dependency on
  `fp_scene`. The cost is one new node and script under `game/lost_souls/player/`.
- *fp_scene mounts it:* `fp_scene` would have to reach into the Player's pivot to attach the light
  and forward the toggle, coupling the scene to the rig's internal node path — the exact private-path
  coupling `fp_scene` already avoids for `content_root()`. Rejected.

Because the Player is instanced under `PS1Viewport.content_root()` (SubViewport A) by `fp_scene`, the
`SpotLight3D` renders inside the PS1 pipeline automatically, with no change to `fp_scene` or the addon
(Req 4.3, 8.1-8.4).

### Node tree (after this spec)

```
FPScene (Control, fp_scene.gd)
└─ PS1Viewport (addon, unchanged)
   └─ SubViewportA  ← content_root()
      ├─ GrayBoxRoom (unchanged)
      └─ Player (CharacterBody3D, player.gd)   ← instanced by fp_scene, unchanged script
         ├─ CollisionShape3D
         └─ PitchPivot (Node3D, pitch)
            ├─ Camera3D (eye height 0, 0.7, 0)
            ├─ SpotLight3D  "Flashlight_Light"   ← NEW, beam down local -Z
            └─ Flashlight (Node, flashlight.gd)  ← NEW, drives the light
```

The `Flashlight` node is a child of `PitchPivot` so its `@onready` reference to the sibling
`Flashlight_Light` is a short, stable relative path. (Placing the `Flashlight` script node under the
pivot does not affect transforms — it is a plain `Node`.)

### Data flow

```mermaid
flowchart LR
  Input["Input Map: flashlight_toggle (F)"] -->|is_action_just_pressed| FL
  subgraph Player rig
    FL["Flashlight (node)\nLight_State, Battery_Level"]
    SL["SpotLight3D\nFlashlight_Light"]
  end
  FL -->|drain + flicker each frame| FM["FlashlightMath (pure)"]
  FM -->|new Battery_Level, Flicker_Value| FL
  FL -->|light_energy, visible| SL
  FL -->|toggled(new_state)| Audio["(future audio spec listener)"]
```

Each frame the `Flashlight` reads the toggle action, asks `FlashlightMath` for the new battery level
and the flicker multiplier, writes `light_energy` and `visible` on the `SpotLight3D`, and emits
`toggled` whenever the state changes. `FlashlightMath` never touches the scene.

## Components and Interfaces

### `Flashlight` node script — `game/lost_souls/player/flashlight.gd`

A thin controller, `class_name Flashlight extends Node`, mounted under the `PitchPivot`. It owns the
scene/Input state; all arithmetic is delegated to `FlashlightMath`. Every function stays under 40
lines (code rule).

Exported, inspector-tunable fields:
- `@export var battery_full_seconds: float = 120.0` — Battery_Full_Seconds; also the Battery_Max in
  battery-seconds (Req tuning value, see [Tuning](#battery_full_seconds-tuning-value)).
- `@export var base_energy: float = 5.0` — the `SpotLight3D` base energy the flicker multiplies. Raised
  from the prototype's `2.0` (a faint blob invisible against the lit gray-box room) into the 4-6 band
  so the beam actually reads; see [`SpotLight3D`](#spotlight3d-flashlight_light-in-playertscn).
- `@export var spot_range: float = 12.0` — the `SpotLight3D` reach in metres; assigned onto the light
  once in `_ready` (the `Flashlight` node is the single source of truth, not `player.tscn`).
- `@export var spot_angle: float = 30.0` — the `SpotLight3D` cone half-angle in degrees; assigned onto
  the light once in `_ready` alongside `spot_range`.
- `@export var flicker_seed: int = 1` — seed passed to the deterministic flicker.

Private state (underscore-prefixed):
- `var _on: bool = false` — Light_State, initialized OFF (Req 1.5).
- `var _battery: float` — Battery_Level, initialized to `battery_full_seconds` in `_ready` (Req 1.5).
- `var _phase: float = 0.0` — accumulated flicker time, advanced by `delta` (Req 5.5).
- `const DRAIN_RATE: float = 1.0` — Drain_Rate, 1.0 battery-second per real second (Req 2.1, 2.4).

Node reference:
- `@onready var _light: SpotLight3D = $"../Flashlight_Light"` — sibling under the pivot (Req 4.1).

Signal:
- `signal toggled(is_on: bool)` — the Toggle_Event, carrying the new Light_State, with no audio
  dependency (Req 1.4). Named `toggled` to match the `footstep` signal's bare-signal decoupling
  style; referred to as the Toggle_Event in the requirements.

Public/private methods (each < 40 lines):
- `func _ready() -> void` — set `_battery = battery_full_seconds`; after `_light` is resolved by
  `@onready`, assign the exported beam parameters onto it once — `_light.spot_range = spot_range` and
  `_light.spot_angle = spot_angle` — so the `Flashlight` node is the single source of truth for the
  beam geometry (runtime `light_energy` is still driven each frame from `base_energy * flicker_value`
  as designed, not set here); then force the light OFF (`_light.visible = false`) so the scene always
  starts dark at full battery (Req 1.5). The method stays well under 40 lines (four assignments).
- `func _process(delta: float) -> void` — (a) if `Input.is_action_just_pressed("flashlight_toggle")`
  call `_try_toggle()`; (b) if `_on`, drain the battery via `FlashlightMath.drain`, auto-off at zero,
  advance `_phase += delta`, compute Battery_Fraction via `_battery_fraction()`, and apply the flicker;
  (c) push `_on`/energy to the `SpotLight3D`.
- `func _battery_fraction() -> float` — return `0.0` when `battery_full_seconds <= 0.0` (division-by-
  zero guard: a zero or negative full-charge is treated as empty), otherwise
  `clampf(_battery / battery_full_seconds, 0.0, 1.0)`. The guarded fraction is what feeds
  `FlashlightMath.flicker` (Req 5.3).
- `func _try_toggle() -> void` — flip `_on` using the gating rules: turn ON only if currently OFF and
  `_battery > 0.0`; turn OFF always; emit `toggled` only when the state actually changes (Req 1.2,
  1.3, 3.4).
- `func _apply_to_light(flicker_value: float) -> void` — set `_light.visible = _on` and
  `_light.light_energy = base_energy * flicker_value` while ON (Req 5.1, 5.4). When OFF, set
  `visible = false` and skip flicker (Req 5.2).

The script reads the action via the Input Map only (Req 1.1); it never references a `KEY_F` constant.
Movement polling in `player.gd` and the `Flashlight`'s action polling can coexist because both use
`Input.is_action_*`, which is frame-rate-safe and does not require the event to be unconsumed.

### `FlashlightMath` pure module — `game/lost_souls/player/flashlight_math.gd`

`class_name FlashlightMath extends RefCounted`, mirroring `PlayerMath`. Pure, static, fully typed
functions reading only their parameters (Req 6.1, 6.9). Two functions, each under 40 lines (Req 6.8).

#### `drain` — battery drain over a frame

```gdscript
static func drain(
    battery: float, drain_rate: float, delta: float, is_on: bool, battery_max: float
) -> float:
    if not is_on:
        return clampf(battery, 0.0, battery_max)
    var next := battery - drain_rate * delta
    return clampf(next, 0.0, battery_max)
```

- While ON, returns `battery - drain_rate * delta`, clamped to `[0.0, battery_max]` (Req 2.1, 2.3,
  6.2). With `drain_rate = 1.0`, a full battery of `battery_max = battery_full_seconds` reaches 0 after
  `battery_full_seconds` of ON time, within the frame-delta granularity (Req 2.1 tolerance 0.05 s).
- While OFF, returns the input unchanged (still clamped defensively so an out-of-range input is
  normalized) (Req 2.2).
- The constant `drain_rate` does not scale with `battery`, so drain is identical near full and near
  empty (Req 2.4).
- `clampf(..., 0.0, battery_max)` guarantees the result is `>= 0.0` for all non-negative `drain_rate`
  and `delta` (Req 3.1, 3.2, 6.3), and `<= battery` while ON for non-negative inputs (Req 3.5, 6.4).
  The node never calls `drain` with a larger output, so the battery never increases.

#### `flicker` — tick-based deterministic brightness multiplier

```gdscript
const TICK_RATE: float = 12.0        # flicker ticks per second (frame-rate independent)
const DIP_CHANCE_MIN: float = 0.05   # dip probability per tick at full battery
const DIP_CHANCE_MAX: float = 0.6    # dip probability per tick at empty battery
const DIP_DEPTH_MIN: float = 0.1     # dip magnitude at full battery
const DIP_DEPTH_MAX: float = 0.6     # dip magnitude at empty (bottoms at 0.4, not black)

static func flicker(phase: float, battery_fraction: float, seed_value: int) -> float:
    var frac := clampf(battery_fraction, 0.0, 1.0)
    var severity := 1.0 - frac                       # 0 at full, 1 at empty
    var tick := floor(phase * TICK_RATE)             # quantize phase to integer ticks
    # Per-tick deterministic noise in [0,1) via the hash-of-sine idiom on the integer tick.
    var raw := sin(tick * 37.0 + float(seed_value) * 12.9898) * 43758.5453
    var noise := raw - floor(raw)                    # fract(...), in [0,1)
    var dip_chance := DIP_CHANCE_MIN + (DIP_CHANCE_MAX - DIP_CHANCE_MIN) * (severity * severity)
    if noise >= dip_chance:
        return 1.0                                   # steady, full brightness this tick
    var dip_depth := DIP_DEPTH_MIN + (DIP_DEPTH_MAX - DIP_DEPTH_MIN) * severity
    return clampf(1.0 - dip_depth, 0.0, 1.0)         # dipped brightness this tick
```

- **Tick-based, not per-frame:** the value is a pure function of `tick = floor(phase * TICK_RATE)`,
  so it is steady within a tick and changes only when the tick advances. It depends on which tick the
  phase falls in, not on how many frames elapsed, so it is frame-rate independent (Req 5.5). At
  `TICK_RATE = 12`, the beam updates at most 12 times per second — far below the per-frame churn of
  the old design, which removes the 57×/s swing photosensitivity concern.
- **Steady with occasional dropouts (tradeoff):** most ticks return exactly `1.0` (full brightness);
  a dip only happens when the tick's `noise` falls below `dip_chance`. This gives a "mostly on, with
  the occasional stutter" feel rather than a continuous shimmer, which reads as a failing bulb.
- **More frequent at low battery (quadratic ramp):** `dip_chance` grows with `severity * severity`
  (quadratic in severity) from `DIP_CHANCE_MIN` (0.05) at full battery to `DIP_CHANCE_MAX` (0.6) at
  empty. Because the ramp is squared, it stays low through the calm zone and climbs sharply only near
  empty: at 50% battery (`severity = 0.5`) the chance is `0.25` of the way up (not half), so dips are
  noticeably calmer above ~30% battery, while still reaching `DIP_CHANCE_MAX` as the battery dies (Req
  5.3). Only the chance is quadratic; the dip depth stays linear in severity.
- **Deeper at low battery, with a floor:** when a dip occurs, the dipped value is `1.0 - dip_depth`,
  where `dip_depth` grows with `severity` from `DIP_DEPTH_MIN` (0.1) to `DIP_DEPTH_MAX` (0.6). The
  conservative `DIP_DEPTH_MAX = 0.6` means even at empty a dip bottoms at `0.4` brightness, never pure
  black — a deliberate photosensitivity guard (bounded dip depth) at the cost of a less extreme
  blackout (Req 5.3).
- **Range:** every return path is `1.0` or `clampf(1.0 - dip_depth, 0.0, 1.0)`, so the result is
  always in `[0.0, 1.0]` for all inputs (Req 5.1, 6.5).
- **Deterministic:** the result is a pure function of `phase`, `battery_fraction`, and `seed_value`
  (no clock, no RNG object), so identical inputs give identical outputs and property tests can replay
  any tick (Req 6.6). Same tick plus same seed always yields the same `noise`. The hash-of-sine idiom
  is the standard shader `fract(sin(x)*k)` pseudo-random, reused here in GDScript so behavior is
  reproducible.

Both functions are side-effect-free and allocate nothing, so they are safe in a single-threaded web
export (Req 8.4) and headless under gdUnit4 (Req 6.1).

### `SpotLight3D` (Flashlight_Light) in `player.tscn`

A new `SpotLight3D` child of `PitchPivot`, named `Flashlight_Light`, looking down local `-Z`,
positioned near eye height. Its beam parameters are the single responsibility of the `Flashlight`
node: `_ready` assigns `spot_range = 12.0` (metres) and `spot_angle = 30.0` (degrees cone half-angle)
onto the light from the node's inspector-tunable `@export` fields. The `SpotLight3D` in `player.tscn`
therefore does **not** need these values pre-set — it may keep the engine defaults, since `_ready`
overrides them on load — which removes the second source of truth. `light_energy` is driven at runtime
by the `Flashlight` node (set from `base_energy * flicker_value`), with `base_energy = 5.0` by
default.

**Why the defaults changed.** Claude prototyped this light at `base_energy = 2.0`: in a dark room it
was a faint blob, and against the current gray-box room (a `DirectionalLight` at ~1.2 plus ~0.3
ambient) it was nearly invisible. Raising `base_energy` into the 4-6 band (default `5.0`) and giving
`spot_range`/`spot_angle` explicit, tunable defaults makes the beam read as a real flashlight. These
are starting values a playtester can retune in the inspector without code changes. The node is added
to the existing `player.tscn`; `player.gd` is not modified. The `Flashlight` node is added alongside
it.

### Consumed unchanged

- `Player` / `player.gd` — consumed as-is; the new nodes are added to `player.tscn` but the script is
  untouched (Req 8.2).
- `PS1Viewport` — the light renders inside SubViewport A because the Player is mounted under
  `content_root()`; no addon file is created or modified (Req 8.1, 8.2, 8.3).
- `fp_scene` — no change needed; it already instances the Player under `content_root()`.

## Data Models

| Name | Type | Range / default | Owner | Notes |
|---|---|---|---|---|
| Light_State (`_on`) | `bool` | init `false` | `Flashlight` | ON emits beam, OFF none (Req 1.5) |
| Battery_Level (`_battery`) | `float` | `[0.0, Battery_Max]`, init `Battery_Max` | `Flashlight` | battery-seconds (Req 1.5, 3.1) |
| Battery_Max / Battery_Full_Seconds | `float` | default `120.0` | `@export` | full charge; also ON-seconds to empty |
| Drain_Rate | `float` | const `1.0` | `Flashlight` | battery-second per real second (Req 2.4) |
| Battery_Fraction | `float` | `[0.0, 1.0]` | computed | `_battery / battery_full_seconds`; `0.0` when `battery_full_seconds <= 0.0` (div-by-zero guard) |
| `_phase` | `float` | `>= 0.0`, init `0.0` | `Flashlight` | flicker time, `+= delta`; quantized to ticks in `flicker` (Req 5.5) |
| tick | `int`-valued `float` | `floor(_phase * TICK_RATE)` | `FlashlightMath` | flicker tick at `TICK_RATE = 12`/s; value steady within a tick |
| Flicker_Value | `float` | `[0.0, 1.0]` | `FlashlightMath` | energy multiplier, `1.0` or a dip (Req 5.1, 6.5) |
| base_energy | `float` | default `5.0` | `@export` | `SpotLight3D` base energy (raised from 2.0) |
| spot_range | `float` | default `12.0` | `@export` | `SpotLight3D` reach in metres |
| spot_angle | `float` | default `30.0` | `@export` | `SpotLight3D` cone half-angle in degrees |
| flicker_seed | `int` | default `1` | `@export` | deterministic flicker seed |
| toggled | `signal(is_on: bool)` | — | `Flashlight` | Toggle_Event (Req 1.4) |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a
system — essentially, a formal statement about what the system should do. Properties serve as the
bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Battery never drops below zero

*For all* Battery_Level in `[0.0, Battery_Max]`, all non-negative Drain_Rate and delta, and either
Light_State flag, `FlashlightMath.drain` returns a Battery_Level greater than or equal to `0.0`.

**Validates: Requirements 3.1, 3.2, 6.3**

### Property 2: Battery never increases while on

*For all* Battery_Level in `[0.0, Battery_Max]` and all non-negative Drain_Rate and delta, while the
Light_State flag is ON, `FlashlightMath.drain` returns a Battery_Level less than or equal to the input
Battery_Level.

**Validates: Requirements 2.1, 3.5, 6.4**

### Property 3: Flicker is always a valid brightness multiplier

*For all* phase values, all Battery_Fraction in `[0.0, 1.0]`, and all seed inputs,
`FlashlightMath.flicker` returns a Flicker_Value in the closed range `[0.0, 1.0]`.

**Validates: Requirements 5.1, 6.5**

### Property 4: Flicker dips are deeper at low battery

*For all* shared sets of phase samples (over the same tick range) and a fixed seed, the minimum
Flicker_Value produced by `FlashlightMath.flicker` at a low Battery_Fraction is less than or equal to
the minimum Flicker_Value at a high Battery_Fraction, so the dips reach lower brightness as the
battery dies (deeper dips at low battery). This property is unaffected by the quadratic dip-*chance*
ramp: dip *depth* stays linear in severity (`dip_depth = DIP_DEPTH_MIN + (DIP_DEPTH_MAX -
DIP_DEPTH_MIN) * severity`), and since severity is monotonically non-decreasing as Battery_Fraction
falls, the deepest reachable dip at a low fraction is at least as deep as at a high fraction.

**Validates: Requirements 5.3, 6.7**

### Property 5: Flicker dips are more frequent at low battery

*For all* fixed sets of integer ticks and a fixed seed, the dip count — the number of ticks whose
`FlashlightMath.flicker` value is strictly below `1.0` (full brightness) — at a low Battery_Fraction
is greater than or equal to the dip count at a high Battery_Fraction, so dips become more frequent as
the battery dies. This still holds under the quadratic chance ramp: a tick dips exactly when its
`noise` falls below `dip_chance = DIP_CHANCE_MIN + (DIP_CHANCE_MAX - DIP_CHANCE_MIN) * (severity *
severity)`. As Battery_Fraction falls, severity rises, and `severity * severity` is monotonically
non-decreasing on `[0, 1]`, so `dip_chance` is non-decreasing. A non-decreasing threshold can only
keep or add dips for the same fixed `noise` values, so the dip count at a low fraction is greater than
or equal to the count at a high fraction. The relation is `>=` (not strict) to admit ties at the
boundary, where the same tick may dip at both fractions. This is the direct "more frequent at low
battery" guarantee and is evaluated deterministically over a fixed tick range (no fuzzing needed).
Because the flicker value is tick-based (`floor(phase * TICK_RATE)`), identical ticks and seeds always
produce identical dip patterns, so this test also demonstrates the frame-rate-independence required by
Req 5.5.

**Validates: Requirements 5.3, 5.5, 6.7**

### Property 6: Flashlight math is pure and deterministic

*For all* identical inputs, calling `FlashlightMath.drain` or `FlashlightMath.flicker` twice returns
identical results, so the math depends only on its parameters and is replayable.

**Validates: Requirements 6.1, 6.6**

## Error Handling

- **Out-of-range battery inputs:** `drain` clamps its result to `[0.0, battery_max]` on every path,
  including the OFF path, so a corrupted or out-of-range input is normalized rather than propagated
  (Req 3.1).
- **Empty battery toggle:** `_try_toggle` refuses to turn ON while `_battery <= 0.0`, so an empty
  flashlight cannot be relit on Day 1 (Req 3.4). There is no code path that increases `_battery`, so
  no recharge is possible (Req 3.5).
- **Auto-off at empty:** `_process` sets `_on = false` and emits `toggled(false)` the moment the
  drained battery reaches `0.0` while ON, so the light dies on its own (Req 3.3).
- **Zero/negative full-charge:** `_battery_fraction()` returns `0.0` (empty) when
  `battery_full_seconds <= 0.0` instead of dividing, so a misconfigured export cannot produce a
  division-by-zero or an infinite/NaN Battery_Fraction feeding the flicker.
- **Degenerate flicker inputs:** `flicker` clamps `battery_fraction` into `[0.0, 1.0]` before use,
  quantizes the phase to an integer tick, and returns either `1.0` or a clamped dipped value, so
  inputs outside the nominal range cannot produce an invalid multiplier (Req 6.5). Because the value
  is tick-based, it is steady within a tick and frame-rate independent (Req 5.5), and the bounded
  `DIP_DEPTH_MAX = 0.6` keeps dips off pure black as a photosensitivity guard.
- **Missing light node:** the `@onready` path is a fixed sibling under the pivot defined in
  `player.tscn`; if it is absent the engine reports a null-access error at load, surfacing the wiring
  mistake immediately rather than silently doing nothing.

## Testing Strategy

The feature splits cleanly into pure logic (property-tested) and node wiring (smoke-tested and
eye-checked), matching the `PlayerMath` / `test_player_math.gd` precedent.

### Property-based tests — `game/tests/test_flashlight_math.gd`

A gdUnit4 suite, `extends GdUnitTestSuite`, mirroring `test_player_math.gd`:
- `const FUZZER_SEED := 42` and `const FUZZER_ITERATIONS := 500` (Req 7.1, 7.2).
- Uses `FloatFuzzer.new(0.0, 1.0)` and `lerpf` to map samples into each parameter's range, exactly as
  the player suite does.
- Each test tagged `# Feature: flashlight, Property N: <text>` for traceability.

Tests:
1. **Property 1 — never below zero.** Fuzz `battery` in `[0, max]`, `drain_rate` and `delta` in
   `[0, large]`, both `is_on` values; assert `drain(...) >= 0.0` (Req 7.3). Fuzzed, seed 42, 500 iters.
2. **Property 2 — never increases while on.** Fuzz the same with `is_on = true`; assert
   `drain(...) <= battery` (Req 7.4). Fuzzed, seed 42, 500 iters.
3. **Property 3 — flicker in `[0, 1]`.** Fuzz `phase`, `battery_fraction` in `[0, 1]`, and `seed`;
   assert the result is in `[0.0, 1.0]` (Req 7.5). Fuzzed, seed 42, 500 iters.
4. **Property 4 — dips deeper at low battery.** Deterministic example test: over a fixed tick range
   (e.g. ticks `0..999`, mapped to phases via `tick / TICK_RATE`) at a fixed seed, collect flicker
   values at a low and a high `battery_fraction`; assert `min(low) <= min(high)` (Req 5.3, 6.7).
5. **Property 5 — dips more frequent at low battery.** Deterministic example test: over the same fixed
   tick range and seed, count ticks whose flicker value is `< 1.0` at a low vs a high
   `battery_fraction`; assert `dip_count(low) >= dip_count(high)` (`>=`, ties allowed). The fixed tick
   iteration also demonstrates frame-rate independence (Req 5.3, 5.5, 6.7).
6. **Property 6 — purity/determinism.** Call each function twice with identical fuzzed inputs; assert
   exact equality (Req 6.1, 6.6). Fuzzed, seed 42, 500 iters.

The three fuzzed property tests (1, 2, 3) and the determinism test (Property 6) run at 500 iterations
with seed 42 (Req 7.1, 7.2). The dip-depth (Property 4) and dip-count (Property 5) tests are
deterministic example tests over a fixed integer tick range — they do not need fuzzing, but they keep
the suite's fixed-seed discipline by passing a fixed `flicker_seed` to every call. The suite lives
under `game/tests/` and defines no symbol under `game/addons/ps1_resurrect/` (Req 7.6).

### Node-level verification (not property tests)

Node behavior that depends on the scene tree, `SpotLight3D`, and the Input Map is verified by a light
headless smoke test plus a manual eye-check, because it tests wiring and a live light rather than a
pure function (PBT is not appropriate for scene side-effects):

- **Headless smoke test** (`game/tests/`, example-based, not fuzzed): instance `player.tscn`, grab the
  `Flashlight` node, and assert: starts OFF at full battery (Req 1.5); the toggle is driven through
  the real input path with `Input.action_press("flashlight_toggle")` followed by a frame wait
  (`await get_tree().process_frame`) so the node's `_process` observes `is_action_just_pressed`, then
  `Input.action_release("flashlight_toggle")` to reset the action — this turns the `SpotLight3D`
  visible and emits `toggled(true)` (Req 1.1, 1.2, 1.4); forcing the battery to 0 while ON auto-offs
  and emits `toggled(false)` (Req 3.3); a press-then-release at empty battery leaves the state OFF
  (Req 3.4). Driving through `Input.action_press/release` rather than calling the private
  `_try_toggle()` directly exercises the Input Map path required by Req 1.1.
- **Manual eye-check** (video / play): the beam tracks yaw and pitch (Req 4.1, 4.2), the beam renders
  through the PS1 pipeline (Req 4.3), flicker is visible while ON and absent while OFF (Req 5.1, 5.2),
  and the flicker visibly worsens as the battery runs down (Req 5.3). **Perform the eye-check in a
  dark environment** so the `base_energy = 5.0` beam actually reads. Darkening the gray-box room
  permanently belongs to the **level spec**, not this spec — this spec consumes the room from
  `first-person-controller` unchanged. For this spec's eye-check, temporarily lower or disable the
  room's `DirectionalLight` (an inspector tweak or a scratch/test toggle during the check), and do
  **not** commit a change to the room scene. Verifying the beam against reduced room lighting confirms
  the raised `base_energy`/`spot_range`/`spot_angle` defaults read correctly.

### Why no property tests for the node

`SpotLight3D` energy/visibility, the auto-off transition, and the signal emission are side-effect
operations on a scene node whose behavior does not vary meaningfully across 100+ random inputs —
example-based smoke tests catch the wiring bugs, and the visual quality is a human judgment. Only the
pure `FlashlightMath` functions, whose output varies continuously with their inputs, warrant
property-based testing.

## Input Map Action

Add a `flashlight_toggle` action to the `[input]` section of `game/project.godot`, in the same format
as `move_forward`, `sprint`, and the `ps1_toggle_*` actions, bound to physical key **F**
(physical_keycode `70`), with `"device":16` and `"deadzone": 0.5` to match the existing entries:

```ini
flashlight_toggle={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":16,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":70,"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)
]
}
```

Physical keycode (`physical_keycode`) rather than `keycode` is used so the action lands on the same
physical key regardless of layout, matching every existing action in the file. The entry is appended
inside the existing `[input]` section.

**Safe write approach (same as prior specs):** write the `.godot` ini as plain UTF-8 with **no BOM**
and Unix newlines; the `.godot` ini uses spaces, not tabs, so no literal tab characters are needed. A
headless-script append that inserts the block into the `[input]` section preserves the rest of the
file byte-for-byte, so the addon settings and other actions are untouched.

## Battery_Full_Seconds tuning value

Default **`battery_full_seconds = 120.0`** (two minutes of continuous ON time), exported so it is
tunable from the inspector without code changes. Rationale: Day 1 targets 5-10 minutes of play, and
the flashlight is meant to be a quiet clock rather than an instant failure. At two minutes the player
can leave the light on for a meaningful stretch early, but keeping it on the whole level guarantees it
dies — turning the light off to conserve power becomes a real choice, and the worsening flicker gives
an on-screen warning well before empty. With `Drain_Rate = 1.0` battery-second per real second and
`Battery_Max = battery_full_seconds`, the battery reaches 0 after exactly `battery_full_seconds` of ON
time (within frame-delta granularity). A playtester can raise or lower the single exported value to
retune pacing without touching `FlashlightMath`.

## Steering compliance notes

- **Static typing everywhere:** all vars, params, returns, exports, and the signal arg are typed
  (`Flashlight`, `FlashlightMath`, `SpotLight3D`, `bool`, `float`, `int`).
- **Functions under 40 lines:** each `Flashlight` method and each `FlashlightMath` function is small
  and single-purpose (Req 6.8 for math; code rule for all).
- **Input Map, no hardcoded keys:** the toggle is read via `flashlight_toggle`, never a `KEY_F`
  literal (Req 1.1).
- **Signals for decoupling:** `toggled(is_on: bool)` mirrors the `footstep` signal, carrying the new
  state with no audio dependency, so the future audio spec connects without changes here (Req 1.4).
- **`@onready` for node refs:** `_light` is resolved with `@onready`; no `get_node` in `_process`.
- **Underscore-prefixed privates:** `_on`, `_battery`, `_phase`, `_light`, `_try_toggle`,
  `_apply_to_light`.
- **`class_name` at top:** `Flashlight` and `FlashlightMath` are named because tests and the scene
  reference them.
- **`delta` for time-based updates:** drain scales by `delta` (Req 2.3) and `_phase` advances by
  `delta` (Req 5.5), so behavior is frame-rate independent.
- **Single-threaded web-export safe:** pure math, no threads, no server headers (Req 8.4).
- **Addon untouched:** all new code is under `game/lost_souls/player/` and `game/tests/`; nothing is
  added to or modified under `game/addons/ps1_resurrect/` (Req 6.9, 7.6, 8.1-8.3).
- **Pure logic tested before use:** `FlashlightMath` has its property suite before it drives any
  scene (testing rule; Req 7).

## Requirements coverage

| Requirement | Design element | Verified by |
|---|---|---|
| 1.1 read via Input Map | `flashlight_toggle` action; `Input.is_action_just_pressed` | smoke test + eye-check |
| 1.2 toggle ON when OFF & battery>0 | `_try_toggle` gating | smoke test |
| 1.3 toggle OFF when ON | `_try_toggle` | smoke test |
| 1.4 emit Toggle_Event | `toggled(is_on)` signal | smoke test |
| 1.5 init OFF at full battery | `_ready` sets `_on=false`, `_battery=max` | smoke test |
| 2.1 drain by Drain_Rate*delta while ON | `FlashlightMath.drain` ON path | Property 2 |
| 2.2 no drain while OFF | `drain` OFF path returns input | Property 6 + smoke test |
| 2.3 scale drain by delta | `drain` uses `drain_rate*delta` | Property 2 |
| 2.4 constant rate | `DRAIN_RATE` const, independent of battery | Property 2 |
| 3.1 clamp to `[0, max]` | `clampf` in `drain` | Property 1 |
| 3.2 clamp at 0, no negative | `clampf(..., 0.0, ...)` | Property 1 |
| 3.3 auto-off at empty while ON | `_process` auto-off | smoke test |
| 3.4 empty battery stays OFF | `_try_toggle` battery>0 gate | smoke test |
| 3.5 never recharge | no path increases `_battery` | Property 2 |
| 4.1 mounted under Camera_Rig | `SpotLight3D` child of `PitchPivot` | eye-check |
| 4.2 beam along camera forward (±1°) | inherits pivot yaw+pitch | eye-check |
| 4.3 rendered in PS1Viewport | Player under `content_root()` | eye-check |
| 5.1 flicker active while ON, `[0,1]` | `flicker` + `_apply_to_light` | Property 3 + eye-check |
| 5.2 no flicker while OFF | `_apply_to_light` OFF branch | smoke test + eye-check |
| 5.3 deeper AND more frequent dips at low battery | `severity` grows `dip_depth` (linear) and `dip_chance` (quadratic, `severity*severity`) | Property 4 (deeper) + Property 5 (more frequent) + eye-check |
| 5.4 flicker on energy, not battery | multiplier on `light_energy` only | Property 6 + eye-check |
| 5.5 advance flicker by delta, tick quantized | `_phase += delta`, `tick = floor(phase*TICK_RATE)` | Property 5 (frame-rate independence) + eye-check |
| 6.1 pure functions | `FlashlightMath` static, param-only | Property 6 |
| 6.2 drain formula/clamp | `drain` | Property 1, 2 |
| 6.3 never below 0 (for all) | `clampf` lower bound | Property 1 |
| 6.4 never increases while ON (for all) | `drain` ON path | Property 2 |
| 6.5 flicker in `[0,1]` | `flicker` clamp | Property 3 |
| 6.6 flicker deterministic | tick-based hash-of-sine, no RNG/clock | Property 6 |
| 6.7 worse at low battery (measurable) | min(low) ≤ min(high); dip_count(low) ≥ dip_count(high) | Property 4 + Property 5 |
| 6.8 each math fn < 40 lines typed | `drain`, `flicker` | code review |
| 6.9 no symbol in addon | files under `lost_souls/player/` | code review |
| 7.1 500+ iters | `FUZZER_ITERATIONS = 500` | test suite |
| 7.2 fixed seed | `FUZZER_SEED = 42` | test suite |
| 7.3 never-below-zero property | Property 1 test | test suite |
| 7.4 never-increases-while-on property | Property 2 test | test suite |
| 7.5 flicker-in-range property | Property 3 test | test suite |
| 7.6 tests under `game/tests/`, none in addon | `test_flashlight_math.gd` | code review |
| 8.1 new code under game/ only | files under `lost_souls/`, `tests/` | code review |
| 8.2 consume Player/Rig/PS1Viewport unchanged | add nodes to scene, no addon edit | code review |
| 8.3 no game symbol in addon | — | code review |
| 8.4 single-threaded web-export safe | pure math, no threads | eye-check (browser build) |
```
