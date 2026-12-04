# Requirements Document

## Introduction

The `sunken-ship-day-1` feature is the **Day 1 level and content spec** of the Kiroween 2026 project *Atlantis: Lost Souls*. Where the earlier specs built the systems (the PS1 renderer, the first-person player, the flashlight), this spec is the **first spec that assembles those finished systems into an actual explorable space and a story beat**: a 5-to-10-minute playable Day 1 set inside the sunken cruise ship, with one key clue to find and a "6 days remain" ending that hooks the rest of the game.

**Why this matters (for a beginner):** so far the project has a player who can walk and look, a flashlight to carry, and a renderer that makes everything look like a PlayStation 1 game, but it only has a single gray box room to test in. This spec turns that into a real level: a small coherent ship interior of corridors and a few rooms, built from simple shapes, that the player can walk through from a spawn point to an exit. Along the way the player finds one clue about what happened to the ship, and once they have the clue and reach the exit, the game fades to a "6 days remain" screen. This is the slice the judges will actually play in the browser.

**Change request:** Requirement 12 (task 14, branch `feature/clue-note`) supersedes Requirement 4.9 only where they differ; Requirement 4.9 (the Interact_Prompt and the Clue_Text stay legible in the web build) still holds.

**Builds on (four completed specs — this spec MUST NOT modify the addon and MUST consume these unchanged):**
- `ps1-renderer-core` (complete) and `ps1-post-process` (complete): together these built the reusable `ps1_resurrect` addon and the `PS1Viewport` node (`class_name PS1Viewport`) that renders 3D content at 320x240 with PS1 quirks. `PS1Viewport.content_root()` is where game content mounts. The `ps1_surface` material from `ps1-renderer-core` is applied to level surfaces.
- `first-person-controller` (complete): the first-person `CharacterBody3D` `Player` (`class_name Player`, `game/lost_souls/player/player.tscn`, `player.gd`) with a camera rig (PitchPivot + Camera3D) and a `footstep` signal, plus the top-level `fp_scene.tscn` (+ `fp_scene.gd`) that mounts the player and room under `content_root()` and forwards input. This spec MIRRORS the pure game-side `PlayerMath` module + gdUnit4 property-suite pattern for its own pure logic.
- `flashlight` (complete): the `Flashlight` node + `SpotLight3D` on the player, the pure `FlashlightMath`, and the `flashlight_toggle` Input Map action (key F). Consumed unchanged.

**Where this lives (per `structure.md`):** the Day 1 level scene and its content live under `game/lost_souls/level/`; the clue and ending UI live under `game/lost_souls/ui/`; the `GameState` autoload and its pure progress-rule module live under an appropriate game-side path (proposed `game/lost_souls/`); gdUnit4 tests live under `game/tests/`. No new symbol or dependency is introduced under `game/addons/ps1_resurrect/`.

**Done when:** the player spawns in a sunken-ship interior built from simple in-engine shapes (corridors + a few rooms) whose visible route surfaces are subdivided meshes carrying the `ps1_surface` material (plain CSG used only for block-out or rough collision), with collision, rendered through `PS1Viewport`; the level is lit well enough to be traversable even with the flashlight off or dead; the player can walk the space with the existing controller and flashlight along a main route of roughly 60-120 m plus a few optional side rooms, eye-check-targeted at a 5-to-10-minute first playthrough; a walk-up interact (`interact` Input Map action, bound to key E) shows a prompt near the clue object and, on press, reveals a short crew distress-note clue line and records the clue as found in a new `GameState` autoload; finding the clue is required, and reaching the exit without it shows a gentle nudge back to the clue rather than ending the level; the "6 days remain" ending fires exactly once when the clue is found and the player enters a defined exit zone, stopping input and holding on the end screen; the ending-gate rule and a `is_targetable` look-at function and a `mark_clue_found` progress transition are pure, statically-typed functions proven by gdUnit4 tests before they drive any scene; and a headless smoke test confirms the level and `GameState` load with zero errors and that the ending-gate wiring behaves.

**Day 1 clue subject matter and background reference:** the one key clue is a **crew distress note / warning**. Its subject (testable, traceable) is that the ship — the *Atlantis* — went down fast and in stages, water entered where it should not have, and a crew voice warns that this was not a normal accident. The exact wording (one or two plausible sentences) is deferred to the design phase. The atmosphere draws on a real-world myth reframing — the Atlantis legend read as Doggerland, a drowned land beneath the North Sea that was lost in stages to post-glacial sea-level rise, whose name the surrounding sea still carries and whose seabed holds ringed structures and bones dredged from a lost world. This is used as atmosphere only. Background reference: https://prehistoric-britain.co.uk/atlantis-found-the-mathematical-proof-that-platos-lost-city-was-doggerland (background/atmosphere reference only; content was rephrased for compliance with licensing restrictions).

**Input-handling pattern inherited from `first-person-controller`:** the `fp_scene` established that the `PS1Viewport`'s full-window `Control` nodes consume mouse events before `_unhandled_input` fires, so raw mouse-look is forwarded from the top-level `_input`, while named actions are read by polling (e.g. `Input.is_action_just_pressed`). This spec follows the same pattern: the `interact` action is polled, and any raw mouse reading (if used) is forwarded from the top-level `_input`, never `_unhandled_input`.

**Out of scope (noted here, handled by a later spec or intentionally excluded):**
- **The stalker enemy.** All enemy AI, chase/stalk logic, and the "vanishes when lit" behavior belong to the separate later `stalker-enemy` spec. This spec MAY place a clearly-labeled, inert placeholder marker or reserve an area for the stalker, but SHALL build no enemy behavior.
- **Audio.** Ambience, dripping, and footstep sounds belong to the separate later `audio-atmosphere` spec. The `Player` already emits a `footstep` signal; this spec leaves it unconsumed for audio to pick up. No `AudioManager` autoload is added here.
- **The quirk-toggle menu.** The in-game PS1 quirk toggle menu belongs to the separate later `quirk-toggle-menu` spec.
- **Blender/.glb authoring.** The level is hand-built in-engine from simple shapes only; no imported mesh assets are authored in this spec.
- **Globally out of scope (per steering):** combat, inventory, item pickups, save slots, multiplayer, multiple levels, Days 2-7, and the outside seabed map.

