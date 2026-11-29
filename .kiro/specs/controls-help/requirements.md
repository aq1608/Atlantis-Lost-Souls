# Requirements Document

## Introduction

The `controls-help` feature makes every control of *Atlantis: Lost Souls* Day 1 visible to a new player,
twice. At the start of the first run a centred card titled "CONTROLS" lists all eight controls and waits
for a click. The same controls are summarised again as one line in the Tab panel. Both read one table, so
the two places can never disagree. The game is playable in a browser, where judges open it cold, so a
player who does not know that F is the flashlight or that Esc releases the mouse is the main user.

The card also fixes a web problem. `docs/web-build.md` records that `Day1Scene._ready()` calls
`_capture_mouse()` at startup, which makes the browser log a pointer-lock error before the first click,
because pointer lock only works inside a user gesture. With the card, the first click is the capture:
`_ready()` no longer requests capture at all, and the card's click closes the card and captures the mouse
in the same input event.

**Builds on (consumed unchanged unless listed below):** `quirk-toggle-menu` (`Day1QuirkPanel`, the
`process_mode` pause pattern, the Hint_Line), `stalker-enemy` (`Stalker`, the chase countdown),
`first-person-controller` (`Player`), `flashlight`, `audio-atmosphere` (`AudioManager`) and
`web-export-and-addon-release` (`tools/export_web.ps1`, `tools/publish_web.ps1`, `docs/web-build.md`).

**Changed by this spec:** `game/lost_souls/level/day1_scene.gd`, `game/lost_souls/ui/day1_quirk_panel.gd`
and `.tscn`, and the test helpers and tests listed in `design.md`. **Added:** `ControlsInfo`
(`game/lost_souls/ui/controls_info.gd`), `Day1ControlsCard` (`game/lost_souls/ui/day1_controls_card.gd`
and `.tscn`) and their tests. **Not touched:** `game/addons/ps1_resurrect/`, `player.gd`, `flashlight.gd`,
`stalker.gd`, `stalker_logic.gd`, `day1_hud.gd`, `day1_hud.tscn`, `project.godot` (no new Input Map action)
and the `[autoload]` list (still exactly `GameState` and `AudioManager`).

**Controls verified against the project.** Before writing this spec, each of the eight controls was
checked against `game/project.godot` and the code. All eight match; none had to be changed or dropped.

| Control shown | Input Map action | Binding in `project.godot` | Read by |
| --- | --- | --- | --- |
| W A S D, Move | `move_forward`, `move_left`, `move_back`, `move_right` | physical 87, 65, 83, 68 | `player.gd` (`Input.get_vector`) |
| Mouse, Look | none (mouse motion event) | n/a | `day1_scene.gd` `_forward_look` |
| Shift, Sprint | `sprint` | physical 4194325 (Shift) | `player.gd` (`is_action_pressed`) |
| F, Flashlight | `flashlight_toggle` | physical 70 | `flashlight.gd` |
| E, Interact | `interact` | physical 69 | `day1_scene.gd` `_update_interact` |
| Tab, PS1 settings | `ps1_toggle_panel` | physical 4194306 (Tab) | `day1_scene.gd` `_input` |
| 1-6, Toggle PS1 quirks | `ps1_toggle_snap`, `_affine`, `_fog`, `_post`, `_quant`, `_dither` | physical 49 to 54 | `day1_scene.gd` `QUIRK_ACTIONS` |
| Esc, Release the mouse | `ui_cancel` (built-in) | Escape | `day1_scene.gd` `_handle_capture` |

One nuance, not a mismatch: Esc releases the mouse only while it is captured (`_handle_capture`). On the
card screen the mouse is not captured, so Esc has nothing to release, which is consistent with Requirement 4.

## Glossary

- **ControlsInfo**: The new script `game/lost_souls/ui/controls_info.gd` with `class_name ControlsInfo`,
  holding the Controls_Table and the pure function `summary_line()`. It is not an autoload.
