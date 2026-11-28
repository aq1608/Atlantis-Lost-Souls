# Requirements Document

## Introduction

The `stalker-enemy` feature adds the one creature of Day 1 in the Kiroween 2026 project *Atlantis: Lost Souls*: the stalker. It appears out of the fog, vanishes when the player shines the soul-light on it, and chases the player once. The chase starts behind the player, right after the player reads the key clue. The player runs east to a door in the exit chamber, turns around, and closes it. Closing the door is the escape and starts the Day 1 ending. If the stalker catches the player first, the screen and the sound fade to black and silence, and Day 1 restarts. One encounter, one run.

**Why a creature that only light can keep away fits the pillar (for a beginner):** the project pillar is "atmosphere over action". Fear comes from fog, sound, and what the player cannot see. The player has no weapon and no health, so the only tools are the soul-light and the player's legs. The light has a short reach (12 m) while the fog hides everything farther than 15 m. The stalker lives in that gap: the player hears footsteps first, sees a dark shape come out of the fog second, and can push it back by turning the light on it. Lighting the stalker sends it behind the player, so the light never blocks the run to the door. The light also drains, so using it is a choice. The player is never told what the stalker is.

**Chase pressure at a glance (numbers read from the repo):**
- The stalker moves at 4.0 m/s. The player walks at 2.5 m/s and sprints at 4.0 m/s. A sprinting player keeps the gap but no longer widens it, and a walking player loses 1.5 m/s of distance to it.
- The PS1 fog starts at 2 m and is complete at 15 m (`PS1Settings.fog_near` 2.0 and `fog_far` 15.0, mirrored by the `ps1_fog_near` and `ps1_fog_far` shader globals in `project.godot`).
- The flashlight beam reaches 12 m (`spot_range`) and has a cone angle of 30 degrees (`spot_angle`). In Godot, `spot_angle` is already the half-angle, and `flashlight.gd` documents it as "cone half-angle". Requirement 2 therefore compares against the full `spot_angle` value (user decision 4 below).
- The clue is at x = 52 in the Crew Room (x 47 to 57). The chase starts when the player has closed the note for 2.0 s or has left the Crew Room, so the player is at about x = 57 and the stalker at `Spawn_B1` (x = 29), about 28 m behind. The Exit_Door is at x = 82, about 25 m further east.
- At the chase speed of 3.0 m/s (the earlier value) a walking player reached the door with the stalker about 23 m back, inside the fog, so it was never seen. At 4.0 m/s a walking player reaches the door with the stalker about 13 m back, so it is visible coming out of the fog as the player turns to close the door. The user accepted this (user decision 3 below).

**Design decisions taken by the user (final, not re-asked here):**
1. A catch fades the screen to black and restarts Day 1 with all state reset, using the same restart mechanism as the existing Enter restart. There is no health, no damage, and no combat.
2. The stalker is a tall dark humanoid built from a few primitive meshes with the existing `ps1_surface` shader. No Blender or `.glb` work.
3. There is one scripted chase per run, at 4.0 m/s. It starts 2.0 s after the note is first closed, or when the player leaves the Crew Room, whichever comes first. It ends when the player closes the Exit_Door or when the stalker catches the player.
4. The Lit test uses the full `spot_angle` (30 degrees) as the beam half-angle and `spot_range` (12 m) as the beam reach.
5. The first appearance is always at `Spawn_B1` (29, 0, 0), behind the player. Every later relocation goes behind the player (west, lower x) and never ahead.
6. The Lit_Limit is 0.75 s, a constant.
7. A catch uses its own fade of 1.0 s (a dedicated constant, not `ENDING_FADE_SECONDS`), the audio fades with it through `AudioManager.begin_ending_fade`, and the scene restarts automatically after the fade.
8. Starting values: Catch_Radius 1.2 m, Reappear_Delay 3.0 s, 5 Spawn_Points, Chase_Speed 4.0 m/s, Chase_Start_Delay 2.0 s. All are tuned later by playtest and are named constants.
9. Spawn markers sit only in the main corridors (Corridor_B and Corridor_C), because the Stalker moves with no collision and no path finding.
10. Extra edits approved: a catch overlay and a parameterised prompt and nudge text in `day1_hud.gd` and `day1_hud.tscn`, the spawn markers and the Exit_Door in `day1_level.tscn`, and the hooks in `day1_scene.gd`.
11. The Exit_Door replaces the exit zone as the ending trigger. The player must close it. The ExitZone keeps only the nudge text.
12. The Door_Close has two CC0 sounds and a 2.0 s timeline: the Player shuts the door (close sound when the slab lands), the Stalker hits the door from the other side (bang sound 1.2 s later), and the Ending starts 2.0 s after the press so that the audio fade does not cut the bang. The Stalker ends at the press. This lifts the earlier "no `audio_manager.gd` edit" rule for one addition only (Requirement 15.17).
13. The door must not close on the Player: the Player must stand more than `DOOR_CLEARANCE_M` (0.5 m) beyond the slab (Requirement 15.8).

**Builds on (consumed unchanged):** `ps1-renderer-core`, `ps1-post-process`, `first-person-controller`, `flashlight`, `sunken-ship-day-1`, and `audio-atmosphere`. This spec is game-side only. It adds code and scenes under `game/lost_souls/enemy/`, an Exit_Door script and node, hooks in `day1_scene.gd`, spawn markers and the door in `day1_level.tscn`, small HUD changes, and tests under `game/tests/`. It updates existing tests that triggered the ending through the exit zone. It also commits two CC0 door sounds (`door_close_01.ogg` and `door_bang_01.ogg`, with their `.ogg.import` files) and makes one small addition to `audio_manager.gd` for them (Requirement 15.17), which is the only `audio_manager.gd` edit in this spec. It does not edit `player.gd`, `flashlight.gd`, any other `.ogg` file, or anything under `game/addons/ps1_resurrect/`.

**Schedule note:** the schedule row for 25 to 28 Nov reads "Appears in fog and vanishes when lit. One chase moment." The brief says that when the project is behind schedule, the chase moment is cut first. Requirements 2 to 5 and 11 (appear, vanish, relocate) are therefore the core, and requirements 6, 7, 9, and 10 (chase, catch) are the cut candidates. Requirement 15 (Exit_Door) stays even if the chase is cut, because the Exit_Door is the ending trigger. The traceability is kept so a cut removes whole requirements without touching the core.

**Done when:** after the player reads the note and closes it (or leaves the Crew Room), the stalker appears at the edge of the fog behind the player, walks toward the player with audible footsteps, vanishes within 0.75 s of continuous light plus one frame and reappears behind the player out of the light, catches a stationary player with a fade and a clean restart, and despawns when the player closes the Exit_Door. The door close starts a 2.0 s door sequence (the slab lands with a close sound, the stalker bangs on the door from the other side, then the ending plays), never closes on the Player, leaves no state behind after a restart, and the pure logic is proven by gdUnit4 property and truth-table tests that were written before any scene used them.

## Glossary

