# Requirements Document

## Introduction

The `flashlight` feature is a **game-side spec** of the Kiroween 2026 project *Atlantis: Lost Souls*. It gives the player a handheld flashlight to carry through the sunken ship: a beam that follows where the camera looks, a battery that drains only while the light is on, and an atmospheric flicker that worsens as the battery runs down. The flashlight is the player's main source of light and tension on Day 1 — seeing less, and watching the light fail, is part of the fear.

**Why this matters (for a beginner):** the ship is dark. The flashlight is how the player sees anything at all, and the slow death of the battery (plus the growing flicker) is a quiet clock that makes the dark feel dangerous without any combat. This spec is deliberately small: toggle the light on and off, drain a battery while it is on, clamp that battery so it can never go negative or refill, turn the light off automatically at empty, and flicker the beam more as the battery drops. All the risky math lives in a pure, testable module so it can be proven correct before it ever runs in a scene.

**Builds on (three completed specs — this spec MUST NOT modify the addon or leak game code into it):**
- `ps1-renderer-core` (complete) and `ps1-post-process` (complete): together these built the reusable `ps1_resurrect` addon and the `PS1Viewport` node that renders the first-person scene at 320x240 with PS1 quirks.
- `first-person-controller` (complete): the first game-side feature. It added a first-person `CharacterBody3D` `Player` (`class_name Player`, scene `game/lost_souls/player/player.tscn`, script `game/lost_souls/player/player.gd`) with a camera rig, rendered through `PS1Viewport` in `game/lost_souls/level/fp_scene.tscn`. It also established the pure, headless-testable `PlayerMath` module (`game/lost_souls/player/player_math.gd`) with a gdUnit4 property suite (`game/tests/test_player_math.gd`). This spec MIRRORS that `PlayerMath` pattern for its own pure math module and consumes the Player and the PS1 pipeline unchanged.

**Where this lives (per `structure.md`):** the flashlight node script and its pure math module live under `game/lost_souls/player/`; the gdUnit4 tests live under `game/tests/`. No new symbol or dependency is introduced under `game/addons/ps1_resurrect/`.

**Done when:** the player can toggle a flashlight on and off with an Input Map action; the light starts off with a full battery; the battery drains at a constant rate only while the light is on and is clamped so it never goes below zero and never increases while on; the light turns off automatically and permanently (no recharge on Day 1) when the battery reaches zero; the beam always points where the camera looks; an atmospheric flicker is always active while the light is on and gets worse as the battery drops without affecting the drain rate; and the pure `FlashlightMath` functions pass a gdUnit4 property suite at 500+ iterations with a fixed seed, including the two required steering properties (battery never below zero, battery never increases while on).

**Out of scope (noted here, handled by a later spec or intentionally excluded):**
- Battery pickups, recharging, or any way to refill the battery during Day 1.
- Inventory, combat, save slots, and multiple flashlight items.
- Real flashlight audio (click, hum) and the `AudioManager` implementation; this spec emits a decoupled toggle signal, and audio is owned by a separate spec.
- The stalker enemy's reaction to light; the `enemy` spec owns the enemy lit timer.
- Multiple light sources, light cookies/textures, and shadow tuning beyond what a single `SpotLight3D` provides by default.

## Glossary