## Glossary

- **Day1_Level**: The Day 1 sunken-ship interior subsystem added by this spec: the level scene, its hand-built geometry, the clue object, the exit zone, the interact handling, the ending overlay, and the pieces of game state they read and write. Also referred to as Ship_Interior.
- **Ship_Interior**: The hand-built explorable space — a set of connected corridors and a few rooms forming a small coherent sunken-ship interior — that the Player walks through from the Spawn_Point to the Exit_Zone. Synonym for Day1_Level geometry.
- **Simple_Shape_Geometry**: Level geometry authored in-engine with no imported Blender/.glb meshes. Visible route surfaces that must display the affine-warp quirk are **subdivided `MeshInstance3D` box/plane meshes** (`BoxMesh`/`PlaneMesh` with `subdivide_width`/`subdivide_depth`/`subdivide_height` set, as the gray box room did) OR a `CSGMesh3D` wrapping a subdivided mesh. Plain CSG (`CSGBox3D`/`CSGCombiner3D`) produces only two triangles per face — which the affine warp cannot read across a large surface — so plain CSG is acceptable ONLY for blocking out layout or for rough collision shells, never for a visible surface carrying the Surface_Material.
- **Subdivided_Surface**: A route surface built from a subdivided `MeshInstance3D` box/plane mesh (or a `CSGMesh3D` wrapping one) with more than one quad per face, so per-vertex Gouraud lighting, vertex jitter, and affine UV warp read across the whole surface rather than only at its corners.
- **Surface_Material**: The existing `ps1_surface.gdshader`-based material from `ps1-renderer-core`, applied to the Ship_Interior surfaces so the per-surface PS1 quirks (jitter, affine warp, nearest, fog, Gouraud) appear, consistent with the `first-person-controller` gray box room.
- **Player**: The first-person `CharacterBody3D` (`class_name Player`) from the `first-person-controller` spec, with its camera rig and `footstep` signal, consumed by this spec unchanged.
- **Flashlight**: The handheld-light subsystem (`Flashlight` node + `SpotLight3D`, `flashlight_toggle` action) from the `flashlight` spec, consumed by this spec unchanged.
- **PS1Viewport**: The completed addon node (`class_name PS1Viewport`) that renders content mounted under `content_root()` at 320x240 with PS1 quirks. This spec consumes it unchanged.
- **Spawn_Point**: The defined position and orientation in the Ship_Interior at which the Player begins Day 1.
- **Exit_Zone**: A trigger area (an `Area3D`) placed at the defined end of the Ship_Interior whose entry by the Player is the condition that, combined with the clue being found, triggers the Day1_Ending.
- **Clue_Object**: The single interactable object in the Ship_Interior that, when interacted with, reveals the Clue_Text and marks the clue as found. There is exactly one Clue_Object on Day 1.
- **Interact_Action**: The named Godot Input Map action `interact` (bound to key `E`) that triggers a walk-up interaction and also dismisses the revealed Clue_Text, used instead of a hardcoded physical key constant. It is an action press polled via `Input.is_action_just_pressed`, so it needs no raw-input forwarding.
- **Clue_Display**: The on-screen panel that shows the Clue_Text while it is revealed. It is opened by interacting with the Clue_Object and closed when the Player presses the Interact_Action again.
- **Interact_Prompt**: A short on-screen prompt shown while the Clue_Object is targetable or near, inviting the Player to press the Interact_Action.
- **Targetable**: The boolean state, computed by the pure `is_targetable` function in InteractMath, in which the Player is positioned such that the Clue_Object may be interacted with — the Player's camera is within an interaction range of the Clue_Object AND the camera is looking at the Clue_Object within an angular tolerance. Targetable is a pure look-at test, not a physics raycast, and does not check walls or occlusion.
- **InteractMath**: The pure, static GDScript class (game-side, proposed `game/lost_souls/interact_math.gd`) that holds the look-at targeting rule as a pure function `is_targetable(cam_pos: Vector3, cam_forward: Vector3, clue_pos: Vector3, max_range: float, max_angle_deg: float) -> bool`, so targeting is testable with gdUnit4 without a running scene, mirroring the `PlayerMath` and `FlashlightMath` pattern. **Units and contract:** `max_range` is in **metres**; `max_angle_deg` is in **degrees** (chosen for inspector-friendliness); the distance comparison is done in metres and the angle comparison is done by converting the measured angle to degrees (the function compares in degrees). The function returns `true` if and only if the distance from `cam_pos` to `clue_pos` is at most `max_range` metres AND the angle (in degrees) between `cam_forward` and the vector (`clue_pos - cam_pos`) is at most `max_angle_deg`. It reads only its parameters and performs no raycast and no occlusion check. **Edge cases (defined behavior):** (a) when `clue_pos == cam_pos` the direction vector is zero and the measured angle is defined as `0` (Godot's `Vector3.angle_to` returns `0` for a zero vector); since distance `0` is at most `max_range`, the degenerate same-point case is Targetable `true`. (b) `cam_forward` is **normalized internally** by the function (the caller need not pre-normalize); a zero or near-zero `cam_forward` yields a measured angle of `0` (via `angle_to` on a zero vector), so the angle test passes and the result reduces to the range test alone.
- **Clue_Text**: The short on-screen text (one or two sentences) revealed when the Player interacts with the Clue_Object — a crew distress note / warning conveying that the ship (the *Atlantis*) sank fast and in stages, water came in where it should not have, and a crew voice warns the sinking was not a normal accident. The exact wording is deferred to the design phase.
- **Clue_Found**: The boolean progress flag, held in GameState, that is `false` at the start of Day 1 and set to `true` once the Player reveals the Clue_Text.
- **GameState**: The thin game-side autoload singleton added by this spec that holds Day 1 progress state (`clue_found: bool`, `current_day: int` initialized to `1`, and the minimal fields the ending needs), delegates its progress and ending-gate decisions to GameStateLogic, and exposes a `reset()` that restores Day-1 defaults. One of the only two autoloads allowed by steering (the other being `AudioManager`, which this spec does not add).
- **GameStateLogic**: The pure, static GDScript class (game-side, proposed `game/lost_souls/game_state_logic.gd`) that holds the testable progress and ending-gate rules — the `can_end(clue_found, in_exit_zone) -> bool` ending-gate function and the `mark_clue_found(state) -> state` pure progress transition — so the logic is testable with gdUnit4 without a running scene, mirroring the `PlayerMath` and `FlashlightMath` pattern. The GameState autoload node stays thin and calls into GameStateLogic.
- **Reset**: The `GameState.reset()` method that restores the Day-1 default progress state (`clue_found = false`, `current_day = 1`) so that a fresh Day 1 and each isolated test start from a known state regardless of autoload state carried over from a prior run.
- **Day1_Ending**: The end-of-Day-1 sequence: when the ending gate is satisfied, the game fades to the Ending_Screen showing the "6 days remain" message. The Day1_Ending fires exactly once per Day 1 run.
- **Ending_Screen**: The simple full-screen overlay (text, PS1-styled is acceptable) displaying the "6 days remain" Day 1 hook, shown when the Day1_Ending fires. It persists on screen once shown.
- **Ending_Gate**: The condition that governs whether the Day1_Ending fires: it is satisfied only when Clue_Found is `true` and the Player is inside the Exit_Zone. Encoded in the pure GameStateLogic `can_end` rule.
- **Exit_Nudge**: The short on-screen message shown when the Player enters the Exit_Zone while Clue_Found is `false`, gently indicating that the clue has not yet been found and guiding the Player back to find it. Because finding the clue is required for Day 1, the Exit_Nudge is a required behavior.
- **Mark_Clue_Found**: The pure GameStateLogic progress transition `mark_clue_found(state) -> state` that returns a new progress state with the clue recorded as found, without mutating its input. GameState calls this transition rather than flipping the boolean inline, so the state change is testable.
- **Route_Lighting**: The baked and/or placed lighting of the Ship_Interior — a dim base/ambient light plus a few placed lights along the main route — provided so the main route is visibly traversable even when the Flashlight is off or its battery is dead, while staying dim enough that the flashlight beam reads against it.
- **Input_Map_Action**: A named action defined in the Godot Input Map, used instead of hardcoded physical key constants.
- **Note_Paper**: The pure, static GDScript class `NotePaper` (proposed `game/lost_souls/ui/note_paper.gd`) that builds the paper `Image` in code from a seed and a size, with no scene access and no file read. Both the Clue_Sheet and the Clue_Page use it.
- **Clue_Sheet**: The thin sheet mesh (`PlaneMesh` or `QuadMesh`) that replaces `BoxMesh_clue` as the mesh of the Clue_Object, textured with the Note_Paper image and drawn with the Surface_Material.
- **Clue_Page**: The portrait paper page on the HUD that shows the Clue_Text as a letter while the Clue_Display is open. It replaces the black panel of the Clue_Display.
- **Clue_Dim**: A full-screen `ColorRect` placed under the Clue_Page while the Clue_Display is open.
- **CLUE_BBCODE**: A new `String` constant on `Day1Hud` holding the BBCode layout of the letter shown on the Clue_Page. `CLUE_TEXT` stays the plain-text source of truth and keeps its exact wording.
- **Ink_Colour**: The text colour of the letter on the Clue_Page, `Color(0.16, 0.11, 0.08)`.
- **Water_Damage**: The faded-ink effect on two phrases of the letter ("in stages," and "under us"), drawn at about 40% opacity.
- **Caveat_Font**: The Caveat variable font by Pablo Impallari (SIL OFL 1.1), stored as `game/lost_souls/fonts/Caveat[wght].ttf` with `OFL.txt` and `CREDITS.md` beside it.
- **Paper_Colour_Range**: The inclusive per-channel range of colours that every opaque pixel of the Note_Paper image must lie in (yellowed off-white, brown stain and scribble lines included). Its bounds are constants of Note_Paper and are fixed in the design phase.
- **Torn_Corner**: The group of pixels at one corner of the Note_Paper image that have alpha `0`, forming the alpha cutout.
- **Stalker_Placeholder**: An optional inert, clearly-labeled marker or reserved area in the Ship_Interior indicating where the stalker enemy will later be introduced. It carries no enemy behavior and is owned by the later `stalker-enemy` spec.

## Requirements

### Requirement 1: Explorable sunken-ship interior from simple shapes

**User Story:** As a player, I want a small coherent sunken-ship interior to walk through, so that Day 1 feels like a real place to explore rather than a test box.

#### Acceptance Criteria

1. THE Ship_Interior SHALL be built as Simple_Shape_Geometry authored in-engine, such that no imported Blender or `.glb` mesh asset is authored by this spec.
2. THE Ship_Interior SHALL form a connected set of corridors and at least two enclosed rooms that together make a single coherent interior space from the Spawn_Point to the Exit_Zone.
3. THE Ship_Interior SHALL apply the Surface_Material to its visible floor, wall, and ceiling surfaces so the per-surface PS1 quirks appear on them.
4. THE Ship_Interior SHALL build every visible floor, wall, and ceiling surface that carries the Surface_Material as a Subdivided_Surface — a subdivided `MeshInstance3D` box/plane mesh (`BoxMesh`/`PlaneMesh` with the relevant `subdivide_width`/`subdivide_depth`/`subdivide_height` set) or a `CSGMesh3D` wrapping a subdivided mesh — with more than one quad per face, such that per-vertex Gouraud lighting, vertex jitter, and affine UV warp are visible across each surface rather than only at its corners.
5. THE Ship_Interior SHALL use plain CSG nodes (`CSGBox3D`/`CSGCombiner3D`) only for layout block-out or rough collision shells, and SHALL NOT use a plain `CSGBox3D` as a visible surface that carries the Surface_Material and must display the affine warp, because a plain CSG face produces only two triangles and cannot read the warp across a large surface.
6. THE Ship_Interior SHALL give its floor, walls, and ceiling collision shapes — authored as `StaticBody3D`/`CollisionShape3D` or as CSG-generated collision — such that the Player collides with them and cannot pass through walls or fall through the floor.
7. THE Ship_Interior SHALL provide a single continuous walkable main route from the Spawn_Point to the Exit_Zone, measuring between 60 and 120 metres of path length, that passes within interaction range of the Clue_Object, with no branching that forces maze-solving to reach the Exit_Zone.
8. THE Ship_Interior SHALL provide between 2 and 3 optional side rooms reachable off the main route, such that the main route remains the single unambiguous path to the Exit_Zone and the side rooms are not required to reach it.
9. THE Ship_Interior SHALL define no symbol or dependency inside `game/addons/ps1_resurrect/`, such that the level content lives entirely under `game/lost_souls/`.

### Requirement 2: Route lighting keeps the level traversable without the flashlight

**User Story:** As a player, I want the main route to stay walkable even when my flashlight is off or dead, so that I can finish Day 1 without being stranded in total darkness while the flashlight still feels meaningful.

#### Acceptance Criteria

1. THE Ship_Interior SHALL provide Route_Lighting — a dim base or ambient light plus placed lights along the main route — such that the main route from the Spawn_Point to the Exit_Zone is visibly traversable while the Flashlight is off or its battery is dead.
2. THE Ship_Interior SHALL keep the Route_Lighting dim enough that the Flashlight beam remains visibly distinguishable against the lit surfaces when the Flashlight is on, such that the lighting is both bright enough for the route to be traversable and dim enough for the beam to read (verified by an eye-check in the Compatibility renderer).
3. THE Day1_Level SHALL set the Flashlight node's exported `battery_full_seconds` for Day 1 to approximately `360` seconds through the inspector/scene value of the Flashlight instance, such that no change is made to `flashlight.gd`.
4. THE Day1_Level SHALL remain completable with the Flashlight battery fully drained, such that a player whose flashlight has died can still follow the Route_Lighting from the Spawn_Point to the Exit_Zone.

### Requirement 3: Player spawns and traverses the level through the PS1 pipeline

**User Story:** As a player, I want to start inside the ship with my flashlight and walk to the exit, so that I can explore Day 1 the way the finished controller plays.

#### Acceptance Criteria

1. THE Day1_Level scene SHALL instance the existing `Player` and the Ship_Interior under the `content_root()` of a `PS1Viewport` instance, such that the player and level are rendered inside the PS1 pipeline at 320x240.
2. THE Day1_Level scene SHALL place the Player at the Spawn_Point at the start of Day 1 with the Player oriented to face along the intended path.
3. THE Day1_Level SHALL consume the `Player`, its camera rig, its `footstep` signal, and the `Flashlight` without modifying, subclassing, or importing private internals of those completed specs or the `ps1_resurrect` addon.
4. WHILE the Day1_Level is running, THE Day1_Level SHALL allow the Player to traverse the Ship_Interior from the Spawn_Point to the Exit_Zone using the existing movement, look, and flashlight controls.
5. THE Day1_Level SHALL leave the Player's `footstep` signal unconsumed by this spec, such that the later `audio-atmosphere` spec can attach footstep audio without modifying the Day1_Level player wiring.

### Requirement 4: Walk-up interact reveals the key clue

**User Story:** As a player, I want to walk up to the crew distress note and press a key to read it, so that I learn one key thing about what happened to the ship.

#### Acceptance Criteria

1. THE Day1_Level SHALL read the interaction intent through the `interact` Interact_Action, polled via `Input.is_action_just_pressed`, rather than through any hardcoded physical key constant.
2. WHILE the Player is Targetable with respect to the Clue_Object and the Clue_Text has not yet been revealed, THE Day1_Level SHALL display the Interact_Prompt inviting the Player to press the Interact_Action.
3. WHILE the Player is not Targetable with respect to the Clue_Object, THE Day1_Level SHALL hide the Interact_Prompt.
4. THE Day1_Level SHALL compute whether the Player is Targetable with respect to the Clue_Object by calling the pure InteractMath `is_targetable` function with the camera position, camera forward direction, Clue_Object position, the `2.0` metre interaction range, and the `35` degree angular tolerance, such that the targeting decision matches the tested rule.
5. WHEN the Interact_Action is pressed WHILE the Player is Targetable with respect to the Clue_Object and the Clue_Text has not yet been revealed, THE Day1_Level SHALL reveal the Clue_Text in the Clue_Display and set Clue_Found to `true` in GameState.
6. THE Day1_Level SHALL reveal the crew distress note Clue_Text conveying that the ship sank fast and in stages, that water entered where it should not have, and a crew warning that the sinking was not a normal accident.
7. WHEN the Clue_Display is open and the Interact_Action is pressed again, THE Day1_Level SHALL close the Clue_Display.
8. WHEN the Clue_Text has been revealed, THE Day1_Level SHALL hide the Interact_Prompt for the Clue_Object, such that an already-read clue does not re-prompt.
9. THE Day1_Level SHALL render the Interact_Prompt and the Clue_Text so that they are legible in the browser web build, whether the design renders the text through a pixel font sized for 240 lines inside the pipeline or on a HUD/UI layer above the PS1Viewport.
10. THE Day1_Level SHALL reveal the Clue_Text without adding any item to an inventory or removing the Clue_Object from the world, such that the interaction only reveals text and records the clue as found.

### Requirement 5: GameState autoload holds Day 1 progress

**User Story:** As a developer, I want a single thin autoload that tracks Day 1 progress, so that the clue and ending logic share one source of truth without scattering state.

#### Acceptance Criteria

1. THE GameState SHALL be registered as a Godot autoload singleton and SHALL expose `clue_found` as a boolean initialized to `false` and `current_day` as an integer initialized to `1`.
2. WHEN the Clue_Object interaction reveals the Clue_Text, THE GameState SHALL set `clue_found` to `true` by calling the pure GameStateLogic `mark_clue_found` transition and storing its returned state, rather than flipping the boolean inline.
3. THE GameState SHALL delegate its ending-gate decision and its progress transitions to the pure GameStateLogic functions rather than computing those rules inline, such that the autoload node stays thin.
4. THE GameState SHALL expose a `reset()` method that restores the Day-1 default progress state, setting `clue_found` to `false` and `current_day` to `1`.
5. WHEN Day 1 starts, THE Day1_Level SHALL call `GameState.reset()`, such that each Day 1 run begins from the default progress state regardless of autoload state carried over from a prior run.
6. THE spec SHALL add only the `GameState` autoload, such that the project never exceeds the two autoloads allowed by steering (`GameState` and `AudioManager`), and this spec SHALL NOT add `AudioManager` or any other autoload.
7. THE GameState SHALL define no symbol or dependency inside `game/addons/ps1_resurrect/`, such that the autoload lives entirely under `game/lost_souls/`.

### Requirement 6: Clue-gated "6 days remain" ending

**User Story:** As a player, I want reaching the exit after finding the clue to end Day 1 on a hook, so that my progress is rewarded and I know more days are coming.

#### Acceptance Criteria

1. WHEN the Player enters the Exit_Zone WHILE Clue_Found is `true`, THE Day1_Level SHALL trigger the Day1_Ending by fading to the Ending_Screen displaying the "6 days remain" message.
2. WHEN the Player enters the Exit_Zone WHILE Clue_Found is `false`, THE Day1_Level SHALL NOT trigger the Day1_Ending and SHALL leave Day 1 in progress.
3. WHEN the Player enters the Exit_Zone WHILE Clue_Found is `false`, THE Day1_Level SHALL display the Exit_Nudge indicating the clue has not yet been found and guiding the Player back to find it.
4. THE Day1_Level SHALL determine whether the Day1_Ending may fire by calling the pure `can_end` Ending_Gate rule in GameStateLogic with the current Clue_Found value and the Player's Exit_Zone membership, such that the trigger decision matches the tested rule.
5. WHEN the Day1_Ending has already been triggered, THE Day1_Level SHALL NOT trigger the Day1_Ending again on any subsequent entry into the Exit_Zone, such that the ending fires exactly once per Day 1 run.
6. WHEN the Day1_Ending is triggered, THE Day1_Level SHALL stop the Player's movement and look input and SHALL release the mouse cursor, such that the Player cannot continue moving or looking during the Ending_Screen.
7. WHEN the Day1_Ending has been triggered, THE Day1_Level SHALL keep the Ending_Screen displayed and the Player input released until the Day1_Level is reloaded, such that the hook persists on screen.
8. WHERE a restart affordance is offered on the Ending_Screen, THE Day1_Level SHALL reload the Day1_Level from the start when the restart affordance is activated, such that restarting is the only input the Ending_Screen accepts.
9. WHEN the Day1_Ending has been triggered, THE Day1_Level SHALL display the Ending_Screen so that the "6 days remain" hook is legible in the browser web build, whether the design renders it through the pipeline or on a HUD/UI layer above the PS1Viewport.

### Requirement 7: Pure, testable progress, ending-gate, and targeting rules

**User Story:** As a developer who relies on tests, I want the Day 1 progress, ending-gate, and targeting rules available as pure GDScript, so that gdUnit4 proves them correct before they drive any scene.

#### Acceptance Criteria

1. THE GameStateLogic and InteractMath functions SHALL be pure static functions that read only their declared parameters and depend on no scene node, physics state, Input Map, autoload instance, system clock, or external mutable state, so that they return identical outputs for identical inputs under gdUnit4 in headless mode.
2. WHEN the GameStateLogic `can_end` function receives a `clue_found` boolean and an `in_exit_zone` boolean, THE GameStateLogic SHALL return `true` if and only if both `clue_found` is `true` and `in_exit_zone` is `true`, and SHALL return `false` for every other combination of the two inputs.
3. WHEN the GameStateLogic `mark_clue_found` function receives a progress state, THE GameStateLogic SHALL return a new progress state whose clue-found value is `true` without mutating the input state, such that the transition is a pure mapping from input state to output state.
4. WHEN the InteractMath `is_targetable` function receives `cam_pos`, `cam_forward`, `clue_pos`, `max_range` (metres), and `max_angle_deg` (degrees), THE InteractMath SHALL return `true` if and only if the distance from `cam_pos` to `clue_pos` is at most `max_range` metres AND the angle, in degrees, between `cam_forward` and the vector (`clue_pos - cam_pos`) is at most `max_angle_deg`, and SHALL perform no raycast and no occlusion check.
5. THE InteractMath `is_targetable` function SHALL normalize `cam_forward` internally and SHALL define the measured angle as `0` when the direction vector (`clue_pos - cam_pos`) is the zero vector or when `cam_forward` is the zero vector, such that a degenerate same-point case (`clue_pos == cam_pos`) returns `true` because the distance `0` is within `max_range`.
6. THE Day1_Level SHALL use an interaction range for the `is_targetable` call of `2.0` metres and an angular tolerance (`max_angle_deg`) of `35` degrees.
7. THE GameStateLogic and InteractMath functions SHALL each be implemented in fewer than 40 lines of statically typed GDScript.
8. THE GameStateLogic and InteractMath functions SHALL define no symbol inside `game/addons/ps1_resurrect/`, such that the game-side pure logic lives under `game/lost_souls/`.

### Requirement 8: gdUnit4 tests for the progress, ending-gate, and targeting rules

**User Story:** As a developer, I want the pure rules tested before they drive a scene, so that the clue-gated ending and the targeting are proven correct rather than only eyeballed.

#### Acceptance Criteria

1. THE Day1_Level test suite SHALL include a gdUnit4 test of the GameStateLogic `can_end` ending-gate rule and a gdUnit4 test of the InteractMath `is_targetable` rule, each authored and passing before its function is used to drive a scene.
2. THE Day1_Level test suite SHALL verify the `can_end` function with an exhaustive four-case truth table over `clue_found` and `in_exit_zone` — `(false, false)`, `(false, true)`, `(true, false)`, and `(true, true)` — asserting that only `(true, true)` returns `true` and every other case returns `false`.
3. THE Day1_Level test suite SHALL include a gdUnit4 property test of the InteractMath `is_targetable` function, run with a fixed fuzzer seed and at least `500` iterations, that asserts the following four named behavioural properties rather than recomputing the `is_targetable` formula:
   1. **Clue directly ahead and within range is targetable:** for a `cam_forward` constructed to point from `cam_pos` toward `clue_pos` at a distance strictly less than `max_range`, `is_targetable` returns `true`.
   2. **Clue behind the camera is not targetable:** for a `clue_pos` placed opposite `cam_forward` (the direction to the clue points away from `cam_forward` beyond the angular tolerance), `is_targetable` returns `false`.
   3. **Clue beyond max_range is never targetable:** for any `clue_pos` at a distance strictly greater than `max_range`, `is_targetable` returns `false` regardless of the viewing angle.
   4. **Rotation invariance (metamorphic):** for any rotation applied to both `cam_forward` and the relative clue position about `cam_pos`, `is_targetable` returns the same boolean as for the unrotated inputs.
4. THE Day1_Level test suite SHALL include a test of the InteractMath `is_targetable` degenerate same-point edge case, asserting that when `clue_pos == cam_pos` the function returns `true`, and SHALL include a test asserting that a non-normalized or zero `cam_forward` does not change the result relative to its normalized equivalent.
5. THE Day1_Level test suite SHALL include a test verifying that the GameStateLogic `mark_clue_found` transition leaves its input state unmutated and returns a resulting state whose clue-found value is `true`.
6. THE Day1_Level test suite SHALL live under `game/tests/` and SHALL define no symbol inside `game/addons/ps1_resurrect/`.

### Requirement 9: Headless smoke test of level and ending-gate wiring

**User Story:** As a developer, I want a headless smoke test that loads the level and exercises the ending gate, so that scene wiring that cannot be property-tested is still verified automatically.

#### Acceptance Criteria

1. THE Day1_Level smoke test SHALL load the Day1_Level scene and the GameState autoload in headless mode and SHALL report zero script or load errors.
2. THE Day1_Level smoke test SHALL call `GameState.reset()` in its setup before each test case, such that autoload state carried over between gdUnit4 headless test cases does not leak into another test.
3. WHEN the smoke test sets Clue_Found to `true` and simulates the Player entering the Exit_Zone, THE Day1_Level SHALL reach the Day1_Ending triggered state.
4. WHEN the smoke test simulates the Player entering the Exit_Zone WHILE Clue_Found is `false`, THE Day1_Level SHALL NOT reach the Day1_Ending triggered state and SHALL leave Day 1 in progress.
5. THE Day1_Level smoke test SHALL live under `game/tests/` and SHALL define no symbol inside `game/addons/ps1_resurrect/`.

### Requirement 10: Stalker placeholder hook only, no enemy behavior

**User Story:** As a developer planning the next spec, I want a clearly-labeled placeholder for the stalker but no enemy behavior, so that the later enemy spec has a known spot without this spec owning enemy logic.

#### Acceptance Criteria

1. WHERE a Stalker_Placeholder is included, THE Day1_Level SHALL represent it as an inert, clearly-labeled marker or reserved area that carries no enemy movement, perception, chase, or "vanishes when lit" behavior.
2. THE Day1_Level SHALL implement no stalker enemy AI, chase logic, or light-reaction behavior, such that all enemy behavior remains owned by the later `stalker-enemy` spec.

### Requirement 11: Consume the completed systems unchanged and run as a web export

**User Story:** As a developer, I want Day 1 to build only on the finished addon, player, and flashlight and run in the browser, so that assembling the level does not break those systems and judges can play it in one click.

#### Acceptance Criteria

1. THE Day1_Level SHALL add all new code and scenes under `game/lost_souls/` and `game/tests/`, such that no file under `game/addons/ps1_resurrect/` is created or modified by this spec.
2. THE Day1_Level SHALL consume the `PS1Viewport`, `PS1Settings`, `Player`, and `Flashlight` from the completed specs without modifying, subclassing, or importing their private internals.
3. THE Day1_Level SHALL reference no `lost_souls` game symbol from inside `game/addons/ps1_resurrect/`, such that the addon remains free of game-code dependencies.
4. THE Day1_Level SHALL read every named action, including the `interact` action, by polling (for example `Input.is_action_just_pressed`), and WHERE the Day1_Level reads raw mouse-look or raw input events near the camera, THE Day1_Level SHALL forward them from the top-level `_input` and SHALL NOT use `_unhandled_input`, such that the PS1Viewport full-window Controls cannot consume those events first.
5. WHERE the game runs as a single-threaded web export in a browser, THE Day1_Level SHALL load and run within that export without requiring server threading headers, such that Day 1 is playable in the browser build.

### Requirement 12: Change request: the clue note reads as a real piece of paper (task 14)

**User Story:** As a player, I want the crew note to look like a stained, handwritten sheet pinned to the wall and, when I read it, to appear as a paper letter in handwriting, so that the clue feels like a real object left by a real crew member instead of a black box with text.

#### Acceptance Criteria

**Unchanged behaviour**

1. THE Day1Hud SHALL keep the public methods `show_clue(text)`, `hide_clue()` and `is_clue_open()` with their current signatures.
2. THE Day1Hud SHALL keep the `CLUE_TEXT` constant with its exact current wording.
3. THE Clue_Object SHALL stay at position `(52.0, 1.3, -3.96)` and in the `clue` group.
4. THE Day1_Level SHALL keep the `2.0` metre range and the `35` degree tolerance in the `is_targetable` call, and SHALL keep the prompt text `[E] Read note`.
5. WHEN the Clue_Display closes, THE Day1_Level SHALL keep the existing GameState flow and the existing chase start after the note closes, with no change to their order or timing.
6. THE Clue_Page SHALL show no close hint text, no button and no key prompt.
7. THE spec change SHALL create or modify no file under `game/addons/ps1_resurrect/`.

**A. The note in the world**

8. THE Clue_Object SHALL use a Clue_Sheet of `PlaneMesh` or `QuadMesh` type with a size of 0.3 m by 0.4 m (tolerance 0.02 m per side).
9. THE `day1_level.tscn` scene SHALL contain no `BoxMesh_clue` resource.
10. THE Clue_Sheet SHALL lie with its back face within 0.02 m of the Crew Room wall surface, such that the sheet shows no gap larger than 0.02 m.
11. THE Clue_Sheet SHALL have its front face toward the room and SHALL not intersect the wall surface.
12. THE Clue_Sheet SHALL use a `ShaderMaterial` whose shader is `ps1_surface.gdshader`, such that vertex jitter and affine warp apply to it.
13. THE Clue_Sheet material SHALL use the Note_Paper image of 64 by 80 pixels as its albedo texture, with nearest filtering and an image that has no mipmaps.
14. THE Clue_Sheet SHALL be rotated by an angle of 5 to 8 degrees (absolute value, either sign) in its own plane, about the axis normal to the wall.
15. THE Clue_Object SHALL have a pin as a child node: a mesh of at most 0.03 m in each dimension, with every colour channel at most 0.2, placed at the top centre of the Clue_Sheet.
16. WHERE a second loose sheet is added behind the Clue_Sheet, THE second sheet SHALL be offset from the Clue_Sheet by 0.01 m to 0.05 m in the sheet plane, and SHALL use the same size, material and texture rules as criteria 8, 12 and 13.
17. THE Clue_Object and its child meshes together SHALL have a triangle count less than or equal to the triangle count of the old `BoxMesh_clue` (84 triangles by the old subdivision values 2, 2, 1; to be confirmed by measurement).
18. WHEN the work is finished, THE progress notes SHALL report the triangle count of the old `BoxMesh_clue` and of the new Clue_Object with its child meshes.

**B. The note when read**

19. WHILE the Clue_Display is open, THE Clue_Page SHALL be centred on the screen with a width of 46% of the window height (tolerance 1%) and a height of 78% of the window height (tolerance 1%), measured at 1152 by 648 and at 1920 by 1080.
20. THE Clue_Page SHALL be drawn with the Note_Paper base layer, meaning the yellowed paper, the stain and the Torn_Corner without the scribble rows, scaled up with nearest filtering (`StyleBoxTexture` or `TextureRect`).
21. THE Clue_Page SHALL be rotated by -1.5 degrees (tolerance 0.1 degrees).
22. THE Clue_Page letter SHALL use the Ink_Colour as its text colour and the Caveat_Font as its font.
23. THE Clue_Page letter SHALL use a font size of at least 22 px at a window height of 648, scaled in proportion to the window height, such that the full letter fits inside the Clue_Page without clipping or scrolling at 1152 by 648 and at 1920 by 1080.
24. THE Clue_Page SHALL show the letter in a `RichTextLabel` with `bbcode_enabled` set to `true`.
25. WHEN `show_clue()` is called with its default argument, THE Day1Hud SHALL show the `CLUE_BBCODE` letter.
26. THE `CLUE_BBCODE` constant SHALL lay the letter out as these lines in order: "To whoever finds this —", a blank line, "The Atlantis went down wrong. Fast, and in stages, like the sea was taking her a deck at a time.", a blank line, "Water came through bulkheads that were sealed an hour ago.", a blank line, "Whatever drowned the old land under us is taking the ship the same way.", a blank line, "This was no accident." in bold (`[b]`), a blank line, and "— crew" right-aligned.
27. WHEN every BBCode tag is removed from `CLUE_BBCODE`, THE remaining words SHALL be the words of `CLUE_TEXT` in the same order, comparing words ignoring punctuation and case, apart from the placement of the greeting and signature listed in Open Question 1.
28. THE `CLUE_BBCODE` constant SHALL fade the phrases "in stages," and "under us" to an opacity between 35% and 45% through a colour tag that carries the Ink_Colour with alpha.
29. THE `CLUE_BBCODE` constant SHALL leave every word outside those two phrases at the full Ink_Colour, so that "water", "bulkheads" and "no accident" are never faded.
30. WHEN the Clue_Display is open, THE Clue_Dim SHALL be visible with the colour `Color(0, 0, 0, 0.45)`, SHALL cover the whole window, SHALL have `mouse_filter` set to `MOUSE_FILTER_IGNORE`, and SHALL be drawn under the Clue_Page.
31. WHEN the Clue_Display is closed, THE Clue_Dim SHALL be hidden.
32. WHEN `show_clue()` is called, THE Clue_Page SHALL slide up by 24 px (tolerance 2 px) and fade its opacity from 0 to 1 over 0.25 s (tolerance 0.02 s), using a tween driven by the engine delta.
33. WHEN `hide_clue()` is called, THE Clue_Page SHALL fade its opacity from 1 to 0 over 0.15 s (tolerance 0.02 s).
34. WHEN `show_clue()` is called, THE Day1Hud SHALL make `is_clue_open()` return `true` in the same frame, without waiting for the fade-in to end; THE GameState clue flag SHALL be set by the Day1_Level script, as in the existing flow.
35. WHEN `hide_clue()` is called, THE Day1Hud SHALL make `is_clue_open()` return `false` in the same frame, before the 0.15 s fade-out ends.

**Font**

36. THE project SHALL contain exactly two new font files, `game/lost_souls/fonts/Caveat[wght].ttf` (at most 409,600 bytes, 400 KiB; the user's figure of 394 KB is 394 KiB, and the downloaded file is 403,648 bytes) and `game/lost_souls/fonts/OFL.txt`, both taken from `ofl/caveat` of the `google/fonts` repository.
37. THE spec work SHALL download no file other than those two font files.
38. THE file `game/lost_souls/fonts/CREDITS.md` SHALL name Caveat by Pablo Impallari, SIL OFL 1.1, the source URL `https://github.com/google/fonts/tree/main/ofl/caveat` and the commit of `google/fonts` the files came from.
39. THE root `README.md` section "Credits and third-party disclosure" SHALL contain one row naming Caveat by Pablo Impallari, SIL OFL 1.1, and the path of `game/lost_souls/fonts/CREDITS.md`.

**Paper texture**

40. THE Note_Paper class SHALL provide static functions that build the paper `Image` from a size and an integer seed, with no scene access, no autoload access, no file read and no network call.
41. THE Clue_Sheet and the Clue_Page SHALL both build their texture through Note_Paper with a fixed seed, with no texture file downloaded.
42. THE Note_Paper image SHALL show a yellowed off-white base, a brownish water stain, a Torn_Corner and, in the Clue_Sheet image, 6 to 8 rows of scribble lines that are darker than the base, with every opaque pixel inside the Paper_Colour_Range.
43. THE Note_Paper image SHALL contain no legible text, such that the scribble rows are line strokes and not glyphs (checked visually).
44. FOR ALL sizes in the tested range (see Open Question 4) and 500 or more seeds drawn with a fixed fuzzer seed, THE Note_Paper image SHALL have exactly the requested width and height.
45. FOR ALL sizes and seeds in the tested range, with 500 or more iterations, building the Note_Paper image twice with the same seed and size SHALL produce byte-identical image data.
46. FOR ALL sizes and seeds in the tested range, with 500 or more iterations, every pixel of the Note_Paper image with alpha greater than `0` SHALL have alpha `1` and every colour channel inside the Paper_Colour_Range.
47. FOR ALL sizes and seeds in the tested range, with 500 or more iterations, every pixel of the Note_Paper image with alpha `0` SHALL belong to the Torn_Corner.
48. FOR ALL sizes of 64 by 80 pixels or larger and seeds in the tested range, with 500 or more iterations, THE Torn_Corner SHALL contain at least one pixel with alpha `0`.

**Checks**

49. WHEN the whole gdUnit4 suite runs, THE suite SHALL report 0 failures, and THE progress notes SHALL record the total number of tests after the change (716 before this change).
50. THE progress notes SHALL record, as a check for the user to run, that the web export was opened in Chrome and that the Clue_Sheet and the Clue_Page are readable and show no font fallback boxes, because the agent cannot run Chrome.
51. THE work SHALL be split into small commits on `feature/clue-note`.
52. WHEN the session ends, THE session SHALL update `docs/progress.md` and SHALL record the hooks and the spec work in `docs/kiro-usage.md`.

**Render-review fixes (task 15)**

53. WHEN `show_clue()` is called, THE Day1Hud SHALL hide the PS1 settings hint, and SHALL NOT show it again when the Clue_Display closes.
54. WHILE the Clue_Sheet is lit by the clue lamp and the flashlight at 1.4 m, THE Clue_Sheet SHALL read as yellowed paper and not as white, such that the mean rendered colour of the sheet pixels has a blue channel at least 15% lower than the red channel (blue <= 0.85 x red) in the windowed render check (checked by the render check).
55. THE pin SHALL be visible as a distinct pin head at 1.4 m (checked visually in the windowed render check), and THE total triangle count of the Clue_Object with its child meshes SHALL stay at or below 72 (the measured count after task 14) and at or below the 84-triangle budget of criterion 17.

#### Open Questions

1. **Wording difference between CLUE_TEXT and the letter.** `CLUE_TEXT` reads "The Atlantis went down wrong — fast, and in stages, ..." (em dash, lower-case "fast") and ends "This was no accident. — crew, to whoever finds this". The requested letter reads "...went down wrong. Fast, and in stages, ..." and moves "to whoever finds this" into a greeting line "To whoever finds this —" with a separate "— crew" signature. The words match; the punctuation, one capital letter and the greeting and signature placement differ. `CLUE_TEXT` is not changed. The design phase must confirm that the letter keeps this form. Criterion 27 compares the words ignoring punctuation and case.
2. **Alpha cutout in `ps1_surface.gdshader`.** The shader has no `discard` and no alpha output, and the addon may not change. The design phase must decide how the Torn_Corner appears on the Clue_Sheet (for example a mesh with the corner cut off, or a transparency setting on the material that needs no shader change) and how it stays within the triangle budget of criterion 17.
3. **Crew Room wall plane.** The Clue_Object position stays `(52.0, 1.3, -3.96)`, so the design phase must read the wall surface position from the scene and offset the sheet mesh locally to meet criteria 10 and 11.
4. **Tested range for Note_Paper.** The earlier text left "tested range" undefined. This version assumes widths and heights of 16 to 128 pixels inclusive, always including 64 by 80. The design phase must confirm or change this range and fix the `Paper_Colour_Range` bounds.

#### Resolved Decisions

1. **Clue_Page uses the base layer only.** The render check of task 14.16 showed that the scribble rows of the full Note_Paper image strike through the letter on the Clue_Page at 1152 by 648, crossing lines such as "Water came through" and "This was no accident.", which breaks the legibility of criterion 4.9. The Clue_Page therefore uses the same Note_Paper generator and seed but only the base layer (`NotePaper.build_base`), and the handwritten letter takes the place of the scribbles. The Clue_Sheet keeps the full image with the scribble rows.