- **Stalker**: The enemy node, a `Node3D` in the scene `game/lost_souls/enemy/stalker.tscn` with the thin script `stalker.gd` (`class_name Stalker`). It owns its state and delegates every rule to StalkerLogic.
- **StalkerLogic**: The pure, statically typed, headless module `game/lost_souls/enemy/stalker_logic.gd` (`class_name StalkerLogic extends RefCounted`) with static functions only. It mirrors `InteractMath` and `AudioLogic`.
- **Stalker_State**: One of `DORMANT`, `CHASING`, `RELOCATING`, `CAUGHT`, `ENDED`, defined as `StalkerLogic.State`.
- **Stalker_Event**: One of `CHASE_TRIGGERED`, `LIT_LIMIT_REACHED`, `REAPPEAR_ELAPSED`, `CAUGHT_PLAYER`, `ENDING_STARTED`, defined as `StalkerLogic.Event`.
- **Dormant_State**: The Stalker_State before the chase. The Stalker is not visible and makes no sound.
- **Chase**: The single scripted pursuit of the player, from the Chase_Trigger until the Door_Close or a catch.
- **Note**: The clue text shown by Day1_Hud (`show_clue` and `hide_clue`).
- **First_Close**: The first time the Note is closed after it was opened in a run. Reopening and closing the Note again is not a First_Close.
- **Crew_Room**: The room between x = 47 and x = 57 (z within 4 m of the centreline) that contains the clue at x = 52.
- **Left_Crew_Room**: True when the clue has been found and the Player's x is below 47 or above 57.
- **Chase_Start_Delay**: The seconds between the First_Close and the Chase_Trigger: 2.0 s.
- **Chase_Trigger**: The first moment in a run at which Day1_Scene calls `Stalker.start_chase()`: the First_Close plus the Chase_Start_Delay, or Left_Crew_Room, whichever comes first. A second trigger is ignored.
- **Chase_Speed**: The constant horizontal speed of the Stalker while in `CHASING`, 4.0 m/s.
- **Fog_Far**: The distance at which the PS1 fog is complete, `PS1Settings.fog_far`, 15.0 m by default (`fog_near` is 2.0 m).
- **Beam**: The flashlight cone defined by the `Flashlight_Light` `SpotLight3D`: reach `spot_range` (12 m) and cone half-angle `spot_angle` (30 degrees), measured from the Player camera's forward direction.
- **Light_On**: True while the `Flashlight_Light` node's `visible` property is true. The Stalker observes this property and never edits `flashlight.gd`.
- **Lit**: True when Light_On is true, the Stalker's Lit_Point is within the Beam reach, and the Stalker's Lit_Point is within the Beam half-angle of the camera forward. No physics raycast is used, so walls do not block light. This is an accepted limitation.
- **Lit_Point**: The world position of the Stalker used for the Lit test: the Stalker origin raised by 1.2 m.
- **Lit_Timer**: The seconds of continuous Lit accumulated by the Stalker. It resets to 0 when the Stalker is not Lit.
- **Lit_Limit**: The Lit_Timer value at which the Stalker relocates: 0.75 s.
- **Relocation**: The sequence of vanishing, staying hidden for the Reappear_Delay, and reappearing at a Spawn_Point behind the Player.
- **Reappear_Delay**: The seconds the Stalker stays hidden and silent during a Relocation: 3.0 s.
- **Spawn_Point**: One candidate world position for appearing, the position of a `Marker3D` in the group `stalker_spawn`.
- **First_Spawn_Point**: The one Spawn_Point that is also in the group `stalker_first_spawn`: `Spawn_B1` at (29, 0, 0).
- **Behind**: West of the Player, which means a candidate x that is less than the Player x. The Main_Route runs along +X, so west is behind the Player.
- **Min_Spawn_Distance**: The smallest horizontal distance from the Player at which a Spawn_Point is eligible: 15.0 m, equal to Fog_Far.
- **Farthest_West_Fallback**: The rule that `choose_relocation` returns the candidate with the smallest x when no candidate is eligible.
- **Corridor_B**: The corridor segment between x = 27 and x = 47 on the centreline z = 0.
- **Corridor_C**: The corridor segment between x = 57 and x = 82 on the centreline z = 0.
- **Doorway_Clamp**: The limit of 0.9 m on the z of the chase target while the Stalker is in Corridor_B or Corridor_C.
- **Main_Route**: The straight route along +X from the Player start (x = 2) to the Exit_Chamber (x = 90), made of corridors, the Atrium, the Crew_Room, and the Exit_Chamber, with side rooms branching off it.
- **Exit_Chamber**: The room between x = 82 and x = 90, 6 m wide, that contains the ExitZone.
- **Exit_Door**: The `ExitDoor` node (`class_name ExitDoor`, script `exit_door.gd`) at the boundary between Corridor_C and the Exit_Chamber, at x = 82.
- **Door_Close**: The moment the Player's `interact` press closes the Exit_Door under Requirement 15 (time 0.0 of the Door_Timeline).
- **Door_Clearance**: The distance `DOOR_CLEARANCE_M` of 0.5 m that the Player's x must exceed beyond the door x before the Exit_Door may close. The Player capsule radius is 0.4 m and the Slab is 0.1 m thick, so a Player at x greater than 82.5 is clear of the slab.
- **Door_Timeline**: The scripted sequence after a Door_Close: t 0.0 press, t `DOOR_CLOSE_S` (0.4 s) slab lands and the close sound plays, t `DOOR_CLOSE_S` + `DOOR_BANG_DELAY_S` (1.6 s) the bang sound plays, t `DOOR_ENDING_DELAY_S` (2.0 s) the Ending starts.
- **Door_Clock**: The seconds since the Door_Close, a `float` field of Day1_Scene advanced only with `delta`.
- **Close_Emitter**: The passive `CloseEmitter` `AudioStreamPlayer3D` child of the Exit_Door, at world (82, 1.5, 0), on the chamber side.
- **Bang_Emitter**: The passive `BangEmitter` `AudioStreamPlayer3D` child of the Exit_Door, at world (81.5, 1.5, 0), on the corridor side, where the Stalker is.
- **Door_Cues**: The two new AudioManager cue slots `door_close` (`door_close_01.ogg`, 1.3 s) and `door_bang` (`door_bang_01.ogg`, 3.2 s), both on the SFX bus.
- **Open_Pose**: The pose of the Exit_Door's Slab before the Door_Close: Slab local y 4.0 (`CLOSED_Y` 1.5 plus `OPEN_LIFT_M` 2.5), so the Slab spans world y 2.5 to 5.5 and its bottom edge hangs 0.5 m below the ceiling underside (y 3.0). Requirement 17 replaces the earlier lift of 3.1 m.
- **Hazard_Band**: The `HazardBand` `MeshInstance3D`, a child of the Slab, 0.2 m tall, along the Slab's bottom edge, with diagonal yellow and near-black stripes from a small generated PNG on the `ps1_surface` shader.
- **Door_Frame**: The visual-only `Frame` `Node3D` under the Exit_Door with the three `MeshInstance3D` nodes `JambL`, `JambR`, and `Lintel`, in the dark rust Rust_Material.
- **Rust_Material**: The new `ShaderMaterial` on the `ps1_surface` shader with a dark rust `albedo_color` of (0.28, 0.14, 0.09), used only by the Door_Frame.
- **Door_Lamp**: The `DoorLamp` `OmniLight3D`, a dim red light above the Exit_Door on the Corridor_C side, with no shadow.
- **Light_Budget**: The largest number of `OmniLight3D` nodes whose range reaches one `MeshInstance3D`. The Compatibility renderer lights each mesh with a limited number of lights (about 8), so the Door_Lamp must keep every nearby mesh at 6 or fewer.
- **ExitZone**: The existing `Area3D` in the group `exit_zone` in the Exit_Chamber. It no longer starts the Ending and only shows the exit nudge.
- **Catch_Radius**: The horizontal distance at or below which the Stalker catches the Player: 1.2 m.
- **Catch_Fade**: The fade of the screen to opaque black over 1.0 s after a catch, together with the audio fade, followed by an automatic restart.
- **Day1_Scene**: The top-level controller `game/lost_souls/level/day1_scene.gd`.
- **Day1_Hud**: The HUD `game/lost_souls/ui/day1_hud.gd` (`class_name Day1Hud`).
- **Ending**: The existing Day 1 ending guarded by the `_ended` latch in Day1_Scene. It now starts only through the Door_Close, `DOOR_ENDING_DELAY_S` (2.0 s) after the press.
- **Stalker_Placeholder**: The existing inert `StalkerPlaceholder` `Marker3D` at (38, 0, 1) in Corridor B of `day1_level.tscn`.
- **Footstep_Emitter**: The existing passive `StalkerStepEmitter` `AudioStreamPlayer3D` (group `stalker_step_emitter`), a child of the Stalker_Placeholder.
- **AudioManager**: The existing audio autoload, consumed through `set_stalker_speed`, `get_stalker_speed`, `play_stalker_demo`, `begin_ending_fade`, and the new `play_door_close` and `play_door_bang` (Requirement 15.17).
- **Stalker_Speed**: The value held by `AudioManager.get_stalker_speed()`.
- **GameState**: The existing progress autoload, consumed through `clue_found` and `mark_clue_found`.
- **Player**: The existing `Player` (`CharacterBody3D`) with `Camera3D` under `PitchPivot`.

## Requirements

### Requirement 1: Pure stalker logic module

**User Story:** As a developer who relies on tests, I want every stalker rule as a pure function, so that gdUnit4 proves the rules before any scene uses them.

#### Acceptance Criteria

1. THE StalkerLogic SHALL be a statically typed `class_name StalkerLogic extends RefCounted` in `game/lost_souls/enemy/stalker_logic.gd` that contains only static functions, two enums, and constants.
2. THE StalkerLogic SHALL provide `is_lit(light_on: bool, cam_pos: Vector3, cam_forward: Vector3, enemy_pos: Vector3, beam_range: float, beam_half_angle_deg: float) -> bool`.
3. THE StalkerLogic SHALL provide `advance_lit_timer(timer: float, delta: float, lit: bool) -> float`.
4. THE StalkerLogic SHALL provide `should_relocate(timer: float, limit: float) -> bool`.
5. THE StalkerLogic SHALL provide `step_toward(pos: Vector3, target: Vector3, speed: float, delta: float) -> Vector3`.
6. THE StalkerLogic SHALL provide `is_caught(pos: Vector3, player_pos: Vector3, catch_radius: float) -> bool`.
7. THE StalkerLogic SHALL provide `choose_relocation(candidates: Array[Vector3], cam_pos: Vector3, cam_forward: Vector3, min_distance: float, beam_range: float, beam_half_angle_deg: float, roll: float) -> int`.
8. THE StalkerLogic SHALL provide `choose_first_spawn(markers: Array[Vector3], preferred_index: int, player_pos: Vector3, min_distance: float) -> int`.
9. THE StalkerLogic SHALL provide `chase_target(stalker_pos: Vector3, player_pos: Vector3) -> Vector3`.
10. THE StalkerLogic SHALL provide `has_left_crew_room(clue_found: bool, player_x: float) -> bool` and `should_start_chase(first_close_elapsed: float, left_crew_room: bool, already_started: bool) -> bool`.
11. THE StalkerLogic SHALL provide `can_close_door(clue_found: bool, player_x: float, door_x: float, stalker_caught: bool, targetable: bool, door_closed: bool, ended: bool) -> bool`, which applies `DOOR_CLEARANCE_M` internally (Requirement 15.8).
12. THE StalkerLogic SHALL provide `next_state(state: int, event: int) -> int` for the Stalker_State transition table.
13. THE StalkerLogic functions SHALL read only their parameters, depend on no scene node, Input Map, autoload, clock, or random state, and return identical outputs for identical inputs.
14. THE StalkerLogic SHALL define every function in fewer than 40 lines of statically typed GDScript.
15. THE StalkerLogic SHALL be tested by passing gdUnit4 tests before any scene script calls it.
16. THE StalkerLogic SHALL define the named constants `LIT_LIMIT_S` (0.75), `CHASE_SPEED` (4.0), `CATCH_RADIUS_M` (1.2), `REAPPEAR_DELAY_S` (3.0), `SPAWN_MIN_DISTANCE_M` (15.0), `BEAM_RANGE_M` (12.0), `BEAM_HALF_ANGLE_DEG` (30.0), `CATCH_FADE_S` (1.0), `LIT_POINT_HEIGHT_M` (1.2), `CHASE_START_DELAY_S` (2.0), `CREW_ROOM_MIN_X` (47.0), `CREW_ROOM_MAX_X` (57.0), `CORRIDOR_B_MIN_X` (27.0), `CORRIDOR_B_MAX_X` (47.0), `CORRIDOR_C_MIN_X` (57.0), `CORRIDOR_C_MAX_X` (82.0), `DOORWAY_Z_LIMIT_M` (0.9), and `DOOR_CLEARANCE_M` (0.5), so that the playtest tuning edits one place.

### Requirement 2: Lit detection

**User Story:** As a player, I want the soul-light to affect the stalker only when I actually point a lit beam at it, so that the light feels like a fair, learnable tool.

#### Acceptance Criteria

1. IF `light_on` is false, THEN THE `is_lit` function SHALL return false for every position and direction.
2. WHEN `light_on` is true, THE `is_lit` function SHALL return true if and only if the distance from `cam_pos` to `enemy_pos` is at most `beam_range` and the angle between `cam_forward` and the direction from `cam_pos` to `enemy_pos` is at most `beam_half_angle_deg`.
3. WHEN `enemy_pos` equals `cam_pos` and `light_on` is true, THE `is_lit` function SHALL return true, matching `InteractMath.is_targetable` for the zero direction.
4. WHEN `cam_forward` is the zero vector and `light_on` is true, THE `is_lit` function SHALL reduce to the range test.
5. THE `is_lit` function SHALL normalize `cam_forward` internally, so a caller need not pre-normalize.
6. THE `is_lit` function SHALL use no physics raycast, so walls do not block the light, and THE spec SHALL record this as an accepted limitation.
7. THE Stalker SHALL read Light_On from the `visible` property of the `Flashlight_Light` `SpotLight3D`, SHALL read the beam range and the full beam angle (used as the half-angle) from `spot_range` and `spot_angle` of the same node, and SHALL read the camera position and forward from the Player's `Camera3D`.
8. IF the `Flashlight_Light` node or the camera cannot be resolved, THEN THE Stalker SHALL treat itself as never Lit and raise no error.