- **Flashlight**: The handheld-light subsystem added by this spec: a `SpotLight3D`-based node with its thin node script, the battery and flicker state, the toggle handling, and the `FlashlightMath` pure functions. Also referred to as the Flashlight_Subsystem.
- **Flashlight_Light**: The `SpotLight3D` node mounted as a child of the Player's Camera_Rig so that the beam direction follows the camera's look direction.
- **Camera_Rig**: The pitch-and-yaw rig under the Player from the `first-person-controller` spec; the Flashlight_Light is mounted so that the beam follows where the Player_Camera looks.
- **Player**: The first-person `CharacterBody3D` (`class_name Player`) from the `first-person-controller` spec, consumed by this spec unchanged.
- **Light_State**: The on/off state of the Flashlight. ON means the Flashlight_Light emits its beam; OFF means it emits no beam.
- **Battery_Level**: The current battery charge, a floating-point value measured in battery-seconds, constrained to the closed range `[0.0, Battery_Max]`.
- **Battery_Max**: The full battery charge, the value of Battery_Level when the battery is full; the Flashlight starts with Battery_Level equal to Battery_Max.
- **Battery_Full_Seconds**: The total real-time duration, in seconds, that the Flashlight can stay ON from a full battery to empty, such that Battery_Max expressed in battery-seconds equals Battery_Full_Seconds.
- **Drain_Rate**: The constant rate at which Battery_Level decreases while the Light_State is ON, equal to `1.0` battery-second per real second, such that a full battery lasts Battery_Full_Seconds of ON time.
- **Flashlight_Toggle_Action**: The named Godot Input Map action `flashlight_toggle` (bound to key `F`) that toggles the Light_State; used instead of a hardcoded key constant.
- **Flicker**: The atmospheric, random modulation of the Flashlight_Light visible intensity while the Light_State is ON. Flicker is cosmetic: it changes how bright the beam looks, not how fast the battery drains.
- **Flicker_Value**: A multiplier in the closed range `[0.0, 1.0]` applied to the Flashlight_Light base energy to produce its displayed energy; `1.0` is full brightness and lower values are dimmer dips.
- **Flicker_Severity**: The degree to which Flicker dips the Flicker_Value, which increases (deeper and more frequent dips) as Battery_Level falls toward `0.0`.
- **Battery_Fraction**: The normalized battery charge, equal to `Battery_Level / Battery_Max` when Battery_Max is greater than `0.0`, in the closed range `[0.0, 1.0]`; `1.0` is full and `0.0` is empty.
- **Toggle_Event**: A decoupled notification (a Godot signal) emitted by the Flashlight when the Light_State changes, carrying the new Light_State and no hard dependency on any audio implementation.
- **FlashlightMath**: The pure, static GDScript class (game-side, under `game/lost_souls/player/`, proposed `flashlight_math.gd`) that mirrors the testable flashlight math — battery drain over a frame delta (clamped, draining only while ON) and Flicker_Value as a deterministic function of phase/time, Battery_Fraction, and a random/seed input — so the logic is testable with gdUnit4 without a running scene, mirroring the `PlayerMath` and `ps1_math.gd` pattern.
- **Input_Map_Action**: A named action defined in the Godot Input Map, used instead of hardcoded physical key constants.
- **PS1Viewport**: The completed addon node (`class_name PS1Viewport`) that renders the first-person scene at 320x240 with PS1 quirks. This spec's light is rendered inside it unchanged.

## Requirements

### Requirement 1: Toggle the flashlight on and off through the Input Map

**User Story:** As a player, I want to turn my flashlight on and off with a key, so that I can control when I light up the dark ship.

#### Acceptance Criteria

1. THE Flashlight SHALL read the toggle intent through the `flashlight_toggle` Input_Map_Action rather than through any hardcoded physical key constant.
2. WHEN the Flashlight_Toggle_Action is pressed WHILE the Light_State is OFF and the Battery_Level is greater than `0.0`, THE Flashlight SHALL set the Light_State to ON so that the Flashlight_Light emits its beam.
3. WHEN the Flashlight_Toggle_Action is pressed WHILE the Light_State is ON, THE Flashlight SHALL set the Light_State to OFF so that the Flashlight_Light emits no beam.
4. WHEN the Light_State changes, THE Flashlight SHALL emit a Toggle_Event carrying the new Light_State.
5. THE Flashlight SHALL initialize with the Light_State OFF and the Battery_Level equal to Battery_Max.

### Requirement 2: Battery drains only while the light is on

**User Story:** As a player, I want my battery to run down only when the flashlight is lit, so that leaving the light off conserves power.

#### Acceptance Criteria

