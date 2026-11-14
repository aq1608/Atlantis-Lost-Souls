# Requirements Document

## Introduction

The `first-person-controller` feature is the **third spec** of the Kiroween 2026 project *Atlantis: Lost Souls*, and the **first spec on the game side** rather than inside the reusable addon. Its job is to let a player walk around a plain gray box room in first person, seen through the finished PS1 renderer, so the rest of the horror game (the stalker creature, the clue, the ship) has a body to move through later.

**Why this matters (for a beginner):** before you can build a scary ship to explore, you need a player who can walk and look around, collide with walls, and stay on the floor. This spec is deliberately small: just movement, mouse-look, collision, footsteps, and a gray box room to prove it works. Everything else (jumping, picking things up, the enemy) comes in later specs. Think of this as the "control the camera and don't fall through the floor" milestone.

**Builds on (two completed specs — this spec MUST NOT modify the addon or leak game code into it):**
- `ps1-renderer-core` (complete): per-surface PS1 quirks via `ps1_surface.gdshader` (vertex jitter, affine texture warping, nearest filtering, depth fog, Gouraud lighting). The gray box room surfaces use this material so the quirks show on the walls and floor.
- `ps1-post-process` (complete): the full-screen pass. It provides the `PS1Viewport` node (`class_name PS1Viewport`, scene at `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`) which owns an internal `SubViewport` A, exposed via `content_root()`, where 3D content (camera + meshes) is parented. `PS1Viewport` renders that content at 320x240 and upscales it with nearest-neighbor filtering plus a letterbox. `PS1Settings.apply_to(viewport)` drives the quirks live.

**PS1Viewport integration (critical):** the first-person scene mounts the player and the gray box room **under** `PS1Viewport.content_root()`, and the player's `Camera3D` is the camera that `SubViewport` A renders. The controller must use the addon as a consumer only; it must not edit, subclass, or import private addon internals, and no `lost_souls` game symbol may be referenced from inside `game/addons/ps1_resurrect/`.

**Where this lives (per `structure.md`):** the player scene and script live under `game/lost_souls/player/`; the gray box room blockout lives under `game/lost_souls/level/`. Pure logic functions live in a dedicated game-side module (see `PlayerMath` in the Glossary). gdUnit4 tests live under `game/tests/`.

**Done when:** the player can walk a gray box room with camera-relative WASD at 2.5 m/s, sprint at 4 m/s while Shift is held, look around with the mouse (pitch clamped to ±85°), stay on the floor under gravity and collide with the walls, hear a footstep event every 0.5 seconds while moving on the ground, and see the whole thing rendered through a `PS1Viewport` at 320x240 with the PS1 quirks applied and live-toggleable. The pure movement, look, and footstep math is mirrored as testable `PlayerMath` functions that pass gdUnit4 tests.

**Out of scope (noted here, handled by a later spec or intentionally excluded):**
- Jumping, crouching, head-bob, and any vertical player input beyond gravity.
- Combat, interaction, pickups, inventory, and the stalker enemy (a later spec).
- Real footstep audio assets and the full `AudioManager` implementation. This spec emits a decoupled footstep event on a fixed interval; the `audio-atmosphere` spec owns the actual sounds and the autoload that plays them.
- Multiple rooms, level streaming, doors, and save slots. The level here is a single walkable gray box blockout.
- Networked, multiplayer, or second-player concerns.

## Glossary