### Requirement 3: Lit timer and guaranteed relocation

**User Story:** As a player, I want the stalker to vanish soon after I light it, so that the light is a dependable defence rather than a gamble.

#### Acceptance Criteria

1. WHEN `lit` is true, THE `advance_lit_timer` function SHALL return the timer plus the delta, with a negative `delta` treated as 0.
2. WHEN `lit` is false, THE `advance_lit_timer` function SHALL return 0.0.
3. THE `advance_lit_timer` function SHALL return a value that is never negative, including for a negative `timer` input.
4. IF `timer` is at most 0, THEN THE `should_relocate` function SHALL return false for every `limit`.
5. WHEN `timer` is greater than 0, THE `should_relocate` function SHALL return true if and only if `timer` is at least `limit`.
6. THE Lit_Limit SHALL be 0.75 s, so that relocation lands inside 1.0 s for any frame time up to 0.25 s.
7. WHILE the Stalker is in `CHASING` and Lit, THE Stalker SHALL advance the Lit_Timer by `delta` every frame.
8. WHEN the Stalker is in `CHASING` and `should_relocate` returns true, THE Stalker SHALL vanish in the same frame and enter `RELOCATING`.
9. WHILE the Stalker is continuously Lit, THE Stalker SHALL relocate no later than the Lit_Limit plus one frame after the first Lit frame, which is inside 1.0 s whenever the frame time is at most 0.25 s (the steering property "the enemy always relocates within 1 second of continuous light").
10. WHILE the Stalker is not Lit, THE Stalker SHALL never relocate because of light, however long it stays unlit.
11. WHEN the Stalker stops being Lit before the Lit_Limit, THE Stalker SHALL reset the Lit_Timer to 0.
12. WHEN the Stalker enters `RELOCATING` or `DORMANT`, THE Stalker SHALL hold the Lit_Timer at 0.

### Requirement 4: Spawn selection behind the player

**User Story:** As a player, I want the stalker to appear and reappear behind me and out of my light, so that the light pushes it back and never blocks my run to the door.

#### Acceptance Criteria

1. THE `choose_relocation` function SHALL treat a candidate as eligible if and only if its x is less than the x of `cam_pos`, its horizontal distance from `cam_pos` is at least `min_distance`, and the candidate is outside the Beam (the same distance and angle test as `is_lit` with the light taken as on).
2. WHEN at least one candidate is eligible, THE `choose_relocation` function SHALL return the original array index of the eligible candidate selected by `roll`, where the eligible candidates keep their array order and the selected position is the floor of the clamped `roll` times the eligible count, limited to the last eligible candidate.
3. IF `candidates` is not empty and no candidate is eligible, THEN THE `choose_relocation` function SHALL return the index of the candidate with the smallest x (the Farthest_West_Fallback), and the lowest index among candidates with equal x.
4. IF `candidates` is empty, THEN THE `choose_relocation` function SHALL return -1.
5. THE `choose_relocation` function SHALL clamp `roll` to [0, 1] before use, SHALL treat a NaN `roll` as 0, and SHALL return identical results for identical inputs.
6. WHEN at least one candidate is eligible, THE `choose_relocation` function SHALL never return the index of a candidate with an x at or above the x of `cam_pos`, a candidate closer than `min_distance`, or a candidate inside the Beam.
7. THE level SHALL provide 5 Spawn_Points as `Marker3D` nodes in the group `stalker_spawn`, and THE Stalker SHALL read them once at chase start.
8. THE Min_Spawn_Distance SHALL be 15.0 m, equal to Fog_Far, so that no Stalker appears inside the fog-complete distance.
9. IF `choose_relocation` returns -1 when the Stalker needs a position, THEN THE Stalker SHALL stay hidden and silent and retry on the next frame, with no error.
10. WHILE no Spawn_Point exists in the group `stalker_spawn`, THE Stalker SHALL remain in `DORMANT` and raise one warning.
11. THE Spawn_Points SHALL sit only on the centrelines (z = 0, y = 0) of Corridor_B (`Spawn_B1` at x 29 and `Spawn_B2` at x 36) and Corridor_C (`Spawn_C1` at x 62, `Spawn_C2` at x 70, and `Spawn_C3` at x 78), and no Spawn_Point SHALL sit in a side room, the Atrium, the Crew_Room, or the Exit_Chamber, because the Stalker moves without collision.
12. THE level SHALL put `Spawn_B1` alone in the group `stalker_first_spawn`, and no Spawn_Point SHALL have a special role other than membership in `stalker_spawn`.
13. WHEN the Chase starts, THE Stalker SHALL choose the first position through `choose_first_spawn`, passing the index of the First_Spawn_Point within the Spawn_Points as `preferred_index`.
14. IF `preferred_index` names a marker whose horizontal distance from `player_pos` is at least `min_distance`, THEN THE `choose_first_spawn` function SHALL return `preferred_index`.
15. IF `preferred_index` is out of range or names a marker closer than `min_distance`, THEN THE `choose_first_spawn` function SHALL return the index of the nearest marker with an x less than the x of `player_pos` and a horizontal distance of at least `min_distance`, nearest meaning the greatest x, and the lowest index on equal x.
16. IF no marker has an x less than the x of `player_pos` and a horizontal distance of at least `min_distance`, THEN THE `choose_first_spawn` function SHALL return the index of the marker with the greatest horizontal distance from `player_pos`, and the lowest index on a tie.
17. IF `markers` is empty, THEN THE `choose_first_spawn` function SHALL return -1.
18. WHERE `min_distance` is smaller than `beam_range`, THE `choose_relocation` function SHALL reject a candidate that passes the distance and Behind tests but lies inside the Beam.
19. THE shipped Spawn_Points SHALL leave at least one eligible candidate for a Player standing at any x from 44 to 90 on the centreline z = 0, so that the Farthest_West_Fallback is never used on that stretch.
20. WHILE the Player stands at an x below 44, THE shipped Spawn_Points SHALL make `choose_relocation` return the index of `Spawn_B1`, the farthest-west marker.

### Requirement 5: Appears in the fog, dormant before the chase

**User Story:** As a player, I want the stalker to first show up as a shape dissolving in the fog, so that I fear what I cannot see rather than see a monster pop into view.

#### Acceptance Criteria

1. WHEN the Day 1 scene starts, THE Stalker SHALL be in `DORMANT`, with its `visible` property false and its meshes not drawn.
2. WHILE the Stalker is in `DORMANT`, `RELOCATING`, or `ENDED`, THE Stalker SHALL be hidden (`visible` false).
3. WHILE the Stalker is in `CHASING` or `CAUGHT`, THE Stalker SHALL be shown (`visible` true), and in `CAUGHT` it SHALL stay frozen in view during the Catch_Fade.
4. WHEN the Stalker appears at the Chase_Trigger, THE Stalker SHALL be placed at the Spawn_Point chosen by `choose_first_spawn`, and WHEN the Stalker reappears, THE Stalker SHALL be placed at the Spawn_Point chosen by `choose_relocation` with a `min_distance` of Min_Spawn_Distance (15.0 m), so that the Stalker is at or beyond the fog-complete distance whenever the Behind rule has an eligible marker.
5. THE Stalker meshes SHALL use a `ShaderMaterial` built on the existing `ps1_surface` shader and the existing `gray_box_albedo.png` texture, so that the PS1 fog dissolves the Stalker with distance (starting at 2 m and complete at 15 m by default).
6. WHERE the Day 1 scene's PS1 fog is toggled off through the existing quirk key, THE Stalker SHALL keep the same Min_Spawn_Distance.
7. THE Stalker SHALL define Min_Spawn_Distance as the one named constant `StalkerLogic.SPAWN_MIN_DISTANCE_M` and SHALL NOT read `PS1Settings` at runtime, and a test SHALL assert that the Day 1 scene's `fog_far` does not exceed the constant.

### Requirement 6: The single chase trigger

**User Story:** As a player, I want the chase to begin shortly after I finish the note or when I walk out of the room, so that I am never caught while reading and the discovery still feels like the moment the ship notices me.

#### Acceptance Criteria

1. WHEN the Note is closed for the first time after it was opened, THE Day1_Scene SHALL record the First_Close and start counting `first_close_elapsed` from 0.0 with `delta`.
2. WHEN the Note is reopened and closed again after the First_Close, THE Day1_Scene SHALL leave `first_close_elapsed` unchanged.
3. WHEN the Note is opened, THE Day1_Scene SHALL start no Chase.
4. THE `should_start_chase` function SHALL return false when `already_started` is true, whatever the other inputs.
5. WHEN `already_started` is false and `left_crew_room` is true, THE `should_start_chase` function SHALL return true.
6. WHEN `already_started` is false and `left_crew_room` is false, THE `should_start_chase` function SHALL return true if and only if `first_close_elapsed` is at least `CHASE_START_DELAY_S` (2.0), and a negative or NaN `first_close_elapsed` (the Note was never closed) SHALL return false.
7. THE `has_left_crew_room` function SHALL return true if and only if `clue_found` is true and `player_x` is less than `CREW_ROOM_MIN_X` or greater than `CREW_ROOM_MAX_X`, so that leaving the room to the west or to the east counts and a Player standing on x = 47 or x = 57 is still inside.
8. WHILE the Chase has not started, THE Day1_Scene SHALL evaluate `should_start_chase` every frame with the delta-driven `first_close_elapsed`, the result of `has_left_crew_room` for the Player's x, and its own `_chase_started` latch.
9. WHEN `should_start_chase` returns true, THE Day1_Scene SHALL latch `_chase_started` and call `Stalker.start_chase()` exactly once.
10. THE Stalker SHALL latch its own `chase_started` flag on the first `start_chase()` call and SHALL ignore every later call, so that a second trigger starts no second Chase.
11. IF the clue is never found, THEN THE Day1_Scene SHALL never start the Chase, because `first_close_elapsed` stays unset and `has_left_crew_room` stays false.
12. THE Day1_Scene SHALL start the Chase through no signal of `GameState`, and THE Stalker SHALL connect to no `GameState` signal.
13. WHEN the Chase has been triggered, THE Stalker SHALL move from `DORMANT` to `CHASING` once, at the Spawn_Point chosen under Requirement 4.13.
14. THE Day1_Scene SHALL leave the existing `_handle_interact_press` body, the `mark_clue_found` call, and the clue HUD unaltered.
15. WHILE the Stalker is in `DORMANT` and the chase has not been triggered, THE Stalker SHALL react to the Player and the flashlight in no way.
16. WHILE the Ending has fired or a catch is latched, THE Day1_Scene SHALL not start the Chase.