- **Controls_Table**: The constant `ControlsInfo.ROWS`, an array of eight dictionaries. Each has `keys`
  (the key text shown), `label` (the description), `actions` (the Input Map actions behind the keys, empty
  for the mouse row) and `summary` (true when the row appears in the Controls_Line).
- **Controls_Card**: The new scene and script `Day1ControlsCard` under `game/lost_souls/ui/`, a
  `CanvasLayer` overlay with the title, the Controls_Grid and the Card_Footer.
- **Controls_Grid**: The two-column `GridContainer` of the Controls_Card: column 1 the key text, column 2
  the description in grey 0.6.
- **Card_Footer**: The `Label` "Click to start" at the bottom of the Controls_Card.
- **Card_Click**: A left mouse button press delivered to `Day1Scene._input` while the Controls_Card is open.
- **Controls_Seen**: The static variable `Day1Scene._controls_seen`. True once the Controls_Card has been
  closed in this session.
- **Show_Controls_Card**: The public variable `Day1Scene.show_controls_card` (default true). A test seam in
  the style of `auto_restart`: when false, the Day1Scene never opens the Controls_Card.
- **Controls_Line**: The new `Label` named `ControlsLine` in the Quirk_Panel, under the VolumeRow, showing
  "Controls: " followed by `ControlsInfo.summary_line()`.
- **Quirk_Panel**: The existing `Day1QuirkPanel` (Tab overlay), changed only by the Controls_Line.
- **Day1Scene**: The existing top-level scene controller `game/lost_souls/level/day1_scene.gd`.
- **Day1Hud**: The existing HUD (`day1_hud.gd`), unchanged. Provides `show_hint()` and `advance_hint()`.
- **Hint_Line**: The "Tab: PS1 settings" HUD line shown for 5 s (`Day1Hud.HINT_DURATION_S`).
- **Pause_While_Open**: The Player and the Stalker stop processing through `process_mode`, as in
  `quirk-toggle-menu`.
- **Capture_Request**: A call to `Day1Scene._capture_mouse()` that passes its guards and sets
  `Input.mouse_mode` to captured. Observable through `Day1Scene.is_mouse_capture_requested()`.
- **Window_Layout_Sizes**: The two window sizes the UI must fit: 1152x648 and 1024x600.
- **Web_Build**: The output of `tools/export_web.ps1` in `build/web/` and the `gh-pages` branch made by
  `tools/publish_web.ps1`.
- **Agent**: The AI builder working on this spec.

## Requirements

### Requirement 1: One source of truth for the controls

**User Story:** As a maintainer, I want the controls written down once, so that the start card and the Tab
panel cannot drift apart and a rebinding cannot leave a wrong help text.

#### Acceptance Criteria

1. THE ControlsInfo SHALL define the Controls_Table with exactly eight rows in this order: "W A S D" with
   label "Move", "Mouse" with "Look", "Shift" with "Sprint", "F" with "Flashlight", "E" with "Interact",
   "Tab" with "PS1 settings", "1-6" with "Toggle PS1 quirks", and "Esc" with "Release the mouse".
2. THE ControlsInfo SHALL be a script with a `class_name` and SHALL NOT be registered as an autoload.
3. THE ControlsInfo SHALL provide `summary_line()`, which returns the rows whose `summary` field is true,
   in table order, each written as its `keys` text with the spaces removed, a space, and its `label` in
   lower case, joined by ", ".
4. THE Controls_Card and the Quirk_Panel SHALL take every key text and every description from the
   Controls_Table and SHALL contain no copy of those strings.
5. FOR ALL rows of the Controls_Table whose `actions` list is not empty, every action SHALL exist in the
   Input Map and the key text derived from the key bindings of those actions SHALL equal the row's `keys`
   text.
6. FOR ALL actions named in the Controls_Table, THE game scripts under `game/lost_souls/` SHALL read that
   action by name.
7. THE Controls_Table SHALL contain exactly one row with an empty `actions` list, the "Mouse" row.

### Requirement 2: The Controls_Card at the start of the first run

**User Story:** As a new player, I want to see every control before I start, so that I do not have to
guess which key does what.

#### Acceptance Criteria

