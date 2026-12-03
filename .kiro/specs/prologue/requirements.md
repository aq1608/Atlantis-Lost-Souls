# Requirements Document

## Introduction

The `prologue` feature tells the story of *Atlantis: Lost Souls* before the first corridor. The story comes
from `.kiro/steering/product.md`, which this spec does not change: the cruise ship Atlantis overturned and
sank, the player was one of the crew, the player wakes as a soul, and the soul has 7 days. Today a judge who
opens the web build sees the corridor and the controls card with no context. With this spec the first run
shows, in order: a title screen ("Click to begin"), a 12 second 3D shot of the ship capsizing and sinking
into a drowned city (reworked by Requirement 20), a 12 second text screen with five lines, and then the existing controls card. A click or
Esc skips. The prologue plays once per session and never after a catch restart.

> **Superseded by prologue-sound task 14 (change request: deck shot, lightning strike and upright sinking).** The opening shot is now 20 s: a 6 s deck shot, a hard cut, the exterior with a lightning strike at 7.5 s and an upright sinking (no roll, list or capsize) from 8.0 s to 16.0 s. `SINKING_S` is 20.0, `TEXT_S` stays 17.0 and `TOTAL_S` is 37.0. Text line 2 reads "The night she sank, all crew were trapped within." Every 12 s, capsize and roll value below, and Requirements 20 and 21, are kept as history. See `.kiro/specs/prologue-sound/` (task 14).

The sinking shot links the story to the clue note that is already in the game. The note says "Whatever
drowned the old land under us is taking the ship the same way." The shot shows that drowned land: broken
columns and stepped stone blocks on the seabed, with the hull coming to rest among them.

The title click is also the user gesture that browsers require before audio may start. The prologue therefore
starts the ambience on that click instead of at scene start.

**Fiction rules.** The game uses no real ship name, place, date, death toll or victim. Real events inspired the
mood and the visuals only. Nothing real is named, shown or quoted in the game. The inspirations are listed in
`docs/prologue-references.md` (Requirement 13), and a test keeps their names out of `game/lost_souls`
(Requirement 12). The setting is a cruise ship lost inside a flooded volcanic caldera in an area long linked
to the Atlantis myth. The roll-over motion is that of a cruise ship that struck rocks and rolled onto its side.
The drowned city is the "something old down there" hint, inspired by an ancient wreck full of statues. The
clue note's "bulkheads that were sealed" is inspired by a ferry that sank partly because watertight doors were
open.

**Builds on (consumed unchanged unless listed below):** `controls-help` (`Day1ControlsCard`, `ControlsInfo`,
the static seen flag pattern, `show_controls_card`, the `_pause_actors` and `_restore_actors` helpers, the
`_process` gate), `quirk-toggle-menu` (`Day1QuirkPanel`), `stalker-enemy` (`Stalker`), `first-person-controller`
(`Player`), `audio-atmosphere` (`AudioManager`, the `hull_groan` and ambience cues), the `ps1_resurrect` addon
(`PS1Viewport`, `PS1Settings`, `ps1_surface.gdshader`) and `web-export-and-addon-release` (`tools/export_web.ps1`,
`tools/publish_web.ps1`, `docs/web-build.md`).

**Changed by this spec:** `game/lost_souls/level/day1_scene.gd`, `game/lost_souls/audio/audio_manager.gd` (one
new public method, `play_hull_groan()`), the test helpers `stalker_smoke_base.gd`, `test_day1_smoke.gd` and
`test_audio_smoke.gd` (a `show_prologue` seam, as `controls-help` did for `show_controls_card`), and, only for
the optional Requirement 19, `day1_hud.gd` and `day1_hud.tscn`. **Added:** `PrologueInfo`, `Prologue` (scene
and script), `SinkingMath`, `SinkingShot` (scene and script), their tests and `docs/prologue-references.md`.
**Not touched:** `game/addons/ps1_resurrect/`, `player.gd`, `flashlight.gd`, `stalker.gd`, `stalker_logic.gd`,
`day1_controls_card.gd` and `.tscn`, `controls_info.gd`, `day1_quirk_panel.gd` and `.tscn`, `project.godot`
(no new Input Map action: the click is a mouse event and Esc is the built-in `ui_cancel`), the `[autoload]`
list (still exactly `GameState` and `AudioManager`), every audio file, and `.kiro/steering/product.md`.

**Deadline.** The user wants this merged by the evening of 1 December. If it is not merged by then, v1.0.0
ships without the prologue. That is a schedule note and has no code consequence: nothing else in the game
depends on the prologue, and the `show_prologue` seam keeps every existing test independent of it.

## Glossary

- **PrologueInfo**: The new script `game/lost_souls/ui/prologue_info.gd` with `class_name PrologueInfo`. It
  holds the Stage enum, every timing constant, every player-facing prologue string and the pure functions
  `stage_at()`, `line_alpha()`, `lines_alpha()`, `black_alpha()` and `day_alpha()`. It is not an autoload.
- **Stage**: One value of `PrologueInfo.Stage`, in this order: `TITLE`, `SINKING`, `TEXT`, `DONE`.
- **Prologue**: The new scene and script `game/lost_souls/ui/prologue.tscn` and `prologue.gd` with
  `class_name Prologue`, a `CanvasLayer` at layer 30 that owns the stage machine, the Title_Screen, the
  Text_Screen and the Prologue_Viewport.
- **Prologue_Elapsed**: The seconds accumulated from the `delta` passed to `Prologue.advance()` since the
  Title_Click. It does not advance in the TITLE stage.
- **Title_Screen**: The black screen of the TITLE stage with the title "ATLANTIS: LOST SOULS" and the prompt
  "Click to begin".
- **Title_Click**: A left mouse button press delivered to `Day1Scene._input` while the stage is TITLE.
- **Text_Screen**: The screen of the TEXT stage: five centred lines over black, then the "DAY 1" label.
- **Text_Lines**: The five strings of `PrologueInfo.TEXT_LINES`, written exactly in Requirement 6.
- **SinkingShot**: The new scene and script `game/lost_souls/level/sinking_shot.tscn` and `sinking_shot.gd` with
  `class_name SinkingShot`: the small 3D scene of the sinking, built from primitive meshes only.
- **SinkingMath**: The new script `game/lost_souls/level/sinking_math.gd` with `class_name SinkingMath`: the pure
  functions `pose()`, `camera_pose()`, `fog_near()`, `fog_far()`, `bubble_offset()` and the layout and budget
  constants. It is not an autoload.
- **Pose**: The result of `SinkingMath.pose(t)`: a Dictionary with the keys `roll` (radians about the ship's
  long axis), `ship_y` (metres), `camera_position` (Vector3) and `camera_target` (Vector3).
- **Prologue_Viewport**: A second `PS1Viewport` instance inside the Prologue. Its `content_root()`
  `SubViewport` has `own_world_3d = true`, so it does not share the 3D world of the corridor.
- **Corridor_Viewport**: The existing `Day1Scene` node `PS1Viewport` that renders the level, the Player and the
  Stalker.
- **Triangle_Count**: The number of triangles of the SinkingShot, counted from the mesh arrays at run time. A
  `MultiMeshInstance3D` counts the triangles of its mesh times its `instance_count`.
- **Triangle_Cap**: `SinkingMath.MAX_TRIANGLES`, the value 800 (480 before Requirement 20).
- **Capsize**: The reworked motion of Requirement 20: rocking at anchor, a slow list to about 20 degrees, a fast
  roll to about 100 degrees onto the side while the ship sinks, a sink on its side and a rest on the seabed.
- **Fast_Roll**: The span of `SinkingMath.FAST_ROLL_START_S` (5.0 after Requirement 21, 6.0 before) to
  `SinkingMath.ROLL_END_S` (8.0).