1. WHILE the Light_State is ON, THE Flashlight SHALL decrease the Battery_Level by the Drain_Rate scaled by the frame delta time, such that a full battery lasts Battery_Full_Seconds of continuous ON time within an absolute tolerance of `0.05` seconds.
2. WHILE the Light_State is OFF, THE Flashlight SHALL leave the Battery_Level unchanged, such that no battery is consumed while the light is off.
3. WHEN the Flashlight updates the Battery_Level across a frame, THE Flashlight SHALL scale the drain by the frame delta time so that the drain per real second is independent of the frame rate.
4. THE Flashlight SHALL apply the Drain_Rate as a constant rate that does not change with Battery_Level, such that the battery drains at the same rate when nearly full and when nearly empty.

### Requirement 3: Battery clamps at zero and the light turns off at empty

**User Story:** As a player, I want the light to die when the battery runs out and stay dead, so that the failing flashlight is a real threat with no easy escape on Day 1.

#### Acceptance Criteria

1. THE Flashlight SHALL constrain the Battery_Level to the closed range `[0.0, Battery_Max]`, such that no update drives the Battery_Level below `0.0` or above Battery_Max.
2. WHEN a drain update would drive the Battery_Level below `0.0`, THE Flashlight SHALL clamp the Battery_Level to `0.0` rather than allowing a negative value.
3. WHEN the Battery_Level reaches `0.0` WHILE the Light_State is ON, THE Flashlight SHALL set the Light_State to OFF so that the Flashlight_Light emits no beam.
4. WHILE the Battery_Level is equal to `0.0`, THE Flashlight SHALL keep the Light_State OFF when the Flashlight_Toggle_Action is pressed, such that an empty battery cannot be toggled back on during Day 1.
5. THE Flashlight SHALL never increase the Battery_Level, such that there is no recharge or refill during Day 1.

### Requirement 4: The beam follows where the camera looks

**User Story:** As a player, I want the flashlight beam to point where I am looking, so that the light feels handheld and shows me what is in front of me.

#### Acceptance Criteria

1. THE Flashlight_Light SHALL be mounted under the Player's Camera_Rig such that the beam direction tracks the Player_Camera look direction, including yaw and pitch, as the player looks around.
2. WHILE the Light_State is ON, THE Flashlight_Light SHALL project its beam along the Player_Camera forward direction within an absolute tolerance of `1.0` degree.
3. THE Flashlight_Light SHALL be rendered inside the `PS1Viewport` content used by the first-person scene, such that the beam appears through the PS1 pipeline alongside the rest of the scene.

### Requirement 5: Atmospheric flicker that worsens at low battery

**User Story:** As a player, I want the light to flicker more as the battery dies, so that the failing flashlight builds dread as it runs out.

#### Acceptance Criteria

1. WHILE the Light_State is ON, THE Flashlight SHALL apply a Flicker that modulates the Flashlight_Light displayed energy by a Flicker_Value in the closed range `[0.0, 1.0]`, such that the flicker is always active while the light is on.
2. WHILE the Light_State is OFF, THE Flashlight SHALL apply no Flicker, such that an off light produces no flicker modulation.
3. WHEN the Battery_Fraction decreases toward `0.0`, THE Flashlight SHALL increase the Flicker_Severity so that the Flicker_Value dips are deeper and more frequent at low battery than at high battery.
4. THE Flashlight SHALL apply the Flicker as a multiplier on the Flashlight_Light base energy rather than on the Battery_Level, such that the Flicker changes only the displayed brightness and does not change the Battery_Level or the Drain_Rate.
5. WHEN the Flicker updates across a frame, THE Flashlight SHALL advance the Flicker by the frame delta time so that the flicker behavior is independent of the frame rate.

### Requirement 6: Pure, testable flashlight math

**User Story:** As a developer who relies on tests, I want the battery and flicker math available as pure GDScript, so that gdUnit4 proves the logic is correct without running a live scene.

#### Acceptance Criteria