1. WHEN the Day1Scene finishes mounting AND Show_Controls_Card is true AND Controls_Seen is false, THE
   Day1Scene SHALL open the Controls_Card.
2. WHILE the Controls_Card is open, THE Controls_Card SHALL show, from top to bottom, a title `Label`
   reading "CONTROLS", the Controls_Grid with one line per Controls_Table row, and the Card_Footer reading
   "Click to start".
3. THE Controls_Grid SHALL show for each row the `keys` text in column 1 and the `label` text in column 2.
4. THE Controls_Card SHALL be drawn on a `CanvasLayer` above the `PS1Viewport` and above the Day1Hud,
   with a dark `StyleBoxFlat` panel background (0, 0, 0, 0.75), the project's default font, and the
   descriptions in grey 0.6.
5. THE Controls_Card SHALL be built only from container nodes, with no hand-placed offsets, and SHALL be
   centred in the window.
6. WHEN the Controls_Card is laid out at each of the Window_Layout_Sizes, THE Controls_Card SHALL place the
   global rectangle of the title, the Controls_Grid and the Card_Footer inside the global rectangle of its
   panel, SHALL place the Controls_Grid below the title and the Card_Footer below the Controls_Grid, and
   SHALL place its panel inside the window.
7. THE Controls_Card SHALL change no property with a `Tween`.
8. WHILE the Controls_Card is open, THE Day1Scene SHALL keep the mouse released.

### Requirement 3: Gameplay waits while the card is open

**User Story:** As a player, I want the game to hold still while I read the controls, so that nothing
happens to me before I can act.

#### Acceptance Criteria

1. WHEN the Controls_Card opens, THE Day1Scene SHALL set the Player's `process_mode` to
   `PROCESS_MODE_DISABLED`.
2. WHEN the Controls_Card opens AND a Stalker instance exists, THE Day1Scene SHALL set the Stalker's
   `process_mode` to `PROCESS_MODE_DISABLED`.
3. WHEN the Controls_Card closes, THE Day1Scene SHALL restore the Player's `process_mode` to the value it
   had before the Controls_Card opened.
4. WHEN the Controls_Card closes AND a Stalker instance exists, THE Day1Scene SHALL restore the Stalker's
   `process_mode` to the value it had before the Controls_Card opened.
5. IF the Player or the Stalker was `PROCESS_MODE_DISABLED` before the Controls_Card opened, THEN closing
   the Controls_Card SHALL leave that node `PROCESS_MODE_DISABLED`.
6. WHILE the Controls_Card is open, THE Day1Scene SHALL skip the chase countdown, the door clock and the
   interact checks in its `_process`, so the chase cannot start and no gameplay timer advances.
7. WHEN the Controls_Card closes, THE Day1Scene SHALL resume the chase countdown from the elapsed time it
   had when the Controls_Card opened.

### Requirement 4: Closing the card with the first click

**User Story:** As a player, I want one click to start, so that the click both dismisses the card and
gives me mouse look.

#### Acceptance Criteria

1. WHEN a Card_Click is received, THE Day1Scene SHALL close the Controls_Card.
2. WHEN the Controls_Card closes because of a Card_Click, THE Day1Scene SHALL make a Capture_Request while
   handling that same input event.
3. WHEN the Day1Scene handles a Card_Click, THE Day1Scene SHALL mark the input event as handled on its
   viewport, so the click triggers no other handler, no Quirk_Panel row and no interact action.
4. WHILE the Controls_Card is open, THE Day1Scene SHALL keep the Controls_Card open when it receives a
   mouse motion event, a mouse button press other than the left button, a mouse wheel event or an Esc key
   press.
5. WHILE the Controls_Card is open, THE Day1Scene SHALL ignore the Tab key (the Quirk_Panel stays closed)
   and the keys 1 to 6 (no quirk value changes).
6. WHEN the Controls_Card closes, THE Day1Scene SHALL set Controls_Seen to true.
7. WHILE the Controls_Card is open, THE Day1Scene SHALL make no Capture_Request when it receives the
   application focus-in notification.

### Requirement 5: No mouse capture at startup