- **Three_Quarter_View**: The camera of Requirement 21: 40 to 50 degrees from the bow direction (+X), on the
  +Z side the ship rolls toward, 3 to 5 m above the water at the start.
- **Hull_Top**: `SinkingMath.hull_top_y(t)`, the highest world height of the ship's bounding box corners.
- **Sea_Material**: The one material of the SinkingShot that does not use `ps1_surface.gdshader`: the water
  plane's inline wave shader, which reads the same PS1 global uniforms and has no cull.
- **Prologue_Seen**: The static variable `Day1Scene._prologue_seen`. True once the Prologue has finished, by
  playing out or by a skip, in this session.
- **Show_Prologue**: The public variable `Day1Scene.show_prologue` (default true). A test seam in the style of
  `show_controls_card`: when false, the Day1Scene never opens the Prologue.
- **Skip**: A call to `Prologue.skip()`, made for a left click in the SINKING or TEXT stage or an Esc press in
  any stage that is not DONE.
- **Card_Guard**: The `PrologueInfo.CARD_GUARD_S` seconds (0.4) after the Prologue finishes during which the
  Day1Scene ignores left clicks, so a second click of a double click cannot close the Controls_Card unseen.
- **Controls_Card**, **Controls_Seen**, **Show_Controls_Card**, **Hint_Line**, **Pause_While_Open**,
  **Capture_Request**, **Window_Layout_Sizes**, **Web_Build**, **Agent**: As defined in
  `.kiro/specs/controls-help/requirements.md`.
- **Reference_Doc**: The new file `docs/prologue-references.md`.
- **Forbidden_Names**: The twelve names Sea Diamond, Concordia, Antikythera, Samina, Britannic, Mercedes,
  Sapona, Santorini, Giglio, Kea, Paros and Bimini, held only in the test file and in the Reference_Doc.
- **Day_Line**: The optional HUD line "DAY 1 - 7 DAYS REMAIN" of Requirement 19.

## Requirements

### Requirement 1: One source of truth for the stage order and the timings

**User Story:** As a maintainer, I want the stage order, the timings and the prologue strings written once, so
that the scene, the Day1Scene and the tests cannot disagree.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define the Stage enum with the values TITLE, SINKING, TEXT and DONE, in that order.
2. THE PrologueInfo SHALL define `SINKING_S` as 12.0 (8.0 before Requirement 20), `LINE_INTERVAL_S` as 2.0, `LINE_FADE_IN_S` as 0.5,
   `LAST_LINE_HOLD_S` as 3.0, `DAY_FADE_S` as 1.0, `TEXT_S` as 12.0 and `CARD_GUARD_S` as 0.4.
3. THE PrologueInfo SHALL define `TEXT_S` as four times `LINE_INTERVAL_S` plus `LAST_LINE_HOLD_S` plus
   `DAY_FADE_S`.
4. THE PrologueInfo SHALL provide the pure function `stage_at(elapsed)` that returns SINKING for an elapsed time
   from 0.0 up to but not including `SINKING_S`, TEXT up to but not including `SINKING_S + TEXT_S`, and DONE
   from there on, treating a negative elapsed time as 0.0.
5. THE PrologueInfo SHALL be a script with a `class_name` and SHALL NOT be registered as an autoload.
6. THE Prologue, THE Day1Scene and THE SinkingShot SHALL read every timing from PrologueInfo or SinkingMath and
   SHALL contain no copy of a timing value.

### Requirement 2: The title screen and the audio unlock

**User Story:** As a player, I want a title screen that waits for me, so that I begin the story when I am
ready, and so that the browser lets the sound start.

#### Acceptance Criteria

1. WHEN the Day1Scene finishes mounting AND Show_Prologue is true AND Prologue_Seen is false, THE Day1Scene
   SHALL open the Prologue at the TITLE stage.
2. WHILE the stage is TITLE, THE Prologue SHALL show a black screen with the title "ATLANTIS: LOST SOULS" and
   below it the prompt "Click to begin", both centred, in the project's default font.
3. WHILE the stage is TITLE, THE Prologue SHALL keep Prologue_Elapsed at 0.0 whatever delta is passed to
   `advance()`.
4. WHEN a Title_Click is received, THE Day1Scene SHALL start the SINKING stage and SHALL NOT skip.
5. WHEN a Title_Click is received, THE Day1Scene SHALL start the audio (AudioManager `reset()` then `start()`)
   while handling that same input event, with no `await` and no deferred call.
6. WHILE the stage is TITLE, THE Day1Scene SHALL keep AudioManager idle, so no sound plays before a user
   gesture.
7. THE Prologue SHALL change no property with a `Tween`.

### Requirement 3: The sinking shot scene

**User Story:** As a player, I want to see the ship roll over and sink into something old, so that I
understand what happened before I walk the corridor.

#### Acceptance Criteria

Requirement 20 replaces criteria 3.3, 3.4, 3.6, 3.7, 3.8 and 3.9 (parts, counts, cap 800, the Sea_Material
exception); the others stand.

1. THE SinkingShot SHALL be one separate scene, `res://lost_souls/level/sinking_shot.tscn`, mounted under the
   `content_root()` of the Prologue_Viewport and nowhere else.
2. THE SinkingShot SHALL build all of its geometry from `BoxMesh`, `PrismMesh`, `CylinderMesh`, `QuadMesh` and
   `PlaneMesh` resources, and SHALL load no imported model, no new texture and no new audio file.
3. THE SinkingShot SHALL contain a cruise ship made of a box hull with a wedge bow, three stacked deck boxes,
   one funnel cylinder and twelve lit window quads.
4. THE SinkingShot SHALL contain a ring of five dark cliff boxes around the ship, the caldera.
5. THE SinkingShot SHALL contain a drowned city of five broken column cylinders and eight stone block boxes,
   four of them stacked as steps, on the seabed.
6. THE SinkingShot SHALL contain twelve bubble quads that rise past the camera.
7. THE SinkingShot SHALL have a Triangle_Count of at most the Triangle_Cap (480).
8. THE SinkingShot SHALL keep the drowned city complete (five columns and eight blocks) at any Triangle_Count,
   and SHALL meet the Triangle_Cap by simplifying the cliffs first.
9. THE SinkingShot SHALL give every mesh a material that uses `ps1_surface.gdshader` from the addon.
10. THE SinkingShot SHALL contain its own `Camera3D`, its own `DirectionalLight3D` and its own
    `WorldEnvironment`, and SHALL contain no `AnimationPlayer`, no `AnimationTree` and no `Tween`.
11. THE SinkingShot SHALL provide a pure counting function whose result is read from the mesh arrays of the
    actual meshes, with no rendering, so the count runs headless.

### Requirement 4: The motion of the sinking shot

**User Story:** As a player, I want the ship to heel, roll all the way over and slide under, so that the
disaster reads as one slow, heavy movement.

#### Acceptance Criteria

Requirement 20 replaces criteria 4.2 to 4.8 and 4.10 (the 180 degree flip, the 8 second timeline, the camera
path, the fog keys and the camera-space bubbles); criteria 4.1, 4.9 and 4.11 stand.

1. THE SinkingMath SHALL compute the whole motion as a pure function `pose(t)` of the elapsed time `t`, and the
   SinkingShot and the Prologue SHALL use no `Tween` and no `AnimationPlayer` for it.
2. THE SinkingMath SHALL define the shot duration as `PrologueInfo.SINKING_S`, a value between 7.5 and 8.5
   seconds.
3. WHEN `t` is below `HEEL_START_S` (1.0), THE SinkingMath SHALL return a roll of 0.0 and a ship height of
   0.0, the ship at anchor.