### Requirement 7: Chase movement

**User Story:** As a player, I want the stalker to walk toward me at a speed that makes the run to the door tense but possible, so that the chase is frightening but fair.

#### Acceptance Criteria

1. WHILE the Stalker is in `CHASING`, THE Stalker SHALL move at the Chase_Speed of 4.0 m/s, scaled by `delta` every frame, toward the target returned by `chase_target`.
2. THE `step_toward` function SHALL move `pos` toward `target` on the horizontal plane by `speed` times `delta` metres and SHALL keep the `y` component of `pos`.
3. THE `step_toward` function SHALL never overshoot the target, and SHALL return the target horizontal position when the remaining horizontal distance is at most `speed` times `delta`.
4. THE `step_toward` function SHALL never increase the horizontal distance to the target.
5. IF `speed` is at most 0, `delta` is at most 0, or `pos` already equals `target` horizontally, THEN THE `step_toward` function SHALL return `pos` unchanged.
6. THE Chase_Speed SHALL be greater than the Player walk speed of 2.5 m/s and at most the Player sprint speed of 4.0 m/s, so that a sprinting Player keeps the gap and never widens it.
7. WHEN the x of `stalker_pos` is from `CORRIDOR_B_MIN_X` to `CORRIDOR_B_MAX_X` or from `CORRIDOR_C_MIN_X` to `CORRIDOR_C_MAX_X`, both ends included, THE `chase_target` function SHALL return `player_pos` with its z clamped to between -`DOORWAY_Z_LIMIT_M` and `DOORWAY_Z_LIMIT_M`.
8. WHEN the x of `stalker_pos` is outside both corridor ranges, THE `chase_target` function SHALL return `player_pos` unchanged.
9. THE `chase_target` function SHALL return the x and y of `player_pos` unchanged in every case, and SHALL return identical outputs for identical inputs.
10. THE Stalker SHALL record as an accepted limitation that inside the Atrium, the Crew_Room, and the Exit_Chamber (open boxes) the straight line to the Player can cut a wall corner and a side-room bulkhead.
11. IF the Stalker is never Lit and the Player stands still, THEN THE Stalker SHALL reach the Catch_Radius within a time bounded by the straight-line distance divided by the Chase_Speed.
12. THE Stalker SHALL use no thread and no physics body to move.
13. THE Stalker SHALL contain no `CollisionObject3D`, so that it neither blocks the Player nor triggers the existing exit and Atrium `Area3D` zones.

### Requirement 8: Stalker state machine

**User Story:** As a developer, I want the Stalker states to change through one tested table, so that the scene script contains no hidden transitions.

#### Acceptance Criteria

1. THE `next_state` function SHALL return `CHASING` for the pair (`DORMANT`, `CHASE_TRIGGERED`).
2. THE `next_state` function SHALL return `RELOCATING` for the pair (`CHASING`, `LIT_LIMIT_REACHED`).
3. THE `next_state` function SHALL return `CHASING` for the pair (`RELOCATING`, `REAPPEAR_ELAPSED`).
4. THE `next_state` function SHALL return `CAUGHT` for the pair (`CHASING`, `CAUGHT_PLAYER`).
5. THE `next_state` function SHALL return `ENDED` for the pair (`state`, `ENDING_STARTED`) for every state except `CAUGHT`, and SHALL return `CAUGHT` for the pair (`CAUGHT`, `ENDING_STARTED`).
6. THE `next_state` function SHALL return `ENDED` for the pair (`ENDED`, `CAUGHT_PLAYER`) and every other pair with `ENDED` as the state, so that a catch after the Door_Close is ignored.
7. THE `next_state` function SHALL return the input state unchanged for every pair not named in criteria 1 to 6, so that `CAUGHT` and `ENDED` are absorbing and a catch while `RELOCATING` or `DORMANT` is ignored.
8. THE Stalker SHALL change its state only through `next_state`.
9. WHEN the Stalker leaves `CHASING` for any state, THE Stalker SHALL set the AudioManager Stalker_Speed to 0.
10. WHEN the Stalker enters `CHASING`, THE Stalker SHALL set the AudioManager Stalker_Speed to the Chase_Speed.
11. THE Stalker SHALL send the `ENDING_STARTED` event only from the Door_Close, through `Stalker.end_chase()`, called by Day1_Scene at the press (time 0.0 of the Door_Timeline), not when the Ending starts.

### Requirement 9: Catch, fade to black, and restart

**User Story:** As a player, I want a catch to end the attempt with a clean fade and a fresh start, so that failure is quick and never leaves the game in a broken state.

#### Acceptance Criteria

1. THE `is_caught` function SHALL return true if and only if the horizontal distance between `pos` and `player_pos` is at most `catch_radius` and `catch_radius` is at least 0.
2. IF `catch_radius` is negative, THEN THE `is_caught` function SHALL return false.
3. WHILE the Stalker is in `CHASING`, WHEN `is_caught` returns true, THE Stalker SHALL emit a `caught` signal exactly once and enter `CAUGHT`.
4. WHEN Day1_Scene receives the `caught` signal and the Ending has not fired, THE Day1_Scene SHALL latch a caught flag, disable the Player the same way the Ending does (`process_mode` set to `Node.PROCESS_MODE_DISABLED`), release the mouse, hide the interact prompt and the clue, and start the Catch_Fade.
5. THE Catch_Fade SHALL fade a full-screen black overlay in Day1_Hud from fully transparent to fully opaque over the 1.0 s of `StalkerLogic.CATCH_FADE_S`, passed to the HUD by Day1_Scene as a parameter, using the same tween pattern as `show_ending`.
6. WHEN the Catch_Fade completes, THE Day1_Scene SHALL restart the scene automatically through `get_tree().reload_current_scene()`, with no key press needed.
7. WHEN the restarted Day1_Scene runs `_ready`, THE Day1_Scene SHALL call `GameState.reset()`, `AudioManager.reset()`, and `AudioManager.start()`, restoring every audio bus (the existing reset rules for a mid-fade reset apply).
8. THE Day1_Scene SHALL fire the catch handling at most once per run through a latch, so that a second `caught` signal starts no second fade and no second restart.
9. IF the Ending has already fired, THEN THE Day1_Scene SHALL ignore a `caught` signal and start no Catch_Fade and no restart.
10. WHEN a catch has been latched, THE Day1_Scene SHALL refuse the Door_Close, so that the Ending does not fire during the Catch_Fade.
11. THE catch SHALL involve no health, no damage value, and no combat state.
12. WHEN a catch starts, THE Day1_Scene SHALL call `AudioManager.begin_ending_fade` with `StalkerLogic.CATCH_FADE_S`, so that the Ambience and SFX buses fade with the screen and the footsteps stop.
13. IF the Day1_Scene is freed before the Catch_Fade completes, THEN THE Day1_Scene SHALL request no restart.

### Requirement 10: Ending interaction and clean restart state

**User Story:** As a player, I want the stalker gone when I close the door and fully fresh when I restart, so that neither a win nor a loss carries haunted state into the next run.

#### Acceptance Criteria

1. WHEN the Door_Close happens, THE Day1_Scene SHALL tell the Stalker to end at the press, and THE Stalker SHALL enter `ENDED`, hide itself, set the AudioManager Stalker_Speed to 0 if it was chasing, and never emit `caught` again, including during the wait before the Ending.
2. WHEN the Player presses Enter after the Ending or after a catch restart, THE restarted scene SHALL begin with the Stalker in `DORMANT`, the Lit_Timer at 0, the `chase_started` latch cleared, the Day1_Scene chase-start counter unset, the Exit_Door open, the Stalker hidden, and the Stalker_Speed at 0.
3. THE Stalker state SHALL live in the Stalker node and in the Day 1 scene only, and THE spec SHALL add no autoload (the project keeps exactly the two autoloads `GameState` and `AudioManager`).
4. THE Stalker SHALL create no state in `GameState` or `AudioManager`, and THE Stalker SHALL use only their public API.
5. WHEN the scene is freed and re-instantiated, THE AudioManager hooks SHALL handle the freed Stalker safely, with no typed parameter receiving a freed instance and no error.
6. THE Stalker SHALL advance its Lit_Timer, its Reappear_Delay countdown, and its movement with `delta`, THE Day1_Scene SHALL advance `first_close_elapsed` and the Door_Clock with `delta`, and none of them SHALL use a real-time clock or a `SceneTreeTimer`.
7. WHILE the Stalker is in `ENDED` or `CAUGHT`, THE Stalker SHALL perform no movement, no light check, and no catch check.

### Requirement 11: Footsteps and the Atrium demo

**User Story:** As a player, I want to hear the stalker walk and stop, so that sound warns me before I see it and silence tells me it has gone.

#### Acceptance Criteria

1. THE Stalker footsteps SHALL be the only footsteps in the game, played by the existing Footstep_Emitter through the AudioManager cadence, with no new footstep cue and no edit to any existing `.ogg` file, and the only `audio_manager.gd` edit in this spec SHALL be the door addition of Requirement 15.17.
2. WHILE the Stalker is in `CHASING`, THE Stalker SHALL move the Footstep_Emitter with itself by setting the Stalker_Placeholder to the Stalker's global position every frame, and THE level SHALL keep exactly one Footstep_Emitter.
3. THE Stalker SHALL call `AudioManager.set_stalker_speed` only on a state change and SHALL NOT call it every frame, so that the one-time Atrium demo is never cancelled by a per-frame call.
4. WHILE the Stalker is in `DORMANT`, `RELOCATING`, `CAUGHT`, or `ENDED`, THE Stalker SHALL leave the Stalker_Speed at 0, except for the Atrium demo.
5. WHEN the Player enters the Atrium trigger for the first time, THE Day1_Scene SHALL keep calling `AudioManager.play_stalker_demo()` unchanged, as foreshadowing, from the position the Stalker_Placeholder has at that time.
6. WHEN the Stalker enters `RELOCATING`, THE Stalker SHALL stop its footsteps within one frame, and THE Stalker SHALL move the Footstep_Emitter to the new Spawn_Point only when the Stalker reappears, before the Stalker_Speed becomes greater than 0 again.
7. THE Stalker SHALL leave the existing audio smoke-test expectations intact, apart from the ending trigger changed under Requirement 16 (a dormant Stalker keeps the Stalker_Speed at 0 and the timer count unchanged at scene start).
8. IF the `stalker_step` cue is missing, THEN THE Stalker SHALL keep chasing silently with no error.
9. WHILE the Stalker is in `CHASING`, THE Stalker_Speed SHALL equal the Chase_Speed (greater than 0), and WHILE the Stalker is in `DORMANT` (outside the Atrium demo), `RELOCATING`, `CAUGHT`, or `ENDED`, THE Stalker_Speed SHALL be 0, so that footsteps are audible before any catch can occur.
10. WHILE the Stalker is in `DORMANT`, THE Stalker SHALL leave the Stalker_Placeholder at its level position (38, 0, 1), so that the Atrium demo plays from the same spot as before this spec.
11. THE footstep cadence at the Chase_Speed of 4.0 m/s is settled: `AudioLogic.step_interval(4.0, 1.6, 0.4, 2.0)` is 0.40 s per step, exactly the `STEP_MIN_S` clamp against a 1.64 s step file, so each step restarts the player and clips the previous echo tail. The user listened to this cadence and approved it, and THE spec SHALL NOT change `STEP_STRIDE_M`, `STEP_MIN_S`, `STEP_MAX_S`, `DEMO_SPEED`, or any existing cue, and SHALL NOT edit any existing `.ogg` file. The only `audio_manager.gd` edit in this spec is the door addition of Requirement 15.17.