**User Story:** As a web player, I want the browser console to stay clean at startup, so that the page does
not log a pointer-lock error before I click.

#### Acceptance Criteria

1. WHEN the Day1Scene runs `_ready()`, THE Day1Scene SHALL make no Capture_Request, whether or not the
   Controls_Card opens.
2. THE Day1Scene SHALL make Capture_Requests only from a mouse button press (the Card_Click and the
   existing click-to-capture) and from the application focus-in notification while the Controls_Card is
   closed.
3. THE Day1Scene SHALL provide a read-only method `is_mouse_capture_requested()` that returns true after a
   Capture_Request and false after the mouse is released.

### Requirement 6: The Hint_Line starts after the card

**User Story:** As a player, I want the "Tab: PS1 settings" hint to appear when I can act on it, so that I
do not miss it while reading the card.

#### Acceptance Criteria

1. WHILE the Controls_Card is open, THE Day1Hud SHALL keep the Hint_Line hidden and its timer stopped.
2. WHEN the Controls_Card closes, THE Day1Scene SHALL call `show_hint()` on the Day1Hud, so the Hint_Line
   is visible for its full `HINT_DURATION_S` counted from that moment.
3. WHERE the Controls_Card does not open (Controls_Seen is true or Show_Controls_Card is false), WHEN the
   Day1Scene finishes mounting, THE Day1Scene SHALL call `show_hint()` on the Day1Hud, as before this spec.

### Requirement 7: The card shows once per session

**User Story:** As a player who was caught, I want to restart straight into the game, so that I am not
asked to click through the same card again.

#### Acceptance Criteria

1. THE Day1Scene SHALL hold Controls_Seen in a `static var`, so its value survives
   `reload_current_scene()` while a new Day1Scene instance is created.
2. IF a Day1Scene instance is created while Controls_Seen is true, THEN THE Day1Scene SHALL NOT open the
   Controls_Card, for example after a catch restart or the Enter restart after the ending.
3. THE Day1Scene SHALL provide `static func reset_controls_seen()` that sets Controls_Seen to false, so a
   test can start from a fresh session.
4. THE Controls_Seen value SHALL be held in memory only, and SHALL NOT be written to disk, to `user://`,
   or over the network.
5. THE implementation SHALL add no autoload and no field to `GameState`.

### Requirement 8: The Controls_Line in the Tab panel

**User Story:** As a player who skipped the card, I want the controls in the settings panel too, so that I
can look them up later.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL show a Controls_Line below the VolumeRow reading "Controls: " followed by the
   result of `ControlsInfo.summary_line()`.
2. THE Controls_Line SHALL use the project's default font at size 14 in grey 0.6, the same style as the
   cause text of the Quirk_Grid.
3. WHEN the Quirk_Panel is laid out at each of the Window_Layout_Sizes, THE Quirk_Panel SHALL place the
   global rectangles of the Quirk_Grid, the VolumeRow and the Controls_Line fully inside the global
   rectangle of the `Panel`, with the VolumeRow below the Quirk_Grid and the Controls_Line below the
   VolumeRow.
4. WHEN the Quirk_Panel is laid out, THE Quirk_Panel SHALL place the bottom of the Controls_Line plus the
   12 px Margin within about 6 px of the bottom of the `Panel`, so that no empty band remains.
5. THE Quirk_Panel SHALL stay centred in the window after the `Panel` grows to hold the Controls_Line.
6. THE Quirk_Panel SHALL keep every behaviour required by `quirk-toggle-menu`, unchanged.

### Requirement 9: Scope and independence

**User Story:** As the addon's maintainer, I want this game-side help feature to leave the addon and the
shared code alone.

#### Acceptance Criteria

1. THE implementation SHALL leave every file under `game/addons/ps1_resurrect/` unchanged.
2. THE implementation SHALL leave `player.gd`, `flashlight.gd`, `stalker.gd`, `stalker_logic.gd`,
   `day1_hud.gd`, `day1_hud.tscn` and `project.godot` unchanged.
3. THE implementation SHALL leave the `[autoload]` list of `project.godot` exactly `GameState` and
   `AudioManager`.