4. WHILE `t` is from `HEEL_START_S` to `ROLL_END_S` (3.5), THE SinkingMath SHALL return a roll that never
   decreases and reaches exactly PI (180 degrees, fully upside down) at `ROLL_END_S`.
5. WHILE `t` is from `ROLL_END_S` to `SETTLE_S` (6.5), THE SinkingMath SHALL return a ship height that never
   increases, from 0.0 down to `SHIP_REST_Y`, which is below the water surface, with the roll held at PI.
6. THE SinkingMath SHALL return a camera position that starts above the water surface, ends below it, and moves
   with no jump larger than `CAMERA_MAX_SPEED` (30 metres per second) times the time step.
7. WHILE `t` is from `FOG_THIN_START_S` (5.5) to `FOG_THIN_END_S` (7.0), THE SinkingMath SHALL return a fog far
   distance that grows, so the fog thins just enough to show the drowned city.
8. WHEN `t` is from `HOLD_START_S` (7.0) to `SINKING_S`, THE SinkingMath SHALL return the same Pose as at
   `HOLD_START_S`, a hold of 1.0 second with the hull at rest among the ruins.
9. WHEN `t` is below 0.0 or above `SINKING_S`, THE SinkingMath SHALL return the Pose of the nearest end.
10. THE SinkingMath SHALL return bubble offsets that rise with time and that are scaled to zero before
    `UNDERWATER_S` (4.5).
11. WHILE the stage is SINKING, THE Prologue SHALL call `SinkingShot.set_time()` with Prologue_Elapsed, which
    is the sum of the `delta` values it received.

### Requirement 5: The sound of the sinking shot

**User Story:** As a player, I want to hear the hull groan as the ship rolls, so that the picture has weight.

#### Acceptance Criteria

1. THE AudioManager SHALL provide the public method `play_hull_groan()` that plays the existing `hull_groan`
   cue on the existing groan player and returns true, only while the manager is running and not ending, and
   that otherwise plays nothing and returns false.
2. WHEN `play_hull_groan()` plays the cue, THE AudioManager SHALL raise `play_count(&"hull_groan")` by one.
3. WHEN Prologue_Elapsed first reaches `SinkingMath.GROAN_S` (5.0 after Requirement 21, the start of the Fast_Roll), THE Prologue SHALL call
   `AudioManager.play_hull_groan()` exactly once.
4. THE value `GROAN_S` SHALL equal `FAST_ROLL_START_S` and lie before `ROLL_END_S`, so the groan is heard as the
   fast roll begins.
5. WHILE the stage is SINKING, THE existing ambience loop, started by the Title_Click, SHALL keep playing as the
   underwater ambience.
6. THE implementation SHALL add no audio file and SHALL change no cue slot of the AudioManager.

### Requirement 6: The text screen

**User Story:** As a player, I want the story told in a few lines, so that I know who I am and what I must do.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define `TEXT_LINES` as exactly these five strings, character for character:
   line 1 "The Atlantis anchored inside the old caldera.", line 2 "The night she overturned, all crew were trapped
   within.", line 3 "You wake to find yourself a soul.", line 4 "Seven days to find out what happened" (no full
   stop), and line 5 "Before your soul gets trapped in the Atlantis forever..." (the ellipsis is three ASCII
   full stops). (Line 2 is superseded by prologue-sound task 14: "The night she sank, all crew were trapped within.")
2. WHEN the stage becomes TEXT, THE Prologue SHALL show the Text_Screen over black in the project's default
   font, with the five lines centred and stacked in order.
3. THE PrologueInfo SHALL define `line_alpha(index, t)` so that line `index` is invisible up to
   `index * LINE_INTERVAL_S`, then fades in over `LINE_FADE_IN_S`, so the lines appear one at a time.
4. WHILE the stage is TEXT and the lines are not yet fading out, THE Prologue SHALL keep every line that has
   appeared fully visible.
5. THE Prologue SHALL keep the last line on screen for `LAST_LINE_HOLD_S` (3.0 s) before the DAY 1 fade begins.
6. WHEN the DAY 1 fade begins, THE Prologue SHALL fade the five lines out over 0.5 s, show the label "DAY 1"
   fading in and then out, and fade the black background to transparent over `DAY_FADE_S`, so the corridor
   appears behind the label.
7. WHEN `TEXT_S` seconds have passed, THE Prologue SHALL finish.
8. THE Prologue SHALL change no property with a `Tween`: every alpha is a `PrologueInfo` function of the
   elapsed time.

### Requirement 7: The hand-off to the controls card

**User Story:** As a player, I want the controls card to follow the story without a gap or a surprise click, so
that I still read the controls before I play.

#### Acceptance Criteria

1. WHEN the Prologue finishes, whether it played out or was skipped, THE Day1Scene SHALL open the
   Controls_Card WHERE Show_Controls_Card is true AND Controls_Seen is false.
2. WHEN the Prologue finishes WHERE the Controls_Card does not open, THE Day1Scene SHALL call `show_hint()` on
   the Day1Hud, as `controls-help` does.
3. WHILE the Prologue is open, THE Day1Hud SHALL keep the Hint_Line hidden and its timer stopped.
4. THE Controls_Card SHALL keep every rule of `controls-help`: its click closes it, captures the mouse in the
   same input event and marks the event handled.
5. WHILE the Card_Guard runs after the Prologue finishes, THE Day1Scene SHALL consume a left click without
   closing the Controls_Card and without a Capture_Request.
6. WHEN the Card_Guard has run out, THE Day1Scene SHALL close the Controls_Card on the next left click, as
   before this spec.
7. THE Day1Scene SHALL count the Card_Guard with `delta` in `_process`, with no timer node.

### Requirement 8: Skipping

**User Story:** As a player who has seen it, or who is in a hurry, I want to skip, so that I reach the game in
one click.

#### Acceptance Criteria

1. WHEN a left click is received AND the stage is SINKING or TEXT, THE Day1Scene SHALL call `skip()` on the
   Prologue.
2. WHEN a Title_Click is received, THE Day1Scene SHALL call `begin()` on the Prologue and SHALL NOT call
   `skip()`.
3. WHEN the `ui_cancel` action is pressed AND the stage is TITLE, SINKING or TEXT, THE Day1Scene SHALL call
   `skip()` on the Prologue.
4. WHEN `skip()` runs, THE Prologue SHALL set the stage to DONE, hide itself and emit `finished(true)`.
5. IF `skip()` or the natural end runs when the stage is already DONE, THEN THE Prologue SHALL do nothing, so
   `finished` is emitted exactly once whatever the order of a skip and the natural end.
6. WHEN the Day1Scene handles a click or an Esc press for the Prologue, THE Day1Scene SHALL mark the input event
   as handled on its viewport.
7. WHEN a Skip happens in the TITLE stage, THE Day1Scene SHALL start the audio, as the Title_Click does.
8. WHEN `advance()` is given one delta that crosses one or more stage boundaries, THE Prologue SHALL enter each
   stage in order and emit `stage_changed` once per stage entered.

### Requirement 9: The prologue plays once per session

**User Story:** As a player who was caught, I want to restart straight into the corridor, so that I do not
watch the story again.

#### Acceptance Criteria

1. THE Day1Scene SHALL hold Prologue_Seen in a `static var`, so its value survives `reload_current_scene()`
   while a new Day1Scene instance is created.
2. WHEN the Prologue finishes, THE Day1Scene SHALL set Prologue_Seen to true.
3. IF a Day1Scene instance is created while Prologue_Seen is true, THEN THE Day1Scene SHALL NOT open the
   Prologue, for example after a catch restart or the Enter restart after the ending.