### Requirement 12: Stalker form

**User Story:** As a player, I want the stalker to read as a tall dark shape in the fog, so that it is scary without a detailed model.

#### Acceptance Criteria

1. THE Stalker scene SHALL build the body from primitive meshes only: boxes for the torso, arms, and legs, and a sphere or capsule for the head.
2. THE Stalker SHALL be taller than the Player camera height, with a total height of between 2.2 m and 2.8 m.
3. THE Stalker meshes SHALL use a `ShaderMaterial` built on the existing `ps1_surface` shader with a dark colour and require no new texture, no Blender file, and no `.glb` file.
4. THE Stalker meshes SHALL be subdivided or small enough that vertex snapping and affine warping stay visible, and the final look SHALL be judged by the user's eye check.
5. THE Stalker SHALL add no `Light3D` node and cast no shadow, so that the number of lights per mesh stays within Compatibility renderer limits.
6. THE Stalker SHALL contain no more than 12 `MeshInstance3D` nodes.

### Requirement 13: Scene wiring and constraints

**User Story:** As a developer, I want the stalker wired in through small, separate hooks, so that the existing interact, ending, capture, and audio logic stays untouched.

#### Acceptance Criteria

1. THE Day1_Scene SHALL instantiate `stalker.tscn` under `content_root()` inside `_resolve_nodes`, before `_bind_audio` runs.
2. THE Day1_Scene SHALL bind the Stalker through a separate `_bind_stalker` method that passes the Player, the camera, the `Flashlight_Light` node, and the Stalker_Placeholder, and SHALL add only hooks for the chase start, the Door_Close and the Door_Clock, the `caught` signal, and the caught and door-closed latch guards in `_input`, `_update_interact`, and the exit zone handler.
3. THE Day1_Scene SHALL leave `_handle_interact_press`, `_run_ending` (entirely, with no added line), `_capture_mouse`, and the existing `_bind_audio` logic unaltered, apart from the hook calls named in this requirement.
4. THE Stalker SHALL communicate through signals where practical: a `caught` signal toward Day1_Scene and a `closed` signal from the Exit_Door.
5. THE Stalker SHALL cache no reference to a node of another scene without validating it with `is_instance_valid` before each use.
6. THE Stalker code SHALL use static typing everywhere, functions under 40 lines, `@onready` for node references, an underscore prefix for private members, and no `get_node` call in `_process`.
7. THE Stalker SHALL read no hardcoded key, and THE spec SHALL add no Input Map action, because the Door_Close uses the existing `interact` action.
8. THE spec SHALL NOT edit `player.gd`, `flashlight.gd`, any existing `.ogg` file, or any file under `game/addons/ps1_resurrect/`, and the only `audio_manager.gd` edit in this spec SHALL be the door addition of Requirement 15.17 (two cue slots and two methods, with every existing constant, cue, and method unchanged).
9. THE Stalker SHALL run in the single-threaded web export without server headers, with no thread, and SHALL make no network call.
10. THE spec SHALL change `day1_level.tscn` only by adding the Spawn_Point marker nodes, adding the Exit_Door node with its Slab, Close_Emitter, and Bang_Emitter children, and moving the group `stalker_first_spawn` to `Spawn_B1`, and SHALL change `day1_hud.gd` and `day1_hud.tscn` only by adding the Catch_Fade overlay and its methods, a text parameter on `show_prompt`, and a text parameter on `show_exit_nudge`.
11. THE spec SHALL change `game_state_logic.gd` at most in the doc comment of `can_end`, and SHALL leave its behaviour unchanged.
12. THE spec SHALL add the two sound files `game/lost_souls/audio/door_close_01.ogg` (1.3 s) and `game/lost_souls/audio/door_bang_01.ogg` (3.2 s), both CC0 by rubberduck ("100 CC0 metal and wood SFX", from `metal_slam_01` and `wood_slam_03`) and processed with Python (numpy, scipy, soundfile), credited in `game/lost_souls/audio/CREDITS.md` (two rows already written, not edited by this spec) and disclosed in `docs/kiro-usage.md` (handled by the orchestrator), and the user SHALL confirm the licence on the source page.
13. THE two new `.ogg.import` files SHALL keep `loop=false`, because both sounds are one-shots, and THE spec SHALL commit the `.ogg.import` files that Godot creates together with the two `.ogg` files.

### Requirement 14: Verification

**User Story:** As a developer, I want each requirement verified by the right kind of check, so that the tests prove the rules and the user's eyes and ears judge the feel.

#### Acceptance Criteria