4. THE implementation SHALL add no network call, no analytics and no `user://` access.

### Requirement 10: Web build and publication

**User Story:** As a judge, I want the live web build to open with the controls card, so that I can play it
in one click.

#### Acceptance Criteria

1. WHEN the code and tests are complete, THE Agent SHALL run `tools/export_web.ps1` and the export SHALL
   exit with code 0, with no forbidden fragment found in the pack scan.
2. WHEN the export succeeds, THE Agent SHALL commit the tracked changes, run
   `git add -- game/addons game/lost_souls game/tests .kiro` before the publish so the `.import` stat noise
   is cleared, confirm `git status --porcelain` is empty, and run `tools/publish_web.ps1` from that clean
   tree.
3. WHEN the publish succeeds, THE Agent SHALL push `gh-pages` and the feature branch with explicit
   refspecs of the form `git push origin refs/heads/X:refs/heads/X`, with no `--force`, no
   `--force-with-lease` and no `+` refspec.
4. THE Agent SHALL set the upstream of `feature/controls-help` to `origin/feature/controls-help`.
5. THE Agent SHALL push nothing to `main`.
6. IF the sandbox does not allow the Agent to run `tools/publish_web.ps1`, THEN THE Agent SHALL report that
   and leave the publish and the pushes to the orchestrator.

### Requirement 11: Documentation

**User Story:** As the author of the write-up, I want the docs to say exactly what was checked and what was
not, so that no claim goes beyond the evidence.

#### Acceptance Criteria

1. THE `docs/web-build.md` SHALL state that the startup pointer-lock error should now be gone, and SHALL
   mark that statement NOT VERIFIED.
2. THE `docs/web-build.md` browser checklist SHALL contain a new check for the card and the first-click
   capture, and a new check for the Controls_Line, with the Chrome and Firefox cells NOT VERIFIED.
3. THE `docs/web-build.md` SHALL record the new quirk panel size.
4. THE `docs/progress.md` SHALL receive a session entry for this spec.
5. THE `docs/kiro-usage.md` SHALL receive a bullet stating that Kiro built this spec and that no Claude
   code is in it.

## Out of Scope

- Keyboard or gamepad dismissal of the card (a keyboard or controller player cannot close it).
- Showing the card again on demand, for example from the Tab panel.
- Rebindable controls, or reading the key text from the Input Map at run time (the table is the text; a
  test keeps it in line with the Input Map).
- Localization or any language other than English.
- Touch input.
- A bitmap font for the card.
- Verifying pointer lock, the console and the layout in a real Chrome or Firefox (the user does that).
- Any change to the addon, the Player, the flashlight, the stalker or the HUD scene.
- Capturing the mouse again automatically after a catch restart (see Open Questions).

## Open Questions

1. After a catch restart (`reload_current_scene()`) the new scene no longer captures the mouse in `_ready()`
   and shows no card, so the cursor stays visible until the first click (the existing click-to-capture).
   Before this spec the restart recaptured at once on desktop. Default chosen: accept one extra click, for
   one rule on every platform. Say so if native builds should recapture on restart.

## Risks

1. **Pointer lock needs a user gesture.** The capture must run inside the click's input event. The Card_Click
   handler calls `_capture_mouse()` directly, with no `await` and no deferred call. The application focus-in
   notification can still request capture without a gesture on the web (existing behaviour); it is blocked
   only while the card is open.
2. **The card's click must not do anything else.** `interact` is the E key, not the mouse, so a click cannot
   trigger it. The click is also marked handled so the click-to-capture branch and the GUI never see it, and
   the Quirk_Panel is hidden while the card is open, so no row sits under the click.
3. **Restart path.** `reload_current_scene()` creates a new instance and runs `_ready()` again, which calls
   `GameState.reset()`. Only a static variable survives; an instance field or a `GameState` field would not
   (Resolved Decision 4). A browser page reload resets the static, so the card shows again, which is wanted.
4. **Hint timer.** `Day1Scene._process` calls `advance_hint(delta)` before the overlay gate. The hint is not
   active while the card is open, so the timer cannot run; the hint starts from zero on close.