- **FPController**: The first-person player subsystem added by this spec: a `CharacterBody3D`-based player node with its script, the Camera_Rig, the movement/look/footstep logic, and the `PlayerMath` pure functions. Also referred to as `Player_Controller`.
- **Player_Body**: The `CharacterBody3D` node that owns the player's collision shape, applies gravity, and performs grounded movement and wall collision via Godot physics.
- **Camera_Rig**: The pitch-and-yaw rig under the Player_Body. Yaw (left/right turn) is applied to the Player_Body (or a yaw pivot); pitch (up/down look) is applied to a child pivot that holds the `Camera3D`, so that movement stays horizontal while the view can tilt.
- **Player_Camera**: The `Camera3D` that `SubViewport` A inside the PS1Viewport renders. It is the single camera the player sees through.
- **Move_Speed**: The walking ground speed, `2.5` meters per second.
- **Sprint_Speed**: The sprinting ground speed, `4.0` meters per second, active only while the Sprint_Action is held.
- **Pitch_Limit**: The maximum up or down camera pitch, `85` degrees measured from the horizontal, so pitch is constrained to the closed range `[-85, +85]` degrees.
- **Mouse_Capture**: The captured (pointer-locked) mouse mode in which the OS cursor is hidden and the mouse provides relative motion for looking; its opposite is the visible (released) cursor.
- **Footstep_Interval**: The fixed time between footstep events while moving on the ground, `0.5` seconds.
- **Footstep_Timer**: The accumulated-time state that fires a Footstep_Event each time the accumulated grounded-movement time crosses a Footstep_Interval boundary.
- **Footstep_Event**: A decoupled notification (a Godot signal named `footstep`) emitted by the FPController when a footstep occurs, carrying no hard dependency on any audio implementation.
- **Gray_Box_Room**: The untextured or simple-textured blockout level (floor, four walls, ceiling) that the player walks in, built from subdivided box meshes with collision, using the PS1 Surface_Material. Also referred to as Level_Blockout.
- **Level_Blockout**: Synonym for Gray_Box_Room.
- **Surface_Material**: The existing `ps1_surface.gdshader`-based material from `ps1-renderer-core`, applied to the Gray_Box_Room surfaces so the per-surface PS1 quirks (jitter, affine, nearest, fog, Gouraud) appear.
- **PS1Viewport**: The completed addon node (`class_name PS1Viewport`, scene `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`) that owns `SubViewport` A, exposes it through `content_root()`, renders at 320x240, and upscales with nearest filtering plus letterbox. This spec consumes it; it does not modify it.
- **PS1Settings**: The completed addon `Resource` holding the PS1 quirk toggles and tuning values, applied to the PS1Viewport via `PS1Settings.apply_to(viewport)`.
- **PlayerMath**: The pure, static GDScript class (game-side, under `game/lost_souls/player/`) that mirrors the testable movement, look, and footstep math — camera-relative direction, pitch clamping, and footstep-interval accumulation — so the logic can be tested with gdUnit4 without a running scene, mirroring the `ps1_math.gd` pattern.
- **Input_Map_Action**: A named action defined in the Godot Input Map (for example `move_forward`, `move_back`, `move_left`, `move_right`, `sprint`), used instead of hardcoded key constants.
- **Move_Input_Vector**: The 2D input vector derived from the four directional Input_Map_Actions, with the forward axis and the strafe axis each in the range `[-1.0, 1.0]`.
- **Yaw**: The horizontal rotation of the view about the vertical (Y) axis, in radians.
- **Grounded**: The state in which the Player_Body is in contact with a floor surface, as reported by `CharacterBody3D.is_on_floor()`.

## Requirements

### Requirement 1: Camera-relative WASD ground movement

**User Story:** As a player, I want to walk forward, back, and strafe relative to where I am looking, so that moving feels natural and goes where my view points.

#### Acceptance Criteria

1. WHEN a directional Input_Map_Action (`move_forward`, `move_back`, `move_left`, or `move_right`) is pressed, THE FPController SHALL read the movement intent through the Input Map rather than through any hardcoded physical key constant.
2. WHILE at least one directional Input_Map_Action is held and the Sprint_Action is not held, THE FPController SHALL move the Player_Body along the ground at a horizontal speed of `2.5` meters per second within an absolute tolerance of `0.05` meters per second.
3. WHEN the Move_Input_Vector is non-zero, THE FPController SHALL compute the horizontal movement direction relative to the current Yaw, such that `move_forward` moves toward the direction the Player_Camera faces projected onto the horizontal plane and `move_right` moves toward the camera's horizontal right.
4. WHEN two non-opposing directional Input_Map_Actions are held at once (for example `move_forward` and `move_right`), THE FPController SHALL move along the normalized combination of those directions so that diagonal movement speed equals the single-direction speed within an absolute tolerance of `0.05` meters per second rather than being faster.
5. WHILE no directional Input_Map_Action is held, THE FPController SHALL bring the Player_Body horizontal speed to `0.0` meters per second within an absolute tolerance of `0.05` meters per second.
6. WHEN the FPController updates movement across a frame, THE FPController SHALL scale movement by the frame delta time so that distance traveled per real second is independent of the frame rate.

