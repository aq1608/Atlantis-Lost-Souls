# Design Document

## Overview

The `stalker-enemy` feature adds the one creature of Day 1 of *Atlantis: Lost Souls*. The player reads the note in the Crew Room. The chase starts behind them, 2.0 s after the note is first closed or as soon as they leave the room, whichever comes first. A tall dark shape appears at `Spawn_B1` (29, 0, 0), at the edge of the fog, and walks toward the player at 4.0 m/s with audible footsteps. It vanishes after 0.75 s of continuous light and reappears behind the player, out of the light, after 3.0 s. The player runs east to a door in the exit chamber, turns around, and closes it from at least 0.5 m beyond the slab. Closing the door is the escape: the stalker is gone at once, the slab lands with a close sound, the stalker bangs on the door from the other side 1.2 s later, and the existing ending plays 2.0 s after the press. If the stalker gets within 1.2 m of the player first, the screen and the sound fade out over 1.0 s and Day 1 restarts. One encounter, one run.

Every rule is a pure function in `StalkerLogic` that gdUnit4 proves before any scene uses it, the same split as `InteractMath`, `GameStateLogic`, and `AudioLogic`. A thin `Stalker` node owns the state, two countdowns, and the scene references, and calls `StalkerLogic` for every decision. A thin `ExitDoor` node owns one flag and one tween. `Day1Scene` gets a few hooks: it creates and binds the stalker and the door, owns the chase-start countdown, reacts to the `caught` signal, closes the door on the `interact` press, ends the stalker at that press, runs the 2.0 s door clock (close sound, bang sound, then the existing ending), and restarts the scene after a catch. The `AudioManager` and `GameState` autoloads are used through their public API only, and no third autoload is added.