5. **Existing tests that spawn the scene.** With the card open by default, the Player and Stalker would be
   disabled and `_process` would return early, so many stalker, door and audio tests would stall. They set
   `show_controls_card` to false in their spawn helpers (listed in `design.md`).
6. **Headless mouse mode.** In headless Godot 4.7.2, `Input.mouse_mode` reads back VISIBLE after being set
   to CAPTURED (checked with a scratch script). Tests cannot read the capture from `Input.mouse_mode`, so
   they read `is_mouse_capture_requested()`. The two older assertions of VISIBLE after a catch or ending
   are therefore weak; they are left as they are.
7. **Web frame rate.** The card is a screen-space `CanvasLayer` of about 20 `Label` and container nodes that
   disappears after the first click and adds no 3D draw call, no shader and no light. The Controls_Line adds
   one `Label`. No frame-rate change is expected; 60 fps stays NOT VERIFIED until the user measures it.
8. **Line width.** The Controls_Line text is about 80 characters at size 14. If it were wider than the
   panel, it would spill; the layout test at 1024x600 catches that.

## Resolved Decisions

1. **Single source: a `ControlsInfo` script, not a constant in `Day1Hud`.** The card and the Quirk_Panel
   both need the table. Placing it in `Day1Hud` would make the Quirk_Panel depend on the HUD scene's
   script, which is backwards for a sibling view. `ControlsInfo` has no scene, so its pure function and its
   Input Map check run in a plain gdUnit4 suite, as the testing steering asks for pure logic. It has a
   `class_name` (other scripts use it) and is not an autoload (two-autoload rule).
2. **The card is its own scene, `Day1ControlsCard`.** It mirrors `Day1QuirkPanel` (a dumb view with signals
   `card_opened` and `card_closed`) and leaves `Day1Hud` and its tests untouched.
3. **Layout by `CenterContainer` and `PanelContainer`.** The card's size follows its content, so it has no
   hand-placed offset and no empty band. The Quirk_Panel keeps its fixed centred `Panel` and grows by one
   line.
4. **Controls_Seen lives in a `static var` on `Day1Scene`.** `reload_current_scene()` frees the scene and
   instantiates a new one from the same `PackedScene`; the script stays loaded, so the static survives and
   instance fields do not. `GameState.reset()` is called by `_ready()` of every instance, including the
   restart and every test, so a `GameState` field would be cleared by the restart (the card would return)
   unless `reset()` skipped it, which would make `reset()` mean something different from its comment and
   from `GameStateLogic.default_state()`. The static var needs no autoload change. A `static func
   reset_controls_seen()` lets tests start fresh; calling a static function through the `GDScript` resource
   with `call` was checked in headless Godot 4.7.2.
5. **Esc is ignored while the card is open.** The card needs the click. Esc would have nothing to release,
   because the mouse is not captured at that point.
6. **The hint starts when the card closes.** `show_hint()` is called from the close handler; when no card
   opens it is called at the end of mounting, as before.
7. **`show_controls_card` is a public test seam**, like `auto_restart`. Tests that are not about the card set
   it to false before `add_child`. With it false the scene behaves as before this spec, except that
   `_ready()` no longer captures the mouse.
8. **Capture is removed from `_ready()` and blocked while the card is open.** The focus-in notification
   calls the same `_capture_mouse()`, so the guard sits there.
9. **Shared pause helpers.** The save-and-disable and restore code of `_on_quirk_panel_opened` and
   `_on_quirk_panel_closed` moves into `_pause_actors()` and `_restore_actors()`, used by the card and the
   panel, so the logic exists once. The field names and behaviour do not change. The card and the
   Quirk_Panel are never open together, so they can share the saved values.
10. **Key text.** The card shows "W A S D"; the Controls_Line shows "WASD" (spaces removed). The Controls_Line
    lists Move, Sprint, Flashlight, Interact and Release the mouse; Look, Tab and 1-6 are left out because
    the Tab panel is already open and shows the quirk rows.