### Requirement 2: Sprint while Shift is held

**User Story:** As a player, I want to hold Shift to move faster, so that I can cross the room quickly when I want to.

#### Acceptance Criteria

1. WHILE the Sprint_Action is held and at least one directional Input_Map_Action is held, THE FPController SHALL move the Player_Body along the ground at a horizontal speed of `4.0` meters per second within an absolute tolerance of `0.05` meters per second.
2. WHEN the Sprint_Action is released while a directional Input_Map_Action remains held, THE FPController SHALL return the Player_Body horizontal speed to the Move_Speed of `2.5` meters per second within an absolute tolerance of `0.05` meters per second.
3. THE FPController SHALL read the sprint intent through a `sprint` Input_Map_Action rather than through any hardcoded physical key constant.
4. WHILE the Sprint_Action is held and no directional Input_Map_Action is held, THE FPController SHALL keep the Player_Body horizontal speed at `0.0` meters per second, such that sprinting alone does not cause movement.

### Requirement 3: Mouse-look with pitch clamp

**User Story:** As a player, I want to look around with the mouse and not be able to flip the camera over backwards, so that looking up and down stays comfortable and oriented.

#### Acceptance Criteria

1. WHEN relative mouse motion is received WHILE the mouse is in Mouse_Capture mode, THE FPController SHALL rotate the Yaw by an amount proportional to the horizontal mouse motion and the Camera_Rig pitch by an amount proportional to the vertical mouse motion.
2. THE FPController SHALL constrain the Camera_Rig pitch to the closed range `[-85, +85]` degrees, such that no input drives the pitch beyond `85` degrees above or below the horizontal.
3. WHEN vertical mouse motion would drive the pitch past `+85` degrees or below `-85` degrees, THE FPController SHALL clamp the resulting pitch to the nearer of `+85` or `-85` degrees rather than wrapping or overshooting.
4. THE FPController SHALL apply Yaw to horizontal rotation and pitch to vertical rotation only, such that mouse-look introduces no roll (rotation about the view/forward axis).
5. WHILE the mouse is not in Mouse_Capture mode, THE FPController SHALL leave the Yaw and pitch unchanged in response to mouse motion.

### Requirement 4: Mouse capture and release on window focus

**User Story:** As a player, I want the mouse to lock into the game when I am playing and come back when the window loses focus, so that I can look around freely but still use my desktop.

#### Acceptance Criteria

1. WHEN the game window gains focus, THE FPController SHALL set the mouse to Mouse_Capture mode so the cursor is hidden and provides relative motion for looking.
2. WHEN the game window loses focus, THE FPController SHALL release the mouse to the visible (non-captured) cursor mode.
3. WHERE the game runs as a single-threaded web export in a browser, THE FPController SHALL request mouse capture through the browser pointer-lock mechanism so that mouse-look works in the browser build.
4. IF the browser or OS denies or exits pointer lock, THEN THE FPController SHALL leave the cursor in the visible mode and SHALL leave the Yaw and pitch unchanged until Mouse_Capture is re-established.

### Requirement 5: Gravity, floor support, and wall collision

**User Story:** As a player, I want to stand on the floor and be stopped by walls, so that I explore a solid room instead of falling through it or walking through walls.

#### Acceptance Criteria

1. WHILE the Player_Body is not Grounded, THE FPController SHALL apply downward gravity to the Player_Body vertical velocity, scaled by the frame delta time.
2. WHILE the Player_Body is Grounded, THE FPController SHALL hold the Player_Body on the floor surface such that the Player_Body does not sink below or fall through the Gray_Box_Room floor.
3. WHEN the Player_Body moves horizontally into a Gray_Box_Room wall, THE FPController SHALL stop horizontal movement at the wall collision surface such that the Player_Body does not pass through the wall.
4. THE FPController SHALL perform grounded movement and collision through a `CharacterBody3D` using `move_and_slide`, such that movement respects the collision shapes of the Gray_Box_Room.
5. WHEN the Player_Body lands on the floor after being not Grounded, THE FPController SHALL set the downward vertical velocity to `0.0` meters per second so the Player_Body rests on the floor without accumulating gravity.