4. THE Day1Scene SHALL provide `static func reset_prologue_seen()` that sets Prologue_Seen to false, so a test
   can start from a fresh session.
5. THE Prologue_Seen value SHALL be held in memory only, and SHALL NOT be written to disk, to `user://`, or
   over the network.
6. THE implementation SHALL add no autoload and no field to `GameState`.

### Requirement 10: The game waits while the prologue runs

**User Story:** As a player, I want nothing to happen to me while the story plays, so that I am not caught
before I can act.

#### Acceptance Criteria

1. WHEN the Prologue opens, THE Day1Scene SHALL set the Player's `process_mode` and, WHERE a Stalker instance
   exists, the Stalker's `process_mode` to `PROCESS_MODE_DISABLED`, after saving the prior values.
2. WHEN the Prologue finishes, THE Day1Scene SHALL restore the Player's and the Stalker's `process_mode` to the
   values they had before the Prologue opened, and a node that was `PROCESS_MODE_DISABLED` before SHALL stay so.
3. WHILE the Prologue is open, THE Day1Scene SHALL skip the chase countdown, the door clock and the interact
   checks in its `_process`, so no gameplay timer advances and the chase cannot start.
4. WHILE the Prologue is open, THE Day1Scene SHALL ignore the Tab key (the Quirk_Panel stays closed) and the
   keys 1 to 6 (no quirk value changes).
5. WHILE the Prologue is open, THE Day1Scene SHALL treat the Esc key only as a Skip: no mouse release and no
   capture.
6. WHILE the Prologue is open, THE Day1Scene SHALL ignore mouse motion, a mouse button press other than the
   left button and a mouse wheel event.
7. WHILE the Prologue is open, THE Day1Scene SHALL make no Capture_Request: not in `_ready()`, not on the
   Title_Click, not on a Skip, and not on the application focus-in notification.
8. WHEN the Prologue opens, THE Day1Scene SHALL hide the Corridor_Viewport and set the `render_target_update_mode`
   of its `content_root()` to `UPDATE_DISABLED`, after saving the prior value, so the corridor is not drawn
   behind the shot.
9. WHEN the DAY 1 fade begins or the Prologue finishes, whichever comes first, THE Day1Scene SHALL show the
   Corridor_Viewport again and restore the saved `render_target_update_mode`.
10. WHILE the Day1Scene has the Prologue open, THE Day1Scene SHALL advance the Prologue with the `delta` of its
    `_process` and SHALL NOT start the Controls_Card.

### Requirement 11: The PS1 look in a second viewport

**User Story:** As the maintainer of the PS1 addon, I want the sinking shot to use the same PS1 pipeline as
the corridor, so that the opening looks like the game and proves the addon works in a second viewport.

#### Acceptance Criteria

1. THE Prologue SHALL render the SinkingShot through a second `PS1Viewport`, the Prologue_Viewport, so the
   shot gets the vertex snap, affine texture warp, depth fog, the 320x240 render, the dither and the colour
   quantization of the addon.
2. THE Prologue SHALL set `own_world_3d` to true on the `content_root()` of the Prologue_Viewport, so the
   corridor meshes, lights and environment are not drawn in the shot and the shot is not drawn in the corridor.
3. WHEN the Prologue binds, THE Prologue SHALL keep a duplicate of the Day1Scene's current `PS1Settings` and SHALL
   apply that duplicate to the Prologue_Viewport.
4. WHILE the stage is SINKING, THE Prologue SHALL set the fog colour of the duplicate to a dark blue and its fog
   near and far distances to `SinkingMath.fog_near(t)` and `SinkingMath.fog_far(t)`, and SHALL apply the
   duplicate, so the global shader parameters carry the underwater fog.
5. WHILE the Prologue is open, THE quirk keys (1 to 6) and the Tab panel SHALL stay ignored (Requirement 10.4),
   so the shot uses the quirk toggles the player had before the Prologue, which are the defaults on a first
   run.
6. WHEN the Prologue finishes, THE Day1Scene SHALL apply its own `PS1Settings` to the Corridor_Viewport again,
   so the fog colour, near and far distances of the global shader parameters return to the corridor values.
7. THE implementation SHALL change no file under `game/addons/ps1_resurrect/`.

### Requirement 12: Fiction only, no real names

**User Story:** As the author, I want the game to name no real ship, place or event, so that the story stays
fiction and no real victim is used.

#### Acceptance Criteria

1. THE game SHALL contain, in every player-facing string of the prologue, none of the Forbidden_Names.
2. THE game SHALL contain, in no script (`.gd`), scene (`.tscn`) or resource (`.tres`) file under
   `game/lost_souls/`, any of the Forbidden_Names, compared case-insensitively.
3. THE matcher SHALL match the name Kea as a whole word only, so that words such as "keaton" and "break" do not
   match and "Kea" and "KEA." do.
4. THE words "Atlantis" and "caldera" SHALL be allowed.
5. THE test file SHALL hold the list of Forbidden_Names, and the scan SHALL read only files under
   `game/lost_souls/`, not `docs/`, not `tests/` and not `.kiro/`.
6. THE test file SHALL contain a matcher self-test with injected text, including one whole-word test for Kea.
7. THE SinkingShot SHALL show no real name, no real text and no real photograph or logo: it uses primitive
   meshes and flat colours only.
8. THE implementation SHALL NOT change `.kiro/steering/product.md`.

### Requirement 13: The reference document

**User Story:** As the author of the write-up, I want the inspirations recorded outside the game, so that the
sources and their roles are honest and the game stays free of them.

#### Acceptance Criteria

1. THE Agent SHALL create `docs/prologue-references.md` whose first heading is exactly "Inspiration only.
   Nothing here is named, shown or quoted in the game."