1. THE test suite SHALL include a gdUnit4 property test of the steering rule "the enemy always relocates within 1 second of continuous light", using a fuzzer with a fixed seed of 42 and at least 500 iterations: for any sequence of frame deltas of at most 0.25 s with the Stalker continuously Lit, the relocation fires no later than the Lit_Limit (0.75 s) plus one frame, and therefore inside 1.0 s.
2. THE test suite SHALL include a property test that, for any sequence of frame deltas with the Stalker never Lit, `should_relocate` never returns true.
3. THE test suite SHALL include a property test that the Lit_Timer resets to 0 whenever one unlit frame is inserted into any sequence of lit frames.
4. THE test suite SHALL include a property test that `step_toward` never overshoots the target and never increases the horizontal distance, for any positions, any speed, and any delta.
5. THE test suite SHALL include a property test that, when at least one candidate is eligible, `choose_relocation` returns a candidate with an x less than the x of `cam_pos` and a distance of at least `min_distance` (so a candidate with x at or above the Player x is never chosen), returns -1 for an empty list, and is deterministic for a given `roll`, and no property test SHALL depend on the beam check rejecting a candidate.
6. THE test suite SHALL include an exhaustive truth-table test of `next_state` covering all 25 (state, event) pairs.
7. THE test suite SHALL include truth-table tests of `is_lit` (light off, enemy at the camera position, zero forward, exactly on the range boundary, exactly on the angle boundary) and of `is_caught` (negative radius, exactly on the radius, zero distance).
8. THE gdUnit4 property tests SHALL use fuzzers with a fixed seed of 42 and at least 500 iterations per property, and SHALL assert properties without repeating the implementation formula.
9. THE headless smoke test SHALL load the Day 1 scene and assert that the Stalker exists, starts in `DORMANT`, is not visible, has no visible mesh, and leaves the AudioManager Stalker_Speed at 0.
10. THE headless smoke test SHALL assert that opening the Note starts no Chase, that the First_Close followed by 2.0 s of `delta` starts the Chase once, that Left_Crew_Room starts the Chase before the delay has elapsed, that a second trigger and a reopen-and-close change nothing, and that a Chase never starts when the clue was never found; the started Chase SHALL show the Stalker (the node's `visible` property and its mesh state, not only the state value) and set the Stalker_Speed to the Chase_Speed.
11. THE headless smoke test SHALL assert the Lit path by moving the Stalker into the Beam with the light turned on through the Flashlight node (pressing the real `flashlight_toggle` action, or driving the Flashlight node's public state), because `Flashlight._process` rewrites `Flashlight_Light.visible` every frame and a direct write to the light node is overwritten, and advancing the Stalker by `delta` steps; it SHALL then assert the Stalker is hidden within the Lit_Limit plus one frame, reappears after the Reappear_Delay at a Spawn_Point at least 15 m away and Behind the Player, and the Stalker_Speed is 0 while hidden.
12. THE headless smoke test SHALL assert the catch path (one fade, one latch, one restart request, and the Player disabled), the ignored catch after the Ending, the ignored Door_Close after a catch, and the clean state after a restart, by freeing the scene and instantiating a new one instead of calling `reload_current_scene()`, which under gdUnit4 would reload the runner.
13. THE smoke tests SHALL reset `GameState` and `AudioManager` in `before_test` and `after_test`, because autoload state survives between gdUnit4 tests.
14. THE smoke tests SHALL assert that a freed Stalker causes no error in the Day1_Scene hooks.
15. THE look of the Stalker, the sound of the footsteps (the 0.40 s cadence at 4.0 m/s is already approved), the final levels of the door close (starting at 0 dB) and the door bang (starting at +6 dB) as heard from the chamber, whether the bang's echo tail fades out with the screen, the feel of the chase, and the visibility of the Stalker at the door SHALL be verified by the user's eye-and-ear check, and the web build SHALL remain unverified by this spec.
16. THE tests SHALL live under `game/tests/` and define no symbol inside `game/addons/ps1_resurrect/`.
17. THE headless smoke test SHALL assert that `AudioManager.get_stalker_speed()` equals the Chase_Speed whenever the Stalker is in `CHASING` and equals 0 whenever the Stalker is in `DORMANT`, `RELOCATING`, `CAUGHT`, or `ENDED`, and that at least one `stalker_step` was played before a catch fires; the test SHALL call `AudioManager.set_process(false)` and then `AudioManager.advance(delta)` alongside each Stalker tick, because otherwise the step countdown does not run under the test runner; every door-sequence smoke test SHALL follow the same pattern, driving the Door_Clock with explicit `delta` steps, with `AudioManager.set_process(false)` and `AudioManager.advance(delta)` beside each step.
18. THE test suite SHALL include an example test of `choose_relocation` with `min_distance` smaller than `beam_range` in which a candidate that passes the distance and Behind tests but lies inside the Beam is rejected.
19. THE headless smoke test SHALL assert the Spawn_Point layout: the marker count, the corridor centreline positions of Requirement 4.11, the group `stalker_first_spawn` holding only `Spawn_B1`, no `Spawn_C*` special role, and that for every whole Player x from 44 to 90 at least one marker is eligible and for every whole x below 44 `choose_relocation` returns the `Spawn_B1` index.
20. THE headless smoke test SHALL assert that the Day 1 scene's `fog_far` does not exceed `StalkerLogic.SPAWN_MIN_DISTANCE_M`.
21. THE test suite SHALL include example tests of `choose_relocation` for behind-only selection, the 15 m minimum, and the Farthest_West_Fallback, and example and property tests of `choose_first_spawn` covering the preferred marker, the nearest-west fallback, the farthest fallback, and the empty list.
22. THE test suite SHALL include property tests that `chase_target` keeps the z within the Doorway_Clamp whenever the x of the Stalker is inside a corridor range, keeps the x and y of the Player unchanged, and returns the Player position unchanged outside the corridor ranges.
23. THE test suite SHALL include truth-table tests of `should_start_chase` and `has_left_crew_room` including the boundaries x = 47 and x = 57 and the exact 2.0 s boundary, and an exhaustive truth-table test of `can_close_door` over every combination of its five boolean inputs (32) and three player x values (96 cases): below `door_x + DOOR_CLEARANCE_M`, equal to `door_x + DOOR_CLEARANCE_M`, and above `door_x + DOOR_CLEARANCE_M`, in which exactly one combination returns true (all booleans in the allowing state and the x above), because equal is not allowed.
24. THE headless smoke test SHALL assert the Exit_Door rules of Requirement 15, including that a Door_Close and a catch in the same frame resolve to the catch and that exactly one of the catch and the Door_Close wins per run.
25. THE headless smoke test SHALL assert the Door_Timeline order and timing: a Door_Close plays `door_close` once (`play_count(&"door_close")` becomes 1 after the Door_Clock reaches `DOOR_CLOSE_S` and not before), then `door_bang` once (`play_count(&"door_bang")` becomes 1 after the Door_Clock reaches `DOOR_CLOSE_S` + `DOOR_BANG_DELAY_S` and not before, with `door_close` already 1), recording `play_count` for both slots after each `delta` step to prove the ORDER, and then the Ending fires at `DOOR_ENDING_DELAY_S`, with `is_ended()` false just before and true just after.
26. THE headless smoke test SHALL assert that during the wait no `caught` signal is emitted and no catch fade starts (`is_caught()` false, `Day1Hud.is_catch_started()` false), even with the Stalker teleported onto the Player, and that Enter does not restart.
27. THE headless smoke test SHALL assert that freeing the Day1_Scene during the wait raises no error and requests no restart (`restart_requested` not emitted, `reload_current_scene()` not called, through the `auto_restart` seam), and that a freed Close_Emitter or Bang_Emitter raises no error.
28. THE test suite SHALL assert the missing-file path for the Door_Cues: `AudioManager._resolve_path` with a missing path for the slot `door_close` returns null and records exactly one warning, `play_door_close` and `play_door_bang` with a freed or null emitter play nothing and raise no error, and with both door emitters freed the Door_Timeline still fires the Ending at `DOOR_ENDING_DELAY_S`.
29. THE headless smoke test SHALL assert the Door_Clearance in the scene: with the Player at x 82.1 the door refuses, at exactly x 82.5 it refuses, and at x 82.6 it closes, and the test SHALL assert that after the press the Door_Close latch refuses a second close and that the interact prompt is hidden.
30. THE test suite SHALL assert the AudioManager addition: both new slots exist in `CUES` with the bus `SFX` and the paths of Requirement 15.17, `play_door_close` and `play_door_bang` count in `play_count` for their slot, and the cap test SHALL assert that the door sounds still play with all 4 drip emitters and the Footstep_Emitter playing: the test counts those 5 emitters playing, calls `play_door_close` and `play_door_bang`, and asserts that `play_count(&"door_close")` and `play_count(&"door_bang")` each rise by 1.

### Requirement 15: Exit door closes the Ending

**User Story:** As a player, I want to run through the exit chamber, turn around, and close a door on the stalker, so that my escape is something I do rather than a line I cross.

#### Acceptance Criteria

1. THE level SHALL contain a node `ExitDoor` (`Node3D`, `class_name ExitDoor`, script `exit_door.gd`, group `exit_door`) at (82, 0, 0), a child `Slab` (`MeshInstance3D`, `BoxMesh` of 0.1 x 3.0 x 2.2 m centred 1.5 m above the node origin) that uses a `ShaderMaterial` on the existing `ps1_surface` shader, the two emitter children of Requirement 15.18, and no new addon.
2. THE ExitDoor SHALL contain no `CollisionObject3D`, because the Stalker has no collision, the Player is on the chamber side when the door closes, and the Ending disables the Player at the same moment, and THE open door SHALL never block the Player's run.
3. WHEN the Day 1 scene starts, THE ExitDoor SHALL be open, with the Slab raised above its closed position. Requirement 17.1 replaces the original lift of 3.1 m (out of sight above the ceiling) with 2.5 m, so the bottom edge of the open Slab hangs in view.
4. WHEN `ExitDoor.close()` is called while the door is open, THE ExitDoor SHALL mark itself closed immediately, tween the Slab down to its closed position over `DOOR_CLOSE_S` (0.4 s), and emit a `closed` signal when the Slab lands, for the visual and for observers only (the close sound is driven by the Door_Clock, Requirement 15.19).
5. WHEN `ExitDoor.close()` is called on a closed door, THE ExitDoor SHALL do nothing, so that a closed door stays locked and cannot be reopened.
6. THE Day1_Scene SHALL use the same cone test as the clue for the door, with a longer range: `InteractMath.is_targetable(cam_pos, cam_forward, door_pos, DOOR_RANGE_M, 35.0)` with `DOOR_RANGE_M` 4.0 (a Player who has run through the door stands about 4 m east of the Slab), a 35.0 degree cone, and `door_pos` the Slab centre (1.5 m above the ExitDoor origin).
7. WHILE the Player is targeting the door and `can_close_door` returns true, THE Day1_Scene SHALL show the Day1_Hud interact prompt with the text "[E] Close door", and THE prompt for the clue SHALL stay "[E] Read note".
8. THE `can_close_door` function SHALL return true if and only if `clue_found` is true, `player_x` is strictly greater than `door_x` plus `DOOR_CLEARANCE_M` (0.5, so x greater than 82.5 for the door at x 82, because the Player capsule radius is 0.4 m and a Player at x 82.1 stands in the doorway), `stalker_caught` is false, `targetable` is true, `door_closed` is false, and `ended` is false, and a Player at x just above 82.5 is still inside the `DOOR_RANGE_M` (4.0 m) prompt range of the Slab. The clue keeps its own 2.0 m range.
9. WHEN the `interact` action is pressed and `can_close_door` returns true, THE Day1_Scene SHALL close the Exit_Door and start the Door_Timeline (Requirement 15.19), and the door press SHALL take precedence over closing an open Note.
10. WHEN the `interact` action is pressed, THE Day1_Scene SHALL evaluate a catch first (`is_caught` against the Catch_Radius while the Stalker is `CHASING`) and SHALL evaluate the door second, so that a Stalker within 1.2 m of the Player at the press wins and the door stays open.
11. WHEN the Door_Close happens (time 0.0), THE Day1_Scene SHALL latch `door_closed`, call `Stalker.end_chase()` (the Stalker goes to `ENDED`, hides, and its footsteps stop through `set_stalker_speed(0)`), disable the Player the same way the Ending does (`process_mode` set to `Node.PROCESS_MODE_DISABLED`), and start the Door_Clock, and WHEN the Door_Clock reaches `DOOR_ENDING_DELAY_S` THE Day1_Scene SHALL run the existing `_run_ending` unchanged, including the 3.0 s fade, the "6 days remain" screen, the audio fade, the released mouse, and the `_ended` latch.
12. THE Day1_Scene SHALL expose `close_exit_door() -> bool` as a public method that the interact handler and the tests both use, which applies every rule of `can_close_door` with `targetable` taken as true, starts the Door_Timeline, and returns whether the door was closed (true from the press, not from the Ending), and THE Day1_Scene SHALL expose `advance_door_sequence(delta: float)` as the public method that advances the Door_Clock and that `_process` and the tests both call.
13. EXACTLY ONE of the catch and the Door_Close SHALL win per run: a Door_Close after a catch SHALL be ignored, a catch after the Door_Close SHALL be ignored, and a Door_Close and a catch in the same frame SHALL resolve to the catch.
14. THE ExitZone SHALL no longer start the Ending.
15. WHEN the Player enters the ExitZone and the Ending has not fired and no catch is latched, THE Day1_Scene SHALL show the exit nudge with the text "Close the door." if `GameStateLogic.can_end(GameState.clue_found, true)` is true, and with the text "I should find out what happened first." otherwise.
16. THE `GameStateLogic.can_end` function and its existing truth-table test SHALL stay unchanged in behaviour, and its doc comment SHALL be updated to say that it now selects the exit nudge text (true selects "Close the door.").
17. THE spec SHALL make one addition to `audio_manager.gd`, which is the ONLY `audio_manager.gd` edit in this spec: two new `CUES` slots with the same `{path, bus}` shape, `&"door_close"` with the path `res://lost_souls/audio/door_close_01.ogg` and `&"door_bang"` with the path `res://lost_souls/audio/door_bang_01.ogg`, both on the bus `SFX`, and two public methods `play_door_close(emitter: Variant)` and `play_door_bang(emitter: Variant)` that play their slot through the existing `_play_3d` path (so the `ResourceLoader.exists()` check, the freed-node check, and the cap of `MAX_POSITIONAL_PLAYERS` (6) still apply), count in `play_count(&"door_close")` and `play_count(&"door_bang")`, take an untyped `Variant` parameter because a freed instance cannot be passed to a parameter typed `Node` or `Object`, and guard with `is_instance_valid`. `STEP_STRIDE_M`, `STEP_MIN_S`, `STEP_MAX_S`, `DEMO_SPEED`, and every existing cue SHALL stay unchanged.
18. THE ExitDoor SHALL have two passive `AudioStreamPlayer3D` children with no script, no stream assigned, and bus `SFX`: `CloseEmitter` at the world position (82, 1.5, 0) on the chamber side (local position (0, 1.5, 0)) with `volume_db` 0, and `BangEmitter` at the world position (81.5, 1.5, 0) on the corridor side, where the Stalker is (local position (-0.5, 1.5, 0)), with `volume_db` +6, both with `unit_size` 6.0 and `max_distance` 40.0 like the Footstep_Emitter, and THE Day1_Scene SHALL pass them to the AudioManager methods.
19. THE Day1_Scene SHALL advance the Door_Clock in `_process(delta)` through `advance_door_sequence(delta)`, with no `SceneTreeTimer` and no real-time clock, using the named constants `DOOR_CLOSE_S` (0.4, the slab tween length), `DOOR_BANG_DELAY_S` (1.2, after the slab lands), and `DOOR_ENDING_DELAY_S` (2.0, after the press), so that WHEN the Door_Clock reaches `DOOR_CLOSE_S` THE Day1_Scene SHALL call `AudioManager.play_door_close(CloseEmitter)` (driven by the Door_Clock and NOT by the `closed` signal, because a tween runs on engine time and a test driving `delta` by hand would never see it), WHEN the Door_Clock reaches `DOOR_CLOSE_S` + `DOOR_BANG_DELAY_S` (1.6 s) THE Day1_Scene SHALL call `AudioManager.play_door_bang(BangEmitter)`, and WHEN the Door_Clock reaches `DOOR_ENDING_DELAY_S` THE Day1_Scene SHALL run the Ending, each step exactly once. The reason is that `begin_ending_fade` fades the SFX bus and stops the players when the 3 s fade finishes, so a fade started at the press would cut the bang off, and a fade started just after the bang lets its echo tail fade out with the screen.
20. WHILE the Door_Clock is running and the Ending has not fired, THE Day1_Scene SHALL keep the catch impossible (the Stalker is `ENDED`, so no catch check or `caught` signal fires even with the Stalker teleported onto the Player, and no Catch_Fade starts), SHALL ignore Enter (`_ended` is not set yet), SHALL refuse a second close (the `door_closed` latch), SHALL hide the interact prompt, and SHALL request no restart and make no audio call on a freed emitter or a freed scene, with no stale timer and no error, if the scene is restarted or freed.
21. IF a door sound file is missing, THEN THE AudioManager SHALL return a null stream through the existing missing-file path and record one warning for the slot, THE Day1_Scene SHALL raise no error, and THE Ending SHALL still fire at `DOOR_ENDING_DELAY_S`. THE `AudioManager._positional_playing()` count SHALL include only the cached drip emitters and the cached Footstep_Emitter, and SHALL NOT include the Close_Emitter or the Bang_Emitter, so that at most 4 drip emitters plus 1 Footstep_Emitter (5, which is less than `MAX_POSITIONAL_PLAYERS` of 6) are counted, and the cap check in `_play_3d` (`_positional_playing() < MAX_POSITIONAL_PLAYERS`) still runs for `door_close` and `door_bang` but SHALL never refuse them. The last footstep's echo may still be playing under the close sound, and that is fine.

### Requirement 16: Existing tests follow the new ending trigger

**User Story:** As a developer, I want the tests that triggered the Ending through the exit zone updated rather than deleted, so that the suite stays green and still covers the Ending.

#### Acceptance Criteria

1. THE test suite SHALL update `test_exit_without_clue_does_not_end` and `test_exit_with_clue_ends_once` in `test_day1_smoke.gd` to drive the Ending through `close_exit_door()` with the Player moved to x = 86 on the chamber side, followed by `advance_door_sequence(DOOR_ENDING_DELAY_S)` for the tests that assert the Ending outcome, and SHALL keep both tests.
2. THE test suite SHALL update the helper `_trigger_ending` in `test_audio_smoke.gd` to mark the clue, move the Player to x = 86, call `close_exit_door()`, and call `advance_door_sequence(DOOR_ENDING_DELAY_S)` (with `scene.set_process(false)` and `AudioManager.set_process(false)` so only explicit steps advance time), and the three tests that call the helper (`test_scene_ending_fades_buses_over_hud_constant`, `test_scene_ending_then_simulated_restart`, and `test_scene_restart_mid_fade_is_not_silent`) SHALL keep their assertions.
3. THE test suite SHALL add a smoke test that emitting `body_entered` on the ExitZone with the Player and the clue found does not start the Ending.
4. THE test suite SHALL add a smoke test in which the real `interact` action, pressed while the Player on the chamber side (x greater than 82.5) aims at the door, closes it and starts the Door_Timeline, and that the Ending starts after `DOOR_ENDING_DELAY_S` of `delta`.
5. THE full gdUnit4 suite SHALL pass after the change.

### Requirement 17: The exit door reads as a door

**User Story:** As a player running down Corridor_C, I want the exit door to look like a heavy door with a frame, a warning stripe and a dim red lamp, so that I recognise it as the way out before I reach it.

Context: the playtest said "the exit door doesn't read as a door". The open Slab of Requirement 15.3 was hidden in the ceiling, so the doorway looked like a bare gap. This requirement changes only what the door looks like. The door logic of Requirement 15 stays unchanged: the rules, the Door_Timeline, the 4.0 m `DOOR_RANGE_M` (already fixed after the user's earlier review), the Door_Clearance (x greater than 82.5), the 0.4 s close, the two sounds, and the absence of collision. The shipped Slab mesh is 0.3 m thick (x 81.85 to 82.15), and this requirement keeps that size.

#### Acceptance Criteria

1. WHEN the Day 1 scene starts, THE ExitDoor SHALL place the Slab in the Open_Pose: `OPEN_LIFT_M` is 2.5, the Slab local y is 4.0, and the Slab spans world y 2.5 to 5.5.
2. WHILE the ExitDoor is open, THE Slab SHALL leave at least 0.7 m between its bottom edge (y 2.5) and the top of the 1.8 m Player capsule, and 0.9 m above the 1.6 m eye height, and THE part of the Slab below the ceiling underside (y 2.5 to 3.0) SHALL be visible from Corridor_C and from the Exit_Chamber.
3. WHEN `ExitDoor.close()` is called while the door is open, THE ExitDoor SHALL still tween the Slab to local y 1.5 over `CLOSE_SECONDS` (0.4 s), and THE closed Slab position, the `interact_point()` height, and every rule, sound, and timing of Requirement 15 SHALL stay as they were.
4. THE Slab SHALL have a child `HazardBand` (`MeshInstance3D`, 0.2 m tall) at its bottom edge that wraps both faces, uses a `ShaderMaterial` on the `ps1_surface` shader with one generated PNG of diagonal stripes in exactly two flat colours (yellow about (0.9, 0.75, 0.1) and near black about (0.05, 0.05, 0.05)), a size of at most 256 x 256 pixels, and nearest-neighbour sampling.
5. WHEN the Slab moves, THE Hazard_Band SHALL move with it, because it is a child, so that the Hazard_Band spans world y 2.5 to 2.7 in the Open_Pose and y 0.0 to 0.2 when closed, visible in both states.
6. THE Exit_Door SHALL have a `Frame` child with the three `MeshInstance3D` nodes `JambL`, `JambR`, and `Lintel`, and THE ExitDoor and all its descendants SHALL contain no `CollisionObject3D` and no `CollisionShape3D`.
7. THE `JambL` and `JambR` SHALL each be 0.5 m deep (x) and 0.3 m wide (z), thicker than the 0.2 m pillars, with their inner faces at z = -1.0 and z = +1.0, so that the opening stays exactly 2.0 m wide, and THE `Lintel` SHALL have its lower edge at y 2.75 or higher, above the top of the Hazard_Band in the Open_Pose (y 2.7), so that the Lintel never hides the Hazard_Band when the door is open.
8. THE Door_Frame SHALL use the Rust_Material, whose `albedo_color` has every channel at 0.35 or below with red greater than blue, so that the frame is darker than the corridor walls (albedo about 0.6 grey).
9. THE Door_Lamp SHALL be an `OmniLight3D` with `shadow_enabled` false, a light colour that is red-dominant (red greater than twice green and blue), `omni_range` of at most 6.0 m, `light_energy` between 0.8 and 1.2, `omni_attenuation` 1.5, a position on the Corridor_C side of the door (x less than 82) and above head height (y greater than 2.0), and a child of the ExitDoor.
10. THE Day 1 scene SHALL keep the Light_Budget at 6 or fewer for every `MeshInstance3D` that lies within 10 m of x = 82, and THE other lights of the level and the 4.0 m door range SHALL stay unchanged.
11. WHILE the Player stands in Corridor_C 10 m or more west of the door, THE Door_Lamp SHALL tint the door end of the corridor red, and WHEN the distance to a surface reaches `Fog_Far` (15.0 m) THE PS1 fog SHALL hide that surface completely, so that the lamp is visible from at least 10 m and fades into the fog beyond 15 m, and is not visible from the whole 25 m corridor.
12. THE Day 1 scene SHALL keep the open Slab inside the doorway gap: the Slab spans x 81.85 to 82.15 and z -1.1 to 1.1, so its part above y 3.0 is hidden by the ceiling boxes and its sides are hidden by the wall panels and pillars, and no visible face of the Slab or the Door_Frame SHALL poke through a chamber wall.
13. THE smoke tests SHALL assert the Open_Pose (Slab local y 4.0 open and 1.5 closed, bottom edge world y 2.5 open), the Hazard_Band as a child of the Slab whose global y follows the Slab, the Door_Frame nodes with no collision object under the ExitDoor and the inner jamb faces 2.0 m apart, the lintel clear of the band, the Rust_Material colour, the Door_Lamp properties of 17.9, and the Light_Budget of 17.10: for every `MeshInstance3D` of the level within 10 m of x = 82, the test counts the `OmniLight3D` nodes whose `omni_range` reaches the closest point of the mesh's world AABB to the light, and asserts at most 6.
14. THE user's eye check SHALL decide whether the door reads as a door, whether the Hazard_Band is visible, and whether the red light is visible from about 10 m, and THE behaviour of the Door_Lamp in the web build SHALL be NOT VERIFIED by this spec (the lamp is a plain `OmniLight3D` without shadows, which the Compatibility renderer supports), with the check left to the user's later web export.

## Out of Scope

- Combat, health, damage, and any weapon (globally out of scope).
- More than one enemy, and more than one Chase per run.
- Saving, inventory, and checkpoints: a catch always restarts Day 1 from the beginning.
- A Blender model, a `.glb` file, a new texture other than the one hazard-stripe PNG of Requirement 17.4, and any audio file other than the two door sounds of Requirement 13.12.
- Enemy voice, enemy music, any edit to an existing `.ogg` file, and any `audio_manager.gd` edit other than the door addition of Requirement 15.17.
- An enemy that opens doors, climbs stairs, path-finds around walls, or senses the Player through walls.
- Light occlusion by walls (the Lit test ignores walls on purpose).
- A stalker that appears ahead of the Player, and any special role for a marker other than `Spawn_B1`.
- Reopening the Exit_Door once it is closed, and collision on the Exit_Door.
- Networked anything, analytics, and the web export itself.
- Days 2 to 7, the outside seabed map, and more creatures (roadmap only).
- A new autoload (the project keeps exactly `GameState` and `AudioManager`).

## Requirements-to-Verification Map

| Requirements | What is checked | How it is verified |
| --- | --- | --- |
| 1, 2, 3, 4.1 to 4.6, 4.14 to 4.18, 6.4 to 6.7, 7.2 to 7.9, 8.1 to 8.7, 9.1, 9.2, 15.8 | Pure rules: lit test, lit timer, relocation behind the Player, first spawn, chase start, `chase_target`, `step_toward`, `is_caught`, `next_state`, `can_close_door` | gdUnit4 property tests (seed 42, 500+ iterations), truth-table tests, and one example test for the beam check, written before any scene uses the functions |
| 3.9, 3.10, 3.11 (steering property) | Relocation within 1 s of continuous light, never without light, timer resets | Fuzzed property tests (Requirement 14.1 to 14.3) |
| 4.7 to 4.13, 4.19, 4.20, 5.7 | Spawn marker layout, first-spawn group, behind-only sweep, fog constant | Headless smoke test of the level (Requirement 14.19, 14.20) |
| 5, 6.1 to 6.3, 6.8 to 6.16, 8.8 to 8.11, 10, 11.2 to 11.4, 11.7, 11.9, 11.10, 13 | Visibility, chase start by Note close or leaving the Crew_Room, latch, speed hooks, ending and restart state, wiring | Headless smoke tests (Requirement 14.9 to 14.14, 14.17), asserting `visible`, mesh state, and Stalker_Speed |
| 3.7, 3.8 (Lit path through the node) | Relocation driven by the real flashlight | Smoke test turning the light on through the Flashlight node (Requirement 14.11, test note 1) |
| 11.9 (footsteps before a catch) | A step plays before the catch | Smoke test with `AudioManager.set_process(false)` and `AudioManager.advance(delta)` per Stalker tick (Requirement 14.17, test note 2) |
| 9 | Catch latch, fade, audio fade, restart request, Player disabled, catch ignored after the Ending, Door_Close refused after a catch, no restart after free | Headless smoke test with a freed and re-instantiated scene (Requirement 14.12) |
| 15.1 to 15.16, 16 | Door rules, door clearance, catch-versus-door exclusion, ExitZone nudge text, updated existing tests | Headless smoke tests (Requirement 14.24, 14.29, 16) and the `can_close_door` truth table with the clearance boundary (Requirement 14.23) |
| 15.17, 15.18, 13.12, 13.13 | Door cue slots, `play_door_close` and `play_door_bang`, emitter nodes, sound files, loop flags | Headless smoke and audio tests (Requirement 14.30); the `.ogg.import` `loop=false` and the CC0 disclosure are checked by review |
| 15.19, 15.20, 15.21 | Door_Timeline order and timing, silent catch, restart and free during the wait, missing files, player cap | Headless smoke tests driven with `delta` (Requirements 14.25 to 14.28) |
| 15.17 to 15.19 (sound) | Final close and bang levels (0 dB and +6 dB starting values), echo tail fading with the screen | User's ear check (Requirement 14.15); the web build stays unverified |
| 5.4, 5.5, 12 (look), 11.1, 11.5, 11.6 (sound) | Silhouette in fog, PS1 warp, footstep audibility | User's eye-and-ear check |
| 11.11 | Step cadence at 4.0 m/s (0.40 s, `STEP_MIN_S` clamp) | Approved by the user after listening; no check left |
| 7.1, 7.6, 7.11, 9.5, 15.6 (feel) | Chase speed, whether the Stalker is seen at the door, escape chance, catch radius, fade length, reach of the door prompt | Playtest and tuning by the user |
| 17.1 to 17.3, 17.5 to 17.10, 17.12, 17.13 | Open_Pose numbers, Hazard_Band child that follows the Slab, Door_Frame nodes without collision and the 2.0 m opening, lintel clear of the band, Rust_Material colour, Door_Lamp properties, Light_Budget at most 6, Slab inside the gap | Headless smoke tests (Requirement 17.13) |
| 17.4, 17.11, 17.14 (look) | Stripe look, whether the door reads as a door, whether the red light shows from about 10 m and fades in the fog beyond 15 m | User's eye check (task 14) |
| 17.14 (web) | Lamp and stripe texture in the web build | NOT VERIFIED by this spec, left for the user's later web export |
| Web build | Single-threaded web behaviour | Unverified by this spec |

## Resolved decisions

The former open decisions are closed. "User" marks a decision the user made, "Design" marks one the design makes and the user can overrule.

1. **Navigation approach (Design, following user note A):** straight-line steering with no path finding. Spawn markers sit only on the Corridor_B and Corridor_C centrelines. While the Stalker is inside a corridor range, `chase_target` clamps the target z to 0.9 m so that the line from `Spawn_B1` into the Crew_Room goes through the west doorway. The accepted limitation is a wall-corner cut in the Atrium, the Crew_Room, and the Exit_Chamber. See Requirements 4.11 and 7.7 to 7.10.
2. **Spawn point set (User):** 5 markers, two in Corridor_B and three in Corridor_C. The first appearance is always `Spawn_B1`. Relocation goes only behind the Player. The old "spawn ahead" behaviour, the `Spawn_C2` first spawn, and the "two markers ahead of the clue" rule are dropped. See Requirements 4.1 to 4.20.
3. **Lit_Limit (User):** 0.75 s as a constant.
4. **Reappear_Delay (User):** 3.0 s, fixed. The choice among eligible Spawn_Points is random from a generator that tests can seed.
5. **Catch_Radius (User):** 1.2 m.
6. **Footstep_Emitter follow method (Design):** keep the emitter in `day1_level.tscn` and move the Stalker_Placeholder. See Requirement 11.2.
7. **Atrium demo (Design):** it keeps playing from the Stalker_Placeholder's dormant spot (38, 0, 1), because a dormant Stalker never moves the Stalker_Placeholder. See Requirement 11.10.
8. **Catch_Fade length and audio (User):** 1.0 s in `StalkerLogic.CATCH_FADE_S`, with `AudioManager.begin_ending_fade` called with the same value. See Requirements 9.5 and 9.12.
9. **Chase speed 4.0 m/s (User):** at 3.0 m/s a walking Player reached the door with the Stalker about 23 m back, inside the 15 m fog, so it was never seen. At 4.0 m/s the gap is about 13 m and the Stalker comes out of the fog as the Player turns to close the door. A sprinting Player keeps the gap but no longer widens it. The user accepted this.
10. **Cadence at 4.0 m/s (User, approved):** `step_interval(4.0, 1.6, 0.4, 2.0)` is 0.40 s, the `STEP_MIN_S` clamp, and each step restarts the player and clips the 1.64 s file's echo tail. The user listened to it and approved it. No step constant in `audio_manager.gd` and no change to an existing `.ogg`. See Requirement 11.11.
11. **Shadow and light interaction (Design):** no shadow and no extra light. See Requirement 12.5.
12. **Lit_Point height and cone width (User for the cone, Design for the height):** the full `spot_angle` is the half-angle, and the Lit_Point is 1.2 m above the Stalker origin.
13. **Difficulty note (User, simulation evidence):** a top-down simulation of the earlier values played as intended. The new values (4.0 m/s, start behind the Player) are tuned by playtest.
14. **Smoke-test restart seam (Design):** Day1_Scene gets a `restart_requested` signal and a public `auto_restart` flag. A test sets the flag to false, so the signal fires and `reload_current_scene()` is not called.
15. **Chase start (User):** 2.0 s after the First_Close or on Left_Crew_Room, whichever comes first, owned by Day1_Scene with a delta countdown. This resolves the earlier concern that the Player could be caught while reading, because the Chase begins only after the Note is closed or the Player has left the room. If the clue is never read, the Chase never starts.
16. **Crew_Room leave detection (Design):** `has_left_crew_room(clue_found, player_x)` uses only the Player's x (below 47 or above 57) and requires the clue to be found, so no latch is needed: the clue is at x = 52, so the Player was inside when the clue was found.
17. **Exit_Door collision (Design):** none. The Stalker has no collision, the Player is already on the chamber side, and the Ending disables the Player in the same frame, so a collision would only risk blocking the run. See Requirement 15.2.
18. **Rule location of `can_close_door` (Design):** in `StalkerLogic`, because its inputs include the Stalker's caught state and the file already holds the catch rules, which keeps `GameStateLogic` small and its existing test untouched.
19. **Fate of `can_end` (Design):** kept unchanged with its test, now selecting the exit nudge text. See Requirement 15.16.
20. **Door close is the escape (User):** the ExitZone no longer ends the game. See Requirement 15.14.
21. **Door sounds are in this spec (User):** two CC0 sounds and one addition to `audio_manager.gd` (two cue slots, two methods), the only `audio_manager.gd` edit in this spec. This supersedes every earlier door-sound plan. See Requirements 15.17 and 13.12.
22. **`Variant` emitter parameter (Design):** the user wrote `emitter: Node`. The methods take an untyped `Variant` because Godot rejects a freed instance passed to a `Node` or `Object` parameter before the function body runs (the lesson of the audio spec), and they guard with `is_instance_valid`.
23. **Door timeline (User, reason recorded):** t 0.0 press, 0.4 s close sound, 1.6 s bang, 2.0 s Ending. `begin_ending_fade` fades the SFX bus and stops the players when its 3 s fade finishes, so starting the fade at the press would cut the bang off. Starting it just after the bang lets the echo tail fade with the screen. The close sound is driven by the Door_Clock and not by the `closed` signal, so tests that drive `delta` by hand see it. See Requirement 15.19.
24. **Door clearance (User):** `DOOR_CLEARANCE_M` = 0.5, so the door closes only when the Player x is strictly greater than 82.5, which keeps the Player capsule (radius 0.4) out of the 0.1 m slab. See Requirement 15.8.
25. **Open lift 2.5 m (User, playtest):** the open Slab hangs 0.5 m below the ceiling instead of hiding in it, so the doorway reads as a door. The 0.4 s close is unchanged. See Requirement 17.1 to 17.3.
26. **Lintel above the band (Design):** the lintel's lower edge is at y 2.75, above the top of the Hazard_Band (y 2.7) in the Open_Pose, and the jambs stop at y 2.75, so the frame never covers the band. See Requirements 17.7.
27. **Stripes from one small PNG (Design):** one generated 64 x 16 PNG on a thin band mesh with the `ps1_surface` shader, instead of many small boxes, because it is one mesh, repeats through `uv_scale`, and needs no extra nodes. The generator script is not committed. See Requirement 17.4.
28. **Lamp is a child of the ExitDoor (Design):** the Door_Lamp moves with the door node, so every door visual lives under one node and the test finds the lamp through the door. See Requirement 17.9.
29. **Lamp visibility is honest (Design):** the 15.0 m `Fog_Far` hides any surface that far away, so the lamp is claimed visible from 10 m and fading beyond, not from the whole corridor. See Requirement 17.11.