### Requirement 6: Footstep event every 0.5 seconds while moving on the ground

**User Story:** As a player, I want to hear a footstep at a steady pace while I walk, so that movement feels grounded and the ship feels present.

#### Acceptance Criteria

1. WHILE the Player_Body is Grounded and its horizontal speed is greater than `0.1` meters per second, THE FPController SHALL emit a Footstep_Event each time the accumulated grounded-movement time crosses a Footstep_Interval of `0.5` seconds, within an absolute tolerance of `0.05` seconds.
2. WHILE the Player_Body horizontal speed is at or below `0.1` meters per second, THE FPController SHALL emit no Footstep_Event, such that an idle player produces no footsteps.
3. WHILE the Player_Body is not Grounded, THE FPController SHALL emit no Footstep_Event, such that an airborne player produces no footsteps.
4. WHEN the Player_Body stops moving on the ground and later resumes moving, THE FPController SHALL emit the first resumed Footstep_Event no earlier than `0.5` seconds of accumulated grounded-movement time after resuming, within an absolute tolerance of `0.05` seconds.
5. THE FPController SHALL emit the Footstep_Event as a Godot `footstep` signal carrying no reference to any concrete audio node or `AudioManager` symbol, such that the audio implementation can be attached by a separate spec without modifying the FPController.
6. WHEN the FPController accumulates footstep time across a frame, THE FPController SHALL add the frame delta time so that the footstep cadence is independent of the frame rate.

### Requirement 7: Gray box room blockout with collision and PS1 material

**User Story:** As a beginner developer, I want a plain gray box room with solid floor, walls, and ceiling, so that I have a space to walk and the PS1 look is visible on real surfaces.

#### Acceptance Criteria

1. THE Gray_Box_Room SHALL contain a floor, four walls, and a ceiling that together enclose a walkable interior space.
2. THE Gray_Box_Room SHALL give its floor, walls, and ceiling collision shapes such that the Player_Body collides with them per Requirement 5.
3. THE Gray_Box_Room SHALL apply the PS1 Surface_Material (the `ps1_surface.gdshader`-based material from `ps1-renderer-core`) to its floor, walls, and ceiling surfaces so the per-surface PS1 quirks appear on them.
4. THE Gray_Box_Room SHALL build its large flat floor, wall, and ceiling surfaces from subdivided box meshes with more than one quad per face, such that per-vertex Gouraud lighting and vertex jitter are visible across each surface rather than only at its corners.
5. THE Gray_Box_Room SHALL define no symbol or dependency inside `game/addons/ps1_resurrect/`, such that the level content lives entirely under `game/lost_souls/level/`.

### Requirement 8: Scene rendered through the PS1Viewport

**User Story:** As a developer, I want the player's view to go through the finished PS1 pipeline, so that the game actually looks like a PS1 game and proves the addon works in a real scene.

#### Acceptance Criteria

1. THE FPController scene SHALL parent the Player_Body, the Player_Camera, and the Gray_Box_Room under the `content_root()` of a `PS1Viewport` instance, such that the player and room are rendered inside `SubViewport` A.
2. THE FPController scene SHALL use the Player_Camera as the active `Camera3D` of the PS1Viewport's `SubViewport` A, such that the player sees the scene through the PS1 pipeline at a `320` by `240` internal resolution upscaled with nearest filtering and letterbox.
3. THE FPController scene SHALL apply the PS1 quirks by calling `PS1Settings.apply_to(viewport)` with a PS1Settings resource, such that the per-surface and post-process quirks are driven by PS1Settings.
4. WHEN a PS1Settings quirk toggle is changed at runtime while the FPController scene is running, THE FPController scene SHALL reflect the corresponding visual change within 1 rendered frame without a scene reload.
5. THE FPController scene SHALL consume the `PS1Viewport` node and PS1Settings resource without modifying, subclassing, or importing private internals of the `ps1_resurrect` addon.