All new code lives under `game/lost_souls/` and `game/tests/`. This spec does not edit `game/addons/ps1_resurrect/`, `player.gd`, `flashlight.gd`, or any existing `.ogg` file. It makes exactly one addition to `audio_manager.gd` (two door cue slots and two methods, see [AudioManager door addition](#audiomanager-door-addition)), which is the only `audio_manager.gd` edit in this spec, and it commits two new CC0 sounds (`door_close_01.ogg`, `door_bang_01.ogg`) with their `.ogg.import` files. It touches `day1_scene.gd`, `day1_level.tscn` (five marker nodes, one door node with three children, one group move), `day1_hud.gd` plus `day1_hud.tscn` (one overlay, two text parameters), and the doc comment of `GameStateLogic.can_end`. It updates the existing tests that triggered the ending through the exit zone.

### Key design decisions

1. **Pure `StalkerLogic` plus a thin `Stalker` node.** The rules that can be wrong (lit cone, timer, spawn choice, chase target, chase start, door rule, step, catch radius, the transition table) are static functions on parameters, so a fuzzer with seed 42 can hit them 500 times without a scene. The steering rule "the enemy always relocates within 1 second of continuous light" is proven on the pure functions and then once more through the node in a smoke test.
2. **One transition function, `next_state`.** The node never assigns `_state` except from `StalkerLogic.next_state`. The table has 25 pairs, so a truth-table test covers it exhaustively (Requirement 14.6).
3. **Straight-line chase with a doorway clamp.** The stalker has no collision and no path finding. `chase_target` clamps the target z to 0.9 m while the stalker is in Corridor B or C, so the line from `Spawn_B1` into the Crew Room goes through its west doorway. See [Spawn markers](#spawn-markers-and-why-a-straight-line-is-safe).
4. **The first spawn is scripted, later spawns go behind the player.** The first appearance is always `Spawn_B1`, with a pure fallback if the player is within 15 m of it. Relocations choose among markers that are west of the player (lower x) and at least 15 m away, with a seedable `RandomNumberGenerator`, and fall back to the farthest-west marker. Nothing ever spawns ahead of the player, so lighting the stalker pushes it back and never blocks the run.
5. **`Day1Scene` owns the chase start.** It counts `first_close_elapsed` with `delta` and calls `Stalker.start_chase()` once, through `StalkerLogic.should_start_chase`. The `Stalker` connects to no `GameState` signal. Opening the note starts nothing, so the player is never caught while reading.
6. **The door is the escape, and the ExitZone is only a hint.** `ExitDoor` starts open and has no collision. One `interact` press closes it when `StalkerLogic.can_close_door` allows and starts the door timeline, and the existing `_run_ending` plays 2.0 s later. The `ExitZone` only shows a nudge.
7. **Catch beats door.** `Day1Scene._process` runs before `Stalker._process` (a parent runs before its children), so the door handler first calls `Stalker.check_catch()` itself, and only then evaluates the door. A catch in the same frame therefore wins.
8. **The footstep emitter stays in the level.** The node moves the existing `StalkerPlaceholder` marker (the `StalkerStepEmitter` stays its child), so the audio smoke tests that expect exactly one emitter in the Day 1 scene stay valid.
9. **A dormant stalker never touches the placeholder.** The Atrium demo from the audio spec keeps playing from (38, 0, 1) as foreshadowing.
10. **Audio is touched only on state changes.** `AudioManager.set_stalker_speed` runs when the state enters or leaves `CHASING`, never per frame, because a per-frame call with 0 would cancel the one-time Atrium demo.
11. **The catch reuses the ending's audio fade.** `AudioManager.begin_ending_fade(StalkerLogic.CATCH_FADE_S)` fades Ambience and SFX (never Master) and cancels scheduling. `AudioManager.reset()` in the restarted scene restores the buses.
12. **The restart seam is a signal plus a flag.** `Day1Scene` emits `restart_requested` and calls `reload_current_scene()` only when `auto_restart` is true. Tests set `auto_restart` to false.
13. **The lit test reuses `InteractMath.is_targetable`.** One tested cone formula serves the clue, the door, and the stalker.
14. **The door close is a delta-driven timeline in `Day1Scene`.** The press ends the stalker and starts a door clock. The scene's own clock, not a tween signal and not a `SceneTreeTimer`, triggers the close sound at 0.4 s, the bang at 1.6 s, and the unchanged `_run_ending` at 2.0 s, so a test driving `delta` by hand sees every step and a freed scene leaves no stale timer. The ending is delayed so that `begin_ending_fade` (which fades the SFX bus and stops the players after 3 s) starts after the bang and lets the echo tail fade with the screen.
15. **Door sounds go through the existing `_play_3d` path.** `AudioManager` gets two cue slots and two thin methods (parameter `Variant`, see below), nothing else changes, so the missing-file check, the freed-node check, and the player cap all still apply.
16. **The door keeps a 0.5 m clearance.** `can_close_door` requires the player x to be strictly greater than the door x plus `DOOR_CLEARANCE_M`, so the slab never drops through the 0.4 m capsule.

### Why a creature that only light can keep away fits the pillar

The pillar is "atmosphere over action". The player has no weapon. The beam reaches 12 m and the fog hides everything beyond 15 m, so the stalker lives in the 12 to 15 m gap: the player hears it, sees a dim shape, and can only act by turning the beam on it for 0.75 s. The light is a choice, because the battery drains while it is on. Nothing in the design tells the player what the stalker is.

## Architecture

### State machine

```mermaid
stateDiagram-v2
    [*] --> DORMANT
    DORMANT --> CHASING : CHASE_TRIGGERED (Day1Scene calls start_chase, spawn found)
    CHASING --> RELOCATING : LIT_LIMIT_REACHED (0.75 s of continuous light)
    RELOCATING --> CHASING : REAPPEAR_ELAPSED (3.0 s hidden, spawn found)
    CHASING --> CAUGHT : CAUGHT_PLAYER (within 1.2 m)
    DORMANT --> ENDED : ENDING_STARTED (door closed)
    CHASING --> ENDED : ENDING_STARTED (door closed)
    RELOCATING --> ENDED : ENDING_STARTED (door closed)
    CAUGHT --> CAUGHT : any event (absorbing)
    ENDED --> ENDED : any event (absorbing)
```

Transition table for `next_state(state, event)`. A cell with a state name is a change, a dash means "returns the input state". The table is unchanged by the door: `ENDING_STARTED` is now sent only by the door close.

| State \ Event | CHASE_TRIGGERED | LIT_LIMIT_REACHED | REAPPEAR_ELAPSED | CAUGHT_PLAYER | ENDING_STARTED |
| --- | --- | --- | --- | --- | --- |
| DORMANT | CHASING | - | - | - | ENDED |
| CHASING | - | RELOCATING | - | CAUGHT | ENDED |
| RELOCATING | - | - | CHASING | - | ENDED |
| CAUGHT | - | - | - | - | - (stays CAUGHT) |
| ENDED | - | - | - | - | - (stays ENDED) |

A catch while `DORMANT` or `RELOCATING` is ignored by the table. A second `CHASE_TRIGGERED` while `CHASING` is ignored. `CAUGHT` and `ENDED` are absorbing, and `CAUGHT` is not turned into `ENDED` by `ENDING_STARTED`.

**Catch and door guards (exactly one wins per run).**

| Situation | Result | Which guard |
| --- | --- | --- |
| Door pressed after a catch | refused, door stays open | `can_close_door(stalker_caught = true)` and the scene's `_caught` latch |
| Catch after the door closed | ignored | the stalker is `ENDED` (`next_state`), and `_on_stalker_caught` returns on `_ended` |
| Door pressed in the same frame as a catch | the catch wins | `_try_close_door` calls `Stalker.check_catch()` first, then evaluates the door |
| Door pressed while the stalker is `RELOCATING` or `DORMANT` | the door closes | no catch is possible in those states |
| Door pressed twice | the second press does nothing | `door_closed` and `ended` in `can_close_door` |
| Catch signal during the 2.0 s wait | ignored, no fade | the stalker is `ENDED` so it never emits, and `_on_stalker_caught` also returns on the `_door_closed` latch |
| Player at x 82.5 or less | door refused | `can_close_door` needs x strictly greater than `door_x + DOOR_CLEARANCE_M` |

What each state does:

| State | `visible` | Moves | Lit timer | Light check | Catch check | `AudioManager` speed | Placeholder |
| --- | --- | --- | --- | --- | --- | --- | --- |
| DORMANT | false | no (parked at (0, -100, 0)) | 0 | no | no | not touched | untouched, stays at (38, 0, 1) |
| CHASING | true | yes, `CHASE_SPEED` (4.0) toward `chase_target` | counts while lit, reset when unlit | yes | yes (also on a door press) | `CHASE_SPEED` | set to the stalker position every frame |
| RELOCATING | false | no | 0 | no | no | 0 | untouched until reappearance |
| CAUGHT | true (frozen in view) | no | 0 | no | no | 0 | untouched |
| ENDED | false | no | 0 | no | no | 0 (only if it was chasing) | untouched |

### Chase start (owned by `Day1Scene`)

```mermaid
flowchart TD
  open["Note opened (first read marks the clue)"] -->|no chase| wait["wait"]
  wait --> close["Note closed for the first time"]
  close --> timer["first_close_elapsed = 0, counts up with delta"]
  timer --> check["should_start_chase(elapsed, left_room, started)"]
  wait --> left["clue found and player x < 47 or > 57"]
  left --> check
  check -->|true| go["latch _chase_started, call Stalker.start_chase()"]
  check -->|false| frame["next frame"]
```

- **Which close counts.** In `_update_interact`, `open` is read before the press. If `open` was true and `_hud.is_clue_open()` is false after `_handle_interact_press`, `notify_note_closed()` runs. It sets `first_close_elapsed` to 0.0 only when it is still unset (below 0). A later reopen and close leaves it alone. A closed-and-reopened note does not restart the 2.0 s.
- **Opening starts nothing.** Opening the note only marks the clue. The chase is not started from `GameState.clue_found_changed`, and `Stalker` no longer connects to it.
- **Leaving the room.** `has_left_crew_room(GameState.clue_found, player.x)` is true when the clue is found and the player's x is below 47 or above 57. The clue sits at x = 52, so the player was inside when it was found. Leaving in either direction starts the chase on the same frame, even while the note is still open. Standing exactly on x = 47 or x = 57 is still inside.
- **Clue never read.** `first_close_elapsed` stays unset and `has_left_crew_room` stays false, so `should_start_chase` is false for ever and the chase never starts.
- **Latch.** `Day1Scene._chase_started` blocks a second call. `Stalker._chase_started` blocks it again inside the node. The countdown stops counting once the chase has started, the ending has fired, or a catch is latched.
- **Timer.** `advance_chase_start(delta)` adds `maxf(delta, 0.0)` to `first_close_elapsed` while it is set. It uses no real-time clock. A test calls it directly after `scene.set_process(false)`.

### Node tree

```
Day1Scene (Control, day1_scene.gd)                     <- hooks added
├─ PS1Viewport
│  └─ SubViewport (content_root())
│     ├─ ShipInterior (day1_level.tscn)                <- 5 Marker3D and ExitDoor added
│     │  ├─ StalkerPlaceholder (Marker3D)               existing, moved by the Stalker
│     │  │  └─ StalkerStepEmitter (AudioStreamPlayer3D) existing, exactly one
│     │  ├─ Spawn_B1 (groups stalker_spawn, stalker_first_spawn), Spawn_B2, Spawn_C1, Spawn_C2, Spawn_C3 (groups stalker_spawn) (Marker3D, NEW)
│     │  ├─ ExitDoor (Node3D, exit_door.gd, group exit_door, NEW) at (82, 0, 0)
│     │  │  ├─ Slab (MeshInstance3D, 0.3 x 3.0 x 2.2 m, no collision)
│     │  │  │  └─ HazardBand (MeshInstance3D, 0.32 x 0.2 x 2.22 m, local (0, -1.4, 0), Requirement 17)
│     │  │  ├─ Frame (Node3D, Requirement 17) with JambL, JambR, Lintel (MeshInstance3D, visual only)
│     │  │  ├─ DoorLamp (OmniLight3D, local (-0.6, 2.6, 0), Requirement 17)
│  │  ├─ CloseEmitter (AudioStreamPlayer3D, local (0, 1.5, 0), volume_db 0, no script, no stream)
│  │  └─ BangEmitter (AudioStreamPlayer3D, local (-0.5, 1.5, 0), volume_db +6, no script, no stream)
│     │  └─ ExitZone (Area3D, group exit_zone)          existing, now only shows the nudge
│     ├─ Player (CharacterBody3D)
│     │  └─ PitchPivot
│     │     ├─ Camera3D
│     │     ├─ Flashlight (Flashlight)
│     │     └─ Flashlight_Light (SpotLight3D)           read by the Stalker
│     └─ Stalker (Node3D, stalker.gd)                   NEW, added in _resolve_nodes
│        └─ Body (Node3D)
│           ├─ Torso, Head, LegL, LegR, ArmL, ArmR (MeshInstance3D, 6 meshes)
└─ Day1Hud (CanvasLayer)
   ├─ InteractPrompt (Label)                            text now set by show_prompt
   ├─ ExitNudge (Label)                                 text now set by show_exit_nudge
   └─ CatchScreen (ColorRect)                           NEW
```

The stalker and the door have no `CollisionObject3D`, and the stalker has no light. The stalker needs no child node for the audio follow, because it moves the `StalkerPlaceholder` directly.

### Per-frame flow (state `CHASING`)

```mermaid
flowchart TD
  proc["_process(delta)"] --> tick["tick(delta)"]
  tick -->|RELOCATING| reloc["count down 3.0 s, then choose a spawn behind the player"]
  tick -->|CHASING| lit["lit = is_lit(light.visible, camera, lit point, beam)"]
  lit --> timer["timer = advance_lit_timer(timer, delta, lit)"]
  timer -->|should_relocate| vanish["event LIT_LIMIT_REACHED: hide, speed 0, return"]
  timer -->|no| walk["target = chase_target(position, player); position = step_toward(position, target, 4.0, delta); move placeholder"]
  walk --> catch["check_catch: is_caught(position, player, 1.2) ?"]
  catch -->|yes| caught["event CAUGHT_PLAYER: freeze, speed 0, emit caught"]
  catch -->|no| done["end of frame"]
```

The order inside a chasing frame is: light check, relocation, movement, catch check. If the light reaches the limit on the same frame the stalker would have caught the player, the light wins and the stalker relocates. This is deliberate: a player who held the beam for 0.75 s earned the save. The door press path runs only the catch check (see below).

### Catch sequence

```mermaid
sequenceDiagram
    participant S as Stalker
    participant A as AudioManager
    participant D as Day1Scene
    participant H as Day1Hud
    S->>S: is_caught true, next_state gives CAUGHT
    S->>A: set_stalker_speed(0)
    S->>D: caught signal (once)
    D->>D: latch _caught (ignored if _ended or already caught)
    D->>H: hide prompt and clue, show_catch(CATCH_FADE_S)
    D->>A: begin_ending_fade(CATCH_FADE_S)
    D->>D: Player process_mode = DISABLED, mouse visible
    D->>D: tween_interval(CATCH_FADE_S), then _request_restart()
    D-->>D: restart_requested signal, then reload_current_scene() when auto_restart
    Note over D: the tween belongs to Day1Scene, so a freed scene never restarts
```

### Exit door sequence

```mermaid
sequenceDiagram
    participant P as Player (interact press)
    participant D as Day1Scene
    participant S as Stalker
    participant X as ExitDoor
    participant A as AudioManager
    P->>D: interact just pressed (in _update_interact)
    D->>S: check_catch() (catch is evaluated first)
    S-->>D: caught signal if within 1.2 m (then the door is refused)
    D->>D: can_close_door(clue, player x, door x, caught, targetable, closed, ended)
    Note over D: t = 0.0, door clock starts, door_closed latched
    D->>X: close() (flag set now, slab tweens down over 0.4 s)
    D->>S: end_chase() (ENDED, hidden, set_stalker_speed(0))
    D->>D: Player process_mode = DISABLED
    Note over D: t = 0.4 (DOOR_CLOSE_S), slab lands
    D->>A: play_door_close(CloseEmitter)
    Note over D: t = 1.6 (DOOR_CLOSE_S + DOOR_BANG_DELAY_S)
    D->>A: play_door_bang(BangEmitter)
    Note over D: t = 2.0 (DOOR_ENDING_DELAY_S)
    D->>D: _run_ending() unchanged: _ended = true, ending screen, 3 s fade, audio fade, mouse visible
    X-->>D: closed signal when the slab lands (visual and observers only, drives no sound)
```

**Why `check_catch()` is needed.** Godot calls `_process` on a parent before its children. `Day1Scene` is an ancestor of the `Stalker`, so in a frame where the player presses `interact` the scene handler runs before the stalker's own catch check. Without the explicit call, a stalker that moved within 1.2 m on the previous frame would be checked only after the door had closed. `check_catch()` is the same code `_tick_chasing` ends with, so the order inside the frame becomes: catch first, door second. A stalker that is `RELOCATING`, `DORMANT`, `CAUGHT`, or `ENDED` is not caught by it (the state guard).

### Spawn markers and why a straight line is safe

The stalker walks in a straight line toward a target near the player's horizontal position, with no collision and no path finding. That is safe only where the straight line stays inside open space, so the markers follow user note A: **main corridors only, never side rooms**.

The Main_Route is one straight line along +X, from the Player start at x = 2 to the exit chamber (x 82 to 90): Corridor A (x 0 to 15), the Atrium (x 15 to 27, z ±5), Corridor B (x 27 to 47, z ±1.3), the Crew Room (x 47 to 57, z ±4), Corridor C (x 57 to 82, z ±1.3), and the exit chamber (x 82 to 90, z ±3, 6 m wide). Side rooms (Cabin at z 8, Galley at z 7) branch off to the side. A marker in a side room would make the stalker walk through a bulkhead to reach a player in the corridor, so there are none.

| Marker | Position (x, y, z) | Segment | Groups |
| --- | --- | --- | --- |
| `Spawn_B1` | (29, 0, 0) | Corridor B | `stalker_spawn`, `stalker_first_spawn` |
| `Spawn_B2` | (36, 0, 0) | Corridor B | `stalker_spawn` |
| `Spawn_C1` | (62, 0, 0) | Corridor C | `stalker_spawn` |
| `Spawn_C2` | (70, 0, 0) | Corridor C | `stalker_spawn` |
| `Spawn_C3` | (78, 0, 0) | Corridor C | `stalker_spawn` |

All five sit on a corridor centreline (z = 0, y = 0, the floor top). Only `Spawn_B1` has a special role (the first spawn). The earlier `Spawn_C*` roles and the "two markers ahead of the clue" rule are gone.

**Eligibility sweep (relocation).** A marker is eligible when its x is less than the player's x (behind) and its horizontal distance is at least 15 m. On the centreline that means the marker x is at most the player x minus 15. When none is eligible, `choose_relocation` returns the farthest-west marker (`Spawn_B1`, the lowest x).

| Player x | Eligible markers | Result |
| --- | --- | --- |
| 2 to 43 | none | fallback: `Spawn_B1` (farthest west, may be ahead of or beside the player) |
| 44 to 50 | B1 | eligible, no fallback |
| 51 to 76 | B1, B2 | eligible, no fallback |
| 77 to 84 | B1, B2, C1 | eligible, no fallback |
| 85 to 90 | B1, B2, C1, C2 | eligible, no fallback |

`Spawn_C3` (x 78) needs a player x of at least 93, so it is never eligible on the route. It stays in the layout as a candidate that only applies when it is behind the player, as decided. The fallback is therefore used only for a player west of x 44, which the chase start rules make nearly impossible (see below). The smoke test sweeps every whole x from 44 to 90 and checks at least one eligible marker, and every whole x below 44 and checks the `Spawn_B1` index (Requirements 4.19 and 4.20).

**What this means for the run.** While the player is in Corridor C or the exit chamber, a lit stalker reappears at `Spawn_B1` or `Spawn_B2`, 26 to 61 m west. At 4.0 m/s that is 6 to 15 s of walking, so a relocation after the player has passed x 62 effectively ends the threat. A relocation while the player is in the Crew Room puts the stalker 15 to 25 m back, which gives about 4 to 7 s of reprieve.

**First spawn.** `choose_first_spawn(markers, preferred_index, player_pos, 15.0)` returns `Spawn_B1` when the player is at least 15 m from it. The chase starts when the player leaves the Crew Room (x of about 47 or 57) or within 2.0 s of closing the note, so the player is at x of 47 or more and `Spawn_B1` is 18 m or more away. The first appearance is therefore the same every run: about 28 m behind the player at x 57. The fallback rules (nearest marker west of the player and at least 15 m away, else the marker farthest from the player) are defensive, for a test or a later level edit.

**Why the walk stays inside the corridors.** A marker is at z = 0. While the stalker is in Corridor B or C, `chase_target` clamps the target z to ±0.9, so the line stays inside the 2.0 m wide doorways (opening |z| below 1.0 between 0.2 m pillars). The clamp also covers the line from `Spawn_B1` (x 29) into the Crew Room: a player at (52, 0, -3) is targeted as (52, 0, -0.9), and the line crosses the west doorway at x = 47 at z of about -0.7. The target switches to the real player position once the stalker's x is outside the corridor ranges (inside the Crew Room, the Atrium, or the exit chamber). Edge cases: the ranges include their end points (27, 47, 57, 82), so the switch happens at x just above 47, 82, and just below 27 and 57.

**Accepted limitation: open boxes.** The Atrium, the Crew Room, and the exit chamber are wider than the corridors and have no clamp. A player standing off-centre in a room can see the straight line cut a door frame or the corner of a wall. This is acceptable: the rooms are open boxes, the route is a single line, there is no reason to stand in a corner under chase, and the stalker is hidden by fog until it is within a few metres. A player inside a side room can also see the stalker cross a bulkhead. That is outside the intended route and is accepted. The clamp does not stop a stalker that was relocated west of a corridor wall from cutting a corner when the player is in the Atrium, which is also accepted.

**Dormant parking.** The dormant stalker sits at `PARK_POSITION` (0, -100, 0) with `visible` false. It never moves the placeholder.

### Audio integration

- **Speed on state changes only.** `_update_audio(previous, next)` calls `AudioManager.set_stalker_speed(CHASE_SPEED)` when the new state is `CHASING` and `set_stalker_speed(0.0)` when the previous state was `CHASING` and the new one is not. `DORMANT` to `ENDED` calls nothing, so a running Atrium demo is not cancelled. There is no per-frame call anywhere. The door close ends the stalker through this path, so the footsteps stop through `set_stalker_speed(0)` on the state change.
- **Emitter follow.** While `CHASING`, the stalker sets the `StalkerPlaceholder` global position to its own every frame. On a reappearance it moves the node and the placeholder to the new marker first, and only then does the state change to `CHASING` and the speed become 4.0, so the first step after a relocation plays at the new place (Requirement 11.6).
- **No emitter jump during the echo tail.** The placeholder is not moved when the stalker vanishes, only when it reappears 3.0 s later. The step file is 1.64 s long, so any echo tail has ended before the emitter moves.
- **Atrium demo (decision).** The demo keeps playing from the placeholder's dormant spot (38, 0, 1). Justification: when the player first enters the Atrium trigger (x = 16) the stalker is always `DORMANT`, because the chase starts only after the clue at x = 52 has been read and closed. The dormant stalker never touches the placeholder, so the demo, the audio smoke tests, and the foreshadowing are unchanged. If the demo were still running when the chase starts, `set_stalker_speed(4.0)` replaces it, which is the right outcome.
- **Footsteps before a catch.** The speed becomes 4.0 on the same frame the stalker appears. The first step countdown equals the step interval, so the first step plays 0.40 s after the chase starts. The stalker appears 15 m or more from the player and a catch needs it within 1.2 m, so it must cover at least 15 m - 1.2 m = 13.8 m. At 4.0 m/s that takes at least 13.8 / 4.0 = 3.45 s on a motionless player (about 6.7 s from `Spawn_B1`, 28 m from a player at x 57: (28 - 1.2) / 4.0). The first step at 0.40 s is well before 3.45 s, so a catch never comes without audible footsteps first. A smoke test asserts it (Requirement 14.17).
- **Cadence at 4.0 m/s (settled).** `AudioLogic.step_interval(4.0, 1.6, 0.4, 2.0)` gives 1.6 / 4.0 = 0.40 s per step, which is exactly `STEP_MIN_S`, so the cadence sits on the minimum clamp. `stalker_step_01.ogg` is a two-hit file of 1.64 s, so each step restarts the same `AudioStreamPlayer3D` and clips the previous echo tail. Approved by the user after listening at 4.0 m/s (0.40 s per step, clamped at `STEP_MIN_S`). `STEP_STRIDE_M` (1.6), `STEP_MIN_S` (0.4), `STEP_MAX_S` (2.0), and `DEMO_SPEED` (1.2) stay unchanged, and no existing cue or `.ogg` file changes. The only `audio_manager.gd` edit in this spec is the door addition below (Requirements 11.11 and 15.17).
- **Door sounds.** `Day1Scene` plays `door_close` on the `CloseEmitter` when its door clock reaches 0.4 s and `door_bang` on the `BangEmitter` at 1.6 s, through `AudioManager.play_door_close` and `play_door_bang` (see [AudioManager door addition](#audiomanager-door-addition)). The `ExitDoor.closed` signal still fires when the tween ends, but it drives no sound, because a tween runs on engine time and a test driving `delta` by hand would never see it.
- **Why the ending waits 2.0 s.** `begin_ending_fade` fades the Ambience and SFX buses over 3 s and stops the players when the fade finishes. A fade that started at the press would cut the bang off while it plays into a fading bus. Starting the fade at 2.0 s, just after the bang hits at 1.6 s, lets its long hull echo fade out with the screen.
- **Door emitters and the footstep emitter.** The footstep emitter plays at `volume_db` 12 with `unit_size` 6.0 and `max_distance` 40.0. The door emitters use the same attenuation, starting at 0 dB (close) and +6 dB (bang). The final levels are an ear check.
- **Catch fade audio.** `begin_ending_fade(1.0)` fades Ambience and SFX to -80 dB over 1.0 s and cancels every scheduled sound. The restarted scene's `_bind_audio` runs `AudioManager.reset()`, which kills the tween and restores both buses (the existing mid-fade reset rule).

## Components and Interfaces

### AudioManager door addition

This is the ONLY edit to `game/lost_souls/audio/audio_manager.gd` in this spec (Requirements 11.1, 11.11, 13.8, 15.17). `STEP_STRIDE_M`, `STEP_MIN_S`, `STEP_MAX_S`, `DEMO_SPEED`, `MAX_POSITIONAL_PLAYERS`, `_play_3d`, `_positional_playing`, `begin_ending_fade`, `reset()`, and the four existing cues stay as they are.

```gdscript
# Two new entries at the end of CUES (same {path, bus} shape):
	&"door_close":
	{
		"path": "res://lost_souls/audio/door_close_01.ogg",
		"bus": BUS_SFX,
	},
	&"door_bang":
	{
		"path": "res://lost_souls/audio/door_bang_01.ogg",
		"bus": BUS_SFX,
	},


## Plays the door shutting on a positional emitter. Untyped parameter on purpose: a freed instance
## cannot be passed to a parameter typed Node or Object (Godot rejects it before the body runs),
## so the guard is is_instance_valid inside _play_3d.
func play_door_close(emitter: Variant) -> void:
	_play_3d(&"door_close", emitter)


## Plays the stalker hitting the door from the other side. Same rules as play_door_close.
func play_door_bang(emitter: Variant) -> void:
	_play_3d(&"door_bang", emitter)
```

- **Why `Variant`.** The user's request wrote `emitter: Node`. The audio spec showed that a freed node passed to a typed `Node` or `Object` parameter raises an error before the function body runs, and the Day 1 scene can be freed during the 2.0 s wait. `_play_3d` already takes `target: Variant` and checks `_is_live`, so the two methods inherit the missing-file check (`ResourceLoader.exists()` through `_load_cue`, one warning per slot), the freed-node check, and the cap.
- **Counting.** `_play_3d` increments `_play_counts[slot]`, so `play_count(&"door_close")` and `play_count(&"door_bang")` work and `reset()` clears them.
- **Cap budget.** `_positional_playing()` counts only the cached drip emitters and the cached stalker emitter, not the door emitters. The counted set is at most 4 drips + 1 footstep emitter = 5, which is less than `MAX_POSITIONAL_PLAYERS` (6). The cap check in `_play_3d` (`_positional_playing() < MAX_POSITIONAL_PLAYERS`) still runs for `door_close` and `door_bang`, but it can never refuse them, because 5 is always below 6 and `CloseEmitter` and `BangEmitter` are not counted. `_positional_playing()` is not changed and gets no door emitters. The last footstep's echo may still be playing under the close sound, and that is fine.
- **Ending fade.** `_stop_players()` stops only the cached players, so the door emitters are not stopped by the fade. They are on the SFX bus, which the fade takes to -80 dB, and the bang (3.2 s from t 1.6) ends before the 3 s fade finishes (t 5.0), so the omission is inaudible.
- **Import.** Both `.ogg.import` files keep `loop=false`, like the drip, groan, and step cues.

### `StalkerLogic` pure module: `game/lost_souls/enemy/stalker_logic.gd`

`class_name StalkerLogic extends RefCounted`. Static, fully typed, reads only its parameters. Tests land in `game/tests/test_stalker_logic.gd` before any scene calls it.

```gdscript
class_name StalkerLogic
extends RefCounted
## Pure stalker rules. No scene, Input Map, autoload, clock, or random state, so gdUnit4 tests it
## headless. Mirrors interact_math.gd and audio_logic.gd.

enum State { DORMANT, CHASING, RELOCATING, CAUGHT, ENDED }
enum Event { CHASE_TRIGGERED, LIT_LIMIT_REACHED, REAPPEAR_ELAPSED, CAUGHT_PLAYER, ENDING_STARTED }

## Seconds of continuous light before the stalker vanishes. 0.75 plus one frame stays inside 1.0 s
## for any frame time up to 0.25 s (the steering rule "relocates within 1 second").
const LIT_LIMIT_S: float = 0.75
## Horizontal chase speed in m/s: above the player's walk 2.5, equal to the sprint 4.0. At 3.0 a
## walking player reached the door with the stalker 23 m back, inside the 15 m fog. At 4.0 the gap
## is about 13 m, so the stalker is seen coming out of the fog. A sprinter keeps the gap.
const CHASE_SPEED: float = 4.0
## Horizontal distance in metres at or below which the stalker catches the player.
const CATCH_RADIUS_M: float = 1.2
## Seconds the stalker stays hidden and silent during a relocation.
const REAPPEAR_DELAY_S: float = 3.0
## Smallest horizontal distance for a spawn. Equals PS1Settings.fog_far (15.0 by default,
## ps1_fog_far shader global), the distance at which the PS1 depth cueing is complete.
const SPAWN_MIN_DISTANCE_M: float = 15.0
## Flashlight reach in metres. Mirrors Flashlight.spot_range (12.0). Fallback only: the Stalker
## reads the real value from the Flashlight_Light node.
const BEAM_RANGE_M: float = 12.0
## Flashlight cone half-angle in degrees. Godot's SpotLight3D.spot_angle is already the half-angle.
## Mirrors Flashlight.spot_angle (30.0). Fallback only.
const BEAM_HALF_ANGLE_DEG: float = 30.0
## Seconds of the catch fade (screen and audio). Not Day1Hud.ENDING_FADE_SECONDS.
const CATCH_FADE_S: float = 1.0
## Height of the point used for the lit test, above the stalker origin (chest height).
const LIT_POINT_HEIGHT_M: float = 1.2
## Seconds between the first close of the note and the start of the chase.
const CHASE_START_DELAY_S: float = 2.0
## The Crew Room spans x 47 to 57. A player x outside that range counts as having left it.
const CREW_ROOM_MIN_X: float = 47.0
const CREW_ROOM_MAX_X: float = 57.0
## Corridor ranges along x in which the chase target z is clamped to the doorways.
const CORRIDOR_B_MIN_X: float = 27.0
const CORRIDOR_B_MAX_X: float = 47.0
const CORRIDOR_C_MIN_X: float = 57.0
const CORRIDOR_C_MAX_X: float = 82.0
## Largest |z| of the chase target inside a corridor. The doorways are 2.0 m wide (|z| < 1.0).
const DOORWAY_Z_LIMIT_M: float = 0.9
## The Player must stand more than this far beyond the door x before the door may close. The
## Player capsule radius is 0.4 m and the slab is 0.1 m thick, so at x 82.1 the Player stands in
## the doorway. With 0.5 the capsule edge is at x 82.1 or more, clear of the slab (x 81.95 to 82.05).
const DOOR_CLEARANCE_M: float = 0.5
```

**`is_lit`** delegates the cone to `InteractMath.is_targetable`, so range-first, normalized forward, the zero-direction case (enemy at the camera is lit), and the zero-forward case (reduces to the range test) are inherited and already tested.

```gdscript
## True iff the light is on, enemy_pos is within beam_range metres of cam_pos, and within
## beam_half_angle_deg degrees of cam_forward. Light off is never lit. No raycast, so walls do not
## block the light (accepted limitation). cam_forward is normalized by InteractMath.
static func is_lit(
	light_on: bool,
	cam_pos: Vector3,
	cam_forward: Vector3,
	enemy_pos: Vector3,
	beam_range: float,
	beam_half_angle_deg: float
) -> bool:
	if not light_on:
		return false
	return InteractMath.is_targetable(
		cam_pos, cam_forward, enemy_pos, beam_range, beam_half_angle_deg
	)
```

**`advance_lit_timer` and `should_relocate`.**

```gdscript
## Continuous-light timer. Unlit returns 0.0. Lit returns max(timer, 0) + max(delta, 0), so the
## result is never negative and a negative delta adds nothing.
static func advance_lit_timer(timer: float, delta: float, lit: bool) -> float:
	if not lit:
		return 0.0
	return maxf(timer, 0.0) + maxf(delta, 0.0)


## True iff the timer is above 0 and has reached the limit. A timer of 0 or less never relocates,
## whatever the limit, so an unlit stalker (timer 0) can never relocate because of light.
static func should_relocate(timer: float, limit: float) -> bool:
	if timer <= 0.0:
		return false
	return timer >= limit
```

**`step_toward`** moves on the horizontal plane and keeps the `y` of `pos`.

```gdscript
## One horizontal step of speed * delta metres from pos toward target. Keeps pos.y. Returns the
## target horizontal position (with pos.y) when the step reaches or passes it, so it never
## overshoots. Returns pos unchanged for speed <= 0, delta <= 0, or an already-reached target.
static func step_toward(pos: Vector3, target: Vector3, speed: float, delta: float) -> Vector3:
	if speed <= 0.0 or delta <= 0.0:
		return pos
	var flat: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	var remaining: float = flat.length()
	if remaining <= 0.0:
		return pos
	var step: float = speed * delta
	if step >= remaining:
		return Vector3(target.x, pos.y, target.z)
	return pos + flat / remaining * step
```

**`is_caught`.**

```gdscript
## True iff catch_radius >= 0 and the horizontal (x, z) distance is at most catch_radius.
## A negative radius never catches. Distance 0 with radius 0 is a catch (at most, not below).
static func is_caught(pos: Vector3, player_pos: Vector3, catch_radius: float) -> bool:
	if catch_radius < 0.0:
		return false
	var flat: Vector2 = Vector2(pos.x - player_pos.x, pos.z - player_pos.z)
	return flat.length() <= catch_radius
```

**`choose_relocation`** with private helpers. Candidates are world positions. The stalker passes the marker positions raised by `LIT_POINT_HEIGHT_M`, so the cone test uses the same height as the live lit test. Horizontal distance and x ignore `y`, so raising changes nothing for the distance and behind tests. It goes behind the player only: it never picks a candidate with an x at or above the camera x.

```gdscript
## Index of the candidate selected by roll among the eligible ones.
## Eligible: the candidate is behind the camera (candidate x less than cam_pos x), its horizontal
## distance from cam_pos is at least min_distance, AND it is outside the beam (is_lit with the light
## taken as on). Eligible candidates keep their array order. The chosen position is
## floor(clamp(roll, 0, 1) * count), limited to count - 1. A NaN roll counts as 0.
## Returns -1 for an empty array. When nothing is eligible it returns the index of the candidate
## with the smallest x (the farthest west), the lowest index on equal x.
## NOTE: with the shipped numbers (min_distance 15 m, beam_range 12 m) the beam check never
## rejects anything, because every candidate at least 15 m away is already beyond the reach. It is
## kept so a later change of either number stays safe. No property test depends on it rejecting.
static func choose_relocation(
	candidates: Array[Vector3],
	cam_pos: Vector3,
	cam_forward: Vector3,
	min_distance: float,
	beam_range: float,
	beam_half_angle_deg: float,
	roll: float
) -> int:
	if candidates.is_empty():
		return -1
	var eligible: Array[int] = []
	for i: int in candidates.size():
		if _is_eligible(
			candidates[i], cam_pos, cam_forward, min_distance, beam_range, beam_half_angle_deg
		):
			eligible.append(i)
	if eligible.is_empty():
		return _farthest_west(candidates)
	var r: float = 0.0 if is_nan(roll) else clampf(roll, 0.0, 1.0)
	var pick: int = mini(int(floorf(r * float(eligible.size()))), eligible.size() - 1)
	return eligible[pick]


## Behind the camera (west), far enough (horizontal), and outside the beam.
static func _is_eligible(
	candidate: Vector3,
	cam_pos: Vector3,
	cam_forward: Vector3,
	min_distance: float,
	beam_range: float,
	beam_half_angle_deg: float
) -> bool:
	if candidate.x >= cam_pos.x:
		return false
	var flat: Vector2 = Vector2(candidate.x - cam_pos.x, candidate.z - cam_pos.z)
	if flat.length() < min_distance:
		return false
	return not is_lit(true, cam_pos, cam_forward, candidate, beam_range, beam_half_angle_deg)


## Index of the smallest x. The caller guarantees a non-empty array. Strict "<" keeps the lowest index.
static func _farthest_west(candidates: Array[Vector3]) -> int:
	var best: int = 0
	for i: int in range(1, candidates.size()):
		if candidates[i].x < candidates[best].x:
			best = i
	return best
```

**`choose_first_spawn`** picks the marker for the first appearance. `preferred_index` is the index of the First_Spawn_Point (`Spawn_B1`) inside `markers`.

```gdscript
## Index of the marker for the first appearance, or -1 for an empty array.
## 1. The preferred marker, when its horizontal distance from the player is at least min_distance.
## 2. Otherwise the nearest marker west of the player (marker x less than player x) that is at
##    least min_distance away. Nearest means the greatest x. The lowest index wins a tie.
## 3. Otherwise the marker with the greatest horizontal distance from the player (lowest index on a tie).
static func choose_first_spawn(
	markers: Array[Vector3], preferred_index: int, player_pos: Vector3, min_distance: float
) -> int:
	if markers.is_empty():
		return -1
	if preferred_index >= 0 and preferred_index < markers.size():
		if _flat_distance(markers[preferred_index], player_pos) >= min_distance:
			return preferred_index
	var nearest_west: int = -1
	var farthest: int = 0
	for i: int in markers.size():
		var d: float = _flat_distance(markers[i], player_pos)
		if d > _flat_distance(markers[farthest], player_pos):
			farthest = i
		if markers[i].x < player_pos.x and d >= min_distance:
			if nearest_west == -1 or markers[i].x > markers[nearest_west].x:
				nearest_west = i
	return nearest_west if nearest_west != -1 else farthest


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
```

**`chase_target`** keeps the stalker on the doorways while it is inside a corridor.

```gdscript
## Point the stalker walks toward. While the stalker x is inside Corridor B (27 to 47) or Corridor C
## (57 to 82), both ends included, the target z is clamped to +/- DOORWAY_Z_LIMIT_M so the straight
## line uses the doorways. Elsewhere (Atrium, Crew Room, exit chamber, or a NaN x) the target is the
## player position unchanged. The x and y of the player are never changed.
static func chase_target(stalker_pos: Vector3, player_pos: Vector3) -> Vector3:
	var x: float = stalker_pos.x
	var in_b: bool = x >= CORRIDOR_B_MIN_X and x <= CORRIDOR_B_MAX_X
	var in_c: bool = x >= CORRIDOR_C_MIN_X and x <= CORRIDOR_C_MAX_X
	if not (in_b or in_c):
		return player_pos
	var z: float = clampf(player_pos.z, -DOORWAY_Z_LIMIT_M, DOORWAY_Z_LIMIT_M)
	return Vector3(player_pos.x, player_pos.y, z)
```

**Chase start and door rules.**

```gdscript
## True when the clue is found and the player x is outside the Crew Room (below 47 or above 57).
## x = 47 and x = 57 are still inside. Without the clue it is always false, so walking through the
## room before reading the note starts nothing.
static func has_left_crew_room(clue_found: bool, player_x: float) -> bool:
	if not clue_found:
		return false
	return player_x < CREW_ROOM_MIN_X or player_x > CREW_ROOM_MAX_X


## True when the chase should start now. first_close_elapsed is the seconds since the first close of
## the note, or a negative number (or NaN) when the note has not been closed yet.
## already_started wins over everything (latch). Leaving the room starts the chase at once.
static func should_start_chase(
	first_close_elapsed: float, left_crew_room: bool, already_started: bool
) -> bool:
	if already_started:
		return false
	if left_crew_room:
		return true
	if is_nan(first_close_elapsed) or first_close_elapsed < 0.0:
		return false
	return first_close_elapsed >= CHASE_START_DELAY_S


## True when the exit door may close: the clue is found, the player is clear on the chamber side
## (x strictly greater than door_x + DOOR_CLEARANCE_M, so the slab never drops through the capsule),
## the stalker has not caught the player, the door is aimed at, not already closed, and the ending
## has not started. At x just above 82.5 the player is still inside the 2.0 m prompt range of the
## slab. Lives here, not in GameStateLogic, because it takes the stalker's caught state and the
## file already holds the catch rules.
static func can_close_door(
	clue_found: bool,
	player_x: float,
	door_x: float,
	stalker_caught: bool,
	targetable: bool,
	door_closed: bool,
	ended: bool
) -> bool:
	if not clue_found or not targetable:
		return false
	if stalker_caught or door_closed or ended:
		return false
	return player_x > door_x + DOOR_CLEARANCE_M
```

**`next_state`** implements the table. Out-of-range ints return the input state.

```gdscript
## The only state transition function. CAUGHT and ENDED are absorbing. ENDING_STARTED (sent only by
## the door close) moves every other state to ENDED. Pairs not in the table return the input state,
## so a catch while DORMANT or RELOCATING and a second chase trigger are ignored.
static func next_state(state: int, event: int) -> int:
	if state < State.DORMANT or state > State.ENDED:
		return state
	if state == State.CAUGHT or state == State.ENDED:
		return state
	if event == Event.ENDING_STARTED:
		return State.ENDED
	if state == State.DORMANT and event == Event.CHASE_TRIGGERED:
		return State.CHASING
	if state == State.CHASING and event == Event.LIT_LIMIT_REACHED:
		return State.RELOCATING
	if state == State.CHASING and event == Event.CAUGHT_PLAYER:
		return State.CAUGHT
	if state == State.RELOCATING and event == Event.REAPPEAR_ELAPSED:
		return State.CHASING
	return state
```

**Edge cases and how each function handles them:**

| Case | Function | Result |
| --- | --- | --- |
| Light off | `is_lit` | false for every position and direction |
| Enemy at the camera position, light on | `is_lit` | true (zero direction, angle 0, distance 0) |
| Zero forward, light on | `is_lit` | range test only |
| Exactly on the range or angle boundary | `is_lit` | true (both comparisons are "at most") |
| Negative delta, negative timer | `advance_lit_timer` | treated as 0, result never negative |
| Timer 0 or less | `should_relocate` | false for every limit |
| Timer equal to the limit | `should_relocate` | true |
| Zero speed, zero or negative delta | `step_toward` | `pos` unchanged |
| Enemy already on the target (horizontally) | `step_toward` | `pos` unchanged |
| Step longer than the remaining distance | `step_toward` | target x and z, `pos.y` |
| Negative radius | `is_caught` | false |
| Distance exactly the radius, radius 0 and distance 0 | `is_caught` | true |
| Empty candidates | `choose_relocation` | -1 |
| No eligible candidate, array not empty | `choose_relocation` | index of the smallest x (lowest index on equal x) |
| Candidate x equal to the player x | `choose_relocation` | not eligible (behind means strictly less) |
| Candidate exactly 15 m away | `choose_relocation` | eligible (the distance test is "at least") |
| Roll below 0, above 1, NaN | `choose_relocation` | clamped to 0, to 1, to 0 |
| Roll exactly 1.0 | `choose_relocation` | last eligible (the `mini` limit) |
| Empty markers | `choose_first_spawn` | -1 |
| `preferred_index` out of range, or the preferred marker closer than 15 m | `choose_first_spawn` | nearest west marker at least 15 m away, else the farthest marker |
| Stalker x exactly 27, 47, 57, or 82 | `chase_target` | clamped (ends included) |
| Stalker x between 47 and 57, below 27, above 82, or NaN | `chase_target` | player position unchanged |
| Player z between -0.9 and 0.9 inside a corridor range | `chase_target` | unchanged |
| Clue not found | `has_left_crew_room` | false for every x |
| Player x exactly 47 or 57 | `has_left_crew_room` | false (inside) |
| Elapsed exactly 2.0 | `should_start_chase` | true |
| Elapsed negative or NaN, no leave | `should_start_chase` | false |
| `already_started` true | `should_start_chase` | false for every input |
| Player x below or equal to `door_x + DOOR_CLEARANCE_M` (82.5), including the doorway at x 82.1 | `can_close_door` | false (strictly greater) |
| Unknown state or event integer | `next_state` | input state |

Every function is under 30 lines.

### `Stalker` node: `game/lost_souls/enemy/stalker.gd`

`class_name Stalker extends Node3D`. Thin: it holds the state, two countdowns, and cached references, and every decision comes from `StalkerLogic`. It connects to no `GameState` signal.

```gdscript
class_name Stalker
extends Node3D
## Day 1 stalker. Thin controller: owns the state, the lit timer, and the reappear countdown, and
## delegates every rule to StalkerLogic. Has no collision and no light. Moves the existing
## StalkerPlaceholder so the audio emitter follows. Calls AudioManager.set_stalker_speed only when
## the state changes. Day1Scene starts the chase through start_chase().

## Emitted once when the player is caught.
signal caught
## Emitted when the stalker reappears after a relocation.
signal relocated(spawn_position: Vector3)

const GROUP_SPAWN: StringName = &"stalker_spawn"
const GROUP_FIRST_SPAWN: StringName = &"stalker_first_spawn"
## Where the dormant stalker is parked: hidden and far below the level.
const PARK_POSITION: Vector3 = Vector3(0.0, -100.0, 0.0)

var _state: int = StalkerLogic.State.DORMANT
var _chase_started: bool = false
var _warned_no_spawns: bool = false
var _lit_timer: float = 0.0
var _reappear_left: float = 0.0
var _beam_range: float = StalkerLogic.BEAM_RANGE_M
var _beam_half_angle_deg: float = StalkerLogic.BEAM_HALF_ANGLE_DEG
var _spawns: Array[Vector3] = []
var _first_index: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Cached references to nodes that belong to the Day 1 scene. They are freed with it, so every use
# goes through _alive(), which takes an untyped parameter because a freed instance cannot be passed
# to a typed Object parameter.
var _player: Node3D
var _camera: Camera3D
var _flash_light: SpotLight3D
var _placeholder: Node3D


func _ready() -> void:
	_rng.randomize()
	visible = false
	global_position = PARK_POSITION


func _process(delta: float) -> void:
	tick(delta)
```

Public interface (every function under 40 lines, most under 15):

```gdscript
## Wire the references once, after the Player is in the tree (Flashlight._ready has already set
## the light's range and angle). A null light or placeholder is allowed.
func bind(
	player: Node3D, camera: Camera3D, flash_light: SpotLight3D, placeholder: Node3D
) -> void:
	_player = player
	_camera = camera
	_flash_light = flash_light
	_placeholder = placeholder
	if flash_light != null:
		_beam_range = flash_light.spot_range
		_beam_half_angle_deg = flash_light.spot_angle  # SpotLight3D.spot_angle is the half-angle


## Called by Day1Scene once, when StalkerLogic.should_start_chase says so. Latched: a second call
## does nothing. With no markers it warns once and stays DORMANT.
func start_chase() -> void:
	if _chase_started or not _alive(_player):
		return
	_read_spawn_markers()
	if _spawns.is_empty():
		_warn_no_spawns()
		return
	var index: int = StalkerLogic.choose_first_spawn(
		_spawns, _first_index, _player.global_position, StalkerLogic.SPAWN_MIN_DISTANCE_M
	)
	_chase_started = true
	_appear_at(_spawns[index])
	_apply_event(StalkerLogic.Event.CHASE_TRIGGERED)


## Called by Day1Scene when the door closes. Absorbing: the stalker hides and never emits caught.
func end_chase() -> void:
	_apply_event(StalkerLogic.Event.ENDING_STARTED)


## Catch test. _tick_chasing ends with it, and Day1Scene calls it first on a door press, so a
## catch in the same frame beats the door. Does nothing unless the state is CHASING.
func check_catch() -> void:
	if _state != StalkerLogic.State.CHASING or not _alive(_player):
		return
	if StalkerLogic.is_caught(
		global_position, _player.global_position, StalkerLogic.CATCH_RADIUS_M
	):
		_apply_event(StalkerLogic.Event.CAUGHT_PLAYER)


## One simulation step. _process calls it, and tests call it with a chosen delta after turning
## set_process(false) off the real-time call.
func tick(delta: float) -> void:
	match _state:
		StalkerLogic.State.CHASING:
			_tick_chasing(delta)
		StalkerLogic.State.RELOCATING:
			_tick_relocating(delta)


func get_state() -> int:
	return _state


func is_chase_started() -> bool:
	return _chase_started


func get_lit_timer() -> float:
	return _lit_timer


## Test seam: a fixed seed makes the relocation choice repeatable.
func seed_rng(value: int) -> void:
	_rng.seed = value
```

Marker reading and chase start helpers:

```gdscript
## Reads the marker group once into plain positions and finds the first-spawn index. Called only at
## chase start.
func _read_spawn_markers() -> void:
	_spawns.clear()
	_first_index = -1
	for node: Node in get_tree().get_nodes_in_group(GROUP_SPAWN):
		var marker: Node3D = node as Node3D
		if marker == null:
			continue
		if marker.is_in_group(GROUP_FIRST_SPAWN):
			_first_index = _spawns.size()
		_spawns.append(marker.global_position)


func _warn_no_spawns() -> void:
	if _warned_no_spawns:
		return
	_warned_no_spawns = true
	push_warning("Stalker: no markers in group 'stalker_spawn', the chase will not start")
```

Chasing and relocating:

```gdscript
func _tick_chasing(delta: float) -> void:
	if not _refs_alive():
		return
	var lit: bool = _is_lit_now()
	_lit_timer = StalkerLogic.advance_lit_timer(_lit_timer, delta, lit)
	if StalkerLogic.should_relocate(_lit_timer, StalkerLogic.LIT_LIMIT_S):
		_apply_event(StalkerLogic.Event.LIT_LIMIT_REACHED)
		return
	var player_pos: Vector3 = _player.global_position
	var target: Vector3 = StalkerLogic.chase_target(global_position, player_pos)
	global_position = StalkerLogic.step_toward(
		global_position, target, StalkerLogic.CHASE_SPEED, delta
	)
	_face(player_pos)
	_follow_placeholder()
	check_catch()


## Counts the hidden time down with delta. When it has elapsed, picks a spawn behind the player.
## -1 means hold and retry next frame (the stalker stays hidden and silent).
func _tick_relocating(delta: float) -> void:
	_reappear_left = maxf(_reappear_left - maxf(delta, 0.0), 0.0)
	if _reappear_left > 0.0:
		return
	var index: int = _pick_index(_spawns)
	if index == -1:
		return
	var spot: Vector3 = _spawns[index]
	_appear_at(spot)
	_apply_event(StalkerLogic.Event.REAPPEAR_ELAPSED)
	relocated.emit(spot)
```

Helpers (none calls `get_node`):

```gdscript
## Lit test for this frame. A missing light or camera means never lit (Requirement 2.8).
func _is_lit_now() -> bool:
	if not _alive(_flash_light) or not _alive(_camera):
		return false
	var lit_point: Vector3 = global_position + Vector3(0.0, StalkerLogic.LIT_POINT_HEIGHT_M, 0.0)
	return StalkerLogic.is_lit(
		_flash_light.visible,
		_camera.global_position,
		_camera_forward(),
		lit_point,
		_beam_range,
		_beam_half_angle_deg
	)


## Index into pool chosen by StalkerLogic (behind the player, with the farthest-west fallback),
## or -1 for an empty pool or when the camera is gone.
func _pick_index(pool: Array[Vector3]) -> int:
	if pool.is_empty() or not _alive(_camera):
		return -1
	var lifted: Array[Vector3] = []
	for spot: Vector3 in pool:
		lifted.append(spot + Vector3(0.0, StalkerLogic.LIT_POINT_HEIGHT_M, 0.0))
	return StalkerLogic.choose_relocation(
		lifted,
		_camera.global_position,
		_camera_forward(),
		StalkerLogic.SPAWN_MIN_DISTANCE_M,
		_beam_range,
		_beam_half_angle_deg,
		_rng.randf()
	)


func _camera_forward() -> Vector3:
	return -_camera.global_transform.basis.z


## Puts the node and the audio placeholder at the spawn BEFORE the state change sets the speed.
func _appear_at(spot: Vector3) -> void:
	global_position = spot
	_follow_placeholder()
	if _alive(_player):
		_face(_player.global_position)


func _follow_placeholder() -> void:
	if _alive(_placeholder):
		_placeholder.global_position = global_position


## Turn toward the target on the horizontal plane. look_at needs a distinct point.
func _face(target: Vector3) -> void:
	var flat: Vector3 = Vector3(target.x, global_position.y, target.z)
	if flat.distance_to(global_position) > 0.05:
		look_at(flat, Vector3.UP)


## Untyped parameter: a freed instance cannot be passed to a typed Object parameter.
func _alive(node: Variant) -> bool:
	return is_instance_valid(node)


func _refs_alive() -> bool:
	return _alive(_player) and _alive(_camera)
```

State application. This is the only place the state is assigned:

```gdscript
func _apply_event(event: int) -> void:
	var previous: int = _state
	var next: int = StalkerLogic.next_state(previous, event)
	if next == previous:
		return
	_state = next
	_lit_timer = 0.0
	visible = next == StalkerLogic.State.CHASING or next == StalkerLogic.State.CAUGHT
	if next == StalkerLogic.State.RELOCATING:
		_reappear_left = StalkerLogic.REAPPEAR_DELAY_S
	_update_audio(previous, next)
	if next == StalkerLogic.State.CAUGHT:
		caught.emit()


## Only state changes that involve CHASING touch the speed. DORMANT to ENDED calls nothing, so an
## Atrium demo in progress is never cancelled, and nothing calls it per frame.
func _update_audio(previous: int, next: int) -> void:
	if next == StalkerLogic.State.CHASING:
		AudioManager.set_stalker_speed(StalkerLogic.CHASE_SPEED)
	elif previous == StalkerLogic.State.CHASING:
		AudioManager.set_stalker_speed(0.0)
```

Notes:

- `caught` is emitted after the audio call, so `AudioManager` already has speed 0 when `Day1Scene` starts its fade.
- `_lit_timer` is zeroed on every state change, which covers "hold at 0 in `RELOCATING` and `DORMANT`" (Requirement 3.12) and a fresh timer on every reappearance.
- `_refs_alive()` guards the chasing step. If the player or the camera is gone, the stalker stays where it is.
- `tick` has no branch for `DORMANT`, `CAUGHT`, and `ENDED`, so there is no movement, light check, or catch check there (Requirement 10.7). `check_catch` has a state guard for the same reason.
- The `Stalker` has no `_exit_tree` hook: it holds no connection to an autoload, so a freed instance leaves nothing behind.
- The real-time `_process(delta)` and a test's `tick(delta)` call the same code. Smoke tests call `set_process(false)` on the stalker so that only their steps advance it.
- **Retry when nothing is eligible** (decision): `choose_relocation` returns -1 only for an empty pool, so with the five shipped markers the retry path happens only when the camera is gone. When the player is west of x 44 the farthest-west fallback returns `Spawn_B1`, which may be closer than 15 m and may be in view. That case is outside the intended run, because the chase starts only after the player has reached the Crew Room.

### Stalker scene: `game/lost_souls/enemy/stalker.tscn`

Root `Stalker` (`Node3D`, script `stalker.gd`, `visible = false`, `position = (0, -100, 0)`). One child `Body` (`Node3D`) holds six primitive meshes. All meshes share one `ShaderMaterial` sub-resource.

| Node | Mesh | Size (m) | Position (x, y, z) | Subdivision |
| --- | --- | --- | --- | --- |
| `Torso` | `BoxMesh` | 0.50 x 0.90 x 0.30 | (0, 1.55, 0) | width 2, height 4, depth 2 |
| `Head` | `SphereMesh` | radius 0.20, height 0.40 | (0, 2.25, 0) | radial segments 8, rings 4 |
| `LegL` | `BoxMesh` | 0.16 x 1.10 x 0.16 | (-0.13, 0.55, 0) | width 1, height 4, depth 1 |
| `LegR` | `BoxMesh` | 0.16 x 1.10 x 0.16 | (0.13, 0.55, 0) | width 1, height 4, depth 1 |
| `ArmL` | `BoxMesh` | 0.10 x 1.20 x 0.10 | (-0.35, 1.40, 0) | width 1, height 4, depth 1 |
| `ArmR` | `BoxMesh` | 0.10 x 1.20 x 0.10 | (0.35, 1.40, 0) | width 1, height 4, depth 1 |

- **Height.** Feet at y = 0, top of the head at y = 2.45, so the total is 2.45 m (inside 2.2 to 2.8 m), taller than the camera. The arms hang from the shoulder line (y = 2.0) down to y = 0.8, longer than a human arm, for the "wrong" silhouette.
- **Material.** One `ShaderMaterial` with `shader = res://addons/ps1_resurrect/shaders/ps1_surface.gdshader`, `albedo_texture = res://lost_souls/level/gray_box_albedo.png` (both already in the project), `albedo_color = Color(0.1, 0.11, 0.14, 1)`, `uv_scale = Vector2(1, 1)`, `uv_offset = Vector2(0, 0)`, `use_vertex_color = false`, `alpha_cutout = false`. The level's own materials are inline sub-resources of `day1_level.tscn` and cannot be referenced from another scene, so the stalker declares its own `ShaderMaterial` on the same shader and texture. No new texture, no `.glb`.
- **Fog.** The `ps1_surface` shader reads the `ps1_fog_*` globals, so the silhouette dissolves from 2 m to 15 m like the level.
- **Shadows.** Every mesh has `cast_shadow = 0` (off). The scene has no `Light3D`, no `CollisionObject3D`, no `Area3D`, and no body. Six `MeshInstance3D` nodes is below the limit of 12.
- **Subdivision.** The subdivided boxes and the 8-segment sphere give enough vertices for snapping and affine warping to read. The final look is an eye check.

### Day 1 scene hooks: `game/lost_souls/level/day1_scene.gd`

Minimal additions. Existing bodies of `_handle_interact_press`, `_run_ending` (except one hook call), `_capture_mouse`, and `_bind_audio` are unchanged. `_update_interact` and `_on_exit_zone_body_entered` change as shown below.

```gdscript
const STALKER_SCENE: PackedScene = preload("res://lost_souls/enemy/stalker.tscn")

## Emitted when the catch fade has finished and a restart is wanted. Tests observe it.
signal restart_requested

## True in the game. A test sets it to false so reload_current_scene() is not called under gdUnit4.
var auto_restart: bool = true

var _stalker: Stalker
var _door: ExitDoor
var _caught: bool = false
var _chase_started: bool = false
## Seconds since the first close of the note. Negative while the note has not been closed yet.
var _first_close_elapsed: float = -1.0

## Door timeline, all in seconds counted with delta (no SceneTreeTimer, no real-time clock).
## The slab tween length is read from ExitDoor so there is one value.
const DOOR_CLOSE_S: float = ExitDoor.CLOSE_SECONDS  # 0.4, slab lands, close sound
const DOOR_BANG_DELAY_S: float = 1.2  # after landing, so the bang plays at 1.6
const DOOR_ENDING_DELAY_S: float = 2.0  # after the press, the Ending starts

var _door_closed: bool = false
## Seconds since the press. Negative while the door has not been closed.
var _door_clock: float = -1.0
var _door_close_played: bool = false
var _door_bang_played: bool = false
# Untyped on purpose: the scene can free them, and a typed var would reject the freed instance.
var _close_emitter: Variant = null
var _bang_emitter: Variant = null
```

In `_resolve_nodes`, two new lines after `_bind_ending(exit_zone)`:

```gdscript
	_bind_stalker(root, level, player)
	_door = get_tree().get_first_node_in_group("exit_door") as ExitDoor
	if _door != null:
		_close_emitter = _door.get_node_or_null("CloseEmitter")
		_bang_emitter = _door.get_node_or_null("BangEmitter")
```

In `_process`, the existing early return for `_ended` stays, so Enter restarts only after the Ending, never during the door wait. The door clock and the chase-start countdown run before the interact update (the unused parameter `_delta` is renamed `delta`):

```gdscript
func _process(delta: float) -> void:
	if _ended:
		if Input.is_action_just_pressed("ui_accept"):
			get_tree().reload_current_scene()
		return
	advance_door_sequence(delta)
	advance_chase_start(delta)
	_update_interact()
```

Chase start (public methods double as test seams):

```gdscript
## The note was closed. Only the first close counts: a reopen and close leaves the counter alone.
func notify_note_closed() -> void:
	if _first_close_elapsed < 0.0:
		_first_close_elapsed = 0.0


## Per-frame, delta-driven. Counts the 2.0 s, then asks StalkerLogic whether the chase starts.
## Stops once the chase has started, the ending has fired, or a catch is latched.
func advance_chase_start(delta: float) -> void:
	if _chase_started or _ended or _caught or _door_closed:
		return
	if not is_instance_valid(_stalker) or _player == null:
		return
	if _first_close_elapsed >= 0.0:
		_first_close_elapsed += maxf(delta, 0.0)
	var left: bool = StalkerLogic.has_left_crew_room(GameState.clue_found, _player.global_position.x)
	if StalkerLogic.should_start_chase(_first_close_elapsed, left, _chase_started):
		_chase_started = true
		_stalker.start_chase()
```

The interact update. The clue prompt and press handling are unchanged. The door prompt and press come first:

```gdscript
func _update_interact() -> void:
	if _ended or _caught or _door_closed or not _interact_ready():
		return
	var targetable: bool = _is_clue_targetable()
	var open: bool = _hud.is_clue_open()
	var door_aimed: bool = _is_door_targetable()
	_update_prompt(targetable, open, _door_allows_close(door_aimed))
	if Input.is_action_just_pressed("interact"):
		if _try_close_door(door_aimed):
			return
		_handle_interact_press(targetable, open)
		if open and not _hud.is_clue_open():
			notify_note_closed()


## The door prompt wins while the door can be closed. Otherwise the existing clue prompt rule.
func _update_prompt(clue_targetable: bool, open: bool, door_ok: bool) -> void:
	if door_ok:
		_hud.show_prompt(true, Day1Hud.PROMPT_DOOR_TEXT)
	else:
		var show_read: bool = clue_targetable and not open and not GameState.clue_found
		_hud.show_prompt(show_read, Day1Hud.PROMPT_READ_TEXT)


## Same 35 degree cone as the clue but with DOOR_RANGE_M (4.0 m, the clue keeps 2.0 m), against the slab centre.
func _is_door_targetable() -> bool:
	if not is_instance_valid(_door):
		return false
	var cam_pos: Vector3 = _camera.global_position
	var cam_forward: Vector3 = -_camera.global_transform.basis.z
	return InteractMath.is_targetable(
		cam_pos, cam_forward, _door.interact_point(), DOOR_RANGE_M, 35.0
	)


func _door_allows_close(targetable: bool) -> bool:
	if not is_instance_valid(_door) or _player == null:
		return false
	return StalkerLogic.can_close_door(
		GameState.clue_found,
		_player.global_position.x,
		_door.global_position.x,
		_stalker_caught(),
		targetable,
		_door.is_closed(),
		_ended
	)


func _stalker_caught() -> bool:
	if _caught:
		return true
	return is_instance_valid(_stalker) and _stalker.get_state() == StalkerLogic.State.CAUGHT
```

The door close. The catch is evaluated first, then the door:

```gdscript
## Test seam and the single close path: every rule of can_close_door, with the aim taken as true.
func close_exit_door() -> bool:
	return _try_close_door(true)


## Catch first (Requirement 15.10), then the door. Returns true when the door was closed and the
## door timeline started (the Ending comes 2.0 s later). A catch found by check_catch() latches
## _caught through the caught signal.
func _try_close_door(targetable: bool) -> bool:
	if is_instance_valid(_stalker):
		_stalker.check_catch()
	if not _door_allows_close(targetable):
		return false
	_door_closed = true  # latch first: nothing below can start a second close
	_door_clock = 0.0
	_door.close()
	_end_stalker()
	_hud.show_prompt(false)
	_hud.hide_clue()
	_player.process_mode = Node.PROCESS_MODE_DISABLED  # same as _run_ending does at the Ending
	return true


## Advances the door clock with delta and fires each step once, in order: close sound at
## DOOR_CLOSE_S, bang sound at DOOR_CLOSE_S + DOOR_BANG_DELAY_S, then the unchanged _run_ending at
## DOOR_ENDING_DELAY_S. Public so that _process and the tests use the same path. Does nothing
## before the press or after the Ending. A freed emitter is skipped by AudioManager.
func advance_door_sequence(delta: float) -> void:
	if not _door_closed or _ended:
		return
	_door_clock += maxf(delta, 0.0)
	if not _door_close_played and _door_clock >= DOOR_CLOSE_S:
		_door_close_played = true
		AudioManager.play_door_close(_close_emitter)
	if not _door_bang_played and _door_clock >= DOOR_CLOSE_S + DOOR_BANG_DELAY_S:
		_door_bang_played = true
		AudioManager.play_door_bang(_bang_emitter)
	if _door_clock >= DOOR_ENDING_DELAY_S:
		_run_ending()
```

`_resolve_nodes` caches the two emitters once, after it finds the door, as untyped `Variant` fields (`var _close_emitter: Variant` and `var _bang_emitter: Variant`, set with `get_node_or_null("CloseEmitter")` and `get_node_or_null("BangEmitter")`), so `advance_door_sequence` calls no `get_node`. A freed or null field is passed through unchanged, which is why the `AudioManager` parameters are `Variant`.

Floating-point note: the clock adds `delta` steps, so a test that needs a threshold hit exactly uses a step that divides it (0.05) and asserts "just before" at 1.95 s and "just after" at 2.0 s plus a small margin, never an equality on a float sum.

The ExitZone handler only shows a nudge:

```gdscript
## Only the Player counts. The exit zone no longer ends the game. It shows "Close the door." once
## the clue is found and the old hint before that.
func _on_exit_zone_body_entered(body: Node3D) -> void:
	if _ended or _caught or _door_closed or body != _player:
		return
	if GameStateLogic.can_end(GameState.clue_found, true):
		_hud.show_exit_nudge(Day1Hud.DOOR_NUDGE_TEXT)
	else:
		_hud.show_exit_nudge()
```

The nudge shows each time the Player enters the exit chamber, which is the volume of the ExitZone (x 82 to 90). Before the clue is found it shows "I should find out what happened first." After the clue is found it shows "Close the door." It is never shown after the ending or a catch.

Stalker binding, catch, restart, and ending hooks:

```gdscript
## Create the stalker under content_root(), bind it, and listen for a catch. Runs inside
## _resolve_nodes, so it is in place before _bind_audio. Needs _camera from _bind_interact.
func _bind_stalker(root: Node, level: Node3D, player: Player) -> void:
	_stalker = STALKER_SCENE.instantiate() as Stalker
	root.add_child(_stalker)
	var placeholder: Node3D = level.get_node_or_null("StalkerPlaceholder") as Node3D
	var light: SpotLight3D = player.get_node_or_null("PitchPivot/Flashlight_Light") as SpotLight3D
	_stalker.bind(player, _camera, light, placeholder)
	_stalker.caught.connect(_on_stalker_caught)


## Idempotent catch. Ignored when the ending has fired or a catch is already latched.
func _on_stalker_caught() -> void:
	if _ended or _caught or _door_closed:
		return
	_caught = true
	_hud.show_prompt(false)
	_hud.hide_clue()
	_hud.show_catch(StalkerLogic.CATCH_FADE_S)
	AudioManager.begin_ending_fade(StalkerLogic.CATCH_FADE_S)
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_release_mouse()
	_schedule_restart()


## The tween belongs to this node, so it is killed when the scene is freed and a freed scene never
## restarts. The callback is the only place that reloads.
func _schedule_restart() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(StalkerLogic.CATCH_FADE_S)
	tween.tween_callback(_request_restart)


func _request_restart() -> void:
	restart_requested.emit()
	if auto_restart and is_inside_tree():
		get_tree().reload_current_scene()


## Hook called from _try_close_door at the press. A freed or missing stalker is skipped.
func _end_stalker() -> void:
	if is_instance_valid(_stalker):
		_stalker.end_chase()


func is_caught() -> bool:
	return _caught
```

Guard edits (one condition each, existing logic otherwise untouched):

- `_run_ending`: NO edit. The stalker now ends at the press inside `_try_close_door`, and `_run_ending` is called only from `advance_door_sequence`, which runs only after a press that `_try_close_door` accepted (it refuses once `_caught` is latched, through `_stalker_caught()`), so an ending after a catch cannot start.
- `_on_exit_zone_body_entered`: no longer calls `_run_ending`. See above.
- `_update_interact`: `if _ended or _caught or _door_closed or not _interact_ready():`. The prompt, the clue, and the door do not come back over the fade or during the door wait, and a closed door cannot be closed again.
- `_input`: `if _ended or _caught or _door_closed:`. Mouse-look, click-to-capture, and quirk keys stop during the fade and during the door wait (the Player is disabled), so a click cannot re-capture the mouse. `_run_ending` still releases the mouse at 2.0 s.
- `_on_stalker_caught`: also returns on `_door_closed`, a second guard behind the `ENDED` stalker.
- `_on_exit_zone_body_entered`: also returns on `_door_closed`, so no nudge appears over the door wait.

Behaviour table for the ordering cases:

| Case | Result |
| --- | --- |
| Catch, then the interact press at the door during the fade | `_update_interact` returns on `_caught`, and `close_exit_door()` returns false (`stalker_caught`). `_ended` stays false |
| Door closed, then the stalker would catch | the stalker is `ENDED` and never emits. `_on_stalker_caught` also returns on `_ended` |
| Interact press with the stalker within 1.2 m | `check_catch()` emits `caught` first, `_caught` latches, and `can_close_door` refuses. The catch wins |
| Door press while the stalker is `RELOCATING` | the door closes and the stalker ends. No catch is possible |
| Enter during the 2.0 s door wait | ignored: `_process` reads Enter only when `_ended`, which is set at 2.0 s |
| Scene restarted or freed during the door wait | the clock is a plain field, nothing is scheduled, so no restart request, no audio call, and no stale timer remain. The ExitDoor tween dies with the door |
| Door sound files missing | `play_door_close` and `play_door_bang` return on a null stream with one warning per slot, and the clock still fires `_run_ending` at 2.0 s |
| Second `caught` signal | returns on `_caught`, so no second fade, tween, or restart |
| Scene freed during the fade | the tween dies with the node, `_request_restart` never runs |
| Enter key after a catch | `_process` only handles Enter when `_ended`, so a catch does not read Enter. The automatic restart does the work |
| Enter key after the ending | unchanged: `reload_current_scene()` |

The existing Enter restart still calls `get_tree().reload_current_scene()` after the ending. The catch uses the same call.

### Exit door: `game/lost_souls/level/exit_door.gd` and the `ExitDoor` node

```gdscript
class_name ExitDoor
extends Node3D
## Day 1 exit door. Starts open (the slab is raised out of sight above the ceiling). close() marks
## it closed at once, drops the slab over 0.4 s, and emits closed when the slab lands. A closed
## door stays closed. No collision on purpose: the stalker has none, the player is already on the
## chamber side, and the ending disables the player, so a collider could only block the run.

## Emitted when the slab has landed. For the visual and for observers only: the door sounds are
## driven by the Day1Scene door clock, because a tween runs on engine time and a test driving
## delta by hand would never see this signal.
signal closed

const OPEN_LIFT_M: float = 2.5  # was 3.1 before Requirement 17: the bottom edge now hangs in view
const CLOSED_Y: float = 1.5
const CLOSE_SECONDS: float = 0.4

var _closed: bool = false
var _tween: Tween

@onready var _slab: MeshInstance3D = $Slab


func _ready() -> void:
	_slab.position = Vector3(0.0, CLOSED_Y + OPEN_LIFT_M, 0.0)


## Idempotent and one-way: a second call does nothing.
func close() -> void:
	if _closed:
		return
	_closed = true
	_tween = create_tween()
	_tween.tween_property(_slab, "position:y", CLOSED_Y, CLOSE_SECONDS).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN)
	_tween.tween_callback(closed.emit)


func is_closed() -> bool:
	return _closed


## World point used for the interact cone: the centre of the closed slab.
func interact_point() -> Vector3:
	return global_position + Vector3(0.0, CLOSED_Y, 0.0)
```

- **Placement.** The corridor ends at x = 82 with 0.2 m pillars at z of ±1.1 (x 82.1) and a doorway opening of |z| below 1.0. The chamber's west wall (x 81.9) continues to z of ±3. The node sits at (82.0, 0, 0). The slab is 0.1 x 3.0 x 2.2 m, centred 1.5 m above the origin when closed, so it fills the opening (z ±1.0) and ends inside the pillars (z ±1.1), and it reaches the ceiling (y 3.0). The requested width of ±1.4 would reach the outer wall faces, so the slab stops at ±1.1.
- **Open pose.** The slab sits 2.5 m higher (Requirement 17.1; it was 3.1 m, which hid it in the ceiling). Its centre is at y 4.0 and its bottom edge at y 2.5, so 0.5 m of it (y 2.5 to 3.0) hangs below the ceiling underside. See [Door visuals](#door-visuals-requirement-17). The opening is free, and the open door has no collider, so nothing blocks the run.
- **Closing animation.** A tween over 0.4 s with a quadratic ease-in, so the slab accelerates and lands hard. `is_closed()` is true from the first call, so every guard sees the lock at once. A tween belongs to the node, so a freed door leaves nothing behind.
- **Material.** The `Slab` uses the level's existing `ShaderMaterial_wall` sub-resource (the `ps1_surface` shader), so the door reads as part of the ship. No new texture or addon.
- **Reach.** `interact_point()` is the slab centre at 1.5 m height. With `DOOR_RANGE_M` of 4.0 m (the clue keeps 2.0 m), the player can press `interact` from about 4 m away (x at most about 86), which covers where the player lands after running through the door, so no step back is needed. Together with the clearance, the usable window is x just above 82.5 to about 86. The prompt appears only in that range. This reach is a tuning item for the user's playtest.
- **Emitters.** `CloseEmitter` is at local (0, 1.5, 0), world (82, 1.5, 0), at the slab on the chamber side, `volume_db` 0. `BangEmitter` is at local (-0.5, 1.5, 0), world (81.5, 1.5, 0), on the corridor side where the stalker is, `volume_db` +6. Both are `AudioStreamPlayer3D` with `unit_size` 6.0, `max_distance` 40.0, bus `SFX`, no script, no stream assigned, and no group, like the footstep emitter. `AudioManager` assigns the stream when it plays.
- **Clearance.** The slab spans x 81.95 to 82.05. The Player must be at x greater than 82.5 to close it (`DOOR_CLEARANCE_M`), so the capsule (radius 0.4) edge is at x 82.1 or more and the slab never drops through the Player. At x just above 82.5 the Player is within the 4.0 m `DOOR_RANGE_M` prompt range.
- **Wiring.** `Day1Scene` finds the node through the group `exit_door`, calls `close()` only through `_try_close_door`, and caches the two emitters. It does not connect to `closed`.

### Door visuals (Requirement 17)

**Why.** The playtest said "the exit door doesn't read as a door". With the old 3.1 m lift the open slab sat inside the ceiling, so the doorway looked like a bare gap between two 0.2 m pillars. This section changes only what the door looks like. It adds no rule, no signal, and no collision, and it leaves the 4.0 m range, the x > 82.5 clearance, the 0.4 s close, the Door_Timeline, and the sounds as they are. The only script change is the constant `OPEN_LIFT_M` (3.1 to 2.5) in `exit_door.gd`.

**Numbers that follow from the 2.5 m lift.** All values are in metres and come from the shipped scene.

| Quantity | Value | Source |
| --- | --- | --- |
| Slab mesh | 0.3 x 3.0 x 2.2 (`BoxMesh_exit_door`) | existing, unchanged (the older 0.1 m figures in Requirement 15.1 and in the clearance bullet above are out of date; this spec does not change the mesh) |
| Slab local y, closed | 1.5 (spans y 0.0 to 3.0) | `CLOSED_Y`, unchanged |
| Slab local y, open | 4.0 (spans y 2.5 to 5.5) | `CLOSED_Y + OPEN_LIFT_M` = 1.5 + 2.5 |
| Corridor ceiling | boxes centred y 3.1, 0.2 thick, so the underside is y 3.0 and the top is y 3.2 | existing `CeilingMesh` nodes |
| Hanging part of the open slab | y 2.5 to 3.0, 0.5 m | 3.0 - 2.5 |
| Slab above the ceiling | y 3.2 to 5.5, hidden from inside (nobody looks from above) | geometry |
| Clearance above the Player | 2.5 - 1.8 = 0.7 above the capsule top, 2.5 - 1.6 = 0.9 above the eye | Requirement 17.2 |
| Slab footprint | x 81.85 to 82.15, z -1.1 to 1.1 | node at x 82.0, mesh 0.3 x 2.2 |

**No clipping.** The open slab's body (y above 3.0) is inside the ceiling boxes (Corridor_C ceiling ends at x 82.2, the chamber ceiling starts at x 81.8, so the slab's 0.3 m thickness is covered across the seam). Where the slab hangs below the ceiling (y 2.5 to 3.0) it fills the 2.0 m opening, its ends (|z| 1.0 to 1.1) sit inside the chamber's west wall panels (x 81.8 to 82.0, |z| 1.0 to 3.0) and the corridor pillars (x 82.0 to 82.2, |z| 1.0 to 1.2), and neither of its faces comes out of a wall. The test of Requirement 17.13 checks the slab's world AABB against x 81.8 to 82.2 and |z| at most 1.1 plus a 0.001 tolerance.

**Node tree additions** (all under `ExitDoor`, local coordinates, no `CollisionObject3D`, no `CollisionShape3D`):

```
ExitDoor (82, 0, 0)
├─ Slab (0, 4.0 open / 1.5 closed, 0)                    BoxMesh_exit_door 0.3 x 3.0 x 2.2, ShaderMaterial_wall
│  └─ HazardBand (0, -1.4, 0)                            BoxMesh_hazard 0.32 x 0.2 x 2.22, ShaderMaterial_hazard
├─ Frame (0, 0, 0)  Node3D
│  ├─ JambL  (-0.45, 1.375, -1.15)                       BoxMesh_jamb 0.5 x 2.75 x 0.3, ShaderMaterial_rust
│  ├─ JambR  (-0.45, 1.375,  1.15)                       BoxMesh_jamb
│  └─ Lintel (-0.45, 2.875, 0.0)                         BoxMesh_lintel 0.5 x 0.25 x 2.6, ShaderMaterial_rust
├─ DoorLamp (-0.6, 2.6, 0)                               OmniLight3D
├─ CloseEmitter, BangEmitter                             unchanged
```

**Hazard band.** `HazardBand` is a child of `Slab`, so it moves with the slab during the 0.4 s tween without any script. The box is 0.2 m tall and centred at local y -1.4, which is 0.1 m above the slab's bottom edge (-1.5), so the band covers the lowest 0.2 m. It is 0.32 m deep (0.01 m proud of the 0.3 m slab on each side) and 2.22 m wide (0.01 m beyond each end, which stays inside the pillars). Being a box that wraps the edge, it shows the stripes on both faces and on the underside, so the single-sided (`cull_back`) shader needs no second mesh. World y of the band: 2.5 to 2.7 when open, 0.0 to 0.2 when closed.

*Texture.* One generated PNG `game/lost_souls/textures/hazard_stripe.png`, 64 x 16 pixels, two flat colours with no gradient and no anti-aliasing: yellow (230, 191, 26) (about (0.9, 0.75, 0.1)) where `(x + y) % 16 < 8` and near black (13, 13, 13) (about (0.05, 0.05, 0.05)) elsewhere. Because 64 and 16 are multiples of the 16-pixel stripe period, the tile repeats without a seam in both directions. The `ps1_surface` shader already samples with `filter_nearest` and `repeat_enable`, so the PS1 look needs no import setting. A generator script writes the PNG with the Python standard library (`zlib`, `struct`) and is not committed, only the PNG and its `.import`. The file stays far below the 256 x 256 limit of the tech steering.

*Why one PNG on a thin mesh, not small boxes.* One mesh and one material, no extra nodes (alternating boxes would need about 11 nodes per band), the stripes repeat through `uv_scale`, and the look is a texture like the rest of the level. The cost is one new texture file, which Requirement 17.4 allows.

*Material.* `ShaderMaterial_hazard` uses the `ps1_surface` shader with `albedo_color` (1, 1, 1, 1), `albedo_texture` the new PNG, `uv_scale` (2.75, 1.0), `uv_offset` (0, 0), `use_vertex_color` false, `alpha_cutout` false. The band's face is 2.22 m wide and 0.2 m tall, and one tile is 64 x 16 pixels (square pixels), so one tile is 0.8 m wide when the tile height is 0.2 m: 2.22 / 0.8 is about 2.75 repeats across, giving stripes at 45 degrees.

**Frame.** The frame sits on the Corridor_C side of the door so a player coming down the corridor sees it, and it is separated from the slab and the chamber wall panels so that no two faces share a plane.

- **Jambs.** `BoxMesh_jamb` is 0.5 (x) by 2.75 (y) by 0.3 (z). Centres at local (-0.45, 1.375, ±1.15), i.e. world x 81.3 to 81.8 and z ±1.0 to ±1.3. The inner faces are at z = -1.0 and z = +1.0, so the opening is exactly 2.0 m. They stop at y 2.75 where the lintel starts. The corridor walls (z ±1.2 to ±1.4) cover the outer 0.1 m, so the visible front face is 0.2 m wide (the width of the existing pillars), and the frame reads as thicker through its 0.5 m depth (against 0.2 m) and its colour. The jambs end at x 81.8, where the wall panels begin, so they share no plane with the panels (the panels' inner face at z ±1.0 starts at x 81.8, the jambs end there).
- **Lintel.** `BoxMesh_lintel` is 0.5 (x) by 0.25 (y) by 2.6 (z), centred at local (-0.45, 2.875, 0): world x 81.3 to 81.8, y 2.75 to 3.0, z -1.3 to 1.3. Its top meets the ceiling underside (y 3.0) and its ends are inside the corridor walls.
- **Opening.** The clear opening under the lintel is 2.0 m wide and 2.75 m high, well above the 1.8 m Player capsule.
- **Lintel versus the open slab (decision).** Options were: (a) a lintel that drops below the slab's bottom edge, which would hide the band; (b) a slot behind a thin lintel; (c) a lintel in front of the slab (corridor side), whose lower edge is above the top of the band. The design takes (c). The band's top is y 2.7 in the Open_Pose and the lintel's lower edge is y 2.75, so every sight line from an eye at y 1.6 or lower to the band (it rises toward the band) passes under the lintel: at the lintel's rear face (x 81.8) such a line is still below y 2.7. The lintel does cover the slab's upper hanging strip (y 2.75 to 3.0) when seen from the corridor, which is acceptable: the visible part is the 0.25 m of slab under the lintel plus the band, and the band is the part that reads as a door. A test asserts `Lintel` lower edge y at least `HazardBand` top y when open.
- **Visibility from the chamber.** The chamber side shows the slab, the band and the tall dark slot in the opening. The jambs and the lintel are behind the wall panels and show only through the 2.0 m opening, so the frame reads mainly from the corridor, the side the player first sees. If the user wants a frame on the chamber side too, it is a small follow-up.
- **No collision.** The three meshes are plain `MeshInstance3D` nodes under a plain `Node3D`. A test walks the `ExitDoor` subtree and asserts no `CollisionObject3D` and no `CollisionShape3D`. The Player is never blocked, and the footprint of the jambs (z ±1.0 to ±1.3) lies inside the corridor wall's collision anyway.

*Material.* `ShaderMaterial_rust` uses the `ps1_surface` shader with `albedo_color` (0.28, 0.14, 0.09, 1), the existing `gray_box_albedo.png` texture as `albedo_texture` (so the surface keeps the same pixel grain as the walls), `uv_scale` (1, 1), `use_vertex_color` false. The walls use albedo (0.6, 0.6, 0.6), so the frame is about half as bright and warm brown where the walls are neutral grey.

**Door lamp.** `DoorLamp` is an `OmniLight3D` with `light_color` (1.0, 0.1, 0.05), `light_energy` 1.0, `omni_range` 5.0, `omni_attenuation` 1.5 (like the other lights), `shadow_enabled` false, at local (-0.6, 2.6, 0), world (81.4, 2.6, 0): 0.6 m on the Corridor_C side of the door plane and 0.15 m under the lintel, above head height (2.6 against 1.8).

- **Parent.** The lamp is a child of `ExitDoor`, not of `Lights`. All door visuals then live under one node, the test finds the lamp through the door (`door.get_node("DoorLamp")`), and no existing test counts the children of `Lights` (checked: no test refers to `OmniLight3D` today). The downside is that a lamp under the door is not next to the other lights in the scene tree. It is a stylistic choice only.
- **Visibility and its limit.** The surface shader has `vertex_lighting` and fogs each fragment toward the fog colour from `fog_near` 2 m to `fog_far` 15 m. A surface 10 m away is about 62 % fogged, so the red tint on the slab, the band, the jambs and the lintel is dim but readable. At 15 m or more it is fully fogged. The lamp is therefore visible from within about 15 m (the straight line of Corridor_C from x 67 to the door), and 10 m is the distance the requirement promises. It is not visible from the whole 25 m corridor, and the design does not claim that. The light itself has no visible bulb, so what the player sees is red light on the door end. If the eye check says it is too faint, the tuning knobs are `light_energy` (up to 1.2 within Requirement 17.9) and a small unshaded bulb mesh (a follow-up that needs a new requirement).
- **Web build.** NOT VERIFIED. The lamp is a plain `OmniLight3D` without shadows, which the Compatibility renderer supports, but the project has no export preset or web templates yet, so nothing was run in a browser. The check is a task for the user's later web export (task 14 lists it).

**Light budget.** The Compatibility renderer lights each mesh with a limited number of lights (about 8 per object), and the shipped scene already lights the Corridor_C meshes with about 4 omni lights each. The `DoorLamp` has range 5, so it reaches only meshes within 5 m of (81.4, 2.6, 0). Expected counts of `OmniLight3D` per mesh, counted from the positions and ranges in `day1_level.tscn` (the test of Requirement 17.13 is the authority, this table is the design's estimate):

| Mesh group (within 10 m of x 82) | Omni lights that reach it | Count before | Count after |
| --- | --- | --- | --- |
| Corridor_C floor, ceiling, long wall `Wall_z10` (x 56.8 to 82.2) | `Omni_Crew` (52, range 9), `Omni_CorridorC1` (63, 9), `Omni_CorridorC2` (77, 9), `Omni_Exit` (86, 8), `DoorLamp` | 4 | 5 |
| Corridor_C wall `Wall_z01` (x about 69 to 82) | `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 3 | 4 |
| Corridor_C end pillars `Wall_x10`, `Wall_x11` (x 82.1) | `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 2 | 3 |
| Slab, `HazardBand`, `JambL`, `JambR`, `Lintel` | `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 2 | 3 |
| Exit_Chamber floor, ceiling, near walls (x 81.8 to 90.2) | `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 2 | 3 |
| Exit_Chamber far wall `Wall_x10` (x 90.1) | `Omni_Exit` | 1 | 1 |

The largest count after the change is 5 (the long Corridor_C meshes), which is under the test limit of 6 and under the renderer's 8. The flashlight `SpotLight3D` on the Player is a separate light type with its own limit and is not counted. The design adds one light and no shadow, so it adds no extra shadow pass.

**`exit_door.gd` change.** `OPEN_LIFT_M` changes from 3.1 to 2.5. Nothing else: `_ready()` already places the slab at `CLOSED_Y + OPEN_LIFT_M` (4.0), `close()` already tweens `position:y` to 1.5 over 0.4 s, and the band and nothing else follows because it is a child of the slab. `Frame` and `DoorLamp` are static and need no code.

**`day1_level.tscn` changes** (one writer, text edits): one `ext_resource` for the texture (`res://lost_souls/textures/hazard_stripe.png`), five `sub_resource` entries (`ShaderMaterial_hazard`, `ShaderMaterial_rust`, `BoxMesh_hazard`, `BoxMesh_jamb`, `BoxMesh_lintel`), `load_steps` raised by 6, the `Slab` node at local y 4.0 (it was 4.6, and `_ready()` sets it anyway), and the new nodes `HazardBand` (parent `ExitDoor/Slab`), `Frame`, `JambL`, `JambR`, `Lintel` (parent `ExitDoor/Frame`), and `DoorLamp` (parent `ExitDoor`).

**Test changes.** `stalker_smoke_base.gd`: `SLAB_OPEN_Y` changes from 4.6 to 4.0 and the new constants `SLAB_BOTTOM_OPEN_Y` (2.5), `BAND_HEIGHT_M` (0.2), `OPENING_WIDTH_M` (2.0), `LIGHT_BUDGET_MAX` (6), and `LIGHT_BUDGET_RADIUS_M` (10.0) are added. `test_door_starts_open` in `test_stalker_door_smoke.gd` is the only existing assertion that uses `SLAB_OPEN_Y`, and it follows the new value. The new tests go into `test_stalker_door_smoke.gd` (376 lines today, far below the 1000 line lint limit), not a new file. They are listed in the [smoke test table](#test_stalker_smokegd-scene-level-example-tests).

### Day 1 HUD changes: `day1_hud.gd` and `day1_hud.tscn`

`day1_hud.tscn` gets one node appended after `EndingScreen`, so it draws on top:

```
[node name="CatchScreen" type="ColorRect" parent="."]
visible = false
modulate = Color(1, 1, 1, 0)
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
color = Color(0, 0, 0, 1)
```

`day1_hud.gd` additions. The HUD stays a dumb view: the durations and the texts come in as parameters or constants, so the HUD does not depend on `StalkerLogic`.

```gdscript
const PROMPT_READ_TEXT: String = "[E] Read note"
const PROMPT_DOOR_TEXT: String = "[E] Close door"
const DOOR_NUDGE_TEXT: String = "Close the door."

var _catch_started: bool = false
var _catch_tween: Tween

@onready var _catch_screen: ColorRect = $CatchScreen


## Show or hide the interact prompt. The text defaults to the clue prompt, so every existing call
## show_prompt(on) keeps its behaviour. The text is set whenever the prompt is shown.
func show_prompt(on: bool, text: String = PROMPT_READ_TEXT) -> void:
	if on:
		_interact_prompt.text = text
	_interact_prompt.visible = on


## Show the exit nudge with the given text (default: the "find out what happened first" hint),
## hold briefly, then fade it out. Safe to call repeatedly. The rest of the method is unchanged.
func show_exit_nudge(text: String = EXIT_NUDGE_TEXT) -> void:
	_exit_nudge.text = text
	# ... existing body: kill the old tween, alpha 1, visible, hold 3.0 s, fade 1.0 s, hide


## Fade to black over duration seconds. Idempotent. Ignored once the ending screen has started.
func show_catch(duration: float) -> void:
	if _catch_started or _ending_started:
		return
	_catch_started = true
	_interact_prompt.visible = false
	_clue_display.visible = false
	_exit_nudge.visible = false
	_catch_screen.modulate.a = 0.0
	_catch_screen.visible = true
	_catch_tween = create_tween()
	_catch_tween.tween_property(_catch_screen, "modulate:a", 1.0, maxf(duration, 0.0))


func is_catch_started() -> bool:
	return _catch_started
```

`_ready` also sets `_catch_screen.modulate.a = 0.0` and `_catch_screen.visible = false`, like the ending screen. `PROMPT_READ_TEXT` equals the text already in `day1_hud.tscn`, so the clue prompt stays "[E] Read note". The minimal HUD change for the door is therefore the text parameter on `show_prompt` and on `show_exit_nudge`, plus three constants.

### Level changes: `day1_level.tscn`

Five `Marker3D` nodes and the door are added under `ShipInterior`, and nothing else changes. The old markers' group `stalker_first_spawn` moves from `Spawn_C2` to `Spawn_B1`.

```
[node name="Spawn_B1" type="Marker3D" parent="." groups=["stalker_spawn", "stalker_first_spawn"]]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 29.0, 0.0, 0.0)
```

`Spawn_B2` (36), `Spawn_C1` (62), `Spawn_C2` (70), and `Spawn_C3` (78) follow the same form with `groups=["stalker_spawn"]` only.

```
[node name="ExitDoor" type="Node3D" parent="." groups=["exit_door"]]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 82.0, 0.0, 0.0)
script = ExtResource("exit_door")

[node name="Slab" type="MeshInstance3D" parent="ExitDoor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.0, 1.5, 0.0)
mesh = SubResource("BoxMesh_exit_door")
```

```
[node name="CloseEmitter" type="AudioStreamPlayer3D" parent="ExitDoor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.0, 1.5, 0.0)
unit_size = 6.0
max_distance = 40.0
bus = &"SFX"

[node name="BangEmitter" type="AudioStreamPlayer3D" parent="ExitDoor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -0.5, 1.5, 0.0)
volume_db = 6.0
unit_size = 6.0
max_distance = 40.0
bus = &"SFX"
```

The sub-resource `BoxMesh_exit_door` has `size = Vector3(0.1, 3.0, 2.2)` and `material = SubResource("ShaderMaterial_wall")`. The scene file shows the slab closed, and `ExitDoor._ready` lifts it to the open pose. The emitters carry no stream, no script, and no group. The `ExitZone` node and its shape stay as they are.

## Data Models

### Constants (all in `StalkerLogic`)

| Name | Type | Value | Tied to |
| --- | --- | --- | --- |
| `LIT_LIMIT_S` | `float` | 0.75 | steering rule "within 1 s": 0.75 s plus one frame of 0.25 s or less |
| `CHASE_SPEED` | `float` | 4.0 | player walk 2.5 m/s, sprint 4.0 m/s. At 3.0 a walker reached the door 23 m ahead of the stalker, inside the 15 m fog |
| `CATCH_RADIUS_M` | `float` | 1.2 | tuned by playtest |
| `REAPPEAR_DELAY_S` | `float` | 3.0 | tuned by playtest, longer than the 1.64 s step file |
| `SPAWN_MIN_DISTANCE_M` | `float` | 15.0 | `PS1Settings.fog_far` default and the `ps1_fog_far` global. A smoke test asserts the Day 1 scene's `fog_far` does not exceed it |
| `BEAM_RANGE_M` | `float` | 12.0 | `Flashlight.spot_range`. Fallback only |
| `BEAM_HALF_ANGLE_DEG` | `float` | 30.0 | `Flashlight.spot_angle`, which is the half-angle. Fallback only |
| `CATCH_FADE_S` | `float` | 1.0 | used for the HUD fade, the audio fade, and the restart delay |
| `LIT_POINT_HEIGHT_M` | `float` | 1.2 | chest height of the stalker, above its origin |
| `CHASE_START_DELAY_S` | `float` | 2.0 | seconds after the first note close |
| `CREW_ROOM_MIN_X`, `CREW_ROOM_MAX_X` | `float` | 47.0, 57.0 | the Crew Room extent along x |
| `CORRIDOR_B_MIN_X`, `CORRIDOR_B_MAX_X` | `float` | 27.0, 47.0 | Corridor B |
| `CORRIDOR_C_MIN_X`, `CORRIDOR_C_MAX_X` | `float` | 57.0, 82.0 | Corridor C |
| `DOORWAY_Z_LIMIT_M` | `float` | 0.9 | doorway opening is 2.0 m wide (z within ±1.0), 0.1 m margin |
| `DOOR_CLEARANCE_M` | `float` | 0.5 | Player capsule radius 0.4 m plus the 0.1 m slab. The door closes only at x greater than 82.5 |

### Door constants (in `Day1Scene`)

| Name | Type | Value | Tied to |
| --- | --- | --- | --- |
| `DOOR_CLOSE_S` | `float` | 0.4 | `ExitDoor.CLOSE_SECONDS`, the slab tween length. The close sound plays when the door clock reaches it |
| `DOOR_BANG_DELAY_S` | `float` | 1.2 | seconds after landing, so the bang plays at 1.6 s |
| `DOOR_ENDING_DELAY_S` | `float` | 2.0 | seconds after the press. Must stay greater than `DOOR_CLOSE_S` + `DOOR_BANG_DELAY_S` so the fade starts after the bang |

### Door timeline

| Time (door clock) | Event | Source | Sound |
| --- | --- | --- | --- |
| 0.0 s | Press passes `can_close_door`: `door_closed` latched, `Stalker.end_chase()` (ENDED, speed 0, footsteps stop), Player disabled, slab tween starts, prompt and clue hidden | `_try_close_door` | none |
| 0.4 s (`DOOR_CLOSE_S`) | Slab lands | `advance_door_sequence` | `door_close` on `CloseEmitter` (1.3 s, until 1.7 s) |
| 1.6 s (`DOOR_CLOSE_S` + `DOOR_BANG_DELAY_S`) | Stalker hits the door from the other side | `advance_door_sequence` | `door_bang` on `BangEmitter` (3.2 s, until 4.8 s) |
| 2.0 s (`DOOR_ENDING_DELAY_S`) | `_run_ending` unchanged: `_ended` latched, ending screen, 3 s fade, audio fade, mouse visible | `advance_door_sequence` | the fade then takes the SFX bus to silence at 5.0 s |

`Stalker` fields: `_state: int`, `_chase_started: bool`, `_lit_timer: float`, `_reappear_left: float`, `_beam_range: float`, `_beam_half_angle_deg: float`, `_spawns: Array[Vector3]`, `_first_index: int`, `_rng`, and four cached node references. `Day1Scene` fields: `_stalker`, `_door`, `_caught`, `_chase_started`, `_first_close_elapsed`, `auto_restart`, `_door_closed`, `_door_clock`, `_door_close_played`, `_door_bang_played`, `_close_emitter`, `_bang_emitter`. `ExitDoor` fields: `_closed`, `_tween`. `Day1Hud` fields: `_catch_started`, `_catch_tween`.

The spawn candidates are plain `Vector3` world positions copied from the markers once at chase start. The pure functions never see a node.

### Tuning notes (arithmetic, not playtest evidence)

These are hand calculations from the constants. The earlier top-down simulation used the old flow and the old speed, so it no longer applies. The real feel is the user's playtest, and every value is one constant to edit.

| Situation | Result |
| --- | --- |
| Chase start | the player is at about x 57 (leaving the room, or 2 s after closing the note at x 52 walking at 2.5 m/s). The stalker starts at `Spawn_B1` (x 29), about 28 m behind |
| Walker to the door (25 m at 2.5 m/s, 10 s) | the stalker covers 40 m and is about 13 m behind, at x 69, inside the 15 m fog edge, so it is seen coming out of it |
| Same walk at the old 3.0 m/s | the stalker covers 30 m and is about 23 m behind, so it is never seen |
| Sprinter (4.0 m/s) | the gap stays 28 m, and it never widens |
| Turning at the door | a walker has about 13 m, which is 3.25 s of stalker travel, to turn and press `interact` before the 1.2 m catch |
| Lit while the player is in the Crew Room | the stalker reappears at `Spawn_B1` or `Spawn_B2` after 3.0 s, 15 to 28 m behind, which is 4 to 7 s of walking |
| Lit while the player is in Corridor C or the chamber | it reappears at `Spawn_B1` or `Spawn_B2`, 26 to 61 m behind, which is 6 to 15 s away, so the run is clear |
| Standing still facing away | the stalker covers 28 m in 7 s and catches the player |

The numbers that matter for tuning: a walking player loses 1.5 m/s to a stalker behind, a sprinting player holds the gap, the beam must stay on the target for 0.75 s, the stalker spends 3.0 s hidden per relocation, the first appearance is 28 m behind, and the door must be aimed within 2.0 m.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Prework classified every acceptance criterion as a property, an example, an edge case, or not testable (scene wiring, process rules, line-count rules). After prework, the following reflection removed redundancy: the "reads light/range/angle from the node" criterion (2.7) and the "missing node" criterion (2.8) are scene-level examples, not properties, since they test wiring rather than the pure formula. The "never returns a candidate inside the beam" criterion folds into Property 12 (never returns a candidate that is not behind the player or is closer than `min_distance`) plus the dedicated Note B example, because with the shipped constants the beam half of the eligibility test never fires — testing it as its own property would either be vacuous or would force an artificial constant change inside the property test, which the user's note explicitly forbids. The three steering-rule criteria (3.9, 3.10, 3.11) remain three separate properties because they exercise three different input shapes (continuously lit, never lit, one gap inserted) and collapsing them would hide a regression in any one shape.

### Property 1: Light off is never lit

*For any* camera position, forward direction, enemy position, beam range, and beam half-angle, `StalkerLogic.is_lit` with `light_on = false` returns `false`.

**Validates: Requirements 2.1**

### Property 2: Lit matches the range-and-cone test

*For any* camera position and forward direction, and any enemy position placed at a fuzzed distance and angle from that camera, `is_lit` with the light on returns `true` if and only if the distance is at most `beam_range` and the angle is at most `beam_half_angle_deg` (computed independently of the implementation, by constructing the enemy position from the chosen distance and angle rather than calling the function under test to get them).

**Validates: Requirements 2.2, 2.3, 2.4**

### Property 3: The beam direction is scale-invariant

*For any* camera position, enemy position, beam range, and beam half-angle, and any positive scalar multiplied into `cam_forward`, `is_lit` returns the same result as with the unscaled `cam_forward` (the function normalizes its direction internally).

**Validates: Requirements 2.5**

### Property 4: The lit timer never goes negative and only grows while lit

*For any* timer value, delta, and lit flag, `advance_lit_timer` returns `0.0` when `lit` is false, and otherwise returns `max(timer, 0) + max(delta, 0)`, which is never negative.

**Validates: Requirements 3.1, 3.2, 3.3**

### Property 5: Relocation triggers exactly at the limit

*For any* timer and limit, `should_relocate` returns `false` when `timer` is at most 0, and otherwise returns `true` if and only if `timer` is at least `limit`.

**Validates: Requirements 3.4, 3.5**

### Property 6: Continuous light relocates within the limit plus one frame

*For any* sequence of frame deltas, each at most 0.25 s, applied through `advance_lit_timer` with `lit` always true, the first delta at which `should_relocate(timer, LIT_LIMIT_S)` becomes true occurs at an accumulated time of at most `LIT_LIMIT_S` plus the last delta, and therefore at most 1.0 s (the steering rule "the enemy always relocates within 1 second of continuous light").

**Validates: Requirements 3.6, 3.9, 14.1**

### Property 7: No light, no relocation

*For any* sequence of frame deltas applied through `advance_lit_timer` with `lit` always false, `should_relocate` never returns `true`, however many frames are simulated.

**Validates: Requirements 3.10, 14.2**

### Property 8: One unlit frame resets the timer

*For any* sequence of lit frames with one unlit frame inserted at a fuzzed position, the timer immediately after the unlit frame is `0.0`.

**Validates: Requirements 3.11, 14.3**

### Property 9: Stepping never overshoots and never increases the distance

*For any* positions, speed, and delta, `step_toward` returns a position whose horizontal distance to the target is less than or equal to the distance before the step, and the returned horizontal distance is never negative (it reaches exactly 0 when the step covers the remaining distance).

**Validates: Requirements 7.2, 7.3, 7.4, 14.4**

### Property 10: Stepping is a no-op below the threshold

*For any* position and target, `step_toward` returns `pos` unchanged when `speed` is at most 0, when `delta` is at most 0, or when `pos` already equals `target` horizontally.

**Validates: Requirements 7.5**

### Property 11: Catch is monotonic in distance

*For any* two horizontal distances where the first is at most the second, and any non-negative `catch_radius`, if `is_caught` is true for the second (larger) distance then it is true for the first (smaller) distance; and `is_caught` is always false for a negative `catch_radius`.

**Validates: Requirements 9.1, 9.2, 14.7**

### Property 12: Relocation chooses only eligible candidates behind the player

*For any* non-empty list of candidate positions, camera position and forward, `min_distance`, beam range, beam half-angle, and roll, if at least one candidate has an x less than the camera x and a horizontal distance of at least `min_distance` (the beam half of eligibility is not exercised, see the note below), then the index returned by `choose_relocation` names a candidate with an x less than the camera x and a horizontal distance of at least `min_distance`. In particular a candidate with an x at or above the camera x is never chosen while an eligible one exists.

**Validates: Requirements 4.1, 4.6, 14.5**

### Property 13: Relocation is deterministic, empty gives -1, and no eligible candidate gives the farthest west

*For any* inputs, calling `choose_relocation` twice with the same arguments returns the same index; an empty candidate list always returns -1; and for any non-empty list in which no candidate is eligible (every candidate is at or ahead of the camera x, or closer than `min_distance`), the result is the index of a candidate whose x is not greater than the x of any other candidate.

**Validates: Requirements 4.3, 4.4, 4.5, 14.5**

### Property 14: Relocation selection is ordered and roll-monotonic

*For any* list of candidates that are all eligible (behind the camera, far enough, and outside the beam), the index returned by `choose_relocation` is non-decreasing as `roll` increases from 0 to 1, and the result always names one of the original array indices in array order.

**Validates: Requirements 4.2**

### Property 15: The transition table is total and `CAUGHT`/`ENDED` are absorbing

*For all* 25 pairs of `(state, event)` drawn from the five defined states and five defined events, `next_state` returns the value fixed by the table (Requirement 8.1-8.7), and for `state` equal to `CAUGHT` or `ENDED`, `next_state` returns `state` unchanged for every event.

**Validates: Requirements 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 14.6**

### Property 16: The chase target stays inside the doorways and keeps x and y

*For any* stalker position and player position, `chase_target` returns a point whose x and y equal the player's x and y; when the stalker's x is inside Corridor B (27 to 47) or Corridor C (57 to 82), the returned z is between -0.9 and 0.9 and equals the player's z whenever that z is already within those limits; when the stalker's x is outside both ranges, the result equals the player position exactly; and calling it twice with the same arguments gives the same result.

**Validates: Requirements 7.7, 7.8, 7.9, 14.22**

### Property 17: The first spawn is the preferred marker when far enough, else a west marker, else the farthest

*For any* non-empty list of markers, preferred index, player position, and `min_distance`: if the preferred index is in range and its marker is at least `min_distance` from the player, `choose_first_spawn` returns it; otherwise, if any marker has an x less than the player x and a distance of at least `min_distance`, it returns such a marker and no other such marker has a greater x; otherwise it returns a marker whose horizontal distance from the player is not smaller than that of any other marker. For an empty list it returns -1.

**Validates: Requirements 4.14, 4.15, 4.16, 4.17, 14.21**

### Property 18: The chase start is a latch with a 2.0 s delay

*For any* elapsed time and any `left_crew_room` flag, `should_start_chase` returns false whenever `already_started` is true; with `already_started` false and `left_crew_room` true it returns true; and with both false it returns true if and only if the elapsed time is at least 2.0, so that it never returns true for any elapsed time below 2.0 and is monotonic in the elapsed time.

**Validates: Requirements 6.4, 6.5, 6.6, 14.23**

### Property 19: A door close needs every precondition

*For any* combination of inputs in which at least one of these holds, `can_close_door` returns false: the clue is not found, the player x is not greater than the door x plus `DOOR_CLEARANCE_M`, the stalker has caught the player, the door is not aimed at, the door is already closed, or the ending has fired.

**Validates: Requirements 15.8, 15.12, 15.13, 14.23**

**Note on redundancy removed during reflection:** the "never returns a candidate inside the beam" half of Requirement 4.1 is not a separate property because, with the shipped constants, `min_distance` (15 m) always exceeds `beam_range` (12 m), so every candidate that passes the distance test automatically fails the beam test's range check. The beam branch of `_is_eligible` is unreachable with these numbers (user note B). Property 12 therefore asserts only the Behind and distance halves, which are the halves that the shipped values can exercise. The beam-rejection behaviour is instead covered by one deliberate example test (not a property) that sets `min_distance` below `beam_range` so the beam check has a chance to fire. See [Testing Strategy](#testing-strategy), Requirement 14.18. The truth-table test of `can_close_door` (exactly one of the combinations returns true) complements Property 19, which covers the "any false precondition gives false" direction with fuzzed player and door positions.

## Error Handling

| Situation | Handling |
| --- | --- |
| Stalker, Player, camera, door, or placeholder freed after a scene restart | `Day1Scene` caches `_stalker` and `_door` and checks `is_instance_valid` before every use. `Stalker` caches `_player`, `_camera`, `_flash_light`, `_placeholder` and checks `_alive()` (untyped `Variant` parameter) before every use, never passing a possibly-freed instance into a typed `Object` parameter. |
| No marker in group `stalker_spawn` | `start_chase` finds an empty `_spawns`, calls `_warn_no_spawns()` once, and does not latch `_chase_started`, so the stalker stays `DORMANT` with one `push_warning` and no error. `Day1Scene` has already latched its own `_chase_started`, so it does not call again. |
| `Flashlight_Light` node missing or not a `SpotLight3D` | `_bind_stalker` passes `null` through `get_node_or_null`; `Stalker.bind` leaves the fallback `BEAM_RANGE_M`/`BEAM_HALF_ANGLE_DEG`; `_is_lit_now` returns false whenever `_flash_light` is not alive, so the stalker is never lit (Requirement 2.8). |
| `choose_relocation` returns -1 | Only for an empty pool, or when the camera is gone (`_pick_index`). The stalker holds `RELOCATING` with `_reappear_left` at 0 and retries on the next frame, with no error. With markers present, a player west of x 44 gets the farthest-west fallback `Spawn_B1`, never -1. |
| The note is never read | `first_close_elapsed` stays unset and `has_left_crew_room` stays false, so the chase never starts and the stalker stays `DORMANT`. The door cannot close either (`clue_found` is false), and the ExitZone shows the hint. |
| The note is closed twice, or the player leaves the room twice | `notify_note_closed` keeps the first value and `Day1Scene._chase_started` latches the first trigger, so nothing starts a second chase. |
| The `ExitDoor` node is missing | `_door` is null, so `_is_door_targetable` and `_door_allows_close` return false, the prompt never shows "[E] Close door", and the ending cannot start. This is a level-authoring error and the smoke test for the door catches it. |
| A catch and the door race in the same frame | `_try_close_door` calls `Stalker.check_catch()` first, so a stalker within 1.2 m emits `caught` and latches `_caught` before the door is evaluated, and `can_close_door` then refuses. After a closed door the stalker is `ENDED`, and `_on_stalker_caught` also returns on `_ended`. `next_state` additionally makes `CAUGHT` immune to `ENDING_STARTED`. |
| The player presses `interact` while the note is open and aims at the door | `_try_close_door` runs before `_handle_interact_press`, so the door closes and `_run_ending` hides the note. |
| The player reads the note, leaves the room, and presses `interact` on the door before the stalker has spawned | The chase has already started at the room exit, so the stalker exists. The door still closes and the stalker goes to `ENDED` from `CHASING`. |
| Scene freed mid-fade (catch or ending) | The restart tween is a child of `Day1Scene`; Godot frees a node's tweens when the node is freed, so `_request_restart` never fires for a freed scene, and no `reload_current_scene()` call reaches a wrong instance. The door tween dies with the door. |
| `stalker_step` cue file missing | `AudioManager.resolve_stream` already warns once and returns `null`; `_play_3d` is a no-op on a null stream. The stalker keeps calling `set_stalker_speed`, so the chase continues silently with no error (Requirement 11.8). |
| `door_close_01.ogg` or `door_bang_01.ogg` missing | `_play_3d` goes through `resolve_stream`, which warns once for the slot and returns null, so nothing plays. The door clock still runs and `_run_ending` fires at `DOOR_ENDING_DELAY_S`. |
| `CloseEmitter`, `BangEmitter`, or the whole scene freed during the door wait | `_close_emitter` and `_bang_emitter` are untyped `Variant` fields passed to `play_door_close(emitter: Variant)` and `play_door_bang(emitter: Variant)`, which guard with `is_instance_valid`, so no error is raised and nothing plays. A freed scene stops running `_process`, so no restart is requested and no timer is left. |
| The door emitters would exceed the player cap | `_positional_playing()` counts only the drip emitters and the footstep emitter (at most 4 + 1 = 5, below `MAX_POSITIONAL_PLAYERS` of 6), not `CloseEmitter` or `BangEmitter`. The cap check still runs for the door sounds but can never refuse them. The last footstep's echo may still play under the close sound, which is fine. |
| The Player stands in the doorway (x 82.5 or less) | `can_close_door` is false, the prompt for the door does not show, and the door stays open. |
| Countdown timers (`_lit_timer`, `_reappear_left`, `_first_close_elapsed`) on scene free | All are plain `float` fields, freed with their node; no `SceneTreeTimer` is used for them, so there is nothing to cancel explicitly. |
| `choose_relocation` given a NaN or out-of-[0,1] roll | Clamped to [0, 1]; NaN is treated as 0 before clamping (`is_nan` check precedes `clampf`). |
| `should_start_chase` given a NaN or negative elapsed time | Returns false unless the player has left the room. |
| `next_state` given an out-of-range state integer | Returned unchanged, so a corrupted or future enum value never crashes the transition. |

## Testing Strategy

**Dual approach.** `game/tests/test_stalker_logic.gd` holds the property and truth-table tests for the pure module, written and passing before `stalker.gd`, `exit_door.gd`, or `stalker.tscn` exist. `game/tests/test_stalker_smoke.gd` holds the scene-level example tests. Property tests use gdUnit4 `FloatFuzzer`/`IntFuzzer` with a fixed seed of 42 and at least 500 iterations per property, tagged with the property number, mirroring `test_interact_math.gd`.

### `test_stalker_logic.gd` (property and truth-table)

| Test | Property / table | Notes |
| --- | --- | --- |
| `test_light_off_is_never_lit` | Property 1 | fuzz position, direction, range, angle |
| `test_lit_matches_range_and_cone` | Property 2 | build `enemy_pos` from a fuzzed distance/angle pair independent of `is_lit`'s formula |
| `test_lit_is_scale_invariant_in_forward` | Property 3 | multiply `cam_forward` by a fuzzed positive scalar |
| `test_advance_lit_timer_never_negative` | Property 4 | fuzz timer (including negative), delta (including negative), lit flag |
| `test_should_relocate_triggers_at_limit` | Property 5 | fuzz timer and limit |
| `test_continuous_light_relocates_within_one_second` | Property 6, steering rule | fuzz a sequence of deltas in (0, 0.25], accumulate, assert first trigger at most `LIT_LIMIT_S` + last delta |
| `test_no_light_never_relocates` | Property 7 | fuzz a sequence of deltas, `lit` always false |
| `test_one_unlit_frame_resets_timer` | Property 8 | fuzz a lit sequence and an insertion point |
| `test_step_toward_never_overshoots` | Property 9 | fuzz two positions, speed, delta |
| `test_step_toward_noop_below_threshold` | Property 10 | fuzz positions with speed <= 0 or delta <= 0 |
| `test_is_caught_monotonic_in_distance` | Property 11 | fuzz two distances and a radius |
| `test_choose_relocation_only_behind_and_far` | Property 12 | fuzz candidate lists with at least one eligible entry; a candidate with x at or above the player x is never returned |
| `test_choose_relocation_deterministic_empty_and_fallback` | Property 13 | repeat calls, empty list, and an all-ineligible list returns the lowest-x index |
| `test_choose_relocation_roll_is_monotonic` | Property 14 | fuzz an all-eligible candidate list and roll |
| `test_next_state_truth_table` | Property 15 | exhaustive, not fuzzed: all 25 `(state, event)` pairs in one test with a literal expected table |
| `test_chase_target_clamps_in_corridors` | Property 16 | fuzz stalker x inside and outside the ranges, fuzz player z and x |
| `test_choose_first_spawn_rules` | Property 17 | fuzz markers, preferred index, player position |
| `test_should_start_chase_latch_and_delay` | Property 18 | fuzz elapsed and the two flags |
| `test_can_close_door_needs_every_precondition` | Property 19 | fuzz the booleans and the two x values, assert false whenever one precondition fails (including a player x at or below `door_x + DOOR_CLEARANCE_M`) |
| `test_can_close_door_truth_table` | Requirement 14.23 | exhaustive: 2^5 = 32 boolean combinations (clue found, stalker caught, targetable, door closed, ended) times three player x values (below, equal to, and above `door_x + DOOR_CLEARANCE_M`, that is 82.4, 82.5, 82.6 for the door at 82.0), 96 cases, with a literal expectation that exactly one combination returns true: the allowing booleans with x above (equal is not allowed) |
| `test_is_lit_edge_cases` | Requirement 2.3, 2.4 | example: enemy at camera, zero forward, exact range/angle boundary |
| `test_is_caught_edge_cases` | Requirement 9.2 | example: negative radius, distance exactly the radius, zero distance |
| `test_choose_relocation_behind_min_and_fallback_examples` | Requirement 14.21 | examples: a candidate with x equal to the player x is skipped, a candidate 14.9 m away is skipped and 15.0 m is accepted, and with no eligible candidate the lowest x is returned (the farthest west) |
| `test_choose_first_spawn_examples` | Requirement 14.21 | examples with the five shipped marker positions: player at x 57 gives `Spawn_B1`; player at x 40 gives the farthest marker (the preferred one is closer than 15 m and no marker west of the player is 15 m away); player at x 70 with a preferred index of -1 gives the nearest west marker |
| `test_has_left_crew_room_boundaries` | Requirement 6.7 | example: x 46.99 and 57.01 with the clue found are outside, x 47 and 57 are inside, any x without the clue is false |
| `test_should_start_chase_boundaries` | Requirement 6.4 to 6.6 | example: 1.99 s false, 2.0 s true, -1 false, NaN false, leaving the room true at 0.0, already started false |
| `test_choose_relocation_beam_rejects_when_min_distance_is_small` | Requirement 14.18 (Note B) | example only, never a property: call with `min_distance = 5.0` (below `BEAM_RANGE_M`) and one candidate 6 m behind the player inside the cone; assert it is rejected and a second candidate behind the player outside the cone at the same distance is accepted |
| `test_named_constants` | Requirement 1.16 | example: asserts the 18 constant values, including `DOOR_CLEARANCE_M` 0.5 |

### `test_stalker_smoke.gd` (scene-level example tests)

`before_test`/`after_test` call `GameState.reset()` and `AudioManager.reset()` (autoload state survives between tests, Requirement 14.13). Tests load `res://lost_souls/level/day1_scene.tscn`, call `_stalker.set_process(false)` after it settles so only explicit `tick(delta)` calls advance it (deterministic, no real-time waits), and seed `_stalker.seed_rng(42)` where a relocation choice matters. Tests that drive the chase start also call `scene.set_process(false)` and then `scene.advance_chase_start(delta)` and `scene.notify_note_closed()`, so the 2.0 s countdown runs on explicit steps.

**Test note 1 (lit path).** `Flashlight._process` rewrites `Flashlight_Light.visible` every frame, so setting the light's `visible` directly is overwritten. `test_lit_relocates_and_hides` turns the light on through the Flashlight node: it presses the real `flashlight_toggle` action (`Input.action_press` for one frame, then release) and waits for the node to apply it, or sets the Flashlight node's public state, and checks that `Flashlight_Light.visible` is true before it ticks the stalker.

**Test note 2 (footsteps before a catch).** `AudioManager` runs its own `_process`. In the footstep test, `AudioManager.set_process(false)` is called first, and then `AudioManager.advance(delta)` is called alongside every `Stalker.tick(delta)`. Without it the step countdown either does not run under the test runner or is advanced twice.

| Test | Requirement | What it asserts |
| --- | --- | --- |
| `test_dormant_before_clue` | 5.1, 5.2, 14.9 | stalker exists, state `DORMANT`, `visible` false, no mesh drawn, `AudioManager.get_stalker_speed()` is 0 |
| `test_note_open_starts_no_chase` | 6.3, 14.10 | open the note (aim at the clue and press `interact`); `advance_chase_start` for 10 s with the player staying at x 52; the stalker stays `DORMANT` |
| `test_first_close_starts_chase_after_delay` | 6.1, 6.9, 5.4, 14.10 | `notify_note_closed()`, step 1.9 s: still `DORMANT`; step 0.1 s more: `CHASING`, `visible` true, mesh drawn, speed 4.0, position at (29, 0, 0) |
| `test_leaving_crew_room_starts_chase_early` | 6.5, 6.7, 14.10 | mark the clue, move the player to x 58 (and in a second case x 46), step one frame: `CHASING` before 2.0 s; walking through x 47 to 57 without the clue starts nothing |
| `test_chase_start_latch` | 6.2, 6.9, 6.10, 14.10 | close the note, reopen and close again, then step 3 s: one chase; a later `start_chase()` and a later leave change nothing |
| `test_chase_never_starts_without_clue` | 6.11 | step 60 s with the player moved to x 90; no clue found; the stalker stays `DORMANT` |
| `test_first_spawn_fallback_in_scene` | 4.13, 4.15 | player placed at x 40 (within 15 m of `Spawn_B1`): the chase starts at the farthest marker; a player at x 57 starts at `Spawn_B1` |
| `test_lit_relocates_and_hides` | 3.7, 3.8, 5.2, 14.11 | per test note 1; place the stalker in the beam, `tick()` in 0.1 s steps; within `LIT_LIMIT_S` + one frame it is hidden (`visible` false) and speed is 0; after `REAPPEAR_DELAY_S` more it reappears at a marker at least 15 m from the player with an x below the player x |
| `test_footsteps_before_catch` | 11.9, 14.17 | per test note 2; on chase start, `get_stalker_speed()` equals `CHASE_SPEED` and `play_count(&"stalker_step")` is 0; ticking in frame-sized steps (each `Stalker.tick(delta)` paired with `AudioManager.advance(delta)`), there is no step before 0.40 s after the chase starts and the first step has played by 0.40 s plus one frame, so `play_count(&"stalker_step")` goes from 0 to at least 1; that first step is recorded before the stalker is ticked into catch range; speed is 0 in `DORMANT`, `RELOCATING`, `CAUGHT`, `ENDED` |
| `test_catch_fades_and_restarts_once` | 9.3, 9.4, 9.12, 14.12 | set `auto_restart = false`; start the chase with `start_chase()`; tick the stalker onto the player; assert `caught` latched once, Player `process_mode` disabled, mouse visible, `AudioManager.is_ending()` true, `restart_requested` emitted exactly once after the fade, no second emission from a repeated catch check |
| `test_catch_ignored_after_ending` | 9.9, 10.1 | close the door first (through `close_exit_door()`) and advance the door clock past `DOOR_ENDING_DELAY_S`, then force a catch check; `caught` handler is a no-op (`is_caught()` stays false), stalker stays `ENDED` |
| `test_door_ignored_after_catch` | 9.10, 15.13 | latch a catch, then call `close_exit_door()`; it returns false, `is_ended()` stays false, the door stays open |
| `test_door_press_despawns_stalker` | 10.1, 15.11 | at the press (door clock 0.0, before any step) the stalker is `ENDED`, hidden, speed 0, and a subsequent catch check emits nothing |
| `test_door_and_catch_same_frame_resolves_to_catch` | 15.10, 15.13, 14.24 | chasing stalker placed 0.5 m from the player, player at x 86 with the clue found; `close_exit_door()` returns false, `is_caught()` is true, `is_ended()` is false, the door is open |
| `test_door_close_rules` | 15.8, 15.9, 15.11, 15.5, 14.24 | player at x 86 with the clue found: `close_exit_door()` returns true, the door `is_closed()`, `is_ended()` still false, the stalker `ENDED`, the Player disabled; after `advance_door_sequence(DOOR_ENDING_DELAY_S)` `is_ended()` is true; a second `close_exit_door()` returns false; with the clue not found, with the player at x 80 (west of the door), and with the ending already fired it returns false and the door stays open |
| `test_door_clearance_in_scene` | 15.8, 14.29 | clue found, door aimed at: player at x 82.1 (in the doorway) refuses, at exactly 82.5 refuses, at 82.6 closes; the prompt shows "[E] Close door" at 82.6 |
| `test_door_interact_press_closes_it` | 15.6, 15.7, 15.9 | per Requirement 16.4: the Player at (84, 0.9, 0) facing the door (yaw so forward is +X, pitch aimed at the slab centre), clue found; the prompt text is "[E] Close door"; press the real `interact` action for one frame; the door closes and the timeline starts, and the ending starts after `DOOR_ENDING_DELAY_S` of `delta`. Aiming away does not close it |
| `test_door_timeline_order_and_timing` | 15.19, 14.25 | `scene.set_process(false)` and `AudioManager.set_process(false)`; close the door at x 86; step 0.05 s at a time, pairing `advance_door_sequence(0.05)` with `AudioManager.advance(0.05)`, and record `play_count(&"door_close")`, `play_count(&"door_bang")`, and `is_ended()` after each step. Asserts: close 0 and bang 0 until the clock passes 0.4 s, then close 1; bang 0 until the clock passes 1.6 s, then bang 1 with close still 1 (order); `is_ended()` false at 1.95 s and true at 2.05 s; each count stays 1 afterwards. Uses only counts and order, not the emitters' playing state, so a missing import in a headless run cannot break the order check |
| `test_no_catch_during_door_wait` | 15.20, 14.26 | close the door; teleport the (ENDED) stalker onto the Player; step the clock to 1.9 s and call `check_catch()` and `tick()`; no `caught` signal (monitored), `is_caught()` false, `Day1Hud.is_catch_started()` false, `AudioManager.is_ending()` false until 2.0 s; the simulated Enter press does not restart (`is_ended()` false) |
| `test_free_scene_during_door_wait` | 15.20, 14.27 | `auto_restart = false` and `restart_requested` monitored; close the door, step the clock to 1.0 s, free the scene and wait two frames; assert no error, `restart_requested` was never emitted (a counter connected before the free), `play_count(&"door_bang")` is still 0 (nothing fires on a freed scene), no `reload_current_scene()` call (the `auto_restart` seam), and a second scene instance starts clean with the door open |
| `test_door_missing_files_still_ends_on_time` | 15.21, 14.28 | free `CloseEmitter` and `BangEmitter` before the press (the freed-or-null path), close the door, step to 2.05 s: no error, `play_count` of both slots 0, `is_ended()` true. Separately `AudioManager._resolve_path(&"door_close", "res://lost_souls/audio/missing.ogg")` returns null and `has_warned(&"door_close")` is true after exactly one warning |
| `test_exit_zone_only_nudges` | 15.14, 15.15 | emit `body_entered` on the ExitZone with the Player: without the clue the nudge text is "I should find out what happened first."; with the clue it is "Close the door."; `is_ended()` stays false in both |
| `test_simulated_restart_is_clean` | 10.2, 10.5, 14.12, 14.14 | free the first scene instance (never `reload_current_scene()` under gdUnit4) and instantiate a second; assert the new stalker is `DORMANT`, `chase_started` false, lit timer 0, speed 0, the door open, the chase-start counter unset, the door clock unset (`_door_closed` false), and that freeing the first instance caused no error |
| `test_door_open_pose_and_clearance` | 17.1, 17.2, 17.3 | the door is open: `Slab` local y is 4.0 (`SLAB_OPEN_Y`), the bottom edge (slab global y minus 1.5) is 2.5 and at least 0.7 above the 1.8 m capsule top; after `close()` and a 0.5 s wait (a real tween, so the test waits frames) the slab is at 1.5; `ExitDoor.OPEN_LIFT_M` is 2.5 and `CLOSE_SECONDS` is 0.4 |
| `test_hazard_band_follows_slab` | 17.4, 17.5 | `Slab/HazardBand` exists, is a `MeshInstance3D` and a child of the `Slab`; its mesh is 0.2 m tall, its material is a `ShaderMaterial` whose texture is not null and at most 256 x 256; its global y range is 2.5 to 2.7 open; after `close()` and the tween it is 0.0 to 0.2; the band's local position never changes |
| `test_door_frame_is_visual_only` | 17.6, 17.7, 17.8 | `Frame/JambL`, `Frame/JambR`, `Frame/Lintel` exist as `MeshInstance3D`; no `CollisionObject3D` and no `CollisionShape3D` anywhere under the `ExitDoor` (recursive walk); the inner jamb faces (jamb centre z minus or plus half the mesh z size) are at z -1.0 and +1.0 in world space, 2.0 m apart; the jamb mesh depth is above 0.2; the `Lintel` lower edge is at least the `HazardBand` top when open (2.7); the frame material's `albedo_color` has every channel at most 0.35 and red above blue |
| `test_door_lamp_properties` | 17.9 | `ExitDoor/DoorLamp` is an `OmniLight3D`, `shadow_enabled` false, red above twice green and twice blue, `omni_range` at most 6.0, `light_energy` between 0.8 and 1.2, `omni_attenuation` 1.5, global x below 82.0, global y above 2.0 |
| `test_light_budget_near_door` | 17.10 | collect every `MeshInstance3D` of the level whose world AABB overlaps x 72 to 92; for each, count the `OmniLight3D` nodes whose distance from the light to the closest point of the AABB (`aabb.position` and `aabb.end` clamp) is at most `omni_range`; assert each count is at most 6; assert the `DoorLamp` is counted for at least the slab (the lamp really reaches the door) and that `Omni_CorridorC2`, `Omni_Exit`, `Omni_CorridorC1` keep their shipped position and range |
| `test_open_slab_stays_in_gap` | 17.12 | the open slab's world AABB lies within x 81.8 to 82.2 and its absolute z at most 1.1 plus 0.001, and the door range constant `DOOR_RANGE_M` is still 4.0 |
| `test_door_cues_in_audio_manager` | 15.17, 14.30 | `CUES` has `door_close` and `door_bang` with the bus `SFX` and the two `res://lost_souls/audio/` paths; `play_door_close` and `play_door_bang` on a live `AudioStreamPlayer3D` raise `play_count` of their slot to 1; with all 4 drip emitters and the footstep emitter playing (5 counted, below the cap of 6) the door sounds still play: `play_count(&"door_close")` and `play_count(&"door_bang")` each rise by 1 after the call; a freed instance passed to either method raises no error (this is why the parameter is `Variant`); the `.ogg.import` files have `loop=false` |
| `test_spawn_markers_layout` | 4.7, 4.11, 4.12, 14.19 | group `stalker_spawn` has 5 markers, all at `y = 0, z = 0`; 2 are in Corridor B (27-47) and 3 in Corridor C (57-82); group `stalker_first_spawn` has exactly 1 marker, `Spawn_B1` at x 29 |
| `test_relocation_sweep_on_route` | 4.19, 4.20, 14.19 | sweep the player's x from 44 to 90 in whole metres on the centreline: at least one marker is eligible (no fallback); for whole x below 44 `choose_relocation` returns the `Spawn_B1` index |
| `test_fog_far_within_spawn_distance` | 5.7, 14.20 | the Day 1 scene's `PS1Settings.fog_far` is at most `StalkerLogic.SPAWN_MIN_DISTANCE_M` |
| `test_existing_audio_smoke_suite_still_passes` | 11.7 | not a new test; `test_audio_smoke.gd`'s emitter-count assertions (exactly one `stalker_step_emitter`) and the Atrium demo test are re-run as a regression check, with the one helper change listed below |

### Existing tests that change (Requirement 16)

Every existing test that triggered the ending by emitting `body_entered` on the `exit_zone` node is updated, not deleted. The suite must stay green.

| File and test | Today | After the change |
| --- | --- | --- |
| `test_day1_smoke.gd`: `test_exit_without_clue_does_not_end` | emits `body_entered` on the exit zone without the clue, asserts the ending did not start | moves the Player to (86, 0.9, 0), leaves the clue unfound, calls `close_exit_door()`, asserts it returns false, `is_ended()` is false, the door is open, and the Player is not disabled. It may also emit the exit zone `body_entered` to assert that the nudge shows and nothing ends |
| `test_day1_smoke.gd`: `test_exit_with_clue_ends_once` | marks the clue, emits `body_entered`, asserts the ending, the disabled Player, the visible mouse, and idempotence | marks the clue, moves the Player to (86, 0.9, 0), calls `close_exit_door()` (returns true), calls `advance_door_sequence(DOOR_ENDING_DELAY_S)` with `scene.set_process(false)`, asserts the same ending outcomes, then asserts a second call returns false and the state stays ended |
| `test_audio_smoke.gd`: helper `_trigger_ending` (called by `test_scene_ending_fades_buses_over_hud_constant`, `test_scene_ending_then_simulated_restart`, `test_scene_restart_mid_fade_is_not_silent`) | marks the clue and emits `body_entered` on `exit_zone` with the Player | marks the clue, moves the Player to (86, 0.9, 0), calls `scene.call("close_exit_door")`, then calls `advance_door_sequence(DOOR_ENDING_DELAY_S)` (with `AudioManager.set_process(false)` and `scene.set_process(false)`), so `begin_ending_fade` has started; the three tests keep their assertions unchanged. The `door_close` and `door_bang` cues play on the way. `REAL_SLOTS` and `_total_plays()` in that file cover only the four original slots ("the four shipped cue slots"), so they ignore the door slots and need no change |
| `test_audio_smoke.gd`: `REAL_SLOTS` tests (`test_real_slots_resolve_without_warning`, `test_scene_plays_all_four_real_slots`) | the four original slots, `_warned.size()` equal to 0 after a Day 1 run without a door close | unchanged. The door slots are covered by `test_door_cues_in_audio_manager`, and no existing test closes the door and then asserts `_warned.size()` is 0 |
| `test_day1_smoke.gd`: `test_interact_action_marks_clue` | presses `interact` near the clue | unchanged. The press path now also calls `check_catch()` on the dormant stalker, which does nothing |
| `test_game_state_logic.gd`: `test_can_end_truth_table` | four-case truth table of `can_end` | unchanged. `can_end` keeps its behaviour and now selects the nudge text |
| `test_audio_smoke.gd`: Atrium demo and emitter-count tests | emit `body_entered` on `atrium_trigger` | unchanged. They do not touch the exit zone |

New tests added for this change: `test_exit_zone_only_nudges` (the exit zone no longer ends the game) and `test_door_interact_press_closes_it` (the real `interact` action closes the door), both listed above.

### Verification map by kind

| Kind | Requirements | Where |
| --- | --- | --- |
| Property test (seed 42, 500+ iterations) | 1-4 (pure rules), 6.4-6.6, 7.2-7.9, 8.1-8.7, 9.1-9.2, 15.8, 3.9-3.11 (steering) | `test_stalker_logic.gd` |
| Truth table (exhaustive) | 8.1-8.7 (25 pairs), 15.8 (`can_close_door`), `is_lit`/`is_caught` edge cases | `test_stalker_logic.gd` |
| Example test (deliberately not a property) | 14.18 (beam-rejection with a lowered `min_distance`), 14.21, 6.6, 6.7 (boundaries), 1.16 (constants) | `test_stalker_logic.gd` |
| Headless smoke test | 5, 6, 8.8-8.11, 9.3-9.13, 10, 11.2-11.4, 11.7, 11.9-11.10, 13, 15 (including the Door_Timeline 15.17-15.21 and the clearance 15.8), 16, 4.7-4.20, 5.7 | `test_stalker_smoke.gd`, `test_day1_smoke.gd`, `test_audio_smoke.gd` |
| User's eye-and-ear check | 5.4, 5.5, 12 (silhouette, PS1 warp), 11.1, 11.5, 11.6, 11.11 (footstep audibility; the 0.40 s cadence at 4.0 m/s is already approved by the user), whether the stalker is seen at the door, the final door close (0 dB start) and bang (+6 dB start) levels, and whether the bang's echo fades with the screen (15.17 to 15.19, Requirement 14.15) | manual, noted in [Audio integration](#audio-integration) |
| Playtest and tuning | 7.1, 7.6, 7.11, 9.5 (chase speed, escape chance, catch radius, fade length), 15.6 (door reach), the [Tuning notes](#tuning-notes-arithmetic-not-playtest-evidence) | manual |
| Headless smoke test (door visuals) | 17.1 to 17.3, 17.5 to 17.10, 17.12 | `test_stalker_door_smoke.gd` |
| User's eye check (door visuals) | 17.4, 17.11, 17.14: does it read as a door, is the band visible, is the red light visible from about 10 m and gone beyond the fog | manual, task 14 |
| Unverified by this spec | web export behaviour, including the door lamp and stripe texture (17.14) | out of scope, noted in requirements; checked by the user at the later web export |

## Steering compliance notes

- **Addon independence.** No file under `game/addons/ps1_resurrect/` is created or edited; the stalker's material is a plain `ShaderMaterial` resource referencing the addon's shader, the same pattern `day1_level.tscn` already uses.
- **Autoloads.** Still exactly `GameState` and `AudioManager`; the stalker, the door, and the HUD overlay add no autoload.
- **Signals between nodes.** `Stalker.caught` and `Stalker.relocated` toward `Day1Scene`; `ExitDoor.closed` is emitted for observers and the visual (no listener in the scene, because the sounds are clock-driven). `Day1Scene.restart_requested` is new and lets smoke tests observe the restart without calling `reload_current_scene()`. The chase start is a direct call from the scene that owns the countdown, so there is no polling of `GameState`.
- **Functions under 40 lines.** Every `StalkerLogic`, `Stalker`, and `ExitDoor` function listed above is under 40 lines (most under 20); `Day1Scene`'s new and edited methods are each a handful of lines.
- **Input Map.** No new Input Map action; the door uses the existing `interact` action and the stalker reads no key.
- **`@onready` / no `get_node` in `_process`.** `Stalker` caches all cross-scene references through `bind()`, called once from `Day1Scene`; `_process`/`tick` only call cached fields and `StalkerLogic`. `ExitDoor._slab` and `Day1Hud._catch_screen` use `@onready`. `Day1Scene` finds the door once in `_resolve_nodes`.
- **Underscore-prefixed private members.** All internal `Stalker`, `ExitDoor`, `Day1Scene`, and `Day1Hud` fields and helper methods added by this spec follow the existing convention.
- **`delta`-driven timers.** `_lit_timer`, `_reappear_left`, and `_first_close_elapsed` all advance by the `delta` passed into `tick`/`_process`, never a real-time clock. The door clock, `_door_clock`, also advances only by `delta` and drives the close sound, the bang sound, and the Ending with no `SceneTreeTimer`. The slab tween and the restart tween are engine tweens owned by their nodes and drive no sound.
- **Naming.** `stalker_logic.gd`, `stalker.gd`, `stalker.tscn` under `game/lost_souls/enemy/` (snake_case files, new folder consistent with `structure.md`'s `enemy/` entry); `exit_door.gd` under `game/lost_souls/level/`; node names `Stalker` and `ExitDoor` (PascalCase, match `class_name`).

## Requirements Coverage

| Requirement | Covered by |
| --- | --- |
| 1 (pure module shape, constants) | `StalkerLogic` definition; `test_named_constants` |
| 2 (lit detection) | `is_lit`; Properties 1-3; edge-case test; `_is_lit_now` wiring |
| 3 (lit timer, guaranteed relocation) | `advance_lit_timer`, `should_relocate`; Properties 4-8; `test_lit_relocates_and_hides` |
| 4 (spawn selection behind the player) | `choose_relocation`, `choose_first_spawn`, `_is_eligible`, `_farthest_west`; Properties 12-14 and 17; layout and sweep tests; Note B example test |
| 5 (appears in fog, dormant) | `_appear_at`, `PARK_POSITION`, `visible` rules; `test_dormant_before_clue`; `test_fog_far_within_spawn_distance`; `ShaderMaterial` on `ps1_surface` |
| 6 (single chase trigger) | `has_left_crew_room`, `should_start_chase`, `Day1Scene.advance_chase_start`, `notify_note_closed`, `Stalker.start_chase`; Property 18; the chase-start smoke tests |
| 7 (chase movement) | `step_toward`, `chase_target`, `_tick_chasing`; Properties 9, 10, 16; the corridor clamp in [Spawn markers](#spawn-markers-and-why-a-straight-line-is-safe) |
| 8 (state machine) | `next_state`, `_apply_event`; Property 15, exhaustive truth table |
| 9 (catch, fade, restart) | `is_caught`; Property 11; `_on_stalker_caught`, `_schedule_restart`, `show_catch`; `test_catch_fades_and_restarts_once`, `test_footsteps_before_catch`, `test_door_ignored_after_catch` |
| 10 (ending interaction, clean restart) | `end_chase`, `next_state` absorbing `CAUGHT`/`ENDED`; `test_ending_despawns_stalker`, `test_simulated_restart_is_clean` |
| 11 (footsteps, Atrium demo) | `_update_audio`, `_follow_placeholder`; Audio integration section (settled cadence of 0.40 s at 4.0 m/s); `test_footsteps_before_catch`; `test_existing_audio_smoke_suite_still_passes` |
| 12 (stalker form) | `stalker.tscn` mesh table, material, shadow/light rules |
| 13 (scene wiring, constraints, door assets) | `_bind_stalker`, guard edits in `Day1Scene`, level edits, the one `audio_manager.gd` addition, the two CC0 sounds with `loop=false` imports, `CREDITS.md` rows (already written); Steering compliance notes |
| 14 (verification) | Testing Strategy section in full, including the verification map by kind |
| 15 (exit door) | `can_close_door` with `DOOR_CLEARANCE_M`, `ExitDoor` with `CloseEmitter` and `BangEmitter`, `_try_close_door`, `close_exit_door`, `advance_door_sequence` (door clock constants `DOOR_CLOSE_S`, `DOOR_BANG_DELAY_S`, `DOOR_ENDING_DELAY_S`), [AudioManager door addition](#audiomanager-door-addition), HUD text parameters; Property 19; the 96-case door truth table; `test_door_close_rules`, `test_door_clearance_in_scene`, `test_door_timeline_order_and_timing`, `test_no_catch_during_door_wait`, `test_free_scene_during_door_wait`, `test_door_missing_files_still_ends_on_time`, `test_door_cues_in_audio_manager`, `test_door_and_catch_same_frame_resolves_to_catch`, `test_door_interact_press_closes_it`, `test_exit_zone_only_nudges` |
| 16 (existing tests follow the new trigger) | the table of changed tests in [Existing tests that change](#existing-tests-that-change-requirement-16) |
| 17 (the exit door reads as a door) | [Door visuals](#door-visuals-requirement-17): `OPEN_LIFT_M` 2.5, `HazardBand` with `hazard_stripe.png`, `Frame` with `JambL`, `JambR`, `Lintel` in `ShaderMaterial_rust`, `DoorLamp`, the light budget table; `test_door_open_pose_and_clearance`, `test_hazard_band_follows_slab`, `test_door_frame_is_visual_only`, `test_door_lamp_properties`, `test_light_budget_near_door`, `test_open_slab_stays_in_gap`; the look, the 10 m visibility and the web build are the user's checks |