1. THE FlashlightMath drain and flicker functions SHALL be pure static functions that read only their declared parameters and depend on no scene node, physics state, Input Map, system clock, or external mutable state, so that they return identical outputs for identical inputs under gdUnit4 in headless mode.
2. WHEN the FlashlightMath drain function receives a Battery_Level, a Drain_Rate, a frame delta, a Light_State flag, and a Battery_Max, THE FlashlightMath SHALL return a new Battery_Level equal to the input Battery_Level minus `Drain_Rate * delta` when the Light_State flag is ON, and equal to the input Battery_Level when the Light_State flag is OFF, in both cases clamped to the closed range `[0.0, Battery_Max]`.
3. FOR ALL Battery_Level inputs in `[0.0, Battery_Max]`, all non-negative Drain_Rate and delta inputs, and either Light_State flag, THE FlashlightMath drain function SHALL return a new Battery_Level greater than or equal to `0.0`, such that the battery never drops below zero.
4. FOR ALL Battery_Level inputs in `[0.0, Battery_Max]`, all non-negative Drain_Rate and delta inputs, WHILE the Light_State flag is ON, THE FlashlightMath drain function SHALL return a new Battery_Level less than or equal to the input Battery_Level, such that the battery never increases while the light is on.
5. WHEN the FlashlightMath flicker function receives a phase or time value, a Battery_Fraction in `[0.0, 1.0]`, and a random or seed input, THE FlashlightMath SHALL return a Flicker_Value in the closed range `[0.0, 1.0]`, such that the returned multiplier is always a valid brightness factor.
6. WHEN the FlashlightMath flicker function receives identical phase, Battery_Fraction, and seed inputs, THE FlashlightMath SHALL return identical Flicker_Values across repeated calls, such that the flicker is deterministic and replayable for property testing.
7. WHEN the FlashlightMath flicker function is evaluated at a low Battery_Fraction compared with a high Battery_Fraction over the same set of phase and seed inputs, THE FlashlightMath SHALL produce Flicker_Values whose dips reach lower minimum brightness at the low Battery_Fraction, such that the flicker is measurably worse at low battery.
8. THE FlashlightMath drain and flicker functions SHALL each be implemented in fewer than 40 lines of statically typed GDScript.
9. THE FlashlightMath functions SHALL define no symbol inside `game/addons/ps1_resurrect/`, such that the game-side pure logic lives under `game/lost_souls/player/`.

### Requirement 7: gdUnit4 property suite for the flashlight math

**User Story:** As a developer, I want a property-based test suite for the flashlight math, so that the battery and flicker rules are proven across many inputs, not just a few examples.

#### Acceptance Criteria

1. THE flashlight test suite SHALL exercise the FlashlightMath drain and flicker functions with a gdUnit4 fuzzer running at least `500` iterations per property.
2. THE flashlight test suite SHALL use a fixed fuzzer seed so that every property run is reproducible and replayable.
3. THE flashlight test suite SHALL include a property verifying that, FOR ALL valid inputs, the FlashlightMath drain function returns a Battery_Level greater than or equal to `0.0` (the never-below-zero property).
4. THE flashlight test suite SHALL include a property verifying that, FOR ALL valid inputs WHILE the Light_State flag is ON, the FlashlightMath drain function returns a Battery_Level less than or equal to the input Battery_Level (the never-increases-while-on property).
5. THE flashlight test suite SHALL include a property verifying that, FOR ALL valid inputs, the FlashlightMath flicker function returns a Flicker_Value within the closed range `[0.0, 1.0]`.
6. THE flashlight test suite SHALL live under `game/tests/` and SHALL define no symbol inside `game/addons/ps1_resurrect/`.

### Requirement 8: Consume the addon and first-person controller unchanged

**User Story:** As a developer, I want the flashlight to build only on the finished addon and player, so that adding light does not break the renderer or the controller and the addon stays reusable.

#### Acceptance Criteria

1. THE Flashlight SHALL add all new code under `game/lost_souls/` and `game/tests/`, such that no file under `game/addons/ps1_resurrect/` is created or modified by this spec.
2. THE Flashlight SHALL consume the `Player`, the Camera_Rig, and the `PS1Viewport` from the completed specs without modifying, subclassing, or importing private internals of the `ps1_resurrect` addon.
3. THE Flashlight SHALL reference no `lost_souls` game symbol from inside `game/addons/ps1_resurrect/`, such that the addon remains free of game-code dependencies.
4. WHERE the game runs as a single-threaded web export in a browser, THE Flashlight SHALL function within that export without requiring server threading headers, such that the flashlight works in the browser build.