### Requirement 9: Pure, testable movement, look, and footstep math

**User Story:** As a developer who relies on tests, I want the movement, look, and footstep math available as pure GDScript, so that gdUnit4 proves the logic is correct without running a live scene.

#### Acceptance Criteria

1. THE PlayerMath camera-relative direction, pitch-clamp, and footstep-interval functions SHALL be pure static functions that read only their declared parameters and depend on no scene node, physics state, Input Map, or external mutable state, so that they return identical outputs for identical inputs under gdUnit4 in headless mode.
2. WHEN the PlayerMath direction function receives a Move_Input_Vector and a Yaw in radians, THE PlayerMath SHALL interpret `Move_Input_Vector.x` as the strafe axis (right positive, from move_right minus move_left) and `Move_Input_Vector.y` as the forward axis (forward positive, from move_forward minus move_back), and SHALL return a horizontal Vector3 with its `y` component equal to `0.0` within an absolute tolerance of `1.0e-5` that maps the Move_Input_Vector onto the camera's horizontal basis for the given Yaw, where camera forward is `(-sin(Yaw), 0, -cos(Yaw))` and camera right is `(cos(Yaw), 0, -sin(Yaw))`, such that the returned vector equals `Move_Input_Vector.x * right + Move_Input_Vector.y * forward` before normalization.
3. WHEN the PlayerMath direction function receives a non-zero Move_Input_Vector, THE PlayerMath SHALL return a direction vector normalized to a length of `1.0` within an absolute tolerance of `1.0e-5`, such that a diagonal input produces no greater magnitude than a single-axis input (matching the no-faster-diagonal rule), such that for `Yaw = 0` and `Move_Input_Vector = (0, 1)` the result is `(0, 0, -1)` within `1.0e-5` per component, for `Yaw = 0` and `Move_Input_Vector = (1, 0)` the result is `(1, 0, 0)` within `1.0e-5` per component, and for `Yaw = PI/2` (90 degrees) and `Move_Input_Vector = (0, 1)` the result is `(-1, 0, 0)` within `1.0e-5` per component.
4. WHEN the PlayerMath direction function receives a zero Move_Input_Vector at any Yaw, THE PlayerMath SHALL return the zero vector `(0, 0, 0)` exactly, such that no spurious movement direction is produced when there is no input.
5. WHEN the PlayerMath pitch-clamp function receives a proposed pitch in degrees, THE PlayerMath SHALL return the proposed pitch clamped to the closed range `[-85, +85]` degrees, such that an input above `+85` returns `+85`, an input below `-85` returns `-85`, and an input already within range returns unchanged within an absolute tolerance of `1.0e-5` degrees.
6. WHEN the PlayerMath footstep-accumulation function receives an accumulated time, a frame delta, and a Footstep_Interval greater than `0.0`, THE PlayerMath SHALL compute `new_total = accumulated_time + delta`, return `steps_crossed` equal to `floor(new_total / Footstep_Interval)` as an integer, and return a remainder equal to `new_total - steps_crossed * Footstep_Interval` within the range `[0.0, Footstep_Interval)`, such that `accumulated_time + delta` equals `steps_crossed * Footstep_Interval + remainder` within an absolute tolerance of `1.0e-5` seconds, and such that a single call whose delta spans multiple intervals returns a `steps_crossed` count reflecting every whole interval crossed.
7. IF the PlayerMath footstep-accumulation function receives a Footstep_Interval less than or equal to `0.0`, THEN THE PlayerMath SHALL return a `steps_crossed` of `0` and a remainder equal to the input accumulated time within an absolute tolerance of `1.0e-5` seconds, such that no divide-by-zero occurs and the accumulated time is left unchanged.
8. THE PlayerMath camera-relative direction, pitch-clamp, and footstep-accumulation functions SHALL each be implemented in fewer than 40 lines of statically typed GDScript.
9. THE PlayerMath functions SHALL define no symbol inside `game/addons/ps1_resurrect/`, such that the game-side pure logic lives under `game/lost_souls/player/`.