2. THE Reference_Doc SHALL list seven references, each with its role and its links, written as in the design:
   MS Sea Diamond (setting), Costa Concordia (roll-over motion), Antikythera wreck (the "something old down
   there"), MS Express Samina (matches the clue note), HMHS Britannic (how a large hull lies on the bottom),
   Nuestra Senora de las Mercedes (not used, reference only) and SS Sapona (not used, reference only).
3. THE Reference_Doc SHALL record the HMHS Britannic link with the host `en.wikipedia.org`, and SHALL note that
   the link was supplied with the host `en.wikipedia.com`, which is not the Wikipedia host, and was corrected.
4. THE Reference_Doc SHALL be the only place outside the test file where the Forbidden_Names appear in the
   project's deliverables.

### Requirement 14: The prologue screens fit the window

**User Story:** As a player on a small laptop, I want the title and the text to fit the window, so that no line
is cut off.

#### Acceptance Criteria

1. WHEN the Title_Screen is laid out at each of the Window_Layout_Sizes, THE Prologue SHALL place the title and
   the prompt inside the window, centred horizontally within 2 px, with the prompt below the title.
2. WHEN the Text_Screen is laid out at each of the Window_Layout_Sizes, THE Prologue SHALL place the five
   lines inside the window with at least 24 px to each window edge, in order from top to bottom with no
   overlap, centred horizontally within 2 px.
3. WHEN the "DAY 1" label is laid out at each of the Window_Layout_Sizes, THE Prologue SHALL place it inside
   the window and centred within 2 px.
4. THE Prologue SHALL be drawn on a `CanvasLayer` at layer 30, above the Day1Hud (layer 10), the Controls_Card
   and the Quirk_Panel (layer 20).
5. THE Prologue SHALL build the Title_Screen and the Text_Screen from container nodes and labels, with the
   project's default font and no hand-placed offsets inside the screens.

### Requirement 15: Test seams and the existing tests

**User Story:** As a maintainer, I want the existing tests to stay unchanged in meaning, so that the new
prologue cannot hide a regression.

#### Acceptance Criteria

1. THE Day1Scene SHALL provide the public variable `show_prologue` (default true), read once in `_ready()`, so
   a test sets it before `add_child`.
2. WHERE `show_prologue` is false, THE Day1Scene SHALL behave exactly as before this spec, including the audio
   start in `_ready()` and the Controls_Card at scene start.
3. THE spawn helper `_spawn_day1` in `game/tests/stalker_smoke_base.gd` SHALL take a second parameter
   `with_prologue` (default false) and set `show_prologue` from it before `add_child`, and `_spawn_manual` and
   `_restart_scene` SHALL pass it on.
4. THE spawn helper `_spawn_scene` in `game/tests/test_day1_smoke.gd` and the spawn helper `_spawn_day1` in
   `game/tests/test_audio_smoke.gd` SHALL set `show_prologue` to false next to `auto_restart`.
5. THE implementation SHALL edit no existing test body.
6. THE tests SHALL never call `reload_current_scene()`, and SHALL simulate a restart through the path used by
   `test_controls_card_scene.gd`.
7. EACH test file SHALL have at most 20 public test methods and at most 1000 lines.

### Requirement 16: Scope and independence

**User Story:** As the addon's maintainer, I want this game-side feature to leave the addon and the shared
code alone.

#### Acceptance Criteria

1. THE implementation SHALL leave every file under `game/addons/ps1_resurrect/` unchanged.
2. THE implementation SHALL leave `player.gd`, `flashlight.gd`, `stalker.gd`, `stalker_logic.gd`,
   `day1_controls_card.gd`, `day1_controls_card.tscn`, `controls_info.gd`, `day1_quirk_panel.gd`,
   `day1_quirk_panel.tscn` and `project.godot` unchanged.
3. THE implementation SHALL leave the `[autoload]` list of `project.godot` exactly `GameState` and
   `AudioManager`.
4. THE implementation SHALL change `audio_manager.gd` only by adding `play_hull_groan()`.
5. THE implementation SHALL add no network call, no analytics, no `user://` access, no `Tween` and no
   `AnimationPlayer` to the prologue.
6. THE implementation SHALL add no addon, no MCP server and no dependency.

### Requirement 17: Web build and publication

**User Story:** As a judge, I want the live web build to open with the story, so that I understand the game in
one click.

#### Acceptance Criteria

1. WHEN the code and tests are complete, THE Agent SHALL run `tools/export_web.ps1` and the export SHALL exit
   with code 0, with no forbidden fragment found in the pack scan.
2. WHEN the export succeeds, THE Agent SHALL report the sizes of `index.pck`, of `build/web/` and of the zip,
   and THE sizes SHALL stay within the provisional budget: total 50 MB, `index.pck` 8 MB, zip 15 MB.
3. WHEN the export succeeds, THE Agent SHALL commit the tracked changes, run
   `git add -- game/addons game/lost_souls game/tests .kiro` before the publish so the `.import` stat noise is
   cleared, confirm `git status --porcelain` is empty, and run `tools/publish_web.ps1` from that clean tree.
4. WHEN the publish succeeds, THE Agent SHALL push `gh-pages` and the feature branch with explicit refspecs of
   the form `git push origin refs/heads/X:refs/heads/X`, with no `--force`, no `--force-with-lease` and no `+`
   refspec.
5. THE Agent SHALL set the upstream of `feature/prologue` to `origin/feature/prologue`.
6. THE Agent SHALL push nothing to `main` and SHALL open no pull request: the user opens it.
7. IF the sandbox does not allow the Agent to run `tools/publish_web.ps1`, THEN THE Agent SHALL report that and
   leave the publish and the pushes to the orchestrator.

### Requirement 18: Documentation

**User Story:** As the author of the write-up, I want the docs to say exactly what was checked and what was
not, so that no claim goes beyond the evidence.

#### Acceptance Criteria

1. THE `docs/web-build.md` browser checklist SHALL contain a new row E: the prologue plays (title, sinking
   shot, text, then the controls card), a click or Esc skips, audio starts after the title click, and the
   frame rate during the sinking shot is acceptable, with the Chrome and Firefox cells NOT VERIFIED.
2. THE `docs/web-build.md` SHALL state that Firefox is deferred by the user and not tested yet, and SHALL NOT mark
   any Firefox cell as checked.
3. THE `docs/progress.md` SHALL receive a session entry for this spec, including the decisions and the sizes.
4. THE `docs/kiro-usage.md` SHALL receive a bullet stating that Claude researched the references, the user
   proposed the prologue design, and Kiro built it.
5. THE implementation SHALL NOT change `.kiro/steering/product.md`.

### Requirement 19: OPTIONAL, last code task: the Day_Line in the HUD

**User Story:** As a player, I want the HUD to tell me it is Day 1 of 7 once I can move, so that the 7-day
deadline from the story stays in view.

This requirement is optional. It is queued after every other code task and is not on the critical path. It
is still a normal task with no `*` marker. If time is short, the user may remove task 8 of `tasks.md`, and no
other task depends on it.

#### Acceptance Criteria

1. WHEN the Controls_Card closes AND the Prologue was shown in this session, THE Day1Hud SHALL show the line
   "DAY 1 - 7 DAYS REMAIN" for `DAY_LINE_DURATION_S` (4.0) seconds, counted with `delta`, with no `Tween`.
2. WHEN the Day_Line has run for `DAY_LINE_DURATION_S`, THE Day1Hud SHALL hide it and start the Hint_Line,
   so the Day_Line precedes the Tab hint and the two never show together.
3. WHERE the Prologue was not shown (Show_Prologue false, or Prologue_Seen true at scene start), THE Day1Hud
   SHALL NOT show the Day_Line, and the Hint_Line SHALL start as in `controls-help`.
4. WHEN the Day1Hud is laid out at each of the Window_Layout_Sizes, THE Day1Hud SHALL place the Day_Line inside
   the window and centred within 2 px.
5. THE implementation SHALL keep every existing `Day1Hud` behaviour unchanged.

### Requirement 20: Change request: a realistic capsize shot

> Superseded by prologue-sound task 14: the capsize, the roll and the 12 s shot are replaced by a 20 s shot with an upright sinking.

**User Story:** As a player, I want the ship to rock at anchor, list, roll onto its side and sink while the sea
closes over it, so that the opening shot looks like a real ship going down and not like a toy turning over.

The user found five problems in rendered frames of the first build: the 180 degree flip, a sea that looked like
the sky, a ship too small and too tall with one row of windows, camera-bound bubbles and a camera that did not
follow the ship, and a flat cliff ring. This requirement reworks the shot only. The title, the five text lines,
the skip rules, the Day_Line and the once-per-session rules are unchanged.

Requirement 21 amends the times, the sink depth and the camera of criteria 20.2 to 20.6, 20.12, 20.13, 20.15 to
20.17, 20.19 and 20.23.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define `SINKING_S` as 12.0, so `TOTAL_S` is 24.0, and SHALL leave `TEXT_S`,
   `LAST_LINE_START_S` and `DAY_START_S` unchanged.
2. WHILE `t` is below `LIST_START_S` (3.0), THE SinkingMath SHALL return a roll of 0.0, a ship height of 0.0 and
   a rock whose absolute value never exceeds 2 degrees and reaches at least 1 degree.
3. WHEN `t` is at least `ROCK_END_S` (4.0), THE SinkingMath SHALL return a rock of 0.0.
4. WHILE `t` is from `LIST_START_S` (3.0) to `FAST_ROLL_START_S` (6.0), THE SinkingMath SHALL return a roll that
   never decreases and that is 20 degrees, within 2 degrees, at `FAST_ROLL_START_S`.
5. WHILE `t` is from `FAST_ROLL_START_S` to `ROLL_END_S` (8.0), THE SinkingMath SHALL return a roll that never
   decreases, that rises faster than during the list, and that is between 90 and 110 degrees at `ROLL_END_S`.
6. WHILE `t` is from `FAST_ROLL_START_S` to `ROLL_END_S`, THE SinkingMath SHALL return a ship height that is
   strictly lower at `ROLL_END_S` than at `FAST_ROLL_START_S` and at most the negative of `SHIP_BEAM_M` at
   `ROLL_END_S`, so the waterline covers the hull during the roll.
7. THE SinkingMath SHALL return a ship height that never increases from 0.0 to `SINKING_S`.
8. THE SinkingMath SHALL return a roll between 0.0 and 110 degrees at every `t`, so the ship is never upside
   down.
9. WHILE `t` is from `ROLL_END_S` to `SETTLE_S` (11.0), THE SinkingMath SHALL return a ship height that sinks the
   ship on its side to `SHIP_REST_Y`, with `SEABED_Y` below `SHIP_REST_Y` and `SHIP_REST_Y` below `SEABED_Y` plus
   `SHIP_EXTENT_M`, so the hull rests on the seabed partly buried.
10. WHEN `t` is at least `SETTLE_S`, THE SinkingMath SHALL return a pitch between 3 and 15 degrees, so the ship
    rests tilted.
11. WHEN `t` is from `HOLD_START_S` (11.0) to `SINKING_S`, THE SinkingMath SHALL return the same Pose as at
    `HOLD_START_S`.
12. WHEN `t` is below `FLICKER_START_S` (5.5), THE SinkingMath SHALL return a light level of 1.0 for every deck.
13. WHEN `t` is at least `LIGHTS_OUT_S` (6.0), THE SinkingMath SHALL return a light level of 0.0 for every deck,
    and every deck SHALL go out at a different time between `FLICKER_START_S` and `LIGHTS_OUT_S`, lowest
    deck first.
14. THE value `GROAN_S` SHALL equal `FAST_ROLL_START_S`.
15. THE SinkingMath SHALL return a camera that starts between 3 and 5 metres above `SURFACE_Y` and between 30 and
    40 metres from the ship, so the ship fills between 25 and 45 percent of the frame width.
16. THE SinkingMath SHALL return a camera position that moves by at most `CAMERA_MAX_SPEED` (15 metres per
    second) times the time step, and that ends below `SURFACE_Y`.
17. WHILE `t` is from `ROLL_END_S` to `SINKING_S`, THE SinkingMath SHALL return a camera target within 4 metres
    of the ship position, so the ship stays in frame while it sinks past.
18. THE SinkingMath SHALL return a fog near distance below the fog far distance at every `t`.
19. WHILE `t` is from `FOG_REVEAL_START_S` (9.0) to `SINKING_S`, THE SinkingMath SHALL return a fog far distance
    that never decreases, that is below the camera distance to the farthest point of the drowned city at
    `FOG_REVEAL_START_S` and above it at `SINKING_S`.
20. THE SinkingShot SHALL contain one water plane, lighter than the sky colour of its own `WorldEnvironment`,
    subdivided into 6 by 6 cells, whose Sea_Material displaces the vertices by a wave computed from an
    `elapsed` uniform that `set_time()` sets, applies the PS1 vertex snap, and disables face culling.
21. THE SinkingMath SHALL provide the pure function `wave_height(x, z, elapsed)` that mirrors the Sea_Material
    wave, with an absolute value of at most `WAVE_AMPLITUDE_M` (0.4).
22. THE Sea_Material SHALL show a brighter band in its albedo in the direction of the Moon light, and THE
    SinkingShot SHALL contain one thin horizon quad where the sea meets the sky.
23. THE SinkingShot SHALL contain `FOAM_COUNT` (5) white foam quads at the waterline of the ship, and THE
    SinkingMath SHALL return a foam scale above 0.0 only from `FAST_ROLL_START_S` to `FOAM_END_S` (8.5).
24. THE SinkingShot SHALL contain a ship whose length is between 6.5 and 7.5 times its beam, with a dark navy hull
    box and bow wedge, four white deck boxes above the hull, a strip of window quads on every deck, five orange
    lifeboat boxes, one funnel cylinder and one mast box.
25. THE SinkingShot SHALL give every material a night colour with no channel above 0.85 and no bright red
    (red above 0.7 with green and blue below 0.4) and no bright yellow (red and green above 0.6, blue below
    0.3).
26. WHEN `t` passes a deck's light-out time, THE SinkingShot SHALL darken the window quads of that deck and of no
    other deck.
27. THE SinkingMath SHALL define `BUBBLE_COUNT` as 24, and THE SinkingShot SHALL hold that many bubble quads
    whose side lengths are between 0.1 and 0.3 metres.
28. THE SinkingMath SHALL return bubble world positions that start at a point of the hull or the funnel at the
    emission time of the bubble, rise with time, and do not depend on the camera.
29. WHILE `t` is before the emission time of a bubble, THE SinkingMath SHALL return a bubble scale of 0.0.
30. THE SinkingShot SHALL contain eight cliff boxes in four stacks of two, at different yaw angles and heights,
    each lower box darker than the box above it.
31. THE SinkingShot SHALL contain `VILLAGE_COUNT` (14) small warm light quads along the top of the cliff rim, and
    no `OmniLight3D` and no `SpotLight3D`.
32. THE SinkingShot SHALL have a Triangle_Count of at most the Triangle_Cap (800), counted from the mesh arrays
    with every `MultiMesh` instance, and SHALL keep the drowned city complete (five columns and eight blocks).
33. IF the Triangle_Count exceeds the Triangle_Cap, THEN THE implementation SHALL cut the cliff boxes first, then
    the water subdivision, the village lights and the bubbles, and SHALL leave the ship and the city unchanged.
34. THE implementation SHALL change no file under `game/addons/ps1_resurrect/`, SHALL add no model, no texture,
    no audio file and no `.gdshader` file, and SHALL name no real ship, place or event.

### Requirement 21: Change request: camera and timing pass

> Superseded by prologue-sound task 14: the roll-toward camera side, `ROLL_END_S` and the 12 s timing no longer exist.

**User Story:** As a player, I want to watch the capsize from a three-quarter view off the bow, with the ship
listing sooner, staying partly above the water longer and going under slowly, and with no bright wedge in the
water once the camera is below the surface, so that the roll reads as the superstructure tipping toward me and
the sinking is not over in a blink.

This is a final small pass on the sinking shot: camera and timing only, no new geometry, except the optional
criteria 21.18 to 21.20, which may only reposition existing cliff boxes or add a few quads inside the 800
triangle cap. Requirement 21 replaces criteria 20.2 to 20.6, 20.12, 20.13, 20.15 to 20.17, 20.19 and 20.23 where
they name a time, a sink depth or a camera position; every other criterion of Requirement 20 stands.

#### Acceptance Criteria

1. THE SinkingMath SHALL define `BOW_DIRECTION` as the world vector +X, `BEAM_AXIS` as the world vector +Z and
   `ROLL_TOWARD_SIGN` as +1.0, so the ship's bow points along +X and a positive roll tips the ship's up axis
   toward +Z.
2. THE SinkingMath SHALL return, for every `t`, a camera whose horizontal bearing from `BOW_DIRECTION` (the angle
   between +X and the horizontal vector from the ship's axis to the camera) is between 40 and 50 degrees.
3. THE SinkingMath SHALL return, for every `t`, a camera position whose offset along `BEAM_AXIS` has the sign of
   `ROLL_TOWARD_SIGN`, and whose offset along `BOW_DIRECTION` is positive, so the camera is off the bow on the
   side the ship rolls toward.
4. WHILE `t` is from 0.0 to `SURFACE_BREAK_S`, THE SinkingMath SHALL return a camera height of 3 to 5 metres
   above `SURFACE_Y`, and at `t` = 0.0 a distance from the ship of 30 to 40 metres.
5. THE SinkingMath SHALL keep `CAMERA_MAX_SPEED` at 15.0 metres per second, and SHALL return a camera position
   that moves by at most `CAMERA_MAX_SPEED` times the time step.
6. WHILE `t` is from `ROLL_END_S` to `SINKING_S`, THE SinkingMath SHALL return a camera target equal to the
   ship position `(0, ship_y(t), 0)`, so the camera follows the ship down and frames the resting hull among the
   columns at the end.
7. WHEN `t` is at least `UNDERWATER_S` plus 0.5 seconds, THE SinkingMath SHALL return a camera position below
   `SURFACE_Y`.
8. THE SinkingMath SHALL define `LIST_START_S` as 2.0, `ROCK_END_S` as 2.0, `FAST_ROLL_START_S` as 5.0,
   `ROLL_END_S` as 8.0, `SURFACE_BREAK_S` as 8.0, `UNDERWATER_S` as 8.5 and `FOG_REVEAL_START_S` as
   `PrologueInfo.SINKING_S` minus 3.0 (9.0).
9. THE SinkingMath SHALL return a rock that never exceeds 2 degrees, reaches at least 1 degree before
   `ROCK_END_S` and is 0.0 from `ROCK_END_S` on.
10. WHILE `t` is from `LIST_START_S` to `FAST_ROLL_START_S`, THE SinkingMath SHALL return a roll that never
    decreases and that is 20 degrees, within 2 degrees, at `FAST_ROLL_START_S`; WHILE `t` is from
    `FAST_ROLL_START_S` to `ROLL_END_S`, the roll SHALL rise faster than during the list and end between 90
    and 110 degrees.
11. THE SinkingMath SHALL provide the pure function `hull_top_y(t)`, the highest world height of the eight
    corners of the ship's bounding box under `ship_transform(t)`, and SHALL return `hull_top_y(SURFACE_BREAK_S)`
    above `SURFACE_Y`, so part of the hull is above the water at 8 seconds.
12. THE SinkingMath SHALL define `SUBMERGED_S` as at least 9.5 and at least `SURFACE_BREAK_S` plus 1.5, SHALL
    return `hull_top_y(t)` at or below `SURFACE_Y` for every `t` from `SUBMERGED_S` on, and SHALL return a
    first time after `SURFACE_BREAK_S` at which `hull_top_y(t)` reaches `SURFACE_Y` that is at least
    `SURFACE_BREAK_S` plus 1.5 seconds, so the final drop below the surface takes at least 1.5 seconds.
13. THE SinkingMath SHALL return a ship height that never increases and that is strictly lower at `ROLL_END_S`
    than at `FAST_ROLL_START_S`.
14. THE SinkingMath SHALL define `FLICKER_START_S` and `GROAN_S` as equal to `FAST_ROLL_START_S`, SHALL return a
    light level of 0.0 for every deck from `LIGHTS_OUT_S` (`FLICKER_START_S` plus 0.5) on, and SHALL leave
    `BUBBLE_COUNT` at 24.
15. WHILE `t` is from `FOG_REVEAL_START_S` to `SINKING_S`, THE SinkingMath SHALL return a fog far distance that
    never decreases, so the underwater murk lifts over the last 3 seconds of the 12 second shot.
16. THE Sea_Material SHALL branch on `FRONT_FACING` in its fragment function: on the back face (seen from below
    the surface) it SHALL drop the moon band and multiply the albedo by `BACK_FACE_DIM`, a value of at most 0.35.
17. WHILE the camera is below the surface, THE rendered frames at 9, 10 and 12 seconds SHALL have a mean
    luminance of the top third of the image at or below `UNDERWATER_TOP_LUMINANCE_MAX` (0.15), so no bright
    wedge remains from 9 seconds on.
18. WHERE the optional sky item is built, THE SinkingShot SHALL contain `STAR_COUNT` (5) star quads in one
    `MultiMeshInstance3D`, each above every cliff top as seen from the camera at 0.0 seconds, counted in the
    triangle table.
19. WHERE the optional cliff item is built, THE SinkingShot SHALL place the eight existing cliff boxes in four
    stacks at three or more different distances from the ship, spread over at least 40 metres, on the side of
    the ship away from the camera, with no box added or removed.
20. THE SinkingShot SHALL keep a Triangle_Count of at most 800, with the guard test unchanged, and SHALL add no
    mesh other than the optional star quads of criterion 21.18.
21. THE implementation SHALL change no file under `game/addons/ps1_resurrect/`, SHALL add no model, texture,
    audio file or `.gdshader` file, and SHALL leave the title, the five text lines, the skip rules and the
    once-per-session rule unchanged.

### Requirement 22: Fixes from the live Chrome check

**User Story:** As a player, I want the corridor to be visible after the prologue and the story told one line at a
time in the style of the "DAY 1" label, so that the game is playable after the intro and the text is easy to read.

A live check in Chrome found two defects. First, after the prologue the corridor view stayed frozen on a
zoomed-in wall until the user pressed key 4 (post pass off). The PostRect `ShaderMaterial` in
`ps1_viewport.tscn` is a `sub_resource` without `resource_local_to_scene`, so every PS1Viewport instance shares one
material. The prologue's PS1Viewport set `source_tex` to its own SubViewportA texture and overwrote the corridor
viewport's binding; the prologue viewport was then freed and the corridor's PostRect kept sampling a dead texture.
Key 4 bypasses SubViewportB, which is why the corridor came back. Second, the text stage showed all five lines
stacked, which the user wants replaced by one line at a time. Requirement 22 replaces criteria 6.2 to 6.5 and 6.7
where they name stacked lines or the old timing, and replaces the rule in criteria 16.1, 20.34 and 21.21 that no
addon file changes: only `ps1_viewport.gd` and `CHANGELOG.md` in the addon may differ from `origin/main`. Every
other criterion stands.

#### Acceptance Criteria

1. WHEN a PS1Viewport becomes ready, THE PS1Viewport SHALL assign its PostRect a duplicate of the scene's
   `ShaderMaterial` and SHALL set `source_tex` on that duplicate to its own SubViewportA texture.
2. WHEN two PS1Viewport instances are ready at the same time, THE PS1Viewport SHALL give them PostRect materials
   that are different objects, and each instance's `source_tex` SHALL be its own SubViewportA texture.
3. WHEN the prologue finishes by reaching the end of the text stage, THE Day1Scene SHALL keep the corridor
   PS1Viewport's `source_tex` equal to the corridor's own SubViewportA texture.
4. WHEN the prologue finishes by a skip, THE Day1Scene SHALL keep the corridor PS1Viewport's `source_tex` equal to
   the corridor's own SubViewportA texture.
5. THE PS1Viewport SHALL depend on no game code, and the diff of `game/addons` against `origin/main` SHALL list only
   `ps1_viewport.gd` and `CHANGELOG.md`.
6. THE addon `CHANGELOG.md` SHALL record the material fix as a line under an `Unreleased` heading, and SHALL leave
   the `1.0.0` entry unchanged.
7. WHEN the stage is TEXT, THE Prologue SHALL show one line at a time in a single label, centred in the same
   position, font, colour and alignment as the `DayLabel`, and SHALL show no other text line at the same time.
8. THE PrologueInfo SHALL define `LINE_SLOT_S` as 3.0, `LAST_LINE_SLOT_S` as 4.0 and `LINE_FADE_S` as 0.5.
9. THE PrologueInfo SHALL define `DAY_START_S` as 4 times `LINE_SLOT_S` plus `LAST_LINE_SLOT_S` (16.0), `TEXT_S` as
   `DAY_START_S` plus `DAY_FADE_S` (17.0) and `TOTAL_S` as `SINKING_S` plus `TEXT_S` (29.0).
10. THE PrologueInfo SHALL provide the pure function `line_alpha(index, text_t)` that returns 0.0 before the line's
    slot, rises from 0.0 to 1.0 over `LINE_FADE_S`, holds at 1.0, falls from 1.0 to 0.0 over the last `LINE_FADE_S`
    of the slot, and returns 0.0 after the slot, where slot `i` starts at `i` times `LINE_SLOT_S` and lasts
    `LINE_SLOT_S` for lines 1 to 4 and `LAST_LINE_SLOT_S` for line 5.
11. THE PrologueInfo SHALL return, for every text time from 0.0 to `TEXT_S`, a `line_alpha` above 0.0 for at most
    one line index.
12. THE PrologueInfo SHALL return a `line_alpha` of 1.0 for each line at every time during that line's hold: 2.0 s
    for lines 1 to 4 and 3.0 s for line 5.
13. THE PrologueInfo SHALL keep the order and the exact characters of the five `TEXT_LINES` strings unchanged.
14. WHEN the text time reaches `DAY_START_S`, THE Prologue SHALL start the "DAY 1" fade as before.
15. WHEN the user clicks or presses Esc during the text stage, THE Prologue SHALL skip as before.
16. THE Prologue layout SHALL fit the line label inside the window with at least 24 px to each window edge and
    centred within 2 px, at 1152x648 and at 1024x600, for the longest of the five lines.

## Out of Scope

- Any real name, place, date, death toll, victim, photograph or logo in the game (Requirement 12).
- New models, textures, sounds or music. The shot uses primitive meshes, flat colours and the existing cues.
- Voice-over, subtitles in another language, or localization.
- Replaying the prologue on demand, a menu entry for it, or a "do not show again" option.
- Keyboard or gamepad dismissal other than Esc.
- Touch input.
- Days 2 to 7 and the outside map. They stay roadmap items in `product.md`.
- Verifying audio unlock, pointer lock, the console and the frame rate in a real Chrome or Firefox (the user
  does that).
- Any change to the addon, the Player, the flashlight, the stalker, the controls card or the Tab panel.

## Open Questions

None block the build. Two choices were made without asking, and the design records both so the user can
change them:

1. **Triangle cap 480, not 400 (raised to 800 by Requirement 20).** The first build measured 480 triangles.
   The capsize rework needs more parts (four decks, windows on every deck, lifeboats, eight cliff boxes, a
   subdivided sea, foam and village lights), and the user allowed 800. The cap is now 800.
2. **The Day_Line precedes the Tab hint.** If the user prefers it to replace the hint, task 8.1 changes by one
   line.

## Risks

1. **Web frame rate in the sinking shot.** The shot adds a second `PS1Viewport` (a 320x240 render and a post
   pass), fog that changes every frame, 12 bubble quads and 480 triangles. The corridor viewport is
   hidden and its update disabled (Requirement 10.8), so only one 3D scene renders at a time. No frame-rate
   change is expected; 60 fps is NOT VERIFIED until the user measures it. A drop during the shot is
   acceptable (Requirement 18.1).
2. **Audio unlock.** Browsers keep audio suspended until a user gesture. The title click starts the audio in
   the same input event, with no `await` (Requirement 2.5). Starting audio in `_ready()` would be silent on
   the web and would play the corridor drips behind the title on desktop, so `_bind_audio()` waits while the
   Prologue is pending.
3. **Skip race.** A skip and the natural end can arrive in the same frame, and the second click of a double
   click can arrive while the card opens. `finish()` is idempotent (Requirement 8.5) and the Card_Guard eats
   the click (Requirement 7.5).
4. **Triangle budget.** The primitive counts are the documented ones, but `CylinderMesh` defaults to four
   rings, which would multiply the side faces. The design sets `rings = 1` and the guard test counts from the
   real arrays, so a wrong assumption fails a test, not the frame rate.
5. **PS1 shaders in a second viewport.** The shader globals are shared by every viewport. A second
   `PS1Viewport` works only if its `SubViewport` has its own 3D world, or it would draw the corridor too.
   The design sets `own_world_3d = true` and a test checks it (Requirement 11.2). The fog globals are changed
   during the shot and restored by applying the Day1Scene's own settings (Requirement 11.6).
6. **Web pointer lock stays with the card click.** The prologue never captures the mouse. The Controls_Card
   click captures it, as `controls-help` built.
7. **Stalker and Player must not process.** They live in the corridor scene, which is already loaded behind
   the prologue. The prologue overlays the loaded scene instead of replacing it (Resolved Decision 1) and
   uses the existing pause helpers and the `_process` gate.
8. **Window text fit.** The longest line has 55 characters. The Text_Screen wraps at a fixed width of 640 px
   and the layout tests run at 1024x600 and 1152x648.
9. **Real-world resemblance.** The shot is a generic ship in a generic ring of cliffs. The test and the
   Reference_Doc keep the names out; the review of the finished shot is the user's job.

## Resolved Decisions

1. **Overlay, not replace.** The Day1Scene still mounts the corridor, the Player and the Stalker in `_ready()`,
   as today. The Prologue is a `CanvasLayer` at layer 30 above everything, with its own black background. The
   corridor viewport is hidden and its update disabled while the prologue runs. A replace (loading the
   corridor after the story) would change `_ready()`, the audio start order and every existing test; the
   overlay changes none of them when `show_prologue` is false.
2. **Own `PS1Viewport` with its own world.** The 3D shot lives in a second `PS1Viewport`, not in the corridor
   viewport and not in a plain `SubViewport`, so it uses the addon's post pass, the same shaders and the
   same look. `own_world_3d = true` isolates it from the corridor.
3. **Quirk keys are ignored during the prologue.** Tab and 1 to 6 are ignored (Requirement 10.4), so the shot
   shows the quirk state the player had before it. On a first run that is the default (all on). The PS1
   settings stay live in the sense that the shot reads the same global shader parameters; they cannot be
   changed while it plays.
4. **The title click begins; later clicks skip.** A click on the title cannot skip a story that has not
   started. Esc at the title does skip. Esc and click both start the audio when they are the first gesture.
5. **Audio starts on the first gesture, not in `_ready()`.** `_bind_audio()` does not call `_restart_audio()`
   while the Prologue is pending. The Title_Click or a Skip calls it once.
6. **`PrologueInfo` holds the timeline, `SinkingMath` holds the motion.** Both are pure scripts with a
   `class_name` and no scene, so they get tests before any scene uses them (testing steering).
7. **Time is an accumulated `delta`.** The Prologue adds the `delta` it receives and derives the stage, the
   alphas and the pose from that one number. No `Tween`, no `AnimationPlayer`, no timer node.
8. **Triangle cap 480.** See Open Question 1. The guard test uses 480 and the per-group numbers of the design.
9. **A new `AudioManager.play_hull_groan()`.** The only public way to play a cue on demand did not exist (the
   groan fires from a random timer). One small method reuses the existing player, slot and counter.
10. **Card_Guard of 0.4 s.** It sits in the Day1Scene, so the Controls_Card keeps its rules unchanged.
11. **The Day_Line precedes the Tab hint** (optional Requirement 19).
12. **Seed 42, 500 iterations** for every property test, as in the other specs.
